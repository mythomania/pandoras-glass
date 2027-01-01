# Sound, pictures and film

Playback and decoding: `lua/audio_io/`, `lua/audio_analysis/`, `lua/key_sounds/`, `lua/video/`, `lua/image/` and the sandboxed process in `lua/sandboxed_process/`. Editing and saving are in making.md, the choice of sound output in computer.md.

Unless a source is given, times and sizes were measured on a Ryzen 9 9900X with FFmpeg 9.1, while other work kept the machine at a load of 28 to 50. Statements marked [M] are from memory and weren't looked up.

## Overview

- **FFmpeg runs in a separate, sandboxed process** that can only calculate. The program opens the file and passes it on. A file that crashes FFmpeg or never finishes is an error value and doesn't end the program. Nothing of FFmpeg is loaded into the program itself.
- **Sound needs no C library** on PulseAudio and PipeWire: `lua/audio_io/pulse_protocol.lua` implements PulseAudio's protocol, which PipeWire also supports.
- **Sound is the clock, and the pictures follow it,** as in mpv. So a pause by the garbage collector can drop a picture but doesn't interrupt the sound.
- **Films are decoded on the CPU.** Decoding on the GPU isn't built.
- **FFmpeg is built without GPL parts,** in two sizes: a small build for pictures and songs that comes with the program, and a full one for films.

## Films

`sys.open_video({ path = "a.mkv" }, done)` opens a film, or a file with only sound or subtitles. `sys.play_video(video)` plays it. `lua/video/video_reader.lua` and `lua/video/video_player.lua` describe all functions.

```lua
sys.open_film({ path = "a.mkv" }, function(film, why)    -- or { bytes = ... }
	film:picture(12.5, function(picture, why) end)       -- exactly the one shown at that time
	film:sound(1, 0, 48000, function(samples, why) end)  -- of the first track
	film:lines(1, 0, 60, function(lines, why) end)       -- subtitles
end)
```

- **Nothing blocks.** Each call returns a request immediately and calls `done` while the program waits for something else. `request:cancel()` drops it.
- **Times are seconds from the start of the film,** which can be any time in the file. They're rounded, as 24000/1001 pictures per second don't have exact times, but the nearest tick is always the right one, so `picture.at` leads back to the same picture.
- **Pictures** can be passed to `draw.display_list` directly. They have square pixels. FFmpeg scales them if a size is given, so a small window doesn't have to handle 4K pictures.
- **Samples** are interleaved floats from -1 to 1. Sample 0 is at the start of the film, with silence before a track that starts later. So sample `n` and the picture at `n / rate` belong together.
- **Damaged files:** a picture that can't be decoded is skipped and reported in `problems` of the open video. Opening only fails if nothing can be read. If the process dies or takes too long, the request fails, and the next one starts a new process.
- The length in a file can be wrong. Titles and other metadata are untrusted.

