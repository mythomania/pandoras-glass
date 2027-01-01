# Image metadata

The user asked: "what about image metadata", pointing to `~/git/silliest/src/slices/image-gen-tools` (sd-webui, ComfyUI, NovelAI, stealth bits) and `chatbot-tools` (character cards in PNG). Everything else here was concluded by an LLM and may be wrong.

There are four features: show it, copy a value of it, keep it when a cropped image is saved, and save a copy without it. Editing metadata isn't planned.

## Reading

`lua/image/metadata/` works in two steps, each with a list that others can be added to:

1. **Containers** (`containers.lua`) find metadata in a file and return it as **blocks**: EXIF, XMP, IPTC, color profile, text with a keyword, or something unknown with its name and size. There is one for each of PNG, JPEG, WebP, GIF, TIFF, and HEIC and AVIF.
2. **Readers** (in `interpreting.lua`) turn blocks into named values. Each gets all blocks and adds a section for what it recognizes: sd-webui, ComfyUI, NovelAI, character cards, then what cameras and editors write. Text that no reader recognizes is shown as it is. Programs that generate images are a list of their own, in `ai_generator_metadata.lua`.

| Source | Where it's found |
|---|---|
| EXIF | JPEG APP1, PNG `eXIf`, WebP `EXIF`, TIFF tags, HEIC and AVIF items |
| XMP | JPEG APP1 (also extended), PNG `iTXt`, WebP `XMP `, TIFF tag 700, GIF extension, HEIC and AVIF items |
| IPTC | JPEG APP13, TIFF tag 33723 |
| PNG text | `tEXt`, `zTXt`, `iTXt`, ImageMagick's "Raw profile type …", and `PNGC` in WebP |
| Comments | JPEG COM, GIF |
| sd-webui | PNG text `parameters`, EXIF UserComment, stealth |
| ComfyUI | PNG text `prompt` and `workflow`, and EXIF tags that begin with these words, as in its WebP files |
| NovelAI | PNG text, stealth |
| Character cards | PNG text `chara` and `ccv3` |

**Security.** Files come from strangers. The parsers are our own Lua code on strings, as for ZIP and tar (interfaces.md), so a malicious file can't corrupt memory and no sandboxed process is needed. Every read checks bounds, and there are limits for the number of blocks and tags, nesting, and the size of decompressed text (16 MB). An error affects only the block it's in, which is listed under "Not read" with the reason.

**Stealth metadata** is in the lowest bits of the pixels, so the image has to be decoded, which happens in the sandboxed process of `image.image_reader`, with `should_keep_stored_colors` for the exact values. It's only done when metadata is asked for and the format is lossless (PNG, lossless WebP, TIFF). First only the columns with the 15-byte signature are fetched, then only the columns with data.

**Krita and OpenRaster files** (docs/media.md, "Files with a flattened image inside") have their facts in XML inside the zip. `image.metadata.image_metadata` gets `flattened` and asks it when a file begins as one of them. Shown: the document (title, subject, description, keywords, author, license, when it was made and changed, editing time), the image (resolution, color model, bit depth, profile, software), and the layers as a tree, each a line with its kind, whether it's visible, its opacity and its blend mode. `description` (also the title), `keywords`, `author`, `software`, `width_px` and `height_px` become properties. XML that can't be read is said under "Not read", and the image still shows.

## Showing

"Show metadata" (Alt+Enter or Ctrl+I) in the menu and the command palette opens a window with the metadata as a tree, the same view that JSON files have. It's a window of its own, so that a prompt can be read beside its image. It's also available for images in a folder.

- The tree shows JSON that is made from the metadata: first what people look for (prompt, camera, date taken, location, description), then everything that the file contains, by source.
- Values are written for people: `1/250 s`, `f/2.8`, `Jul 4, 2024 18:30:05`.
- Texts are shown whole and wrapped. Ctrl+C or "Copy value" copies the plain value.
- It's view only, follows changes of the file, and comes back after a restart.
- A ComfyUI workflow can also be shown as a graph (below).

## Graphs

The user's own tool shows a ComfyUI image in tabs: the most important values, the workflow as a graph, its nodes as lists, and the JSON. Here the tree has the values and the JSON, and the graph is another view of the same data.

