# Wording of interface texts

For every string a person sees: labels, notices, errors, placeholders, tooltips and setting descriptions, in windows, the web page and the
command line. Not for docs, comments or reports ([settled.md](settled.md) covers those).

Follow how GNOME, Apple and KDE word the same things (GNOME HIG "Writing style", Apple HIG "Writing" and "Alerts", KDE HIG "Wording" and
"Labels"). These rules are from memory of those guidelines, so check a rule against them before arguing from it. The user's reactions to the
earlier, explanatory texts are in settled.md, "Texts" ("ui prose", "unnecessarily wordy", "wtf is this slop").

| Not | But |
|---|---|
| 4 pictures on it are shown less sharp, as the pictures of a model may take 256 MB together. | 4 textures downscaled. |
| Opened as text, as changes in the tree are slow in a file this large. | Large file: opened as text. |
| Indexing this folder in the background, so that the next search is faster | Indexing folder… |

## Wording rules

1. **Use the domain's term:** texture, mesh and material for glTF; glyph for fonts; commit; frame, codec, bitrate; resolution. If a format's
   specification names something, use that name.
2. **The fact first, and only the fact.** No clause with the app's reasons ("as…", "because…", "so that…"), no "may" where the app knows. A
   reason stays only if it is what the person needs: "Can't save: the disk is full."
3. **An error says what failed and what the person can do:** `Can't <verb> “<name>”: <reason>.` The reason is a short lower-case fragment
   ("permission denied"). A one-step fix is a second sentence: "Unmount it first." No "please", "error:", "failed to" or "successfully".
4. **Labels are verbs or nouns, not sentences.** Actions start with a verb. Sentence case (as in KDE and Windows), no period, "…" if the action
   asks for something first. A toggle is "Show x" / "Hide x" or a noun with a state, not "Stop doing x".
5. **Numbers are digits with a unit:** "256 MB", "5 s", "2048 × 2048 px", "60%", "3 of 12", "–" in ranges. State a limit as a number. File sizes
   and disk space are decimal (kB, MB), memory amounts and limits binary (MiB, also for settings ending in `_mebibytes`). The unit must be the
   one the code divides by.
6. **Write singular and plural as two strings.** No "(s)", no phrasing that avoids the count, no "One …" beside digits.
7. **One term per thing,** from the table below.
8. **Placeholders name what to type** ("Folder name"), with a short example after it if needed.
9. **A setting description** says what the setting is, then what special values do. "Default:" says what an unset setting does. Don't repeat the
   id or its unit.
10. **Say "you" only where the person acts.** Never "we" or "I". Contractions are fine.
11. American English. Names in “ ”. Keys as Ctrl+S, Shift+Enter.
12. A notice is one line if possible. If a text needs three sentences, the interface lacks something (a button, the info panel, a help page):
    say so in a TODO or a report.

## Terms in interface texts

| Term | Meaning | Don't use |
|---|---|---|
| image | raster or vector image (ids and setting names still say `picture`) | picture, photo, graphic |
| frame | one image of a video or animation | picture, image |
| texture, mesh, material, node, animation, camera, light | parts of a 3D model, as in glTF | parts, shapes |
| model | a 3D model; "3D model" where the context doesn't show it | scene, object |
| video | a file with moving images | film, movie, clip |
| audio track, subtitles | a video's streams | sound track, captions |
| resolution | size in pixels of an image or texture | sharpness, size |
| file, folder, item | "item" when it can be either | thing, entry, object, directory |
| window | a top-level window | view, frame |
| tab | one of several things in a window, one shown at a time | page, pane, view |
| search window | searches files and actions | palette, launcher |
| marking menu | the radial menu on the right button | context menu, pie menu |
| shelf | holds files between drags | tray, basket |
| clipboard item | entry of the clipboard history; "item" if "clipboard" is already said | copy, clip, entry |
| trash | where "Move to trash" puts files | bin, recycle bin |
| app | Pandora's Glass, and other programs | program, application |
| desktop | compositor or desktop environment | system, shell |
| device | a phone or browser showing the web page | client, remote |
| this computer | where the app runs | host, server, machine |
| settings file | settings.toml | configuration, preferences |
| URL | web address (a link is what is clicked) | address, link |
| path | a file's location on disk | location, address |
| GPU | | graphics card, video card |
| character | unit of text | letter, symbol |
| glyph | a character's shape in a font | character, sign |
| key, value, item; row, column, cell | parts of a data file, as in JSON; of a table | entry, field, record |
| schema | JSON Schema | description |
| index | a folder's search index | cache, database |
| commit, repository | Git's | version, save point |
| metadata | EXIF, XMP and the like | properties, information |
| view | how a window shows its file (text, tree, tiles) | mode, layout |
| edit mode | the window changes its file | editing, editor |
| unsaved changes | what "Save" writes | modifications, edits |

Ids of actions and settings aren't texts and keep their names (`transparent_picture_background`).

## Files that contain interface texts

- Labels, prompts, tooltips, group and source names: `lua/pdog/default_configuration.lua`.
- Setting descriptions: `lua/pdog/settings_schema.lua`.
- Notices and errors: where they happen, in `lua/pdog/` and the readers. A reader's reason often follows "Can't open …: " from another module, so
  write it as a fragment.
- Command line usage: `lua/pdog/startup/single_instance.lua`.
- Tests that compare texts are in `lua/pdog_tests/`; change them with the text.
