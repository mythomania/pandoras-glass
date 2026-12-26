# 3D models

A design from 2026-12-27, written by an LLM before anything was built. **Nothing here is built or measured.** What the user said is in
everything.md: a "3d model preview" is wanted, after GPU rendering; and on the two ways of drawing: "we'd need to support both software and hardware
rendering anyway right? although if hardware rendering is easier software can go in backlog, idk up to u". The coordinator decided from that: drawing
through the app's own Vulkan code comes first, on a software Vulkan driver (lavapipe) only, and drawing without Vulkan comes later.

Marks: [R] read in the code or a specification, [E] estimated from sizes and known rates, not measured.

## In short

- Opening a `.glb` or `.gltf` file shows the model. A folder shows a small picture of it, as for pictures.
- **A model is one case of a scene:** something that gives a picture for a point of view and a time. A reader turns a file into a `Scene`, a drawer
  turns a `Scene` and a camera into pixels, and one Way shows any `Scene`. glTF is the first reader and Vulkan the first drawer.
- **The result of drawing is an ordinary image** in the window's display list. So both painters (processor and card) show it, and previews, copying
  and a page in a browser get it the same way.
- **The file's bytes are used as they are.** Vertices and indices go to the card unchanged, and the shader reads them the way the file describes
  them. Memory for geometry is about the size of the file, once, in the card's process.
- **What the app can't read is named.** A model that needs an extension we don't have shows what is missing, never a wrong or empty picture
  without a message.

## The general thing

| | is a function | exists |
|---|---|---|
| a picture | position → color | `lua/picture`, the user's "images are fields" |
| a film | time → picture | `lua/film` |
| a scene | camera, time → picture | this |

screens.md, section 1, already says what doesn't fit display lists: "things made of many points or triangles, such as particles, 3D models and the
page curl of a real mesh. They need a second kind of function, from a number to a place." A mesh is that function: vertex number → position.

Three parts, each depending only on the `Scene` type and not on each other:

```
 file ──▶ Reader ──▶ Scene ──▶ Drawer ──▶ image ──▶ display list
          (glTF; later            (Vulkan; later
           OBJ, STL, PLY)          the processor)
```

- **`Scene`** (`lua/model/scene.lua`) is data without any trace of the format or of how it's drawn: nodes with transforms and parents, meshes made
  of primitives, materials, images, cameras, skins, animations, and a list of what the file has that we can't show (`lacks`).
- **A reader** (`lua/model/gltf.lua`) has one function, `read`, from bytes to a `Scene` or a reason. Other formats are other readers: OBJ, STL and PLY
  are a few hundred lines each and need nothing new in `Scene`. `lua/files/kinds.lua` already lists their endings under "3D models" [R].
- **A drawer** (`lua/model/drawing.lua` has the types) has `prepare(scene) -> Drawn`, `drawn:draw(view, w, h, told)` with an image, and
  `drawn:close()`. `lua/model/on_card.lua` implements it with Vulkan. A drawer on the processor would be a second file and change nothing else.
- **One Way** (`lua/everything/ways/model.lua`) shows a `Scene`. It knows neither glTF nor Vulkan; `start.lua` hands it the readers and the drawer.

Which drawer is used is a setting, as for anything replaceable. Another program that renders models, such as Blender or f3d, could be one more
implementation behind the same interface. That isn't planned.

**From ~/git/rhizone/unshape:** it has a mesh type, rig and animation types, and a glTF importer that keeps only positions, normals, one UV set and
four material numbers, without nodes, textures, cameras or skins, and it has no renderer [R]. Taken from it: attributes as separate arrays, nodes as a
flat list with parent indices, translation, rotation and scale as the form of a transform, the skin apart from the mesh, at most four joints per
vertex, and right-handed coordinates with Y up. Different here, because glTF is: animation channels are per property with their own times, values
are absolute and not relative to the rest pose, and any node can carry a mesh or a camera.

A `.glb` also contains files: its images. "Files can contain files" (everything.md) covers that: `lua/files/inside.lua` could list them so a texture
opens as a picture. Not part of this.

