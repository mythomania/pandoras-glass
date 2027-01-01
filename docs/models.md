# 3D models

A design from 2026-12-27, written by an LLM. **Built so far:** the card draws triangles with depth (`lua/gpu/triangle_pipeline.lua`, the step "solid" of `lua/gpu/vulkan_device.lua`), tried
with made-up meshes and measured; and the `Scene` and the glTF reader (`lua/model_3d/scene.lua`, `lua/model_3d/gltf.lua`), tried with made-up and hostile
models. Nothing joins the two yet: the reader's process, the drawer, the Way and all of "In the app" aren't begun. What the user said is in
The user: a "3d model preview" is wanted, after GPU rendering; and on the two ways of drawing: "we'd need to support both software and hardware
rendering anyway right? although if hardware rendering is easier software can go in backlog, idk up to u". The coordinator decided from that: drawing
through the app's own Vulkan code comes first, on a software Vulkan driver (lavapipe) only, and drawing without Vulkan comes later.

Marks: [R] read in the code or a specification, [E] estimated from sizes and known rates, not measured. Times without a mark were measured here.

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
| a picture | position → color | `lua/image`, the user's "images are fields" |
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

- **`Scene`** (`lua/model_3d/scene.lua`) is data without any trace of the format or of how it's drawn: nodes with transforms and parents, meshes made
  of primitives, materials, images, cameras, skins, animations, and a list of what the file has that we can't show (`lacks`).
- **A reader** (`lua/model_3d/gltf.lua`) has one function, `read`, from bytes to a `Scene` or a reason. Other formats are other readers: OBJ, STL and PLY
  are a few hundred lines each and need nothing new in `Scene`. `lua/files/file_categories.lua` already lists their endings under "3D models" [R].
- **A drawer** (`lua/model_3d/drawing.lua` has the types) has `prepare(scene) -> Drawn`, `drawn:draw(view, w, h, told)` with an image, and
  `drawn:close()`. `lua/model_3d/gpu_scene.lua` implements it with Vulkan. A drawer on the processor would be a second file and change nothing else.
- **One Way** (`lua/pdog/viewers/model.lua`) shows a `Scene`. It knows neither glTF nor Vulkan; `startup/viewers.lua` hands it the readers and the drawer.

Which drawer is used is a setting, as for anything replaceable. Another program that renders models, such as Blender or f3d, could be one more
implementation behind the same interface. That isn't planned.

**From ~/git/rhizone/unshape:** it has a mesh type, rig and animation types, and a glTF importer that keeps only positions, normals, one UV set and
four material numbers, without nodes, textures, cameras or skins, and it has no renderer [R]. Taken from it: attributes as separate arrays, nodes as a
flat list with parent indices, translation, rotation and scale as the form of a transform, the skin apart from the mesh, at most four joints per
vertex, and right-handed coordinates with Y up. Different here, because glTF is: animation channels are per property with their own times, values
are absolute and not relative to the rest pose, and any node can carry a mesh or a camera.

A `.glb` also contains files: its images. Files can contain files (settled.md), which covers this: `lua/files/container_formats.lua` could list them so a texture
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
- **`least` and `most`** of a primitive are calculated by us from its positions, by `scene.check_primitive` when our process has the bytes; until then
  they're nil. What the file claims isn't used.

**As built, and different from the sketch above** (the header of `lua/model_3d/scene.lua` has the types):

- Indices into the Scene's lists count from 1, byte offsets from 0. A `View`'s `kind` is a name ("float32", "uint16", …). A "beside" buffer's `name` is a
  list of names, one for each folder and the file.
- `gltf.read(source, most_made)` reads ranges of the file through `source`, so the geometry never passes through the reader: only the header, the
  JSON, and what it has to make bytes from.
- A made buffer carries its bytes in the Scene. All of them together may have 256 MiB, a limit that can be given.
- **A sparse or unaligned accessor whose bytes are in another file isn't shown,** and the window says so: the reader reads no other file. It would
  need the caller to hand in those files, or the substitution to be carried as data and applied by our process. Not built.
- `scene.check_primitive(primitive, bytes)` checks indices and positions in pieces: 19 to 30 ms for 3 million indices and 600,000 vertices, the longest
  piece 3.6 ms.
- What a drawer can't show yet (skins, animations, shape keys, points and lines) isn't among the reader's `lacks`; the drawer or the Way says that.
- `web/json.lua` stops at a depth of 32, so a file with deeper JSON is refused as a whole. A chain of 200,000 nodes (8.7 MB of JSON) is read in
  about 1 s, half of it in `json.read`, with LuaJIT's compiler or without.

## Reading a file that comes from anywhere

**The description is read in a locked process** (`lua/locked`, as for pictures and films: media.md, "The process that decodes"), by
`lua/model_3d/sandboxed_model_reader.lua`. It gets the file as descriptor 0 and can open nothing else. That isn't for memory safety, as the reader is checked Lua, but it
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

**Limits are in bytes and seconds, never in counts**, and apply before memory is taken (settled.md: never assume how many items there will be).
A node, a material or an accessor each cost bytes of the description, so one limit on the locked process' memory covers them all. Defaults, all
settings:

