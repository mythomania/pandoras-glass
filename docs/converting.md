# Converting between formats

A design, written December 27, 2026. Built so far: "Convert…" for a picture that is open, and for many pictures at once (section 9). The user's words on it: "jpeg png etc... idk? some of it might be format conversion which we might want? ezgif, ffmpeg, magick, handbrake, batch conversion (automation)", and from the question list "converting: would be neat to ahve". Automation "probably would need a 'dsl' via interpreter pattern or something" and isn't designed here; section 6 says what this design leaves open for it.

Everything below was concluded by an LLM. The questions that depend on what the user wants are in section 8, each with what would be taken meanwhile.

## 1. What other programs do

Looked up in their documentation, forums and bug trackers. "Not found" means no source was found, not that the program lacks it.

| | Shown at first | Many at once | Existing output | Stop and failures | Result before writing |
|---|---|---|---|---|---|
| **ezgif** | per tool: for video to GIF start, end, size, FPS, method, quality | a reduced "local batch mode", ZIP download | (downloads) | not found; 200 MB and 2,000 frames at most, 5 s if no times are set | the result with its size, after converting |
| **FFmpeg** command | nothing; defaults apply silently | shell loops | asks, `-y` overwrites, `-n` exits | a stats line; Ctrl+C leaves a partial file, an MP4 without its index can't be played | none |
| **ImageMagick** | nothing; flags | `mogrify` | overwritten silently; `mogrify` overwrites the originals unless the format changes | errors per file on stderr | none |
| **HandBrake** | a preset ("Fast 1080p30"); all else in seven tabs | a queue; each job freezes its settings when added | automatic names; users report repeated overwrite prompts | per job and queue, an activity log; reports of half-written files marked done | encodes and plays some seconds; no size |
| **Squoosh** | format and quality; resize and advanced per format behind toggles | none | (downloads) | not found | original and result side by side with a divider, real size and percent |
| **XnConvert** | tabs: Input, Actions, Output, Status | the batch is the unit, one setting for all; names from a template | Ask, Replace, Skip or Rename | a status tab | not confirmed |
| **Shutter Encoder** | one "function" (a target codec or an operation such as "Cut without re-encoding", "Rewrap"), then a panel per function | a list with one function; a queue; watch folders; name with prefix, suffix, variables | not documented; a user reports silent overwriting | a status and a console log; "delete source" only after success | experimental |
| **Permute** | drop, pick a preset, start | groups; edits "individually or in bulk" | not found | not found | not found; has a target file size |
| **GIMP** Export | a file chooser, then a dialog per format (JPEG: quality, preview; the rest under Advanced; metadata checkboxes) | none | the file chooser asks | not found | JPEG: preview in the image and a size estimate |
| **Photoshop** | three paths (Export As, Save for Web, Save a Copy), each with formats the others lack | several scales of one image | | not found | size per asset |
| **Audacity** | one dialog: name, folder, format, channels, rate, quality, range | by tracks or labels | "-2", "-3" unless "Overwrite" is checked, then replaced without a prompt | a bar with time left; **Stop** keeps the partial file, **Cancel** deletes it; a list of results | none |
| **VLC** | a profile and a destination | destination can't be chosen; output beside the input | fails with "The output file already exists" | the seek bar is the progress; wrong pairs of codec and container "may silently fail" | none |
| **Finder** "Convert Image" | format (JPEG, PNG, HEIF), size (four steps, with the resulting size), keep metadata | the selection; copies beside the originals | not found | | the size beside each choice |
| KDE and GNOME menu entries | a fixed entry per target, mostly no dialog | the selection | one says it always makes a new file; nautilus-image-converter appends ".resized" or overwrites in place | | |

**What people convert.** No program publishes numbers. What the help pages, forums and one vendor's report (of unclear method) agree on: HEIC to JPEG, WebP to JPEG or PNG, PNG to JPEG or WebP, MOV or MKV to MP4, a film to a GIF, a film to its sound (MP4 to MP3), FLAC or WAV to MP3, PDF pages to pictures; and "the same, smaller" (a size limit for mail or Discord), which is the same operation with another choice.

**Where they are clumsy,** by how often it's reported:

