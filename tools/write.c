// See data/c/write/write.h. lua/built_from_source/native.lua makes libwrite.so of this, libwebp, libavif and libaom. WRITE_WEBP and WRITE_AVIF say
// which of them are there; GIF is written here.
#include <limits.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#ifdef WRITE_WEBP
#include "webp/encode.h"
#include "webp/mux.h"
#endif
#ifdef WRITE_AVIF
#include "avif/avif.h"
#endif

#pragma GCC visibility push(default)
#include "write.h"
#pragma GCC visibility pop

#define MOST ((size_t)1 << 30)

enum { NONE, WEBP, AVIF, GIF };
enum { IDLE, OPEN, ENDED };

struct bytes {
	unsigned char *at;
	size_t size;
};

struct gif;
static void gif_free(struct gif *g);

static struct {
	int format, stage, width, height, quality, effort, loops;
	int frames; // how many were given
	struct bytes icc, exif, xmp;
	// The file, once it has ended. It's the format's own memory.
	void *file;
	size_t size;
	// Whether there is one frame or more is only known when the second one comes, so the first one waits.
	int first_ms;
#ifdef WRITE_WEBP
	WebPPicture first_webp;
	int has_first_webp;
	WebPAnimEncoder *webp;
	int at_ms; // when the next frame of an animation begins
#endif
#ifdef WRITE_AVIF
	avifEncoder *avif;
	avifImage *first_avif;
	avifRWData avif_file;
#endif
	struct gif *gif;
} now;

static void drop(void) {
	free(now.icc.at), free(now.exif.at), free(now.xmp.at);
#ifdef WRITE_WEBP
	if (now.has_first_webp)
		WebPPictureFree(&now.first_webp);
	WebPAnimEncoderDelete(now.webp);
	if (now.format == WEBP)
		WebPFree(now.file);
#endif
#ifdef WRITE_AVIF
	if (now.first_avif)
		avifImageDestroy(now.first_avif);
	if (now.avif)
		avifEncoderDestroy(now.avif);
	avifRWDataFree(&now.avif_file);
#endif
	if (now.format == GIF)
		free(now.file);
	gif_free(now.gif);
	memset(&now, 0, sizeof now);
}

static int fail(int code) {
	drop();
	return code;
}

#ifdef WRITE_WEBP

static int webp_config(WebPConfig *config) {
	if (!WebPConfigInit(config))
		return 0;
	config->method = (now.effort * 6 + 5) / 10;
	if (now.quality > 100) {
		config->lossless = 1;
		// Otherwise the colors of wholly transparent pixels are changed.
		config->exact = 1;
		// For lossless, quality is how hard it tries.
		config->quality = (float)(now.effort * 10);
	} else {
		config->quality = (float)now.quality;
	}
	return WebPValidateConfig(config);
}

static int webp_add(WebPPicture *picture, int ms) {
	WebPConfig config;
	if (ms > 0xFFFFFF)
		ms = 0xFFFFFF;
	if (ms > INT_MAX - now.at_ms)
		return WRITE_SIZE;
	if (!webp_config(&config) || !WebPAnimEncoderAdd(now.webp, picture, now.at_ms, &config))
		return WRITE_FAILED;
	now.at_ms += ms;
	return 0;
}

static int webp_frame(const unsigned char *pixels, int ms) {
	WebPPicture picture;
	int code;
	if (!WebPPictureInit(&picture))
		return WRITE_FAILED;
	// As the animation encoder wants it, and what lossless is made of. Lossy turns it into YUV itself.
	picture.use_argb = 1;
	picture.width = now.width;
	picture.height = now.height;
	if (!WebPPictureImportRGBA(&picture, pixels, 4 * now.width)) {
		WebPPictureFree(&picture);
		return WRITE_MEMORY;
	}
	if (now.frames == 0) {
		now.first_webp = picture;
		now.has_first_webp = 1;
		return 0;
	}
	code = 0;
	if (!now.webp) {
		WebPAnimEncoderOptions options;
		if (WebPAnimEncoderOptionsInit(&options)) {
			options.anim_params.loop_count = now.loops;
			now.webp = WebPAnimEncoderNew(now.width, now.height, &options);
		}
		code = now.webp ? webp_add(&now.first_webp, now.first_ms) : WRITE_MEMORY;
		WebPPictureFree(&now.first_webp);
		now.has_first_webp = 0;
	}
	if (!code)
		code = webp_add(&picture, ms);
	WebPPictureFree(&picture);
	return code;
}

static int webp_chunk(WebPMux *mux, const char *name, const struct bytes *bytes) {
	WebPData data = { bytes->at, bytes->size };
	return !bytes->size || WebPMuxSetChunk(mux, name, &data, 0) == WEBP_MUX_OK;
}