- **What it shows:** nodes with their title, inputs, outputs and values; links in the color of their type; groups; which nodes are muted, bypassed or collapsed. Positions, sizes and colors are those of the workflow.
- **Where:** in every window that shows JSON, so for metadata and for workflow files. Ctrl+T goes from the tree to the graph, if the data has one, then to the text, then back. "Show as graph" is in the menu too. If there are several graphs, such as a workflow and a subgraph in it, it's the one that contains the selected entry.
- **Beside the graph** is an outline: a line for each node, which opens to its inputs, outputs and values. Long texts are whole there. Selecting a node in one selects it in the other. Ctrl+C copies a value or the values of a node, Enter on an input goes to the node it comes from, and Ctrl+F searches titles, types and values.
- **Moving and zooming** are those of `ui.zoomable_plane`, as for images: drag, Ctrl+wheel, touchpad, Ctrl++ and Ctrl+-, and +, - and 0 when the graph has the focus. The lens draws the graph anew at its scale, so text in it is sharp.
- **View only.** Changes are made in the tree or the text.

| Part | Does |
|---|---|
| `lua/graphs/graph.lua` | the value: nodes, ports, values, links, groups. `graph.new` takes what a reader found and makes it safe (below). It knows nothing about ComfyUI |
| `lua/graphs/comfyui.lua` | a reader: from a workflow, a subgraph, or a prompt (the nodes that were run) to a graph |
| `lua/graphs/layered.lua` | positions for nodes without any: columns in the direction of the links, ordered by where their links come from |
| `lua/graphs/drawing.lua` | draws the visible part at a scale (`large` of `ui.window_renderer`) |
| `lua/pdog/graph_view.lua` | the page: plane, outline, search, copying |

A second format needs only another reader in the list of `lua/pdog/graph_view.lua`.

**Only what is visible is drawn.** Nodes and links are found with `draw.bounding_box_index`. Text is only laid out where it's large enough to be read, and parts of a node that would be smaller than a few pixels are left out. So the work depends on what is visible, not on the size of the workflow.

**Workflows come from strangers,** so `graph.new` assumes nothing:

- A position that isn't a finite number, or is far away from most others (100,000 units), counts as none. Such nodes are laid out below the rest.
- A size that isn't a finite number, or is larger than 4000 by 8000, counts as none. A node is at least as large as its ports.
- Links to nodes or ports that don't exist are left out. Links in a circle are drawn, and the layout ignores the one that closes the circle.
- There are limits for nodes, links, ports, values and groups. If something is left out for that, a line above the graph says so.
- Two nodes with the same ID: links go to the first.

**A prompt without a workflow** has the names of its values, but no positions and no names of outputs, so its nodes are laid out, and an output is called by its number.

Not built: the graph in the browser (`page/`), where the tree is shown instead, and opening the inside of a subgraph from its node. It's in the tree under `definitions`: with an entry in there selected, Ctrl+T shows that graph.

## Keeping

Before this, cropping lost all metadata: "Save a copy" wrote a PNG without it, with 8 bits per channel in sRGB.

Now a cropped image (`cropping.lua`) keeps EXIF, XMP, texts, IPTC and the color profile. Changed or removed, because it's no longer true:

- orientation (already applied), dimensions, the subject area and face regions
- Content Credentials (C2PA), whose signature wouldn't match any more, and the modification time of a PNG

**What was cropped off must not stay in the file.** People often crop to remove something, and metadata can contain a picture of the original. So the new file only gets what is known to be harmless:

- EXIF is made anew from four lists (image, camera, location, interoperability). Thumbnails, previews and other pages aren't in it, nor is anything that no tag leads to.
- The maker note is always left out. Its formats are undocumented, so it can't be told whether a preview is in it. What is lost with it is, for example, the shutter count.
- XMP loses thumbnails, depth maps, gain maps, what describes a motion photo, and extended XMP.
- Of IPTC and Photoshop data, only the IPTC fields that describe the image are kept, without the preview.
- Texts lose any run of more than 1000 letters and digits, which is how Base64 looks. Some ComfyUI nodes have images in the prompt. The rest of the text stays, and stays valid JSON.
- Anything unknown with more than 1000 bytes is left out.
- Images and videos behind the image (MPF, gain maps, motion photos) are never copied.

