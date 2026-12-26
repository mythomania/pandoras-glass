# Screens and input

A design. Of it, only the second LuaJIT and the search for drivers are built (section 7). It uses the words of `types.md`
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
- **First usable step:** today's window, drawn by the GPU process, with today's drawing on the CPU as the fallback. It is
  paused, see section 7.

## 1. The design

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
place, a transform, a clip, and an effect. `draw/list.lua` is already nearly this for the first three.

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

A look (`web.md`, section 3) can say many things. In `draw/list.lua` all of them come from two operations, which came to the
existing ones (fill, round rectangle, stroke, text, image) without changing those by a pixel.

| Operation | What it is |
|---|---|
| **`list:shape(shape, paint)`** | how much of each pixel a shape covers, times the color there |
| **`list:group(list, as)`** | another list as a whole: moved, turned, scaled, skewed (`map`); cut to a shape (`cut`); let through (`solid`); mixed with what is behind it (`blend`) |

- **A shape** (`draw/shape.lua`) is a box with corners, or an outline of lines and curves (`path`). It may be only its `border`, may be blurred
  (`blur`), and may have a `hole`, another shape.
- **A paint** (`draw/paint.lua`) is a color, a gradient (linear, radial, conic, repeating or not), or a picture (in a box, tiled, or cut in nine).

| A look says | It's drawn as |
|---|---|
| layers behind and in front | shapes, one after the other |
| border, ring around the focus | a shape with `border`, or with the box as its `hole` |
| shadow | the box, moved, larger by the spread (`list.inset`) and blurred; its hole is the box itself |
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

**The tolerance is how far browsers are from each other.** `tests/looks/all` draws 63 cases (4 of them text) here, in Chromium 158 with its CPU and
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

At scales 1, 1.5 and 2 all agree by that measure but two things:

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

**Left out:** blurring what is behind (glass) and other filters, perspective, dashed borders and sides of different colors, gradients in other color spaces, and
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
| **F. The whole program on glibc** (`c.md`, section 9) | yes | a second LuaJIT | everything of ours | the binary is useful for A; the arrangement isn't |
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
  driver's 2.44. [T] On other systems, the usual loader is right [C]. On a musl system such as Alpine, our own musl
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
  decides itself. That's what `away` in `ui.md` needs. Mutter gives the grab only for the latest press of a button or finger, or for the
  latest event of a key; so that's what the window names. Refused, the popup is closed at once, by the same event.
- **Closed from outside, it's gone when the event `popup_done` arrives**, with all popups in it, the innermost first. `popup:close()` also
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

### Pinned to the screen

What can be shown in a window can lie at an edge of the screen instead, above or behind the windows. **Where it is belongs to the spot**: it is data
(`lua/window/places.lua`), handed to `windows:open(options, where)` and `opened.put(where)`, and what is drawn is never told. So there are no kinds of windows for bars, widgets or
launchers. A place is either ordinary or pinned, and pinned is six things that don't depend on each other: how high it lies, at which edges, how far from them, how large, whether it keeps room
free, and whether it gets the keyboard; and, if somebody wants a certain one, the screen. A bar lies at `left`, `top` and `right` and keeps free as much as it's thick; a launcher lies at
no edge, above all, with all of the keyboard; a wallpaper lies at all four, behind all.

- **Moving it while it runs keeps everything.** The window stays the same object, with its connection, devices and what the UI keeps. On Wayland a surface can't change what it is, so it gets a new
  one inside. That one looks like a new window to the compositor: popups are closed, and the keyboard comes back when the compositor gives it.
- **A screen that goes takes what was pinned to it along.** If a certain one was asked for, the window waits, without being shown, and comes back with it. Else it goes to another. If the screen is still there, somebody closed it,
  and that is told as with any window.
- **What a desktop can't do is said before**, by `windows:problem_with(where)`, and `open` and `put` fail with the same sentence.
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

**Where it pinches:** `keeps free` can't be had on macOS, and `all` for the keyboard means less on both: there, `problem_with` has to say so. Nothing in the data is a word of one system. An icon in the menu bar or tray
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
- **An extension of ours**, `data/gnome/pinning@everything`. This is what is built. A window says where it wants to be in its tag (`xdg_toplevel_tag_v1`, in GNOME since 49), and the extension puts it there. It reads tags that begin with "pinned " and
  touches no other window. Sandboxed programs are left out. That it runs is seen by its name on the session's bus, `everything.Pinning`; without it `problem_with` says which extension is missing.

