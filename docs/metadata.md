# Image metadata

The user asked: "what about image metadata", pointing to `~/git/silliest/src/slices/image-gen-tools` (sd-webui, ComfyUI, NovelAI, stealth bits) and `chatbot-tools` (character cards in PNG). Everything else here was concluded by an LLM and may be wrong.

There are four features: show it, copy a value of it, keep it when a cropped image is saved, and save a copy without it. Editing metadata isn't planned.

## Reading

`lua/picture/metadata/` works in two steps, each with a list that others can be added to:

1. **Containers** (`containers.lua`) find metadata in a file and return it as **blocks**: EXIF, XMP, IPTC, color profile, text with a keyword, or something unknown with its name and size. There is one for each of PNG, JPEG, WebP, GIF, TIFF, and HEIC and AVIF.
2. **Readers** (in `interpreting.lua`) turn blocks into named values. Each gets all blocks and adds a section for what it recognizes: sd-webui, ComfyUI, NovelAI, character cards, then what cameras and editors write. Text that no reader recognizes is shown as it is. Programs that generate images are a list of their own, in `generators.lua`.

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

**Stealth metadata** is in the lowest bits of the pixels, so the image has to be decoded, which happens in the sandboxed process of `picture.picture`, with `is_stored` for the exact values. It's only done when metadata is asked for and the format is lossless (PNG, lossless WebP, TIFF). First only the columns with the 15-byte signature are fetched, then only the columns with data.

## Showing

"Show metadata" (Alt+Enter or Ctrl+I) in the menu and the command palette opens a window with the metadata as a tree, the same view that JSON files have. It's a window of its own, so that a prompt can be read beside its image. It's also available for images in a folder.

- The tree shows JSON that is made from the metadata: first what people look for (prompt, camera, date taken, location, description), then everything that the file contains, by source.
- Values are written for people: `1/250 s`, `f/2.8`, `Jul 4, 2024 18:30:05`.
- Texts are shown whole and wrapped. Ctrl+C or "Copy value" copies the plain value.
- It's view only, follows changes of the file, and comes back after a restart.
- A ComfyUI workflow is shown as data. A graph view would need: a view with nodes and links on a plane that can be zoomed (`ui.plane` exists), node sizes and positions from the workflow, curves between slots, and wrapped text in nodes. The user's `ComfyuiGraph.vue` does this in 500 lines. The data for it is already read here.

## Keeping

Before this, cropping lost all metadata: "Save a copy" wrote a PNG without it. "Save" wasn't offered for a PNG with text, because it would have been lost.

Now a cropped image (`cropping.lua`) keeps EXIF (`eXIf`), XMP, texts and IPTC. A color profile isn't kept, because the pixels are converted to sRGB. Changed or removed, because it's no longer true:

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

After saving, a message says what was left out for this reason, or because it was damaged.

"Save" is now offered for PNGs with text, EXIF or XMP, too. Their pixels are written exactly as they were.

Cropping destroys stealth metadata, so its text is stored as PNG text with the same names.

## Removing

"Save a copy without metadata" (`removing.lua`) writes a new file beside the original, which can be undone. The original isn't changed. If the image is cropped, the copy is of what is seen, as a PNG. The pixels aren't encoded again, except as noted below.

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
- **`lua/everything/typed_search.lua`** turns what was typed into conditions.
- **`ReadProperties`** (`lua/files/finding.lua`) is a function from a file to its properties, beside `ReadText`, with a version. `reading.properties` implements it for images.
- **Only parts of a file are read** (`in_parts.lua`): usually its first 64 KB, and for PNG the last 64 KB as well. TIFF, HEIC, AVIF and GIF are read whole, up to 32 MB.
- **With an index,** a file is only read again if its size or time changed, or the version of `ReadProperties`. The palette doesn't use an index yet, so each search reads the images in the opened folders whose names don't match.
- **Metadata hidden in the pixels isn't searched,** because every image would have to be decoded.
- **Negative prompts aren't searched.** They say what isn't in the picture, and many contain the same words.
- **The date taken is the camera's clock,** without a time zone, as most cameras don't store one.

Not built: conditions for the location, character cards, and these conditions in the filter of a folder's window, which only knows what the folder's listing says.

## Questions for the user, with the default that is built

- Does metadata open in a window of its own or in the image's window? Default: its own.
- Should saving a crop keep the location? Default: yes, it keeps everything that is still true.