What is left out for this reason, or because it is damaged, is said before the file is replaced: "Save" then asks "Replace “name”?" and lists it. If nothing is lost, it doesn't ask. The original goes to the trash either way. "Save a copy" doesn't ask, because the original stays, and lists it afterwards.

Cropping destroys stealth metadata, so its text is stored as PNG text with the same names.

### Pixels

An edited image, which is cropped or has a drawing on it, keeps the format of the file if that is PNG or JPEG, with its bit depth and color profile (`image_cropper.lua`).

| Format | Edited, it is | Lost | "Save" |
|---|---|---|---|
| PNG | a PNG with the same pixels, 8 or 16 bits, gray or color, transparency, color profile. Encoded again, but without loss | palette, interlacing, suggested background | yes |
| Animated PNG | a PNG of the first frame | the other frames | no |
| JPEG, if the area begins at a block on the left and at the top | a JPEG with the same blocks (`jpeg_crop.lua`, the same result as `jpegtran -crop`). Only those that something is drawn on are encoded again | nothing, but for those blocks | yes |
| JPEG, any other area | a JPEG that is encoded again (`jpeg_reencoding.lua`) | a little quality; CMYK becomes RGB | yes |
| TIFF, WebP, HEIC, AVIF | a PNG of the decoded pixels, with 16 bits if the file has more than 8 | floating point is rounded to 16 bits, CMYK becomes RGB | no |
| GIF | a PNG of the first frame | the other frames | no |

- **Edges are where they were dragged to.** With Ctrl held, those of a JPEG go to the nearest blocks, 8 or 16 pixels depending on the file, so that they are copied.
- **Why the left and top edge decide:** the first block of a JPEG is always in its corner, and nothing in the file can move it (T.81, A.2). If an area begins inside of a block, all of its blocks would be others than those in the file, not only those at the edge, so all of them would have to be encoded again, which changes them a little even with the same quantization tables. On the right and at the bottom the last block can be partly outside of the image. With a turned image, these are the edges as they are stored; it keeps its orientation tag.
- **How it's encoded again:** with the quantization tables, the resolution of the colors, the color space and the orientation tag of the file, so its quality and its size per pixel stay about the same. `edited_jpeg_quality` in the settings, 1 to 100, takes the usual tables at that quality instead, if the image is encoded again as a whole. Blocks that are copied, and those drawn on between them, always have the tables of the file. With a drawing on a gray image, it gets colors, and its profile for gray is removed.
- **PNG is still there** as "Convert…" to PNG, which doesn't change any pixel that isn't drawn on.
- **What stays hidden:** those last blocks contain up to 7 pixels beyond the edge, or a few more in the colors, if these have a lower resolution. A program made for it can show them. So the app says so before the file is replaced, and "Save a copy without metadata" encodes these last blocks again, without the hidden pixels. Blocks that are completely outside are emptied. With Ctrl, nothing is hidden.
- **Colors at the edge:** if they have a lower resolution than the brightness, programs calculate the outermost pixels from fewer neighbors than before. The data is the same.
- **JPEGs with arithmetic coding, and some in CMYK,** can't be opened, as FFmpeg doesn't decode them.
- **The clipboard and dragging to other programs** always get a PNG.
- Lossy WebP, HEIC and AVIF predict each block from its neighbors, so they can't be cropped without encoding them again.

## Removing

"Save a copy without metadata" (`remove_metadata.lua`) writes a new file beside the original, which can be undone. The original isn't changed. If the image is cropped, the copy is of what is seen, as under Pixels. The pixels aren't encoded again, except as noted below.

| Format | Kept | Everything else is removed |
|---|---|---|
| PNG | pixels, animation, transparency, colors, pixel density | texts, EXIF, time, unknown chunks, data after the end |
| JPEG | pixels, color profile, Adobe color marker | EXIF, XMP, IPTC, comments, thumbnails, other segments, data after the end (such as the video of a motion photo, or an HDR gain map) |
| WebP | pixels, animation, color profile | EXIF, XMP, unknown chunks |
| GIF | frames, repeat count, color profile | comments, XMP, other extensions |
| TIFF | the tags that describe the pixels, color profile | all other tags. Their data is overwritten with zeros |
| HEIC, AVIF | all images in it | EXIF and XMP are overwritten in place |