static int webp_end(void) {
	WebPData made = { NULL, 0 };
	if (now.webp) {
		// Without a frame, at the time the last one ends.
		if (!WebPAnimEncoderAdd(now.webp, NULL, now.at_ms, NULL) || !WebPAnimEncoderAssemble(now.webp, &made))
			return WRITE_FAILED;
	} else {
		WebPConfig config;
		WebPMemoryWriter writer;
		if (!webp_config(&config))
			return WRITE_FAILED;
		WebPMemoryWriterInit(&writer);
		now.first_webp.writer = WebPMemoryWrite;
		now.first_webp.custom_ptr = &writer;
		if (!WebPEncode(&config, &now.first_webp)) {
			WebPMemoryWriterClear(&writer);
			return now.first_webp.error_code == VP8_ENC_ERROR_OUT_OF_MEMORY ? WRITE_MEMORY : WRITE_FAILED;
		}
		made.bytes = writer.mem;
		made.size = writer.size;
	}
	if (now.icc.size || now.exif.size || now.xmp.size) {
		WebPData with = { NULL, 0 };
		WebPMux *mux = WebPMuxCreate(&made, 0);
		int ok = mux && webp_chunk(mux, "ICCP", &now.icc) && webp_chunk(mux, "EXIF", &now.exif) && webp_chunk(mux, "XMP ", &now.xmp) &&
		         WebPMuxAssemble(mux, &with) == WEBP_MUX_OK;
		WebPMuxDelete(mux);
		WebPDataClear(&made);
		if (!ok) {
			WebPDataClear(&with);
			return WRITE_FAILED;
		}
		made = with;
	}
	now.file = (void *)made.bytes;
	now.size = made.size;
	return 0;
}

#endif

#ifdef WRITE_AVIF

static int avif_code(avifResult result) {
	return result == AVIF_RESULT_OK ? 0 : result == AVIF_RESULT_OUT_OF_MEMORY ? WRITE_MEMORY : WRITE_FAILED;
}

static int avif_begin(void) {
	avifEncoder *encoder = now.avif = avifEncoderCreate();
	if (!encoder)
		return WRITE_MEMORY;
	encoder->maxThreads = 1;
	// libavif brings it to what libaom has, 0 to 9.
	encoder->speed = 10 - now.effort;
	// libavif's 100 makes AV1 lossless, which is much larger and still not exact, as the colors are converted. That is for 101, with
	// colors that aren't.
	encoder->quality = encoder->qualityAlpha = now.quality > 100 ? AVIF_QUALITY_LOSSLESS : now.quality < 99 ? now.quality : 99;
	encoder->autoTiling = AVIF_TRUE;
	encoder->timescale = 1000;
	encoder->repetitionCount = now.loops ? now.loops - 1 : AVIF_REPETITION_COUNT_INFINITE;
	// An animation says when it was made, and 0 would be now. The same pictures make the same file this way.
	encoder->creationTime = encoder->modificationTime = 1;
	return 0;
}

static int avif_picture(const unsigned char *pixels, avifImage **made) {
	avifRGBImage rgb;
	avifResult result;
	// Colors aren't halved: edges of text and drawings stay sharp, and exact needs it.
	avifImage *image = avifImageCreate((uint32_t)now.width, (uint32_t)now.height, 8, AVIF_PIXEL_FORMAT_YUV444);
	if (!image)
		return WRITE_MEMORY;
	image->yuvRange = AVIF_RANGE_FULL;
	// A profile says what the colors are; without one they're sRGB.
	image->colorPrimaries = now.icc.size ? AVIF_COLOR_PRIMARIES_UNSPECIFIED : AVIF_COLOR_PRIMARIES_BT709;
	image->transferCharacteristics = now.icc.size ? AVIF_TRANSFER_CHARACTERISTICS_UNSPECIFIED : AVIF_TRANSFER_CHARACTERISTICS_SRGB;
	// Identity stores red, green and blue as they are, which is the only way that loses nothing.
	image->matrixCoefficients = now.quality > 100 ? AVIF_MATRIX_COEFFICIENTS_IDENTITY : AVIF_MATRIX_COEFFICIENTS_BT601;
	avifRGBImageSetDefaults(&rgb, image);
	rgb.format = AVIF_RGB_FORMAT_RGBA;
	rgb.pixels = (uint8_t *)pixels; // only read
	rgb.rowBytes = 4 * (uint32_t)now.width;
	result = avifImageRGBToYUV(image, &rgb);
	// Only the first picture's count.
	if (now.frames == 0) {
		if (!result && now.icc.size)
			result = avifImageSetProfileICC(image, now.icc.at, now.icc.size);
		// This also turns the picture as the orientation in it says (irot, imir), which is all that programs look at in an AVIF.
		if (!result && now.exif.size)
			result = avifImageSetMetadataExif(image, now.exif.at, now.exif.size);
		if (!result && now.xmp.size)
			result = avifImageSetMetadataXMP(image, now.xmp.at, now.xmp.size);
	}
	if (result) {
		avifImageDestroy(image);
		return avif_code(result);
	}
	*made = image;
	return 0;
}