**Not supported:** closed captions in the video stream (CEA-608), more than 8 bits per color, HDR tone mapping of our own (FFmpeg's conversion is used), and raw formats that are only recognized by their file extension (G.722, SBC), as FFmpeg doesn't get the name.

### Subtitles

FFmpeg converts all text formats to ASS events. `lua/video/ass_events.lua` extracts the text, bold, italic, underline, strikethrough, colors and one of nine positions. Fonts, sizes, exact positions, movement and karaoke are only in `line.event`. Drawings are left out.

- **Subtitle files** (`.srt`, `.ass`, `.vtt`) are opened like films. `player:read(n, from)` uses their lines.
- **Text has to be UTF-8 or declare its encoding.** Other lines are left out and reported in `problems` of the open video, because guessing the encoding could show wrong letters.
- **Finding the next line:** files don't say where it is. So packets of a sound track are read as well, without decoding them, to know how far the file was read. After a jump, reading starts 10 seconds earlier, so a line that started before that can be missing.
  mpv has [an option](https://mpv.io/manual/master/#options-demuxer-mkv-subtitle-preroll) for this in Matroska. The lines after a jump took 11 to 42 ms on average and at most 121 ms, in films of one hour.

**Picture subtitles** (DVD, Blu-ray, DVB, XSUB) come from the same `OpenVideo:read_subtitle_lines()`. Such a line has `images` and no text. Position and size are fractions of the film's picture, so they can be drawn at any size.

- A line ends at the time in the file or when the next one starts. An empty line, which Blu-ray uses to end a line, counts too.
- They're made for a certain picture size. If the file doesn't give it, the film's size is used. If the film has the same width but less height, its black bars were probably cropped equally at the top and bottom, and a line can lie outside of the picture.
- A `.sub` file of a DVD doesn't contain the size and fails. The size is in its `.idx` file, but opening two files together isn't supported.
- Up to 64 MB of them are kept per track, with one byte per pixel. Needing more at once is an error.

### Exact positions

Decoding can only start at a key frame. From there, everything up to the requested picture is decoded and discarded, as with mpv's [`--hr-seek`](https://mpv.io/manual/master/#options-hr-seek). In a 1920×1080 film with 24 key frames per minute, this took 166 to 205 ms, at most 852 ms.

- **While dragging,** the previous key frame is shown immediately, and the exact picture once the pointer has rested for 150 ms.
- **Going backwards:** pictures decoded on the way are kept, up to 128 MB (40 pictures of 1920×1080).
- **Some formats land after the requested position.** The time of the first result is checked, and if it's too late, decoding starts earlier, each time twice as far back, and finally at the beginning.
- **Pictures that come after the key frame in the file but are shown before it are discarded,** as they can depend on pictures before the jump (open GOP).
- **Wrong times after a jump:** in MPEG program streams and Ogg, only some packets have a time, so the reader waits for one that does. AVI has no display times, so they're calculated from the number of pictures that the decoder holds back.
- **Sound:** Matroska rounds times to 1 ms, which is 48 samples. All frames of a track have the same length, so the time only has to identify the frame. Half a second before the requested sample is decoded and discarded, until the decoder's output is exact.
- **Picture numbers need an index.** MP4 has one. For Matroska, the whole file has to be read once, without decoding, which took 35 ms for 61 MB in memory. A separate process does this when a number is first requested. An index takes 8 bytes per picture.

### Interlaced films

Interlaced pictures contain the even lines of one moment and the odd lines of the next.

- **They're detected per picture.** The field that is shown first is kept, and the other lines are interpolated, using also the pictures before and after. It's automatic, and also works in films that contain both kinds.
- **One picture per picture in the file,** so that numbers, times and `OpenVideo:read_next_frame()` work as in other films. The second field isn't shown, so 25 pictures per second stay 25 instead of 50, and fast motion is less smooth than on a television.
- **The result doesn't depend on how the picture was reached.** So the previous picture is decoded as well. Only `OpenVideo:read_key_frame_at_or_before()` skips this, and its interpolated lines can differ slightly.
- **The algorithm is FFmpeg's bwdif** (LGPL). We don't export FFmpeg's filter functions, because calling them on an unconnected filter reads invalid memory. The library only has our function `comb_remove` in `data/c/ffmpeg/source/comb.c`, which takes three pictures and keeps no state.
- **Limits:** a picture that is wrongly marked as interlaced loses some sharpness where it moves, and an unmarked one keeps its comb artifacts. Telecined films aren't restored. Packed raw formats such as UYVY aren't deinterlaced.

## Pictures

`sys.open_image_source` opens a picture for repeated reads and keeps it decoded in its process. `sys.read_image` opens, reads and closes it, for lists. The header of `lua/image/image_reader.lua` describes the options: a part, a size, one of several pictures, or the stored values without color conversion.

`lua/draw/png_decoder.lua` is a separate PNG reader without color profiles, for the program's own resources, such as color emoji. Files of users always go through FFmpeg in the sandbox.

**Each file has its own process,** so a malicious picture can't affect another one. At most four processes work at a time. An open picture can lose its process to another one, and gets a new one at the next read.

| | FFmpeg | here |
|---|---|---|
| Orientation (EXIF; `irot` and `imir` of AVIF and HEIC) | only reports it | applied; all 8 match ImageMagick |
| Tiles (HEIC from phones, large AVIF) | decodes them separately | assembled in `lua/image/sandboxed_image_decoder.lua` |
| Colors, crop (`clap`) and the order of transformations in HEIC and AVIF | ignores the first two for tiled pictures, uses the colors in the bitstream, and loses the order | read by `lua/image/heif_properties.lua`. By the standard, the colors in the container take precedence |
| ICC profiles with a matrix and curves, and gray | only passes them on | `lua/image/colors.lua`, at most 1/255 from lcms2 (11 profiles, 17,129 pixels each) |
| ICC profiles with tables, and for CMYK | ignores them | not applied, and `display_warning` says so. FFmpeg converts CMYK with a simple formula |
| Named color spaces (Display P3, BT.2020, PQ, HLG, linear) | converts them to sRGB on request | requested. Pictures without a color space are sRGB, or linear if they have floating-point values |
| Downscaling with transparency | mixes in the colors of transparent pixels | done here, weighted by alpha |
| Alpha of AVIF | a second picture | combined |

- **Output has 8 bits per color.** Values above white are clipped, or for PQ and HLG handled by FFmpeg.
- **Damaged pictures** are decoded strictly first. If that fails, they're decoded again without checks, and `display_warning` says that a part may be broken. FFmpeg's documentation warns that valid parts can be reported as broken, so it can't be more specific. TIFF isn't decoded strictly, as FFmpeg then rejects valid files.
  Only the first picture of an animation is checked. Most formats can't detect a changed byte that still decodes.
- **The number of repetitions of an animation** isn't known, because FFmpeg doesn't report it.
- **Timing of animations** (`lua/image/large_image.lua`): each picture is due at a time counted from the first one. The next 300 ms are decoded in advance, up to 32 MB, and pictures whose time has passed are skipped. If playback is more than 1 s late, it continues from the current picture. Nothing is decoded or drawn while the window is hidden. Durations of up to 10 ms count as 100 ms, as in Firefox and Chromium.
- **Decoding only goes forward,** so requesting an earlier picture restarts at the first one. The process keeps up to 32 MB of recent pictures to avoid that. Anything else that reads all pictures, such as `lua/image/opaque_region.lua`, uses its own process. Animations keep their processes, up to 12 in total; at most four work at a time.
- **Only JPEG can be decoded at a reduced size** (1/2, 1/4, 1/8). Other formats are decoded completely, also for a small version or a part.
- **Starting the process takes about 25 ms,** most of the time for small files.

| Including the process start | Open and read | Memory of the process |
|---|---|---|
| 1600×1200: JPEG, PNG, WebP, AVIF | 50 to 140 ms | 30 to 50 MB |
| 4032×3024 HEIC from an iPhone, 48 tiles | 0.45 s | 91 MB |
| 8000×6000 HEIC | 0.8 s | 162 MB |
| 200 JPEGs of 4000×3000 as 256×192: first, all | 53 ms, 2.4 s | 4 processes |
| 8000×8000: JPEG, PNG | 0.8 s, 1.0 s | 193, 275 MB |
| 8000×8000 as 300×300: JPEG, PNG, WebP, TIFF | 0.15, 0.39, 0.47, 1.4 s | 30, 233, 108, 323 MB |
| 20,000×20,000 as 300×300: JPEG, progressive JPEG, PNG | 1.3, 2.3, 2.5 s | 183, 1325, 1300 MB |

**Maximum size:** FFmpeg assumes 8 bytes per pixel while the format is unknown and allows 2^31 bytes, about 16,000×16,000 (`av_image_check_size2`). `data/c/ffmpeg/source/ffmpeg.patch` changes this to 4 bytes for JPEG and PNG, about 23,000×23,000. It isn't safe for other formats: `libavcodec/pnmdec.c` calculates `width * height * 6` in 32 bits, which overflows from 358 million pixels.
JPEGs and PNGs just below the new limit were tested with a build that checks for overflows and invalid memory access.

**Not supported:**

| | Now | What it would take |
|---|---|---|
| HEIC with overlaid pictures that are transparent | shown as opaque, and `display_warning` says so | compositing in `lua/image/sandboxed_image_decoder.lua` |
| Gain maps, depth maps, the second eye and bursts in HEIC | ignored | an interface to request them, and HDR output for gain maps |
| JPEG XL | an error | libjxl (5.9 MB with the encoder) and its dependencies |
| TGA | not recognized, as it has no signature | passing on the file extension |
| PSD | the only file tested, made by ImageMagick, fails in FFmpeg | tests with files from Photoshop. FFmpeg only reads the merged picture |
| TIFF with several pages | the first one | libtiff or our own page list |

### SVG

`lua/svg/` is a renderer of our own, in Lua, in a locked process for each file. The rest of the program sees one more `OpenImage`: what it asks for is a part at a size, and only `finest_mipmap_level` differs, the first step that it has. It's 0 for pictures with pixels and -9 for SVG, so an SVG is sharp up to 512 times its own size.

- **Texts and pictures inside** need fonts and FFmpeg, which that process doesn't have. It says which ones it needs, the program shapes the texts and has the pictures read in processes of their own, and the process starts again with both (`lua/svg/resolved_svg.lua`).
- **Shown:** shapes, strokes with dashes and markers, gradients, patterns, `clip-path`, `mask`, groups with opacity and blend modes, `use`, `<style>`, text with `textLength` and on a path, `foreignObject` with plain text, pictures in `data:` addresses, and the filters for blurring, moving, merging, flooding, combining and changing colors.
- **Not shown:** scripts, animations, pictures at other addresses, `feTurbulence`, lighting and other rare filters, and fonts inside the file. The window says which of the first four a file has. `.svgz` isn't recognized.
- **Limits:** 200,000 elements, including those that `use` repeats; a depth of nesting; expanded entities; memory for layers, on which filters, masks and groups are drawn; 2 GB of addresses and 20 s for one question. A file with too many elements or entities opens as text and says why. One that needs too much while it's drawn, such as for filters, says so in its window.
- **Copies in other formats have the size at which the image is shown,** in logical pixels, never smaller than the file's own size and with at most 67 million pixels (`mipmap_tiles.get_enlargement_factor`). The list of formats says the size. What is drawn over it is enlarged with it and stays sharp. "Save a copy without metadata" keeps the file's own size. The picture is opened a second time for it with `vector_image_scale` in its `MediaSource`, and is then one with whole pixels like any other.
- **Compared with librsvg 2.63:** of 400 icons at 200 pixels, all differ by less than 0.01 (root mean square, 0 to 1); of 558 other files at 400 pixels, 548 differ by less than 0.01, and the others by at most 0.04, except two that librsvg refuses.

## Files with a flattened image inside
A Krita document (`.kra`, `.krz`) and an OpenRaster image (`.ora`) are zips that hold the layers and, beside them, the whole image as a PNG, written by the program that saved the file. That PNG is what's shown. Layers aren't drawn.

- **One entry per format** in `lua/image/flattened.lua` says it all: the `mimetype` entry it's recognized by, its endings, where the full image is, where the small one is, which entries hold the facts, and a function that makes the facts from their texts (`lua/image/flattened/krita.lua`, `openraster.lua`).

  | | recognized by | full image | small image | facts |
  |---|---|---|---|---|
  | Krita | `application/x-krita` | `mergedimage.png` | `preview.png` (at most 256 px) | `maindoc.xml`, `documentinfo.xml` |
  | OpenRaster | `image/openraster` | `mergedimage.png` | `Thumbnails/thumbnail.png` (at most 256 px) | `stack.xml` |

- **The rest of the program sees one more `OpenImage`.** `image.image_reader` gets an `embedded_image_extractor` (`lua/image/flattened_reading.lua`): when a file begins as one of these, the image inside replaces the file before the locked process starts, in memory, so that process decodes a PNG as any other and nothing is written to disk. Thumbnails, the window, the side preview, the magnifier, copies in other formats and the tiles for a page follow from that. `is_extracted` says that the file itself isn't an image a browser shows, so a page gets tiles and never the file.
- **Which image:** for a thumbnail or a tile, the small one if its width or height is at least 3/4 of what's asked (the rule of `image.thumbnails`), and then only the first 24 bytes of the full one are read, for the size the image really has. Otherwise the full one. A file without a full image (`.krz` by design) shows the small one, and its window says "Preview only: the file has no full-size image." for as long as it's open.
- **Recognized by content,** by the ending only where a name is all there is (`files.file_categories`, which files get metadata read for search). The `mimetype` entry has to be the first one and stored, as both formats require. A file with the ending but without that entry opens as the archive it is.
- **The facts** (docs/metadata.md) are read from the XML with `net.xml`: size, resolution, color model, depth and profile, title, author, dates, and the tree of layers.
- **"Show as archive"** (Ctrl+T) shows the entries as a folder in the same window, as for any zip.
- **Read only.** "Save a copy as…" writes an ordinary image.
- **Hostile files:** the zip reader's limits hold as for any archive (docs/archives.md). The full image is read whole, up to 256 MB, the small one up to 16 MB, the XML up to 32 MB, 256 levels deep; 10,000 layers are listed and the rest counted. The PNG is decoded in the locked process. When it can't be decoded the file opens as an archive and says why.
- **What else fits the same entry,** not built:
  - Zips with only a small image: Procreate (`QuickLook/Thumbnail.png`), Sketch (`previews/preview.png`), OpenDocument (`Thumbnails/thumbnail.png`), 3MF (`Metadata/thumbnail.png`). These need recognizing by something other than a `mimetype` entry in some cases (Procreate and Sketch have none), so `Format` would get a second way to be recognized.
  - Photoshop (`.psd`): the flattened image is a section of the file, not a zip entry, and FFmpeg has a decoder for it (whether our build includes it wasn't looked at), so it needs no entry here, only facts about its layers.
  - GIMP (`.xcf`) has no flattened image and no preview inside. It needs its layers drawn (tiles, RLE or zlib, the blend modes), which is a renderer, not an entry.

## Pictures in steps

Large pictures are shown from tiles at several resolutions, so a window or page only loads the visible part, and nothing again when zooming back.

- **Step** `s` is the picture downscaled by 2^s, rounded up to whole pixels. Step 0 is the original, and the last step is the first that fits in one tile.
- **Tile** `{ step, column, row, number }`: 512×512 pixels, counted from 0 at the upper left, smaller at the right and bottom edges, without overlap. `number` is the picture, for files with several.
- **A pixel of step `s` covers 2^s pixels of the original in each direction,** including the last one in a row or column, which can extend beyond the edge. Always position tiles by 2^s.
- **Each pixel is the mean of the pixels it covers,** of the stored values with premultiplied alpha. FFmpeg's bicubic filter, used for other sizes, overshoots at edges and needs pixels of neighboring tiles. Two cases are approximate: JPEG's own downscaling by up to 8, and the last tile of a row or column in other formats, which is stretched by less than one pixel.

`lua/image/mipmap_tiles.lua` has the arithmetic, and is also compiled for the page. `lua/image/tiled_image.lua` is the interface for everything that shows pictures: `find_tile` returns a tile if it's loaded and never waits, `request_tiles` sets which ones are needed, and `changes` reports new ones. It gets its tiles from `OpenImage:read` in a window and from the browser in a page.
All views of a picture share its tiles, including cropped ones.

### Selecting and loading tiles

- **In a window,** the coarsest step with at least one pixel per device pixel is used, so pictures are only downscaled.
- **In a page,** `share` sets how many pixels per device pixel are required, and pixel densities above 2 count as 2. 3/4 is recommended and 1 is always sharp. *The user hasn't chosen the default yet.*
- **Loaded tiles are kept if they have 4/5 of the required resolution** (0.6 pixels per device pixel at 3/4). Otherwise slightly enlarging a picture would often load everything again, at four times the size. KB transferred for opening a photo and then enlarging it, calculated for window sizes from 360 to 2600:

| | opened | 1.25× | 1.5× | 2× |
|---|---|---|---|---|
| always sharp | 545 | 1011 | 1337 | 1782 |
| 3/4 | 320 | 531 | 886 | 1429 |
| **3/4, keeping 0.6** | 320 | **320** | **472** | **1025** |

Loading order:

1. Loaded tiles are drawn immediately: the right one, the four finer ones, or part of the finest coarser one.
2. The last step, if it's missing, then the visible tiles from the center outward. Requests for tiles that are no longer visible are dropped.
3. In a window also half a screen on each side, and then the next finer step around the center. In a page only visible tiles, and none until zooming has paused for 100 ms.

### Pictures in a page

`lua/image/tiles.lua` is the interface: `read_info`, `read_small` and `read_tile`.

- **SVG files up to 500 KB are drawn by the browser,** in an `<img>` with the file's address, which runs no scripts and loads nothing from outside (web.md). The file is read here first, so one with too many elements opens as text there, too. For filters, masks and groups the browser's own limits apply. Larger files come as tiles, like large pictures.
- **Small files are sent whole:** those in a format that all browsers support, with up to 500 KB (`MAX_DISPLAYED_FILE_BYTES` in `image.mipmap_tiles`) and 33 megapixels. Up to that size, the file costs about as much as opening it in a 1200×800 window and zooming in once: at most 210 KB more, and nothing for further zooming. Animations are always sent whole, since the browser plays them.
- **`read_small`** returns the last step, for lists, without a previous request. It returns the file itself unless the step has less than 4/5 of its bytes.
- **Tiles are JPEG, or PNG if they contain transparency.** They're encoded in short slices in the program (27 ms for a JPEG tile, 100 ms for a PNG tile in total), at most 6 at a time. In the sandboxed process it would take 2.2 s, because LuaJIT's compiler is off there, and our FFmpeg build has no encoders.
- **Tiles are cached permanently.** The address contains the function, its arguments and a hash of the file's size and modification time, so changed content has a new address. For functions marked `results.Lasting`, whose result depends only on their arguments and object, the server sends `private, max-age=31536000, immutable` (RFC 8246) instead of `no-cache`. A renamed file is transferred again.

| Cache | Content | Lifetime |
|---|---|---|
| browser | responses | up to a year |
| page | 96 tiles | least recently used first, but no visible tile and no last step |
| window | 256 MB of decoded tiles for all pictures | the same |
| program, for pages | 64 MB of encoded tiles | least recently used first, until the program ends |
| program | the process with the decoded picture | in a window while it's open; for a page 10 s after its last tile, at most two of the four processes |

KB transferred for opening a file in a 1200×800 window, enlarging it to 1920×1080, and zooming to the lower right corner at full size, with a pixel density of 1:

| File | tiles | whole pictures at each size (calculated) |
|---|---|---|
| 4608×3456, 9208 KB, much detail | 252 + 0 + 914 = **1166** | 3615 |
| 5184×3456, 8968 KB, fog | 125 + 0 + 269 = **393** | 1884 |
| 4288×2848, 4440 KB | 130 + 0 + 339 = **469** | 1356 |
| 4452×2968, 7703 KB | 189 + 0 + 875 = **1064** | 2846 |

### Thumbnails

Small versions for lists are kept on disk (`lua/image/preview_cache.lua`). On Linux they follow freedesktop.org's **Thumbnail Managing Standard** 0.9.0 (`lua/image/thumbnails.lua`), but in `thumbnails/` of the app's own cache folder: sharing them with the file managers of GNOME and KDE takes only `root` in `open_preview_cache` of `linux.system`. On Windows they're also in our own folder, only for files on the same disk. Kept are images and video frames (`Way.keeps_small`), not what depends on settings; audio files have `peaks/`. Using Explorer's cache (`IThumbnailCache`) isn't built. *The user hasn't confirmed sharing them.*

- **Sizes** are 128, 256, 512 and 1024 pixels. The smallest one with at least 3/4 of the requested size is used, if its address, modification time and file size match. Otherwise one is created. Pictures that fit in the requested size have none.
- They're decoded in the sandbox like other files, since any program can write them.
- **Large pictures show the thumbnail first.** Ours store the picture's dimensions, number of pictures and whether it has alpha (`X-Picture::Known`), so a picture can open before it's decoded. A 24-megapixel photo shows something after about 30 ms instead of 100. If the file turns out to be a different picture, reading fails.
- **Failures** are remembered, for our program only, until the file changes or more formats are supported.
- **No thumbnails are written for encrypted or removable storage,** mounted files, network folders or unknown locations, unless the thumbnails are on the same disk. `linux.file_system_info` decides this, also for the search index (finding.md). Folders encrypted with fscrypt are detected by `STATX_ATTR_ENCRYPTED`; this hasn't been tested.
- **Permanent disks:** the user can mark a disk as permanent, such as a USB disk that is always connected (`lua/files/permanent_drives.lua`). It's stored by file system ID. Removing the mark deletes the thumbnails of the disk. Disks mounted by `/etc/fstab` are permanent too. An encrypted disk never gets thumbnails, even if it's permanent.
- **Size limit:** above `most_bytes`, the least recently viewed thumbnails that we created are deleted. Those replaced by another program are kept.
- **`forget(path)`** deletes all thumbnails of a file that was permanently deleted, including those of other programs, as the standard says.

A photo of 4 to 9 MB takes 266 to 373 ms the first time and 29 to 39 ms with a thumbnail, which has 250 to 310 KB.

## The process that decodes

FFmpeg is C code that reads untrusted input. By Chromium's [rule of 2](https://chromium.googlesource.com/chromium/src/+/HEAD/docs/security/rule-of-2.md), at most two of these should apply: untrusted input, an unsafe language, high privilege. The checks in `lua/bind` ensure that we call FFmpeg correctly, but can't prevent bugs inside of it. So the kernel limits what the process can do. Nobody has tried to break out of it so far.

```
 program ──"picture at 10 s"──▶ media process ──▶ FFmpeg
 (Lua, checked)                 (Lua, checked, sandboxed, one film)
    ▲  │   ◀──"it's at place 3"──   │
    │  └── sound ──▶ sound server   │ writes
    └── reads ── shared memory ◀────┘
```

`lua/sandboxed_process/` implements this without knowing FFmpeg: `sandboxed_process.process` runs any module that answers questions, such as `lua/video/sandboxed_video_decoder.lua`. This section describes Linux. On Windows, an AppContainer has the same role (windows.md).

- **It's a new LuaJIT process, not a fork,** which would have a copy of the program's memory. It gets two descriptors: the file as 0 and a socket as 3. All others are closed. It creates the shared memory and sends it to the program.
- **It locks itself before reading the first byte.** The kernel provides no way to undo this.
- **One process has only one file,** so that a malicious file can't reach another one. A film has one process for its pictures, and one more for each sound track and for the index when they're needed.
- **It works in slices of 20 ms** and reports after each whether it's finished, so a request can be replaced.
- **FFmpeg can only read descriptor 0.** Its only protocol is `fd:`, which takes a number and no name, so references to other files or addresses don't resolve.

Modules for the process have the whole C library until it locks itself. So `sys` doesn't offer it to programs directly.

### What it may still do

`lua/linux/seccomp_filter.lua` uses `seccomp` and Landlock, which need no privileges. `lua/pdog_tests/locked/calls.lua` tries every system call number up to 1023 that isn't allowed, other flags for `clone`, and executable memory.

| | |
|---|---|
| allowed | reading the file, and the fonts that a PDF file's process gets (program.md), all opened before the lock; writing to the shared memory; the socket; memory, threads, clocks, random numbers |
| not allowed | opening files, network, starting programs or processes, and everything else |

- **`seccomp`** allows 28 system calls, and four more with conditions (`mmap`, `mprotect`, `clone`, `fcntl`). Others fail with `EPERM`. On x86_64, the kernel always allows `uretprobe` and `uprobe` as well (`seccomp_uprobe_exception` in `kernel/seccomp.c`), which end the process.
- **Landlock** additionally restricts files, network and signals ([documentation](https://docs.kernel.org/userspace-api/landlock.html)). It needs Linux 5.13 or later. Without it, `seccomp` alone is used.
- **`clone` is only allowed with the exact flags that musl uses for threads.**
- **Descriptors can't be sent or received.** `F_DUPFD_CLOEXEC` is allowed, as FFmpeg duplicates its file.
- **If `seccomp` isn't available,** for example in some containers, opening a file fails with an error. It's never opened without protection.
- **LuaJIT's compiler is switched off** after the libraries are loaded, so no memory has to become executable afterwards. Loading FFmpeg takes 23 ms with the compiler and 700 ms without.
- **The process for SVG keeps the compiler** (`allows_jit` in `SandboxLimits` of `lua/sandboxed_process/process.lua`), a choice that the user has agreed to. Its lock also allows `mmap` and `mprotect` with `PROT_EXEC`, which no other reader's does. So someone who finds a bug in LuaJIT there can run machine code of their own instead of having to combine what is already loaded; the system calls, and what they can reach, are the same. In exchange, no library reads the file, only Lua, which checks its bounds. On Windows the compiler stays off.
  Opening and drawing 43 files, with the process start: at 256 pixels, a median of 23 ms with the compiler and 141 ms without; at 1024 pixels, 58 ms and 2 s, with 4.1 s for the slowest.
- **It ends with the program,** also if that is killed.

Someone who takes over the process could still look for bugs in the kernel through the allowed calls, show something other than the film, and use CPU time while the film is open. They couldn't send its content anywhere.

### Checks and limits in the program

- **Messages** have a fixed size, and all numbers are checked. An invalid message ends the process.
- **Shared memory is read with `pread`, not mapped,** so truncating it only causes an error. This is an extra copy: 0.3 ms for 1920×1080. Floats are checked for NaNs that are dangerous in LuaJIT (c.md, "Security"). If the compositor gets the memory directly one day, its size has to be sealed first (`F_SEAL_SHRINK`).
- **Time limits** count CPU time (`/proc/<pid>/stat`): 20 seconds per step and two minutes per picture of a film. So a slow disk isn't an error. A process that neither calculates nor reads for 30 seconds is ended as well.
- **Memory limits:** FFmpeg's `max_pixels` and `av_max_alloc`, `RLIMIT_AS` for all memory, and `RLIMIT_FSIZE` for the shared memory.

| Cost | |
|---|---|
| starting and locking a process until its first answer | 27 ms, of which the program is blocked for 0.5 |
| one question and answer | 0.024 ms |
| copying 1920×1080 as RGB | 0.6 to 0.7 ms |
| copying 3840×2160 with 8 and 10 bits | 1 to 2, 2.4 to 5 ms |
| opening a film | 70 to 100 ms, 60 of them in FFmpeg |
| memory with one and four threads | 29 and 50 MB, and the shared memory |

FFmpeg can't decode directly into the shared memory (`get_buffer2`), because it calls that function from its own threads, and Lua runs in one.

Firefox and Chromium also decode in sandboxed processes ([Firefox](https://firefox-source-docs.mozilla.org/dom/ipc/process_model.html), [Chromium](https://chromium.googlesource.com/chromium/src/+/HEAD/sandbox/policy/mojom/sandbox.mojom)). mpv and GStreamer decode in the program itself [M].

## Sound output

`sys.sound_output_device` is a `lua/audio_io/sound_output.lua`. The implementation for PulseAudio's protocol is `lua/audio_io/pulse_sound_output.lua`. `lua/audio_io/mixed_sound_output.lua` makes one from any device or API that takes a single stream. computer.md lists all of them.

```lua
local playing = sys.sound:play(sound, { volume = 0.5, start_sample = 0 })   -- { samples_per_second, channels, sample_count, read_samples = function(first_sample, sample_count) }
playing:get_position_samples()                                             -- the current sample
playing:set_volume(0.2)
playing:stop()
```

- **PulseAudio's protocol is the default for servers,** as it works with PulseAudio and PipeWire and needs no C library. PipeWire's own protocol allows shorter delays, which films don't need.
- **Each sound is its own stream,** so the server mixes and resamples. Each one is listed under the program's name in the user's volume control.
- **Sounds are read by position.** So pausing is stopping and playing again from there, and seeking is playing from another position.
- **Volume is applied to the samples, not set on the server.** PulseAudio saves a stream's volume for the program's next one ([`module-stream-restore`](https://gitlab.freedesktop.org/pulseaudio/pulseaudio/-/blob/v17.0/src/modules/module-stream-restore.c)), so a quiet click would make the next film quiet and override the user's setting. A change is heard after up to 200 ms.
- **Time continues without a server.** If there's none, or it doesn't answer for five seconds, `Playback:get_position_samples()` continues silently, and `error_message` of the sound output says why. The program tries to connect once a second. So a film without sound doesn't need another clock.
- **Server messages are checked.** An invalid one closes the connection.

**Buffering:** 200 ms on the server, as in mpv ([`--audio-buffer`](https://mpv.io/manual/master/#options-audio-buffer)), because Lua's garbage collector can pause the program; the longest frames of the UI took 33 ms. Sounds of up to one second are sent whole, so pauses can't interrupt them. Gaps in a tone of 6 seconds, with a program that paused repeatedly:

| Buffer | Pauses | Gaps, PulseAudio | Gaps, PipeWire | Delay (PipeWire, virtual speaker) |
|---|---|---|---|---|
| 200 ms | 2 ms | 0 | 0 | 120 ms |
| 100 ms | 36 ms | 0 | 0 | 70 ms |
| 50 ms | 36 ms | 2 | 31 | 27 ms |
| 30 ms | 2 ms | 0 | 0 | 23 ms |
| 10 ms | 2 ms | 0 | 0 | 16 ms |

An instrument with a delay below 20 ms would need its own process that creates almost no garbage. Lua must never run in another library's real-time thread (c.md).

## Picture and sound in step

**The clock is the sound that is heard,** which the server reports. Gaps of a few milliseconds are audible, but nobody notices a picture that is 8 ms late. mpv calls this ["the most robust mode"](https://mpv.io/manual/master/#options-video-sync).

- **The server's reports are uneven,** by up to 43 ms with PipeWire, which counts samples as played when it takes them. The smallest values are right. So `playing:heard()` is our own clock, which follows those quickly and larger ones slowly. It's off by up to 35 ms in the first second, and then steady to 4 ms.
- **For each frame,** the player returns the picture that is shown at that time in the film. If it isn't decoded yet, the previous one stays. Late pictures are skipped. If the player is more than 100 ms behind, it continues at the position where the film will be by then.
- **Decoding ahead:** eight pictures, but at most 100 MB, and at least two.
- **After a jump,** the clock waits for the first picture and a quarter of a second of sound. While dragging, there's no sound.
- **After repeated failures,** the player tries five times, with increasing delays and positions further on. Then it continues without pictures or without sound until the user seeks, and `player.problem` says why.
- **Speed** can be changed from 0.25 to 4 at the same pitch (`lua/video/time_stretcher.lua`, WSOLA). Sound can then be up to 15 ms off. It uses 2% of a core for two channels.
- **24 pictures per second at 60 Hz** are shown for two or three frames alternately, which some people notice. mpv can adjust the speed slightly instead (`display-resample`). That isn't built.

Differences against PulseAudio 17.0 and PipeWire 1.6.11 with a virtual speaker, accurate to about 10 ms. The last column is how early or late the displayed picture was:

| | clock and speaker | picture, at most |
|---|---|---|
| playing | -7 to 13 ms | 6 ms |
| after a jump | -11 to 9 ms | 8 ms |
| after a pause | -8 to 8 ms | 7 ms |
| after changing or losing the speaker | -10 to 9 ms | 9 ms |
| at 1.5 times the speed | -22 to 4 ms | 15 ms |

In one of six runs with 1920×1080 at 90 pictures per second, the picture was 169 ms late for 0.6 s. At the end of a two-hour film, picture and sound were at most 1 ms apart, without counting the drift of a real device.

**Colors** are converted by the graphics card if it draws the windows. The media process then writes the picture as the decoder returned it (`lua/draw/video_frame_planes.lua`), and a small shader (`data/shaders/planes.frag`) converts it to RGB. It also turns the picture if the film needs that, and resamples it to the size of the window. If the card's process ends, the processor converts the pictures that are already decoded.

FFmpeg's `libswscale` converts everything else, in the media process: without a graphics card, covers, thumbnails and copied pictures, and films with transparency, HDR, a wide gamut or RGB.

If the file doesn't say which conversion to use, it's guessed from the size, as in [mpv](https://github.com/mpv-player/mpv/blob/master/video/csputils.c).

**Decoding on the GPU** would have to run in the GPU process (screens.md), as the driver can't be loaded into our musl process, and the process that reads untrusted files shouldn't have access to the GPU. The CPU is fast enough here for 4K at 60 pictures per second, which allows 16.7 ms each. Decoding and copying in ms, median and 95th percentile, for generated films of five seconds:

| Threads | H.264, 40 Mbit/s | H.265, 10 bits, 25 Mbit/s | AV1, 10 bits, 20 Mbit/s |
|---|---|---|---|
| 1 | 8.7, 12 | 19, 22 | 7.2, 49 |
| 4 | 2.8, 6 | 6.1, 14 | 5.6, 27 |
| 8 | 2.3, 4 | 5.4, 9 | 5.5, 22 |

## Films in the app

`lua/pdog/viewers/video.lua` shows films, and files with sound alone. It has the page, size, shape and zoom of a picture (`lua/pdog/zoomable_viewer.lua` has what both share), so moving, scaling, the lens and the transparency are the same.

- **Opening:** a file on the disk is opened by its path and never read as a whole. A film that the user opens plays right away. One that is restored after a restart is paused at its position, with its volume, speed, sound track and subtitles.
- **Drawing on the processor:** FFmpeg scales each picture to the size at which it's shown, in the media process, so the program only copies it. Scaling 1920×1080 to 1200×675 in Lua takes 44 ms per picture, more than the 33 ms that 30 per second allow. Copying 1920×1080 takes 2 ms. After the size has changed, pictures are requested in the new size
  once it hasn't changed for 150 ms; until then, Lua scales them. If only a part is visible because the user has zoomed in, pictures are requested at most in their own size.
- **Controls** are a toolbar (`lua/ui/toolbar.lua`) below the window, shown on hover: play or pause, single pictures, a timeline, mute and volume. Speed, sound tracks and subtitles are choosers (`lua/ui/chooser.lua`) above it, the latter two only if there's a choice. Buttons, keys and the marking menu run the same actions. `lua/pdog/default_configuration.lua` has
  the keys and the places.
- **Timeline:** pointing at it shows the time and the picture there. A second process decodes it, because the one that plays would lose its position. It returns a key frame in about 30 ms at 1920×1080 (at most 120 ms), and is stopped a few seconds after the pointer has left. While the timeline is dragged, the window itself shows the picture.
- **Subtitles** in files beside the film with the same name, such as `Film.srt` or `Film.en.srt`, are offered with those in the film. A file beside it is shown from the start, as in mpv and VLC.
- **Bounded work:** while the window isn't drawn, such as on another workspace, no pictures are decoded and the sound goes on. Ten seconds after a film was paused, its processes are stopped and only the visible picture is kept; playing starts them again in about 0.1 s. Each film has its own processes and its own stream on the sound server.
- **Measured** in the whole app, drawn on the processor, with 1920×1080 at 12 Mbit/s, in a headless sway that draws on the same 4 cores (Ryzen 9 9900X, 2026-12): at 30 pictures per second, all are shown, up to 3840×2160 at that size. At 60 per second, 57 to 59 are shown at 1920×1080 and 55 at 3840×2160, while other programs kept the computer busy; the others are left out. The program's own thread takes 4 ms per picture at 1920×1080 and 10 to 11 ms
  at 3840×2160; the decoder takes 5 to 24 ms, in another process. The program uses about 110 to 180 MB while playing, 370 MB at 3840×2160, and the decoders 130 to 400 MB more. Paused for ten seconds, only the program is left, and uses no processor time.
- **Errors:** a film that can't be opened still gets a window, which says why, such as that the full FFmpeg is missing and how to build it. Reload tries again.

Those 4 ms are, at 1920×1080: 0.9 to 1.5 for reading the picture from the decoder's shared memory, 1.3 to 1.6 for copying it into the compositor's buffer, and about 1.5 for the interface and messages. It was 10 ms before these three:

- **The memory of earlier pictures is used again** (`OpenVideo:recycle_pixels()`), as the system clears new memory first, which took 2 ms. A window can draw its last list again, and a magnifier can show it, so the pixels of the last pictures stay as they are until three more were drawn. What refers to an older one would show a newer picture.
- **Rows are copied as a whole** where a film can't have transparent pixels (`is_opaque` in `draw/display_list.lua`), and the surface is only cleared where the picture doesn't cover it, which is at the rounded corners. Before, that took 3.9 ms.
- **The compositor's buffer is drawn into directly** (`wayland/buffer_pool.lua`), for all windows. This also saves one picture's memory per window. Each buffer remembers what changed since it was last drawn, and that is drawn again.

Picture and sound in the app, measured with a film that has a flash and a click each second (1280×720, 60 pictures per second), from when a picture was drawn and when the sound came out of a null sink of PulseAudio, to about 10 ms: the picture is drawn 13 ms after the sound at normal speed (2 to 17), 9 ms at half speed (4 to 14) and 1 ms at double speed (−12 to 14).
It doesn't drift: over 60 s, both halves have the same mean. The compositor shows it up to one refresh later. After a jump, the first picture was at most 31 ms late, and the next ones 13 ms again. After the decoder was stopped for 0.5 to 3 s, the sound went on, and the first flash after that was in step again; the next picture came as soon as the decoder went on, and pictures moved normally again 0.1 to 0.5 s after that, as the decoder has to go through what was left out, or through everything since the last key frame.

## Audio in a folder

An audio file plays in the folder's view, without a window of its own (`lua/pdog/inline_playback.lua`). The user asked for it ("we still cant play mp3s in file browser itself"); how it works was decided by an LLM.

- **One file at a time in the whole app** (`lua/pdog/exclusive_playback.lua`): a file that starts in any folder window stops the one that plays in another. The view that started it owns it: it goes on while the selection moves, and ends when the view closes.
- **Opening the file that plays in its own window** hands it over: the folder stops and the window goes on at the same position, playing or paused as it was (0.08 s without sound). A side preview doesn't take it over; it shows the sound that the folder plays (see "Live displays"). An audio file in a window of its own is part of this, too: it's paused when another one starts, in a folder or a window, and pressing Play there stops the other. A video isn't: it plays beside whatever else does.
- **On the row:** a control (`control` and `progress` of `pdog.list_view`'s `Feed`, data for any list) that is seen while the pointer is over the row, the row is chosen, or its file plays or is paused; and a bar that can be dragged, which seeks when it's let go. In the list layout the control lies over the row's picture (a cover, or the waveform of a file without one), on a plate that is 80 % opaque so that the sign can be read on any picture; a row without a picture has it in a box in the icon's place. The plate hides most of a 24 px cover, so over a picture the control is seen only while the pointer is over the row or the file is paused. While the file plays and the pointer is elsewhere, the picture is seen, with a mark at its lower right corner: three bars on a plate of 10 px (`is_going` of `list_view`'s `RowControl`, the rules `icon_going…` and the state `going` in `pdog/theme.lua`). A chosen row that neither plays nor is paused shows its picture, too. A control that the keys are on is always seen, with its plate and a ring (Tab from the chosen row goes to its control, and once more to its bar; `:focus-visible` in a page): seen in the list while the file played, the page's CSS only read. Seen in a hidden sway, light and dark: playing with the pointer elsewhere, hovered, paused; the page's CSS for it was only read. That is `over` of `ui.layouts.grid_areas`: a name that lies where another has its place, in a window and as `grid-area` in a page. Seen and heard in a hidden sway (a cover, a waveform, an undecodable file without a picture; Play and Pause by a click on the control); for a page only the style sheet was read.
- **Space** plays or pauses the chosen audio file, or else the one that plays. M mutes it. The arrows and Home keep their meaning in the folder, so seeking and volume are on the bar.
- **Media keys** (XF86AudioPlay, XF86AudioPause, XF86AudioPrev, XF86AudioNext; in a page MediaPlayPause, MediaTrackPrevious, MediaTrackNext) play or pause and go to the previous or next audio file while a window of the app has the keyboard. Wayland gives keys to the focused window alone, and GNOME, KDE and most Hyprland and sway setups take these keys themselves and send them to the player that announces itself over MPRIS (D-Bus, `org.mpris.MediaPlayer2.*`); see the next entry.
- **MPRIS** (`lua/pdog/mpris_service.lua`, started by `startup/media_controls.lua`): the app is `org.mpris.MediaPlayer2.pdog` on the session bus (`….instance<number>` if another program has that name) while something can be controlled, and has no name otherwise, so a desktop shows no empty player. It serves `org.mpris.MediaPlayer2` and `org.mpris.MediaPlayer2.Player`: PlaybackStatus, Metadata (`mpris:trackid`, `mpris:length`, `xesam:title` from the file's tags or else its name, `xesam:artist`, `xesam:album`, `xesam:url`), Volume (can be set), Position, Rate (the speed; can't be set), the Can… properties, PropertiesChanged and Seeked; Play, Pause, PlayPause, Stop, Next, Previous, Seek, SetPosition. Raise, Quit and OpenUri do nothing or are refused. What it controls is `one_playing`'s `remote()`: a folder's file and each audio or video file's own window announce themselves there (`Stage.announce`), and the one that was announced while playing, or began to play, last has the controls; a window has no Next and Previous. The bus is connected to when something first plays, on a connection of its own, so an app that plays nothing never asks for it, and without a session bus nothing happens. A bus that was lost is tried again with the next file. Tried against a private `dbus-daemon` with `dbus-send` and `dbus-monitor` (no `playerctl` was at hand), with the null sink's recording: every method on a folder's file and on an audio file's own window, the name taken by another program, no bus at all, and a WAV with a LIST/INFO chunk, whose title, artist and album a client got as `xesam:title`, `xesam:artist` and `xesam:album`. As one audio file sounds at a time, the controls were with the one that sounded in each order tried: a window, then a folder's file; that window again; the folder again, then a second window; Pause silenced the recording each time. Not tried: a real desktop's keys and display, a video, the bus going away.
- **The bar** of a video's window (`View.toolbars`) is shown for it: play or pause, previous and next audio file of the folder in the shown order, the timeline, the time, mute, volume, the name.
- **What moves with the sound** (`sound.visualization`: `spectrum`, `oscilloscope` or `none`) is in the folder's bar where it's at least 760 px wide; a click on it plays or pauses, as a click in the file's own window does; the button beside it (from 560 px), or the action Next visualization, goes to the next kind and keeps it as the setting. With `none` nothing is computed, and the button stays. See "Live displays" below.
- **`sound.after_playing`:** `stop` (default), `next` or `repeat`. After a file that ended with nothing following it, the bar keeps the file at its start with Play, and the row is a plain one again; the bar goes when another file plays or with its Close player button (×), which also ends a file that plays.
- **Position and volume** are kept in the record of the file's own window (`kept_view`, `keep_view` of `way.Around`): on pause, on a seek, every 30 s, and when it ends or another file begins. The window then opens there. `sound.default_volume_percent` and `sound.master_volume_percent` apply.
- **What plays it** is behind `playing_here.Voices`: FFmpeg and the sound server in a window (`pdog/sound_voices.lua`, only files on a disk), the browser's `<audio>` in a page (`browser_client/audio_element_player.lua`).
- **Length** of MP3, FLAC, Ogg (Vorbis, Opus) and WAV comes from `lua/video/container_metadata.lua`, without a decoder. An MP3 without a Xing, Info or VBRI header gets its length from the bit rate of its frames: if those in its first 64 KiB and at three places further on all have one bit rate, from that, exact to a frame. Otherwise the frames in 8 KiB at each of 32 places spread evenly over the file are measured, so 256 KiB are read whatever its size. Generated files of 300 s with a variable bit rate and no header, a tone followed by noise and the reverse, were shown as 8:09 and 3:32 before and are 5:02 and 4:55 now; one hour of a tone is 59:53 (before 59:31).
- **Delay,** measured from the key or the click to the sound in a recording of a null sink, to about 0.03 s, with files of 5 minutes (MP3 with a variable bit rate and a cover, FLAC, Vorbis, AAC, Opus) and WAV, on PulseAudio 17.0 and PipeWire 1.6.11: 0.22 s for the first file after the app started, 0.06 to 0.14 s for each later one; 0.03 to 0.15 s from a click on the timeline to the sound of the new position, with at most 0.09 s of silence; 0.03 to 0.05 s to resume. Each format was heard at the right position after a seek, as the trial files change their tone every 30 s.
- **Tried** in a hidden sway with a null sink of PulseAudio: control, Space, the bar, seeking, previous and next, `after_playing = "next"`, both layouts, WAV, MP3, FLAC and Ogg, and the own window going on from the kept position. Also: `repeat` (a 4 s file loops without a gap), mute and the volume slider (heard in the recording's level), a one-hour MP3 (starts in 0.11 s, a seek to 75 % is heard 0.12 s later at the right place), the media keys, and quitting while a file plays: after the next start the folder is back, nothing plays and no bar is shown. In a page, tried in headless Chrome through its DevTools protocol: the control and Space play and pause (FLAC, MP3, Ogg), the next file follows with `after_playing = "next"`, a file starts at `sound.default_volume_percent`, and the bar stays after the last file ended. The `sound` settings are those from when the page was loaded, and `sound.master_volume_percent` is applied to the `<audio>`'s volume (seen: 80 % default and 50 % master give 0.4, the bar's slider at 50 % gives 0.25). In a page's list, a key that types and is bound to an action that takes it now runs the action before the list uses it (`bound` of `browser_client.dom_renderer`), as in a window; before, Space only chose the row again.

## Live displays

What moves with the sound that plays. The user asked for it ("i do mean live kind BUT useful kind important too"); what it is was decided by an LLM.

- **The samples** are those that went to the output: `Player:read_recent_samples()` (`lua/video/video_player.lua`) gives the last `sample_count` before the sample that is heard now, by the output's clock, mixed to one channel. The player keeps one second of them anyway, so nothing is decoded for it, and it's in step with what is heard. It works for a video's sound too.
- **The spectrum** is `lua/audio_analysis/spectrum.lua`: a Hann window and a radix-2 FFT of 2048 samples in plain Lua, 32 µs with the compiler on (3 ms without). `lua/audio_analysis/spectrum_bars.lua` makes bars from 40 Hz to 16 kHz on a log or mel scale from −72 to 0 dB, which fall slowly, with marks that hold the peaks; a page uses it with a browser's AnalyserNode.
- **A voice's `look()`** (`playing_here.Voice`) is where a view gets them: the wave, the decibels and the rate, or nil while nothing sounds.
- **`lua/pdog/audio_level_animation.lua`** makes what is drawn, each time it's drawn, of the sound at that moment, and says 4 ms later that it's different while something sounds or bars still fall. A surface draws again when its screen has shown the last frame, so the display moves at the screen's refresh rate, and nothing is measured for what nobody draws. Before anything has sounded, as in a window that was restored paused, the values are the empty display (bars at zero, a flat line), so such a window isn't an empty frame. While something plays and its samples aren't there yet, as before the output has begun, it says every 50 ms that it's different, until they are: before, it was made once and stood still until something else drew the window (seen: a 5 s WAV opened in its own window played to its end with an empty display). `lua/pdog/player_spectrum.lua` is the `look()` of a `video.player`.
- **In the folder's bar** it's a `levels` part of `ui.toolbar` (`toolbar.draw_levels` draws it anywhere). It's a part of its own in the UI tree (`elements.part`), and only its `values()` reads the key that is written for each frame, so a frame makes and draws that drawing again and nothing else of the bar or the window's controls.
- **In an audio file's own window** (`viewers/video.lua`) it's what the window shows if the file has no cover (480 × 160), and the lower 30 % over a cover, on the fill color in both, so that it's seen whatever is behind the window. The window is drawn when playing begins, as nothing else draws it then. The action Next visualization and a button in the window's bar change the kind; a click on the display plays or pauses, as everywhere. While the kind is `none`, a file without a cover has the small window with the name, and gets the display when the kind changes (seen: opened with `none`, then Next visualization).
- **Another view of the file that plays,** such as the side preview beside the folder that plays it, or a paused window of a file that a folder then plays, shows that sound: `one_playing`'s `sounds(is_it)` and `look(is_it)` give what the holder plays (a Holder's `look`), and the view is drawn when that begins or ends (`watch`). The view says which addresses are its file's, by the path, as one file has another address in each folder view that reaches it. Seen in a hidden sway with the side preview: bars while the folder's file plays, falling when it's paused, empty for another file.
- **In a page** (`lua/browser_client/audio_element_player.lua`) the sound of the `<audio>` goes through an AnalyserNode (2048 samples, no smoothing of its own) of one AudioContext, which is made when a file first plays, as a browser lets none run before the person has done something; the node is connected only once the context runs, so a context that stays suspended can't silence the file. Its levels get 13.56 dB added, so that 0 dB is a full sine as with `audio_analysis.spectrum`. `moving_levels` and `audio_analysis.spectrum_bars` make the same values as on the desktop; they're drawn as a CSS `polygon()` in the property `--levels` of a `<button class="bar_levels">` in the bar (`ui/style_sheet_css.lua` clips its `::before` with it), set directly on that element each frame that differs, so the page isn't described anew 30 times a second. A click plays or pauses and the button beside it goes to the next kind, as in the window's bar (read only, after the merge with the desktop's change; in the trial a click still changed the kind); the kind is kept for as long as the page is. Seen in headless Chrome with a 220 Hz tone: the spectrum's tallest bar at that place, the oscilloscope a sine of the tone's amplitude, nothing while paused, the button gone with `none`.
- **The spectrum's form** is `sound.spectrum_shape`: `smooth` (the default) or `bars`. Smooth is one filled curve through the heights the bars would have (Catmull-Rom, `ui.curve`), flat to both edges, and the held peaks are a line above it instead of a mark over each bar. The button with the bars sign and Next visualization go through four looks, smooth spectrum, spectrum bars, oscilloscope and none, and write `visualization` and `spectrum_shape` (`moving_levels.kind_of`, `settings_of`); what draws gets the kind `smooth`. In a page the curve and the band of the peaks are the `--levels` polygon. The user: "smooth vs pars" (read as: smooth versus bars); that smooth is the default, that it's a step of the same button and what the curve is were decided by an LLM: both of the user's remarks on the look were against rectangles, and the bars are one click away. Cost as under Cost below, a 60 s file: in the folder's bar 30 to 32 % of a core smooth and 27 % with bars, in the file's own window 26 to 31 % and 20 % (the position's drawing included). The shape is filled as a column for each pixel; as a path it took 43 % in the own window.
- **Settings:** `sound.visualization`, `spectrum_shape`, `spectrum_bars`, `spectrum_scale`, `spectrum_fall_ms`, `spectrum_hold_ms`. The colors are the bar's own.
- **Cost,** measured in a hidden sway drawn on the processor at 60 Hz on two cores, the app's own process over 10 s while a file with a changing spectrum plays, the bar is shown and the pointer moves twice a second (a bar whose pointer rests goes away after 2.5 s, and then nothing is drawn); other programs ran on the computer, and the same measurement repeated differs by up to 3 points: 10 to 13 % of a core with `none`, 17 to 20 % with the spectrum and 19 % with the oscilloscope at about 60 frames per second in the bar, 19 % for an audio file's own window with its spectrum. So a frame in the bar costs about 1 ms: the popup's tree is walked, the drawing is rasterized and the buffer is sent. Before, a frame cost 4 ms (28 % at 30 frames per second, 36 % at 60): the toolbar's `parts()` read the key of each frame, so with each frame the whole bar was made again, and with it every control beside the window, each of which made the list of all controls again (`controls` of `resource_window.lua`), as did each showing of the window several times. That list is now kept in `desktop_presentation.lua` until something it was made of is written, and for at most 50 ms. The own window draws its whole content for each frame, as for a video's frame; that isn't changed.

## The waveform timeline

The timeline of an audio file is its waveform, one filled shape (`toolbar.wave_groove`): for each pixel of the slider from the least to the largest sample under it (of all measured stretches under it, or between the two nearest ones where there are fewer stretches than pixels), at least a pixel high. It is cut exactly at the position: the played part has the slider's color, the rest the line color; where nothing is known yet there are dashes. Until December 2026 it was a bar 2 px wide every 3 px, colored whole; the user: "why's its waveform made of little rectangles". With the shape, playing costs the same as with the bars within what repeats differ by (23 and 19 % of a core for the 14 s and the 60 s file under "The position moves by itself"). In the folder's bar, the file's own window, and a row's bar where it's at least 100 px long. The user asked for visualization ("waveform, fft or whatever etc idk", "useful kind important too"); what it is was decided by an LLM.

- **Peaks** are the least and the largest sample of each of at most 4096 stretches of the file, all channels mixed, as int8, and a bit for each stretch that says whether one of the samples looked at was at full scale (0.999 or more) in one of the channels, before they were mixed; and the same pairs once more as int16 (`int16_pairs`), for a tile, which shows a quiet file enlarged: 25 kB for any length (`lua/video/peak_finder.lua`, the request "read_peaks" of `lua/video/sandboxed_video_decoder.lua`, `OpenVideo:read_waveform_peaks()`). The process answers every 250 ms with what it has. Of a file up to 34 minutes the beginning is seen first, and if it is longer than it says, each two pairs become one.
- **A file of more than 34 minutes isn't decoded whole** (December 27; the user: "we might want to make sure we can preview even for 1gb audio file"). Where a stretch is half a second or more, a quarter second of it is decoded, at an uneven place in it, and the process jumps to the next: at most 17 minutes of sound are decoded, whatever the length (`BURST_SECONDS`, `MIN_SKIPPING_RATIO`). The stretches are gone through four times, every 64th, 16th, 4th and then all, and each round is answered, so the first answer, after 64 jumps, already covers the whole file coarsely; a stretch that isn't measured yet has the values of the one before. The frame that comes first after a jump says where the jump landed. In a file without an index (an MP3 without a Xing or Info header, raw AAC) FFmpeg finds a time by reading on from the last place it knows and forgets most places it has passed, so a jump back lands hours early (seen with a 7 hour MP3 without a header: every stretch but each 64th had the level of the file's first minutes): then the file is opened anew and gone through once, forward. If that lands wrong too, or the file finds no time at all, it is decoded from its start as before. What it costs: the length has to be right, as the file says it (a file that is longer than it says is shown up to there, where it was shown whole before); what sounds only between two bursts isn't seen; and the bit for full scale is set only where a burst meets a clipped sample. Files of about 1 GB, made up, in a box of 4 cores, from the app's start to the tile's waveform (the window is there after 0.8 s), before and after:

  | | length | before | after |
  |---|---|---|---|
  | WAV, 1.0 GB | 1 h 34 min | 5.1 s | 2.1 s |
  | FLAC of noise, 727 MB | 1 h 35 min | 7.9 s | 4.7 s |
  | MP3, 320 kbit/s, no header, 1.0 GB | 6 h 57 min | 30 to 32 s | 4.4 s |
  | the same with an Info header | 6 h 57 min | not measured | 4.3 s |

  Before, the time grew with the length, and the tiles of the other audio files in the folder waited behind it, as one file is measured at a time.

  **The tile shows the first round and is drawn again as more is known** (`small` of `viewers/video.lua`; a Way may tell `pdog.thumbnails` a better preview of the same thing after the first). The process doesn't answer before the first round is through, so what is shown always covers the whole file. **A long file gives way:** once its first round is there and a file waits of which nothing is known, its measuring is ended, and begun anew when no such file waits (`give_way` in `pdog/sound_peaks.lua`); what is shown of it stays until the new measuring knows more. So still one process measures at a time, and a long file's later rounds hold up nobody's first picture; what it costs is the first round a second time (for an MP3 without a header that is reading the file once more). From the app's start (the window is there after 0.8 s and fades in until 1.5 s, which hides what comes earlier):

  | | first picture | complete | a short file beside it |
  |---|---|---|---|
  | WAV, 1.0 GB | by 1.6 s | 2.4 s | 1.0 s |
  | FLAC of noise, 727 MB | by 1.6 s | 4.5 s | 1.1 s |
  | MP3 with an Info header, 1.0 GB | by 1.6 s | 5.1 s | 1.8 s, after the MP3's first round |
  | MP3 without a header, 1.0 GB | 1.8 s | 4.5 s | 1.1 s |

  Six WAV files of an hour each (8 kHz, 29 MB) beside three short ones: all nine tiles had a picture after 2.1 s, the long ones coarse, and those were complete one after the other from 2.8 to 8.3 s; before, the last one's tile would have been plain until then. The app's process had 118 to 123 MB of its own before and after (the same as with small files), the decoding process 11.5 MB. The keys moved the selection while it was measured, before and after.
- **A process of its own** decodes the file for it, of a Film of its own (`lua/pdog/sound_peaks.lua`), one file at a time, the one that plays first. Playing isn't held up.
- **Not every sample of a long file is looked at:** where a stretch has 512 samples or more (a file from about 45 s at 48 kHz), about 256 samples of it are looked at (`EXAMINED_SAMPLES_PER_PAIR` in `lua/video/peak_finder.lua`), at uneven distances, so that a tone doesn't always meet them at the same place. The reason is that the decoding process runs without LuaJIT's compiler, where every sample of an hour would take about 20 s. So the peaks can miss a single clipped sample, or any peak that is shorter than the distance between two samples looked at. That is accepted for the timeline, which shows the envelope and where the file is loud or silent; it is not a measurement of clipping. The bit for full scale has the same limit: it's set where one of the samples looked at was clipped, so a stretch with many clipped samples has it (a clipped half second in the right channel alone of a file of 1 h 46 min, where a stretch is 1.55 s: set) and one with a single clipped sample mostly hasn't (not set, same file). The timeline doesn't show the bits; the spectrogram's overview does (“The spectrogram” below). Two channels are mixed in Lua as FFmpeg mixes them (their sum times √½), from the same floats the bits are read from, so nothing is converted twice: the pairs of that file are byte for byte what they were, and the pass took 4.5 to 5.2 s against 5.9 s before. Other counts of channels are converted a second time for the bits (not tried).
- **Kept** in `peaks/` of the app's cache folder, named by the MD5 of the path, with the path, size and modification time in its head. The head's first line names the format ("pdog peaks 3", with the bits and the int16 pairs); a file with another one is measured again and replaced, and the list has its new size. Nothing is kept of a file on an encrypted or removable disk (`place_of`, the rule of thumbnails). 256 files' peaks stay in memory.
- **The cache folder's limit** is `sound.max_waveform_cache_mebibytes` (128 by default, about 5,000 files; 0: nothing is kept). When a newly written file puts the total above it, the least recently used files are removed until 90 % of it is left, so most writes remove nothing; the file just written stays. What is there is in `peaks/list`, one line per file with its size and when it was last used, as `image.thumbnails` does it: a use is noted at most once a day per file, with one appended line, and a file whose peaks stay in memory isn't noted again in that run. The list is read once per run, with the first file that is read or written, and written anew without replaced lines when the first line is added; the folder itself is gone through only when there is no list. Removing sorts the whole list, once per 10 % of the limit. Seen in a hidden sway: four files of 8.3 kB from one run, then a limit of 0.03 MiB and three more files in the next run: the four older ones were removed and the three new ones stayed.
- **Drawn** by `toolbar.wave_groove` (`lua/ui/toolbar.lua`): `peaks()` of a Slider, `wave` of `ui.page_description`' Range and of `list_view`'s RowProgress. Pointer handling is the slider's.
- **On a tile,** an audio file without a cover is its waveform (`small` of `viewers/video.lua`, `sound_peaks.picture`), once it covers the whole file (of a long file coarsely at first, see above); until then it is the plain tile. Seen with a WAV and an Ogg file beside an MP3 with a cover. The tile's waveform doesn't have the true levels, as the timeline's has: it is enlarged by one factor for the whole file, so that its loudest stretch just reaches the tile's edge and nothing is cut off; a file that is loud throughout is so drawn at its true level. Only where the loudest stretch is more than twice as loud as what all stretches but one in a hundred stay below, such as a single click in quiet material, the scale is by those, and the click ends at the edge. It is enlarged at most 1000 times (60 dB), so that the noise of a silent recording stays small; and the picture is as high as it is wide, where it was half as high (`SHARE_ABOVE`, `CUT_FROM`, `MOST_GAIN` in `pdog/sound_peaks.lua`). Until the correction of December 27 the scale was always by the one in a hundred. A stereo file whose channels are alike and near full scale has flat tops in any waveform here, the timeline's too: the peaks are of both channels mixed as FFmpeg mixes them (their sum times √½), which is up to 1.41 and is cut at 1; seen with the made-up full-scale file, while the same tone in one channel has its round tops.
 The user: "audio waveform in the folder item preview kinda really small", "it might be very quiet but still tiny line not super useful"; what it is was the coordinating agent's pick (questions.md). It is drawn from the int16 pairs: a tone at −40 dB has two steps in int8. Nothing of a tile's picture is kept on the disk, so every tile is drawn the new way from the next start on; the kept peaks of the old format are measured once more. Seen as tiles from the smallest to the largest size with a 220 Hz tone that swells, at full scale, −20 dB and −40 dB, and at −40 dB with one click at full scale: before, a block, a thin shape, a line, and a line with a cross; after, the same shape in all four, with the click as a line through it, and the same shape with round tops for a full-scale tone in one channel. The picture has the theme's secondary text color (`colors.secondary_text`, what a tile without a picture writes its file ending in). It is an image with fixed pixels in the memory of `pdog.thumbnails`, so the color is part of what `looked` in `pdog/start.lua` says of an audio file, and the tiles of audio files are made again when it changes (a cover is read again then, too). Seen light, dark and light again, as tiles and in the list.
- **In a page** the computer sends 128 columns of them as numbers (`lua/audio_analysis/waveforms.lua`, carried; `lua/pdog/serving_waveforms.lua`), as code in a page can't read bytes; they are `columns` of the Wave. The slider stays an `<input type="range">` with `data-wave`: `ui.markup` writes the outline as a CSS `polygon()` into `--wave` and the value into `--at`, and `ui/style_sheet_css.lua` clips the slider's track with it and colors it up to the value. Clicks and keys are the input's own. Seen in headless Chrome with the 24 s tone: the same shape in the bar and in the row, the played part darker, and a click in the middle of the timeline, above the waveform, went to 0:12.
- **Tried** in a hidden sway with a null sink of PulseAudio, with a generated tone that grows, stops, comes in bursts, clips and falls (24 s WAV) and a one-hour MP3: the shape is that of the file in the row, the folder's bar and the own window; the hour's waveform arrives from left to right and is complete about 4 s after Play while the sound goes on; a second start reads it from the cache folder.
- **The position moves by itself:** a slider can have `live` (`ui.toolbar`'s Slider, `ui.page_description`' Range): its drawing is then a part of its own (`toolbar.live_groove`) that asks for the value when it's drawn, so the bar and the row aren't made anew for it. While a file plays, the players (`playing_here`, `viewers/video.lua`) write `position` for the screen's next frame (`pdog.animation_frames`), or as much later as the file takes for 1/2000 of its length (half a pixel on a timeline of 1000): a 14 s file is drawn at every frame, a 3 minute one 11 times a second. Paused, or with nothing that draws it, nothing is scheduled. Before, the position was drawn when the quarter second changed, with the whole bar. Measured as under Cost above, visualization `none`, the bar and the tile's row shown, 60 Hz: a 14 s file on the bar's timeline of 328 px: 6 draws a second with jumps of up to 7.1 px before, 62 a second with at most 0.6 px after, for 23 % of a core instead of 10 %; a 60 s file: 6 a second and 1.7 px before, 33 a second and 0.3 px after, 20 % instead of 12 %; in the file's own window (60 s, 488 px): 4 a second and 2.5 px before, 34 a second and 0.3 px after, 9 % instead of 6 %. Paused: the same as before within what repeats differ by (0 to 1 % with the pointer resting). A drag was shown within 20 ms of the pointer before and is now; after letting go the marker doesn't go back.
- **The position stops at the end without a sound server too:** `video.video_player` decodes on as its clock goes (`update`), not only when the sound server takes samples. A file's end is only known from where its samples end (`find_end_seconds`); without a server nothing took samples, the end stayed unknown and the clock ran on: a 20 s WAV read "0:28 / 0:20" and "0:36 / 0:20" 28 and 37 s after it was opened in a box without any sound server, and "0:20 / 0:20" after the change; with a null sink it stopped at 0:20 before and after, and 20.00 s were heard. The time went at the clock's pace in both (0:11 after 11.6 s with the opening).

### Not built yet, for whoever goes on

Agreed with the coordinator on December 27, in this order; nothing of it exists.

- **The waveform in a page arrives whole:** `read_waveform` of `audio_analysis.waveforms` answers once all of the file is measured (about 4 s for an hour of MP3), and until then the timeline is the plain slider. A page's tile of an audio file without a cover is not its waveform either.

**The trial box** for sound: `scratchpad/sound2-trial/box.sh GO.sh` runs `pre.sh` and then GO.sh in a bwrap box with a headless sway (no X, pixman), a PulseAudio of its own with a null sink (`pre_pw.sh`: PipeWire with WirePlumber instead, chosen with `PRE=pre_pw.sh`), and `parec` on the sink's monitor. `mark NAME` notes the recording's size when something is done, `fin` prints the runs of silence and sound with their tones among the marks (`heard.lua`). `MUSIC=dir` chooses the files: `steps` (the tone rises every 2 s), `real` (5 minutes, every 30 s, five formats, one with a cover), `big/hour.mp3`, `eight`. `g1.sh` to `g13.sh` are the trials; `page/brun.sh FOLDER snd2.js` is the page in headless Chrome (the page owner's scripts, copied).

# The spectrogram

An audio file's frequencies over time, as another view in its window: Ctrl+T or "Show as spectrogram", and "Show player" to go back. The user asked for visualization ("waveform, fft or whatever etc idk", "i do mean live kind BUT useful kind important too"); what it is was decided by an LLM. It is there to show what people look for in a file: where a lossy file cuts off, clipping, silence.

- **A view of the film Way** (`lua/pdog/viewers/spectrogram.lua`, an Other of `viewers/alternative_views.lua` around `viewers/video.lua`), for a file with sound and without video. The film's view stays open behind it, so the sound goes on across the switch, and the bar, the choosers, Space and the other keys are the player's own (`Playing`, which the film Way hands over with `shared`). Zoom and place are kept for the window like an image's, under a name of their own; the window opens in this view again after a restart.
- **The picture** is a `Source` of `lua/image/large_image.lua`, which answers for tiles at a resolution as an SVG does (`lua/pdog/sound_spectrograms.lua`), so zooming, scrolling and the tile cache are those of images. As it's seen first it has at most 2048 columns and 512 rows, whatever the file's length, so the window has the shape of a picture and not of a strip. Each step in is twice as large, down to one column for every 512 samples (`finest_mipmap_level`); its rows are then more than the 1024 frequencies of a spectrum, and lie between them.
- **The app computes, the decoding process only decodes:** that process runs without LuaJIT's compiler, where a spectrum of 2048 samples takes 3 ms against 32 µs in the app. An `OpenVideo` of the view's own (`OpenVideo:read_samples()`) delivers the samples, so the one that plays isn't held up, and its process is ended 3 s after the last tile. The app measures them (`lua/audio_analysis/spectrogram.lua`: Hann window, `audio_analysis.spectrum`) for at most 4 ms in a turn of its loop, one queue for all files and windows, and looks at the clock after each spectrum. The turns are given by the timers of the UI that shows it, which run once in a turn of the loop and with the same time for all windows; the system's clock (`sockets.wake`) is served at every wait, and a turn waits for the compositor several times, which put up to four slices and 10.7 ms of this work into one turn.
- **A column that covers more than 512 samples** is the loudest of up to four spectra spread evenly over it. Where they lie apart, only their samples are asked for. The decoding process decodes all that lies between two questions less than 2 s apart and 0.5 s before a question otherwise (`lua/video/sound_decoder.lua`), so a column gets as many spectra as cost at most 1 s of decoding: at 44.1 kHz four up to 1.5 s a column, one at 3 s a column (an hour's overview), two beyond. Before that rule an hour's overview decoded the whole file (7 s); now it's there after 2.5 s.
- **Levels are kept as bytes,** −120 dB to 0 dB for each of the 1024 frequencies of each column, in strips of a tile's columns (0.5 MB, 32 MB in all, in memory only). Rows and colors are applied when a tile's pixels are made, so `sound.spectrogram_scale` (`log` from 40 Hz, `mel`, `linear`; all up to half the sample rate) and `sound.spectrogram_colors` (`magma`, `viridis`, `gray`; the first two from ten published colors each, with straight lines between) decode and measure nothing again (seen: no strip was measured for either change). Tiles above each other share a strip. Nothing is written to disk.
- **Clipping:** a column in which a sample of any channel reaches 0.999 has a red tick in the top rows. A tick is three columns wide, as a picture is shown at down to half its size. Where a column's spectra are near enough to be decoded through (up to 1.5 s a column at 44.1 kHz), all samples of it are asked for and looked at, so nothing is missed. Where they lie apart (the overview of a file of more than about 50 minutes), the ticks also come from the waveform's peaks, which look at a quarter second of each stretch of such a file (`Peaks.clipped`, a bit for each of 4096 stretches; only for the first sound of a file on a disk), once those are complete: the tiles are painted again then, without measuring. Those meet a stretch with many clipped samples and mostly miss a single one (“The waveform timeline”); since December 27 a long file's peaks are bursts and no longer samples spread over the whole stretch, so clipping that lasts less than a stretch is met only by chance, and what follows wasn't tried again. Seen before that with 1 h 46 min of a tone, clipped for 2 s in both channels at 20:00, for 0.5 s in the right channel alone at 1:00:00 and in one sample at 1:30:00: ticks at 20:00 and 1:00:00 in the overview and one step in, none at 1:30:00. Silence, and what isn't measured yet, is the map's darkest color.
- **Labels:** frequencies along the left edge of what is seen and times along its top, drawn over the tiles like the position: round values that are at least 28 and 72 pixels apart at the current zoom, even steps on the linear scale and for time ("0 Hz", "2 kHz", …; "0:05", "0:10", …, with tenths below a second), numbers with one digit on the others ("100 Hz", "200 Hz", "500 Hz", "1 kHz", …), white with a dark halo so they're read on every color. The times are at the top because the player's controls lie over the bottom when the window fills the screen. The window's note (`View.notes`) says the frequency and the time under the pointer ("12.8 kHz · 0:16.1"), which `ui.zoomable_plane` tells with `plane:tell`.
- **The position** is a line drawn over the tiles each time, again when it has moved a pixel (at most every 16 ms, at least every 250 ms while it plays). A click goes to that time; dragging scrolls, as on an image.
- **Seen** in a hidden sway with a null sink of PulseAudio, with generated files: noise that is low-passed at 16 kHz and then 11 kHz after 10 s each (two shelves), a tone that grows, stops, comes in bursts and clips (ticks over the clipped 2 s and where it reaches full scale; the silence is black), tones in steps (a click at 21.5 s was heard as that step's tone 0.3 s later; Space paused and resumed; the sound went on through Ctrl+T back to the player), zoom with + and scrolling by dragging (no seek was heard), all three scales and color maps by changing the settings file while it was open, quitting and starting again (the same view and zoom, paused at its position), an MP3 with a cover, a video (the action isn't offered), and a one-hour MP3.
- **Cost,** on two cores shared with sway, the sound server, the player and the decoder (Ryzen 9 9900X, 2026-12): a strip of 512 of the finest columns (5.9 s of sound) takes 22 to 75 ms from the first question to its pixels, a short file's first picture 0.12 to 0.17 s; a 5-minute MP3's first picture 0.5 s and each further strip 0.1 to 0.23 s; the hour's first picture 0.66 s, its overview 2.5 s, and a strip 0.2 to 1.4 s the further in the cheaper. With the hour file, a turn of the app's loop (its busy time, without the wait) has one slice of this work, of at most 5.4 ms (3.3 to 5.4 ms as the longest in each part of the run); the longest turn with such work in it was 43 ms and without it 27 ms, the rest being the window drawn again as a tile arrived or after it was resized. A slice is over 4 ms when the app is taken off its core in the middle of a spectrum: single spectra took 0.5 to 3.4 ms instead of 0.035 ms about 70 times in a run, and each time the thread had waited for a core for just that long (`/proc/thread-self/schedstat`), the two cores being shared with both decoders, sway and the sound server. The app's memory with the hour file: 83 to 92 MB in the player, 130 MB with the overview, 408 MB after zooming in eight steps and scrolling, which is the image tiles' limit of 256 MB for all pictures.
- **In a page** a file with sound alone has its spectrogram below the browser's player (`lua/browser_client/playing.lua`): a `<figure>` with the picture as an `<img>` (its `alt` says the file, the highest frequency and the length), the frequencies and the times as two labeled `<ol>` over it, and a line at the position that follows the player's `timeupdate`; a click in it sets the player's `currentTime`. The computer makes the picture as a window sees it first, at most 2048 by 512, in one JPEG, with the scale and the colors of its own settings (`lua/audio_analysis/spectrogram_images.lua`, carried: `look` and `read`; `lua/pdog/serving_spectrograms.lua`, which keeps a file open for 10 s after it was asked for). The scales and the round values are `lua/audio_analysis/spectrogram_axes.lua` for both. Seen in headless Chrome with the 30 s of noise: the picture 1292 by 512 with both shelves, "10 kHz" to "50 Hz" and "0:00" to "0:25", the line at 7.6 % after 2.35 s, and a click in the middle went to 0:15. Not there in a page: zooming and scrolling into finer steps (only the browser's own zoom), the ticks' peaks for long files (the picture's own samples only), the note under the pointer, a new picture when the settings change, and the file's view doesn't grow for the figure where the page has given it less room (it scrolls). The serving side has no window to give it turns, so timers of its own do, run by the system's clock: there several slices can come in one turn of the app's loop again. Not tried: a long file, a phone, another browser.
- **Not built, not tried:** Reload isn't offered in this view, and a file that changes while it's open keeps its old picture. A file whose length nothing knows has no spectrogram. Only the sound track that is heard when the view opens. Not tried: files with more than two channels, sample rates other than 44.1 kHz, a real music file, a compositor that draws on a GPU, and several spectrograms at once. An image's viewer also fetches the middle of the next finer step ahead (`lua/image/tiled_image.lua`), which for the hour is three more strips of about 1.2 s each after the overview.

## The FFmpeg builds
## The FFmpeg builds

Both builds have the same version and functions, so `lua/c/ffmpeg.lua` works with either. `lua/video/ffmpeg_libraries.lua` finds them.

| x86_64, stripped | Reads | Size | gzip |
|---|---|---|---|
| **`ffmpeg_small`** | pictures and songs; recognizes films | 5.8 MB | 2.4 MB |
| **`ffmpeg`** | everything that FFmpeg can decode itself | 23.9 MB | 10.2 MB |

- **Files are opened with the small build first,** which takes 15 ms. The full one is used if the file has pictures other than a cover, or something the small one can't read.
- **The full build is too large to include,** so `bin/luajit lua/built_from_source/ffmpeg_build.lua` builds it on the user's computer in a few minutes, into `~/.local/share/pdog/libraries`, named by its SHA-256. If it's missing, the error says how to build it. Until it's removed from git, the one in `native/` is the fallback. A function to download it exists, but nothing uses it, as it hasn't been published anywhere.
- **It has to match the known checksum.** Builds are reproducible, since they run in a fixed Alpine Linux environment. If Alpine changes its compiler, the script reports a different result, and the checksum has to be updated.
- **ARM and Windows** only have the full build in `native/`, which then reads everything.
- **The small one plays** MP3, MP2, AAC, ALAC, FLAC, Opus, Vorbis, WavPack, Monkey's Audio, AC-3, E-AC-3, WMA 1 and 2, and common WAV and AIFF files, also in MP4, Matroska, WebM, Ogg and CAF.
- **Both are a single library** with `libdav1d` and zlib included. FFmpeg's own AV1 decoder needs a GPU.
- **Not included:** encoders, filters except bwdif, devices, network and FFmpeg's programs. Code that isn't there can't have security holes. For a film from the network, the program passes the bytes.
- **Our changes** are in `data/c/ffmpeg/source/ffmpeg.patch` (the size limit for JPEG and PNG) and `data/c/ffmpeg/source/comb.c` (deinterlacing). The LGPL requires publishing them.

`data/c/claims/ffmpeg/looked-up.claims` has the checked facts about FFmpeg's functions, each with its place in the source. They were looked up by hand, as FFmpeg's comments have no fixed form. A mistake there can only affect the media process. `AV_NOPTS_VALUE` (-2^63) is the only integer beyond 2^53 that Lua gets.

### Licenses

- **FFmpeg as built here is LGPL 2.1 or later:** without `--enable-gpl` and `--enable-nonfree`, as a separate library, with the source available ([FFmpeg's checklist](https://ffmpeg.org/legal.html)). dav1d is BSD.
- **x264 and x265 would make all of FFmpeg GPL.** Whether that would extend to our Lua code in the same process, or to the whole program, is a legal question.
- **Patents** are separate from licenses. AV1, VP9, Opus, FLAC and Vorbis were designed to be royalty-free [M].

**Open decision for the user:** whether to include an encoder for H.264 or H.265. Saving films (making.md) uses the FFmpeg program that is installed on the computer, which can have x264. For an encoder of our own, AV1 or VP9 with Opus would need no GPL parts, but H.264 plays on more devices.

## Tests

- **Exact positions:** 71 films of 600 pictures and 38 sound tracks, made by FFmpeg with various codecs, open GOPs, variable rates and late starts. All jumps, steps and numbers gave the same picture as playing. Sounds are at the right position; AC-3 and E-AC-3 differ by added noise, MP2 and Opus by about one step of 16 bits.
- **Damaged films:** 32,000 randomly damaged variants of 465 small films. FFmpeg crashed on one, which divides 0 by 0 for a reserved color matrix number (ITU-T H.273); we now treat that as unspecified. Another had times that no Number can hold. Both are in `data/tests/film/` (`odd.mov`, `when.ivf`). One process out of about 30,000 exited with status 1 while opening a film. This couldn't be reproduced, and the cause is unknown.
- **Damaged pictures:** 15,000 variants of 27 pictures in 14 formats, and 6,000 of HEIC files. No process crashed.
- **HEIC with tiles:** 15 files from phones, cameras and test suites, compared with libheif 1.23.7. In 13, all colors are within 4 of 255. One has transparent overlays, which aren't supported. In one from a Sony camera, the bitstream and the container disagree about the black level; we follow the container, as the standard says.
- **FFmpeg 9.1 has two bugs with overlaid pictures in HEIC:** negative positions are read as unsigned, which we correct, and the background color uses the lower 8 of 16 bits, which we can't detect.

**Not tested:** a real speaker and its clock over hours; films and raw pictures from cameras; the sandbox on aarch64, as the emulator has no `seccomp`; how converted HDR looks.
