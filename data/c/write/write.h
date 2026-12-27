// Pictures to files: WebP (libwebp), AVIF (libavif with libaom) and GIF (tools/write.c itself). It only calculates: it opens nothing and starts no threads.
//
// One file is made at a time: begin, then profile/exif/xmp if there are any, then one frame for a still picture or several for an animation, then end, then take.
// Every function returns a negative number if it fails: WRITE_UNKNOWN (-1) the format isn't in this build, WRITE_SIZE (-2) a size or number is out of range,
// WRITE_MEMORY (-3), WRITE_FAILED (-4) the encoder refused, WRITE_ORDER (-5) called out of order. After a failure, begin starts anew.
// Whatever fails also forgets the file that was being made. Any number and any bytes can be given: what can't be used fails.
#include <stddef.h>

#define WRITE_UNKNOWN (-1)
#define WRITE_SIZE (-2)
#define WRITE_MEMORY (-3)
#define WRITE_FAILED (-4)
#define WRITE_ORDER (-5)

// "write-1"; another number as soon as anything here changes
const char *write_version(void);
// 1 or 0. Formats: "webp", "avif", "gif"
int write_has(const char *format);

// Begins a file, and forgets one that was being made. width, height: at least 1, and at most 16383 for webp, 65535 for gif, 32768 with at most 2^28 pixels for avif.
// quality: 0 (smallest) to 100 (closest), or 101: exact, where the format can be (webp, avif; gif is exact only if a frame has at most 256 colors, so 101 is refused for it: WRITE_SIZE).
//   For gif, it's how many colors a frame has, from 16 to 256, and how much of the difference to them is spread over the pixels around (dithering): nothing at 0, all at 100.
// effort: 0 (fast) to 10 (smallest file), mapped to each encoder's own speed setting: webp's method 0 to 6, libaom's speed 9 to 0, and for gif how often the colors are refined.
// loops: for animations, how often it plays, 0: forever; at most 65535.
int write_begin(const char *format, int width, int height, int quality, int effort, int loops);

// These three are copied, and come after begin and before the first frame. A size of 0 takes back what was given. Each has at most 2^30 bytes.
// What a format can't hold is dropped: gif has no EXIF, and no XMP with a zero byte in it.
// The ICC profile the pixels are in; without it they're sRGB.
int write_profile(const unsigned char *icc, size_t size);
// As in a TIFF file, without "Exif\0\0": it begins with "II*\0" or "MM\0*", otherwise WRITE_FAILED. Its orientation is about the pixels as they are given; avif gets it as its own rotation, too (irot, imir), which is what programs go by there.
int write_exif(const unsigned char *exif, size_t size);
int write_xmp(const unsigned char *xmp, size_t size);

// pixels: 8 bits each of red, green, blue, alpha, not multiplied by alpha, row after row, 4 * width * height bytes, which size has to be. They are copied.
// duration_ms: how long an animation shows it, 0 or more; ignored for a still. What a format can't say is brought to what it can: gif counts in 1/100 s, and at
// least 2 of them, as programs show anything shorter slowly; webp has at most 2^24 - 1 ms for a frame; avif has at least 1 ms. More than 2^31 - 1 ms in all is WRITE_SIZE for webp.
// Alpha is kept as it is by webp, with the quality of the colors by avif, and as 1 bit by gif: below 128 is transparent, everything else opaque.
int write_frame(const unsigned char *pixels, size_t size, int duration_ms);
// Makes the file of the frames, at least one. Returns the size of the file in bytes.
long long write_end(void);
// Copies the file there and forgets it; room must be at least what write_end said. Returns 0.
int write_take(unsigned char *out, size_t room);
