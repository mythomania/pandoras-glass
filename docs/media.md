# Sound and film

A design. Its first seven steps are built: sound by itself, `lua/sound/`, starting and locking a process, `lua/locked/`, FFmpeg with its bindings,
films, their subtitles and their player, `lua/film/`. So are pictures, `lua/picture/`. Writing isn't. `bin/luajit examples/run.lua film FILE` plays a film, and
`bin/luajit examples/run.lua pictures FOLDER/*` shows pictures. It uses the words of `types.md` and `c.md`.

How each statement is known: **[T]** tried, **[R]** read in the source named, **[C]** concluded, **[M]** from memory and
not looked up. Tried on a Ryzen 9 9900X with FFmpeg 9.1, built for musl, while other work kept the machine at a load of 28
to 50. So times are too long rather than too short. No sound was played, and the user's sound server was never asked:
the sound servers in the trials ran in a sandbox without devices or network. Section 9 has the trials.

## The short version

- **FFmpeg runs in a second process of ours, with direct bindings, and may do nothing but calculate.** The file is
  opened before and handed over. Asking the process costs 0.02 ms. A picture of 1920×1080 costs 0.3 ms more for being
  copied, and opening a file takes 70 to 100 ms, of which FFmpeg itself needs 60. [T]
- **For whoever uses it, almost nothing changes**, and two things get better: a file that crashes FFmpeg is an error value
  and not the end of the program, and so is one that never ends. What does change is in section 2.
- **Sound needs no C library.** Our own process speaks the protocol of PulseAudio in Lua, which PipeWire understands as
  well. A trial of 90 lines played on both. With 100 ms in the server's hands, pauses of 35 ms made no gap. [T]
- **Sound is the clock, the picture follows**, as in mpv. The garbage collector can cost a picture then, never a gap in the
  sound.
- **Decoding on the graphics card waits** for the GPU process. Until then the processor does it: 4K with 60 pictures a
  second took at most 9 ms per picture with eight threads for 95% of them in two of three formats. [T]
- **Without GPL**, FFmpeg is 24 MB with all that it can read by itself. What needs GPL is writing H.264 and H.265 on the
  processor. That's a question for the user, in section 7.

## 1. What a program asks for

Things, not FFmpeg's functions. Films and the player are built, `lua/film/film.lua` and `lua/film/player.lua` say all of it. For writing, names are first tries.

```lua
sys.open_film({ path = "a.mkv" }, function(film, why) ... end)   -- or { bytes = ... }
film.pictures                               -- { width, height, rate, turned, codec, count }, or nil
film.sounds                                 -- a list: { rate, channels, language, title, codec, length }
film.texts, film.chapters, film.about       -- which subtitles there are: { language, title, codec, is_text }; { at, title }; title, artist ...
film.length, film.has_cover, film.problems

film:picture(at, done)                      -- done(picture, why): exactly what is seen at that time
film:picture_after(picture, done)           -- the next one, picture_before the one before
film:picture_number(1200, done)             -- or by its number
film:key_picture(at, done)                  -- one shortly before, sooner
film:sound(1, from, count, done)            -- samples of the first sound, exactly these
film:lines(1, from, to, done)               -- the lines of the first subtitles that are seen between these times
film:close()

local player = sys.play_film(film)
player:play() player:pause() player:go(at) player:step(1) player:step(-1) player:set_speed(0.5)
player:now()                                -- the picture for the next frame of the window, and the time in the film
player:read(1) player:lines()               -- the first subtitles, or those of another file; the lines for the next frame

media.write(file, { pictures = ..., sounds = ..., as = "webm" }, progress)
media.convert(film, file, { as = "webm", from = 10, to = 20 }, progress)
```

- **Nothing waits.** Each question gives a request back at once, and calls `done` while the program waits for something else. A program without
  a window calls `sys.wait` until it has what it wants. `request:cancel()` drops it, also in the middle.
- **A time is a Number of seconds, from where the film begins.** The first design had whole ticks and how many of them a second
  has, as files have them. Seconds are simpler, and lose nothing: 24000/1001 pictures a second make times that a Number has to round, but
  the tick next to it is still the right one, for a billionth of a second up to weeks. So `picture.at` always leads back to
  this picture. In the file, the film may begin at any time, and MPEG's streams do.
- **A picture is what the UI shows already**: `draw.list` takes it as an image. It has a size, its time and how long it's
  seen. It's the program's own copy, so nobody has to give it back, as the first design wanted. A program can ask for another size, which FFmpeg
  makes: nobody has to handle 4K pictures for a window of 800 pixels. Pixels are always square.
- **Sound is a memory of floats**, those of one moment beside each other, from -1 to 1. A program can calculate with it. Sample 0 is where the film begins, with silence
  up to a sound that begins later. So sample `n` of a sound and the picture at `n / rate` belong together.
- **What is in a file is known without decoding it**, but often without its exact length, see below. Everything
  that a file says is text or a number that somebody else wrote.

**Broken files.** A picture that can't be decoded is missing, the film goes on, and `film.problems` says what was wrong where.
Only if nothing can be read at all is there no film. If FFmpeg dies or never ends, that's an error for what was asked, and the next question gets a new
process.

**What isn't built:** subtitles inside the picture stream (CEA-608), and colors with more than 8 bits for editing. Some
raw formats are only known by the ending of the file's name, which FFmpeg doesn't get (G.722, SBC).

### Subtitles

FFmpeg makes events of ASS, the richest of the formats, of all that are text. `lua/film/styled.lua` makes of such an event what a program can use:

- **The text, its parts** with bold, italic, underlined, struck out and colored ones, **and one of nine places** on the picture. Fonts, sizes, exact places,
  movement and karaoke aren't taken over, but `line.event` still has them. Drawings aren't text and are left out.
- **A file of its own** beside the film (`.srt`, `.ass`, `.vtt`) is opened like a film that has nothing else, and `player:read(n, from)` takes its lines.
- **Text has to be UTF-8 or say what it is.** Old `.srt` files often have another encoding and don't say which. Those lines are missing, and
  `film.problems` says so: guessing would show wrong letters as if they were right.