- **Orientation** is kept: if it isn't the usual one, a new EXIF block with only the orientation is written.
- **Stealth metadata:** if the signature is found, the pixels are decoded, the bits are cleared, and the result is written as a PNG. No color changes by more than 1 of 255. This doesn't work for animated images, which fail with that reason.
- **Afterwards the new file is read again.** If any metadata is found in it, or it isn't an image of the same size, nothing is saved.
- A message says what was removed, such as "Removed: location, camera, prompt".
- **Not covered:** what can be seen in the image, watermarks in the pixels, and other ways of hiding data in them.

- An image from a camera set to Adobe RGB may say so only in EXIF. The app doesn't use that, and other programs may show the copy with slightly different colors.

## Finding

Metadata fits finding.md without changes to it: it becomes properties of the file, and the same conditions work on them. The command palette finds images by it. The search in a shared folder, in the browser, doesn't, because its results would tell others what is in the metadata.

| Property | Kind | Typed as |
|---|---|---|
| `taken_at` | time | `taken:2024`, `taken:2024-07`, `taken:2024-07-04`, `taken:2024-06..2024-08`, `taken:2024..` |
| `camera`, `lens` | text | `camera:x100` |
| `prompt`, `model` | text | `prompt:"golden hour"` |
| `description` (also the title), `keywords`, `author`, `software` | text | `keywords:sea` |

- **Words without a name** are searched in all of these, as in names and texts. `camera:` alone finds everything that has a camera.
- **`lua/pdog/search_query.lua`** turns what was typed into conditions.
- **`PropertyReader`** (`lua/files/file_search.lua`) has a function from a file to its properties, beside `ReadText`, and a version. `reading.properties` implements it for images.
- **Only parts of a file are read** (`metadata_segments.lua`): usually its first 64 KB, and for PNG the last 64 KB as well. TIFF, HEIC, AVIF and GIF are read whole, up to 32 MB.
- **With an index,** a file is only read again if its size or time changed, or the version of the `PropertyReader`. The palette doesn't use an index yet, so each search reads the images in the opened folders whose names don't match.
- **Metadata hidden in the pixels isn't searched,** because every image would have to be decoded.
- **Negative prompts aren't searched.** They say what isn't in the picture, and many contain the same words.
- **The date taken is the camera's clock,** without a time zone, as most cameras don't store one.

Not built: conditions for the location, character cards, and these conditions in the filter of a folder's window, which only knows what the folder's listing says.

## Questions for the user, with the default that is built

Those about cropping are in `docs/questions.md`.

- Does metadata open in a window of its own or in the image's window? Default: its own.
- Should saving a crop keep the location? Default: yes, it keeps everything that is still true.

## Model weights and programs

The user asked: "ooh gguf/safetensors metadata readers?" and "exe metadata reading?". Everything else here was concluded by an LLM and may be wrong.

These files have no view of their own, so opening one shows what its headers say, as the same tree that image metadata has (`lua/pdog/viewers/file_header.lua`, which hands JSON to the Way for data files). "Show metadata" (Ctrl+I) opens the same for a file in a folder, and for a program that another Way shows, such as one that is also an archive. The facts come first, in the format's own terms, then everything else. A list is one folded row with its count. A list of records ("Tensors", "Sections") becomes a sortable table with "Show as table".

