# Pictures, sound and films: what is done with them

The interfaces of `lua/media/`, by the rules of `interfaces.md`. How files are decoded and played by FFmpeg in a locked process is in `media.md`.
What was tried is marked [T]; the numbers are of ImageMagick 7.1.2 (Q16 HDRI), GraphicsMagick 1.3.49 (Q8), FFmpeg 9.0.2 and libvips 8.18.7.

## What is changed is described, and done later

A `Picture` is a value: `{ is = "blurred", picture = photo, standard_deviation_px = 4 }`. What it is made of is in it, down to what was given or
is made from nothing. So the original stays, a blur can be another one tomorrow, a history has nothing special to do, and an operation that needs a
second picture simply has it. A `Sound` is the same, and a `Film` is a table with a Picture that changes with time, Sounds, subtitles, chapters and
what it says about itself. A film that was opened and one that was cut together are the same type.

- **A Picture is a color at every place of a plane.** Some have edges, a `Frame`: a photo, or whatever was framed. A color, a gradient, noise and a
  text go on for ever, until something frames them. Lengths are in px of the picture's own. Painting it `scale` times as large multiplies every length and
  only resizes what was given as pixels: letters, gradients and SVG stay sharp.
- **A Sound is a pressure at every time from 0 on**, without a rate or a number of channels until somebody mixes it.
- **Each number that may change with time is a `Value`**: a number, or points that it goes through. Before anything is painted, the time is put in. So
  whoever paints only knows pictures that stand still, and a film is painted by the same code as a photo.
- **What was given is the thing itself**, not its name or path. When a Picture is written down (`media.saved`), who writes it says what each is called,
  and who reads it says which one has that name. Where that is kept is their matter.
- **A calculation for each pixel is a `Formula`**, a value too, as a function couldn't be saved or handed to another program.

## Who does it

A `Painter` does a single step: an operation whose pictures are pixels already. `painting.paint` takes a Picture apart, asks for one step after the other, and
puts the results into the next. So each operation can have another painter, `painting.first_of(painters)` takes the first that can, and an impl is little
more than one command for each operation. `painter.why_not(step)` says beforehand, and without doing anything, why it can't. A `Mixer` is the same for
sounds.

The price is that nothing is joined into one command: each step of a program is a process, 20 to 60 ms. For a film, that's for each picture.

## What the operations mean

**Numbers.** Between steps, a pixel is red, green, blue and opacity, 16 bits each, as sRGB has them, and not multiplied by the opacity. What a step makes
outside of 0 to 1 is cut off there. So colors beyond sRGB and brighter than white are lost; what opens a file says so.

**Light.** What mixes colors, such as blurring, resizing or laying over, does it with light (sRGB's curve undone, IEC 61966-2-1), as a lens would. `mixing =
"sRGB"` mixes the numbers as they are stored, which is what CSS and most older programs do. Colors are multiplied by their opacity before, so that the color of
what can't be seen never shows.

**Edges.** Where an operation looks beyond the frame, the color at the edge goes on. `edges = "transparent"`: there is nothing. The frame stays as it is.
To let a shadow run out, frame it larger first.

**Blurred**: with a Gaussian of this standard deviation. A pixel is a square of one color; the result is taken at the middle of each. So the weight of the
pixel at distance i is the integral of the Gaussian from i - 1/2 to i + 1/2, and not its value at i. The programs differ most in this: for 0.5 px, the
second is up to 15 of 255 off [T]. "Radius" isn't used, as it means the deviation, twice that, or where the kernel ends.

**Resized**: each new pixel is a weighted mean of the old ones. The kernel ("lanczos3", "triangle" or "box") is as wide as it is for the larger of the two
pixels, and its weights sum up to 1.

**Turned** by an angle: around the middle, by the four nearest pixels (bilinear). By quarters nothing is calculated.

**Laid** over: Porter and Duff's "over"; the blends are those of W3C's Compositing and Blending Level 1.
**Mixed**: from * (1 - share) + to * share. With a mask, the share is multiplied by how light and opaque the mask is there. This one operation is a
crossfade, a change of only a part (`to` is the changed one, the mask says where) and a change for some time (the share is 1 only then).

**Noise**: independent for each pixel and normally distributed. Two painters needn't have the same numbers, only the same distribution; one painter has the
same ones again for the same seed. **Written** text: the outlines of the font, where each pixel is covered as much as its area is.

**Sounds** add up without being made quieter. **Filtered**: a Butterworth filter of the second order through the bilinear transform, which begins with
silence at 0. **Stretched**: slower or faster with the same pitch; how is left open, so only length and pitch are promised.

## How exact

Tests compare what can be seen: colors times opacity, and the opacity.

- **1/255, the smallest step of a screen with 8 bits, is the limit for each step.** Two results within that look the same there, and a stricter limit would
  only measure rounding.
- **GraphicsMagick is built with 8 bits per number here, so it rounds each pass.** Up to 2/255 are allowed for it, and it says so: `painter.most_off`. Light
  needs more than 8 bits (the darkest step in light is 13 steps of sRGB), so it can't mix light, and `why_not` says that.
- Letters are the exception: every program rounds outlines in its own way. See the tests for what is allowed there.
- If a program's own way is too far off, its impl doesn't use it: FFmpeg's `gblur` is up to 19 of 255 off [T], so the impl uses `convolution` with the
  weights from above (0.06).

## The other interfaces

- **PictureOpener, FilmOpener**: a File of any Folder becomes Pictures or a Film. What a file says about itself (title, EXIF) is told as it is.
- **PictureFinder, SoundFinder**: finding something out. The result is numbers, times and frames.
- **PictureSaver**: an Image becomes the content of a file. The numbers that encoders call quality mean something else in each, so the quality can be said as
  what comes out: exact, at most so many bytes, or at least that alike.
- **FilmSaver**: a Film goes into a Folder, as only there is room for it. **FilmCutter** cuts and joins files without encoding again, and tells where it
  really cut, as that is only possible at some pictures.
- What a format can't keep is told as a loss.
- **LivePictures, LiveSound**: a follower hears them as they come. `kept` ones are a Picture or a Sound.
- **FilmPlayer**: plays a Film.