- **Something is lost without a word.** Transparency to JPEG becomes black (ImageMagick), the background color (GIMP) or a chosen fill (Krita). FFmpeg keeps one video and one audio track unless told otherwise, and fails if told to keep all and the container can't hold one. The creation date is gone (HandBrake, FFmpeg). XnConvert kept 27 of 117 metadata fields for one user.
- **Existing files.** Silent overwriting, including of the originals; or a prompt per file in a batch of hundreds; or failure.
- **Partial files** after a stop or an error, which look like results.
- **Encoder numbers.** Quality 1 to 100, 1 to 7, CRF 0 to 51 mean something else in each encoder; people ask how to "make it smaller". HandBrake's "Social 25 MB" presets and Permute's target size exist because of that.
- **Settings and the batch.** One setting for all (XnConvert) or frozen per job (HandBrake), with no way between; per-file choices are lost with "Add All".
- **Several doors.** Save, Save As, Export, Export As, Save for Web, each with other formats.
- **No way to see the result first,** except in Squoosh, which then has no batch.

## 2. What it is here

A thing in the app is already a value independent of its file: an opened picture is a `Picture`, a film a `Film` (making.md), whatever format it came from. A file format only appears where a value is read and where it's written. So converting isn't an operation of its own: it is **saving a copy in a format that is chosen**, and "Convert…" and "Convert to…" are the same action. It follows that

- a copy in another format includes what is shown: an unsaved crop or drawing is in it, as it is in "Save as…";
- trimming, turning, and choosing tracks are edits of the value, not options of converting. They are done before, with the tools that exist for them, and the dialog of converting doesn't repeat them. Width and height are different: the original isn't changed, so they are part of how the copy is made, as its quality is (section 4, "Width and height"). An earlier version of this page left them out; that made the most usual job of a batch converter impossible.
- the action isn't specific to pictures. The same holds for sounds, films, tables (CSV, SQLite), data (JSON, YAML, TOML), texts (encodings: "Save as UTF-8" exists) and later documents and archives: each kind of value has formats it can be written in.

In the terms of settled.md: reading is a projection `File => Picture`, writing is `Picture => File`, and a conversion is their composition, chosen per thing, type or in general like any other.

## 3. The interface

`lua/media/saving.lua` already has what is needed for media, from before there was one program; the app doesn't use it yet. A `PictureSaver` or `FilmSaver` has

- `formats`: what it can write, each with what the format can hold (opacity, bits, exact or not, tracks, subtitles, chapters);
- `save(what, told) -> Running`: `what` holds the value, the format, and a `Quality` **given by the result, not an encoder's number**: `exact`, `at most` a number of bytes, or `alike` to a given similarity. `told` gets the content **with its losses**: what the format couldn't hold, found by reading back what was written.

`FilmCutter` copies streams into another container without encoding them again. Existing implementations run ImageMagick or the installed FFmpeg program in the sandbox (`picture_savers.lua`, `ffmpeg_saver.lua`); the app's own PNG and JPEG writers (`draw.png_file`, `picture.jpeg_file`) aren't behind the interface yet. Whether the implementations from before still run was not tried for this design.

What is added:

1. **The app's own writers become `PictureSaver`s,** and the list of savers is given to the app in `start.lua`, in an order that can be changed: first one that can write a format does (`first_of`, as for painters). So ImageMagick, the installed FFmpeg and a library of our own are implementations of one interface, and none is named by the action.
2. **One action, `convert`,** for one thing or many, with one need: the target. It is offered for things whose value has a saver. The target is plain data, `{ format = "WebP", quality = { is = "alike", similarity = 0.95 } }`, so it can be stored, named and passed on (section 6).
3. **One change for all copies.** Many conversions don't go through `Doing.add_all`, as this page said before: it takes contents that are all in memory, and a thousand pictures must not be. Each copy is written where it's made, in another process, and `Doing.note_files_written` then makes one change of the names that were written. What is built is for pictures only (section 9).

No "converter" type, no registry of pairs of formats: n readers and m writers give n × m conversions.

## 4. How it behaves