| Format | Read by | Facts | Then |
|---|---|---|---|
| GGUF, versions 1 to 3, either byte order | `lua/model_weights/gguf.lua` | format, name, architecture, base model, parameters (from the shapes), quantization (`general.file_type`), context length, tensor data | every key-value pair in the file's order, and the tensors with type, shape, parameters and bytes |
| safetensors | `lua/model_weights/safetensors.lua` | format, name, architecture, base model, parameters, data type, network rank and alpha, resolution, tensor data (from `modelspec.…` and sd-scripts' `ss_…`) | `__metadata__`, where a value that is JSON in a text is a subtree, and the tensors |
| ELF | `lua/executable_files/elf.lua` | class and byte order, type, machine, OS ABI, static or dynamic, interpreter and whether this computer has it, SONAME, needed libraries, RPATH, RUNPATH, build ID, stripped, debug info | sections |
| PE (.exe, .dll, .sys) | `lua/executable_files/pe.lua` | PE32 or PE32+, executable or DLL, machine, subsystem, timestamp, description, product, company, original file name, copyright, file and product version, signed by and the certificate's issuer, .NET runtime, requested execution level | the version resource in each language, imported and delay-loaded libraries, the library's name and export count, sections, the manifest |

- **VRM avatars** (`lua/model_3d/vrm.lua`, shown by the same `facts` Way; the model itself is shown by the Way for models). Facts: format ("VRM 1.0", "VRM 0.x"), name, version,
  authors, copyright, contact, references, license and the URLs of other licenses; a group "Permissions" (avatar use, violent, sexual and commercial usage, and in 1.0 political or
  religious, antisocial or hate usage, credit, redistribution, modification, each with the specification's default where the file is silent); humanoid bones, expressions, spring
  bones and look-at with "not animated", the exporter, the thumbnail; then the expressions' names and the file's `meta` as it is. Found by `format:vrm`, `title`, `author`, `version`.
  The JSON of an avatar has megabytes of meshes, so it isn't parsed whole: the reader walks to the values it wants, and only those are parsed and checked. Read: the first 20 bytes,
  the JSON (at most 64 MiB) and the thumbnail (at most 32 MiB). A file without readable `meta` says so ("Can't read “x.vrm”: its metadata is missing or damaged.").
- **Only headers are read.** GGUF and safetensors headers are at the beginning: 64 KiB are read first, then as much as the header says, up to 64 MiB. A sparse 20 GB GGUF file with a vocabulary of 32,000 tokens took 1 MiB in 3 reads and 39 ms; the same as safetensors, 64 KiB and under 1 ms. PE and ELF headers point anywhere in the file, so `lua/executable_files/random_access_reader.lua` fetches blocks of 64 KiB as the parser asks for them, at most 32 MiB.
- **Files from strangers.** The parsers are checked Lua on strings, as those for image metadata, so no locked process is used. Every length and count is compared with the file's size before anything is made for it, and each has a limit: a GGUF array has at most 2^22 items and nests 4 deep, a tensor at most 2^50 values, a PE at most 2048 sections and 4096 entries in a resource directory. A file that fails says why beside its name ("Can't read “x.gguf”: the file is truncated.").
- **A truncated download** still shows its header; "Truncated file" says how much of it is there.
- **"Signed by" is not "verified".** The names are read from the signing certificate in the file; the signature and the chain aren't checked.
- **The icon** of a Windows program is its preview in folders: the largest image of its first icon group, handed to the reader of images as an .ico file, so it's decoded in that reader's locked process. It isn't in the info window, as the tree has no pictures.
- **A tokenizer's vocabulary** is handed out by `gguf.read` as it is in the file: `by_key["tokenizer.ggml.tokens"].texts` (the tokens' own bytes), `.numbers` for scores and token types, `.texts` for merges. Nothing uses that yet.
- **Not read:** .msi (a compound file with a database), Mach-O, the old GGML formats, a PE's individual imported functions and exported names, and the rank of a LoRA that doesn't say it in its metadata.

| Property | Kind | Typed as |
|---|---|---|
| `format` ("GGUF", "safetensors", "ELF", "PE") | text | `format:gguf` |
| `architecture` (of weights: `llama`; of programs: the machine, `x86-64`) | text | `architecture:llama` |
| `quantization` (of safetensors: the data type of most parameters) | text | `quantization:Q4_K_M` |
| `base_model`, `title` (the model's name) | text | `base:sdxl` |
| `parameter_count`, `tensor_count`, `context_length_tokens`, `network_rank`, `network_alpha` | number | `parameters:>7000000000`, `context:4096`, `rank:32` |
| `executable_type`, `interpreter`, `subsystem`, `description`, `product`, `company`, `version`, `signed_by` | text | `company:mozilla`, `signed:mozilla`, `interpreter:ld-linux` |

Properties are read for files named as weights (.gguf, .safetensors) or programs (.exe, .dll, .sys, .so and the like), and for files without an ending, which is what programs on Linux are. As for images, a property typed with its name is found at once, also in a folder without an index, whose files are read for it; a word without a name finds a property's value there only once "Search file contents for …" is chosen.