static int avif_frame(const unsigned char *pixels, int ms) {
	avifImage *image;
	int code = avif_picture(pixels, &image);
	if (code)
		return code;
	if (now.frames == 0) {
		now.first_avif = image;
		return 0;
	}
	if (now.first_avif) {
		code = avif_code(avifEncoderAddImage(now.avif, now.first_avif, (uint64_t)now.first_ms, AVIF_ADD_IMAGE_FLAG_NONE));
		avifImageDestroy(now.first_avif);
		now.first_avif = NULL;
	}
	if (!code)
		code = avif_code(avifEncoderAddImage(now.avif, image, (uint64_t)ms, AVIF_ADD_IMAGE_FLAG_NONE));
	avifImageDestroy(image);
	return code;
}

static int avif_end(void) {
	int code = 0;
	if (now.first_avif) {
		code = avif_code(avifEncoderAddImage(now.avif, now.first_avif, 1, AVIF_ADD_IMAGE_FLAG_SINGLE));
		avifImageDestroy(now.first_avif);
		now.first_avif = NULL;
	}
	if (!code)
		code = avif_code(avifEncoderFinish(now.avif, &now.avif_file));
	now.file = now.avif_file.data;
	now.size = now.avif_file.size;
	return code;
}

#endif

// GIF (https://www.w3.org/Graphics/GIF/spec-gif89a.txt). Each frame of an animation has colors of its own, unless it has none but
// those of the first. Where a frame is the same as the one before, it's transparent and lets that one show, and it only covers the
// rows and columns in which something changed.

// How much a difference in red, green and blue counts.
static const int WEIGHT[3] = { 2, 4, 1 };

#define SLOTS (1 << 17)
#define MOST_COLORS (1 << 16)

// A color that pixels have, or several colors that are the same in the bits that count.
struct seen {
	uint64_t count, sum[3];
	uint32_t key;
	int is_used;
	int index; // which color of the frame's stands for it, if they all have one of their own
};

// One of them for choosing colors: where it is, and how many pixels have it.
struct point {
	double weight, at[3];
};

struct box {
	int from, to; // points[from] to before points[to]
	int axis;
	double spread; // how far its points are apart on that axis, times their weight; below 0 if it can't be split
};

struct gif {
	unsigned char *out;
	size_t size, room;
	int failed; // there wasn't enough memory for something
	// What waits is written when the next one comes, as it has to say what becomes of it then.
	unsigned char *shown, *waiting;
	int has_shown, has_waiting, is_cleared, waiting_ms;
	int late_ms; // how much longer the frames so far should have been shown than they say
	int written;
	unsigned char *indices;
	struct seen *slots;
	int shift, used;
	struct point *points;
	int16_t *near; // for a color's upper 6 bits each, the color of the frame that is closest, or -1
	int *errors;
	unsigned char first[768]; // the colors of the first frame, which every frame can use
	int first_count, first_bits;
	unsigned char block[255];
	int block_size;
	uint32_t bits;
	int bit_count;
};

static void gif_free(struct gif *g) {
	if (!g)
		return;
	free(g->out), free(g->shown), free(g->waiting), free(g->indices), free(g->slots), free(g->points), free(g->near), free(g->errors);
	free(g);
}

static void put(struct gif *g, const void *bytes, size_t count) {
	if (g->failed)
		return;
	if (count > g->room - g->size) {
		size_t room = (g->size + count) * 2;
		unsigned char *out = realloc(g->out, room);
		if (!out) {
			g->failed = 1;
			return;
		}
		g->out = out;
		g->room = room;
	}
	memcpy(g->out + g->size, bytes, count);
	g->size += count;
}

static void put_byte(struct gif *g, int byte) {
	unsigned char one = (unsigned char)byte;
	put(g, &one, 1);
}

static void put_two(struct gif *g, int number) {
	put_byte(g, number & 255);
	put_byte(g, number >> 8);
}

static void put_in_blocks(struct gif *g, const unsigned char *bytes, size_t count) {
	while (count) {
		size_t some = count < 255 ? count : 255;
		put_byte(g, (int)some);
		put(g, bytes, some);
		bytes += some;
		count -= some;
	}
	put_byte(g, 0);
}

static void put_code(struct gif *g, int code, int size) {
	g->bits |= (uint32_t)code << g->bit_count;
	g->bit_count += size;
	while (g->bit_count >= 8) {
		g->block[g->block_size++] = (unsigned char)g->bits;
		g->bits >>= 8;
		g->bit_count -= 8;
		if (g->block_size == 255) {
			put_byte(g, 255);
			put(g, g->block, 255);
			g->block_size = 0;
		}
	}
}