**Starting it.** From a thing or a selection of things: the menu, a visible button where "Save as…" is, and the search (Ctrl+K: "convert", "save as", "export", or a format's name: "jpeg"). One door, not Save As beside Export.

**The choice.** The action needs a format and nothing else. Formats are those the savers can write for this kind of value, those used most recently first. Each format has a default quality, so choosing "JPEG" and pressing Enter is the whole interaction, as in the file managers' menus. One more step, only for who wants it: the quality, as "smaller ↔ closer to the original", or a size it must not exceed ("at most 25 MB"); never an encoder's number. `exact` is offered where the format can be.

**Exact when it can be.** If the target container can hold the streams as they are (MOV or MKV to MP4, a film to its sound track in M4A), they are copied and not encoded again: faster, and nothing is lost. That is the default whenever nothing in the value was edited, and the choice says "without re-encoding". The same holds for pictures where it exists (a JPEG saved as a JPEG is the file; an exact JPEG crop stays exact).

**What would be lost is said before, and what was lost after.** Before starting, what the format can't hold is known from `formats` and the things: transparency, animation, more than 8 bits, further sound tracks, subtitles, chapters. It is shown with the choice ("3 of 40 have transparency; JPEG has none"), not as a question per file. After writing, the saver's losses are listed per thing. A loss is not a failure: the copy is made, and the list says what it lacks. Kept unless the format can't: metadata, the color profile, the dates in the file, the orientation, all tracks.

**Where it goes.** Beside the original, with the original's name and the new ending. The original stays. If the name is taken, a number is added, as everywhere in the app (`Doing`): nothing is overwritten and nothing asks.

**Names are functions, not templates.** The user, on batch naming: "keep in mind i'm not a fan of string formatting in general, as an underlying most general form". So the name of a result is a function of the thing, built from parts: one of the thing's properties (its name without the ending, a date from its metadata), a counter, a fixed piece. The name of a copy is such a function with three parts: the original's name, what was done to it ("cropped", "edited", or nothing), and the ending of the format. A pattern in text (`{name}_{n}`) is never the form that is stored or passed around; at most it could be one way to write such a function down. Renaming many things is not asked for and not built.

**Many at once.** The same action on a selection, or on a folder. One choice applies to all of them. Before it starts, a window says how many are converted and where the copies go, how many get a number because their name is taken, what the format can't hold (once, not for each), and which are left out, by reason, with their names. A single picture asks nothing. Decided by the assistant:

- **Of a folder, the pictures directly in it.** If folders below have some too, the window says how many, with a choice to include them, which is off. They are counted while the window is already there. Each copy goes beside its original. Links to folders aren't followed, as they can lead back, and hidden files are left out.
- **What already has the format is left out** if nothing else was chosen, as a copy would only lose quality or be the same. With a quality it's converted like the others; with a limit in bytes only if the file is larger than that.
- **Files that aren't pictures** are counted in a folder, as naming each document in it helps nobody, and named if they were selected themselves.
- **A folder that can't be written to** is known before starting. If writing fails later (a full disk), the rest of that folder isn't tried: each one would fail in the same way, after its whole conversion.

Several are converted at a time; one failing doesn't stop the others.

**Width and height.** The user: "what about width, height etc? exact values? minimum values? etc etc??" What follows was decided by assistants:

- Width, height, the longer side and the shorter side can each be exactly, at most, at least or between so many pixels, and there is a percentage. All that is given holds at once, and an image changes as little as that allows. With one side given, the other follows from the proportions.
- If an image can't have it in its proportions, somebody has to choose what gives: cut off (as much on both sides), a white border, or stretch. The window says how many images that concerns, or that it isn't known for some, and nothing is converted before it's chosen.
- "At least", an exact value and a percentage can enlarge an image. The window says how many.
- An image that already has the format, the quality and the dimensions that are wanted is left out.
- In the window of "Convert…" this is one folded line, "Width and height: unchanged". "Resize and convert…" opens the same window with it unfolded, also for a single image and for one that is open. Nothing is called just "size", which could also mean bytes.
- What is wanted is plain data (`picture/resizing.lua`), and resizing is a function of its own that takes an image and that (`picture/resized.lua`), so converting many is resizing and then saving.

**Progress, stopping, failing.**

- Progress is things done of all, and within a film its time. It is shown as other long changes are (store.md), and the window can be used meanwhile.
- A file gets its name only when it's complete (as the `Recorder`'s segments do), so no partial file ever looks like a result, after a stop, a failure, a crash or a power cut. After a crash or a power cut in the middle of writing, a hidden file whose name has `.part-` in it can remain.
- Stop ends what is running. What was finished stays, and is one change.
- At the end: how many were made, and what they lack, by kind of loss with the number of pictures. If some failed, a window lists them by reason. It stays until it's closed, and from it they can be opened or tried again.

