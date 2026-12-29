# Texts in the interface

How labels, notices, errors, placeholders, tooltips and setting descriptions are worded. It applies to every string a person can see, in
windows, in the web page and on the command line. It doesn't apply to docs, comments and reports: those are prose, and
[everything.md](everything.md) says how to write them.

The measure is how GNOME, Apple and KDE word the same things. Their guidelines (GNOME HIG "Writing style", Apple HIG "Writing" and "Alerts",
KDE HIG "Wording" and "Labels") were not at hand when this was written: the rules below are from memory of them, so check a rule against them
before arguing from it. What the user said about texts is in everything.md, "Texts" ("ui prose", "unnecessarily wordy", "wtf is this slop").

## Why this exists

The app's texts were written like explanations to someone who knows nothing: full sentences, no technical terms, and the reason for everything.
That is right for a report and wrong for an interface, where the reader knows their own files and reads a notice in a second:

| Was | Is |
|---|---|
| 4 pictures on it are shown less sharp, as the pictures of a model may take 256 MB together. | 4 textures downscaled. |
| Opened as text, as changes in the tree are slow in a file this large. | Large file: opened as text. |
| Indexing this folder in the background, so that the next search is faster | Indexing folder… |

## Rules

1. **Use the domain's term.** Whoever opens a glTF file knows texture, mesh and material; whoever opens a font knows glyph; a repository has
   commits; a video has frames, a codec and a bitrate; an image has a resolution. Don't paraphrase a term ("pictures on it", "less sharp",
   "address" for a URL, "graphics card's memory"). If a format's specification has a name for something, that is the name.
2. **The fact first, and only the fact.** What happened, or what the control does. No clause that gives the app's reasons ("as…",
   "because…", "so that…", "which…"), no "may" where the app knows. A reason stays only when it is the fact the person needs: "Can't save:
   the disk is full."
3. **An error says what failed and, if there is something the person can do, what.** Form: `Can't <verb> “<name>”: <reason>.` The reason is
   a fragment in lower case, as short as the cause: "not a PNG file", "permission denied", "the file is truncated". If the fix is one
   action, it is the second sentence: "Unmount it first." No apology, no "please", no "error:", no "failed to", no "successfully".
4. **Labels are verbs or nouns, not sentences.** Actions start with a verb ("Open link", "Sort by name"); things are nouns ("Subtitles",
   "Clipboard history"). Sentence case, as everywhere in this app (KDE and Windows do this; GNOME and Apple use title case). No period. "…"
   at the end when the action asks for something before it acts. A pair that turns something on and off is "Show x" / "Hide x" or the same
   noun with a state, not "Stop doing x".
5. **Numbers are digits with a unit.** "256 MB", "5 s", "2048 × 2048 px", "60%", "3 of 12". The unit's symbol, a space before it (none
   before %), "×" between dimensions, "–" in ranges. Say a limit as a number, not as "too large". A file's size and disk space are in
   decimal units (kB, MB, GB, as file managers show them); memory amounts and limits are in binary units (MiB, GiB, as the settings that
   end in `_mebibytes`). The unit has to be the one the code divides by.
6. **Singular and plural are both written out.** "1 texture" and "4 textures" are two strings chosen by the count. Never "(s)", never a
   sentence built so that it avoids the count, never "One …" for 1 and digits for the rest.
7. **One term for one thing**, everywhere: see the vocabulary below. A new text uses the term that is there.
8. **Placeholders and prompts name what to type**: "Folder name", "URL or path of the schema". An example belongs after it, short: "Format
   and quality, e.g. webp 60".
9. **Setting descriptions** say what the setting is, in a phrase, then what special values do: "Longest side of a texture, in pixels.
   Larger textures are downscaled." "Default:" says what an unset setting does. The id and the unit in it are not repeated.
10. **Address the person only where they act** ("Your changes aren't saved"). Never "we" or "I". Contractions are fine ("can't", "isn't").
11. **American English.** Quote names with “ ”. Keys as on the keyboard: Ctrl+S, Shift+Enter.
12. **Short.** A notice is one line where it can be. If a text needs three sentences, the interface is missing something (a button on the
    notice, a line in the info panel, a help page): say that in a TODO or a report, and keep the text to the fact.

## Vocabulary

The app's term is on the left. Use it for that thing and for nothing else.

| Term | Is | Not |
|---|---|---|
| image | a raster or vector image file, and what it shows. Ids and setting names still say `picture` | picture, photo, graphic |
| frame | one image of a video or an animation | picture, image |
| texture, mesh, material, node, animation, camera, light | the parts of a 3D model, as glTF names them | pictures on it, parts, shapes |
| model | a 3D model; "3D model" where no model is in view (settings, search) | scene, object |
| video | a file with moving images | film, movie, clip |
| audio track, subtitles | a video's streams | sound track, captions |
| resolution | an image's or texture's size in pixels | sharpness, size (alone) |
| file, folder, item | "item" for a file or folder when it can be either | thing, entry, object, directory |
| window | what is on the screen by itself; each file that is opened gets one unless it's opened as a tab | view, frame |
| tab | one of several things in the same window, of which one is shown | page, pane, view |
| search window | the window that searches files and actions | palette, launcher |
| marking menu | the radial menu on the right button | context menu, pie menu |
| shelf | the place that holds files between drags | tray, basket |
| clipboard item | one entry of the clipboard history; "item" where the clipboard is already named | copy, copies, clip, entry |
| trash | where "Move to trash" puts files | bin, recycle bin |
| app | Everything itself, and other programs | program, application |
| desktop | the compositor or desktop environment | system, shell |
| device | a phone or browser that shows the web page | client, remote |
| this computer | where the app runs | host, server, machine |
| settings file | settings.toml | configuration, preferences |
| URL | a web address | address, link (a link is what is clicked) |
| path | where a file is on disk | location, address |
| GPU | what draws | graphics card, video card |
| character | a unit of text | letter, symbol |
| glyph | a character's shape in a font | character, sign |
| key, value, item | a data file's parts, as JSON names them; row, column, cell in a table | entry, field, record |
| schema | JSON Schema | description |
| index | the search index of a folder | cache, database |
| commit, repository | Git's | version, save point |
| metadata | EXIF, XMP and the like | properties, information |
| view | how a window shows its file: as text, as a tree, as tiles | mode, layout |
| edit mode | the state in which a window changes its file | editing, editor |
| unsaved changes | what "Save" writes | modifications, edits |

Ids of actions and settings are not texts and keep their names (`look_dark`, `transparent_picture_background`).

## Where texts are

- Action labels, prompts, tooltips, group and source names: `lua/everything/shipped.lua`.
- Setting descriptions: `lua/everything/declared_settings.lua`.
- Notices and errors: where they happen, in `lua/everything/` and in the readers (`lua/model`, `lua/picture`, `lua/files`, `lua/pdf`,
  `lua/data` and so on). A reader's reason often reaches the screen after a "Can't open …: " that another module adds, so it is a fragment.
- Usage on the command line: `lua/everything/start.lua`.
- Tests that compare texts: `lua/everything_tests/`. Change them with the text.
