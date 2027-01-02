# File metadata

Reading metadata from images, model weights and programs. The user asked "what about image metadata", pointing to `~/git/silliest/src/slices/image-gen-tools` (sd-webui,
ComfyUI, NovelAI, stealth bits) and `chatbot-tools` (character cards in PNG); later "ooh gguf/safetensors metadata readers?" and "exe metadata reading?". Only the quotes are
the user's; the rest was decided by LLMs.

For images the features are: show it, copy a value, keep it when a cropped image is saved, and save a copy without it. Editing metadata isn't planned.

## Reading image metadata

In `lua/image/metadata/`, container readers find blocks in a file (EXIF, XMP, IPTC, color profile, text), and interpreters turn the blocks into named values. Both are lists
that others can be added to.

**Files come from strangers.** The parsers here, for model weights and for programs are checked Lua on strings, so a malicious file can't corrupt memory and they need no
sandboxed process. Keep them that way: check every length against the file size, limit counts, nesting and decompressed size, and let an error spoil only its own block.

**Stealth metadata** is in the lowest bits of the pixels, so reading it means decoding the image, in the image reader's sandboxed process with the stored colors. That is only
done when metadata is asked for and the format is lossless. It isn't searched, since every image would have to be decoded.

"Show metadata" opens a window of its own, so that a prompt can be read beside its image.

## ComfyUI workflow graphs

A ComfyUI workflow can be shown as a graph, which the user's own tool does. It's a view only, of the same JSON data; changes are made in the tree or the text. Another format
needs only another reader in `pdog/graph_view.lua`.

Only what is visible is laid out and drawn, so the work doesn't depend on the size of the workflow. Workflows come from strangers, so `graphs/graph.lua` assumes nothing about
the numbers, links or counts in them. A prompt without a workflow has no positions and no output names, so its nodes are laid out automatically and outputs are numbered.

## Keeping metadata when cropping

A cropped image keeps EXIF, XMP, texts, IPTC and the color profile. Values that are no longer true are changed or removed: orientation (already applied), dimensions, subject
area and face regions, Content Credentials (C2PA, whose signature wouldn't match) and a PNG's modification time.

**What was cropped off must not stay in the file.** People crop to remove things, and metadata can contain a picture of the original. So cropping copies only what is known to
be harmless (`image/metadata/cropping.lua`). The maker note is always dropped, because its formats are undocumented and may contain a preview; the shutter count goes with it.
If something is dropped for this reason or because it's damaged, "Save" says so and asks before replacing the file. Stealth metadata, which cropping destroys, is stored as PNG
text instead.

## Format and pixels of an edited image

A cropped or drawn-on image stays PNG or JPEG if it was one, with its bit depth and color profile (`image/image_cropper.lua`). TIFF, WebP, HEIC, AVIF and GIF become PNG, so
"Save" in place isn't offered for them. Lossy WebP, HEIC and AVIF predict each block from its neighbors, so they can't be cropped without encoding again.

- **A JPEG whose crop area starts on a block boundary at the left and top** keeps its blocks (as `jpegtran -crop` does); only blocks with a drawing on them are encoded again.
  Any other area means encoding all of it again, because the first block of a JPEG is always in its corner (T.81, A.2). With a turned image these are the edges as stored.
- Crop edges stay where they were dragged. Holding Ctrl snaps them to blocks.
- Encoding again uses the file's quantization tables, chroma subsampling, color space and orientation tag, unless `edited_jpeg_quality` is set. A drawing on a gray image makes
  it color and removes its gray profile.
- **Blocks that are kept can hold pixels beyond the right and bottom edges** (up to 7, a few more in subsampled colors), which a program made for it can show. The app says so
  before replacing the file. "Save a copy without metadata" encodes those blocks again without them.
- JPEGs with arithmetic coding, and some in CMYK, can't be opened, because FFmpeg doesn't decode them.
- The clipboard and dragging to other programs always get a PNG.

## Saving a copy without metadata

"Save a copy without metadata" writes a new file beside the original, without encoding the pixels again where possible. It reads the new file back and saves nothing if any
metadata is left or the size differs.

| Format | Kept. Everything else is removed |
|---|---|
| PNG | pixels, animation, transparency, colors, pixel density |
| JPEG | pixels, color profile, Adobe color marker. Data after the end, such as a motion photo's video or an HDR gain map, goes |
| WebP | pixels, animation, color profile |
| GIF | frames, repeat count, color profile |
| TIFF | the tags that describe the pixels, color profile. The other tags' data is overwritten with zeros |
| HEIC, AVIF | all images. EXIF and XMP are overwritten in place |

- A non-default orientation is kept, in a new EXIF block with nothing else.
- Removing stealth metadata changes no color by more than 1 of 255, and the result is a PNG. It fails for animated images.
- Not covered: what is visible in the image, watermarks, and other ways of hiding data in pixels.
- A camera image in Adobe RGB may say so only in EXIF, which the app doesn't use, so other programs may show the copy in slightly different colors.

## Searching by metadata

Metadata becomes properties of the file, searched like any other ([finding.md](finding.md)). The names that can be typed are in `pdog/query_tokens.lua`.

- **The search of a shared folder reads no metadata,** because its results would tell others what is in it.
- Negative prompts aren't searched: they say what isn't in the picture, and many contain the same words.
- The date taken is the camera's clock without a time zone, which most cameras don't store.
- The search window has no index for folders that aren't indexed, so a condition on metadata reads the files in them each time.

## Model weights and programs

GGUF, safetensors, ELF, PE and VRM files are described by their headers, shown as the same tree as image metadata (`pdog/viewers/file_header.lua`). The formats read are in
`lua/model_weights/`, `lua/executable_files/` and `lua/model_3d/vrm.lua`.

- **Only headers are read,** as model files are many gigabytes. A VRM's JSON holds megabytes of mesh data, so it isn't parsed whole: only the wanted values are parsed.
- A VRM avatar's metadata includes its usage permissions. In VRM 1.0, one that the file doesn't state is shown with the specification's default; VRM 0.x has no defaults.
- A truncated download still shows its header and says how much of the file is there.
- **"Signed by" is not "verified":** the name comes from the signing certificate, and neither the signature nor the chain is checked.
- A Windows program's icon is decoded in the image reader's sandboxed process.
- Properties are also read for files without an extension, because that is what programs on Linux are.
- `gguf.read` returns a tokenizer's vocabulary as it is in the file; nothing uses it yet.
- Not read: .msi, Mach-O, the old GGML formats, a PE's individual imported functions and exported names, and a LoRA's rank if its metadata doesn't say it.
