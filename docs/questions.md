# Questions for the user

Open questions that work didn't wait for. The user asked for this list on December 27, 2026: "feel free to bypass for now, and instead put the questions in a backlog or something so i can revisit later". Each entry says what was taken meanwhile, so an answer only has to say where that's wrong. Answered ones move to `docs/everything.md` with the user's words and are removed here.

## Editing and cropping
- **Dropping a cropped, unsaved image onto a folder** moves the uncropped original. Taken: left as it is.
- **An edited JPEG that is encoded again** loses a little quality each time it's saved. Taken: it isn't announced, and the quality follows the file unless `jpeg_quality` is set.


## Texts and code
- **Typing help (errors, completion, explanations) can be turned off for everything, a type or a file,** not for a single place in a text. Taken: not built.

## Films and models
- **The light on a model.** Taken: one light from behind the viewer's left shoulder, above, and a weaker light from all around that is brighter from above. It stays where it is while the model is turned.
- **The view when a model opens.** Taken: from the front right and a bit above, all of it in the picture with a tenth of room around. The file's own cameras are choices beside the window, not the opening view.
- **Behind a model.** Taken: nothing, as for pictures, so the desktop shows through; `behind` in look.json changes it, for all models or one.
- **Texts drawn on a picture in a web page** have the browser's font while editing and the computer's in the saved picture, so their width can differ slightly. Taken: accepted. The alternative is sending the font to the browser (some 100 kB to MB).
- **Tools in a web page** are shown as signs, as on the desktop, with their settings beside them, so the row can take two lines in a narrow window. Taken: yes, rather than moving the settings into ☰.
- **In a web page, the computer draws a model** and sends pictures, so turning it is as fast as the connection. Drawing it in the browser (WebGL) would be a second drawer, and the device would have to load the whole model. Taken: pictures.
- **Which card draws models.** Taken: the one that draws windows, and the driver that calculates on the processor if none does. On a card a picture of a model is drawn in pieces that take at most 50 ms each, whatever is in the file, so that a model can't hold the card until the kernel resets it for every program. A model of a million triangles takes 6 to 8 ms per picture on the built-in graphics and 80 to 116 on the processor. Nothing was tried on the RX 7900 XTX, where models are drawn as soon as windows are. The 50 ms are an estimate that can be 10 to 20 times too low, which is still far from the kernel's 10 s. A file made for it can hold the card for 50 ms at a time for up to 10 s per picture, so the desktop may drop to about 20 frames a second while such a model is open: the 50 ms can be lowered, which costs more pieces for every model. Pictures on a model larger than 8192 x 8192 pixels are left out. A picture that isn't done after 10 s is given up, and the window says that the model takes too long to draw: is 10 s right?
- **Other input on a model:** Ctrl+wheel and the keys for larger and smaller zoom toward the pointer, Home returns to the opening view, the arrow keys turn. Taken: these, all of them bindings.
- **A model whose numbers a graphics card can't calculate with** (all of it nearer than 2^-100 to its origin, or reaching beyond 2^100) isn't drawn, and the window says that it's too small or too large for a graphics card to draw. Taken: yes, on the processor too, which draws with the same 32-bit numbers. Zooming in stops at a millionth of the scene's size, and zooming out where the picture is 200 times as high as the scene, which is then still a point of a few pixels.
- **Settings for models in look.json** are numbers under `"model"`, for all, a type or a file like the others: `light` and `around` (how strong the light and the light from around are, 1 as usual, 0 to 10), `light_side` and `light_height` (where the light comes from, in degrees: to the right of the scene's front seen from above, and above the ground; usually -33.7 and 48), `field` (the free camera's angle of view in degrees, usually 34.4) and `file_camera` (true: open at the file's first camera, false: at the free one). Taken by the agent that built it: these names, degrees, and that a model with a camera opens at it unless a view was stored (docs/models.md had "the file's" as the default; before, it opened at the free one). The light follows look.json while the app runs; the other two count when a model opens. A preview in a folder shows a model as it would open, and is made again when one of these settings changes; in a web page it's drawn with the computer's settings and isn't made again there.
- **Actions for the settings of a model** change what look.json says of the model that is open: stronger and weaker light, the same for the light from around (steps of 0.25), the light from further left, right, higher, lower (15 degrees), a wider and a narrower angle of view (5 degrees, also for the view that is shown), and opening at the file's camera or the free one. Taken by the agent that built it: these steps, that they write for this model alone (the existing actions carry a thing's settings to its type or to all), and no keys by default. They are found in the search (Ctrl+K), and the user's own keys reach them: `"keys": { "model_narrower": ["f9"] }` in the kept state (`open.json`) was tried. There is no place in the app yet where a key is given to an action; that is the same for every action. The limits have no actions: they need a number typed in.
- **Turning a model freely** instead of with up staying up isn't built; nobody has asked for it. If it's wanted, the proposals are: a drag works like a trackball (the model follows the pointer around the axis across the drag); the setting is a switch per model like the others, `"model": { "upright": false }`; and a view is leveled when the setting is switched back (it keeps where it looks and drops the roll).
- **How smooth a model's edges are** is `smooth` under `"model"` (1, 2 or 3 times the size in each direction, drawn and made smaller on the card). Taken by the agent that built it: the name, 2 as usual, that it's left out while a slow picture is drawn smaller during turning, that the page gets what the computer's setting says, and that a picture too large for it (more than 2^25 pixels when enlarged, which is 256 MiB on the card; a 3840 x 2160 window still gets 2) gets the next smaller factor without a note.

