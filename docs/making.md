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
pixel at distance i is the integral of the Gaussian from i - 1/2 to i + 1/2, and not its value at i. For 0.5 px, the middle weight is 0.683
so, and 0.787 by the values. The programs differ most in this. "Radius" isn't used, as it means the deviation, twice that, or where the kernel ends.

**Resized**: each new pixel is a weighted mean of the old ones. The kernel ("lanczos3" or "triangle") is as wide as it is for the larger of the two
pixels, and its weights sum up to 1. With "nearest", each new pixel is the old one that its middle is in. That, flipping, quarter turns and moving by whole px
only copy, so no painter is asked for them.

**Turned** by an angle: around the middle, by the four nearest pixels (bilinear). By quarters nothing is calculated.

**Laid** over: Porter and Duff's "over"; the blends are those of W3C's Compositing and Blending Level 1.
**Mixed**: from * (1 - share) + to * share. With a mask, the share is multiplied by how light and opaque the mask is there. This one operation is a
crossfade, a change of only a part (`to` is the changed one, the mask says where) and a change for some time (the share is 1 only then).

**Noise**: independent for each pixel and normally distributed. Two painters needn't have the same numbers, only the same distribution; one painter has the
same ones again for the same seed. It's made in squares of 1024 px, so that a place has the same whatever part is painted. **Written** text: the outlines of
the font, where each pixel is covered as much as its area is. Letters stand where the font's own widths and kerning put them, not on whole px.

**Sounds** add up without being made quieter. Channels: one goes to all, several become their mean; every other way is a "rearranged" with its shares.
**Resampled**, which happens by itself where rates differ: what is below 0.9 of half the slower rate stays within 0.001, and what is above half of it is gone
within 0.001. **Filtered**: a Butterworth filter of the second order through the bilinear transform, which begins with
silence at 0. **Stretched**: slower or faster with the same pitch; how is left open, so only length and pitch are promised. It's made in blocks of
10 seconds that begin at the same places whatever part is wanted.

## How exact

Tests compare what can be seen: colors times opacity, and the opacity. **The limit for a step is 1/255, the smallest step of a screen with 8 bits**: two results
within that look the same there. Each painter says how far off it can be (`most_off`), and the tests hold it to that, in 255ths:

| | allowed | measured [T] | |
|---|---|---|---|
| our own | 0.004 | 0.004 | rounding to 16 bits (which the tests add for all) |
| ImageMagick | 0.008 | 0.006 | |
| FFmpeg | 0.2 | 0.18 | in the dark, one of the 65535 steps of light is 13 of sRGB, and resizing has half of them |
| libvips | 0.02 | 0.016 | it refuses sizes whose places aren't multiples of 1/64 px, where it is up to 7 off |
| GraphicsMagick | 2 | 1.4 | it's built with 8 bits, and rounds each pass. It can't mix light so, and refuses blurs below 1 px (2.5 off) |

- **Letters** are the exception, as each program rounds outlines in its own way: they may be 0.1 px beside where they belong, which is up to 25 of 255 at an edge. ImageMagick
  and FFmpeg put letters on whole px, so they draw up to 16 times as large, and that is averaged. libvips and GraphicsMagick don't write: the first takes its
  fonts from the system, the second has no kerning.
- If a program's own way is too far off, its impl doesn't use it: FFmpeg's `gblur` is up to 19 of 255 off [T], so the impl uses `convolution` with the
  weights from above.
- **Sounds**: 1e-6 of the largest sample, and 2e-6 for FFmpeg, which is less than a step of 16 bits (1.5e-5) even after ten steps. Loudness within 0.01 LU of ours, and ours within
  the 0.1 LU that EBU Tech 3341 allows.

## Files

- **PictureOpener, FilmOpener**: a File of any Folder becomes Pictures or a Film. What a file says about itself (title, EXIF) is told as it is. Programs and libraries
  only read files of the disk, so all of it is copied to a folder of one's own first.
- **PictureSaver**: an Image becomes the content of a file. The numbers that encoders call quality mean something else in each, so the quality is said as what comes
  out: every pixel exactly, at most so many bytes, or at least that alike. The last two are found by halving: 7 tries.
- **FilmSaver**: a Film goes into a Folder, as only there is room for it. Exactly, at most so many bytes, or about so many bits a second. "Alike" isn't there, as it would
  take encoding the film many times.
- **FilmCutter** works on files, and encodes nothing again. That's only possible from some pictures on, so it takes in what lies before, and tells which time it
  really became. It ends before such a picture, too: so whatever was cut can be joined.
- **What a format can't keep is told as a loss.** FFmpeg silently leaves out names that a format doesn't have, so the saver reads what is really in the file.

## Finding something out

**SoundFinder, PictureFinder, SceneFinder.** The result is numbers, times and frames, each with a definition that somebody else wrote down where there is one:
loudness by ITU-R BS.1770-5, how alike pictures look by Wang's structural similarity. They're three interfaces, as no program here has all.

- **Silence**: every sample of all channels is at most this large, for at least that long.
- **Border**: what differs from a color by more than a tolerance is inside.
- **Scene change**: a picture differs from the one before by d, the mean over all pixels, and the one before from the one before that by e. The number is the smaller of d and |d - e|, so
  that quick movement isn't one cut after the other. A fade isn't found.

## What is there only now

**Live** is a camera, a microphone, a screen or a stream: `follow` calls with each picture and each piece of sound, with times that are the same for both. `live.newest`
makes a PictureSource of it whose picture is always the newest one. So a camera is blurred, framed and laid over something like a photo. `live.keep` makes a Film of it.

## Playing

**Player**: what is heard is the clock, and pictures that would come too late are left out. `own_player` plays any Film while it's painted and mixed, also one that
was just cut together. A film of a file has `opened.start_player` if its opener has a better one: `film.player` reads ahead, and goes to places sooner.

## Written down

`media.saved` writes a Film with all operations in it as JSON, and reads it, also from strangers. What was given isn't in it, only the name that the caller
has for it.