**How a person gets it:** copy the folder to `~/.local/share/gnome-shell/extensions/`, log out and in, as GNOME only looks for new ones at the start, and `gnome-extensions enable pinning@everything`. Were it on extensions.gnome.org, GNOME would
install it after one question, without a new login. It isn't published there.

**With a new version of GNOME** it's turned off until that number is in its `metadata.json`; 49 to 53 are in there, 52 and 53 unseen. One thing in it isn't meant for extensions: the list of what else keeps room free
(`Main.layoutManager._trackedActors`). Without that it only knows GNOME's own panel. While the screen is locked, GNOME turns extensions off [M]; the windows are pinned again after that. Not tried.

**Windows that draw their own title bar**, as they must there, can be moved, snapped (at the edges of the screen and by Super and an arrow), resized at their edges, maximized by a double click, closed, and have GNOME's menu at the right button. All of it is in
`Window` (`lua/window/window.lua`) without a word of Wayland.

### Keys from anywhere

`lua/keys/keys.lua` is the interface: which keys a program wants and what they do, and each press. `lua/keys/portal_keys.lua` is the impl for the portal GlobalShortcuts. GNOME asks once, with our wish filled in, and the person can take another key,
then or later in the settings. It wants a file `everything.desktop` among the applications, else it refuses. Tried: asked, agreed, pressed, and pressed again after a new start, without a question.

| | |
|---|---|
| GNOME, Hyprland, KDE [M] | the portal. In Hyprland the person writes the key into its configuration [M] |
| Sway and others without it | a line in the desktop's own configuration that starts `bin/everything` again: that reaches the one that runs, and calls up finding |
| Windows | RegisterHotKey: no question, and it fails if somebody has the key |
| macOS | RegisterEventHotKey [M] |

**Nothing calls it yet**: `lua/everything/start.lua` has to follow it and call `program.find()`.

### What isn't seamless on GNOME, the worst first

1. **It stays light when the desktop is dark.** Nothing reads the setting (the portal Settings, `color-scheme`), nor the one for contrast or for larger text.
2. **Pinning needs the extension**, and that a new login.
3. **There's no `everything.desktop`**, so no icon and no name in the overview, and no key from anywhere.
4. **Text can't be dragged** out of a text field or into one. That's so on every desktop. Files dragged in from GNOME's file manager arrive. Dragging out wasn't tried there.
5. **No shadow and no round corners**, so a light window on a light one has no edge. The shadow would have to be a part of our own picture that isn't counted as the window.
6. **Resizing begins 6 pixels inside the window**, not outside of it, which takes these from what lies there. A shadow would solve that, too.
7. **No buttons to minimize and to maximize.** GNOME has none by default either, but some turn them on. A double click always maximizes, whatever was set for it.

Good without a change: the clipboard both ways, Japanese by IBus with its list at the caret, a scale of 125 % and changing it while a window is open. Not tried: several screens, GNOME 49 and 50, other input methods, a touch screen.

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
| clipboard | passed on, the data through pipes as in `selections.lua`. Reading needs the focus |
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

## 7. The first usable step

**Today's window, drawn by the GPU.** `examples/window.lua` runs as now, and can use effects.

1. The GPU process, on a LuaJIT for glibc, started and found as in section 2, sandboxed.
2. Scenes from `draw/list.lua`: rectangles, strokes, glyphs, pictures, groups with an effect.
3. The small language, to SPIR-V, and run by LuaJIT.
4. In `window/`: dmabuf, explicit waiting, times of each frame, drawing late.
5. If no GPU is found, or its process dies three times in a row: the CPU, through the `wl_shm` that exists.

**It's done when** the same scene looks the same both ways, to 1 of 255; killing the GPU process shows within 100 ms at most; and
the table of section 3 can be measured by a test, in a compositor without a screen, and is no worse.

### How it's built

**This is paused.** Nothing needs the GPU process at the moment. What's found out stays here. It continues with a question for
the user: **may rules of Vulkan that can't be checked stay on trust, if each is listed by its id?** See the end of this section.

Found out while building, on 2026-12-25, with a throwaway program that calls Vulkan without any checks:

**A LuaJIT for glibc drives the machine's drivers.** It drew on both GPUs and on lavapipe. [T] It's linked against glibc
2.19, needs no function newer than 2.17, and ran with 2.19 and 2.44. For aarch64 it only ran in an emulator, with 2.19. [T]