## Fonts and look
- **The system's default font** is what fontconfig has for `sans-serif` and `monospace`. GNOME also has a font setting of its own (`org.gnome.desktop.interface`), which GTK apps follow and which can differ. Taken: fontconfig only.
- **The page blurs only if `blur` is on.** Taken: yes.

## Sharing and devices
- **Other devices can only change files over encrypted connections** unless that's allowed in the sharing window. Taken: yes.
- **A file that a device saves over goes to the trash** once per series of saves. Taken: yes.
- **A folder is only indexed after a click.** Taken: yes.

## Graphics cards
- **The private compositor of an agent also renders on the built-in graphics** during trials there. Taken: yes.
- **Films on the graphics card:** may it decode them, too? Until then, most of the processor time of a film is for decoding: 0.70 of 1.13 s per second for one of 3840×2160 at 60 per second, on a screen of that size. The colors are already converted on the card. Taken: no.
- **A large film on a weak graphics card:** on a screen of 3840×2160, a film of that size at 60 per second gets 49 to 50 pictures per second from the built-in graphics of the Ryzen 9 9900X, and 65 to 66 if the processor draws (with those of the controls), which takes almost twice the processor time. Should such a film be drawn by the processor, or converted at a lower resolution, if the card is too slow? Taken: neither; the setting for graphics decides.

## Launcher
The design is docs/launcher.md; section 5 there has the reasons.