| | default | above it |
|---|---|---|
| memory and CPU time of the reader's process | 512 MiB, 20 s | "Can't read this model: its description is too large." |
| geometry on the card | 256 MiB | the model isn't loaded. The window says how large it is and offers "Show anyway" |
| a texture's longer side | 2048 pixels | decoded smaller (`max_output_size` of `read_image`) |
| all textures of a model | 256 MiB | the largest is halved until it fits, and the window says so. Textures are decoded one after the other, so what is held never exceeds this by more than one texture |
| a file for a small preview | 64 MiB, as for all previews today [R] | no preview |

**Other files** that a `.gltf` names:

- Only relative addresses. After percent-decoding, an address with a scheme other than `data:`, one that starts with `/` or a drive, and one with a
  `..`, `.` or empty part, a backslash or a NUL is refused. **Nothing is ever fetched from a network.**
- They're read through `reach`, starting from the folder the file is in, one name at a time, and not by path. `folders.find_name_error` refuses `..`
  and `/` in a name, and a symlink isn't a File there [R]. So both the reader and the capability it's given keep it inside the folder.
- A file that is refused or missing is named in the window ("2 textures aren't shown: they're outside of this file's folder"). A missing buffer
  leaves out the primitives that need it.
- `data:` addresses are decoded from base64 by the reader, into a made buffer.

**Textures** are decoded by `sys.read_image`, each in its own locked FFmpeg process as any picture [R], from a path or from bytes of the file. PNG
and JPEG are what glTF allows; whatever else FFmpeg recognizes works without further code. Textures that aren't colors (normals, roughness) are
asked for with `should_keep_stored_colors`, so no color conversion or alpha multiplication touches them. The model appears with its plain colors first, and
textures arrive one by one.

## What is shown instead of what we don't have

Each entry of `lacks` has a text for the user. One or two are shown in the window (`View.says`), and all in the information window (Ctrl+I).

| The file has | First version | Message |
|---|---|---|
| a required extension that changes how geometry is stored: `KHR_draco_mesh_compression`, `EXT_meshopt_compression` without uncompressed bytes | no picture | "Can't show this model: it's compressed with Draco, which isn't supported." |
| the same, not required (the file also has plain bytes) | the plain bytes | none |
| any other required extension we don't know | no picture. Guessing what it changes could show something wrong | "Can't show this model: it needs “NAME”, which isn't supported." |
| textures only as KTX2 (`KHR_texture_basisu`), WebP or AVIF where FFmpeg can't read them, required or not | the material's plain color | "3 textures aren't shown: KTX2 isn't supported." |
| a required `KHR_materials_*` other than unlit, or required `KHR_lights_punctual` | no picture, as for any required extension we don't have | names it |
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
 our process                         the models' card process (lua/gpu/gpu_process_start.lua)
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
  the windows' painter down, and the other way round. It's a second instance of `lua/linux/gpu_process.lua`, reached through one new function of
  `linux.system`. On Windows the same interface applies and nothing is built.
- **Which card:** the user allowed models on their card, and wants the app not to end if it fails. Which card the app uses is one setting for windows
  and models, which the card agent is building; this design only asks for "the card's process for models". If that says none, the software driver is
  taken, by Vulkan's device type (`VK_PHYSICAL_DEVICE_TYPE_CPU`), which `gpu/gpu_process_start.lua` checks when `is_software` is set [R].

### What changes in the card's files

Agreed in outline with the agent for drawing on the card (`a6a0a0f7087cf110f`): the shape is right, I make the changes on `models`, and they read
them before a merge.

1. **A picture of the kind "solid":** a color picture that has a depth picture of its own (32-bit float; a card without it draws everything but models). Nobody
   outside `vulkan_loader.lua` sees or names the depth; `vulkan_loader.lua` derives its layout and waits as for the others.
2. **A step "solid":** `{ discriminator = "solid", into, clear, draws = { { records, count, picture, blends, constants } } }`. One render pass with
   color and depth; triangles; depth compared and written, or only compared for see-through materials. Color and depth are emptied by one triangle
   over everything, and the back of a face is left out by the fragment shader, so neither clear values nor a cull mode had to be added to what can be said.
3. **Vertices are pulled from the records,** by `gl_VertexIndex`: the vertex shader reads the index and the attributes from the storage buffer that
   holds the file's bytes. So there's no vertex input state and no vertex or index buffer, and of Vulkan's calls only `vkCmdDraw` changes, from a
   fixed count of 4 to one that `vulkan_loader.lua` compares with the records' size. Push constants stay within 128 bytes: one word that says where the
   draw's table is.
4. **A second pair of shaders,** `data/shaders/solid.vert` and `solid.frag`, described by `lua/gpu/triangle_pipeline.lua` beside `gpu/interface.lua` and compiled
   and compared by `lua/gpu/from_khronos/shaders.lua`. They have no loops in step 1. Skinning has one that counts to 4, which `gpu/shader_termination.lua` accepts.
5. **Each new rule of Vulkan** that these calls bring gets its line in `data/vulkan/held`, read by hand, as `lua/gpu/from_khronos/rules.lua` demands. That is
   the main cost of this step.

**Textures have no sampler.** Pictures are read with `texelFetch` today, and there's no `VkSampler` [R]. Step 1 wraps (repeat, mirror, clamp) and
blends four texels by hand in the shader, and draws at twice the size against flicker. Step 2 adds smaller levels of each texture, packed by our
process into the same picture with a border of one texel, and chooses the level from the slope. Neither adds a call. A sampler with real mip levels
adds objects, a layout for each level and their rules; the card agent prefers it this way round, and so do I.