// LZW as GIF has it: codes grow from one bit more than the colors need to 12 bits, and then begin anew.
static void put_packed(struct gif *g, const unsigned char *indices, size_t count, int color_bits) {
	enum { CODES = 4096, PLACES = 8192 };
	static int32_t keys[PLACES];
	static uint16_t codes[PLACES];
	int clear = 1 << color_bits, next = clear + 2, size = color_bits + 1, before = indices[0];
	put_byte(g, color_bits);
	memset(keys, -1, sizeof keys);
	put_code(g, clear, size);
	for (size_t i = 1; i < count; i++) {
		int32_t key = before << 8 | indices[i];
		uint32_t at = ((uint32_t)key * 2654435761u) >> 19;
		while (keys[at] >= 0 && keys[at] != key)
			at = (at + 1) & (PLACES - 1);
		if (keys[at] == key) {
			before = codes[at];
			continue;
		}
		put_code(g, before, size);
		keys[at] = key;
		codes[at] = (uint16_t)next;
		if (next == 1 << size)
			size++;
		if (++next == CODES) {
			put_code(g, clear, size);
			memset(keys, -1, sizeof keys);
			next = clear + 2;
			size = color_bits + 1;
		}
		before = indices[i];
	}
	put_code(g, before, size);
	// Whoever reads it has as many codes by now as were made here, one more than at any time before.
	if (next == 1 << size)
		size++;
	put_code(g, clear + 1, size);
	if (g->bit_count)
		put_code(g, 0, 8 - g->bit_count);
	if (g->block_size) {
		put_byte(g, g->block_size);
		put(g, g->block, (size_t)g->block_size);
		g->block_size = 0;
	}
	put_byte(g, 0);
}

static struct seen *slot_of(struct seen *slots, uint32_t key) {
	uint32_t at = (key * 2654435761u) >> 15;
	while (slots[at].is_used && slots[at].key != key)
		at = (at + 1) & (SLOTS - 1);
	return slots + at;
}

// Once there are more colors than MOST_COLORS, the lowest bit that still counted doesn't any more.
static int count_less_exactly(struct gif *g) {
	struct seen *slots = calloc(SLOTS, sizeof *slots);
	if (!slots)
		return 0;
	g->used = 0;
	for (int i = 0; i < SLOTS; i++) {
		struct seen *from = g->slots + i, *to;
		if (!from->is_used)
			continue;
		to = slot_of(slots, from->key >> 1 & 0x7F7F7F);
		if (!to->is_used) {
			to->is_used = 1;
			to->key = from->key >> 1 & 0x7F7F7F;
			g->used++;
		}
		to->count += from->count;
		for (int c = 0; c < 3; c++)
			to->sum[c] += from->sum[c];
	}
	free(g->slots);
	g->slots = slots;
	g->shift++;
	return 1;
}

static uint32_t key_of(const unsigned char *pixel, int shift) {
	return (uint32_t)(pixel[0] >> shift) << 16 | (uint32_t)(pixel[1] >> shift) << 8 | (uint32_t)(pixel[2] >> shift);
}

// Whether the frame before is left to show here: nothing is to be seen, or the same as before.
static int is_left(const unsigned char *pixel, const unsigned char *before) {
	return pixel[3] < 128 || (before && before[3] >= 128 && pixel[0] == before[0] && pixel[1] == before[1] && pixel[2] == before[2]);
}

static int compare_axis;
static int compare(const void *a, const void *b) {
	double one = ((const struct point *)a)->at[compare_axis], other = ((const struct point *)b)->at[compare_axis];
	return one < other ? -1 : one > other;
}

static void measure(struct box *box, const struct point *points) {
	double weight = 0, sum[3] = { 0, 0, 0 }, squares[3] = { 0, 0, 0 };
	for (int i = box->from; i < box->to; i++) {
		weight += points[i].weight;
		for (int c = 0; c < 3; c++) {
			sum[c] += points[i].weight * points[i].at[c];
			squares[c] += points[i].weight * points[i].at[c] * points[i].at[c];
		}
	}
	box->spread = -1;
	for (int c = 0; c < 3 && box->to - box->from > 1; c++) {
		double spread = (squares[c] - sum[c] * sum[c] / weight) * WEIGHT[c];
		if (spread > box->spread) {
			box->spread = spread;
			box->axis = c;
		}
	}
}

static int closest(const unsigned char *colors, int count, const int *to) {
	int best = 0, least = INT_MAX;
	for (int k = 0; k < count; k++) {
		int r = to[0] - colors[3 * k], g = to[1] - colors[3 * k + 1], b = to[2] - colors[3 * k + 2];
		int far = WEIGHT[0] * r * r + WEIGHT[1] * g * g + WEIGHT[2] * b * b;
		if (far < least) {
			least = far;
			best = k;
		}
	}
	return best;
}