- **The launcher is the search window of Ctrl+K,** with the same sources, not a smaller thing for programs only. Taken: the same window.
- **Which sources are on at first.** Taken: files, actions, recent things, the app's windows, games, calculator and units, and applications after all of these. Everything else is off until switched on; packages are only asked when "pkg" is typed.
- **Sources that ask a server** (weather, stocks, web suggestions, some package searches) send what is typed. Taken: none is built. Planned: off at first, each says what it sends and to whom, and nothing is sent while typing, only on Enter.
- **Staying without a window, and starting at login.** Taken: off unless switched on; no start at login.
- **Starting other programs:** installed applications on Enter, started as the desktop would start them, not shut in. Taken: yes. A typed command line: not built. Entries that need a terminal: left out.
- **An empty field** shows actions and recently opened things, as before. Taken: yes; never a list of programs.
- **The key that calls it from anywhere.** Taken: Super+Space is proposed where the desktop asks; on Hyprland the app says which line to write and writes nothing itself.
- **Words that address a search to one source.** Taken: those of the user's own launcher (`pkg`, `game`, `steam`), and `in:games` as the full form.
- **Letters out of order,** so that "frfx" finds Firefox. Taken: no; parts of words in any order, and what is chosen often comes first.
- **A click beside the search window closes it.** Taken: only where the desktop tells the window that it lost the focus.
- **Passwords as a source.** Taken: no.
- **The other actions of a result.** Taken: not built; planned as the menu of a right-click, for the selected result.
- **What was typed and chosen is remembered,** to order results by use. Taken: yes, in the state file.
- **An application entry for the app** (`everything.desktop` among the user's applications). The desktop's portal gives a key from anywhere only to a program that has one, and the desktop's menu and "Open with" of other programs need it too. Taken: nothing writes one; without it the app says which command to set a key for.
- **Which folders are notebooks.** Taken: the person names each in the search window, with the folder in front; nothing looks for vaults by itself. Only Markdown folders (Obsidian) so far.
- **Which kind a notebook is** (Markdown as in Obsidian, a Logseq graph, Org files). Taken: found out from what is in the folder when it's named, and written into `notebooks.json` where it can be corrected; the search window doesn't ask.
- **Naming a notebook could index its folder, too,** so that the notes' text is found from the start. Taken: it doesn't; a folder is only indexed when somebody chooses that, and the message that names the notebook says how. An index is a readable copy of the notes' text in the app's cache folder.
- **Finished tasks in the search.** Taken: only unfinished tasks of notes are listed.
- **The app's own actions when no window is open** (clipboard history, indexed folders). Taken: listed first in the search while nothing is typed; notices then appear in a small window of their own.

## Picking colors
- **Whether a color can be picked from other programs' windows as they are,** without what is behind them. Taken: no, only the mixed color. Hyprland can hand out single windows (`hyprland-toplevel-export-v1`), so it could be built there; whether they keep their alpha was not checked.
- **What a picked color becomes where only opaque colors are allowed,** as in the appearance settings. Taken: the alpha is dropped.

## Converting and automating
- **Converting between formats** is designed in docs/converting.md, not built; section 8 there has 14 questions with what would be taken (one action or a converter window, where copies go, encoders and H.264, and others).
- **Automation,** which the user expects to need a small language that the app interprets. Taken: not designed; the user said it can't be designed properly yet.

## Deleting permanently

- **A file that was opened through a link.** Taken: the original is deleted, as the window shows it, and the question says so and names the link. In a folder, a link is deleted itself.
- **Folders that contain another file system,** such as a mounted disk. Taken: they aren't deleted, and the question says which one it is.
- **Unsaved changes, undo steps and the search index** of what is deleted go with it. Small pictures that other programs made of it stay for now.

## Moving to another file system
Taken by the app's agent, not settled by the user.

- **Owners, permissions, times and attributes that the other file system can't keep.** Taken: it's moved anyway, and the window says what was lost. Open: whether to ask first.
- **When a part can't be moved,** such as a file that can't be read. Taken: nothing of that item is moved. Other items that were cut with it are.
- **Undo** copies everything back. It shows no progress and can't be stopped yet.


## Archives
Taken by the agent that built docs/archives.md, not settled by the user.

- **Changing an archive in the app** (dropping files on it, renaming and deleting inside). Taken: not possible, and the app says so; the readers could do it for ZIP, tar and asar, but it has no undo yet.
- **A drag out of an archive without a key.** Taken: it copies, and the archive keeps the entry.
- **Which files open as a folder.** Taken: every file that one of the formats recognizes and that no earlier view shows, so a docx, epub or jar opens as a folder of its parts. "Extract Here" is only offered by name (zip, tar, 7z, …) or in a window that shows an archive.
- **The name of the action.** Taken: "Extract Here", found in the search as unpack, unzip and untar too.
- **7z, RAR, xz, zstd and bzip2 need libarchive of the system.** Taken: found by the loader or `LD_LIBRARY_PATH`; no setting for its path, and it isn't shipped with the app. Open: ship it, or run installed programs (7z, unrar) for these and for proprietary formats.
- **The limit against archives that unpack to too much.** Taken: the free space of the disk; no limit of its own and no question before a large one.
- **Files for other programs** are unpacked into the app's cache folder when a program asks for them, and removed after a week. Open: whether that is soon enough, and Flatpak programs can't read them.
- **The times of unpacked files** are those of unpacking, not those in the archive. Open: keep them.