**Edges** are smoothed by drawing at twice the size and scaling down on the card with its `shrink` step, which writes the mean of each 2 × 2
(or 3 × 3) pixels. The factor is the setting `supersampling_per_axis` under `model` in the settings (1, 2 or 3; 2 is usual), with the actions "Smoother edges" and
"Rougher edges". The larger picture's pixels are in the count of each order as before, and the step has a count of its own
(`gpu.solid.shrink_cost`): it goes into the last order if it fits there, otherwise into orders of its own, in strips of as many rows as the card's
longest allows. The mean is taken of the stored values, which are sRGB colors multiplied with alpha over a picture emptied to nothing, so an edge
against nothing is the color times how much of the pixel is covered, and has no dark fringe. A picture that is drawn smaller to keep up while
turning isn't drawn larger for its edges. A view from the page is as smooth as the computer's setting says.

### Light and materials

**One light from one direction is a placeholder.** The user: "things like single point source e.g. seem arbitrary". Not built, and what would be less arbitrary:
the file's own lights (`KHR_lights_punctual`: directional, point and spot, with color, intensity and range, placed by nodes), used when a file has them;
and for a file without lights an environment, meaning light from a sky all around that also shows in reflections, which is what viewers of glTF agree on
(three.js's and Blender's default previews, the glTF sample viewer) and what step 2's materials need anyway. The settings for the one light would then apply only
where a file brings no lights, or go.

| Step 1 | Step 2 | Step 3 |
|---|---|---|
| base color, its texture, vertex colors; alpha as opaque, cut off, or blended; both sides or one; one light that comes from behind the viewer's shoulder, and light from all around | metalness and roughness, normal maps, occlusion, glow; a sky made by a formula for reflections; the file's own lights; instancing; smaller texture levels | animations, skins, shape keys, with the controls that films have |

- Colors of textures are sRGB and are made linear before the light is calculated, and the result goes back to sRGB.
- See-through parts are drawn after the solid ones, sorted by the distance of each primitive's middle. That is wrong where they pass through each
  other. Exact ways cost a second pass and aren't in this.
- The file's tangents are used if they're there. Otherwise step 2 gets them from the slope of the texture in each pixel.

## In the app

- **Choosing:** the Way `model` stands before `table` and `data` in `startup/viewers.lua`'s list. It takes a file whose first bytes are `glTF` and version 2,
  or whose name ends in `.gltf` and whose JSON has `asset.version`. A `.gltf` is taken by `data` as JSON today [R]; that stays reachable as "Show
  as text" and "Show as tree".
- **The page** is a `document` element with a `drawing` and its own `control`, as tables and trees have (`ui/grid_view.lua`) [R], because a
  `plane` has no report of a drag. The frame is drawn with `list:image`.
- **Frames only when something changed.** A new view asks the drawer for a frame. One order is on its way at a time, and the newest view replaces
  the one that waits. Nothing is drawn at rest, and nothing while the window is hidden. As a film does, the view keeps the last frames until the
  painter has let go of them.
- **At opening** the camera looks at the middle of all that is there, from the front and a little above, far enough to see all of it. If the file
  has cameras, the first is used, and "Camera" beside the window chooses another or "Free".
- **Turning:** dragging turns the model around its middle with up staying up. Shift and dragging, or the middle button, moves it. Zoom is what pictures
  have, toward the pointer: Ctrl++, Ctrl+-, Ctrl+0 and Ctrl+wheel, through `View.zoom` [R]. Each of these is a pointer binding that can be replaced
  (`pointer_bindings` in the settings, as for films), and the window still moves by its handle. The arrow keys turn it too, as actions with bindings, so that nothing needs
  a drag (WCAG 2.5.7). "Reset view" is an action and a visible button. All bindings are data in `default_configuration.lua`, like the others.
