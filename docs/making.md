# Editing images, sound and videos

The editing interfaces in `lua/media/`. Playback and decoding with FFmpeg in a sandboxed process are in media.md. Measurements are for ImageMagick 7.1.2 (Q16 HDRI), GraphicsMagick 1.3.49 (Q8), FFmpeg 9.0.2 and libvips 8.18.7.

## Model

Edits are non-destructive. An `ImageComposition` is a value that describes its operations down to the sources: `{ discriminator = "blurred", input = photo, standard_deviation_px = 4 }`. A `SoundComposition` works the same way. A `VideoComposition` is a table with an image that changes over time, sound tracks, subtitle tracks, chapters and metadata.
Videos that were opened and videos that were edited have the same type.

- **An ImageComposition maps positions to colors.** Photos have `ImageBounds`; colors, gradients, noise and text are unbounded until they're cropped. Lengths are in the composition's own pixels. Rendering at a larger `scale` keeps text, gradients and SVG sharp.
- **A SoundComposition maps time to amplitude.** It gets a sample rate and channels only when it's mixed.
- **Animated numbers** are an `AnimatedNumber`: a number or keyframes. They're resolved before rendering, so renderers only handle still images.
- Sources are the actual objects, not names or paths. `media.saved_projects` serializes a video as JSON, with names for the sources supplied by the caller. It can also read untrusted JSON. The JSON has names of its own, which don't change when names in the code do.
- Per-pixel calculations are a `Formula`, which is a value, because functions couldn't be serialized.

`rendering.render_image` evaluates an ImageComposition step by step. Each step is done by a `StepRenderer`, and `rendering.create_combined_renderer(event_loop, renderers)` creates one that uses the first renderer that supports a step. `find_unsupported_reason(step)` returns why a renderer can't. A `StepMixer` does the same for sounds. Steps aren't combined into one command, so each step with an external program
costs a process (20 to 60 ms), for every frame of a video.

## Definitions of the operations

Implementations must match these, and the tests check them.

- **Pixels** between steps are sRGB with straight alpha, 16 bits per channel, clamped to 0..1. So wide-gamut and HDR colors are lost, which openers report.
- **Color mixing** (blur, resize, compositing) is done in linear light (IEC 61966-2-1) with premultiplied alpha. `mixing_space = "sRGB"` uses the encoded values instead, as CSS does.
- **Edges** are extended with the edge color, or with transparency for `edge_mode = "transparent"`. The bounds stay the same size, so enlarge them first for a shadow.
- **Blurred:** Gaussian with the given standard deviation. The weight at distance i is the integral of the Gaussian from i − ½ to i + ½, not its value at i. For 0.5 px, the center weight is 0.683 rather than 0.787. This is where programs differ most. We avoid "radius", which has several meanings.
- **Resized:** weighted mean with a "lanczos3" or "triangle" kernel, scaled to the larger of the two pixel sizes, with weights normalized to 1. "nearest" takes the pixel that contains the center.
- **Rotated:** around the center, bilinear. Flips, quarter turns, whole-pixel offsets and "nearest" are exact copies and don't need a renderer.
- **Overlaid:** Porter-Duff "over"; blend modes as in W3C Compositing and Blending Level 1.
- **Mixed:** from × (1 − share) + to × share. An optional mask multiplies the share by its luminance and opacity. This covers crossfades, local edits and temporary effects.
- **Noise:** normally distributed and independent per pixel. The same seed gives the same result with the same renderer, but not across renderers. It's generated in tiles of 1024 px, so it doesn't depend on the rendered area.
- **Text:** with exact area coverage and unrounded glyph positions from the font's advances and kerning.
- **Sounds** are added without normalization. Mono is copied to all channels; several channels are averaged to mono. Anything else needs "channels mapped".
- **Resampled:** below 0.9 of the lower Nyquist frequency within 0.001; above that Nyquist frequency attenuated to at most 0.001. **Filtered:** second-order Butterworth, bilinear transform. **Time-stretched:** only length and pitch are specified.

## Accuracy