// Chooses up to `most` colors for the points: median cut, which halves the pixels of the group that is spread the widest until there
// are enough groups, and then k-means `passes` times, which gives each point to the closest color and moves each color to the middle
// of its points. Returns how many.
static int choose(struct point *points, int count, int most, int passes, unsigned char *colors) {
	struct box boxes[256];
	int made = 1;
	boxes[0].from = 0;
	boxes[0].to = count;
	measure(&boxes[0], points);
	while (made < most) {
		int widest = 0, cut;
		double half = 0, weight = 0;
		struct box *box;
		for (int k = 1; k < made; k++)
			if (boxes[k].spread > boxes[widest].spread)
				widest = k;
		box = &boxes[widest];
		if (box->spread <= 0)
			break;
		compare_axis = box->axis;
		qsort(points + box->from, (size_t)(box->to - box->from), sizeof *points, compare);
		for (int i = box->from; i < box->to; i++)
			half += points[i].weight / 2;
		for (cut = box->from; cut < box->to - 2 && weight + points[cut].weight < half; cut++)
			weight += points[cut].weight;
		cut++;
		boxes[made].from = cut;
		boxes[made].to = box->to;
		box->to = cut;
		measure(box, points);
		measure(&boxes[made++], points);
	}
	for (int k = 0; k < made; k++) {
		double weight = 0, sum[3] = { 0, 0, 0 };
		for (int i = boxes[k].from; i < boxes[k].to; i++) {
			weight += points[i].weight;
			for (int c = 0; c < 3; c++)
				sum[c] += points[i].weight * points[i].at[c];
		}
		for (int c = 0; c < 3; c++)
			colors[3 * k + c] = (unsigned char)(sum[c] / weight + 0.5);
	}
	for (int pass = 0; pass < passes && made > 1; pass++) {
		static double weights[256], sums[256][3];
		memset(weights, 0, sizeof weights);
		memset(sums, 0, sizeof sums);
		for (int i = 0; i < count; i++) {
			int to[3] = { (int)points[i].at[0], (int)points[i].at[1], (int)points[i].at[2] };
			int k = closest(colors, made, to);
			weights[k] += points[i].weight;
			for (int c = 0; c < 3; c++)
				sums[k][c] += points[i].weight * points[i].at[c];
		}
		for (int k = 0; k < made; k++)
			for (int c = 0; c < 3 && weights[k] > 0; c++)
				colors[3 * k + c] = (unsigned char)(sums[k][c] / weights[k] + 0.5);
	}
	return made;
}

// Gives each pixel of the rectangle the closest color, and spreads what is missing to its neighbors that come later
// (Floyd-Steinberg), in rows that go right and left in turn. strength: how much of it, of 256.
static void dither(struct gif *g, int x0, int y0, int w, int h, const unsigned char *colors, int count, int left, int strength) {
	const unsigned char *before = g->has_shown && !g->is_cleared ? g->shown : NULL;
	int *row = g->errors, *below = g->errors + 3 * (w + 2);
	// Where a picture's colors lie outside of the chosen ones, what is missing adds up without end and comes out as specks further
	// on. So a pixel is moved by no more than about as far as the colors are apart: 16 of 255 for 256 colors, more for fewer.
	int most = 4096 / count < 128 ? 4096 / count : 128;
	memset(g->near, -1, sizeof *g->near << 18);
	memset(g->errors, 0, sizeof *g->errors * 6 * ((size_t)w + 2));
	for (int y = 0; y < h; y++) {
		int step = y & 1 ? -1 : 1;
		int *swap;
		for (int x = step > 0 ? 0 : w - 1; x >= 0 && x < w; x += step) {
			size_t at = 4 * ((size_t)(y0 + y) * (size_t)now.width + (size_t)(x0 + x));
			const unsigned char *pixel = g->waiting + at;
			int *error = row + 3 * (x + 1), to[3], place, chosen;
			if (is_left(pixel, before ? before + at : NULL)) {
				g->indices[(size_t)y * (size_t)w + (size_t)x] = (unsigned char)left;
				continue;
			}
			for (int c = 0; c < 3; c++) {
				int more = error[c] * strength / 4096;
				more = more > most ? most : more < -most ? -most : more;
				to[c] = pixel[c] + more;
				to[c] = to[c] < 0 ? 0 : to[c] > 255 ? 255 : to[c];
			}
			place = to[0] >> 2 << 12 | to[1] >> 2 << 6 | to[2] >> 2;
			if (g->near[place] < 0)
				g->near[place] = (int16_t)closest(colors, count, to);
			chosen = g->near[place];
			g->indices[(size_t)y * (size_t)w + (size_t)x] = (unsigned char)chosen;
			for (int c = 0; c < 3; c++) {
				int missing = to[c] - colors[3 * chosen + c];
				error[3 * step + c] += 7 * missing;
				below[3 * (x + 1 - step) + c] += 3 * missing;
				below[3 * (x + 1) + c] += 5 * missing;
				below[3 * (x + 1 + step) + c] += missing;
			}
		}
		swap = row, row = below, below = swap;
		memset(below, 0, sizeof *below * 3 * ((size_t)w + 2));
	}
}