- **Flying:** while W, S, A or D is held the view moves forward, back, left or right, with Q down and E up (the scene's up), and three times as fast with Shift. Several keys add
  up, and a diagonal is as fast as a straight line. A second moves by 0.4 of the distance to the point that the view circles, so zooming in makes it slower and a room and a ring
  both move sensibly. The point that the view circles moves along, so dragging still turns around what is in front, also while flying. These are held bindings (`held = true` in
  `default_configuration.lua`, ids "fly forward" and so on, "fly faster" on Shift), which `key_bindings` can change like the others: `ui.input_bindings` tells the view when the key goes down and when it
  comes up (`View.hold`), from `key_up` and `modifier` of `window.window` and from keyup in a page. Losing the focus ends them all. In a page the keys count while the focus is in
  the model's view, and Tab leaves it as anywhere. With an orthographic camera forward and back change nothing that is seen.
- **Textures shown smaller than the file has them** (above `max_texture_size_pixels`, or halved to stay under `max_texture_memory_mebibytes`) are said in the line beside the
  name, with the size they have now ("1 texture downscaled to 64 px"), and not as a notice at every opening. Which ones, from what size to what, is in the lack's details for an
  information window, which models don't have yet. The page reduces textures on its own and doesn't say so yet.
- **Dragging a picture moves its window or drags the file** when all of it is visible [R]. On a model the drag turns it, and the file is dragged by its
  name beside the window. That differs from pictures, and the user hasn't seen it.
- **Background:** none, as for pictures ("i prefer transparent background"), and `transparent_picture_background` applies. Where nothing of the
  model is drawn, the pointer goes to what is behind the window, as for pictures (`click_through_empty_space`, on for models unless the settings say otherwise). With that
  off, the whole window is the model's, and a drag that turns it can begin on the empty space beside it. In a web page there is nothing behind, so it always can.
- **A model that isn't a file on a disk,** such as one in an archive, opens the same way, with its preview (the user: "hmm opening glb in zip no worky?").
  `model_3d.open_model` doesn't take a path but a `File`: `read`, `beside(names, …)` and `picture_beside(names, …)`. `pdog.model_files` makes one from a path
  (the reader gets the open file, and what the model names is read below its folder, links followed) or from a `files.file.File` that was reached by its
  address (`pdog.resource_file`): that one is read as a whole and handed to the reader as bytes, so only up to 256 MiB, and a `.gltf`'s buffers and
  textures are the entries beside it in the same archive, found by `file_at.beside`. Any Way can read a file and what is beside it like this; PDFs and
  database tables still need a path and don't open from an archive. A web page doesn't show the inside of an archive at all yet.
- **Avatars (VRM)** (the user: ".vrm/.vroid previews how hard"). A `.vrm` is a binary glTF with the extension `VRM` (version 0.x) or `VRMC_vrm` (1.0), so the
  model Way shows it like a `.glb`: tile, side preview, window, in an archive, in a web page. What differs:
  - *The front.* 0.x faces -Z, 1.0 faces +Z as glTF does. `Scene.front` is the angle around Y from +Z to the front, and the opening view stands
    before it (`camera.frame`), so both versions look at the viewer.
  - *MToon materials* (`VRMC_materials_mtoon`, or `"VRM/MToon"` in `materialProperties` of 0.x) are drawn in their base color and texture without
    light, the stand-in that the MToon specification allows. Not drawn: shade color, rim, matcap, outline. The shade color would need three more
    numbers in each draw's record, both shaders, the reader's transport and the page's types, and a faithful one a second texture per draw.
  - *Nothing moves:* expressions, spring bones, look-at and constraints are counted in the metadata ("Expressions: 12, not animated") and give no notice.
  - *Metadata* (Ctrl+I, and the search) is read by `lua/model_3d/vrm.lua`; [metadata.md](metadata.md) has it. A `.glb` that is an avatar gets "Show metadata"
    too: the window's own file is looked at once for that (its first 8 MiB), if it's on a disk.
  - *The tile* is the thumbnail that the avatar carries, if it has one, and the drawn model otherwise. Measured with a made-up avatar of 9 MB (58,000
    triangles, a 2048 px texture, a 1024 px thumbnail), drawn by the CPU: the thumbnail took about 0.1 s, drawing 0.85 to 1.1 s. The side preview and the
    window always draw. In a web page tiles are always drawn.
  - `.vroid` (a VRoid Studio project) isn't shown: see [questions.md](questions.md).
- **After a restart** the window has the same view: `out()` holds the camera, the scene and, later, the animation and its time.
- **If the file changes,** it's read again and the view stays (`View.looked`, `reload`).
- **If the card's process is lost,** the last frame stays, the window says so, and the next view starts a new one and sends the buffers again from
  the file.
- **Small previews** (`Way.small`): the same drawer at the side asked for, with the opening view, from files up to 64 MiB. The card's memory for it
  is given back at once. Previews are only kept in memory today [R], so a model is drawn again after each start; keeping them on disk is open for
  pictures as well (media.md, "Thumbnails").
- **A page in a browser** has the same Way. `model_3d/open_model.lua` opens a model by its path, and an Opener gives the Way its frames:
  `pdog/opening_models.lua` in windows, `lua/browser_client/opening_models.lua` in a page. The page has the camera and asks the computer for a
  picture of each view (`pdog/model_views.lua`), one at a time. A picture is a JPEG with the alpha as gray below the colors, and once the view rests, an
  exact PNG. A device can have 3 models open at once; one that nobody has looked at for 5 minutes is closed, and opened again by the next view. If
  only the model's file is shared, the files that it names aren't read. A WebGL drawer could take the place of the pictures behind the same Opener.

### Settings

In the settings, for all, per type (`appearance.by_type.model`) or per file (`appearance.by_path`), like the others. Each is also an action.

| | default |
|---|---|
| what draws models | the card that the app is set to use; which one that is, is one setting for windows and models, and the card agent's to build. Without a card or if it fails: a Vulkan driver on the processor, and the window says so |
| background (`behind`) | nothing |
| where the light comes from, how strong it and the light from around are | from behind the left shoulder, above |
| the camera at opening: the file's first, or free | the file's |
| the angle of view of the free camera | 45° |
| turning: up stays up, or free | up stays up |
| size at which it's drawn against rough edges | 2 |
| whether one side of faces is left out where the file allows it | yes |
| the limits above | as listed |
| whether an animation plays at opening (step 3) | no |

## In a web page: the browser draws the model

The first version drew every view on the computer and sent a picture for each turn. That went in as a taken default, and the user overturned it when
they saw it: "bandwidth AND latency????????", then "consider downscaling textures + progressive streaming idk". They had settled long before that
the page is a thin client that is "not fucking vnc". So in a page the browser draws the model, and turning it costs no round trip. What follows is the
design. **Built:** `lua/model_3d/sent.lua` (the two runs of bytes and the description), `lua/pdog/drawing_models.lua` (the computer's answers, by the
file), `lua/browser_client/opening_models.lua` (the page's side, WebGL 2, Lua compiled for the page) and `lua/model_3d/shading.lua` (the shading text that the
card's `solid.frag` and the browser's shader share). Seen in headless Chrome and Firefox with made-up models: a textured scene with a translucent
part, and a torus of a million triangles (24 MB in six pieces). A model with more geometry than `max_web_page_geometry_mebibytes` isn't loaded by itself: the page shows the computer's picture of it, says so above the picture, and
has the button "Load anyway" there; the menu has it too. The textures of one model stay under `max_web_page_texture_memory_mebibytes`; the largest are asked for smaller. The page asks
the computer for both (`limits` of `pdog.model_views`). A picture is drawn into a frame of the module's own (multisampled where
`supersampling_per_axis` is above 1) and copied to the canvas. Where the browser has `EXT_clip_control`, the depth is the card's: 32-bit floats, turned
around, no far end. Elsewhere it is WebGL's usual depth between a near and a far distance around the scene, and the nearest thousandth of the far
distance isn't drawn. Seen with pairs of surfaces 1e-3 to 1e-7 of the scene's size apart, from the opening view: Firefox tells four of the five
apart, as far as 32-bit floats go. Chrome's software renderer (SwiftShader) tells two apart, with either kind of depth and also in a bare canvas
without this module, so that is its own interpolation; Chrome on a real card wasn't tried. A model that isn't seen in the page for five seconds gives its context back
(`WEBGL_lose_context`) and asks for everything again when it's seen, which is also what happens after a context is lost otherwise; seen in Chrome by
hiding the canvas and showing it again.
What a browser can't take as stored is left out and said: a stride above 255, indices that aren't one after the other, and indices that could have the
value that restarts a strip.