Tests compare premultiplied color and alpha. The limit for one step is 1/255, one level of an 8-bit display. Each renderer declares its maximum error (`max_error`), which the tests enforce. In units of 1/255:

| | declared | measured | |
|---|---|---|---|
| ours | 0.004 | 0.004 | rounding to 16 bits |
| ImageMagick | 0.008 | 0.006 | |
| FFmpeg | 0.2 | 0.18 | quantized linear light in dark areas |
| libvips | 0.02 | 0.016 | refuses sizes whose positions aren't multiples of 1/64 px, where the error reaches 7 |
| GraphicsMagick | 2 | 1.4 | an 8-bit build. Refuses linear light and blurs below 1 px |

- Glyphs may be off by 0.1 px, up to 25/255 at an edge. ImageMagick and FFmpeg round glyphs to whole pixels, so they render at up to 16 times the size and downsample. libvips and GraphicsMagick aren't used for text (system fonts only; no kerning).
- FFmpeg's `gblur` is off by up to 19/255, so we use `convolution` with our own weights.
- Sound: within 1e-6 of full scale, 2e-6 for FFmpeg. Loudness is within 0.01 LU of ours, which is within the 0.1 LU that EBU Tech 3341 allows.

## Files

- **Files are untrusted.** Openers, savers, analyzers and the cutter only accept sandboxed programs (`linux.commands`): access to one file and an empty directory, no network, 4 GiB of memory, and a time limit of 10 minutes, longer for long videos. The memory limit is per process.
  References to other files or URLs in a video or SVG don't resolve. Only capturing live streams has network access.
- The file type is detected from its content, never by ImageMagick, which also accepts scripts.
- **ImageSaver** can keep EXIF and the color profile. Quality is specified by result: lossless, a maximum size, or a minimum similarity, because encoders' quality numbers aren't comparable. The last two use a binary search (7 encodes).
- **VideoSaver** has the same options and an average bitrate. For a minimum similarity, it searches with 8 one-second samples, encodes the video once, and checks the middle frames of the samples, so the guarantee covers only these.
  Audio quality isn't measured.
- **VideoCutter** cuts and joins without re-encoding. Cuts are only possible at certain frames, so it reports the actual times.
- **Metadata or features the format can't store are reported as losses.** FFmpeg drops unsupported tags silently, so the saver reads the written file to find out.

## Analysis

`SoundAnalyzer`, `ImageAnalyzer` and `SceneAnalyzer`:

- Loudness by ITU-R BS.1770-5. Similarity is SSIM, calculated for red, green, blue and alpha, of which the lowest counts; for gray alone, a recolored image would be rated identical.
- Silence: every sample of all channels is at most the threshold, for at least the given duration. Border: everything outside the area that differs from a color by more than the tolerance.
- Scene change: min(d, |d − e|), where d is the mean difference from the previous frame and e that between the two frames before. This avoids detecting fast motion as cuts. Fades aren't detected.

## Live sources and recording

`LiveMedia` is a camera, microphone, screen or stream. `live_media.create_latest_image_source` makes its latest frame usable in an ImageComposition. `live_media.record_to_memory` keeps a few seconds in memory.

`Recorder` writes a directory of short, complete files. A segment gets its final name only when it's fully on disk, so a crash or power failure costs at most the last segment. `recording.list_segments` lists them, and
`VideoCutter.join` joins them without re-encoding. Audio is lossless, because lossy encoders add silence at the ends, which would be audible between segments. If the encoder can't keep up, frames are dropped and reported, not queued without limit.

## Playback

`media.lua_composition_player` plays any VideoComposition while rendering it. Audio is the clock, and late frames are dropped. While the user scrubs, frames are finished one after the other, each for the current position, because restarting on every move would never finish one. For videos from files, prefer the `create_player` of the opened video if there is one: it reads ahead and seeks faster.

Logs (`*_observer.lua`) contain only the size of images, sounds and text, unless content is requested. `get_snapshot` is called for every frame, so exclude it by name if you don't want it in the log.