static void put_first(struct gif *g, int is_animation) {
	static const char loop[] = "\x21\xFF\x0BNETSCAPE2.0\x03\x01", icc[] = "\x21\xFF\x0BICCRGBG1012", xmp[] = "\x21\xFF\x0BXMP DataXMP";
	put(g, "GIF89a", 6);
	put_two(g, now.width);
	put_two(g, now.height);
	put_byte(g, 0xF0 | (g->first_bits - 1));
	put_two(g, 0);
	put(g, g->first, (size_t)3 << g->first_bits);
	// Programs take this number as how often it's played again, and none as once.
	if (is_animation && now.loops != 1) {
		put(g, loop, sizeof loop - 1);
		put_two(g, now.loops ? now.loops - 1 : 0);
		put_byte(g, 0);
	}
	// https://www.color.org/specification/ICC.1-2022-05.pdf, B.6
	if (now.icc.size) {
		put(g, icc, sizeof icc - 1);
		put_in_blocks(g, now.icc.at, now.icc.size);
	}
	// XMP Specification Part 3, 1.1.2: it isn't in blocks, so a program that doesn't know it takes its bytes for their lengths, and
	// the 258 bytes after it lead any such reading to their end. A zero byte in it would end it early.
	if (now.xmp.size && !memchr(now.xmp.at, 0, now.xmp.size)) {
		put(g, xmp, sizeof xmp - 1);
		put(g, now.xmp.at, now.xmp.size);
		put_byte(g, 1);
		for (int i = 255; i >= 0; i--)
			put_byte(g, i);
		put_byte(g, 0);
	}
}