**Undo** removes the copies (to the trash, as undoing an addition does). "Undone: convert 40 images to JPEG" says what is undone. It works for copies in several folders. As for other additions, nothing is removed if one of the copies was changed or is gone.

**Seeing the result first.** Not a dialog of its own. For a picture, the choice shows the real size of the result as soon as it's encoded (some 10 ms to seconds), as Squoosh and Finder do. To compare closely, the copy and the original are two things, and comparing two things is being built anyway; a copy that isn't wanted is undone. (Section 8 asks whether a copy should instead open unsaved.)

**In the web page** the same action, with the work on the computer.

## 5. Kinds of values, in the order to build

1. **Pictures to PNG and JPEG.** Needs no new encoder, and covers the conversions asked for most: HEIC, WebP, AVIF, TIFF, BMP to JPEG or PNG. Brings the action, many at once, progress, losses.
2. **Pictures to WebP and AVIF, animated pictures to GIF, WebP and APNG.** Needs encoders (section 7).
3. **Sounds:** FLAC, WAV, Opus, MP3, M4A; and a film's sound track as a sound, which is a projection `Film => Sound` before the same action.
4. **Films:** another container without re-encoding first, since it needs no encoder; then encoding, with the questions of section 7.
5. **A film or a part of one to an animated picture** (the ezgif case): `Film => animated Picture`, then as 2. It needs a size and a rate, or results are huge; see section 8.
6. Tables, data, texts and documents use the same action when they get savers. PDF pages to pictures waits for documents.

## 6. Automation

Not designed. What this design does so that it can come later without changing it:

- **Converting is a function of values, not a window.** `converting` takes things and a target and returns a `Running`. The action, the menu and the search only call it. A language that the app interprets would call the same function.
- **The target is data** and can be written down, named and stored: a "preset" is such a value with a name, not a type of its own. None are shipped beyond the formats' defaults.
- **Edits are separate projections.** "Make everything in this folder at most 2000 pixels wide and save it as WebP" is resizing, then saving, over a list. That one is built, as how wide and high a copy gets is asked for with nearly every batch. Composing any others is what automation is. This design does not add a second, smaller way to compose inside a convert dialog (XnConvert's "Actions" tab, Shutter Encoder's panels), because that would be the language under another name, and would have to be removed again.
- **Watch folders, schedules and rules** ("every screenshot becomes a JPEG") are automation and stay out.

## 7. Encoders we don't have

Our FFmpeg builds decode only, on purpose: "Code that isn't there can't have security holes" (media.md). Encoders would be a separate library that only a writing process loads, in the same sandbox, built by a script like `lua/built_from_source/films.lua` with its checksum in the repository, not committed.

**Installed programs stay savers.** The user: "proprietary formats we should eventually support if theres external software that users could run for it right". A saver is an interface, and a program the person has installed can implement it, as ImageMagick and FFmpeg do in `picture_savers.lua`: it gets a value and a format and returns the content and its losses, run in the sandbox with one input and an empty folder. That is the way to formats we'll never write ourselves (PSD, HEIC with a licensed encoder, a camera maker's raw converter): the format appears in the list while its program is installed.

What exists without it: PNG and JPEG from the app's own writers; anything the installed programs can write, through `picture_savers` and `ffmpeg_saver` (which name x264, VP9, AAC and Opus), if the person has FFmpeg or ImageMagick, in whatever build their system ships. That costs nothing in size and leaves the license with the system's package, but on Windows and on a bare system there is nothing, and results depend on the installed version.