## The Scene

```lua
--: View = { buffer = Number, at = Number, stride = Number, count = Number, kind = String, parts = Number, is_normalized = Boolean }
--: Primitive = { mode = String, indices = Optional(View), attributes = Map(String, View), material = Optional(Number), least = Vec3, most = Vec3 }
--: Node = { parent = Optional(Number), matrix = Mat4, mesh = Optional(Number), camera = Optional(Number), skin = Optional(Number), name = String }
--: Buffer = { from = OneOf("file", "beside", "made"), at = Number, size = Number, name = Optional(String) }
--: Scene = { nodes, roots, meshes, materials, images, cameras, skins, animations, buffers, lacks = List(Lack) }
```

- **A `View` says where numbers lie in a buffer**, as glTF's accessors do: byte offset, stride, count, component type (`kind`), how many per element
  (`parts`), and whether integers stand for 0 to 1. It is what the file says, after checking. Nothing is converted or copied, so a model with a million
  triangles doesn't become Lua tables or a second set of arrays.
- **A `Buffer` says where bytes come from:** a range of the file itself (the binary part of a `.glb`), a file beside it, or bytes that the reader had to
  make. The reader makes bytes only where the file's can't be used as they are: sparse accessors, `data:` addresses, offsets that aren't aligned.
- **Each drawer reads a `View` in its own way:** the shader on the card, a loop on the processor.
- **`least` and `most`** of a primitive are calculated by us from its positions. What the file claims isn't used.

## Reading a file that comes from anywhere

**The description is read in a locked process** (`lua/locked`, as for pictures and films: media.md, "The process that decodes"), by
`lua/model/work.lua`. It gets the file as descriptor 0 and can open nothing else. That isn't for memory safety, as the reader is checked Lua, but it
gives a limit on memory and CPU time that the kernel enforces, and the window never waits for a parser. It answers with the `Scene` as values. The
bytes of the geometry never pass through it.

**Checks, all before anything is used:**

| | |
|---|---|
| the container | magic, version 2, the lengths of the chunks against the file's size, JSON first |
| every number that is an index, offset, count or length | a whole number, not negative, below 2^53, and within what it points into: `at + stride * (count - 1) + size of one element` within the buffer view, that within the buffer, and the buffer's length within the bytes that are really there |
| the types | a position is three floats, indices are unsigned and not floats, and so on, as the specification's tables say |
| the nodes | each has at most one parent, and following parents ends. So it's a forest, and walking it needs no depth limit |
| floats | not NaN and not infinite, in matrices and in positions. A primitive with such a position is left out and named in `lacks` |
| indices | each below the number of vertices of its primitive |
| addresses of other files | see below |

**Indices and positions are checked by our process** while their bytes pass through it on the way to the card, in pieces of a few milliseconds:
that is one loop over each (about 10 to 30 ms for a million triangles with LuaJIT's compiler [E]; the locked process runs without the compiler and
would take some fifty times as long). `robustBufferAccess` is on in the card's process [R], so an index that slipped through reads zeros and gives a
wrong triangle, and no memory that isn't the model's.

**Limits are in bytes and seconds, never in counts**, and apply before memory is taken (everything.md: "never assume how many items there will be").
A node, a material or an accessor each cost bytes of the description, so one limit on the locked process' memory covers them all. Defaults, all
settings:

| | default | above it |
|---|---|---|
| memory and CPU time of the reader's process | 512 MiB, 20 s | "Can't read this model: its description is too large." |
| geometry on the card | 256 MiB | the model isn't loaded. The window says how large it is and offers "Show anyway" |
| a texture's longer side | 2048 pixels | decoded smaller (`read_picture`'s `size`) |
| all textures of a model | 256 MiB | the largest are halved until it fits, and the window says so |
| a file for a small preview | 64 MiB, as for all previews today [R] | no preview |

**Other files** that a `.gltf` names:

- Only relative addresses. After percent-decoding, an address with a scheme other than `data:`, one that starts with `/` or a drive, and one with a
  `..`, `.` or empty part, a backslash or a NUL is refused. **Nothing is ever fetched from a network.**
- They're read through `reach`, starting from the folder the file is in, one name at a time, and not by path. `folders.problem_of_name` refuses `..`
  and `/` in a name, and a symlink isn't a File there [R]. So both the reader and the capability it's given keep it inside the folder.
- A file that is refused or missing is named in the window ("2 textures aren't shown: they're outside of this file's folder"). A missing buffer
  leaves out the primitives that need it.
- `data:` addresses are decoded from base64 by the reader, into a made buffer.

**Textures** are decoded by `sys.read_picture`, each in its own locked FFmpeg process as any picture [R], from a path or from bytes of the file. PNG
and JPEG are what glTF allows; whatever else FFmpeg recognizes works without further code. Textures that aren't colors (normals, roughness) are
asked for with `is_stored`, so no color conversion or alpha multiplication touches them. The model appears with its plain colors first, and
textures arrive one by one.

## What is shown instead of what we don't have

Each entry of `lacks` has a text for the user. One or two are shown in the window (`View.says`), and all in the information window (Ctrl+I).

| The file has | First version | Message |
|---|---|---|
| a required extension that changes how geometry is stored: `KHR_draco_mesh_compression`, `EXT_meshopt_compression` without uncompressed bytes | no picture | "Can't show this model: it's compressed with Draco, which isn't supported." |
| the same, not required (the file also has plain bytes) | the plain bytes | none |
| any other required extension we don't know | no picture. Guessing what it changes could show something wrong | "Can't show this model: it needs “NAME”, which isn't supported." |
| textures only as KTX2 (`KHR_texture_basisu`), WebP or AVIF where FFmpeg can't read them | the material's plain color | "3 textures aren't shown: KTX2 isn't supported." |
| `KHR_mesh_quantization` | supported: it only allows other number types, which a `View` has anyway | |
| `KHR_texture_transform` | supported, as ignoring it puts textures in the wrong place | |
| `KHR_materials_unlit` | supported: the color without light | |
| other `KHR_materials_*` (clearcoat, transmission, sheen, …), not required | the base material, as the specification intends for programs without them | in the information window only |
| `KHR_materials_pbrSpecularGlossiness` | its diffuse color and texture | "Shown with simplified materials." |
| `KHR_lights_punctual` | our own light | in the information window, until step 2 |
| `EXT_mesh_gpu_instancing` | supported in step 2. Before that, the mesh once | "Some copies of meshes aren't shown." |
| points and lines | not drawn | "Points and lines aren't shown." |
| morph targets with weights that aren't zero | the base shape | "Shown without its shape keys." until step 3 |
| skins | the mesh as stored, which is the bind pose | "Shown in its rest pose." until step 3 |
| animations | the pose of the file's nodes | in the information window, until step 3 |
| several scenes | the default one. The others are places to jump to (`View.places`) | |
| no normals | flat faces, from the surface's slope in each pixel. The specification asks for exactly that | |
| a mistake in one part (a bad accessor, a primitive out of range) | everything else | "2 parts of this model are damaged and aren't shown." |

Whether a model with missing textures is shown in plain colors with a message, or not at all, is the user's to decide. I took the first.

**Decoders we'd have to bring:** meshopt's is small and could be written in Lua. Draco and Basis (KTX2) are large C++ libraries. None is in this
design, and vendoring one is asked first.

## Drawing on the card

### The way to the pixels

```
 our process                         the models' card process (lua/gpu/start.lua)
   bytes of buffers ──"records"────▶ kept as storage buffers
   tables, matrices ──"solid"──────▶ draws triangles with depth into a picture
                    ──"draw"───────▶ scales it down into a second picture (the existing step)
   image ◀──────────"read"────────── its pixels
```

- **The picture is read back** and becomes a `paints.Image` in the window's display list. So the window's painter can be either one, and the frame
  is the same thing that a small preview, "Copy" and a page get. If the window's painter is the card too, the picture could stay there one day;
  that saves one copy of the frame and isn't needed for this.