**What the device gets.** "What a device may see it may keep" is settled, so the model's data is sent. Three kinds of answer, all reads, addressed
by the file and its hash so that a browser keeps them and nothing stays open on the computer:

- *The description* (JSON, small): the box around the scene, the cameras, what is lacking, the materials as the drawer understands them, the node
  matrices (folded as `on_card.fold` does), and for each draw where its attributes and indices lie in the pieces, with their kind, stride and count.
- *Geometry in pieces* of a few MiB: the ranges of the file's buffers that the shown primitives use, as they are stored. glTF's views are what
  `vertexAttribPointer` and `drawElements` take (kind, parts, normalized, stride, offset; 8-, 16- and 32-bit indices), so the computer converts
  nothing and the page reads no single number. What the reader's check found damaged is left out, as on the card. Not sent: what no shown primitive
  uses, and anything else in the file.
- *Textures*, decoded and scaled down on the computer and encoded again (JPEG, or PNG where there is alpha) so the browser decodes them itself: first
  all of them at 64 pixels in one answer, then each at the size this device can show, which is the least of `max_texture_size_pixels`, the device's
  `MAX_TEXTURE_SIZE` and twice the longer side of its view, under a total as `max_texture_memory_mebibytes` gives one on the computer.

**In which order it arrives.** The tile's picture of the model (the small preview, which the page has) stands in the window at once. Then the
description, then the pieces of the draws that are largest in the opening view first, and the model is turnable as soon as the first draw is
whole; then the small textures, then the larger ones. A coarse stand-in for a single huge mesh (made by merging vertices on a grid) is not in
this design: it is a second thing to build and keep right, and is only worth it if large models turn out to feel slow. That is the user's to say.

**What the computer holds, and what preparing costs.** After reading, the computer has the Scene (tables from the file's description) and which
primitives are sound; the buffers stay in the file and are read by range. The description and the check are kept by the file's hash. Pieces cost a
read of the file. Textures cost a decode and an encode each, in the locked process that decodes pictures today, and are kept like small previews.

**One drawer or two.** Two ways to the pixels, one of everything else. Shared: reading and checking the file, the Scene, the bounds and the fold,
the camera (`model_3d/camera.lua`) and the Way with its pointer handling and settings (`viewers/model.lua`), both of which already run in the page, and
how a material is understood. The shading (light, colors, alpha) is one piece of GLSL that both fragment shaders include. Unavoidably twice: the
calls (Vulkan orders, WebGL calls) and how a vertex is fetched (the card's shader pulls it from a storage buffer, which WebGL 2 doesn't have; the
browser uses attributes). Not needed in the browser: the count that keeps an order short on the user's card, since a browser guards its own
graphics process. Different in the browser: textures are sampled with the browser's own samplers and smaller levels; edges are smoothed by its
multisampling (4 samples where `supersampling_per_axis` is above 1); and depth is turned around only where the browser offers
`EXT_clip_control`, otherwise near and far are fitted to the scene as the card did before.

**WebGL 2 is the floor.** 32-bit indices, textures of any size with smaller levels, sRGB textures, multisampling and the shader language's
derivatives are all part of it, and every current browser has it. Where there is none, or the context can't be made, the page shows a picture.

**A weak device.** Next to nothing is known about a device beforehand, so the page measures: it begins with what arrives first and times its
frames. While a frame takes long it draws smaller during turning, as the Way already does. Limits of its own, lower than the computer's: geometry
above a limit isn't loaded, and the window shows a still picture from the computer and says so ("This model is too large to turn on this device.
This is a picture of it.") with a way to load it anyway. Contexts are few (a browser drops the oldest beyond about 16, and a phone drops them in
the background): a hidden window lets go of its context, and a lost one is filled again from what the browser kept of the answers.

