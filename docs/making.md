# Editing images, audio and video

The editing interfaces in `lua/media/`. Playback and sandboxed decoding are in [media.md](media.md).

## Editing model

- **Edits are non-destructive.** `ImageComposition`, `SoundComposition` and `VideoComposition` are values that describe operations on their sources, and `media.rendering` and `media.audio_mixing` calculate the result. Opened and edited videos have the same type.
- **Everything is a value,** including per-pixel calculations (`Formula`), because functions can't be serialized (`media.saved_projects`).
- **Each rendering step that uses an external program costs a process** (20 to 60 ms), in every video frame. Steps aren't combined into one command.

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

## Renderer and mixer accuracy

Tests compare premultiplied color and alpha. The limit for one image step is 1/255, one level of an 8-bit display. Each renderer and mixer declares its maximum error (`max_error`), which the tests enforce.

- **Exception:** GraphicsMagick, measured as an 8-bit build, is allowed 2/255 and refuses linear light and blurs below 1 px.
- **Glyphs** may be off by 0.1 px, up to 25/255 at an edge. ImageMagick and FFmpeg round glyphs to whole pixels, so they render larger and downsample. libvips and GraphicsMagick aren't used for text (system fonts only, no kerning).

## Opening and saving files

- **Files are untrusted,** so external programs run only in a sandbox (`media.media_tool_sandbox`): no network except to capture live streams, and a memory limit that applies per process.
- **Saving quality is given by result** (lossless, a maximum size or a minimum similarity), because encoders' quality numbers aren't comparable.
- **A video's minimum similarity** is checked on a few compared frames only, and audio quality isn't measured.
- **FFmpeg drops unsupported metadata tags silently,** so compare what was written when reporting losses.

## Recording and playback

- **A recording is a folder of short complete files,** so a crash or power failure costs at most the last one. Audio is lossless because lossy encoders add silence at the ends, which would be audible between segments. If the encoder can't keep up, frames are dropped and reported, not queued without limit.
- **For a video from a file,** use its own `create_player` where there is one: it reads ahead and seeks faster than `media.lua_composition_player`.
- **Logs** should contain only the size of images, sounds and text, unless content is requested. A player's `get_snapshot` is called for every frame, so exclude it from a log by name.