- **Models get a card process of their own,** one for all models, started with the first and ended a while after the last. The card agent advised it:
  an order without an answer for 6 s ends the whole process [R], and a large model on a software driver may come near that. So a model can't take
  the windows' painter down, and the other way round. It's a second instance of `lua/linux/card.lua`, reached through one new function of
  `linux.system`. On Windows the same interface applies and nothing is built.
- **Only a driver that calculates on the processor is taken**, by Vulkan's device type (`VK_PHYSICAL_DEVICE_TYPE_CPU`), which `gpu/start.lua` checks
  when `is_software` is set [R]. The device's name is also compared with "llvmpipe" before the first order. A real card is a
  setting that exists and can't be turned on until the user allows our renderer on their cards (everything.md: "still unanswered").

### What changes in the card's files

Agreed in outline with the agent for drawing on the card (`a6a0a0f7087cf110f`): the shape is right, I make the changes on `models`, and they read
them before a merge.

1. **A picture of the kind "solid":** a color picture that has a depth picture of its own (32-bit float, or 16-bit where that's missing). Nobody
   outside `card.lua` sees or names the depth; `card.lua` derives its layout and waits as for the others.
2. **A step "solid":** `{ kind = "solid", into, clear, draws = { { records, table, first, count, pictures, culls, blends } } }`. One render pass with
   color and depth; triangles; depth compared and written, or only compared for see-through materials.
3. **Vertices are pulled from the records,** by `gl_VertexIndex`: the vertex shader reads the index and the attributes from the storage buffer that
   holds the file's bytes. So there's no vertex input state and no vertex or index buffer, and of Vulkan's calls only `vkCmdDraw` changes, from a
   fixed count of 4 to one that `card.lua` compares with the records' size. Push constants stay within 128 bytes: one word that says where the
   draw's table is.
4. **A second pair of shaders,** `data/shaders/mesh.vert` and `mesh.frag`, described by `lua/model/mesh.lua` beside `gpu/interface.lua` and compiled
   and compared by `tools/card/shaders.lua`. They have no loops in step 1. Skinning has one that counts to 4, which `gpu/loops.lua` accepts.
5. **Each new rule of Vulkan** that these calls bring gets its line in `data/vulkan/held`, read by hand, as `tools/card/rules.lua` demands. That is
   the main cost of this step.

**Textures have no sampler.** Pictures are read with `texelFetch` today, and there's no `VkSampler` [R]. Step 1 wraps (repeat, mirror, clamp) and
blends four texels by hand in the shader, and draws at twice the size against flicker. Step 2 adds smaller levels of each texture, packed by our
process into the same picture with a border of one texel, and chooses the level from the slope. Neither adds a call. A sampler with real mip levels
adds objects, a layout for each level and their rules; the card agent prefers it this way round, and so do I.

**Edges** are smoothed by drawing at twice the size and scaling down on the card with the existing `draw` step, which reads the mean. The factor is
a setting (1, 2 or 3).

### Light and materials

| Step 1 | Step 2 | Step 3 |
|---|---|---|
| base color, its texture, vertex colors; alpha as opaque, cut off, or blended; both sides or one; one light that comes from behind the viewer's shoulder, and light from all around | metalness and roughness, normal maps, occlusion, glow; a sky made by a formula for reflections; the file's own lights; instancing; smaller texture levels | animations, skins, shape keys, with the controls that films have |

- Colors of textures are sRGB and are made linear before the light is calculated, and the result goes back to sRGB.
- See-through parts are drawn after the solid ones, sorted by the distance of each primitive's middle. That is wrong where they pass through each
  other. Exact ways cost a second pass and aren't in this.
- The file's tangents are used if they're there. Otherwise step 2 gets them from the slope of the texture in each pixel.

## In the app

- **Choosing:** the Way `model` stands before `table` and `data` in `start.lua`'s list. It takes a file whose first bytes are `glTF` and version 2,
  or whose name ends in `.gltf` and whose JSON has `asset.version`. A `.gltf` is taken by `data` as JSON today [R]; that stays reachable as "Show
  as text" and "Show as tree".
- **The page** is a `document` element with a `drawing` and its own `controls.Is`, as tables and trees have (`ui/grid_shown.lua`) [R], because a
  `plane` has no report of a drag. The frame is drawn with `list:image`.
- **Frames only when something changed.** A new view asks the drawer for a frame. One order is on its way at a time, and the newest view replaces
  the one that waits. Nothing is drawn at rest, and nothing while the window is hidden. As a film does, the view keeps the last frames until the
  painter has let go of them.
- **At opening** the camera looks at the middle of all that is there, from the front and a little above, far enough to see all of it. If the file
  has cameras, the first is used, and "Camera" beside the window chooses another or "Free".
- **Turning:** dragging turns the model around its middle with up staying up. Shift and dragging, or the middle button, moves it. Zoom is what pictures
  have: Ctrl++, Ctrl+-, Ctrl+0 and Ctrl+wheel, through `View.zoom` [R]. The arrow keys turn it too, as actions with bindings, so that nothing needs
  a drag (WCAG 2.5.7). "Reset view" is an action and a visible button. All bindings are data in `shipped.lua`, like the others.
- **Dragging a picture moves its window or drags the file** when all of it is visible [R]. On a model the drag turns it, and the file is dragged by its
  name beside the window. That differs from pictures, and the user hasn't seen it.
- **Background:** none, as for pictures ("i prefer transparent background"), and `behind` of look.json applies. In step 1 the whole window takes the
  pointer. Passing clicks through where the frame is transparent, as pictures do, is possible from the frame's alpha.
- **After a restart** the window has the same view: `out()` holds the camera, the scene and, later, the animation and its time.
- **If the file changes,** it's read again and the view stays (`View.looked`, `reload`).
- **If the card's process is lost,** the last frame stays, the window says so, and the next view starts a new one and sends the buffers again from
  the file.
- **Small previews** (`Way.small`): the same drawer at the side asked for, with the opening view, from files up to 64 MiB. The card's memory for it
  is given back at once. Previews are only kept in memory today [R], so a model is drawn again after each start; keeping them on disk is open for
  pictures as well (media.md, "Thumbnails").
- **A page in a browser** has its own list of Ways [R] and doesn't get this one in step 1. It could show the frames as pictures; the user asked for
  the page to run its UI itself, which for models means WebGL and is a drawer of its own.

### Settings

In look.json, for all, per type (`types.model`), or per file (`things`), like the others. Each is also an action.

| | default |
|---|---|
| what draws models | "software": a Vulkan driver on the processor. "card" can't be chosen yet |
| background (`behind`) | nothing |
| where the light comes from, how strong it and the light from around are | from behind the left shoulder, above |
| the camera at opening: the file's first, or free | the file's |
| the angle of view of the free camera | 45° |
| turning: up stays up, or free | up stays up |
| size at which it's drawn against rough edges | 2 |
| whether one side of faces is left out where the file allows it | yes |
| the limits above | as listed |
| whether an animation plays at opening (step 3) | no |

## What a model with a million triangles costs

Nothing is measured. A closed mesh has about half as many vertices as triangles; I take 600,000, each with position, normal and one texture
coordinate (32 bytes), and 32-bit indices: **31 MB of geometry**. Without indices it would be 3 million vertices and 96 MB.

**Memory**

| Where | What | How much |
|---|---|---|
| the reader's process | the description. No geometry | under 50 MB, gone after the answer |
| our process, while loading | one piece of a buffer on its way to the card | 16 MB at a time |
| our process, afterwards | the `Scene` without bytes; the last three frames | kilobytes; 8 MB each at 1920×1080 |
| the card's process | the geometry, once | 31 MB |
| | color and depth at twice 1920×1080, and the picture that is read | 66 MB + 8 MB |
| | textures, with their smaller levels | 5.6 MB for each of 1024×1024, 22 MB for 2048×2048 |

So about 110 MB with the software driver, where the card's memory is ordinary memory, plus textures; and at no time a second copy of the geometry.
Converting the file into arrays of our own would have cost that second copy, and Lua tables many times more.

**Time**

| | |
|---|---|
| starting the reader's process, reading a description of some kilobytes | 30 to 60 ms [E], from 27 ms for the start [R] |
| reading 31 MB that the system has in memory, checking 3 million indices and 600,000 positions | 30 to 60 ms [E], in pieces, the window stays responsive |
| sending them to the card's process | two orders of 16 MB; each is written to a memory file in our thread, a few ms [E] |
| **one frame with the software driver** | **0.2 to 0.6 s [E]**: 3 million runs of the vertex shader and a million small triangles on four cores. That's 2 to 5 frames a second while turning |
| reading a frame of 1920×1080 back | about 1 ms, from what copying a film's frame costs (media.md) [R] |
| a small preview, all together | 0.5 to 1 s [E] |
| one frame on a real card | not known here, and nothing may run there. Milliseconds elsewhere |

**What follows from the frame time, and is measured first:**

- If turning a large model is too slow with the software driver, the first thing to change is drawing with indices (`vkCmdDrawIndexed`), which runs
  the vertex shader once for each vertex instead of three times for each triangle: 600,000 runs instead of 3 million. It adds an index buffer and
  its rules, and only helps files whose indices are 16 or 32 bits wide, which is nearly all.
- If one frame can come near the 6 s after which an order counts as hung, a frame is split into several orders of a bounded number of triangles.
  The depth stays in the picture between them, which is why it belongs to the picture and not to the step.
- A drawer on the processor in Lua would be slower than lavapipe, which compiles shaders to machine code for all cores. It's for machines without
  any Vulkan, and stays in the backlog as the user allowed.

**Asymptotics:** loading is linear in the bytes of the file, once. A frame is linear in the triangles drawn; nothing is done per triangle in Lua,
and per frame our process only writes the matrices of the nodes. Nodes that didn't move keep theirs. Leaving out what the camera doesn't see would
make a frame depend on what is seen; each primitive has its box for that, and it isn't in step 1.

## In which order

1. **The reader and the `Scene`,** with models written by hand or generated. Nothing of the app is touched.
2. **The step "solid" on lavapipe,** into memory: a cube, then a generated mesh of a million triangles. The frame time decides about indices and
   about splitting, before anything else is built on it. Khronos' validation layers run along.
3. **The Way:** opening, turning, zoom, cameras, messages for what is missing, small previews, settings. Tried in a private compositor.
4. Then materials (step 2), then animations and skins (step 3).

## Open

**For the user:**

1. **May our renderer run on a real card?** Until then models are drawn by the software driver, which is slow for large ones.
2. **Dragging on a model turns it**, and doesn't move the window or drag the file as on a picture.
3. **A model whose textures we can't read** is shown in plain colors with a message, and not refused.
4. **How it looks:** the light, the background and the opening view are to be tried, not read.
5. **Draco, meshopt, KTX2:** wanted at all? Draco and KTX2 mean vendored C++ or a large port.

**For other agents:**

- `a6a0a0f7087cf110f` reads the changes to `lua/gpu/card.lua`, `lua/gpu/orders.lua`, `tools/card/chosen.lua`, `data/vulkan/held` and
  `tools/card/shaders.lua` before a merge. They have uncommitted changes in `gpu/interface.lua` and `item.frag` on `fonts`, which this doesn't touch.
- `a73b444c073794419` owns windows and controls. This adds entries to `shipped.lua` (labels, bindings, menu positions), a Way to `start.lua`'s
  list and an id to the look's types, and uses `controls.Is` as it is. Not asked yet.

**Not known:**

- The frame time with the software driver, and with it everything in "What follows from the frame time".
- Whether lavapipe has a 32-bit float depth format that can be an attachment (expected, not tried here).
- How fast `web/json.lua` is without LuaJIT's compiler, for a `.gltf` that has its buffers as base64 in the JSON.
- Focus of a `document` element that takes keys.