**Small previews and tiles** in a page stay still pictures from the computer.

**Not in this design:** moving parts. The matrices are sent folded, so an animation would need them sent differently.

**Who builds what:** the page gets typed arrays and fetching an answer as bytes from the page's side first (they are missing in the Lua that is
compiled for the page); the WebGL part is then a Lua module of the page with its GLSL as a text, and no JavaScript file is added.

## What a model with a million triangles costs

A closed mesh has about half as many vertices as triangles; I take 600,000, each with position, normal and one texture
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

**Time,** measured on 2026-12-27 with a made-up torus of 1,002,528 triangles (502,681 vertices, 32-bit indices, one texture), each frame with reading it
back, in a process limited to four cores. `lavapipe` is Mesa's software driver; the built-in graphics is that of a Ryzen 9 9900X (two compute units,
which the user wants taken as a model of a constrained computer).

| One frame | lavapipe, 4 cores | built-in graphics |
|---|---|---|
| a million triangles at 1920×1080 | 145 to 180 ms | 10 to 13 ms |
| a million triangles at 3840×2160 | 230 to 250 ms | 25 to 30 ms |
| a million triangles at 480×270 | 95 to 125 ms | |
| the same without indices (3 million vertices, 96 MB) at 1920×1080 | 130 to 175 ms | |
| 100,000 triangles at 1920×1080 | 58 to 65 ms | 5 to 8 ms |
| the first frame, in which the driver compiles the shaders | 100 to 200 ms more | 10 to 60 ms more |

| Besides | |
|---|---|
| making the records in LuaJIT and handing 28 MB to the card | 35 ms + 4 to 8 ms |
| **reading a frame back** inside the card's process, 1920×1080 and 3840×2160 | 0.6 to 1.7 ms and 2.8 ms on lavapipe. Then the pixels are written to shared memory and read from it by our process, 0.3 to 0.7 ms each way at 1920×1080 (media.md). **So 2 to 3 ms a frame at 1920×1080** |
| starting the reader's process | 27 ms (media.md) |
| checking 3 million indices and 500,000 positions in our process | 10 to 30 ms [E] |
| a small preview, all together | 0.3 s on lavapipe [E], from the numbers above |

**What follows:**

- **The software driver turns a million triangles at 4 to 7 frames a second, the built-in graphics at 60 and more.** About 100 ms of lavapipe's frame is
  the vertex stage, which a smaller picture doesn't shorten.
- **While the model turns, it's drawn at a smaller size** if the last frame took longer than the time between two of the screen's, and at the full
  size when the pointer rests, as letters are soft while they move and sharp at rest (screens.md, section 7). On lavapipe that is the difference between 240 ms
  (twice the size, for smooth edges) and 100 ms for a million triangles; on a card it's rarely needed. The window never waits for a frame: one order is
  on its way, the newest view replaces the one that waits, and the last frame stays on the screen meanwhile.
- **Real indices** (`vkCmdDrawIndexed`): the card reads the indices of a triangle list itself where they are 16 or 32 bits each, lie one after the
  other at a multiple of their size, and, with 32 bits, the primitive has at most 2^24 vertices (Vulkan promises no larger index without
  `fullDrawIndexUint32`). The records' buffer is the index buffer too, so nothing is copied. Strips, fans, 8-bit indices and the rest go through the
  shader's lookup as before. A driver can then calculate a vertex once for the triangles that share it: on lavapipe the torus takes 72 to 81 ms per
  picture with it at 800x600 and 102 to 116 without, and on the built-in graphics 6 ms and 8 to 10 (two alternating runs each; no order took longer than
  its count). The limit counts an indexed draw like any other, one vertex per index.
- **The measured model is far from the 6 s** after which an order counts as hung, but a file can be made that isn't: the same mesh under many
  nodes, or large triangles behind each other. So a frame is split into several orders ("In which order", step 3).
- **Reading back isn't needed where the window is painted on the same card.** The drawer's result is `{ image, picture }`: the pixels, and the number of
  the picture on the card. A painter on the same card's process can show the picture and skip the 2 to 3 ms and the copy; today models have a process of
  their own, and a picture can't pass between two. When the window's painter is the card, the model should be drawn in that process. That needs the
  time limit of an order to be per order and not for the whole process, which is the card agent's to say.
- A drawer on the processor in Lua would be slower than lavapipe, which compiles shaders to machine code for all cores. It's for machines without
  any Vulkan, and stays in the backlog as the user allowed.

**Asymptotics:** loading is linear in the bytes of the file, once. A frame is linear in the triangles drawn; nothing is done per triangle in Lua,
and per frame our process only writes the matrices of the nodes. Nodes that didn't move keep theirs. Leaving out what the camera doesn't see would
make a frame depend on what is seen; each primitive has its box for that, and it isn't in step 1.

## In which order