- **No file says where the next line is.** So the sound is read as well, without decoding it, and its times say how far the file was read. After a jump
  it begins 10 seconds earlier. A line that began before that and is still seen can be missing. mpv does the
  same for Matroska, with [an option](https://mpv.io/manual/master/#options-demuxer-mkv-subtitle-preroll) for how much [R].
- **The next lines after a jump take** 11 to 42 ms on average, 121 at most: 40 jumps in each of four films of an hour (Matroska by FFmpeg and by mkvmerge, MP4, and one without sound).
  All lines were right. [T]

**Subtitles that are pictures**, as on DVD and Blu-ray, in television (DVB) and in old AVI files (XSUB), come from the same `film:lines`:

- **A line has `pictures` then, and no text**: each with its pixels, as `draw.list` takes them, and with its place and size as shares of the film's picture. So the program
  draws them over the film at any size, and nothing has to know how many pixels the film has. Nobody reads the letters out of them.
- **What is seen is replaced by the next**, also by one with nothing in it, which is how Blu-ray ends a line. So a line ends when its file says so or when the next one comes, whichever is first.
  After a jump, one that began more than 10 seconds before can be missing, as with text.
- **They were made for a picture of a certain size**, which Blu-ray and DVB say and DVD mostly does. If it isn't said, it's that of the film. If the film has the same width and is less high, somebody cut off
  its black edges, as many above as below [C], and then a line can lie beyond the picture. `examples/film.lua` draws it there. A `.sub` file of a DVD alone says no size, so it has an error. Its `.idx`
  file has it, but would need two files at once, which isn't built.
- **More is kept than of text, but not all**: 64 MB of pictures, with a byte for a pixel, and then those before the time that is asked for are forgotten and read again after a jump back. More than that at once is an error.
- **What was tried** [T]: files of all four kinds made by FFmpeg, and Blu-ray ones by a program of my own; and from FFmpeg's samples one from a Japanese Blu-ray and one of the BBC's. 40 jumps in a file of 33 minutes with large pictures
  gave the right lines, in at most 0.1 s, and in at most 0.35 s if the subtitles are a file of their own.

### Pictures

`lua/draw/png.lua` reads PNG alone, up to 2^24 pixels, without its color profile. It stays for what the program itself needs, such as colored letters. What people have goes
through FFmpeg in the locked process.

```lua
sys.open_picture({ path = "a.jpg" }, function(picture, why) ... end)    -- or { bytes = ... }
picture.width, picture.height               -- as it's meant to be seen, so already turned
picture.count, picture.lengths              -- several in one file (GIF, WebP, APNG, AVIF), and how long each is seen
picture.has_alpha, picture.profile, picture.problem

picture:read({}, done)                      -- done(image, why): all of it, ready for draw.list
picture:read({ part = { x = 9000, y = 9000, width = 1920, height = 1080 } }, done)
picture:read({ fit = { width = 256, height = 256 }, number = 2 }, done)
picture:read({ is_stored = true }, done)    -- the numbers in the file: no colors converted, not multiplied by the alpha
picture:close()

sys.read_picture(from, { fit = ... }, done) -- opens, reads once, closes: for a list. request:cancel() for what scrolled away
```

- **Two ways to ask**, as there are two needs. Who shows or edits one picture asks for it again and again, and its process keeps it decoded. A list wants each one once.
- **One file, one process**, so that a stranger's picture can't touch another one. At most four work at once, and the rest wait their turn. A picture that
  stays open longer than there are processes loses its process and gets a new one when it's asked again. Animations keep theirs, up to 12 in all, since a new one starts from the first picture.
- **What FFmpeg does and what we do:**

| | FFmpeg | here |
|---|---|---|
| Turning (EXIF; `irot` and `imir` of AVIF and HEIC) | only says how | turned. All 8 ways are as ImageMagick has them [T] |
| Tiles: HEIC from phones, large AVIF | gives each tile alone, and says where it goes | put together, `lua/picture/work.lua` |
| What HEIC and AVIF say of a picture beside its bytes: colors, cut (`clap`), and in which order it's cut, turned and mirrored | loses the first two for pictures made of tiles, goes by the colors in the bytes instead, and forgets the order | `lua/picture/heif.lua` reads it itself. The standard wants the colors beside the bytes to count |
| ICC profiles | only hands them over | those with a matrix and curves, and gray: `lua/picture/colors.lua`. 11 profiles, 17,129 pixels each: at most one step of 255 beside lcms2 [T] |
| Profiles with tables, and for CMYK (printing) | nothing | not used, and `picture.problem` says so. FFmpeg makes RGB of CMYK by a simple rule |
| Colors that are only named (Display P3, BT.2020, PQ, HLG, linear) | converts them to sRGB if told to | told to. What names nothing is sRGB, but numbers with a point are light |
| Making it smaller | also from the colors of transparent pixels, which gives edges a wrong color | with transparency, we do it, by how opaque each pixel is. Tiles that come out without partly transparent pixels stay as FFmpeg made them, which is much faster |
| The alpha of AVIF | a second picture | put together |

- **8 bits for a color.** Files with more are rounded. An editor that needs all of them gets them together with writing. Brighter than white is cut off, or, for PQ and HLG, as FFmpeg does it.
- **Broken pictures** show what is there. FFmpeg decodes strictly first, and if that fails once more without; then `picture.problem` says that a part may be broken. It
  can't say more: its documentation warns that good parts can be taken for broken ones. TIFF isn't decoded strictly, as FFmpeg refused good files from ImageMagick then. Of an animation, only the
  first picture is tried that way. A changed byte that still makes a picture is never noticed in most formats.
- **How often an animation repeats** isn't known, as FFmpeg doesn't say it.
- **Animations keep to a clock** (`lua/picture/large.lua`): each picture is due at a time counted from the first one. The next 300 ms of them are fetched ahead, up to 32 MB, and those whose time has passed are left out. More than 1 s late, it goes on from where it is. Nothing
  is fetched or drawn while the window can't be seen. Lengths of up to 10 ms count as 100 ms, as in Firefox and Chromium.
- **A process only decodes forward,** so asking for an earlier picture of an animation starts again from the first one. It keeps up to 32 MB of the last ones for that, and whoever else reads all pictures, such as `lua/picture/solid.lua`, does it in a process of its own.

What it costs, with times that contain starting the process [T]:

| | Open and read | Memory of the process |
|---|---|---|
| 1600×1200: JPEG, PNG, WebP, AVIF | 50 to 140 ms | 30 to 50 MB |
| 4032×3024, HEIC from an iPhone, 48 tiles | 0.45 s, of which 0.3 are its profile | 91 MB |
| 8000×6000, HEIC | 0.8 s | 162 MB |
| what named colors like those of Display P3 add for each reading, for FFmpeg's table | 0.2 s | |
| 200 JPEGs of 4000×3000 as 256×192, first and all | 53 ms, 2.4 s | 4 processes |
| 200 JPEGs of 1600×1200, the same | 38 ms, 1.8 s, so a thousand 9 s | |
| 8000×8000 whole: JPEG, PNG | 0.8 s, 1.0 s | 193, 275 MB |
| 8000×8000 as 300×300: JPEG, PNG, WebP, TIFF | 0.15, 0.39, 0.47, 1.4 s | 30, 233, 108, 323 MB |
| 20,000×20,000 as 300×300: JPEG, progressive JPEG, PNG (*) | 1.3, 2.3, 2.5 s | 183, 1325, 1300 MB |
| 1920×1080 out of 20,000×20,000: JPEG, PNG (*) | 2.0, 2.2 s, then 30 ms for another part of the PNG | 749, 1264 MB |

- **(*) FFmpeg itself refuses these.** For a size without a known format it takes 8 bytes for a pixel and allows 2^31 in all, so at most some 268 million pixels, or 16,256×16,256
  (`av_image_check_size2` in `libavutil/imgutils.c`). Our `tools/ffmpeg.patch` makes that 4 bytes for JPEG and PNG alone, so some 23,000×23,000.
  - **Not for the others**, as one of them relies on the limit: `libavcodec/pnmdec.c` calculates `width * height * 6` in 32 bits, which is too much from 358 million pixels on. A file could have used that.
  - A build that stops at any calculation beyond its 32 bits and any access beyond its memory read 9 PNGs and 15 JPEGs just below the new limit, of all the kinds that differ in how they are read
    (progressive, interlaced, lossless, 16 bits, CMYK, 3,000,000×50 and others), and stopped at none. Those just above it were refused. [T]
- **Only JPEG can be decoded smaller**, by 2, 4 or 8. All others are decoded whole for a small version, also for a part, as FFmpeg has no way to skip the rest.
- **Starting the process is most of it** for small files, some 25 ms. One process for a whole list would save it, but strangers' files would share it. Whoever shows a list again
  and again should keep the small versions, which is something for the store.

**What can't be read, and what it would take.** Nothing of it is added.

| | Now | What it takes |
|---|---|---|
| HEIC whose pictures lie on each other and are transparent themselves | shown as if they weren't, and `picture.problem` says so | drawing them on each other in `lua/picture/work.lua`. The only one I have is a test file |
| The gain map in HEIC from phones, which makes parts of it brighter on a screen that can | left out, so it looks as on an ordinary screen | screens with more brightness first, see above |
| The other pictures in a HEIC: depth, the second eye, a burst | left out | a way to ask for them |
| JPEG XL | an error: FFmpeg only knows its name | libjxl, 5.9 MB as Nix builds it with the encoder, and the libraries that it needs; and FFmpeg built with it |
| SVG | an error | librsvg, 7.6 MB, and Cairo and Pango [M] besides. Or our own reader: `draw.list` has shapes, gradients and groups already |
| TGA | not recognized, as it has no mark at its beginning | handing over the ending of its name |
| PSD | the only one tried, by ImageMagick, is an error in FFmpeg's decoder | files from Photoshop to try. FFmpeg would only read the picture that is merged from the layers |
| TIFF with several pages | the first one | FFmpeg reads no more, so libtiff or our own list of the pages |

### Pictures in steps

For windows and pages, and later for the graphics card. A window fetches only the part in sight, and nothing again on zooming back. A page does the same over a line, where each byte can cost something.

**What a step and a tile are** (`lua/picture/steps.lua`, plain arithmetic, compiled for the page as well)

- **Step** `s` is the picture made smaller by 2^s, so step 0 is the original. It has ceil(width / 2^s) × ceil(height / 2^s) pixels. The last step is the first that fits into one tile.
- **Tile** `{ step, column, row }`, counted from 0 at the upper left: 512×512 pixels of that step, less at the right and at the bottom. No tile has pixels of its neighbors.
- **A pixel of step `s` stands for 2^s pixels of the original in each direction,** also the last one in a row or column, which then goes beyond the edge. So everybody places tiles by 2^s.
- **Each pixel is the mean of those that it covers** (`is_mean`), of the values as they're stored and times their alpha. FFmpeg's bicubic, which other sizes are still made with, overshoots at edges and needs neighbors that a tile doesn't have. *Two things aren't exact:* JPEG is made smaller by up to 8 while it's decoded, which is close to a mean: 33 and 167 at an edge
  where it would be 40 and 160 [T]. And the last tile of a row or column in other formats is stretched by less than one of its pixels.

**Small files go whole.** A file that every browser shows, with no more than **500 KB** (`steps.SMALL`) and 33 megapixels, is the picture itself, at any size: no steps, no tiles, and no request on zooming. What moves goes whole, however large, as the browser plays it. Where the limit comes from, in KB: opened in a window of 1200×800, and then zoomed in once, a pixel for a pixel [T]:

| | the file | its steps |
|---|---|---|
| photographs, 1024 to 1600 wide (12) | 70 to 426 | 72 to 551 |
| 2048 wide | 248, 334, 540, 684 | 188, 302, 496, 619 |
| 2560 wide | 374, 491, 827, 1055 | 239, 393, 698, 757 |
| 3200 wide | 578, 711, 1244, 1576 | 302, 493, 856, 617 |
| PNG of a text, 1366, 1920 and 2560 wide | 208, 391, 538 | 290, 575, 544 |
| PNG of code, the same | 180, 261, 372 | 210, 221, 163 |

Up to 500 KB a whole file costs about as much, 210 KB more at worst, and then nothing for any further zoom. Above that, the difference grows.

**Which step is shown.**

- In a window the coarsest that has at least a pixel for each place on the screen, so it's only made smaller.
- **Over a line, one with 3/4 of that is enough** (`share`), and what is there already is enough with 4/5 of *that*, so 0.6. A screen with more than 2 device pixels for a logical one counts as if it had 2. `share` is one value that can be changed while it runs; 1 is always sharp. *Which one the user wants isn't settled.*
- **Why not only 3/4:** a picture is often opened and then made larger. With a fixed 3/4, two of the four photographs then missed by a little (0.66 and 0.69) and fetched all of it again, four times as large. Never enlarging was cheaper for them only as it had paid for that at once. Over window sizes from 360 to 2600 [C], in KB, opened and then made larger by so much:

| | not | 1.25 | 1.5 | 2 | pixels for each place: mean, least |
|---|---|---|---|---|---|
| never enlarged | 545 | 1011 | 1337 | 1782 | 1, 1 |
| fixed 3/4 | 320 | 531 | 886 | 1429 | 0.95, 0.75 |
| **3/4 to fetch, 0.6 to keep** | 320 | **320** | **472** | **1025** | 0.95 at first, 0.84 after; 0.6 |

**What is asked for, in which order**

1. What is there already is drawn at once: the tile, or the four finer ones, or a part of the finest coarser one. Opened from a list, that is the small picture of the list, which is the last step.
2. The last step, if it isn't there; then the tiles in sight, the middle first. What is no longer in sight is no longer wanted, and what has come stays.
3. In a window also those half as far again on each side, and then the next finer step around the middle. **Over a line nothing that isn't in sight.** While somebody is still zooming, nothing is asked there until it has rested for 100 ms.

#### Small looks that stay

What a list shows of pictures and films is kept on disk (`lua/picture/looks.lua`), so that a folder isn't decoded again after each start. On Linux by freedesktop.org's **Thumbnail Managing Standard** (0.9.0, `lua/picture/thumbnails.lua`), so what the file managers of GNOME and KDE made is used, and they can use ours. *Proposed to the user, not settled.*
On Windows the same takes a folder of our own, and keeps only looks of files on the disk that it's on itself. The store of Explorer (`IThumbnailCache`) would be another impl, which *isn't built*.

- **A kept one is no step.** It fits into 128, 256, 512 or 1024 pixels and not into a power of 2 of the picture, another program may have made it, and its place may have another one later, which a step's never has. In a list it's what is shown. A page's small looks are the last step, and its browser keeps them.
- **In front of a large picture** it's what is seen until the first of its tiles is there (`larges.say_first`). One of 24 megapixels is only known once it's decoded, after 96 ms; so ours have its size, how many pictures it has and whether it has alpha noted in them (`X-Picture::Known`), and it's opened with that at once: something is seen after 28 to 33 ms, and the first tiles after 145 to 160 instead of 100 [T].
  If the file turns out to be another picture, reading fails. Looks that others made have no such note, so they gain only a few ms there.
- **What is taken:** the smallest with 3/4 of the pixels that are asked for, if its address, change time and size are the file's. It's decoded like every foreign picture, in the locked process. If that fails, it's made anew.
- **What is made** is the smallest size with all pixels: 512 for lists of 320. What fits into that by itself isn't kept.
- **What can't be read** is remembered as well, only for this program, until the file changes or we can read more kinds.
- **Nothing is left behind** of what is only open or plugged in for now: what is encrypted, a USB disk, an SD card, a file that is mounted, another computer's folder, or anything of which nobody knows. On the disk that has the kept looks themselves it's as well protected as they are. `linux.places` says that for whoever keeps something elsewhere, the index of
  `finding.md` too. The standard only says to delete looks of removable media later, and KDE keeps those of sticks, and of encrypted disks if its own folder is encrypted.
- **A disk that stays:** a person can say so of any (`lua/files/staying.lua`), such as a USB disk that is always plugged in. That is kept by the file system's own identifier, so it holds wherever it's plugged in. Taken back, the looks that came from it are removed, also if the program wasn't running then. What `/etc/fstab` mounts at each start stays, too. *It says nothing about encryption:*
  an encrypted disk that stays still leaves nothing behind.
- **Folders that encrypt themselves** (fscrypt of ext4 and f2fs): the kernel says so (`statx`, `STATX_ATTR_ENCRYPTED`), and they leave nothing, unless the kept looks are in such a folder as well. *Not tried*, as there is none here; and that both have the same key isn't known.
- **At most so much of what we made** (`most_bytes`, asked each time), and then what nobody has looked at for the longest goes. A list of our own says what that is, with a line for each new one and one a day for what is looked at, so nobody goes through the folder. Before removing one, its `Software` is read: if another program has put its own there, it stays.
- **`forget(path)`** when the file is gone for good. That removes others' as well, as the standard has it. In the trash they may stay.

| [T] | first time | then |
|---|---|---|
| photographs of 4 to 9 MB | 266 to 373 ms | 29 to 39 ms |
| PNG of a text or code | 93 to 103 ms | 25 ms |
| broken | 29 ms | 0 ms |

About 25 ms of each is the start of the process that decodes. A photograph takes 250 to 310 KB, so 500 MB have about 1,800. Finding one takes up to 1 ms, without reading the file. GLib finds ours valid.

#### The two interfaces

What shows pictures knows one thing, wherever the tiles are from: `lua/picture/stepped.lua`. The graphics card needs it like that, too: its list has one paint for the whole picture and names no step.

```lua
--: function Stepped(I) return { width = Number, height = Number, last = Number, count = Number, has_alpha = Boolean,
--:   tile = Function({ Tile }, { Optional(I) }),                -- never waits. The same one as long as it's there, and never changed
--:   want = Function({ Who, List(Tile) }, {}),                  -- instead of what this one wanted before, the most urgent first
--:   changes = changes.Changes, why = Function({}, { Optional(String) }), stop = Function({}, {}) } end
```

It's made from something that gets one tile: `Picture:read` in a window, the browser in a page, where `I` is an address and the browser decodes. A `viewer` of it says what to draw at one place. `picture.large` is a user of that. All that show a picture share its tiles, and so does a cropped one, as it's a part of the same.

Over a line it's `lua/picture/tiles.lua`: `look`, `read_small` and `read_tile`.

- **`read_small` needs nothing to be known before,** so a list asks once for each picture. It's the last step, whose longer side has 257 to 512 pixels, or fewer if the picture is smaller. **It's the file itself** unless the step has less than 4/5 of its bytes; and a page that has a small file already asks for nothing.
- **A tile is a JPEG, or a PNG if something in it can be seen through.** For text, PNG would be up to a quarter smaller [T], but nearly all pictures of text are below the limit.
- **JPEG and PNG are written a few ms at a time** (`in_pieces`), so windows don't stand still for it: 27 ms for a tile as a JPEG and 100 as a PNG, and at most 6 at once [T]. Not in the process that decodes: LuaJIT's compiler is off there, and without it a tile takes 2.2 s [T]. FFmpeg could write them, but ours has only what reads.

#### The address, and who keeps what

**The address is the function with what it's given:** `to/tiles/read_tile?with={"file":"home/list/Pictures/list/sea.jpg/file#3fa9…","tile":{"step":2,"column":1,"row":0,"number":0}}`. After `#` is the hash of the file's size and time, so another content has another address.

So it can be kept for good, and nobody has to ask again: **`results.Lasting(F)`: it only reads, and what it gives depends on nothing but what it's given and what it belongs to.** Then the server says `private, max-age=31536000, immutable` (RFC 8246) instead of `no-cache`, if each thing that it's about has such a hash with the time of its last change in it.
The page needs to know nothing of that. The mark is no case for pictures: reading a file has it, too. A file that is moved or renamed has another address, and is fetched again.

| Who | What | How long |
|---|---|---|
| the browser's cache | what came, packed | until the browser needs the room, a year at most |
| a page | 96 tiles; the browser decodes them again when it has to | the longest unused goes first, but none in sight and no last step |
| a window | decoded tiles, 256 MB for all pictures | the same |
| the computer, for pages | written tiles, 64 MB in memory | the same; gone when the program ends, and written again when asked |
| the computer | the process that has a picture decoded | in a window as long as it's open; for a page 10 s after its last tile, at most two of the four |

#### What it costs over a line

Four public photographs from Wikimedia Commons, KB as they came over the line in a headless Chromium, with HTTP/1.1 and all requests for them [T]. A window of 1200×800 that isn't dense: *opened*; *made larger, to 1920×1080*; *zoomed in to the lower right corner*, a pixel for a pixel.

| The file | before (**) | steps |
|---|---|---|
| 4608×3456, 9208 KB, much detail | 184 + 348 + 3083 = 3615 | 252 + 0 + 914 = **1166** |
| 5184×3456, 8968 KB, fog | 93 + 163 + 1628 = 1884 | 125 + 0 + 269 = **393** |
| 4288×2848, 4440 KB | 135 + 228 + 993 = 1356 | 130 + 0 + 339 = **469** |
| 4452×2968, 7703 KB | 190 + 346 + 2310 = 2846 | 189 + 0 + 875 = **1064** |
| PNG of a text, 1920×1080, 391 KB | | 392 + 0 + 0 = **392** |

(**) Calculated, without HTTP. A page couldn't zoom into a picture, so it would have had to get all of it in full size.

- **Back to the whole, or after a reload:** nothing, and no question either.
- **Opening has 10 to 16 KB for the last step in it,** which is there first. Opened from a list it's there already.
- **Always sharp** costs 681 KB more for the last photograph when it's made larger.
- **Zoomed in by the wheel, in 24 steps:** 2 requests, 158 KB: only what was needed where it ended.

#### What others do

- **IIIF's Image API 3.0** counts tiles as here, from the upper left, by `scaleFactors`, and cuts them at the edges [R]. We could answer it for others some day; nothing needs it.
- **Deep Zoom** has the same pyramid with 256×256, and counts levels from one pixel up [R]. OpenSeadragon shows coarse tiles first and takes a level as enough from half of the pixels on (`minPixelRatio` 0.5), and keeps 200 tiles [R].
- **Maps** (MapLibre) round to the nearest step, so 0.7 of the pixels are enough, and draw the coarser tile until the finer ones are there [R]. Ours is a little stricter.
- **Mipmaps** are the same steps on the graphics card. They need the finest one first, which is what we want to avoid, so it gets each step from here.
- **What formats can do by themselves:** JPEG is decoded at 1/2, 1/4 and 1/8 for less than all of it, which is why steps are halves of the original and not fixed widths. A progressive JPEG gets sharper as it comes, but always all of it and up to all its bytes, and one of the four isn't progressive.
  JPEG XL is meant for that, too, but our FFmpeg can't read it, and Chrome has it only since version 155 [R].

### What editing needs that playing doesn't

| | Playing | Editing |
|---|---|---|
| a time | "about there" is enough | exactly this picture and this sample |
| pictures | one after the other | any, backwards, several films at once |
| late | leave it out | wait for it |
| colors | what the screen can | what the file has: 10 bits stay 10 bits |
| result | the screen | a file, with all pictures |

So an edit is **plain data**, like everything a history stores: which film, from where to where, when it's seen, what is done
with it. A checked Lua function makes the picture of a time from it, with `film:picture` and the drawing we have. Playing
asks it for the next time, writing for all times. FFmpeg's own filters (`libavfilter`) aren't needed for this, and
aren't built, but for the one that interlaced films need: they'd be a second language for what Lua says here, and many of them are GPL ([LICENSE.md](https://github.com/FFmpeg/FFmpeg/blob/master/LICENSE.md)) [R].

**Cutting without encoding again** only works at key frames, of which there is one every few seconds, as all other pictures need those before them. The interface
has to say so: `film:cuts()` gives these places, and `media.convert` with `keep = true` refuses others. [C]

### Exactly there

What's tried is in `tests/film_test.lua`, and more in section 9.

A file can only be entered at a key frame. From there everything is decoded and thrown away up to the picture that is wanted.
That's how mpv does it ([`--hr-seek`](https://mpv.io/manual/master/#options-hr-seek)) [R].

| One minute, 1920×1080, 24 key frames, 12 jumps, four threads [T] | |
|---|---|
| time until the exact picture | 166 to 205 ms, at most 852 |
| pictures decoded for it | 35, at most 214 |

- **While somebody drags,** the key frame before is shown at once, and the exact picture as soon as the hand rests.
- **Backwards**, what was decoded on the way to a picture is kept, up to 128 MB, which are 40 pictures of 1920×1080. So a step back costs a
  jump once in a while. mpv calls its own way of playing backwards
  ["extremely fragile"](https://mpv.io/manual/master/#options-play-direction) [R].
- **mpv warns that some formats enter after the place that was asked for**, and has an option to aim earlier [R]. We look at the
  time of what comes, and if it's too late, enter earlier, each time twice as far back, and in the end at the start of the file.
- **What comes before the key frame but is decoded after it is thrown away**, as it can need pictures from before the jump (open GOP).
- **Some formats say wrong times after a jump.** In MPEG's program streams and in Ogg, only some packets have a time, and FFmpeg counts from
  a wrong one until the next of those comes. [T] So we wait for that one. AVI only says in which order the pictures are read. When they are seen
  is counted, by how many the decoder keeps back.
- **Files round the time of a sound**, Matroska to a millisecond, which is 48 samples. All frames of a sound have the same length, so the time only has to say which frame it is.
  Half a second before the wanted sample is decoded and left out, until the decoder has settled.
- **Numbers of pictures need an index.** An MP4 brings it: all 1,439 pictures were known after opening. The same film in a
  Matroska file had one entry. There, the whole file has to be read once, without decoding: 35 ms for 61 MB from memory. [T] From a
  disk that's as fast as the disk. So the index is made when a program first asks for a number, by a process of its own. FFMS2, which exists for exact access, does it for every file before anything else, and says that this makes it unfit for
  playing ([its documentation](https://github.com/FFMS/ffms2/blob/master/doc/ffms2-api.md)) [R].

### Interlaced films

Television and camcorders made pictures of two halves: the even lines are of one moment and the odd ones of the next. Shown together, everything that moves has a comb at its edges.

- **A picture says itself that it's interlaced**, and then the program gets the half that is seen first, with the lines between calculated from those around them, also from the picture before
  and the one after. Everything else stays as it is, also in a film that has both kinds. Nobody has to turn anything on.
- **One picture for each in the file**, so that numbers, times and `picture_after` mean the same as in every other film. The second half is another moment, half a picture later, and isn't shown. So 25
  pictures a second stay 25, where a television showed 50 moments, and fast movement is less smooth than there. The function in the library can give the second one, too.
- **It's still the same picture whichever way one comes to it.** So the one before is decoded, too, which can mean jumping to an earlier key frame. Only `key_picture`, which has to be there
  at once, does without: its new lines can be a little different.
- **The calculation is FFmpeg's bwdif** (LGPL), which mpv and others use for it [M]. FFmpeg has it as a filter. But writing to a filter that isn't connected
  yet, or that is no source, reads from any address, and nothing checks it. So only the calculation of the lines is in our library, behind one function of our own, `comb_remove`
  in `tools/comb.c`: three pictures in, a new one out, and nothing is kept in between.
- **What it can't do:** a picture that says that it's interlaced and isn't loses some sharpness where it moves. One that is and doesn't say so keeps its comb. A film from cinema that was made
  into 30 pictures by repeating halves isn't put back together. Raw formats whose colors aren't in planes of their own (UYVY) keep the comb.

**Very long files** need nothing special, as nothing is read as a whole: places in files are Numbers, the index has 8 bytes for a
picture, so 5.5 MB for eight hours at 24 pictures a second, and what is decoded has a fixed amount of memory. [C]

## 2. The process that decodes

**What keeps a broken file from reaching anything else?** The kernel, with what it offers everybody. This section says what is refused, what was tried, and
what stays. Nobody who wants out has attacked it so far, so nothing here says that it can't be done. FFmpeg is C that reads what strangers wrote. Chromium's rule for that: of
untrusted input, an unsafe language and high privilege,
[at most two](https://chromium.googlesource.com/chromium/src/+/HEAD/docs/security/rule-of-2.md) [R]. Our claims make sure
that *we* call FFmpeg correctly. They can't make it correct inside.

```
 program ──"picture at 10 s"──▶ media process ──▶ FFmpeg
 (Lua, checked)                 (Lua, checked, locked down, for one film)
    ▲  │   ◀──"it's in place 3"──   │
    │  └── sound ──▶ PipeWire       │ writes
    └── reads ── shared memory ◀────┘
```

- **It's our LuaJIT, started anew, with our bindings**, not a copy of the running program: a copy would have everything in its memory that
  the program has. It gets two descriptors: the film, opened anew for reading, as 0, and a socket to us as 3. All others are closed when it
  starts, also those that something here forgot to mark. It makes the shared memory itself and sends it to us.
- **It locks itself before it reads the first byte.** The kernel has no call that takes this back, for whoever runs in it.
- **No process has more than one film**, so what a film smuggles in finds no other there, and closing or killing
  is simple. A film has one for its pictures, and one for each sound and for the index once they are asked for. Each reads the file at a place of its own, and a
  picture that takes long never holds up the sound.
- **It works in steps of 20 ms**, and says after each whether it's done. So a program can want something else meanwhile.
- **FFmpeg reads descriptor 0 and nothing else.** Of all its ways to reach something it's only built with `fd:`, which takes no name, only a number.
  A film that names other files or addresses finds nothing. [T]

`lua/locked/` is this without FFmpeg: `locked.process` starts a process for any module that answers questions, such as `lua/film/work.lua`, which has FFmpeg, or
`tests/locked/work.lua`. **Nothing of FFmpeg is ever loaded into the program itself**, not even for a short look at a file.
The module has the whole C library until the process locks itself. So `sys` doesn't offer that to programs, but films.

### What it may still do

`lua/linux/lock.lua` does it with `seccomp` and Landlock, both without any rights from the system. `tests/locked/calls.lua` tries every number
of a system call up to 1023 that isn't listed, the other kinds of `clone`, and executable memory: all fail, and a thread still starts.
[T, Linux 7.3 on x86_64] In the trial before, FFmpeg decoded behind such a wall with four threads.

| | |
|---|---|
| allowed | read the film; write the places in the shared memory; talk to us; memory of its own; threads; the clock; chance |
| not allowed | open anything; network; start programs; other processes; everything that isn't listed |

- **`seccomp`** has a list of 28 system calls, four more with conditions (`mmap`, `mprotect`, `clone`, `fcntl`), and all others fail. It's the wall
  that everything rests on, and is in all kernels since 3.17 [M]. It looks at numbers, not at paths, which is enough here, as nothing has to
  be opened. On x86_64 the kernel lets two more through whatever the list says, `uretprobe` and `uprobe`
  (`seccomp_uprobe_exception` in `kernel/seccomp.c`), which end a process that no debugger prepared for them. [T]
- **Landlock** says the same a second time for files, network and signals, by what is meant and not by call. Kernels
  have it since 5.13, more of it in later ones, and one asks which ([documentation](https://docs.kernel.org/userspace-api/landlock.html)) [R].
  Alone, it refused opening a file and signaling us, but not making a socket. [T] Where it's missing, `seccomp` stays.
- **`clone` is only allowed with exactly the flags with which musl starts a thread**, so it can't start processes.
- **Nothing that sends or receives descriptors is allowed.** The film is there from the start, and the shared memory goes through the socket before the process
  locks itself. It may make copies of what it has (`F_DUPFD_CLOEXEC`), as FFmpeg does with the film.
- **If `seccomp` isn't there** (switched off, or forbidden by a container), opening a film is an error that says so. Going on without it would be
  a guess about what matters to the user.
- **The compiler of LuaJIT is switched off there**, once the libraries are loaded, which takes 23 ms with it and 700 without, for FFmpeg [T]. Then no memory has to become executable after locking, which takes away the usual next
  step of an attack. It costs nothing that could be measured: Lua only hands things on. [T] `mmap` and `mprotect` are refused for executable memory.
- **It ends with us**, also if we are killed. [T]

### What the program trusts it with

- **Messages** have a fixed size, and each number is checked: is the place one of ours, do the size and format fit in it.
  Anything else ends the process.
- **We read the shared memory with `pread`** and never map it. So it doesn't matter who made it, or that the other side can cut it off: then
  there is less to read, and that is an error. That copies once more, 0.3 ms at 1920×1080. [C] It's filled with pixels and samples, where any bits are fine. Floats need a
  look, though: some NaNs are dangerous in LuaJIT (`c.md`, "Security"), and `lua/bind` has the check. If the
  compositor gets the shared memory itself later, for a film that is shown as it is, its size has to be sealed first (`F_SEAL_SHRINK`).
- **Whoever takes too long is killed.** What counts is how long it calculates, as the kernel says (`/proc/<pid>/stat`): 20 seconds for a step, two minutes for a picture. A film on a
  slow disk may take longer, and whoever waits for it can close it. Only if a process neither calculates nor reads for 30 seconds is it killed as well.
  The next question starts a new one.
- **Memory:** `max_pixels` and `av_max_alloc` of FFmpeg, and `RLIMIT_AS` around everything. `RLIMIT_FSIZE` limits the shared memory.

### What it costs

| [T], median | |
|---|---|
| starting a process anew and locking it, until its first answer, on a busy machine | 27 ms, of which we wait for 0.5 |
| a question and its answer, on a busy machine; in the trial, where they were built more simply | 0.024 ms; 0.004 to 0.005 |
| a picture beyond decoding and copying | 0.02 to 0.06 ms |
| copying 1920×1080 into the shared memory | 0.3 ms |
| the same as red, green and blue | 0.6 to 0.7 ms, and then nobody else has to convert it |
| copying 3840×2160, 8 and 10 bits | 1 to 2, 2.4 to 5 ms |
| from starting to the first question, with opening the film, as a copy of the program and not started anew | 71 to 102 ms, 60 of them in FFmpeg |
| memory of its own, without FFmpeg; with it, one and four threads | 2; 29 and 50 MB, and the places for pictures |

**Without that copy it doesn't work from Lua**: FFmpeg would decode directly into the shared memory if we gave it a function for that
(`get_buffer2`), but it calls it from its threads ([`avcodec.h`](https://github.com/FFmpeg/FFmpeg/blob/master/libavcodec/avcodec.h)) [R], and Lua runs in one.

**What changes for whoever uses it:**

- Our side opens the file, and hands it over.
- FFmpeg can't be called from a program directly. Who wants a function that isn't offered here has to add it to the
  media process. This is the real price: the bindings are direct, but on the other side of the wall.
- It shows up as further processes in lists of what runs.

### What stays

- **The kernel**: whoever has taken over the process can look for holes in the 31 calls that are left. Browsers have the same limit.
- **The film itself**: such code can show something else than what's in the film, and knows what's in it. It can't tell anybody.
- **Work**: it can keep a few threads busy as long as the film is open.
- **Writing**: `media.write` has the same process, which can write to the one new file. What reads a broken film and what writes the
  result are two processes, so a broken one can spoil what is written, but not take over more.

### What others do

| | Where strangers' files are decoded | Why |
|---|---|---|
| **Firefox** | in a process for it (RDD), locked down; and it carries its own small FFmpeg, with little more than VP8, VP9, AV1, MP3, FLAC, Vorbis, Opus and PCM ([README](https://github.com/mozilla-firefox/firefox/blob/main/media/ffvpx/README_MOZILLA), [processes](https://firefox-source-docs.mozilla.org/dom/ipc/process_model.html)) [R] | "to run untrusted code in a maximally secure sandbox" is where they say it's going |
| **Chromium** | on the processor by FFmpeg and others in the locked-down process of the web page [M]; on the graphics card in one with the rules of its GPU process ([`sandbox.mojom`](https://chromium.googlesource.com/chromium/src/+/HEAD/sandbox/policy/mojom/sandbox.mojom)) [R]. Sound goes through a separate process, which on Linux isn't locked down ([README](https://chromium.googlesource.com/chromium/src/+/HEAD/services/audio/README.md)) [R] | the rule of two, above |
| **mpv, GStreamer** | in the program itself [M] | they are used on the user's own files, and are libraries that others build on |

We do as the browsers do, as we can't know whose files somebody opens. Our side is simpler than theirs: sound never enters the
locked process, and our own process needs no wall against Lua.

## 3. How sound gets out

| | How | From checked Lua | Works |
|---|---|---|---|
| **PulseAudio's protocol** | a socket, messages of numbers and texts | yes, as with Wayland and D-Bus today: no C library, no claims | with PulseAudio 17 and PipeWire 1.6.11 [T] |
| PipeWire's own | shared memory, and an answer in each round, by default 21 ms or less [M], from a thread that never waits | only with their library (5.6 MB, with its modules), or by a second description of its insides | on PipeWire only |
| ALSA | `ioctl` on `/dev/snd` | possible without their library | only if no sound server has the device, and then for one program alone [M] |

**Recommendation: PulseAudio's protocol, and nothing else at first.** PipeWire brings a server for it, and desktops ship it with that [M].
mpv prefers PipeWire's own way, then PulseAudio, then ALSA ([`ao.c`](https://github.com/mpv-player/mpv/blob/master/audio/out/ao.c)) [R].
PipeWire's own would bring us shorter delays and exact control, which films don't need. ALSA comes when somebody has a machine
without a server.

Trial: a tone for 6 seconds, while the same thread made garbage, and in two rows also stopped for 35 ms again and again. [T]

| Wanted in the server | Pauses | Gaps, PulseAudio | Gaps, PipeWire | Delay to the speaker (PipeWire) |
|---|---|---|---|---|
| 200 ms | 2 ms | 0 | 0 | 120 ms |
| 100 ms | 36 ms | 0 | 0 | 70 ms |
| 50 ms | 36 ms | 2 | 31 | 27 ms |
| 30 ms | 2 ms | 0 | 0 | 23 ms |
| 10 ms | 2 ms | 0 | 0 | 16 ms |

The speaker was a pretended one, so real devices add their own delay.

**What LuaJIT may do near a deadline.** Its collector works in steps, but some of them can't be divided. In our UI, the longest frames took 33
ms (`ui.md`). So:

- **Playing: 200 ms in the server**, as in mpv ([`--audio-buffer`](https://mpv.io/manual/master/#options-audio-buffer), 0.2 s) [R]. Then the
  collector would have to stop everything for more than 100 ms.
- **A UI that clicks, a game:** a sound of up to a second goes to the server as a whole, which begins it as soon as it can. No pause of ours can
  make a gap in it then.
- **An instrument, below 20 ms: not in the process of the UI.** A second Lua process that makes nearly no garbage could do it; the last
  two rows had no gap with a small heap. Whether that holds for hours is open. Not part of this design.
- **No Lua ever runs in a real-time thread of somebody else.** `c.md` forbids it, and PipeWire says that nothing there may wait
  ([`stream.h`](https://gitlab.freedesktop.org/pipewire/pipewire/-/blob/master/src/pipewire/stream.h)) [R].

### What is built

`sys.sound` of `lua/linux.lua` is an output, which a program is handed like a window. Nobody looks for a server before something is played.
The film player only depends on `lua/sounds/sound_output.lua`. This one, for PulseAudio's protocol, is one impl of it; `lua/sounds/mixed_output.lua` makes another of anything that takes a
single stream. `docs/computer.md` says which there are.

```lua
local ready = require("sound.output").ready(samples, 48000, 2)       -- all in memory
local long = { rate = 48000, channels = 2, count = n, read = function(from, count) ... end }

local playing = sys.sound:play(long, { volume = 0.5, from = 0 })
playing:heard()          -- the sample that is heard now
playing:set_volume(0.2) playing:stop()
playing.is_over
```

- **Each sound is a stream of its own in the server.** So the server mixes, converts rates, and stops one at once, and nothing of that has to be
  written in Lua. PipeWire has a new one after 4 to 17 ms. A sound of 100 ms was over after 115 to 146 ms, 60 of them within two seconds were
  no trouble. [T] The price: each shows up in the user's list of what plays, under the program's name.
- **A sound is asked for any place**, `read(from, count)`, which is what `film:sound` offers. Therefore pausing is stopping and playing from there later,
  and going elsewhere is playing from elsewhere. Neither needs a word of its own.
- **Our volume is in the samples, not in the server.** PulseAudio keeps the volume of a stream for the next one of the same program
  ([`module-stream-restore`](https://gitlab.freedesktop.org/pulseaudio/pulseaudio/-/blob/v17.0/src/modules/module-stream-restore.c)) [R]. If we set it, a quiet click would make the next film quiet, and
  overrule what the user has chosen there. mpv does the same by default [M]. So a change is heard after up to 200 ms.
- **Time never waits for the server.** If there's none, or it goes away, or doesn't answer for five seconds, sounds go on silently, `heard()` with them, and
  `sys.sound.problem` says why. It's looked for once a second, and then they are heard from where they are by then. A film without sound
  needs no other clock.
- **What the server sends is checked** like what a compositor sends: anything that isn't a message ends the connection and nothing else.
  A server that stops reading can't block the program either.
- **What comes out of the server** was recorded once: two sounds at the same time, of different rates and volumes, came out added up, without a gap,
  from both servers. [T] `tests/sound/servers` starts either in a sandbox, for the tests.


Recording from a microphone uses the same protocol. It's left out until somebody wants it, as it needs a decision on who is asked.

## 4. Picture and sound in step

**The clock is the sound that is heard.** The server says how much it has played and how much is still on its way. An ear hears a gap
of a few milliseconds, but nobody sees a picture that comes 8 ms later. mpv does it like this by default and calls it
["the most robust mode"](https://mpv.io/manual/master/#options-video-sync) [R]. GStreamer lets every part offer a clock, a sound device for instance,
and picks one for all ([its design](https://gitlab.freedesktop.org/gstreamer/gstreamer/-/blob/main/subprojects/gst-docs/markdown/additional/design/clocks.md)) [R]. In
Chromium the picture asks the sound for the time ([README](https://chromium.googlesource.com/chromium/src/+/HEAD/media/README.md)) [R].

- **What the server says comes in steps**, up to 43 ms with PipeWire, as it counts what it takes at once before any of it is heard [R]. So the smallest of its
  answers are right: `playing:heard()` is our own clock, which follows those quickly and the others hardly. It only jumps after a gap.
  In the first second it corrects itself by up to 35 ms, then it ran steadily to 4 ms. [T] Whether that's what one hears, only a real speaker can tell.
- **For each frame of the window**, the player gives the picture that is seen in the film when the frame will be. The first design said the one whose time is
  nearest, but that shows it up to half its length too early. If it isn't ready, the last one stays. Those that are too late are thrown away without being shown, and a player that's
  more than 100 ms behind asks for the picture where the film will be by then.
- **Without sound** the clock is our own.
- **After a jump**, the clock stands until the first picture and the first quarter of a second of sound are there. While somebody drags, there's no sound, and the key frames
  before that place are shown; if the hand rests for 150 ms, the exact picture.
- **If FFmpeg keeps dying**, the player tries five times, each time later and further on in the film. Then the pictures, or the sound, are given up until somebody goes elsewhere. The clock goes on,
  with silence, and `player.problem` says why.
- **24 pictures on a screen with 60** stand for two or three frames in turn, which some people see. mpv can change the speed a little and stretch
  the sound to match (`display-resample`) [R]. Later, if at all: it needs a steady screen and a resampler in the path of the sound.
- **Another speed** without another pitch is a calculation on the sound, `lua/film/stretch.lua`: pieces of 15 ms are laid over each other at another distance,
  each at the place nearby where it fits best (WSOLA). It takes 2% of a core for two channels. [T] So sound can be up to 15 ms away from its place.

**How far apart picture and sound were** [T], against PulseAudio 17.0 and PipeWire 1.6.11, whose pretended speaker says at each moment what it plays. The film's
sound said which time it belongs to. The machine had a load of 31 to 45. "Wrong" is by how much the picture on display was over already, or too early, for what the speaker played:

| | clock against speaker | picture wrong at most |
|---|---|---|
| playing | -7 to 13 ms | 6 ms |
| after a jump | -11 to 9 ms | 8 ms |
| after a pause | -8 to 8 ms | 7 ms |
| after changing to another speaker, or its loss | -10 to 9 ms | 9 ms |
| 1.5 times as fast | -22 to 4 ms | 15 ms |

That's over 640×360 at 24 and 1920×1080 at 60 pictures a second, the larger one with four more busy processes. Not in the table: in the first frame after a jump, the
speaker can still play the end of the old place. And in one of six runs, 1920×1080 at 1.5 times the speed, which is 90 pictures a second, came to be 169 ms behind for 0.6 s.
What is measured is itself only right to about 10 ms, since such a speaker takes its sound in pieces.

**At the end of two hours**, 7,200 s at 24000/1001 pictures a second with 44,100 Hz in AAC, played from the start through the player as fast as possible: 7,192 changes of tone and brightness
lay at most 1 ms apart, and 0.05 ms in the last ten minutes. [T] That's the film's part of it. The speaker's clock was not run for hours.

**Decoding ahead:** eight pictures, 63 MB at 1920×1080, and at most 100 MB. If the UI stops for 33 ms, one or two pictures are left out at 60 a second, none is late for good, and
the sound goes on.

**Colors.** Nearly all films have brightness and color separately, with a quarter of the color, by one of several rules. FFmpeg's `libswscale`
converts it in the media process. Which rule applies is in the file, or missing; then it's guessed by size, as
[mpv](https://github.com/mpv-player/mpv/blob/master/video/csputils.c) does. A program doesn't hear of it so far. Films with more brightness than the screen has (HDR) need a
decision about how they should look, and are left for later.

## 5. The graphics card

| | Where | When |
|---|---|---|
| showing: converting colors, scaling, effects | the GPU process of `screens.md` | when it continues. Until then `libswscale` and `raster.lua` |
| decoding by Vulkan | the GPU process, with FFmpeg's reader before it or our own | the same. FFmpeg has it for AV1 and others [R] |
| decoding by VA-API | needs the driver of the machine, made for glibc, and `/dev/dri` | the same wall as for the GPU process, so also there |

**All of this waits for the GPU process**, for one reason: the driver can't be in our musl process, and the process that reads strangers' files shouldn't
get the graphics card as well. Chromium gives its decoding process the same rules as its GPU process [R]. mpv leaves it off by default "to keep the
out-of-the-box configuration as reliable as possible" ([`--hwdec`](https://mpv.io/manual/master/#options-hwdec)) [R].

**Is the processor enough until then?** 3840×2160 with 60 pictures a second leaves 16.7 ms for each. Decoded and copied, in ms, median and 95% [T]:

| Threads | H.264, 40 Mbit/s | H.265, 10 bits, 25 Mbit/s | AV1, 10 bits, 20 Mbit/s |
|---|---|---|---|
| 1 | 8.7, 12 | 19, 22 | 7.2, 49 |
| 4 | 2.8, 6 | 6.1, 14 | 5.6, 27 |
| 8 | 2.3, 4 | 5.4, 9 | 5.5, 22 |

Yes on this machine, with a few pictures ahead, on films of five seconds that I made, with noise in them. It costs power, and on a weak laptop 4K won't do. Not measured.

## 6. What is built of FFmpeg

There are two builds of the same version, with the same functions, so `lua/c/ffmpeg.lua` is for both:

- **The small one, `ffmpeg_small`, comes with the program** and reads pictures and songs. Of films it only sees that they are films.
- **The full one, `ffmpeg`, is for films.** It's too large to come with the program, so it's built on the person's computer by `tools/films.sh`, in a few minutes, and lies in their data folder
  (`~/.local/share/everything/libraries`), named by its SHA-256. Until it's taken out of git, the one in `native/` is used where that isn't there.

`lua/film/libraries.lua` finds them. Each file is opened with the small one first, which takes 15 ms. Only if that sees pictures that aren't a cover, or can't read something, does the full one get
the file. If it isn't there, no process is started for it, and the person is told how to get it. For ARM and Windows there's no small one in `native/` yet, so there the full one does everything.

The full one is only used if it has exactly the bytes that we know. That works as builds are reproducible: `tools/films.sh` builds in an Alpine Linux of its own, always with the same
compiler, and the same bytes came out in four builds. [T] If Alpine changes that compiler, the script says that something else came out. Then the known checksum has to be changed, or Alpine's packages kept.

| For x86_64, stripped | Size | Packed (gzip) |
|---|---|---|
| **`ffmpeg_small`: pictures and songs**, with `libdav1d` for AVIF, and zlib | 5.8 MB [T] | 2.4 MB [T] |
| the same for aarch64, built but never run | 3.9 MB [T] | |
| **`ffmpeg`: all of FFmpeg's own decoders and readers**, `libdav1d` for AV1, as FFmpeg's own decoder only works with a graphics card [R], and zlib | 23.9 MB [T] | 10.2 MB [T] |
| the same for aarch64 | 15.9 MB [T] | |

Others that were measured:

| For x86_64, stripped | Size |
|---|---|
| only the formats that people have, without `libdav1d` | 11.7 MB [T] |
| everything that FFmpeg has, as Alpine ships it, with filters | 33 MB [T], and the libraries that it needs |
| for writing: Opus 0.5, SVT-AV1 7.7, libvpx 3.3 | 11.5 MB [T] |
| for writing with GPL: x264 2.3, x265 20 | 22 MB [T] |

The other libraries in `native/` are 5.9 MB for each architecture.

- **The small one plays** MP3, MP2, AAC, ALAC, FLAC, Opus, Vorbis, WavPack, Monkey's Audio, AC-3, E-AC-3, WMA 1 and 2, and the usual kinds of WAV and AIFF, from their own files and from MP4, Matroska, WebM, Ogg and
  CAF. All of these were played with it. [T] What else is sound, such as DTS, needs the full one.
- **The full one reads** everything that FFmpeg can by itself. In a locked process a rare decoder costs size and little else, and so nobody has to ask for a format
  first. zlib is for PNG and compressed tracks in Matroska. It's the version that `native/` has already, linked in.
- **One library**, made of FFmpeg's and the two others, that shows FFmpeg's public functions and nothing else. It needs the C library only.
- **What we change in it** is in `tools/ffmpeg.patch`, the limit for JPEG and PNG (section 1), **and what we add** in `tools/comb.c`, for interlaced films. That makes it 24 KB larger. The LGPL
  wants both to be said and given along.
- **Not built:** encoders, all filters but bwdif, which only our function can reach, devices, network, FFmpeg's programs. Everything that isn't there can't have holes. A program that wants a film from the network
  hands over the bytes.


### The license

| | What applies |
|---|---|
| FFmpeg as above | LGPL 2.1 or later. Built without `--enable-gpl` and `--enable-nonfree`, as separate libraries, with the source offered ([their checklist](https://ffmpeg.org/legal.html)) [R]. `native/` does that already in this form for others: pinned sources, and the script that builds them |
| dav1d, Opus, SVT-AV1, libvpx | BSD, or nearly |
| **with x264 or x265** | **GPL for all of FFmpeg** ("the GPL applies to all of FFmpeg") [R]. Whether that reaches our Lua code, which runs in the same process, or even the program on the other side of the socket, is a question for a lawyer. The media process is ours, so I'd assume at least that one |
| `--enable-nonfree` | can't be passed on at all [M]. Never |

**Patents** are another matter than the license. FFmpeg says that it doesn't know which ones apply, and that those who earned money with it were asked for
fees [R]. AV1, VP9, Opus, FLAC and Vorbis were made to be free of them [M].

**So writing H.264** has these ways: x264, with GPL; Cisco's OpenH264, BSD, simpler and larger files [M]; the graphics card, later; or not at all, and AV1 or VP9 in WebM instead, which
all browsers play [M].

### What `lua/bind` learned for it

`data/c/claims/ffmpeg/looked-up.claims` has the claims for 39 functions, which is all that reading needs, and what may be written into FFmpeg's objects. Each names its place in
FFmpeg 9.1. New in `c.md`, and for any library:

- **Fields of objects that C made**, such as the width of a picture, are functions of their own. Reading a number needs no claim, writing one does.
- **Lists inside an object**, whose length is in another field, such as the streams of a file.
- **Functions that end what an address leads to and empty it** (`av_frame_free(AVFrame **)`): `releases_at`.
- **What an object may only have in some state**: a decoder has to be open to be flushed, and `is_only_for(avctx, avcodec_is_open, 1)` asks it. So no order had to be built.
  The width of a frame is only written while there's no picture in it. And a frame without a format would end the process in `sws_scale_frame`, so that's an error before.
- **Memory of a picture**: `av_image_copy_to_buffer` takes the addresses, the lengths of the rows, the format and the size from one frame, and Lua gives only the frame. It copies all into a memory of
  ours, whose size it checks.
- **`AV_NOPTS_VALUE`**, -2^63, is the only number beyond 2^53 that Lua is given.

FFmpeg writes most of what is needed as comments, but not in a fixed form. So these are looked up by hand, as with
Box2D. Because of the wall, a false claim there harms the media process and nothing else.

**Sound comes with alternating channels** (`AV_SAMPLE_FMT_FLT`), as the length of the other channels isn't in the frame otherwise. For subtitles, AVSubtitle is
one of the few structs that Lua makes and C fills.

## 7. What the user decides

| | Recommendation | Why it's yours |
|---|---|---|
| **Should films be written as H.264 or H.265?** | not at first: AV1 and VP9 with Opus, which need no GPL | everybody's phone and program takes H.264. With x264, the GPL applies at least to the part that uses it, and you haven't said which license `everything` has |

Nothing before step 8 depends on it.

## 8. The order of building

| | | Lines, estimated |
|---|---|---|
| 1 | sound by itself: the protocol, a memory of samples to the speaker | built: 690 |
| 2 | starting and locking the process, messages, shared memory | built: 615 |
| 3 | FFmpeg, what `lua/bind` lacked, and the claims | built: 700, and 960 of claims |
| 4 | opening, what is in a file, exact pictures and sounds, the index | built: 1664 |
| 5 | the player | built: 720 |
| 6 | subtitles, as text and as pictures | built: 800 |
| 7 | pictures | built: 1300 |
| 8 | writing and converting | 500 |

1 and 2 don't depend on each other. Exact access (4) comes before playing (5), which only adds the clock and the sound to it. **It's done when** ten thousand damaged files end in an error or a film and never in anything else; a film of two hours is in step to 20 ms at its
end; and the picture for a number is the same whether one came to it from the front, from behind or by jumping.

## 9. What I didn't find out, and the trials

- **A real speaker, and a real desktop's sound server.** The delay that a server reports was never compared with what is heard.
- **How steady the server's clock is on real devices**, and over hours.
- **A real window.** `examples/film.lua` was only tried in a pretended one. The compositor doesn't say when a frame will be seen, so it assumes 10 ms.
- **Real films.** Mine were made by FFmpeg itself, and are easier or harder than what a camera makes.
- **Exact pictures and samples**, in 71 films of 600 pictures and 38 sounds, made by FFmpeg: H.264, H.265, VP8, VP9, AV1, MPEG-1, 2 and 4 and others; with B-frames, open GOPs, a changing rate
  and times that begin late, or that the file doesn't say. Each of 60 jumps, 33 steps forth and back and 10 numbers gave the same picture as playing up to it. [T] Of the sounds, all are at the same place, and all but
  four codecs have the same bits: AC-3 and E-AC-3 get noise from the decoder, and MP2 and Opus differ by about the smallest step of 16 bits at most.
- **Damaged files.** 452 small films with some 100 codecs, in files with 68 different endings, all made by FFmpeg itself, were damaged in 24,000 ways: bytes changed, left out,
  doubled, set to extreme values, or the end cut off. Each was opened, and pictures, sounds and the number of pictures were asked for. [T]
  - The first 12,000 found two mistakes. One film ended the process: FFmpeg 9.1 converts a picture whose colors have a reserved number (13 to 21 of
    ITU-T H.273) with an index that it calculates from 0/0. The program got an error, as it should. We now take that number for one that isn't given. Eleven had times that no Number
    holds, for which our own code had an error at every question. Both are in `tests/film/`, as `odd.mov` and `when.ivf`.
  - The other 12,000, after that: 1,266 were no film, 8,353 answered everything, 2,192 did and said what they couldn't read, and 189 answered some questions with
    an error. No process died, and none took longer than 1.7 seconds for all questions together.
  - 900 others went to the player: 99 were no film, 800 were played to their end, 12 of these with an error on the way, and one, which the damage had made 98 seconds
    long, was still playing when the trial stopped looking.
  - 8,000 more, of 13 files that are interlaced or have subtitles as pictures: 763 were no film, 5,148 answered everything, 1,263 did and said what they couldn't read, and 826 answered some
    questions with an error, most of them because a `.sub` file alone doesn't say its size. No process crashed. The first tries found that after such an error the next question about subtitles
    failed, too, which is repaired. One process, of some 30,000, ended with 1 while it was opening a film, which is how Lua ends if it can't start. The same film opened every time afterwards, and
    6,000 other starts went well, so I don't know why. The computer had a load of about 100 at that time.
  - They were changed at random. Somebody who knows a hole in FFmpeg finds more than this.
- **Damaged pictures.** 27 small ones in 14 formats were damaged in 15,000 ways, as the films were. Each was opened and read whole, small and in part. No process died, and none
  took longer than 6.7 seconds for all of it together. [T] Of the last 6,000, with what is built now: 2,389 were no picture, 2,874 showed one, 725 showed one and said that a part may be broken,
  and 12 were opened and then had an error, all of them the AVIF whose alpha is a second picture, when that one was broken. 500 others were compared with ImageMagick 7.1.2: 229 were read by both, and 184 of these looked the same. The other 45 are
  JPEGs, where the missing part is green here and gray there, and what comes after the damage can differ. 83 were read only here, 8 only by ImageMagick, 180 by neither.
- **HEIC with tiles.** 15 files, read with their stored colors and compared with libheif 1.23.7 (`heif-dec`): 2 from iPhones (8 Plus and 13 Pro), another of Apple's with a picture for each eye, 1 from a Xiaomi,
  2 from Sony cameras and 1 other, from the tests of [pillow_heif](https://github.com/bigcat88/pillow_heif) (BSD-3-Clause), and those of Nokia and FFmpeg from
  [FFmpeg's samples](https://fate-suite.ffmpeg.org/), for which I found no license. None of them is in our tree. In 13, no color is farther than 4 of 255.
  The other two: one of Nokia's has transparent pictures on each other (above). And in one from a Sony camera, the bytes say that black is 0, and the file says that it's 16. We go by
  the file, as the standard wants it. libheif's result has still more contrast, and I don't know why. [T]
  - The largest has 200 million pixels, and takes 2.2 to 2.6 s to read whole. 1.4 to 1.9 s of that are FFmpeg's, the rest is its profile (Display P3), whose colors are remembered now, as most come many times.
  - 6,000 damaged ones, of 12 files: no process died, and the slowest took 1.8 s.
  - FFmpeg 9.1 reads places below 0 of pictures that lie on each other as if they were above 32,767. We correct that. And of the color where nothing lies, it takes the
    lower 8 of 16 bits instead of the upper ones, which we can't see: white and black are right, and others only if both halves are the same.
- **Pictures from cameras** otherwise: mine were made by ImageMagick, avifenc, heif-enc and FFmpeg. The raw formats weren't tried.
- **aarch64**: the list of system calls is made from the headers of each architecture, and all of them exist there. But the lock never ran:
  what I have for aarch64 is an emulator that has no `seccomp`. It says so and the process doesn't start, as it should.
- **The compositor taking brightness and color as they are**, which would save converting. Wayland has it as an option for shared memory [M].
- **Termux**, which has no Wayland by itself and gets its sound from PulseAudio [M]. The protocol would be the same.
- **HDR.** FFmpeg makes ordinary colors of it by itself, and nobody has judged how that looks. Films with transparency, and films whose pictures come at uneven times, are in `tests/film_test.lua`.

In `/tmp/claude-1000/s/208316410056/scratchpad/mine/ff/`. The scratchpad can be cleared, so copy what should stay.

| | |
|---|---|
| `b.sh` | how FFmpeg was built |
| `../sync/` | picture against speaker |
| `../fuzz.lua`, `../pfuzz.lua`, `../f2.lua` | damaged films, for films and the player, and exact pictures |
| `trial/media.lua` | both processes, the locks, the times, exact jumps |
| `trial/pulse.lua`, `snd.sh`, `pw.sh` | the protocol in Lua, and the two servers in a sandbox |
| `trial/index.lua`, `headers.lua` | reading a file without decoding, and what `lua/bind` says about the headers |