**The GPU's own blending can't be used.** Both GPUs gave the same picture, but lavapipe differed from them by up to 2 of 255 where
translucent shapes overlap. [T] Vulkan leaves the rounding to the driver. So "to 1 of 255" needs arithmetic of our own:

- **One compute shader draws everything**, with the whole-number arithmetic of `raster.lua`. Lua sorts the shapes into tiles
  of 16×16 pixels, and the shader goes through the shapes of its tile, from the bottom to the top. Then the GPU copies the result into
  the picture that is shown.
- **Triangles, blending, samplers and image views aren't needed**, so there's less of Vulkan to get right: 52 functions
  and 40 structs, by my list of what the first step calls.

| Full redraw at 1920×1080 [T] | small GPU | large GPU | lavapipe, six threads | `raster.lua` |
|---|---|---|---|---|
| 1,000 rounded rectangles of 80×40, as in section 3 | 1.67 ms | 0.11 ms | 6.8 ms | 17 ms |
| 1,000 rectangles, plain and rounded, up to 300×200 | 4.10 ms | 0.14 ms | 18 ms | 103 ms |
| 200 of these | 1.38 ms | 0.09 ms | 7.9 ms | 24 ms |

The first three columns are medians of 300 frames, the last is one run, and other work was running on the machine. Sorting into
tiles in Lua took 0.07 to 0.34 ms more. **Compared with `raster.lua`, at most 4 of 8.3 million values
differed, by 1, on both GPUs, and none on lavapipe**, over four scenes. Text, strokes, pictures and effects weren't tried
this way.

**What `lua/bind` has to learn.** None of this is built. Vulkan checks nothing itself: "valid usage" is the caller's duty, and the driver may
crash or worse otherwise. Its registry has 1,603 such rules about those functions and structs, 471 of them only about types,
lengths and handles. `c.md` has words for most of the 471. For the others, one more kind of claim, with the rule's own id as its source:

- `requires("...")`: a condition that has to hold before the call, over parameters, fields, and what is noted about objects.
- `notes(object, "name", "...")`: what the wrapper remembers about an object after a call that worked: a buffer's
  size, whether a command buffer is being recorded, which layout an image is in.
- `lets_go(object)`: from now on it keeps nothing that calls gave it. A command buffer keeps what was recorded into it, a fence keeps
  the command buffers that were submitted with it, and waiting for the fence lets go of them. So memory that the GPU
  still uses can't be freed.
- `is_checked_by(memory, "...")`: a checker of ours has to accept the content. That's for shader code, which can't be right by
  its type.
- Functions that end an object and take its parent as well, and libraries that are found on the machine, whose digest
  nobody can know before.

Most rules can't be broken because the claims allow less than Vulkan does: only storage buffers, one queue, one kind of image.
**The rules that neither a claim checks nor such a limit rules out have to be listed by id**, as they stay on trust. How many
of the 1,603 are left isn't known yet; whether any may be is the question at which this is paused.

Next would be Firefox inside, and after that the display as a process of its own. X11, Windows and macOS can come at any time, as
nothing depends on them.

## 8. What the user decides

| | Recommendation | Why it's yours |
|---|---|---|
| **1. The GPU process in Lua or in C?** | Lua, on a second LuaJIT for glibc | two more binaries in the repository, against C outside of the checker |
| **2. May somebody hand in shader code of their own?** | no, only functions in checked Lua | it's safer and works without a GPU. But existing shaders have to be rewritten, and some things the GPU could do stay out of reach until the language has them |
| **3. How should things look if there's no GPU?** | the same picture, less often | the other way is leaving out costly effects, which is smoother and looks different. You asked for "the same", so I took that |
| **4. May one person's effect cover another program's window?** | yes, as it can't give anything back | the strict answer would forbid glass and restyling for whatever says it's private |
| **5. Is NVIDIA's own driver required from the start?** | build for it from the start, promise it only once it's tried | somebody needs a machine with such a card |
| **6. Older GPUs without Vulkan 1.3?** | they get the CPU | the alternative is a second way to draw, over OpenGL, for good |
| **7. libinput, or our own code for input devices?** | libinput | your rule is to need little from C. This is 61,109 lines of knowledge about devices |
| **8. Which comes after the first step?** | Firefox inside | it's the riskiest that is left, and the web engine depends on it |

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
