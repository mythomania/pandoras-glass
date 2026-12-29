/*
 * See data/c/ffmpeg/comb.h. tools/native.sh puts it into libffmpeg.so.
 *
 * FFmpeg has this as a filter, bwdif. The interface of its filters needs an order of calls that they don't check, and it
 * keeps pictures between them, so only the calculation is taken: libavfilter/bwdifdsp.c, and the order of the lines from
 * filter_slice() in libavfilter/vf_bwdif.c, which is
 *
 * Copyright (C) 2016 Thomas Mundt <loudmax@yahoo.de>
 * and based on yadif, Copyright (C) 2006-2011 Michael Niedermayer <michaelni@gmx.at>, 2010 James Darnley
 *
 * under the GNU Lesser General Public License, version 2.1 or later, as this file is, too.
 */
#include <string.h>

#include "libavfilter/bwdifdsp.h"
#include "libavutil/imgutils.h"
#include "libavutil/pixdesc.h"

#include "comb.h"

// How many bytes a value has, or 0 if it can't be done: each color needs a plane of its own, with nothing between the values.
static int bytes_of(const AVPixFmtDescriptor *about) {
	const uint64_t others = AV_PIX_FMT_FLAG_BE | AV_PIX_FMT_FLAG_PAL | AV_PIX_FMT_FLAG_BITSTREAM | AV_PIX_FMT_FLAG_HWACCEL |
		AV_PIX_FMT_FLAG_BAYER | AV_PIX_FMT_FLAG_FLOAT;
	if (!about || about->flags & others || about->nb_components < 1)
		return 0;
	int depth = about->comp[0].depth, bytes = (depth + 7) / 8, planes = 0;
	if (depth < 8 || depth > 16)
		return 0;
	for (int i = 0; i < about->nb_components; i++) {
		const AVComponentDescriptor *one = &about->comp[i];
		if (one->depth != depth || one->shift || one->offset || one->step != bytes)
			return 0;
		planes |= 1 << one->plane;
	}
	return planes == (1 << about->nb_components) - 1 ? bytes : 0;
}

// The same picture with the lines as far apart as in a new frame, or NULL.
static AVFrame *copied(const AVFrame *from) {
	AVFrame *to = av_frame_alloc();
	if (!to)
		return NULL;
	to->width = from->width;
	to->height = from->height;
	to->format = from->format;
	if (av_frame_get_buffer(to, 0) < 0 || av_frame_copy(to, from) < 0)
		av_frame_free(&to);
	return to;
}

static void one_plane(const BWDIFDSPContext *dsp, uint8_t *to, int to_line, const uint8_t *const from[3], int line, int w, int h,
	int bytes, int parity, int side, int is_alone, int most) {
	int refs = line / bytes;
	for (int y = 0; y < h; y++) {
		ptrdiff_t at = (ptrdiff_t)y * line;
		uint8_t *out = to + (ptrdiff_t)y * to_line;
		const uint8_t *before = from[0] + at, *it = from[1] + at, *after = from[2] + at;
		if (!((y ^ parity) & 1)) {
			memcpy(out, it, (size_t)w * bytes);
		} else if (is_alone) {
			dsp->filter_intra(out, it, w, y + 1 < h ? refs : -refs, y > 0 ? -refs : refs, y + 3 < h ? 3 * refs : -refs,
				y > 2 ? -3 * refs : refs, side, most);
		} else if (y < 4 || y + 5 > h) {
			dsp->filter_edge(out, before, it, after, w, y + 1 < h ? refs : -refs, y > 0 ? -refs : refs, 2 * refs, -2 * refs,
				side, most, y < 2 || y + 3 > h ? 0 : 1);
		} else if (dsp->filter_line3 && y + 6 < h) {
			// Three lines at once, with the one between.
			dsp->filter_line3(out, to_line, before, it, after, line, w, side, most);
			y += 2;
		} else {
			dsp->filter_line(out, before, it, after, w, refs, -refs, 2 * refs, -2 * refs, 3 * refs, -3 * refs, 4 * refs, -4 * refs,
				side, most);
		}
	}
}

AVFrame *comb_remove(const AVFrame *before, const AVFrame *picture, const AVFrame *after, int is_second) {
	const AVFrame *all[3] = { before, picture, after };
	const AVPixFmtDescriptor *about = av_pix_fmt_desc_get(picture->format);
	int bytes = bytes_of(about), is_copied = 0;
	// Also when film and video are mixed: beside a picture with a repeated half, only the marks are of video.
	if (!(picture->flags & AV_FRAME_FLAG_INTERLACED) || (!(before->flags & AV_FRAME_FLAG_INTERLACED) && before->repeat_pict) ||
		(!(after->flags & AV_FRAME_FLAG_INTERLACED) && after->repeat_pict))
		return av_frame_clone(picture);
	if (!bytes || AV_CEIL_RSHIFT(picture->width, about->log2_chroma_w) < 3 || AV_CEIL_RSHIFT(picture->height, about->log2_chroma_h) < 4)
		return NULL;
	for (int i = 0; i < 3; i++) {
		if (all[i]->width != picture->width || all[i]->height != picture->height || all[i]->format != picture->format || !all[i]->buf[0])
			return NULL;
		for (int plane = 0; plane < about->nb_components; plane++) {
			// The calculation takes one distance between the lines for all three, and up to 64 bytes at once, also at the end
			// of a line.
			int line = all[i]->linesize[plane];
			if (line <= 0 || line != picture->linesize[plane] || line % 64)
				is_copied = 1;
		}
	}
	AVFrame *copies[3] = { NULL, NULL, NULL };
	AVFrame *out = av_frame_alloc();
	if (!out)
		return NULL;
	out->width = picture->width;
	out->height = picture->height;
	out->format = picture->format;
	int ok = av_frame_copy_props(out, picture) >= 0 && av_frame_get_buffer(out, 0) >= 0;
	for (int i = 0; ok && is_copied && i < 3; i++) {
		copies[i] = copied(all[i]);
		all[i] = copies[i];
		ok = copies[i] != NULL;
	}
	if (ok) {
		BWDIFDSPContext dsp;
		int is_top_first = !!(picture->flags & AV_FRAME_FLAG_TOP_FIELD_FIRST);
		int parity = is_top_first ^ !is_second, depth = about->comp[0].depth;
		// The first half lies between the picture before and this one, the second between this one and the next.
		int is_alone = is_second ? after == picture : before == picture;
		ff_bwdif_init_filter_line(&dsp, depth);
		out->flags &= ~AV_FRAME_FLAG_INTERLACED;
		for (int plane = 0; plane < about->nb_components; plane++) {
			int is_chroma = plane == 1 || plane == 2;
			const uint8_t *const from[3] = { all[0]->data[plane], all[1]->data[plane], all[2]->data[plane] };
			one_plane(&dsp, out->data[plane], out->linesize[plane], from, all[1]->linesize[plane],
				is_chroma ? AV_CEIL_RSHIFT(out->width, about->log2_chroma_w) : out->width,
				is_chroma ? AV_CEIL_RSHIFT(out->height, about->log2_chroma_h) : out->height,
				bytes, parity, !is_second, is_alone, (1 << depth) - 1);
		}
	}
	for (int i = 0; i < 3; i++)
		av_frame_free(&copies[i]);
	if (!ok)
		av_frame_free(&out);
	return out;
}