1. **The reader and the `Scene`.** *Built.* The description is read in a locked process (`lua/model_3d/sandboxed_model_reader.lua`, asked by `lua/model_3d/model_reader.lua`),
   which hands the Scene over as numbers and bytes in a fixed order (`lua/model_3d/scene_serialization.lua`); the app's side checks every one of them again. The
   process ends when it has answered: the file's bytes are read by the app from its own open file, copied, and only then checked.
2. **The step "solid",** into memory. *Built and measured* (above); Khronos' validation layers, with synchronization, were silent on lavapipe.
3. **The drawer and the Way.** *Built, up to a model that opens in a window and is turned, moved and zoomed;* tried in a private compositor on
   lavapipe with a model written by a script and one exported by Godot. What there is:
   - `lua/model_3d/drawing.lua` says what a drawer is; `lua/model_3d/card_drawer.lua` is the one for the card, with `lua/model_3d/gpu_scene.lua` (the
     records) and `lua/model_3d/card_writer.lua` (its orders). `lua/model_3d/camera.lua` has the view.
   - `lua/linux/model_support.lua` starts the reader and a card process that is only for models, on the card that the setting for windows names, and
     with "none" on the driver that calculates on the processor.
   - `lua/pdog/viewers/model.lua` is the Way. Its drags are bindings: "zoom view" on `content:wheel` (toward the pointer, as Ctrl+wheel does on every thing), "turn view" on `content:drag`, "pan view" on `content:shift+drag` and
     `content:middle+drag` (`Around.drag_of`). Reset view, the turns by keys and the file's cameras are actions and a chooser like any other.

   **A frame is drawn in several orders** (`lua/model_3d/card_drawer.lua`), so that none stays on a card for long: an order that runs into
   the kernel's timeout resets the card for every program on it, and ending the process doesn't take the order back. The first order
   empties the picture, the depth stays with the picture between them, and the last one reads it back. A large draw is made in parts (the
   constant `first` of `gpu.triangle_pipeline`).

   **An order has a strict limit of 50 ms on a card.** What a triangle costs depends on how many pixels it covers, so every draw is counted before it's sent, at the highest
   cost of a fragment and of a vertex (`gpu.triangle_pipeline`'s `cost`). Those costs are measured on the card when the process for models starts (`lua/gpu/triangle_cost_benchmark.lua`):
   each fragment is lit, blended and reads four texels that aren't in a cache, each vertex reads its attributes from elsewhere in 128 MB, and each triangle covers a pixel or
   two. The start takes 0.2 s with it on the built-in graphics and 0.5 s on the software driver. `lua/model_3d/frame_batches.lua` fills an order until the sum reaches the limit;
   `lua/gpu/vulkan_device.lua` calculates the sum again and refuses an order above it. What isn't in the sum is emptying and reading the picture, which depends on its size alone, and what
   other programs do on the card. A picture that isn't done after 10 s is given up, and the window says that the model takes too long to draw.

   **How many fragments a draw can have at most** has two limits, and the smaller one counts:
   - Each triangle covers at most the draw's scissor rectangle, which comes from a box around every 128 triangles. The card enforces it.
   - `scene.check_primitive` calculates the box from the same bytes that are drawn, and with it the sum of the triangles' areas and perimeters. On the screen, a length within the box
     grows at most by the largest derivative of the projection there, and an area by its square. A triangle of area A and perimeter P touches 2x2 blocks of at most
     A + 2√2 P + 8π pixels; P counts twice for the edges that clipping adds. Where the box reaches behind the viewer, only the rectangle counts.
     This sum is calculated in the app's process (`lua/model_3d/frame_batches.lua`) and the card's process takes it as given, so the limit is as strict as that arithmetic.
   - The app calculates with 64-bit numbers and the card finds each corner with 32-bit ones. Far from the origin the card's corners land on a coarse grid, so a triangle
     that is small in the file can be large on the card: 0.02-unit triangles in a node moved by 2^26 were drawn 500 pixels wide. So `frame_batches.lua` works out how far a corner
     can be off on the screen (2^-20 of the sizes of everything that's added up for it), widens the rectangle and each triangle by that, and where it's half of the
     distance to the viewer or more, lets only the whole picture's rectangle count. For ordinary models that is a few thousandths of a pixel.
     At the ends of a 32-bit number's range the card may make a number 0 (below 2^-126) or infinite (above 2^127) that is neither here: where a product can be
     above 2^100, only the whole picture's rectangle counts, and 2^-119 of the largest product is added to how far a corner can be off.
     A file made for it (20,000 such triangles) is drawn in 527 to 541 orders on the built-in graphics, 214 to 467 ms per picture, the longest order 36 ms.
   - Before a node's matrix gets 32 bits it's moved to the scene's middle and scaled by a power of two to a size between 1 and 2 (`on_card.fold`), and to_screen and the
     eye are converted to match in 64 bits. A node that is 2^26 from the origin then draws like the same scene at the origin; before, its corners landed on steps of 8.
   - A scene smaller than 2^-100, or with a draw that reaches beyond 2^100, isn't drawn (`pieces.check`): the window says that it's too small or too large for a graphics
     card to draw. There the file's own 32-bit numbers are at their end, and the fold can't help.
   - **Depth** is a 32-bit float and turned around: 1 at the nearest that is drawn, toward 0 far away, with no far end (`cameras.project` writes clip z as the constant
     `near`, the card compares with GREATER and empties to 0). It tells distances apart by about 6e-8 of themselves everywhere. The usual way round lost that once the
     viewer was inside the scene's sphere (near / far was 1e-5, so the far end could tell apart only 0.6 % of its distance), and when zoomed out the 32-bit matrix lost
     bits to a subtraction. Seen with pairs of surfaces 1e-3 to 1e-7 of the scene's size apart, zoomed in: before, the nearer one was lost in the other; after, not.
     Two surfaces that a file puts at exactly the same place still fight, and the card interpolates depth over a triangle, so a very long one near the viewer is less exact.

   With the rectangles alone, a torus with a million triangles was counted as 2.8 s, since its runs of 128 are long and thin, and took 237 to 293 ms per picture in 43 to 45 orders on the built-in graphics.
   Now it takes 5 to 6 ms (median; 90 % within 9) in 2 to 5 orders, the longest 2.8 ms, and a scene with 20 draws 2.5 ms in 1 to 3 orders (800x600, while turning, two runs of 30 pictures; one picture took 57 ms). A triangle that alone is above the limit is drawn once for each part of its rectangle.

   **Smooth edges:** a "shrink" step (`gpu/vulkan_device.lua`, `solid_shrink.frag`) makes a picture that was drawn 2 or 3 times as large into one of the wanted size, each pixel the mean of 2x2 or 3x3.
   It's the mean of the stored values, which are multiplied by their alpha, so an edge against nothing doesn't get darker. Like windows and the compositor, it mixes the encoded colors, not linear light.
   Its time is part of the count (`solid.shrink_cost`), which is far above the real one: for 4096x4096 pixels 11 ms are counted, and the built-in graphics takes about 1 ms.

   **On the software driver** nothing resets anything, so an order has no strict limit: it's filled so that it takes about 50 ms, by how long the last one took. The torus takes 80 to 88 ms there (median; 90 % within 111).
   Models are drawn on the card that draws windows, and by the software driver if none does; `MODELS_ON` in the environment names another for trials.
   With both allowances and windows on the built-in graphics by `graphics_card` (800x600, three short runs): the scene with 20 draws 2 to 3 ms per picture in one order, the torus 6 to 7 ms in 4 orders, the longest order 9 ms.

   **"Strict" means 50 ms times the error of the estimate,** which was put at 10 to 20 in a review before small triangles and more memory were measured. The kernel resets a card after 10 s.
   The card is measured once, and may be clocked down or hot later. Uploading a texture, and emptying and reading the picture, aren't in the sum, so a picture and a texture have at most 8192 x 8192 pixels
   (`MOST_PIXELS` in `lua/model_3d/card_drawer.lua`); a larger texture is left out, and the window says so.

   Small previews in folders are built too. Orthographic cameras of the file are in the chooser, shown by their height (`ymag`). Settings of its own are in the settings under `model` (the light, the camera's field of view, opening at the file's camera, supersampling; `Model` in `lua/pdog/settings_schema.lua` has them, with their defaults). The limits on memory and time are `model_limits` of the settings. Each setting under `model` has actions (`model_light_stronger` and the like in `lua/pdog/default_configuration.lua`). Not there yet: turning freely, smoothing; a message
   while a large model is read and checked. Known costs that grow with the model, to be taken away before large models are comfortable:
   - each frame's order names every draw again with the camera's numbers (31 numbers a draw);
   - the records go to the card a second time when the textures have arrived, since a draw's table says how large its texture is;
   - a file beside a `.gltf` is read in one piece, during which the window waits;
   - the reader's process needs about 35 times the description's size in memory: 512 MiB are enough for about 13 MB of JSON.
4. Then materials (step 2 of "Light and materials"), then animations and skins.

## Open

**Answered** by the user: the app may draw models on a real card; if the card fails, the model is drawn another way or the app
says so. Dragging turns the model, "makes sense, how pan though": Shift and dragging or the middle button. Models with textures we can't read are shown
in plain colors with a message. Draco, meshopt and KTX2 aren't read for now, and no C++ is vendored for them.

**For the user:**

1. **How it looks:** the light, the background and the opening view are to be tried, not read. Nothing can be tried yet.

**For other agents:**

- `a6a0a0f7087cf110f` reads the changes to `lua/gpu/vulkan_device.lua`, `lua/gpu/command_protocol.lua`, `lua/gpu/spirv.lua`, `lua/gpu/from_khronos/` and `data/vulkan/held` before a merge. In
  `held`, 22 rules that were "constant" now rest on `vulkan_loader.lua` or on the calls at the start. They were found by searching the constant rules for depth,
  aspect and layout words, not by reading all 1,800 again, and `rules.lua` wasn't run with the layers' source. The same agent is changing how an order's
  bytes travel and which card is used, on `fonts`; this branch leaves both alone.
- `a73b444c073794419` owns windows and controls, and is changing `default_configuration.lua` and `start.lua`'s list. The Way adds entries to both and an id to the look's
  types. Not asked yet, as the Way isn't begun.

**Not known:**

- A real card other than the built-in graphics of one Ryzen 9900X, and any card of another maker.
- A window drawn with `DRAWS_ON=software` since `vulkan_loader.lua` changed. Its passes and pipelines say the same as before, through fields that were constants.
- How fast `web/json.lua` is without LuaJIT's compiler, for a `.gltf` that has its buffers as base64 in the JSON.
- Focus of a `document` element that takes keys.