// Writes the frame that waits. after: what becomes of it when the next one comes, 1: it stays, 2: it's cleared, 0: nothing follows.
static void gif_picture(struct gif *g, int after, int is_animation) {
	const unsigned char *before = g->has_shown && !g->is_cleared ? g->shown : NULL;
	int width = now.width, height = now.height, x0 = 0, y0 = 0, w = width, h = height;
	int has_left = 0, count = 0, bits = 1, left, is_own = 1, hundredths = 0;
	int most = 16 + 240 * now.quality / 100;
	unsigned char colors[768];
	unsigned char *swap;

	// A frame that is cleared afterwards has to cover everything, as only what it covers is.
	if (before && after != 2) {
		int x1 = -1, y1 = -1;
		x0 = width, y0 = height;
		for (int y = 0; y < height; y++)
			for (int x = 0; x < width; x++) {
				size_t at = 4 * ((size_t)y * (size_t)width + (size_t)x);
				if (!is_left(g->waiting + at, before + at)) {
					x0 = x < x0 ? x : x0, x1 = x > x1 ? x : x1;
					y0 = y < y0 ? y : y0, y1 = y;
				}
			}
		if (x1 < 0)
			x0 = y0 = x1 = y1 = 0;
		w = x1 - x0 + 1, h = y1 - y0 + 1;
	}

	memset(g->slots, 0, sizeof *g->slots * SLOTS);
	g->shift = g->used = 0;
	{
		struct seen *last = NULL;
		uint32_t last_key = 0;
		for (int y = y0; y < y0 + h && !g->failed; y++)
			for (int x = x0; x < x0 + w; x++) {
				size_t at = 4 * ((size_t)y * (size_t)width + (size_t)x);
				const unsigned char *pixel = g->waiting + at;
				uint32_t key;
				if (is_left(pixel, before ? before + at : NULL)) {
					has_left = 1;
					continue;
				}
				key = key_of(pixel, g->shift);
				if (!last || key != last_key) {
					last = slot_of(g->slots, key);
					last_key = key;
					while (!last->is_used && g->used == MOST_COLORS && !g->failed) {
						g->failed = !count_less_exactly(g);
						key = last_key = key_of(pixel, g->shift);
						last = slot_of(g->slots, key);
					}
					if (g->failed)
						break;
					if (!last->is_used) {
						last->is_used = 1;
						last->key = key;
						g->used++;
					}
				}
				last->count++;
				for (int c = 0; c < 3; c++)
					last->sum[c] += pixel[c];
			}
	}
	if (g->failed)
		return;
	if (has_left && most > 255)
		most = 255;

	if (g->shift == 0 && g->used <= most) {
		// Each color has a place of its own, so the frame is exact.
		for (int i = 0; i < SLOTS; i++)
			if (g->slots[i].is_used) {
				g->slots[i].index = count;
				colors[3 * count] = (unsigned char)(g->slots[i].key >> 16);
				colors[3 * count + 1] = (unsigned char)(g->slots[i].key >> 8);
				colors[3 * count + 2] = (unsigned char)g->slots[i].key;
				count++;
			}
		if (g->written) {
			int found = 0;
			for (int i = 0; i < count; i++)
				for (int k = 0; k < g->first_count; k++)
					if (!memcmp(colors + 3 * i, g->first + 3 * k, 3)) {
						found++;
						break;
					}
			if (found == count && (!has_left || g->first_count < 1 << g->first_bits)) {
				is_own = 0;
				for (int i = 0; i < SLOTS; i++)
					for (int k = 0; g->slots[i].is_used && k < g->first_count; k++)
						if ((g->slots[i].key >> 16) == g->first[3 * k] && (g->slots[i].key >> 8 & 255) == g->first[3 * k + 1] &&
						    (g->slots[i].key & 255) == g->first[3 * k + 2])
							g->slots[i].index = k;
				count = g->first_count;
			}
		}
		left = count;
		for (int y = 0; y < h; y++)
			for (int x = 0; x < w; x++) {
				size_t at = 4 * ((size_t)(y0 + y) * (size_t)width + (size_t)(x0 + x));
				const unsigned char *pixel = g->waiting + at;
				g->indices[(size_t)y * (size_t)w + (size_t)x] =
					(unsigned char)(is_left(pixel, before ? before + at : NULL) ? left : slot_of(g->slots, key_of(pixel, 0))->index);
			}
	} else {
		int points = 0;
		for (int i = 0; i < SLOTS; i++)
			if (g->slots[i].is_used) {
				g->points[points].weight = (double)g->slots[i].count;
				for (int c = 0; c < 3; c++)
					g->points[points].at[c] = (double)g->slots[i].sum[c] / (double)g->slots[i].count;
				points++;
			}
		count = choose(g->points, points, most, now.effort / 2, colors);
		left = count;
		dither(g, x0, y0, w, h, colors, count, left, now.quality * 256 / 100);
	}

	if (!g->written) {
		memset(g->first, 0, sizeof g->first);
		memcpy(g->first, colors, 3 * (size_t)count);
		g->first_count = count;
		while (1 << bits < count + has_left)
			bits++;
		g->first_bits = bits;
		put_first(g, is_animation);
		is_own = 0;
	} else if (is_own) {
		while (1 << bits < count + has_left)
			bits++;
	} else {
		bits = g->first_bits;
	}

	if (is_animation) {
		// Rounded, and what that leaves is made up for by the frames after it.
		int ms = g->waiting_ms + g->late_ms;
		hundredths = (ms + 5) / 10;
		hundredths = hundredths > 65535 ? 65535 : hundredths;
		g->late_ms = hundredths < 2 || hundredths == 65535 ? 0 : ms - 10 * hundredths;
		hundredths = hundredths < 2 ? 2 : hundredths;
	}
	put(g, "\x21\xF9\x04", 3);
	put_byte(g, after << 2 | has_left);
	put_two(g, hundredths);
	put_byte(g, has_left ? left : 0);
	put_byte(g, 0);
	put_byte(g, 0x2C);
	put_two(g, x0);
	put_two(g, y0);
	put_two(g, w);
	put_two(g, h);
	put_byte(g, is_own ? 0x80 | (bits - 1) : 0);
	if (is_own) {
		static const unsigned char none[768];
		put(g, colors, 3 * (size_t)count);
		put(g, none, 3 * (((size_t)1 << bits) - (size_t)count));
	}
	put_packed(g, g->indices, (size_t)w * (size_t)h, bits < 2 ? 2 : bits);

	swap = g->shown, g->shown = g->waiting, g->waiting = swap;
	g->has_shown = 1;
	g->has_waiting = 0;
	g->is_cleared = after == 2;
	g->written++;
}

static int gif_begin(void) {
	size_t pixels = (size_t)now.width * (size_t)now.height;
	struct gif *g = now.gif = calloc(1, sizeof *g);
	if (!g)
		return WRITE_MEMORY;
	g->shown = malloc(4 * pixels);
	g->waiting = malloc(4 * pixels);
	g->indices = malloc(pixels);
	g->slots = malloc(SLOTS * sizeof *g->slots);
	g->points = malloc(MOST_COLORS * sizeof *g->points);
	g->near = malloc(sizeof *g->near << 18);
	g->errors = malloc(sizeof *g->errors * 6 * ((size_t)now.width + 2));
	return g->shown && g->waiting && g->indices && g->slots && g->points && g->near && g->errors ? 0 : WRITE_MEMORY;
}

static int gif_frame(const unsigned char *pixels, int ms) {
	struct gif *g = now.gif;
	size_t count = (size_t)now.width * (size_t)now.height;
	if (g->has_waiting) {
		// It can only stay if the next one hides it or shows it everywhere, as a frame can't make transparent what is there.
		int after = 1;
		for (size_t i = 0; i < count && after == 1; i++)
			if (pixels[4 * i + 3] < 128 && g->waiting[4 * i + 3] >= 128)
				after = 2;
		gif_picture(g, after, 1);
	}
	memcpy(g->waiting, pixels, 4 * count);
	g->waiting_ms = ms;
	g->has_waiting = 1;
	return g->failed ? WRITE_MEMORY : 0;
}

