# Screens and input

A design. Of drawing on the card, only the second LuaJIT and the search for drivers are built. It uses the words of `types.md`
and `c.md`.

How each statement is known: **[T]** tried on this machine, **[R]** read in the source named, **[C]** concluded,
**[M]** from memory and not looked up. Tried on a Ryzen 9 9900X, with its integrated GPU ("small GPU") and a
RX 7900 XTX ("large GPU"), Mesa 26.3.1, NixOS. Everything ran on six cores, in a private sway without a screen, while
other work kept the machine at a load of 18 to 31. The user's own screen was never used. Of the pages on Steam, Flatpak,
Chromium, NVK and NVIDIA's developer, I read excerpts that a search gave, not the whole pages.

## The short version

- **The driver:** a small separate process, built for glibc, owns the GPU. It gets drawing instructions from us and gives
  back pictures as file descriptors. Asking it costs **0.005 ms**. It worked with the machine's own driver, in a sandbox,
  and when it was killed, our window stayed and showed the next picture after 32 ms (45 at most). [T]
- **Other programs:** an unmodified Firefox 162.0.2 ran inside a small Wayland server in Lua. Its GPU pictures were
  shown bent, without passing through the CPU, and four of four clicks on bent buttons hit the right one. [T]
  Picture: `firefox-bent.png` next to this file.
- **Looks:** an effect is an ordinary checked Lua function from a point to a color. We translate it for the GPU, or
  LuaJIT runs it. In a trial both gave the same picture, to within 1 of 255 per channel. [T]
- **What's under a point:** geometry, not ids from the GPU. An effect that moves things has to say where each point comes
  from, and that same function answers for the pointer.
- **Drawing on the card** is section 7. Where the sections before it say something else about the first step, section 7 counts.

## 1. The design

### How a picture is enlarged and shrunk

From the user: "interpolation should be relatively cheap right? what about changing default/current interpolation mode". Built, in `draw/resampling.lua` (the ways) and `draw/resampled_image.lua` (who does it). Without a word about it, a picture is enlarged between four pixels and shrunk by the mean of the area.

**Whoever makes the list says it, for each picture,** and leaves it out for what is done today. Which one is the default, and for what, is up to the program.

```lua
-- draw/resampling.lua: linear, bicubic
--: Kernel = { support_radius = Number, weight = Function({ Number, Number }, { Number }) }
--   weight: of a pixel, by how far it is from the place that is asked for, and by how many of its pixels go into one of the screen's. support_radius: beyond this it's 0
--: Scaling = { enlarging_kernel = Kernel, shrinking_kernel = Kernel, scaling_while_resizing = Optional(Scaling), source_oversampling_log2 = Number }
--   scaling_while_resizing: what stands in while its size or angle changes, or nil for the same. source_oversampling_log2: how many steps larger than needed to shrink from
{ discriminator = "image", image = image, x = 0, y = 0, width = 300, height = 200, scaling = resampling.bicubic }
{ discriminator = "image_pyramid", image_pyramid = image_pyramid, displayed_frame_number = 0, x = 0, y = 0, width = 4000, height = 3000, scaling = resampling.bicubic }  -- tiles (media.md)
```

A picture that is tiled or cut in nine doesn't take one. One that isn't there in steps gets them when it's drawn: halves of halves, which stay.

A new one is a new record with two functions, and nothing else changes. Both painters turn `weight` into a table of numbers, and the card only sees that. So one shader does all of them, and nobody's code runs on the card. CSS's `pixelated`, the nearest pixel with edges that stay even at any size, can be added like this too.
Shrinking stretches the kernel by as much as the picture gets smaller. If the weights can be negative, the result is cut to what a color can be.

| | Reach | Pixels read for one, enlarged | While it's zoomed or turned | Shrinks from |
|---|---|---|---|---|
| bilinear, and the mean of the area for shrinking (as today) | 1 | 4 | itself | the next larger step |
| bicubic | 2 | 16 | bilinear | one step larger than that |

- **Which steps are right for what:** a step (`media.md`) is already a mean. For the mean of an area that's right, as a mean of means is nearly the same. Bicubic is chosen for fine detail, and the mean has weakened that:
  the finest that can be shown by up to 36% from the next larger step, by 3 to 10% from the one after it. (Calculated: sin(x)/x.) So `source_oversampling_log2` is 1 for it. Up to 16 pixels go into one in each direction then, and the card reads all 256 for each pixel, once at rest. *If that's too much for a small card,* it has to be done across and down in two passes, as the processor does it.
- **While it's zoomed or turned,** the scaling itself says what stands in, and the map of a `movable` says that it is. So neither the program nor the painter needs a rule. [CSS](https://drafts.csswg.org/css-images-3/#the-image-rendering) names the same as something that browsers may do.
- **While it's only moved, nothing stands in on the card.** It calculates what is in sight for each frame, and `movable.is_bending` says whether it's more than moved. On the processor it's as while zooming, for now: the pixels are calculated for each frame, and the cheaper way stands in for a dear one.
  At rest it keeps squares of 128 pixels, 64 MB of them, so scrolling by whole pixels only needs the new ones.
- **At rest, the dear ones don't hold up typing.** On the card, 16 reads are for once and not for each frame. On the processor, the cheaper one is drawn at once. The dear one is made a square at a time, for about 4 ms
  between other things, and once all are there, they're drawn again. If the picture changes or is zoomed before that, the rest is given up. Only windows do that; elsewhere it's made at once.
- **The edges of tiles:** the painter puts them together. It takes up to 3 pixels from the neighbors of the same step, and up to 12 for shrinking. If a neighbor isn't there yet, the last pixel is repeated, and it's drawn again when the neighbor comes. Each pixel of the screen belongs to one tile, by its middle, so there are no lines between them, at any angle. Whole pictures repeat
  their last pixel, too.
- **In which light:** in the values as they're stored, for all of them. That's what `paint.lua` does, and what the steps are made with. It isn't quite right when shrinking: fine light and dark lines come out darker than from a
  distance. mpv shrinks in linear light by default, and advises against that for enlarging, where Lanczos leaves halos. [R] Linear light for shrinking would need steps made that way too, so it's a choice for all steps of a picture and not only for the painter.

### Who does what

```
 programs ──scenes──▶ display ──instructions──▶ GPU process ──▶ driver of the machine
 (Lua, checked)       (Lua, checked, musl)       (glibc, sandboxed, one per graphics card)
                       ▲    │  ◀──pictures (dmabuf), "done" (sync file)──
 Firefox ──Wayland─────┘    └──▶ somebody else's desktop, later the kernel
```

- **A program** describes what it shows as a *scene* and never touches a pixel of the screen.
- **The display** holds the window or the screen, all input, the current scenes, and the clock for frames. Nothing that
  can take long runs here. In the first step it's in the program's own process; section 5 says when it moves out.
- **The GPU process** knows no windows, no programs and no input. It gets shapes, pictures and effects, and draws.

### A scene

A scene is plain data, a tree of: shapes, text, pictures, another program's window, and groups. Everything can have a
place, a transform, a clip, and an effect. `draw/display_list.lua` is already nearly this for the first three.

It's data and not calls, for four reasons: it can be sent to another process; the display can draw it again without
the program; the CPU and the GPU draw from the same thing; and the display can keep the scenes of the last few frames,
which section 4 needs.

**A program's window is one of these things and nothing special.** Placing, scaling, bending and restyling it is the
same code as for a button.

### Looks: one small language, used in three places

Nothing here knows what a shadow, a blur or a theme is. There are only functions that others write:

| | From | To | Used for |
|---|---|---|---|
| **color** | a point, the time, values, the pictures it was handed | a color | gradients, shadows, glass, blur, anything |
| **from** | a point of the result | the point of the content that is shown there | bending, waves, lenses, and finding what's under the pointer |
| **movement** | the time | a number, used as place, size, opacity or a value of an effect | animations that go on while the program is busy |

They're written in a part of checked Lua: numbers, `if`, functions, and loops with a fixed count. No tables, strings or
errors. That's a restriction of the existing checker, whose core already has all types at that point, so no
second language and no shader compiler is needed.

- **For the GPU** it becomes SPIR-V, the format drivers take. In the trial, a 51-line file held the translator, one effect and the
  comparison. It made 2,008 bytes in 0.2 ms, the official validator accepted them, and the driver took 7 to 10 ms more. [T]
- **For the CPU** it's already Lua.
- **An effect also states** how far around a point it reads (a blur) and how far it draws outside of its content (a
  shadow). Without that, we couldn't know what to draw again after a change. A wrong statement can't break anything: the
  picture it gets ends there.
- **Several steps** are allowed: the result of one effect is a picture for the next, and an effect may get its own last
  result. That's what a fast blur needs, and trails, feedback and simulations.
- **What doesn't fit:** things made of many points or triangles, such as particles, 3D models and the page curl of a
  real mesh. They need a second kind of function, from a number to a place. It can be added without changing the rest.

**Different authors don't need to know each other**, as an effect only sees the pictures and values it was handed. If two
are applied, one's result is the other's input.

**Many effects can't slow down everybody without a sign**, since loops have fixed counts. So the most work an effect can
do is known before it runs, and the GPU reports the time each one took.

### The CPU draws the same, slower

| 960×540, one effect with 6 sines or cosines per point | |
|---|---|
| LuaJIT, one thread | 33.7 ms |
| Mesa's driver for CPUs (lavapipe), six threads | 4.6 ms |
| small GPU | 0.33 ms |
| large GPU | 0.10 ms |

All [T]. No channel differed from LuaJIT's by more than 1 of 255: 2.0% of the values on both GPUs, 0.003% on lavapipe.

So per thread, LuaJIT is about as fast as the driver made for this. **I'd use our own Lua**, spread over a few
processes that share the memory: lavapipe needs LLVM, which alone has 189 MB. "Shows the same" then means the same
picture less often. A large blur that moves won't be smooth on a CPU, whoever draws it.

I tried one effect only, and only operations that everyone rounds nearly alike. Reading from pictures between two pixels needs a test of its own.

### What the window draws today

A look (`web.md`, "Looks") can say many things. In `draw/display_list.lua` all of them come from two operations, which came to the
existing ones (fill, round rectangle, stroke, text, image) without changing those by a pixel.

| Operation | What it is |
|---|---|
| **`list:shape(shape, paint)`** | how much of each pixel a shape covers, times the color there |
| **`list:group(list, options)`** | another list as a whole: moved, turned, scaled, skewed (`transform`); cut to a shape (`clip_shape`); let through (`opacity`); mixed with what is behind it (`blend_mode`) |

- **A shape** (`draw/shape.lua`) is a box with corners, or an outline of lines and curves (`path`). It may be only its `border`, may be blurred
  (`blur`), and may have a `hole`, another shape.
- **A paint** (`draw/paint.lua`) is a color, a gradient (linear, radial, conic, repeating or not), or a picture (in a box, tiled, or cut in nine).

| A look says | It's drawn as |
|---|---|
| layers behind and in front | shapes, one after the other |
| border, ring around the focus | a shape with `border`, or with the box as its `hole` |
| shadow | the box, moved, larger by the spread (`shapes.inset_box`) and blurred; its hole is the box itself |
| shadow inside | the box, whose hole is the blurred one |
| picture that fills | a paint whose box is larger than the shape |
| how solid, turned, scaled, blended, cut to a shape, round corners that cut the content | a group |

**What comes later has its place:** an outline that somebody computed is a `path`; a picture that somebody computed is a picture. Colors
per point become one more kind of paint. All of it is plain data without functions, so the GPU can draw the same list.

#### What each has to look like

Taken from the specifications, where they say something:

| | |
|---|---|
| gradients | colors are mixed premultiplied and in sRGB as they are ([CSS Images 3](https://www.w3.org/TR/css-images-3/), 3.4.2) |
| blending, letting through | also in sRGB as it is ([Compositing 1](https://www.w3.org/TR/compositing-1/), 5.1, 9, 10) |
| shadows | a Gaussian with half the blur radius as its deviation; each pixel may miss it by 5% ([Backgrounds 3](https://www.w3.org/TR/css-backgrounds-3/), 6.1.2). Ours is the Gaussian itself, not three box blurs |
| corners that are too large, corners of a spread shadow | the factors of Backgrounds 3, 4.5 and 6.1.1 |
| antialiasing, pictures made smaller or larger | no specification says. Ours: the exact area of the pixel that is covered; the mean of the area that a pixel stands for; between four pixels |

**The tolerance is how far browsers are from each other.** `lua/pdog_tests/by_hand/looks_test.lua` (`nix develop --command bin/luajit lua/pdog_tests/all.lua looks`) draws 63 cases (4 of them text) here, in Chromium 158 with its CPU and
its GPU drawing, and in Firefox 160, and compares them pixel by pixel. A case is marked if the nearest browser is further from us than the
browsers are from each other (or than 3 of 255, for rounding). A fixed number would be wrong: along a round corner Chromium's own two
ways differ by up to 58 of 255. The largest difference of a channel, at scale 1 [T]:

| | to the nearest browser | among the browsers |
|---|---|---|
| gradients | 1 | 1 |
| round corners, borders, cuts, turned edges | 0–27 | 18–155 |
| shadows | 1–9 | 4–96 |
| pictures, larger, tiled or turned | 0–8 | 0–68 |
| pictures, smaller | 16–27 | 27–47 |
| the 15 ways of blending | 2–9 | 3–15 |

The test compares at scales 1 and 2. At those and 1.5, all agree by that measure but two things:

- **At scale 1.5 what cuts a group isn't where `clip-path` is**, by up to half a pixel. We round every box to whole pixels, also one that cuts, so
  that it fits the one that it cuts. Browsers round boxes too, but not `clip-path`.
- **Text can't be compared by pixels.** Its shapes look the same, but Chromium, Firefox and we each round the line's height differently, by a pixel.

**Something solid has to reach over what lies under it.** Where an edge covers half a pixel and what is below it ends at the same edge,
a quarter of the background shines through, as a light line around a turned box with a shadow. Browsers avoid it, and `list.inset(box, 1)` is there for it: for
the hole of a shadow under a solid box, and for the filling under a solid border.

#### Turned, and larger

- **Shapes are computed anew** where they come to lie, not bent as pictures, so edges stay sharp at any size. Outside of a `map`, boxes lie on whole
  pixels; inside of one they lie exactly where it puts them. Chromium does that too; Firefox rounds what is only moved or scaled.
- **Text is drawn anew from its outlines** at the new size and angle. Only larger or smaller, it's drawn as at any other scale, fitted to the lines of
  pixels. Turned or skewed it isn't fitted, as there are no such lines any more. Browsers do the same.
- **Pictures, and glyphs that are pictures (emoji), are bent.** So are blurred shapes, which have nothing sharp to lose.
- **A stroke stays equally wide** when it's skewed. In a browser it would get wider in one direction. [guess: nobody will see it]

#### Groups, and surfaces that let through

- **A group is drawn where it belongs, and then what was there before comes back** as far as it's cut or let through. That gives the same as a surface of
  its own, and needs only the corners where something is cut. A surface of its own is only needed for blending.
- **What blends sees only its own group.** In CSS that also holds for a turned or translucent element, but not for one that only cuts (`overflow`).
- **Pixels have an alpha now.** Drawing onto an opaque surface gives what it gave before. The window stays opaque; only a popup that
  asks for it gets a translucent buffer.
- **A popup's shadow lies in its `margin`.** It isn't counted when the popup is placed, and a press there goes to what is below. Both are what `xdg_surface` and
  `wl_surface` have for it. Tried in a hidden sway at scale 1.5. [T]

#### What didn't change stays untouched

Each entry knows the box that it stays within: a shadow reaches 1.5 times its blur beyond its shape, and a turned box has a larger one around it. The tree
already draws anew only the parts whose boxes changed. That needs one thing of the drawing: **a part drawn by itself has to be
the same as that part of the whole**, or its edge would show. 2,000 random lists with groups in groups were drawn whole and in four parts, and
no pixel differed. [T] Rounding a coordinate by where the part begins was enough to break it.

#### What it costs

One thread, 3840×2160 at scale 2, on a machine that was busy otherwise, so give or take a quarter. [T]

| All of the screen | ms | | ms |
|---|---|---|---|
| color | 3 | photo of 4000×3000 | 27 (first time 290) |
| translucent color | 25 | small picture enlarged | 96 |
| gradient downward, aslant | 14, 27 | multiplied | 103 |
| radial, conic | 44, 150 | blended by hue, saturation, color, luminosity | 270 |

| A frame | ms |
|---|---|
| 24 cards with border and text, as was possible before | 38 (before: the same) |
| gradient, 24 cards with shadow, picture, round corners, translucent border, button, text | 160 |
| the same, only one card and its shadow | 16 |
| the same, half solid as a whole | 190 |
| the same, turned as a whole | 1,700 |
| shadow of a dialog of 800×600, blur 60 | 21; turned 100 |

- **Still pictures and small changes are fine on the CPU.** A card that lights up under the pointer fits into a frame at 60 Hz.
- **What waits for the GPU at 4K:** anything that moves or fades over the whole screen, scrolling where all behind it is drawn anew, and turning something large with
  shadows and text. Without it these jerk, but come out the same.
- **Memory:** each group within a group that is cut, let through or blended takes one more picture of the window's size (32 MB at 4K), once it's
  used for the first time.

**Left out:** perspective, dashed borders and sides of different colors, gradients in other color spaces, and
pictures enlarged without smoothing.

## 2. The way to the driver

A driver has two parts: one in the kernel, and a library that turns drawing commands and shaders into the GPU's own
code. That library is loaded into the process that draws. It's built for glibc, and different on every machine.

### All ways out

| | Works with NVIDIA's own driver | What we ship | What a bug in it reaches | Verdict |
|---|---|---|---|---|
| **A. Separate glibc process, the machine's driver** | should; nothing in it depends on the vendor, but I had no such card | one small binary per processor | pictures on that GPU, and the kernel | **take this** |
| **B. The machine's driver in our process, with glibc imitated** ([SoLo](https://github.com/pg83/solo)) | its authors say "NVIDIA GPUs", without saying which driver [R] | 13,700 lines of C++ that imitate glibc, on trust | everything of ours | works, reaches too much |
| **C. Our own Mesa for musl, in our process** | no, only the open drivers | 19 MB for AMD, 29 for Intel, 23 for NVIDIA; Alpine's build adds 189 MB of LLVM | everything of ours | works, wrong for the same reason |
| **D. Our own Mesa in a separate process** | no | as C | as A | only as an addition to A |
| **E. Talking to the kernel without a library** | in theory | a driver for each family of GPUs | the kernel. Our part would be checked Lua | not possible for us |
| **F. The whole program on glibc** (`c.md`, "Where a library and its headers come from") | yes | a second LuaJIT | everything of ours | the binary is useful for A; the arrangement isn't |
| **G. No GPU of our own: hand Firefox's pictures on to the desktop** | yes | nothing | nothing new | can't bend or restyle, and ends at step 3 |

**A was tried in full.** Section 3 has the numbers.

**B was tried** with SoLo's finished demo, in a sandbox: it loaded this machine's unmodified AMD driver and lavapipe
into a program with only musl, and both drew the same picture. [T] So this is real. It's one C library, not two, so it isn't what
was ruled out. But each glibc function a future driver uses has to be imitated, or the program ends. NVIDIA's driver on
musl was also made to run by [Chimera Linux](https://linuxiac.com/?p=222574), with gcompat, a patched musl and an own
library for mutexes; they call it experimental [R]. If A ever fails somewhere, B is the next thing to try, still inside
the separate process.

**C was tried** with Alpine's packages: our LuaJIT loaded Mesa 26.3.3 for musl and drew on both GPUs. [T] It isn't
faster than A in a way that matters (section 3). It has to be updated for each new GPU, and 1 of the 3 large vendors
is served only partly.

**E, in numbers** (lines, counted on 2026-12-24 [T]):

| Mesa, for one vendor | |
|---|---|
| AMD: Vulkan 123,956; shader compiler 81,815; memory layouts 67,454 | 472,042 with all parts |
| Intel | 491,614 |
| NVIDIA (open) | 275,533 |
| used by all: compiler 311,701, Vulkan 96,582 | |

[tinygrad](https://github.com/tinygrad/tinygrad) does it for computing only, in 980 lines for AMD and 818 for NVIDIA,
plus tables, and brings its own code generation. It draws no triangles, and has no compressed pictures or screens. So E
is possible for computing on one family of GPUs. It's not a way to show Firefox on any machine.

### How others who ship on any Linux do it

| | |
|---|---|
| Steam | takes the driver from the machine, and glibc from the machine or its own runtime, whichever is newer ([docs](https://gitlab.steamos.cloud/steamrt/steam-runtime-tools/-/blob/79e929e3ae584485dd82587ccb248f9fc4aac49c/pressure-vessel/README.md)) [R] |
| Flatpak | ships Mesa as an extension, and one extension per version of NVIDIA's driver, as it has to match the kernel's part ([discussion](https://discourse.flathub.org/t/how-are-flatpak-graphics-drivers-handled/4668)) [R] |
| Chromium | a separate GPU process, with its own sandbox. The others can't reach the graphics API ([2010](https://blog.chromium.org/2010/08/chromium-graphics-overhaul.html), [sandbox](https://chromium.googlesource.com/chromium/src/+/HEAD/docs/linux/sandboxing.md)) [R] |
| ordinary programs | are built for an old glibc and load the driver [M] |
| SoLo | see B |

So the machine's driver with the machine's glibc is the normal way, and the separate process is Chromium's. A is both.

### Details of A that the trial settled

- **Which glibc?** On NixOS, `/lib64/ld-linux-x86-64.so.2` is a dummy that starts nothing. So we find the driver first, read which glibc it
  names, and start our binary with that one's loader. Here the binary was built with glibc 2.40 and ran with the
  driver's 2.44. [T] The LuaJIT for glibc in `bin/` is linked against 2.19, needs no function newer than 2.17, and drew on both GPUs and on lavapipe. For aarch64 it only ran in an emulator. [T] On other systems, the usual loader is right [C]. On a musl system such as Alpine, our own musl
  binary loads the driver [T, with their driver, not on their system].
- **No Vulkan loader library is needed.** NixOS doesn't even have one next to its drivers. The process opens the driver
  itself, through the interface that loader uses. [T]
- **Start:** 17 to 72 ms until it's ready. [T]
- **In a sandbox** it ran with its driver's files, one device file (`/dev/dri/renderD129`), and that device's
  directory in `/sys`. No network, no home, no other processes. Without `/sys` it failed. [T] I used bubblewrap. A
  program can also restrict itself (Landlock, seccomp), which needs no other program; I haven't tried that.
- **Two GPUs:** pictures from the large GPU were shown by a compositor on the small one, in the plain layout both
  know, with the same delay. [T] So: one GPU process per card, and each screen is drawn by its own card.

### What NVIDIA means for each

This machine has no NVIDIA card, so nothing here was tried.

- **The own driver** exists only for glibc, and its library has to match the kernel's part exactly. That rules out C, D
  and shipping it. A takes what's installed.
- **Waiting:** NVIDIA's driver doesn't tell others through the picture itself when it's done
  ([an NVIDIA developer](https://gitlab.freedesktop.org/xorg/xserver/-/merge_requests/967)) [R], and my trial relies on that. It needs the
  explicit way, `linux-drm-syncobj-v1`, in both directions: to the desktop and from Firefox. NVIDIA supports it since
  driver 555, with kernel 6.8 or newer
  ([README](https://download.nvidia.com/XFree86/Linux-x86_64/610.43.02/README/wayland-issues.html)) [R]. **So this
  belongs in the first version**, for all vendors.
- **The sandbox** needs other device files: `/dev/nvidia0`, `/dev/nvidiactl` and others [M].
- **The open driver** (NVK, in Mesa) covers cards from the GTX 16 and RTX 20 on. It's still clearly slower in most games
  ([Mesa 26.2](https://phoronix.com/news/NVK-Mesa-26.2-Performance)), and needs the kernel's nouveau module, not NVIDIA's [R].
  Nothing changes for A: it's just another driver.

### What a bug or a hostile picture can reach

| | A, D: own process, sandboxed | B, C, F: in our process |
|---|---|---|
| all that's shown through it, passwords being shown included | yes | yes |
| showing something false | yes | yes |
| keys, clipboard, files, network, other programs' memory | **no**: it never gets them | yes |
| our Lua's guarantees | **kept**: all we take from it are numbers and descriptors, which are checked | gone |
| the kernel, through its GPU driver | yes | yes |
| a crash | next picture after 32 ms [T] | the program ends |
| the GPU hangs | the kernel resets it, other programs' pictures may be lost too [M] | the same, and we may be lost |

A crash isn't theory: my first runs asked for a picture of 0×0, and AMD's driver read address 0x18 and died. Kernel log:
`segfault at 18 ... in libvulkan_radeon.so`. The Lua side got "closed" and went on to say so. [T]

**What gets in from outside:**

- **Pictures of other programs** are descriptors with a size, a layout and offsets, which can be lies. The GPU process
  compares them with the real size before the driver sees them; one that claimed twice its height was refused, and so
  was one with width 0. [T] What the compressed layouts contain, nobody can check. Only the hardware reads it.
- **Effects** never arrive as shader code, only as checked Lua, so nobody can hand the driver's compiler something of
  their own making. Browsers can't avoid this: Chrome's security team names the shader compiler as one of
  [two new attack surfaces](https://chromium.googlesource.com/chromium/src/+/HEAD/docs/security/research/graphics/webgpu_technical_report.md)
  of WebGPU [R].
- **Image files and videos** are never decoded in the GPU process by software. PNG is ours. Video needs a third process with FFmpeg or
  the like, which gives pictures like any other program. I haven't looked further into that.

**What stays on trust:** the driver, with everything shown on that GPU; the kernel; the GPU keeping processes apart; our
translator to SPIR-V; and the part of the GPU process that calls Vulkan. Claims can cover that last part, but not the
driver: Vulkan says what a caller must do, in a file made for programs (`vk.xml`: 598 places with lengths, 2,559 that
say what may be missing, 402 on which calls exclude each other [T]). It doesn't promise that a driver is correct
if everybody keeps to it.

**One rule for the shared memory:** the GPU process may only read the instructions we write there. In my trial it could also write;
that has to change (a descriptor that can only be read, and sealed memory).

### In which language is the GPU process?

| | C | Lua, on a second LuaJIT built for an old glibc |
|---|---|---|
| lines | 157 very dense ones in the trial | about the same |
| checked | no | yes, with claims, many of them read from `vk.xml` |
| new for the project | our first C source, and a compiler | two more binaries (x86_64, aarch64), nothing else |
| tried | yes | no |

**Recommendation: Lua.** It's the binary that `c.md` recommends for drivers, but as a second process and not in place of ours.

## 3. Speed

### What the separate process costs

1,000 rounded rectangles at 1920×1080, 1,000 frames, two runs. Median, in ms. All [T].

| | Separate process | Same process (C) |
|---|---|---|
| an empty question and its answer | 0.005 (95%: 0.009 to 0.011) | – |
| small GPU, until the picture is finished | 1.91, 1.95 | 2.05, 1.98 |
| of that, the GPU itself | 1.84, 1.86 | 1.97, 1.90 |
| large GPU, until the picture is finished | 0.16, 0.14 | 0.13, 0.09 |
| of that, the GPU itself | 0.09, 0.08 | 0.07, 0.05 |

So it adds up to about 0.05 ms, and on the small GPU nothing that can be seen. The two columns use slightly different versions of Mesa, so even that isn't exact.

### From the hand to the picture

A second program moves a virtual pointer 1,000 times a second. Measured is the time from sending a movement to when the
compositor says that the picture with it was shown. 60 frames a second, small GPU, 1,000 shapes. In ms. All [T].

| | Median | 95% | 99% |
|---|---|---|---|
| GPU, drawn as soon as the desktop allows | 16.5 | 17.0 | 17.0 |
| **GPU, drawn as late as possible**: 6 ms before the deadline | **5.9** | 6.3 | 6.4 |
| the same, 3.5 ms before (the desktop set to 3) | 3.4 | 3.8 | 3.9 |
| CPU, today's drawing | 16.4 | 17.0 | 17.3 |
| CPU, in another run | 18.7 | 32.8 | 35.0 |
| **With six busy threads on the same six cores:** | | | |
| GPU, late | 5.9 | 7.3 | 17.6 |
| CPU | 16.7 | 32.9 | 33.9 |
| **With another program's GPU work, in pieces of 8 ms:** GPU, late | 5.9 | 6.3 | 6.7 |
| **In pieces of 38 ms:** GPU, late | 9.0 | 91.1 | 91.5 |
| the same, and the other program has low priority | 6.1 | 26.5 | 46.5 |

**The largest gain is not speed but waiting.** With the GPU, asking for a picture takes 0.2 ms whether it's done early or
late. Whoever draws at once shows a position that is a frame old; whoever waits shows a fresh one. Today's drawing on the
CPU takes 9 to 17 ms for this scene, so there's nothing left to wait with.

What this doesn't show: the way from the mouse to the kernel and from the cable to the light. And a compositor without a screen
goes by a timer. For the whole way, a light sensor on the screen is needed.

### Rules that follow

1. **Draw late.** The display learns how long drawing takes, and starts that long before the deadline, plus a reserve
   that grows after each miss. With screens that can wait for a picture (VRR), there is no deadline while something is
   being moved.
2. **Nothing slow in the display.** No program's code runs there, except effects and movements, whose work is limited.
3. **Large work on the GPU goes in small pieces.** A GPU doesn't reliably interrupt what it's doing: 8 ms at once did no harm, 38 ms did.
   So a costly effect is drawn in tiles, or not for every frame.
4. **Priority must be given by the system.** High priority on the GPU was refused to an ordinary program [T], and so
   is real-time priority for the CPU here (the limit is 0) [T]. For the CPU, there's rtkit over D-Bus, which most desktops have [M]. Without
   it, about 1 frame in 100 was late under full load. When we are the desktop, the session can grant both.
5. **Other programs' pictures are taken only when they're finished**, which can be asked without waiting. So a slow
   Firefox never holds up the display. [T]
6. **The pointer is a layer of the screen's own**, in step 3, so it moves without any drawing.
7. **Each frame records its times**, from input to shown, in the product and not only in tests. The desktop reports when
   it was shown (`wp_presentation`), as the kernel does.

## 4. What is under a point

### Reading ids back from the GPU

The idea: draw everything a second time, with a number per object instead of a color, and read the pixel under the pointer.

**Ian Hickson's reasons** are in ["Building a UI Framework"](https://software.hixie.ch/ui-frameworks) (2025), the
footnote 257, on gestures. "In practice it has three major limitations" [R]:

1. **One object per pixel.** But a button in a scroll view in another one means that all three may want the touch.
2. **No transformations.** The input has to be turned back for a view that is turned. That needs the walk through the
   tree, and "once that walk is required, the benefit of having the texture is defeated".
3. **A complete repaint each frame**, since the texture "cannot be updated incrementally".

Others and my own:

4. **Waiting for the GPU** stalls it. Kenneth Russell of Google wants it at least
   [asynchronous](https://lists.w3.org/Archives/Public/public-canvas-api/2016AprJun/0004.html) [R]. The answer is then as
   late as the GPU is busy: about 90 ms in the worst case above.
5. **It doesn't work without a GPU**, so the fallback would need another way anyway. [C]
6. **Edges are mixtures** of two objects, and ids can't be mixed. [C]

**In favor of ids:** they're right for any effect, also if nobody said where it moves things. Russell names that too: on
the GPU, things can be moved "without the CPU having any knowledge of that fact". And Hickson himself
[thought in 2012](https://lists.w3.org/Archives/Public/public-whatwg-archive/2012Jul/0015.html) that a bitmap is
"probably quicker" than paths, for a canvas.

**Weighed:** the second reason decides it. Firefox needs to know *where* in its page it was clicked, and an id doesn't
say. One could also draw the position as a color. But that's computed by the very function **from** in section 1, and it's simpler
to call it for one point. The third is weaker than it sounds: what changed could be repainted in both
pictures alike. The argument for ids disappears, because an effect that moves something can only do so through **from**.

### Geometry

Start with the point in the window. Walk through the scene from the top. At each group, turn the point back: the inverse
of the transform, or **from**. Clips and shapes are tested in their own coordinates. The result is a list of everything
that was hit, each with the point in its own coordinates.

- **Bent content:** Firefox's page was bent by two waves in the shader, and the same formula in Lua gave the place in the page.
  All four clicks landed on the button they were meant for. [T]
- **Time:** 0.010 ms for 1,000 turned boxes in one bent picture, 0.108 ms for 10,000, testing all of them. [T] No index
  is needed.
- **Moving content:** the display keeps the scenes of the last frames and when each was shown. An event is
  tested against the frame that was visible at the event's time, as movement is a function of time. So one hits what one
  saw, not what has moved there since.
- **While a button is held**, the target stays the same, and only the coordinates go on being turned back.
- **The other direction** is needed as well: where on the screen is the caret, for the input method, a popup or a screen
  reader? An effect only gives **from**, so this is searched for: a coarse grid, then finer. If a point is shown several
  times, as in a kaleidoscope, the one nearest to the pointer counts. My trial searched every second pixel in both directions, which was enough to
  find a button, and is too slow for real use.

**What geometry can't do:** see that an effect made something invisible, for instance by painting it over. Then it can
still be clicked. That's the same in every toolkit [M]; the effect's author can say that it takes no input.

## 5. The three steps

Sizes are lines in checkouts of 2026-12-24, blank ones included [T]. "Estimated" is my guess for Lua.

### Step 1: a window on somebody else's desktop

| | Needed | Comparable | Estimated |
|---|---|---|---|
| GPU process | start, find the driver, pictures, shapes, glyphs, effects, restart | wgpu's part for Vulkan: 18,304 | 1,500–2,500 |
| translator to SPIR-V | the small language | naga's for all of WGSL: 19,678 | 1,000–1,500 |
| Wayland | exists: 1,567 in `window/`. New: dmabuf, explicit waiting, `wp_presentation` | GLFW: 4,916 | 300–500 |
| effects and tiles on the CPU | beside `raster.lua` | – | 500–800 |
| X11 | its protocol over the socket, DRI3 and Present for GPU pictures, XInput 2 | GLFW: 5,660 | 2,500–4,000 |
| Windows | window and input through callbacks. No musl problem, and drivers are made to be loaded | GLFW: 4,843; wgpu for DirectX 12: 11,167; HLSL: 12,102 | 3,000–5,000 |
| macOS | Objective-C's runtime from Lua, Metal, input on the first thread | GLFW: 3,884; wgpu for Metal: 10,549; MSL: 11,825 | 3,000–5,000 |

On Windows, Vulkan may do, so that no second translator is needed; on macOS there's only Metal, or a layer on top of it [M]. The
separate process is worth keeping on both, for crashes. Pictures cross processes there too (shared handles, IOSurface) [M].

The window should stay as it is for whoever uses it: `poll`, `ready`, `present`. Only `buffer()` changes, as there are
no pixels to hand out any more: a program gives a scene.

### Fingers, and popups

The same `window.window`, on Wayland. Checked against the text of `wl_touch` (wayland.xml of 1.26) and `xdg_popup`,
`xdg_positioner` (xdg-shell.xml of wayland-protocols 1.50), and against what GTK 4.18, Qt 6.8, wlroots 0.18, sway 1.10,
Mutter 48 and KWin 6.3 do in their source.

**A finger is an event like the pointer's**, with the finger's number: `touch_down`, `touch_move`, `touch_up`, `touch_cancel`. What
a gesture is, the window doesn't know. It only does what the protocol asks of every program:

- **What belongs together arrives together.** `frame` ends a group, and a program has to wait for it. So two fingers that move at once
  are in one `poll`. Weston 7 sent no `frame` after the last finger went (Qt works around it), so the last `touch_up`
  ends a group as well.
- **Cancel is for all fingers**, and means that nothing was meant: the compositor took it for a gesture of its own. The window says so for
  each finger it had told of, also when the touchscreen goes away while a finger is on it. A finger that came and was cancelled
  in one group is never told of.
- **A finger stays with the surface it came down on**, also when it leaves it. Its events carry the same `popup` until it goes.
- **They have a time**, unlike the pointer's: how fast a finger was can't be told from when `poll` returned, as several groups can come at once.
- **Only for who asks for it** (`touch = true` on opening). Sway makes a pointer out of the finger for programs that don't take touch
  (`handle_touch_down` in `seatop_default.c`). If the window always took it, a program that only knows the
  pointer would no longer work with a finger there.

The size and angle of a finger (`shape`, `orientation`) aren't handed on. GTK and Qt drop them too.

**A popup is a surface with the window's `w`, `h`, `scale`, `ready`, `buffer` and `present`.** `window:open_popup(place)` opens one,
`popup:open_popup(place)` one in it. Its events come out of the window's `poll`, with the field `popup`, as there is one connection and
one wait. The rest follows from the protocol:

- **The compositor decides where it is**, as only it knows the screen. A program says the rectangle it belongs to, which corners
  meet, and what may be done if there's no room: go to the other side, slide, become smaller. What came out arrives as
  `resize`, before which nothing can be drawn. GTK waits for that answer inside of its call; here nobody waits.
- **The rectangle has to lie inside the parent, and not be empty**, else the connection ends. GTK cuts it, and so does the
  window, against the size the compositor last saw. What lies outside altogether becomes the nearest pixel inside.
- **With `grab`, a press on another program closes it.** Presses on the program's own window still arrive there, and it
  decides itself. That's what `on_outside_press` in `ui.md` needs. Mutter gives the grab only for the latest press of a button or finger, or for the
  latest event of a key; so that's what the window names. Refused, the popup is closed at once, by the same event.
- **Closed from outside, it's gone when the event `popup_closed` arrives**, with all popups in it, the innermost first. `popup:close()` also
  closes those in it. Closing the outer one first would end the connection in Mutter and wlroots.
- **The keyboard belongs to the window and its popups together.** On a grab Mutter moves it to the popup, and wlroots leaves
  it where it is. If the window told of this, a program would think that it lost the focus, and close the menu. So `focus` only
  comes when none of them has it. Keys carry no `popup`; the program knows where its focus is.
- **An input method places its list by the surface that has the keyboard.** So the caret's rectangle says in which popup it
  is, and the window converts it.
- **Moving it** (`popup:move(place)`) needs version 3 of `xdg_wm_base`. Before that, GTK closes it and opens it again; here the program is told
  that it can't, as a second grab may be refused. If only the place changes, the window commits by itself, else it would
  never take effect.

**Tried** in a hidden sway 1.12 at scales 1 and 1.5, with a pointer and a keyboard made by a program: a menu that goes up as
there's no room below, one in it, moving it, one higher than the screen, presses beside it, 200 opened and closed. [T] When a popup opens or closes
under a pointer that lies still, sway tells of no movement until it moves. **No finger was tried**, as no hidden
compositor here sends touch; the tests make up the messages. Nor was Mutter or KWin tried, only read.

**With `margin` or `translucent` it lets through what is behind**, for round corners and shadows (section 1, "What the window
draws today").

**What it can't do:** X11, Windows and macOS each have ways of their own.

### Part of the window

**Where a compositor draws a window's popups above all windows, what is beside a window is a part of it instead** (a `wl_subsurface`),
so that it is behind whatever the window is behind. The popup is the same object for whoever opened it (`wayland/popup.lua`, `attach`).

- **Which compositor, says its adapter:** `popups_over_windows` in `wayland/window_positions.lua`'s `Desktop`. Sway has it: all popups of
  toplevels are in one layer above every window (1.12, `handle_new_popup` in `sway/desktop/xdg_shell.c`), and hovering a floating
  window gives it the keyboard without raising it. Hyprland draws a floating window with its popups (0.57.2, `renderWorkspaceWindows`),
  and gives the pointer outside of a window only to its popups, so it keeps popups. KWin and GNOME keep popups; neither was tried here.
- **Only a floating window that draws its own frame.** Sway cuts the parts of a tiled window, and of one that it frames, off at the
  window's edge (`view_center_and_clip_surface` in `sway/tree/view.c`), so those keep popups, which are over a floating window that
  lies on them. Nothing that reaches beyond a tiled window stacks with it on sway.
- **Only without a grab and without a margin:** menus stay popups, as only a popup can have a grab.
- **The window fits them to the screen**, as no compositor does that for parts of a window: it asks the desktop where the window is
  (`around` of the placer), and applies the place's flips and slides itself, to the room that panels leave. It asks when the window is
  shown, after the events that a move causes and several times after each, and once a second as long as there is one.
  Whether the window floats is the desktop's answer, too; until the first one, and after a change, what is open is closed and comes again
  in the other kind.
- **The window says its extent** (`xdg_surface.set_window_geometry`), else sway takes the parts for the window and resizes it to them.
- **`desktop.controls_beside_windows`** overrides the adapter: `popups` everywhere, or `part_of_window` wherever a desktop says where
  windows are (untried anywhere but sway).

**Tried** in a hidden sway 1.12 and Hyprland 0.57.2 (program.md, "Controls next to the thing").

### Across several monitors

**If a window lies on several monitors, its bars go across the border as it does,** and stop only where no monitor that it lies on continues.

- **Compositors can't do this.** xdg-shell leaves it to them what a popup is fitted to, and each takes one monitor: Hyprland 0.57.2 the one with the window's top left corner, without
  what panels reserve and 4 pixels less on each side (`CPopup::reposition`, `CXDGPositionerRules::getPosition`), sway 1.12 the one of the window's workspace
  (`popup_unconstrain`), KWin 6.3 the one that the window belongs to, Mutter 48 the one of the anchor rectangle. But they only move what may be moved: without `constraint_adjustment`, a
  popup is where its positioner says, also on another monitor.
- **So the window fits its popups itself** (`fitted_to_monitors` in `wayland/popup.lua`): it asks the desktop where it is, and sends a position without
  adjustments. On a single monitor it only does so for what can span monitors; the compositor fits the rest, as it knows best where the window is at the moment. Parts of the window (above) follow the same rules.
- **Bars, and the marking menu,** may lie across monitors (`can_span_monitors`). Bars belong along the window; the marking menu's entries are in directions from the
  pointer, so it has to stay there. They go where all of them can be seen: at a step between monitors of different heights, a row that crosses it keeps to the
  lower edge, and at a gap, a row goes on beyond it, as each control is a popup of its own. A row is pulled in as a whole at an outer edge.
- **Tips, menus, panels and previews** stay on one monitor, that of their anchor: the button, the pointer or the caret. They are read as a whole, and nothing is lost by moving them a little.
- **Bars can be as wide as these monitors together** (`get_available_popup_size`), as a row of buttons is as wide as its window.
- **Which monitors:** sway, KWin and Mutter tell a surface of all that it's on, so the window only asks for its position if there are several. Hyprland tells it only of the one it
  belongs to, and places popups again neither when a window moves nor when its animation ends, so there it always asks. While the window moves, or may, it asks every 120 ms; otherwise once a second as long as a popup is open.
- **A control returns when there is space for it** (`predict_line` in `ui/adjacent_controls.lua`): at an edge, one that would cover others starts a new line or goes to the other side of the row between it and the
  window. That is decided again from where it would be now (`predict_position`), not kept from before. Where only the desktop can tell (one that doesn't report positions, and KDE and GNOME with the window on
  one monitor), it's only tried again when the row in between moves, so there a control can stay in the other line until the controls are hidden.
- **A window that is only near a border** isn't on the other monitor, so its bars stay on its own.
- **Not possible** where the desktop doesn't report the positions of windows (GNOME without the extension, other compositors): there, one monitor counts as before. Tiled windows
  don't lie across monitors. On Windows, popups are fitted to one monitor.
- **The scale** of a popup is what the compositor says for it; the other monitor shows it enlarged or reduced, as with the window.

**Tried** in a hidden sway 1.12, as itself and with a stand-in for Hyprland's sockets: monitors side by side, above each other, three in a row, with a step, a gap and different scales,
and a window that is moved across a border. What Hyprland, KWin and Mutter do is only known from their source.

### Pinned to the screen

What can be shown in a window can lie at an edge of the screen instead, above or behind the windows. **Where it is belongs to the spot**: it is data
(`lua/window/window_role.lua`), handed to `windows:open(options, where)` and `opened.put(where)`, and what is drawn is never told. So there are no kinds of windows for bars, widgets or
launchers. A place is either ordinary or pinned, and pinned is six things that don't depend on each other: how high it lies, at which edges, how far from them, how large, whether it keeps room
free, and whether it gets the keyboard; and, if somebody wants a certain one, the screen. A bar lies at `left`, `top` and `right` and keeps free as much as it's thick; a launcher lies at
no edge, above all, with all of the keyboard; a wallpaper lies at all four, behind all.

- **Moving it while it runs keeps everything.** The window stays the same object, with its connection, devices and what the UI keeps. On Wayland a surface can't change what it is, so it gets a new
  one inside. That one looks like a new window to the compositor: popups are closed, and the keyboard comes back when the compositor gives it.
- **A screen that goes takes what was pinned to it along.** If a certain one was asked for, the window waits, without being shown, and comes back with it. Else it goes to another. If the screen is still there, somebody closed it,
  and that is told as with any window.
- **What a desktop can't do is said before**, by `windows:find_window_role_error(window_role)`, and `open_window` and `set_window_role` fail with the same sentence.
- **Why no free coordinates:** a Wayland program isn't told where it is, and with several screens they'd be wrong as soon as one changes. An edge and a distance from it hold everywhere.

| | Wayland with layer-shell | GNOME, with our extension | Windows | macOS |
|---|---|---|---|---|
| above, behind | four layers | the same four | topmost and bottom, so two instead of four. The program can only order its own windows within them | a level for each window [M] |
| keeps room free | exclusive zone | yes, beside GNOME's own panel | AppBar: one edge, all of its length, one after another inwards. The program has to ask again each time others change | nothing: only the Dock and the menu bar do [M] |
| on all workspaces | yes | yes | no documented way for a window that has a place in the taskbar [M] | collection behavior [M] |
| keyboard never | yes | yes | a window that doesn't activate | a panel that doesn't activate [M] |
| keyboard when clicked | since version 4 | yes | as any window | as any window [M] |
| all of the keyboard | yes | yes, taken back after a click elsewhere | no: it can be given the focus once, and loses it with a click elsewhere | the same [M] |

The column for Windows is built (docs/windows.md); in Wine, `above all`, `keeps free` and `never` were seen.

**Where it pinches:** `keeps free` can't be had on macOS, and `all` for the keyboard means less on both: there, `find_window_role_error` has to say so. Nothing in the data is a word of one system. An icon in the menu bar or tray
(NSStatusItem, StatusNotifierItem) isn't a place for a window but something that the desktop draws, so it isn't in here.

**In a page** it would be a place in the page: `position: fixed` with the same edges, gaps and level, and an element for the room that is kept free, as a padding of what is ordinary. `screen` and
`behind all` have no meaning there, and `all` for the keyboard is a dialog that makes the rest inert. It isn't built.

**The lock screen** (ext-session-lock) needs a surface for each screen that is neither a window nor pinned. A window can now give up one surface for another, so nothing here is in its way; it would be a third thing
beside ordinary and pinned.

**Tried** in a hidden sway 1.12: a bar over the whole top and a window at the right, both keeping room free; from there to a corner above all; the scale to 1.5, another size; a second screen that comes and goes; a popup from a pinned window; and back to
an ordinary window, with the text still scrolled to where it was. No keyboard was there, so what the compositor does with it wasn't tried.

### On GNOME

GNOME has no layer-shell. Two ways were tried in a GNOME 51.1 in a VM:

- **As a panel over X11**, through XWayland. Nothing has to be installed, it keeps room free, and a click doesn't take the focus. But at a scale of 125 % everything is drawn at 200 % and shrunk, so it's blurred; the
  X screen changes its size with each scale; and it needs a whole X11 client, 2,500–4,000 lines estimated. That's half good, so it isn't built. It would serve X11 desktops at the same time.
- **An extension of ours**, `data/gnome/pinning@pdog`. This is what is built. A window says where it wants to be in its tag (`xdg_toplevel_tag_v1`, in GNOME since 49), and the extension puts it there. It reads tags that begin with "pinned " and
  touches no other window. Sandboxed programs are left out. That it runs is seen by its name on the session's bus, `pdog.Pinning`; without it `find_window_role_error` says which extension is missing.

**How a person gets it:** copy the folder to `~/.local/share/gnome-shell/extensions/`, log out and in, as GNOME only looks for new ones at the start, and `gnome-extensions enable pinning@pdog`. Were it on extensions.gnome.org, GNOME would
install it after one question, without a new login. It isn't published there.

**With a new version of GNOME** it's turned off until that number is in its `metadata.json`; 49 to 53 are in there, 52 and 53 unseen. One thing in it isn't meant for extensions: the list of what else keeps room free
(`Main.layoutManager._trackedActors`). Without that it only knows GNOME's own panel. While the screen is locked, GNOME turns extensions off [M]; the windows are pinned again after that. Not tried.

**Positions after a restart** also need the extension. Without it, windows reopen with their size, in the middle of the screen, and the saved positions are kept for when it's there. Tried headless in GNOME 48.2 and 50.6: position, size
and workspace come back, the visible workspace stays, and on a smaller screen every window is inside of it. Mutter chooses a place when it first shows a window, so the extension moves the window then once more. Until then, as on another
workspace, it tells the program the place where the window will be, or quitting would save the wrong one. Not tried: several screens.

**Windows that draw their own title bar**, as they must there, can be moved, snapped (at the edges of the screen and by Super and an arrow), resized at their edges, maximized by a double click, closed, and have GNOME's menu at the right button. All of it is in
`Window` (`lua/window/window.lua`) without a word of Wayland.

### Keys from anywhere

`lua/keys/global_shortcuts.lua` is the interface: a program binds all its shortcuts at once, and is told about the assigned keys and each press. `lua/keys/portal_global_shortcuts.lua` implements it with the portal GlobalShortcuts. GNOME asks once, with our wish filled in, and the person can take another key,
then or later in the settings. It wants a file `pdog.desktop` among the applications, else it refuses. Tried: asked, agreed, pressed, and pressed again after a new start, without a question.

| | |
|---|---|
| GNOME, Hyprland, KDE [M] | the portal. In Hyprland the person writes the key into its configuration [M] |
| Sway and others without it | a line in the desktop's own configuration that starts `bin/pdog` again: that reaches the one that runs, and calls up finding |
| Windows | RegisterHotKey: no question, and it fails if somebody has the key |
| macOS | RegisterEventHotKey [M] |

**Nothing calls it yet**: `lua/pdog/start.lua` has to follow it and call `program.find()`.

### The entry in the applications menu

Without a file `pdog.desktop` among the applications, a desktop knows neither the name nor the icon of the windows, and the portal gives no keys.

- **The Nix package** has it (`package.nix`).
- **From a checkout** the person adds it by an action in the search window, “Add Pandora's Glass to the applications menu”, and takes it away by “Remove …” (`lua/applications/own_entry.lua`). It is one file, `~/.local/share/applications/pdog.desktop`; the
  icon stays in the checkout. The app never writes it unasked, and never touches one that it didn't write itself.
- **A checkout that was moved:** `TryExec` names the program, so desktops leave out an entry whose program is gone. Once the app is started from the new place, it writes the entry anew. An entry whose program and icon are still there isn't changed, also when another checkout is started.
- **Not from the Nix store by itself** (`nix run`): the action isn't offered there, as what is in the store is gone some day.
- A path with “=”, “%” or a control character can't be in such an entry: GLib looks for the file before it turns “%%” into “%”. The action says so.

Tried in a private session: added, moved to a folder with spaces, `$` and `%` in its name, started from there, removed; the file passes `desktop-file-validate`. GIO 2.84 and 2.90 start entries whose paths have spaces, quotes, `$` and backslashes, and leave out one whose
program is gone. Not tried: GNOME's and KDE's own menus.

### The tray icon

`lua/tray/tray.lua` is the interface. `lua/tray/status_notifier.lua` is the impl for Linux (StatusNotifierItem, with its menu as com.canonical.dbusmenu), `lua/windows/notification_icon.lua` the one for Windows, which isn't connected yet ([windows.md](windows.md), "What is still to come"). A press opens the search window; the menu has what needs no window (`tray` in
`pdog/default_configuration.lua`). All of it is in the search window too, as GNOME shows no tray without an extension. The setting `desktop.tray_icon`, or “Hide tray icon”, turns it off. It doesn't keep the app running: that is `keep_running_without_windows`.

It is the app's icon of clear glass, with darker edges only here, the same on every bar. The user chose it: "nah the transparent stuff for the tray plz", and of the variants with darker edges, "third it is". Its pixels, at 16, 22, 24, 32 and 48, come from `data/built_from_source/tray.ico`, which `lua/windows/packaged/icon.lua` draws and `lua/pdog/icon_file.lua` reads. If that can't be read, there is no tray icon, and the log says why.

### What isn't seamless on GNOME, the worst first

1. **It stays light when the desktop is dark.** Nothing reads the setting (the portal Settings, `color-scheme`), nor the one for contrast or for larger text.
2. **Pinning needs the extension**, and that a new login.
3. **Run from a checkout, there's no `pdog.desktop`** until the person chooses “Add Pandora's Glass to the applications menu”, so no icon and no name in the overview, and no key from anywhere.
4. **Text can't be dragged** out of a text field or into one. That's so on every desktop. Files dragged in from GNOME's file manager arrive. Dragging out wasn't tried there.
5. **No shadow and no round corners**, so a light window on a light one has no edge. The shadow would have to be a part of our own picture that isn't counted as the window.
6. **Resizing begins 6 pixels inside the window**, not outside of it, which takes these from what lies there. A shadow would solve that, too.
7. **No buttons to minimize and to maximize.** GNOME has none by default either, but some turn them on. A double click always maximizes, whatever was set for it.

Good without a change: the clipboard both ways, Japanese by IBus with its list at the caret, a scale of 125 % and changing it while a window is open. Not tried: several screens, GNOME 49, other input methods, a touch screen.

### Step 2: other programs' windows inside

What Firefox needs was measured before; that list held up, with one addition: **without version 4 of
`zwp_linux_dmabuf_v1`, Firefox drew on the CPU**. With version 3 it bound the interface and didn't use it. [T]

The trial's server has 84 very dense lines, and answers just enough for Firefox to show a page and take clicks.

| Firefox inside our window, small GPU, 60 frames a second [T] | |
|---|---|
| frames drawn | 57 per second |
| layout of the pictures | compressed, in 2 parts, taken over as they are |
| from Firefox's "here's a picture" to shown, drawing at once | 31.2 ms (99%: 31.5) |
| the same, drawing late | 19.6 ms (99%: 20.9) |

Some of that is waiting that happens without us as well; I didn't measure Firefox alone. When we're the desktop, the wait for a desktop above us goes away.

| Needed | How |
|---|---|
| windows, popups, subsurfaces | each popup is a thing in the scene of its own, placed by the forward direction of section 4. So it can leave its window's bend, or follow it |
| keyboard, pointer, touch | through section 4. The keymap is passed on |
| input methods | `text-input-v3` towards the program; our own `text_input.lua` or IBus on the other side, with the caret's place translated |
| clipboard | passed on, the data through pipes as in `data_exchange.lua`. Reading needs the focus |
| drag and drop | the display carries it, asks section 4 what's below, and passes it to the real desktop at the edge of our window |
| scale | `fractional-scale` and `viewporter`: a program is told the size at which it's really shown |
| accessibility | Firefox gives its tree over D-Bus with places relative to its window. I'd give each program a bus of its own, and present its tree as a part of ours, with places translated. **Not tried, and the least certain part** |
| X11 programs | [xwayland-satellite](https://github.com/Supreeeme/xwayland-satellite) as a separate program, as emskin and niri do |

Comparable: [emskin](https://github.com/bommbo/emskin), which does this for Emacs: 26,619 lines, on top of Smithay
(112,948). wlroots' protocols: 43,620. Sommelier, by the earlier report: 23,000. **Estimated: 3,000–5,000.** The earlier guess was
2,000–4,000; explicit waiting and accessibility weren't in it.

**This is where the display becomes a process of its own**, if not before. Until then, a program that computes for 100 ms
stops its own window; from here on it would stop Firefox too.

### Step 3: the desktop itself

| | Needed | Comparable | Estimated |
|---|---|---|---|
| screens | the kernel's KMS, by `ioctl`. **No driver library is needed for this**, so the display does it itself, from checked Lua, with the GPU process's pictures | wlroots 5,128; niri's backends 4,703 | 2,000–3,000 |
| input devices | reading them is easy. Touchpads aren't: palms, taps, acceleration, quirks of each device | libinput 61,109, and 1,554 to use it | 500 with libinput |
| session | who may open devices, switching to another session, sleep | seatd 6,237, or logind over D-Bus | 300–500 |
| lock screen | see below | swaylock 3,738 | 300 |
| several cards, screens plugged in and out | one GPU process per card; pictures go across in the plain layout | in the above | 500 |
| arranging windows | not part of this: a scene like any other, by whoever wants to | niri in all: 92,569; sway 53,718 with wlroots 106,821 | – |

- **libinput** can be taken from Alpine as an ordinary library with claims, as it doesn't need the machine's glibc [C].
- **The lock screen is a state of the display, not a program that covers the others.** While locked, it shows only the
  lock's scene and sends input nowhere else. If the lock's program crashes, it stays locked.
- **Checking the password** means PAM, whose modules are built for glibc, like drivers. The same way out fits: a small
  glibc process that gets a password and says yes or no. [C]
- **If the display crashes, the desktop is gone** and with it the connections of all programs. So it has to stay small. A
  crash of the GPU process or a program doesn't harm it.
- I tried nothing of step 3: it needs a screen of its own, or a kernel module for virtual ones, which needs root.

## 6. Who may do what with the screen

As everywhere in this project: whoever holds the object can do it, and nobody else. There's no list of permissions.

| Object | What it allows |
|---|---|
| `Place` | to show a scene in one area, and get the input that goes there. That's all an ordinary program has |
| `Above` | to show something outside of its own area or over others: a menu, a notification, an on-screen keyboard. Each says over what and how large |
| `Capture` | to get pictures of one thing: a window, an area, a screen. While it's in use, the display shows that, and the holder can't hide it |
| `Injector` | to send input to one thing: automation, remote control, on-screen keyboards |
| `Everywhere` | keys that work whatever has the focus, such as shortcuts of the desktop. Names single keys |
| `Lock` | to lock, and to unlock with a password that was accepted |

- **Wayland programs get the same.** Each is started with a socket of its own, so the display knows who asks and offers
  only the protocols that its objects stand for. A program without `Capture` doesn't even see that capturing exists.
  Wayland's own answer, [security-context](https://wayland.app/protocols/security-context-v1), works on the same idea
  for sandboxes [R]. Asking for a capture ends in a question that the display itself shows.
- **Being covered:** each press says whether the spot was covered by somebody else at that time, or changed just before. A program that asks "Pay?"
  can ignore such a press.
- **Effects over other programs** see their pixels, as glass has to. But they can't give anything back: no result ever
  leaves the GPU except to the screen. What's left is timing: a program might notice how long its own frames take
  beside such an effect. So the time an effect took is only told to the holder of an object for that.
- **What this can't promise in steps 1 and 2:** the desktop around us can see our window and send us any input. X11 lets every program do it.

## 7. Drawing on the graphics card

A design from 2026-12-26, for the user to look at before it's built. It replaces "The first usable step". What the user asked about, in their words: "what about zoom and pan", "what about rotating the entire
window", "also what about momentum :0", and "i prefer transparent background". There, everything changes in each frame, and the processor needs up to 1,700 ms for one at 4K (section 1, "What it costs").

### In short

- **Two painters take the same display lists.** Whoever makes a list or shows a window can't tell which one draws.
- **The card's painter draws only rectangles.** Boxes, borders, shadows and gradients are calculated by the card, for each pixel. Letters and other outlines are calculated by the Lua that the processor's painter uses
  too, and kept on the card as masks. So letters at rest have the very same masks.
- **What moves has one map that can be changed.** Moving, zooming and turning changes six numbers. No list is made or encoded again.
- **The driver stays in a process of its own.** If it crashes, the processor draws the next frame, and what somebody types was never there.

### What is wrong with the interface today

| Today | What it has in it | Instead |
|---|---|---|
| `list:replay(surface, …, glyphs)`; `draw/display_list.lua` loads `raster` and `glyphs` | the processor | a list is data. `draw/cpu_painter.lua` and `draw/gpu_painter.lua` draw it |
| `window:buffer()` gives pixels, `present(rects)` shows them; popups and `UI:draw(surface)` the same | the processor | `window:show(list, changed)` |
| `window:picture()`, and an icon's `draw(surface)` for dragging | pixels in our memory | a small picture of something is its list, in a group that makes it smaller |
| `list:image`: one of its pixels for one of the screen | the screen | a picture lies in a box. If that's exactly as large as the picture, its pixels stay as they are |
| a group copies all entries of the list in it | work that grows with all there is | a list that was shown or is in a group can't be changed any more, so a group only refers to it |
| a group that is only moved isn't fitted to whole pixels, so `ui/offset_drawing.lua` writes the entire list anew | the same | a group can have an origin (`translation_x`, `translation_y`) that keeps the fitting |

**What moves** is a group with a `movable`:

```lua
local movable = movable_groups.new()            -- draw/movable_group.lua
outer:group(inner, { movable = movable })
movable:set_affine(affine, true)                -- six numbers, and whether it goes on moving
```

It's data as well: a name in the list and six numbers beside it, so a page could do the same with a CSS transform. Which map there is at which time, also for momentum, is up to the UI (`ui.md`, section 8).
Pointing at something goes through the inverse of the map (section 4).

**While it moves, nothing in it is fitted to whole pixels**, with either painter. Otherwise lines and letters would jump back and forth. At rest they're drawn as today.

### Only what is seen, only what changed

- **A long list** gets a tree of boxes over its entries (an R-tree) when it's first drawn. Finding what is seen then grows with what is found, and only with the logarithm of all there is, unless
  many entries overlap. Both painters use it. Today each entry is looked at, for each rectangle that changed.
- **While something moves,** more than what is seen is looked up, half as much again on each side, and it's looked up again only when one leaves that or has zoomed by two. In between, a frame costs our process the same, however much
  is in the list. The card still draws all that is seen.
- **Each list is written down for the card once,** in its own coordinates, for all windows and scales. If one changes, the others stay there.
- **If only a part changed,** only its rectangles are drawn, as today. Each picture of a window remembers what it still lacks.
- **If nothing changes, there's no frame,** no timer and no question to the card. A frame is drawn when the desktop asks for one and there's something new. Where the desktop doesn't ask for hidden windows, they aren't drawn.

What `ui/element_tree.lua` does for each frame isn't covered by this: it walks through all elements on the screen. A `movable` lets it skip that while something moves.

### Shapes and letters

| | How the card draws it |
|---|---|
| boxes with corners, borders, holes | from a formula in the box's own coordinates, so they're sharp at any size and angle, also while moving |
| shadows | the Gaussian over a box; along round corners as a sum of a few steps |
| gradients | with the table of colors that `paint.lua` makes |
| pictures | on the card once, read as `paint.lua` reads them: between four pixels, or the mean of what a pixel stands for. Large ones come in tiles of several sizes (`media.md`), and which are needed is only decided when they're drawn, so zooming needs no new list |
| **letters** | the masks of `text/glyphs.lua`, together in large pictures. The card finds which quarter of a pixel a letter falls on, so a text is written down only once |
| other outlines, strokes | masks from `draw/shape_coverage.lua` and `raster.lua`, only along the edge. What is wholly covered is a rectangle |
| emoji | pictures, as today |
| a film | each picture is copied to the card, which scales and turns it. Colors are still converted by the media process |
| a group that is cut or let through | as `raster.lua` does it: what was there is kept, the group is drawn, and what was there comes back. For a cut only at the corners |
| a group that is blended | on a picture of its own, and then put together |

**Letters that are being zoomed or turned** are the masks that are there, scaled by the card. They get soft, and sharp again at rest. New masks are also made on the way, when the size has doubled or halved.
One mask takes 30 to 260 µs in Lua up to 128 pixels high, and up to 740 at 300; that depends little on the size. [T] So 100 different ones take 3 to 26 ms, and a page of Japanese with 800 about 140. That's too long for each
frame, and short enough at rest. It should be spread over several frames, with the soft ones staying until all are there. That isn't built: the first frame at rest takes that long. Turned text at rest is made anew each time.

**What others do, and why this way:**

| | What it does | Compared with this |
|---|---|---|
| [Vello](https://github.com/linebender/vello/blob/main/ARCHITECTURE.md) | the original does nearly everything in compute shaders. Its authors call that one experimental. The one that is to become the main one prepares outlines on the processor and draws them as strips, without compute shaders [R] | **nearly what is proposed here.** `shape_coverage.lua` already gives rows with a solid middle |
| [Pathfinder](https://github.com/servo/pathfinder) | tiles, with or without compute shaders [R] | the same idea. It says of itself that it's incomplete |
| [Skia's Graphite](https://blog.chromium.org/2025/07/introducing-skia-graphite-chromes.html) | several samples for each pixel, "often limited to 4"; where that is too slow or takes too much memory, masks from the processor [R] | coarser edges, and another picture than the processor's |
| [Slug](https://github.com/EricLengyel/Slug) | letters from their curves, for each pixel [R] | letters would stay sharp while they're zoomed. But it "ignores font hinting", so at rest the masks are needed anyway. **It can be added later without changing anything else.** The patent (US 10,373,352) isn't in the way: its author writes that it "has been dedicated to the public domain". Google Patents still shows it as active |
| distance fields | one mask for many sizes | another picture: corners get rounder [M]. Skia uses them only from 18 pixels on, in three sizes ([source](https://skia.googlesource.com/skia/+/refs/heads/main/src/text/gpu/SubRunControl.cpp)) [R]. Below that, masks are still needed |
| our own trial, one compute shader for all | equal to `raster.lua` to 1 of 255, and fast: 1.67 ms for 1,000 round rectangles at 1080p on the small GPU [T] | our process has to sort everything into tiles again for each frame in which something moves. And with the card's own blending, lavapipe differed from the two GPUs by at most 2 of 255 [T], which nobody sees |

### Who does what

- **Our process** has the lists, fonts and masks, and all that is needed to start over. It decides what is drawn.
- **The card's process** (`lua/gpu/`, on the second LuaJIT, for glibc) has the driver. There's one for all windows. It gets records, pictures and masks through shared memory, and an order: this picture, these
  rectangles, these draws. It never hears of keys or texts. On Linux it's locked by `lua/library_process/sandbox.lua`, as those of libraries are, but may use the card.
- **Which card:** the one that the compositor names, so that no second one wakes up. A driver that only calculates on the processor is for tests; ours takes its place.
- **At the start** the processor draws, so nobody waits for a driver (17 to 72 ms [T]). The card takes over when it's ready.
- **Which painter draws a window at rest** is open: a blinking caret may take less power on the processor. That is measured, and the rule lies in one place.
- **Shaders:** a few, fixed, in GLSL. A tool turns them into SPIR-V, which lies in the repository like the binaries. The small language for effects (section 1) isn't needed for this, and nothing here is in its way.
- **Transparent:** the pictures have an alpha. Where a window is opaque it says so, and the desktop can save the work behind it.
- **Screens of different scale:** the records don't know any scale. Only masks are made for a size.

**Turning in the window and turning the window** both take one map. In the window it's a group with a `movable`. For the window itself, that group is all there is, in a window without a frame, transparent, and large enough for the
corners. The desktop still takes it for an upright rectangle when it arranges or resizes windows, and popups are upright. A press beside it can go to what lies below, but the area for that is made of rectangles, so slanted edges become steps.

### What it needs

**From the driver:** Vulkan 1.1 with `VK_EXT_external_memory_dma_buf`, `VK_EXT_image_drm_format_modifier` and `VK_EXT_queue_family_foreign`. No compute shaders and no Vulkan 1.3. In Mesa's
[list](https://gitlab.freedesktop.org/mesa/mesa/-/blob/main/docs/features.txt), the drivers for AMD, Intel (the one for old cards too), NVIDIA (the open one), Mali, Adreno and the Raspberry Pi have all three, and so does lavapipe [R]; single old
cards may lack one. NVIDIA's own hasn't been tried. If anything is missing, the processor draws.

**From the compositor:** `zwp_linux_dmabuf_v1`, version 4. When a picture is free again is said by `wp_linux_drm_syncobj_v1`, or where that's missing by `wl_buffer.release` and the kernel's fences in the picture. NVIDIA's own driver
needs the former (section 2). `wp_presentation` says when a frame was seen, for movements and for drawing late (section 3).

**A picture is handed over once it's finished,** and not with a promise that it will be. That may cost the time of drawing, one or two ms, and the compositor never waits for something of ours that doesn't come.

### When something breaks

What is typed lives in our process, with its undo and its saving. No key waits for the card: its answers arrive like other events.

| | What one sees | What happens |
|---|---|---|
| the driver crashes, or its process is ended | the last frame stays, and the next one comes from the processor. Typing goes on | it's started again in the background. After the third time within a minute, the processor stays |
| the card is lost (`VK_ERROR_DEVICE_LOST`), as after a reset | the same | Vulkan asks for a new device then; here it's a new process |
| a frame isn't finished within a second | a pause of a second, then the same | the process is ended |
| all of the card hangs | everything stands still, other programs too, until the kernel has reset it | our process goes on and saves. A program can't do more |
| the card is unplugged, or the driver was updated | as with a crash | drivers are looked for again |
| **the compositor ends or is restarted** | the windows go, and come back with it | our process keeps running, reconnects, and opens its windows again with the same contents (`lua/wayland/reconnecting_window.lua`). Popups are closed. Qt does this too, since [6.6](https://planet.kde.org/david-edmundson-2023-09-11-qtwayland-6-6-brings-robustness-through-compositor-handoffs) [R]. They're only in their old places if the compositor remembers them (`xdg_session_manager_v1`) |
| a mistake in our shader or records | something wrong in the picture | reading beyond a buffer does no harm with `robustBufferAccess` |

**What stays possible:** any program that uses the card can make the whole desktop stop, through a mistake in the driver. To make that less likely, no loop in a shader is without a fixed end, and large work goes in pieces.

### Calling Vulkan

`lua/gpu/from_khronos/write_bindings.lua` makes the functions from what Khronos publishes for programs to read (`vk.xml`), and not from the header as for other libraries (`c.md`). There, the length of each array, what may be left out, and what ends
an object are written down already, for all of Vulkan in one form. For other libraries, that's what the claims are for, and they're written by hand. `lua/gpu/from_khronos/allowed_calls.lua` names the few calls, members and values that can be used
at all.

**Vulkan checks nothing itself.** For the calls used here there are 3,282 rules, each with an id. `data/vulkan/held` says for each what holds it, and `lua/gpu/from_khronos/rules.lua` stops if one is missing there, as after an update:

| Rules | What holds them |
|---|---|
| 2,109 | they're about what can't be said here, such as extensions, or about what is always the same |
| 592 | the bindings: types, lengths, values, two cards mixed up, something ended while the card still uses it |
| 310 | the calls that open a card. They're the same each time, and Khronos' validation layers look at them |
| 171 | calls that `lua/gpu/vulkan_device.lua` makes in one way in one place, whatever is drawn |
| 81 | numbers that `vulkan_loader.lua` compares before the call |
| 17 | worked out from what is read and written: what waits for what, and how a picture lies in memory meanwhile |
| 2 | read off the compiled shader: every run of it has to end. `lua/gpu/shader_termination.lua` only takes loops that count up to a number written into them, and refuses the shader otherwise |

`lua/gpu/vulkan_device.lua` is the only file that calls Vulkan. Above it, one can only say what is drawn from what into what, so the 17 can't be broken from there. They could be by a mistake in `vulkan_loader.lua` itself: that waiting is complete has no
single id, and only the layers see it. They run along during development, with synchronization, and once with the checks that run on the card. On the first try they found one such mistake.

What no rule is about: how long drawing takes, and mistakes in the driver.

### What is built

**Windows and popups can be drawn by a graphics card.** It has only run on the built-in graphics of a Ryzen 9 9900X (Mesa's RADV) and on software drivers. The processor draws until the card's process is ready, and
takes over again when that ends. Then it's started again after 1 s, and after four times as long each time, up to five times. A process that worked for ten minutes starts this count anew.

Measured with `tests/looks/card.lua` at 04d9584b, which is no longer kept, as the development shell has no driver for it: of the 63 cases of `lua/pdog_tests/looks`, 62 differ by at most 3 of 255 from the processor's, and one (cut to an ellipse) by 4, in 10 pixels. Pictures in steps, in four ways and at seven sizes and angles, differ by 1, but for nearest when it's turned: there, up to 11 of 97,200 pixels take the neighbor.

A page of text of 720x640 that turns and zooms, with a driver that calculates on two threads of the processor [T]:

| | with the processor | with the card's painter |
|---|---|---|
| our process, for each frame | 24.9 ms | 0.5 ms |
| from frame to frame | 26 ms | 16.4 ms |
| the first frame at rest | 25 ms | 0.3 ms, then about 40 steps of mostly 1 to 4 ms until the sharp picture replaces the one shown while moving |

A picture of 1500x1100 that is zoomed takes our process 20.5 ms a frame with the processor and 0.4 with the card's painter.

| File | |
|---|---|
| `lua/draw/display_list.lua` | walks through a list, for both painters: what is seen, what is fitted to whole pixels, which mask a letter gets |
| `lua/draw/painter.lua` | what a painter has to do; `cpu_painter.lua` and `gpu_painter.lua` do it |
| `lua/draw/resampled_image.lua` | which pixels of which tiles make those of the screen, for both; and calculates them for the processor |
| `lua/linux/gpu_process.lua` | our side of the card's process: starts it, sends orders, notices when it's gone |
| `lua/gpu/gpu_process_start.lua` | that process |
| `lua/wayland/buffer_pool.lua` | who draws a window's picture, and hands it to the compositor |
| `lua/wayland/dmabuf.lua` | passes buffers that lie on the card to the compositor (`zwp_linux_dmabuf_v1`) |
| `lua/wayland/reconnecting_window.lua` | reconnects a window after a compositor restart |
| `lua/gpu/interface.lua` | what a record consists of. The shaders get it from there, and `lua/gpu/spirv.lua` compares the compiled ones with it |
| `lua/gpu/command_protocol.lua` | what our process tells that of the card, as bytes |
| `lua/gpu/vulkan_device.lua` | calls Vulkan |

**Which card draws** is `graphics_card` in the [settings](settings.md), and applies at once:

| | |
|---|---|
| `"none"` | the processor draws |
| `"auto"` | the default: the card that the compositor uses, which it names with `zwp_linux_dmabuf_v1`, version 4. Otherwise the first one with a connected screen |
| `"1002:13c0"` | the card with this PCI ID |

- **No other card is ever used instead.** If the chosen one is missing or fails, the window says so and the processor draws. If nobody has chosen one and there is none that can be used, the processor draws and only the log says so. If one has drawn and then fails for good, the window always says so.
- **Models** are drawn by the same card in a process of their own. If it can't be used, a Vulkan driver that calculates on the processor draws them (`lua/linux/model_support.lua`).
- **On Windows** the processor always draws, whatever the setting says.
- **The start doesn't wait for a card.** The card's process for windows starts 1 s after the first picture was asked for (`first_start_delay_ms` in `lua/linux/gpu_process.lua`). A start takes 371 ms until the first picture is handed over, and 370 with `"none"` (medians of 11). If the card takes over during the start, the first picture is shown about 30 ms later, as everything is recorded anew for it. That now falls on the first picture that is drawn after the start.
- **Cards are listed from `/sys/class/drm`** (`lua/gpu/gpu_list.lua`), as drivers open every card they know to list them. The process of the card can only open the files of the chosen one in `/dev/dri`, and only loads Vulkan drivers that fit the kernel's.
- **`DRAWS_ON` in the environment** overrides the setting, with the same values. `DRAWS_ON=software` uses a Vulkan driver that calculates on the processor.

**How the pixels get there:** an order is written to a file in memory, which is used again for later ones, and read from there into memory that the card sees. A picture is copied twice in all, and a frame of a film five times: out of the decoder's own memory without the padding of its rows, into the memory shared with us, from there into ours, and these two. Pixels that are written again, such as those of a film, are noted in `draw/changed_pixels.lua`, so that the card gets them again.

Measured on the built-in graphics, in a private sway on the same card, 1920×1080, with 4 cores while other programs used the computer (2026-12):

| | graphics card | processor |
|---|---|---|
| scrolling a long text over a blurred backdrop: from the input until the compositor gets the first new picture, median and 90 %, read from the compositor's log, when pictures were still handed over before the card had finished them | 12 ms, 20 ms | 18 ms, 26 ms |
| a film of 3840×2160 at 60 per second on a 1920×1080 screen: pictures per second in its window | 60 | 60 |
| the same: processor time per second, of all processes, measured earlier | 1.15 s, 0.69 of them for decoding | 1.21 s, 1.04 of them for decoding |
| the same film on a 3840×2160 screen: pictures per second in its window, two runs of 10 s each | 60.0, 59.7 | 54.9, 54.0; 59 in an earlier trial, and why it differs isn't known |
| the same: processor time per second, of all processes | 1.3 to 1.4 s | 2.5 s |

### From the input to the picture

Measured on the same graphics and in the same private sway, at 60 refreshes per second. Single steps of the wheel come from a virtual pointer, 25 to 40 ms apart: 300 in a long text (1800×1000, transparent, without blur), and 200 with Ctrl over a JPEG of 11 megapixels in a tiled window. A copy of the program notes the time (`CLOCK_MONOTONIC`) at each of these points, in both processes; the compositor says when it has shown a picture (`wp_presentation`). Median and 90 %, in ms:

| Part | | scrolling | zooming |
|---|---|---|---|
| until our process has the input | the compositor passes it on | 0.1, 0.2 | 0.1, 0.2 |
| the input is handled | which action it is, and what that changes | 0.6, 1.0 | 0.1, 0.2 |
| what is shown is worked out | layout of the lines that come into view | 1.1, 1.5 | 0.1, 0.2 |
| until the picture is begun | zooming takes a second turn of the loop: in the first one nothing has changed yet | 0 | 0.5, 0.7 |
| the order is made | the display list, then its records | 0.9, 3.1 | 0.2, 0.4 |
| the order is written | | 0.1, 0.1 | 0.0, 0.1 |
| the card's process begins | it waits for the message | 0.02, 0.04 | 0.02, 0.04 |
| it makes the card's commands | | 0.5, 0.8 | 0.6, 1.6 |
| the card draws | the card's process waits for it, ours doesn't | 3.5, 3.9 | 4.6, 5.5 |
| its answer, and the picture is handed to the compositor | | 0.2, 0.2 | 0.1, 0.1 |
| **from the input to handing it over** | | **7.1, 12.5** | **6.2, 7.8** |
| the compositor shows it | waiting for a refresh, if one has just been | 0.2, 0.2 | 0.1, 11.6 |
| **from the wheel to the screen** | | **7.4, 13.4** | **7.2, 17.8** |

- **At rest** (80 steps, 250 to 500 ms apart), scrolling takes 8.3 and 8.9 ms from the wheel to the screen, and zooming 9.3 and 18.4.
- **If the processor draws,** scrolling takes 9.8 and 13.7 ms, of which 7.4 and 8.3 are for drawing, and zooming 19.7 and 30.5, of which 6.7 and 22 are for drawing.
- **At 144 refreshes per second** our parts take about the same time, and the compositor's 90 % for zooming is 1.5 ms instead of 11.6. So that part is waiting for the refresh, and the others aren't.
- **What this can't show:** a private sway has no screen. At rest it draws at once and calls that shown, without waiting for a refresh. On a real screen that wait is added.
- **What is over the median in scrolling:** about every ninth step, a further stretch of the text is prepared at once, which takes 5 to 9 ms. More than a quarter of that is choosing the font of each line number again. The rest is mostly Lua's collector: each allocation while it's at work has to pay for a part of it.
- **A floating window that changes its size with the picture** takes longer: 13.8 and 21.2 ms while zooming, and 24 of 200 pictures are replaced by the next one before they're shown. The controls beside it are closed and opened again at each step, with about 25 orders instead of one. These also push the picture out of the card's memory (`STAYS` in `draw/gpu_painter.lua`), so that all of its 41 MB are sent again.

**What keeps this short:**

- **LuaJIT keeps what it has compiled.** The program raises its limits to 8000 traces and 64 MB (`lua/pdog/start.lua`). With the defaults, scrolling fills them after about eleven steps; then everything is thrown away and compiled again, which takes a third of the time. It costs 15 to 22 MB of memory.
- **An order's memory is used again** for the one after the next (`Cards:finish`), so that it isn't garbage each time.
- **The actions of a thing are worked out once per press,** although a step of the wheel can be bound to several.
- **What an order needed in Vulkan ends with it,** instead of when the collector of the card's process finds it. Otherwise one order in about 80 has to wait until all of these are destroyed. What is still left to that collector, such as descriptor sets, which nothing in our binding ends, takes 4 to 6 ms once in about 65 orders.
- **An order that only lets go of pictures isn't given to the card,** so the next one doesn't wait for it.

**What makes scrolling fast on the card:**

- **The compositor gets a picture once the card has finished it.** The card's process waits for that and then answers, so our process goes on with other things meanwhile, and a card that hangs is noticed. Handing pictures over earlier, with a sync file for the kernel to let the compositor wait (`DMA_BUF_IOCTL_IMPORT_SYNC_FILE`), left an old picture on the screen now and then (backlog.md, "Smaller items and known gaps").
- **Most items have a small shader.** `plain.frag` is `item.frag` without gradients, pictures, blending, soft shadows and filters. `interface.lua` says which items are plain.
- **What a hole leaves out isn't drawn.** An item around a box is drawn as up to four parts. A hole that lies outside of what is drawn is left out: each control beside a window made one, and with it a layer as large as the window. With that, a frame over a blurred backdrop takes the built-in graphics 4.1 ms instead of 12.5; without a backdrop 2.9 instead of 3.5.

**Films are sent as the decoder returns them** (`draw/video_frame_planes.lua`): 4:2:0 has 1.5 bytes per pixel instead of 4, and the card converts colors and scales, which costs the processor up to 1 s per second. A resized window needs no new pictures from the decoder. The converted picture usually has exactly the size at which it's drawn, so that it's resampled once. At 3840×2160 the built-in graphics shows all 60 pictures per second of a film of that size. It got 38 when the card needed 17.6 ms for each, more than the 16.7 between two refreshes, and only began the next one once this one was handed over. Three things changed that:

- **The next picture is converted ahead of time,** in an order of its own after that of the frame (`GpuPainter:prepare_next_video_frame`), so that a frame doesn't wait for the conversion. Which picture comes next goes by the smallest of the last four steps (`Player:find_likely_next_frame()`), as a film can have more pictures than the screen shows. If it's another one after all, that one is converted with its frame.
- **A picture that is drawn at its own size is copied** (`Target:copied`): if it's opaque, at whole pixels, and in a box with square corners. Only the strips around it are cleared. Clearing everything and blending the picture over it took 4.9 ms.
- **The shader has a short way for up to 4 samples** (`few` in `data/shaders/planes.frag`), which averages both color planes at once. The conversion takes 9.5 ms instead of 11.6. Planes with both colors in one still go the longer way.

The pictures are the same as before, to the pixel. A film of 120 pictures per second gets 35 to 36 there, about as many as before. Other cards haven't been tried. What would save more:

1. **Decoding on the graphics card,** if it's allowed: the picture is on the card already, and nothing is copied. The same shader converts it.
2. **Letting the card's process read the decoder's shared memory.** That saves two of the five copies, about 0.1 to 0.2 s per second at 3840×2160 and 60 per second. The decoder then needs several places to write to, and has to be told when each is free.

**Collecting garbage** took 0.1 s at a time. In a pause of 0.4 s it still happens at once. If there's no pause for 10 s, as during a film, it goes on in steps of at most 3 ms between two frames (`lua/ui/window.lua`, `sys.collect_for`). The longest single step during a film of 40 s took 2.3 ms.

**Saving the program's own files** never holds up a frame: `lua/files/save_queue.lua` does it in a helper process, as `fsync` can take most of a second.

**Passing the picture to the compositor:** the finished picture stays on the card. The compositor's buffers are dma-bufs, and only the rectangles that changed are copied into them. If the compositor uses another card, or doesn't accept the buffer, the picture is read back and goes through shared memory. [T] with weston and a software driver.

**After a compositor restart** a window tries to reconnect every 250 ms for 10 s, then closes. It doesn't reconnect after a protocol error, or if the compositor ends again within 5 s of a reconnect. What was copied in the window is lost. [T] with sway and weston, killed and started again, and with Hyprland 0.57.2, where the windows also got back to their positions and workspaces; its new instance is found through `hyprland.lock`. While KWin restarts, its socket stays open and nothing answers. The window waits for that in `poll` like for any other event, without a time limit. [T] with KWin 6.8.3 and an artificial 4 s delay: the longest turn of the event loop stayed at 22 ms, of which 20 were asked for.

**Not tested yet:**

- cards other than the built-in one of the 9900X
- a card that hangs. Ending its process while a text was scrolled went well: the processor drew the next picture, and a new process took over a second later

Simpler than designed above, for now:

- Only what is in a `movable` is written down once. All else is so anew for each frame, as far as it changed. Of two movables in each other only the outer one stays, and one with a `blend` doesn't.
- A group with round corners is drawn on a picture of its own.
- Letters on another quarter of a pixel are made by the processor and not found by the card.

### Windows and macOS

Agreed with the agent for `on-windows`, who knows it from documentation and hasn't tried it:

- **Common** are the lists, what of them is seen, the records, masks and shaders, and most of the calls of Vulkan. I make the bindings to Vulkan for both.
- **Different** are two things. *Starting the process:* on Windows with the user's rights, in a job object. Whether drivers work in an AppContainer isn't known. *Showing a picture:* the interface says "show this picture in that window, and say when it was
  seen and when it's free", and not who does it. On Linux our process does, on Windows the card's process, through DirectComposition and Direct3D 11.
- **A transparent window on Windows** is made in another way for each painter, so if the painter changes, the impl makes the window again.
- **macOS** has only Metal, or a layer that turns Vulkan into it. So the interface to the card names no type of Vulkan's.

### In which order, and what is measured

1. **The interface:** lists as data, `show`, `movable`, the tree of boxes, with the processor behind it. Moving works then, slowly. It's built on `on-windows`, where the window is already an interface, once that is merged.
2. **The card's process on lavapipe,** into memory. The 63 cases of `lua/pdog_tests/looks` get the card as one more column, with the same measure: not further from the nearest browser than browsers are from each other.
3. **In a window,** in a private compositor without a screen. Then popups, several windows and scales, and ending the card's process and the compositor while something is typed.
4. **Shortly on the real cards,** the small one first.

| Measured | It decides |
|---|---|
| our process' time for a frame while something moves, as the list grows | whether it really stays the same |
| the card's time for a frame at 4K, on the small GPU | whether groups that are cut need another way |
| from rest to sharp letters | how much is made for each frame, and whether curves on the card (Slug) are worth it |
| from the hand to the picture | drawing late |
| how long both processors are busy, and power if it can be read, for typing and a blinking caret | which painter draws a window at rest |
| memory of the process and on the card | how many masks are kept |
| copying a film at 4K | whether it needs a shorter way to the card |

**Not in it:** decoding films on the card, other programs' windows, X11.

## 8. What the user decides

| | Recommendation | Why it's yours |
|---|---|---|
| **1. The GPU process in Lua or in C?** | Lua, on a second LuaJIT for glibc | two more binaries in the repository, against C outside of the checker |
| **2. May somebody hand in shader code of their own?** | no, only functions in checked Lua | it's safer and works without a GPU. But existing shaders have to be rewritten, and some things the GPU could do stay out of reach until the language has them |
| **3. How should things look if there's no GPU?** | the same picture, less often | the other way is leaving out costly effects, which is smoother and looks different. You asked for "the same", so I took that |
| **4. May one person's effect cover another program's window?** | yes, as it can't give anything back | the strict answer would forbid glass and restyling for whatever says it's private |
| **5. Is NVIDIA's own driver required from the start?** | build for it from the start, promise it only once it's tried | somebody needs a machine with such a card |
| **6. Older GPUs without Vulkan 1.3?** | most of them are used now, as section 7 needs only 1.1 | for the rest the processor draws |
| **7. libinput, or our own code for input devices?** | libinput | your rule is to need little from C. This is 61,109 lines of knowledge about devices |
| **8. Which comes after the first step?** | Firefox inside | it's the riskiest that is left, and the web engine depends on it |
| **9. May rules of Vulkan stay on trust?** | no longer a question: none is left (section 7, "Calling Vulkan") | what remains are mistakes in `vulkan_loader.lua` and in the driver. They reach what the card shows and the kernel's driver, but not our memory |
| **10. May our own few shaders be written in GLSL?** | yes, for these fixed ones | the type checker doesn't read it. The other way is the small language of section 1, which would have to be built first; then drawing on the card waits for it |

## 9. What I couldn't find out

- **NVIDIA**, in every respect: no card here.
- **A hanging GPU.** I didn't provoke one, as it could have taken the user's desktop along.
- **A real screen:** KMS, VRR, the pointer's own layer, and the time until the light changes.
- **Blur, video and text on the GPU.** I measured rectangles, one effect, and one picture that was bent.
- **Fractional scale, keyboard, popups, clipboard, input methods, drag and drop and accessibility of a program inside
  of us.** The earlier trial showed that Firefox uses the ordinary protocols; mine only passed on clicks.
- **How much delay being inside of us adds to Firefox**, as I have no number for Firefox alone.
- **How SoLo does with NVIDIA's own driver**, and with a LuaJIT in its process.
- **Whether AMD's driver for musl works without LLVM.** Mesa has an option for it (`amd-use-llvm`). It only matters for C and D.
- **Which GPUs lack what A needs**: Vulkan 1.3 and sharing pictures by layout.
- **X11, Windows and macOS** weren't tried. Their sizes are from GLFW and wgpu.

Three of my runs with Firefox ended without their results, two of them reporting success. After I made output appear at
once, all three further runs were complete. So the output was probably lost and not the run, but I didn't prove that.

## 10. The trials

In `/tmp/claude-1000/s/208316410056/scratchpad/screens/trial/`. The scratchpad can be cleared, so copy what should stay.

| | |
|---|---|
| `gpu.c`, `gpu2.c` | the GPU process. The second takes several pictures from others |
| `wl.lua` | the Lua side, on the repository's own `wayland/connection.lua` |
| `ipc.lua`, `inproc.lua` | what the separate process costs |
| `latency.lua`, `heavy.lua` | from the hand to the picture, and another program that keeps the GPU busy |
| `effect.lua` | one effect, as SPIR-V and in LuaJIT |
| `nest.lua`, `boxff.sh`, `inner.sh` | Firefox inside, bent |
| `crash.lua`, `lie.lua`, `sb.sh`, `hit.lua` | killing, a false picture, the sandbox, finding what's under a point |
| `box.sh`, `env.sh` | the private compositor. The paths are this machine's |

## Lenses

A lens (`lens.lens`) is a round area that shows the content under it changed, such as larger. One function says which point of the content is shown at each point of the lens. Both drawing and the pointer use it, so a click hits what is seen there. Each kind of lens is an entry in a list in `pdog.start`, with its label for the command palette.

`lens.desktop_lens` puts one over all windows of the program. It's a small layer-shell surface on each screen that the lens reaches, moved by its margins in the same commit as its picture. Three things follow from how Wayland works:

- A program isn't told where its windows are. `window.desktop_window_positions` asks the desktop: Hyprland over its control socket (`j/clients`, `j/monitors`), sway with `get_tree`. Neither sends an event for every move, so they're asked again every 100 ms, and every 16 ms while something moves. Our windows are recognized by their `xdg-toplevel-tag-v1` tag and the process id. (Windows does tell: docs/windows.md.)
- Most of our windows aren't opaque, so the original would show behind the lens. Each window leaves out the circle under it. Those are separate surfaces, so while the lens is dragged the hole can be one frame ahead or behind. It ends near the inner edge of the ring, which hides most of that.
- Positions of the pointer are relative to the lens's surface, which moves while it's dragged. sway counts them from where the surface was at the press, KWin from where it is when the event is sent. For the latter, `wl_display.sync` after each commit says which margins an event belongs to. Hyprland animates the surface to its new margins, and the positions are relative to where it is during the animation. There the surface covers the whole screen and doesn't move; only what changed is drawn. [T] with Hyprland 0.57.2: before, a quick drag left the lens 30 to 40 pixels off the pointer.

Other programs' windows can't be read, so the lens is clear there and lets the pointer through. Drags out of a window and moving a window need a press on that window itself, and can't start through the lens.

If the desktop doesn't answer within a second, can't say where our windows are, or has the pointer somewhere else than the lens expects while it's dragged (Hyprland only, `j/cursorpos`), the lens closes and opens again inside of one window. It stays with that until the program ends, and the log says why. Escape closes the lens in any window that it lies over.

On all other desktops, `lens.window_lens` shows it inside of one window.

The kinds are a magnifier, a fisheye, glass with a rounded edge, and a black hole that bends light around it. Only the magnifier is meant for reading, so clicks hit what it shows. Clicks go straight through the others, as if they weren't there; that's the `clicks` of the kind.

A magnifier is a group with a map. The others distort, for which a list has `distorted_group`. `draw.distortion` evaluates the lens's function every 4 device pixels and interpolates between those points. The content is drawn at several sizes, each twice the one before, and each cell uses the one closest to its magnification, so magnified text stays sharp. Both painters use the same plan: the processor reads the pixels in `raster.draw_distorted_level`, the card in `bent` of `item.frag`.

On the processor, a distorting lens of 220 px takes about 6 ms for each frame at scale 1, about half of it for the content. One that covers more than 400 by 400 device pixels is drawn at half resolution while it's dragged, and sharp once it's released. On the card it's always sharp.

`prefers_reduced_motion` (`UserPreferences` in `ui.elements`) comes from the desktop: `reduced-motion` of the portal, or what GNOME and KDE call it (`ui.desktop_reduced_motion`). Lenses only move when they're dragged, so it changes nothing for them.