For a build of our own. Sizes are those of the shared libraries on this computer (x86_64, from nixpkgs, each including its decoder), so a static build with only the encoder is somewhat smaller; Debian's package sizes are within a factor of two, except where noted. Licenses are from the projects' own pages. An FFmpeg built without `--enable-gpl` and `--enable-nonfree` stays LGPL with every row marked "LGPL build: yes"; for the external libraries that follows from their absence from FFmpeg's GPL and nonfree lists.

| To write | Encoder | License | Size | LGPL build |
|---|---|---|---|---|
| PNG, APNG, GIF, TIFF, BMP | FFmpeg's own | LGPL | part of libavcodec, small | yes |
| JPEG | FFmpeg's own `mjpeg`; ours exists | LGPL | small | yes |
| WebP, also animated | libwebp | BSD | 0.7 MB | yes |
| AVIF | libaom, or SVT-AV1, or rav1e; FFmpeg writes the container | BSD | 4.7 MB, 3.0 MB (7.8 in Debian), 3.2 MB | yes |
| JPEG XL | libjxl | BSD | 6.7 MB (3.6 in Debian); also the missing reader | yes |
| a good GIF | gifski | AGPL, or bought | | no; FFmpeg's own with a palette per film is the free way |
| FLAC, ALAC, WAV, AIFF | FFmpeg's own | LGPL | small | yes |
| Opus | libopus (FFmpeg's own is incomplete) | BSD | 0.5 MB | yes |
| Vorbis | libvorbis (FFmpeg's own is "very primitive") | BSD | 0.8 MB | yes |
| MP3 | LAME | LGPL | 0.5 MB | yes |
| AAC (M4A, and the sound of MP4) | FFmpeg's own | LGPL | small | yes |
| AAC, better at low rates | fdk-aac | not free; the binary may not be distributed | 1.6 MB | no |
| AV1 film | SVT-AV1 | BSD | 3.0 MB | yes |
| VP9, VP8 (WebM) | libvpx | BSD | 4.0 MB | yes |
| H.264 | x264 | GPL 2 or later | 2.5 MB | **no: all of FFmpeg becomes GPL** |
| H.264 | OpenH264 | BSD | 1.3 MB | yes; lower quality per bit than x264 |
| H.264, H.265, AV1 | the graphics card's (VAAPI, NVENC, Media Foundation, VideoToolbox) | the driver's | none | yes |
| H.265 | x265 | GPL 2 or later | 4.4 MB (16.8 in Debian) | no |
| ProRes, DNxHD, FFV1 | FFmpeg's own | LGPL | small | yes |

Without H.264 and H.265, everything in the table that is LGPL or BSD comes to roughly 10 MB with one AV1 encoder, 14 MB with VP9 too, on top of FFmpeg's parts for writing containers.

**Patents are separate from licenses.**

- **H.264:** a patent pool collects from products. Cisco pays for OpenH264 only for the binary that Cisco distributes, and only if it is downloaded to the person's computer separately, can be switched off, and the program says "OpenH264 Video Codec provided by Cisco Systems, Inc."; a build from the source isn't covered. Fedora ships it that way and leaves x264 to a third-party repository. The remaining US patents are expected to run out around the end of 2027.
- **H.265:** pools with fees, no arrangement like Cisco's; Fedora ships no encoder.
- **AAC:** a pool exists; Fedora ships an AAC encoder reduced to the Low Complexity profile after a legal review; Audacity ships none and asks for an installed FFmpeg.
- **AV1, VP9, Opus, FLAC, Vorbis, WebP, PNG** were made to be free of fees.

Whether GPL code in a separate, sandboxed process that the app starts makes the app GPL is a legal question that this document doesn't answer (media.md says the same).

## 8. Questions for the user

Each with what would be taken if nothing is said.

1. **Is converting "Convert…", one action for one thing or many,** rather than a converter window with a list and a queue? Taken: one action.
2. **No trim or track choice in the conversion,** because they are edits and composing them over many files is automation. Taken: none. Width and height are the exception (section 4).
3. **Where copies go.** Taken: beside the original, same name, new ending, a number if taken. Not: a folder asked for each time, or a name template.
4. **The original** stays, always. Taken: yes; "convert and remove the original" isn't offered.
5. **Transparency into a format without it** (PNG to JPEG). Taken: white behind it, said as a loss before starting; the color is a setting.
6. **Metadata** is kept by default, including the place a photo was taken; "Save a copy without metadata" stays the way to drop it. Taken: kept.
7. **Default qualities.** Taken: JPEG, WebP and AVIF at a similarity that is visually the same at normal size (to be measured when built, not a guess now); sound at rates usually held to be transparent (Opus 128 kbit/s stereo, MP3 V2); films as the installed defaults of the encoder used.
8. **Seeing the result first.** Taken: the copy is written and can be undone; the choice shows the real size for a single picture. The other way: a copy opens as an unsaved thing and is only written on Save, which fits "files are only written when the person saves" more strictly but makes many at once a different thing from one.
9. **Encoders: installed programs, or our own library?** Taken: pictures first with what the app has; then a library of our own with libwebp, an AV1 encoder, libopus, LAME and FFmpeg's own (about 10 MB, built on the computer like the film library, all LGPL or BSD); installed FFmpeg and ImageMagick remain implementations that can be chosen.
10. **H.264,** the film format that plays everywhere. The choices: (a) none of our own, AV1 or VP9 in MP4 or WebM, and H.264 only through an installed FFmpeg or the graphics card; (b) Cisco's OpenH264 binary, downloaded on first use with its notice; (c) x264, which makes the encoding library GPL. Taken: (a).
11. **MP3 and AAC of our own,** given the patent pools for AAC. Taken: MP3 (LAME; its patents have run out) and FFmpeg's AAC, as most free programs ship them; say if AAC should wait.
12. **A film to a GIF** needs a size and rate or the file is huge. Taken: at most 480 pixels wide and 15 pictures per second unless the film is smaller, both settings; the part of the film is what is selected in the film's window, otherwise all of it, with a warning above 30 s.
13. **How many at a time.** Taken and built: as many as cores, fewer if memory is short, lowest priority, so that the computer stays usable; the setting `most_conversions_at_once`.
14. **JPEG XL,** which the app can't read either (6.7 MB). Taken: not now.

## 9. What is built

- **"Convert…"** (`convert`) for a picture that is open, changed or not: in the menu under File, and in the search ("save a copy as", "convert", "export", "jpeg"). It replaces "Save a copy as PNG". It needs a format, which is asked for as a list in the search window: PNG ("Exact") and JPEG ("Smaller, not exact", and "Transparent areas become white" if the picture can have some), the format that the file doesn't have first. Called with a format, as from a key binding with `format` given, it asks nothing.
- **An action's need can have `choices`** (`actions/invoking.lua`), and a window asks for one of them in the search window (`pdog/choosing.lua`). That is general, not for formats only.
- **A JPEG from any picture that can be read** (`picture/crop_file.lua`, `is_jpeg`): with the app's own encoder, at the quality of `edited_jpeg_quality` in the settings (90 if unset), with the metadata that a JPEG can hold and the color profile. Transparent areas are put over white. What is lost is said after saving: transparency, more than 8 bits, the other images of an animation, a color space that isn't sRGB and has no profile.
- **The copy** is beside the original, named as above; a number is added if the name is taken. Undo removes it.
- Tried in the app: PNG with transparency to JPEG (within 51 dB of ImageMagick's result over white), WebP to PNG and to JPEG, JPEG to PNG, JPEG to JPEG (blocks copied), GIF to JPEG (first image, said so). Not tried: the web page, 16-bit and HEIC sources, pictures with a profile, a crop or a drawing together with another format.
- **Quality** is part of the same list (`pdog/picture_formats.lua`): typing "closest", "smaller", "smallest" or a size such as "500 kB" after or instead of the format adds rows like "JPEG, smaller" and "JPEG, at most 500 kB", for every format that isn't exact. The steps are words, and each encoder says which of its numbers they are (for our JPEG encoder 97, 75 and 50; the plain row is the file's own tables for a JPEG, and `edited_jpeg_quality` or 90 otherwise). A size limit gives the closest result that isn't larger: as it would be anyway if that fits, otherwise by halving the range, 7 encodes; if none is that small, nothing is saved and the message says how small it can be. The chosen value is data, `{ format, step }` or `{ format, most_bytes }`, and the action takes it without asking when it's given. Tried: 800×600 WebP to JPEG: plain 71 kB, closest 135 kB, smaller 38 kB, at most 30 kB gave 29.7 kB, at most 2 kB refused ("the smallest has 3516 bytes"); a 2400×1800 PNG at most 0.3 MB gave 298 kB in under 30 s. Quality by measured similarity (`alike` in media.saving) isn't built: it needs a measure and several encodes for every copy.
- **Many at once** (section 4): "Convert…" for a selection of pictures and folders, and in a folder's window for the folder.
  - `picture/converting.lua` hands out the pictures to several converters. Each is a process of its own at the lowest priority (`picture/converting_companion.lua`), because encoding is Lua and only decoding ran elsewhere; it reads, encodes and writes, so no picture passes through the program's own process. One that ends unexpectedly is replaced, and its picture is tried once more.
  - Memory depends on how many are converted at a time, not on how many there are. A picture needs about 30 bytes per pixel meanwhile (measured with PNG files of 12 megapixels that became JPEG). All together get at most a quarter of the memory that is free when it starts, so very large ones are converted one after the other (`pdog/starting/converting.lua`).
  - `pdog/converting.lua` has the windows, the progress and the end.
  - Where the system can't start such processes, which is Windows so far, the program does it itself, one at a time. Not tried there.
  - Things that aren't on this computer's disk are left out and named. A folder's window in the web page doesn't offer it.
  - Measured on two processor cores of a desktop computer: 1000 PNG files of 800 × 600 (747 MB) to JPEG take 119.7 s one after the other and 57.6 s two at a time, with 67 and 117 MB for all converters together. More cores weren't tried.
  - Tried: broken files, names that are taken, a folder that can't be written to, a full file system (5 of 10 copies fit; the others are named with the reason, and no unfinished file is left), stopping, undoing over several folders.
- **Width and height** (section 4) for the open picture and for many.
  - `picture/resized.lua` calculates it itself, with a cubic filter, from the stored values with up to 16 bits, some rows at a time. FFmpeg's scaling isn't used because it lets the hidden colors of transparent pixels show at the edges. Compared with ImageMagick's Catrom filter: the same pixels for a 16-bit PNG and one with transparency, 61 dB for a JPEG that its metadata turns.
  - SVG images are drawn at the new dimensions. Of an animation that becomes PNG or JPEG, the first image is resized. Resizing to WebP, AVIF and GIF wasn't tried.
  - 1000 PNG files of 800 × 600 to JPEG with a longer side of 400 take 91.1 s one after the other and 47.7 s two at a time, on the same two cores.
  - Not in the web page yet. A border is always white.
- **Not built yet:** savers behind `media.saving`, other kinds of things than pictures.
- **A typed number** is the format's own quality as its usual programs have it: "JPEG, quality 60/100" (1 to 100), and 0 to 100 for WebP and AVIF. Nothing is mapped between formats.
- **WebP, AVIF and GIF, also animated:** written, checked by `lua/annotated_lua/all.lua`, and **not yet run in the app**.
  - `lua/built_from_source/pictures.lua` builds `libwrite.so` on the computer, as `lua/built_from_source/films.lua` does for films: `data/c/write/source/write.c` with libwebp 1.6.0, libavif 1.4.2 with libaom 3.15.3 as encoder only, and a GIF encoder of our own; 6.6 MB, all BSD-style (inside libaom also MIT and ISC parts), no threads. 52 s with downloads of about 170 MB. Its checksum is in `lua/picture/libraries.lua`. Only x86_64 Linux so far.
  - `picture/writing.lua` hands the pixels to a locked process (`picture/write_work.lua`) as a file in memory and reads the result back; `picture/crop_file.lua` makes the pixels, with all images of an animation for WebP and GIF, the profile, EXIF and XMP where the format holds them, and says what is lost.
  - The formats are only listed while the library is there. Nothing tells the person yet that building it adds them.
  - `lua/bind/from_headers/keep.lua` stops at `write`, because it expects every library in `native/`; the kept file was made with a driver that calls its `make`. That needs a fix in keep.lua.
  - Measured by the library's own trial, outside the app, on 4000×3000: WebP 0.4 s, GIF 0.35 s, AVIF 4.5 s at the effort used here (5 of 10; higher efforts took minutes and gave larger files).
