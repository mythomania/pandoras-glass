// tools/comb.c, which is in libffmpeg.so besides FFmpeg.
#ifndef COMB_H
#define COMB_H

#include "libavutil/frame.h"

/**
 * An interlaced picture has two halves of different moments, one in the even and one in the odd lines. This gives one of
 * them as a whole picture: its own lines as they are, and those between them calculated from the lines around, also from
 * those of the pictures before and after it.
 *
 * @param before the picture before it, or picture itself if there is none
 * @param after the picture after it, or picture itself if there is none
 * @param is_second 0 for the half that is seen first, 1 for the other one
 * @return a new frame, to be freed with av_frame_free(). If picture isn't interlaced, it has the same bytes. NULL if there
 *         isn't enough memory, if the three aren't of the same size and format, or if it can't be done for this format
 */
AVFrame *comb_remove(const AVFrame *before, const AVFrame *picture, const AVFrame *after, int is_second);

#endif