static int gif_end(void) {
	struct gif *g = now.gif;
	gif_picture(g, 0, now.frames > 1);
	put_byte(g, 0x3B);
	if (g->failed)
		return WRITE_MEMORY;
	now.file = g->out;
	now.size = g->size;
	g->out = NULL;
	return 0;
}

static int format_of(const char *format) {
#ifdef WRITE_WEBP
	if (!strcmp(format, "webp"))
		return WEBP;
#endif
#ifdef WRITE_AVIF
	if (!strcmp(format, "avif"))
		return AVIF;
#endif
	return strcmp(format, "gif") ? NONE : GIF;
}

const char *write_version(void) {
	return "write-1";
}

int write_has(const char *format) {
	return format_of(format) != NONE;
}

int write_begin(const char *format, int width, int height, int quality, int effort, int loops) {
	int kind = format_of(format), code = 0;
	int most = kind == WEBP ? 16383 : kind == AVIF ? 32768 : 65535;
	drop();
	if (kind == NONE)
		return WRITE_UNKNOWN;
	if (width < 1 || height < 1 || width > most || height > most || quality < 0 || quality > 101 || effort < 0 || effort > 10 || loops < 0 ||
	    loops > 65535)
		return WRITE_SIZE;
	// As many pixels as programs that read AVIF take by default (AVIF_DEFAULT_IMAGE_SIZE_LIMIT).
	if ((kind == GIF && quality > 100) || (kind == AVIF && (long long)width * height > 1 << 28) || (size_t)width > SIZE_MAX / 4 / (size_t)height)
		return WRITE_SIZE;
	now.format = kind;
	now.stage = OPEN;
	now.width = width;
	now.height = height;
	now.quality = quality;
	now.effort = effort;
	now.loops = loops;
#ifdef WRITE_AVIF
	if (kind == AVIF)
		code = avif_begin();
#endif
	if (kind == GIF)
		code = gif_begin();
	return code ? fail(code) : 0;
}

static int keep(struct bytes *kept, const unsigned char *bytes, size_t size) {
	if (now.stage != OPEN || now.frames)
		return fail(WRITE_ORDER);
	if (size > MOST)
		return fail(WRITE_SIZE);
	free(kept->at);
	kept->at = NULL;
	kept->size = 0;
	if (size) {
		kept->at = malloc(size);
		if (!kept->at)
			return fail(WRITE_MEMORY);
		memcpy(kept->at, bytes, size);
		kept->size = size;
	}
	return 0;
}

int write_profile(const unsigned char *icc, size_t size) {
	return keep(&now.icc, icc, size);
}

int write_exif(const unsigned char *exif, size_t size) {
	if (size && now.stage == OPEN && !now.frames && (size < 8 || (memcmp(exif, "II*\0", 4) && memcmp(exif, "MM\0*", 4))))
		return fail(WRITE_FAILED);
	return keep(&now.exif, exif, size);
}

int write_xmp(const unsigned char *xmp, size_t size) {
	return keep(&now.xmp, xmp, size);
}

int write_frame(const unsigned char *pixels, size_t size, int duration_ms) {
	int code = WRITE_UNKNOWN;
	if (now.stage != OPEN)
		return fail(WRITE_ORDER);
	if (size != 4 * (size_t)now.width * (size_t)now.height || duration_ms < 0)
		return fail(WRITE_SIZE);
	if (now.frames == 0)
		now.first_ms = duration_ms;
#ifdef WRITE_WEBP
	if (now.format == WEBP)
		code = webp_frame(pixels, duration_ms);
#endif
#ifdef WRITE_AVIF
	if (now.format == AVIF)
		code = avif_frame(pixels, duration_ms);
#endif
	if (now.format == GIF)
		code = gif_frame(pixels, duration_ms);
	if (code)
		return fail(code);
	now.frames++;
	return 0;
}

long long write_end(void) {
	int code = WRITE_UNKNOWN;
	if (now.stage != OPEN || !now.frames)
		return fail(WRITE_ORDER);
#ifdef WRITE_WEBP
	if (now.format == WEBP)
		code = webp_end();
#endif
#ifdef WRITE_AVIF
	if (now.format == AVIF)
		code = avif_end();
#endif
	if (now.format == GIF)
		code = gif_end();
	if (code)
		return fail(code);
	now.stage = ENDED;
	return (long long)now.size;
}

int write_take(unsigned char *out, size_t room) {
	if (now.stage != ENDED)
		return fail(WRITE_ORDER);
	if (room < now.size)
		return fail(WRITE_SIZE);
	memcpy(out, now.file, now.size);
	drop();
	return 0;
}
