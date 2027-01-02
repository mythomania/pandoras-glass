# Questions for the user

Open questions that work didn't wait for. The user asked for this list on December 27, 2026: "feel free to bypass for now, and instead put the questions in a backlog or something so i can revisit later". Each entry says what was taken meanwhile, so an answer only has to say where that's wrong. Answered ones are removed here; if the answer changes what is settled, the line in `docs/settled.md` that says it is changed.

## What things are

- **What undo covers.** The user, thinking aloud: "what does undo mean."; "does the user consider it as a state"; "scroll should porbably count a bit
  as position"; "scrubber position perhaps isn't conventionally considered a 'thing'". Nothing is settled beyond settled.md, "Things".

## Editing and cropping
- **Dropping a cropped, unsaved image onto a folder** moves the uncropped original. Taken: left as it is.
- **An edited JPEG that is encoded again** loses a little quality each time it's saved. Taken: it isn't announced, and the quality follows the file unless `edited_jpeg_quality` is set.


## The page
- **The browser's Back and Forward, and a window's own.** Taken: each step into a folder is a step of the browser's history, and the browser's Back and Forward do the window's when both lead to the same folder; the window's own Back and Forward (Alt+Left, Alt+Right, the buttons) add no step there. Otherwise the browser's show the window of that address, or open one, as before. Open: whether the browser's history should instead be left alone by steps inside a window.
- **Ctrl+click on a name in a folder's list** is the browser's there, as the name is a link: it opens the address in a tab of the browser. The app's "Open in new tab" is Ctrl+Enter, middle click and Ctrl+double click, as on the desktop. Open: whether Ctrl+click on the name should make a tab of the window instead.
- **Keys for "New tab…", "Next tab", "Previous tab"** are the browser's own (Ctrl+N, Ctrl+Tab, Ctrl+Page Down) and can't be had by a page. Taken: no keys there; ☰, the search, and Alt+1 to Alt+9. Open: other keys for the page.
- **Where the tab strip is in a page.** Taken: as `strip_position` says, so by default the last line of the bar, between the buttons and what the window shows.
- **The same folder in two windows or tabs of a page** is possible, as on the desktop; after a reload only one of them is there, as the page keeps what belongs to a window by the thing's address.

## Files
- **Keys while dragging, on empty space of the desktop or on something that isn't a folder.** Taken: they do nothing there, and the drop opens the thing. Open: whether Ctrl should put a copy into the folder for pasted things.
- **A link to something in the same folder** gets a number, like a copy ("a 2.txt"). Taken: that; other file managers write "Link to a.txt".
- **Opening many files at once.** Taken: at most 50 windows by "Open" or by dropping; more are refused with a message, instead of asking first. The number is `MOST_WINDOWS` in lua/pdog/resource_window.lua, not a setting.

## Folders on servers
- **How a server is reached.** Taken: through the installed `ssh` program, so keys, agent, `~/.ssh/config` and `known_hosts` are ssh's own, instead of an SSH client in the app that reads the config by its specification. Without `ssh` installed, there are no folders on servers.
- **Passwords** are asked for at each login and never kept. Taken: that, as the keyring code (`lua/secrets`) couldn't be tried here: no keyring service runs without a desktop session. Open: keep them in the keyring, behind a checkbox in the question?
- **Delete on a server.** Servers have no trash. Taken: "Move to trash" (Delete) says so and names "Delete permanently…" (Shift+Delete), which asks. Open: should Delete ask to delete permanently there right away?
- **A server that is gone** stays gone until "Reconnect". Taken: no reconnecting by itself, since it could ask for a password out of nowhere. Open: reconnect by itself when the login needs no question (a key in the agent)?
- **A long folder on a server** appears once all of it is read (it can be stopped, and other windows go on working). Showing it as it comes isn't a small change, so it isn't built. It takes three: (1) `net.sftp`'s `list` answers after the last READDIR; it has to tell each batch (`part`), and `folders.sftp_folder`'s `list` has to hand out a `results.Part` with `list_more` per batch. (2) `thing.list` and `pdog.folder_snapshot` collect all parts before they tell anybody; they have to tell each part and whether it's the last. (3) The list view (`lua/pdog/list_view.lua`) takes a whole listing from its feed: it has to add rows to what is shown, sort them in, keep the selection and the scroll position, and say "Reading… To stop, press Esc." until the end.
- **Logging in.** Only "Connect to server…", a saved server and "Reconnect" start a login. Anything else that leads to a server that isn't connected (a window of the last run, a recent item) shows "Not connected to “host”." with "Reconnect", and asks nothing. A file on a server isn't opened again at the start, only folders are.
- **Undo on a server.** Rename and moves are undone. A copy to a server can't be undone, as that would move the copy to a trash: the window says so and names "Delete permanently…". Open: undo it by deleting, when the copy is unchanged?
- **Dragging between a server and this computer** moves, as between two folders of this computer. Taken: left so, and it's undone like any move. Open: copy instead, as other file managers do between devices?
- **Saved servers** are in the settings (`saved_servers`), by name, as that is what somebody chooses and may want to write by hand. Open: or with the app's state?
- **"host:path" and a host alone** count as addresses only in "Connect to server…", since in the search window they are also words ("in:games"). `sftp://…` and `user@host:path` work in both.
- **Above the login folder.** A folder that was opened without a full path ("host:Documents") has parents up to the login folder, not above it. Taken: left so. Open: ask the server for the full path and go on from there.

## Texts and code
- **HTML in a Markdown file** is shown as far as it can be read (tables, pictures, `<details>`, `<kbd>`), not as source text. Taken: sizes, alignment, sound, video and comments are left out without a message.
- **A link in a Markdown file that begins with `/`** starts at the root of the file system, in a web page at the shared folder. Taken: yes, though on GitHub it starts at the repository.
- **Markdown files over 1 MB** open as text, with a button to format them. Taken: yes.
- **Text fields of a web page in Lua.** A browser counts UTF-16 units in a text and Lua counts bytes, so `#text` and `:sub` are refused in Lua for a page, and the code around text fields is still JavaScript (about 2,000 lines: `ui/text_field`, `edited`, `helped`, `colored`, `differences`, `pdog/text_files`). To move it, a small module `unicode/utf16` could be added, whose positions are a type of their own, so that the check refuses to mix them with bytes: `at(text, byte)` and `byte(text, at)` to convert, `size(text)`, `part(text, from, to)`, `find(text, what, from)`, `lines(text)` for where each line starts, and `shared(one, other)` for how much two texts have in common at both ends, all counted from 0 as browsers do. Taken: not built, these files stay JavaScript. Open: whether that's worth it, as it means more code to maintain and the same behavior.
- **Typing help (errors, completion, explanations) can be turned off for everything, a type or a file,** not for a single place in a text. Taken: not built.

## Films and models
- **The light on a model.** Taken: one light from behind the viewer's left shoulder, above, and a weaker light from all around that is brighter from above. It stays where it is while the model is turned.
- **The view when a model opens.** Taken: from the front right and a bit above, all of it in the picture with a tenth of room around. The file's own cameras are choices beside the window, not the opening view.
- **Behind a model.** Taken: nothing, as for pictures, so the desktop shows through; `transparent_picture_background` in the settings changes it, for all models or one. The user: "clickthrough?". Built as for pictures: where nothing of the model is drawn, the pointer goes to what is behind the window, with the same setting (`click_through_empty_space`) and the same ways to still take the window (its edges and controls while they are shown, the search, the marking menu). So a drag that turns the model has to begin on the model while that setting is on; with it off, and in a web page, it can begin on the empty space too (the coordinator's choice, as the user left it open: "up to u").
- **Texts drawn on a picture in a web page** have the browser's font while editing and the computer's in the saved picture, so their width can differ slightly. Taken: accepted. The alternative is sending the font to the browser (some 100 kB to MB).
- **Tools in a web page** are shown as signs, as on the desktop, with their settings beside them, so the row can take two lines in a narrow window. Taken: yes, rather than moving the settings into ☰.
- **Which card draws models.** Taken: the one that draws windows, and the driver that calculates on the processor if none does. On a card a picture of a model is drawn in pieces that take at most 50 ms each, whatever is in the file, so that a model can't hold the card until the kernel resets it for every program. A model of a million triangles takes 6 to 8 ms per picture on the built-in graphics and 80 to 116 on the processor. Nothing was tried on the RX 7900 XTX, where models are drawn as soon as windows are. The 50 ms are an estimate that can be 10 to 20 times too low, which is still far from the kernel's 10 s. A file made for it can hold the card for 50 ms at a time for up to 10 s per picture, so the desktop may drop to about 20 frames a second while such a model is open: the 50 ms can be lowered, which costs more pieces for every model. Pictures on a model larger than 8192 x 8192 pixels are left out. A picture that isn't done after 10 s is given up, and the window says that the model takes too long to draw: is 10 s right?
- **Other input on a model:** Ctrl+wheel and the keys for larger and smaller zoom toward the pointer, Home returns to the opening view, the arrow keys turn. Taken: these, all of them bindings.
- **A model whose numbers a graphics card can't calculate with** isn't drawn, and the window says that it's too small or too large for a graphics card to draw. The user: "we can optionally pre-scale on cpu iff we think it makes sense". Built: each node is moved to the scene's middle and scaled to a size between 1 and 2 before its numbers get 32 bits. That helps a scene that lies far from its origin, whose corners a card would otherwise put on a coarse grid. It doesn't take the message away: that only comes for a scene smaller than 2^-100 or with coordinates beyond 2^100, where the file's own 32-bit numbers are at their end.
- **Settings for models** are under `model`, for all, a type or a file like the others. Their names are the usual terms, as the user asked ("idk standard"; "avoiding ambiguity, and consistency"), in one scheme: the thing, then what of it, then the unit; `max_` for a limit. `directional_light_intensity` and `ambient_light_intensity` (times the usual, 0 to 10; "directional" and "intensity" as in glTF's KHR_lights_punctual and three.js, where Blender says "sun" and "strength"), `directional_light_azimuth_degrees` and `directional_light_elevation_degrees` (usually -33.7 and 48; the sources agree on the two words and not on where azimuth is 0, so ours is said in the description: 0 from the scene's front, positive to the right), `camera_vertical_field_of_view_degrees` (usually 34.4; vertical as glTF's `yfov` and three.js's `fov`), `open_at_first_file_camera` (true or false; no source has a term for it) and `supersampling_per_axis` (1, 2 or 3; "per axis" because "2x" means 2 x 2 samples in some places and 2 in others). An old name in the file is reported with its new one and isn't applied. Taken by the agent that built it: that a model with a camera opens at it unless a view was stored. The light follows look.json while the app runs; the camera's two count when a model opens. A preview in a folder shows a model as it would open, and is made again when one of these settings changes; in a web page it's drawn with the computer's settings and isn't made again there. One light from one direction is what there is for now; the user called it arbitrary, and docs/models.md says what could replace it.
- **Actions for the settings of a model** change what the settings say of the model that is open: stronger and weaker light, the same for the light from around (steps of 0.25), the light from further left, right, higher, lower (15 degrees), a wider and a narrower angle of view (5 degrees, also for the view that is shown), and opening at the file's camera or the free one. Taken by the agent that built it: these steps, that they write for this model alone (the existing actions carry a thing's settings to its type or to all), and no keys by default. They are found in the search (Ctrl+K), and the user's own keys reach them: `model_narrower = ["f9"]` under `key_bindings` in the settings (then still in `open.json`) was tried. There is no place in the app yet where a key is given to an action; that is the same for every action. The limits have no actions: they need a number typed in.
- **Turning a model freely** instead of with up staying up isn't built; nobody has asked for it. If it's wanted, the proposals are: a drag works like a trackball (the model follows the pointer around the axis across the drag); the setting is a switch per model like the others, `"model": { "upright": false }`; and a view is leveled when the setting is switched back (it keeps where it looks and drops the roll).
- **Flying through a model with held keys** (the user: "should wasd on model browser work"; built on the coordinator's word). Taken: Q down and E up, not Space and C, as Space is to hold for dragging on boards; Shift three times as fast; speed 0.4 of the distance to the orbit's center a second; flying moves the orbit's center along instead of a second camera style with a switch; up and down follow the scene's up, not the camera's.
- **Downscaled textures** are said beside the model's name with their size now, not as a notice at every opening (the user called the old notice "slop"). Taken, not asked. Open: an information window (Ctrl+I) for models that lists them.
- **A model in an archive** opens and has a preview as in a folder, and a `.gltf` there takes its `.bin` and textures from the entries beside it. Taken: it's read as a whole, so up to 256 MiB ("Can't read this model: files over 256 MiB can only be read from a disk."); the preview's limit of 64 MB is the same as on a disk. Open: PDFs and database tables in an archive still show only their name, as models did, because their readers take a path; and a web page doesn't open archives as folders at all.
- **VRM avatars** open as models, face the viewer in both versions, and have their metadata under Ctrl+I. Taken: MToon materials are shown flat, in their base color and texture without light (the stand-in their specification allows); the shade color isn't drawn, as it isn't cheap (docs/models.md, "Avatars"). Taken: a tile is the avatar's own thumbnail if it has one, as that took a tenth of the time of drawing. Open: expressions, spring bones and look-at aren't animated; in a web page tiles are drawn and "Show metadata" wasn't looked at; `license:` and the permissions can't be searched for.
- **`.vroid` (VRoid Studio projects) aren't shown.** pixiv doesn't document the format. One unofficial source (the README of JAmadoD/vroid-files-mcp, checked by its author against VRoid Studio 2.14) says it's a ZIP with `meta.json`, `v1model/meta.json`, `v1model/data.bin` (protobuf without a public schema: textures, layers, parameters) and `thumbnails/thumbnail.jpg`; nothing says it's encrypted. No file was looked at. If that holds, such a file already opens as a folder, where the thumbnail can be seen. To show it as "Preview only": one more entry in `lua/image/flattened.lua` with `small = "thumbnails/thumbnail.jpg"`, recognized by its ending, as it has no `mimetype` entry. Not built on one unofficial source; a file from the user's own VRoid Studio would settle it.
- **A model in a web page is drawn by the browser** (docs/models.md has the design; the user: "bandwidth AND latency????????", "consider downscaling textures + progressive streaming idk"). Four things in it are taken, not asked: (1) The parts arrive in order, the largest in the opening view first, and the textures small first and then sharp. There is no coarse stand-in for a huge mesh until a large model is seen to feel slow. (2) A model that is too heavy for the device shows a still picture from the computer, says so, and has the button "Load anyway" beside that note and in its menu (built; the coordinator's choice, as the user left it open: "up to u"). Too heavy is geometry above `max_web_page_geometry_mebibytes` (taken: 64, about two million triangles) under `model_limits`; textures in a page together stay below `max_web_page_texture_memory_mebibytes` (taken: 64). (3) Edges are smoothed by the browser's multisampling where `supersampling_per_axis` is above 1, not by drawing larger. (4) Nothing moves: animations aren't played, as in the windows. Is any of these wrong?
- **How smooth a model's edges are** is `supersampling_per_axis` under `"model"` (1, 2 or 3 times the size in each direction, drawn and made smaller on the card). Taken by the agent that built it: 2 as usual, that it's left out while a slow picture is drawn smaller during turning, that the page gets what the computer's setting says, and that a picture too large for it (more than 2^25 pixels when enlarged, which is 256 MiB on the card; a 3840 x 2160 window still gets 2) gets the next smaller factor without a note.

## Settings
- **Names and tables of `settings.toml`:** the list is in [settings.md](settings.md). Taken: `appearance` with `default`, `light`, `dark`, `by_type` and `by_path`, and the names there.
- **One value for everything** (the user: "cascade? hierarchy? general settings should maybe still exist"). Taken: `default` in tables such as `opacity` counts for each line that isn't there. What a later layer says with `default` counts more than a single line of an earlier one: an `opacity.default` for pictures more than an `opacity.window` for everything. Is that the order you expect, and is the name `default` right, as `appearance.default` has it, too?
- **"Make window more transparent"** writes `window`, `search_window` and `menu`, as it did, and leaves `default` alone. Taken: yes.
- **The clipboard's usual rules** aren't in the file until someone writes `rules`, which then replace all of them. Taken: this, so that better ones arrive with an update.
- **A changed setting is saved** three seconds after a change in the program, without Ctrl+S; what is typed in the settings window itself is saved with Ctrl+S like any file. Taken: as it was.

## Fonts and look
- **The system's default font** is what fontconfig has for `sans-serif` and `monospace`. GNOME also has a font setting of its own (`org.gnome.desktop.interface`), which GTK apps follow and which can differ. Taken: fontconfig only.
- **The page blurs only if `backdrop_effects` says so.** Taken: yes.

## Sharing and devices
- **Other devices can only change files over encrypted connections** unless that's allowed in the sharing window. Taken: yes.
- **A file that a device saves over goes to the trash** once per series of saves. Taken: yes.
- **A folder is only indexed after a click.** Taken: yes.

## Graphics cards
- **The private compositor of an agent also renders on the built-in graphics** during trials there. Taken: yes.
- **Films on the graphics card:** may it decode them, too? Until then, most of the processor time of a film is for decoding: 0.70 of 1.13 s per second for one of 3840×2160 at 60 per second, on a screen of that size, when the card showed 49 to 50 of them; 1.3 to 1.4 s in all now that it shows 60. The colors are already converted on the card. Taken: no.
- **A large film on a weak graphics card:** the built-in graphics of the Ryzen 9 9900X shows a film of 3840×2160 at 60 per second on a screen of that size, but only 35 to 36 pictures per second of one with 120. Should a film be drawn by the processor, or converted at a lower resolution, if the card is too slow? Taken: neither; the setting for graphics decides.

## Launcher
The design is docs/launcher.md; section 5 there has the reasons.

- **The launcher is the search window of Ctrl+K,** with the same sources, not a smaller thing for programs only. Taken: the same window.
- **Which sources are on at first.** Taken: files, actions, recent things, the app's windows, games, calculator and units, and applications after all of these. Everything else is off until switched on; packages are only asked when "pkg" is typed.
- **Sources that ask a server** (weather, stocks, web suggestions, some package searches) send what is typed. Taken: none is built. Planned: off at first, each says what it sends and to whom, and nothing is sent while typing, only on Enter.
- **Staying without a window, and starting at login.** Taken: off unless switched on; no start at login.
- **Starting other programs:** installed applications on Enter, started as the desktop would start them, not shut in. Taken: yes. A typed command line: not built. Entries that need a terminal: left out.
- **An empty field** shows actions and recently opened things, as before. Taken: yes; never a list of programs.
- **File search "feels a little expensive".** Opening the search window used to start listing all names below the current folder (8.5 s of processor time for 400,000 files). Taken: nothing is listed until something is typed; then the names are listed once and kept, in steps of a few milliseconds. Not done: a setting that turns file search off, or a key that starts it explicitly.
- **The key that calls it from anywhere.** Taken: Super+Space is proposed where the desktop asks; on Hyprland the app says which line to write and writes nothing itself.
- **Words that address a search to one source.** Taken: those of the user's own launcher (`pkg`, `game`, `steam`), and `in:games` as the full form.
- **Letters out of order,** so that "frfx" finds Firefox. Taken: no; parts of words in any order, and what is chosen often comes first.
- **A click beside the search window closes it.** Taken: only where the desktop tells the window that it lost the focus.
- **Passwords as a source.** Taken: no.
- **The other actions of a result.** Taken: not built; planned as the menu of a right-click, for the selected result.
- **What was typed and chosen is remembered,** to order results by use. Taken: yes, in the state file.
- **An application entry for the app** (`pdog.desktop` among the user's applications). The desktop's portal gives a key from anywhere only to a program that has one, and the desktop's menu and "Open with" of other programs need it too. Taken: “Add Pandora's Glass to the applications menu” writes it, and only that; without it the app says which command to set a key for.
- **Which folders are notebooks.** Taken: the person names each in the search window, with the folder in front; nothing looks for vaults by itself. Only Markdown folders (Obsidian) so far.
- **Which kind a notebook is** (Markdown as in Obsidian, a Logseq graph, Org files). Taken: found out from what is in the folder when it's named, and written into the settings (`notebooks`) where it can be corrected; the search window doesn't ask.
- **Naming a notebook could index its folder, too,** so that the notes' text is found from the start. Taken: it doesn't; a folder is only indexed when somebody chooses that, and the message that names the notebook says how. An index is a readable copy of the notes' text in the app's cache folder.
- **Finished tasks in the search.** Taken: only unfinished tasks of notes are listed.
- **The app's own actions when no window is open** (clipboard history, indexed folders). Taken: listed first in the search while nothing is typed; notices then appear in a small window of their own.

## Picking colors
- **Whether a color can be picked from other programs' windows as they are,** without what is behind them. Taken: no, only the mixed color. Hyprland can hand out single windows (`hyprland-toplevel-export-v1`), so it could be built there; whether they keep their alpha was not checked.
- **What a picked color becomes where only opaque colors are allowed,** as in the appearance settings. Taken: the alpha is dropped.

## Converting and automating
- **Converting between formats** is designed in docs/converting.md and built for one open picture; for many at once only what is below a UI is built. Section 8 there has 14 questions with what was or would be taken (where copies go, encoders and H.264, and others).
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


## Fitting, tiling and nine-patches
Taken by the app's agent, not settled by the user.

- **Names of the settings.** Taken: `picture.scaling_mode` and `picture.nine_patch_edges_pixels`; for the picture behind transparent ones `transparent_picture_background = "picture"` with a table `background_picture` (`path`, `scaling_mode`, `scale`, `nine_patch_edges_pixels`).
- **Names of the modes.** Taken: `fit`, `cover`, `stretch`, `center`, `tile`, `mirrored_tile`, `nine_patch`, `tiled_nine_patch`. `fill` is avoided, as it means `cover` in desktop settings and `stretch` in CSS.
- **What a mode is set for.** Taken: S and the menu change it for this picture and remember it; "Apply this appearance to all windows of this type" makes it the one for all pictures.
- **The key S** goes through all eight modes in turn. Open: whether only the common ones, such as fit, cover and tile.
- **Where tiles begin.** Taken: at the top left, as in CSS, not in the middle of the window.
- **A picture opened as `.9.png`** is shown as it is, with its marks. Taken: only the nine-patch modes, tiles and `stretch` leave the marks out.
- **A background without a mode.** Taken: `cover`, as desktops do.
- **A picture behind windows of other kinds,** such as folders and texts. Taken: only behind transparent pictures so far, as with the checkerboard.

## Screenshots, the dialog for a place, and the portal
Taken by the app's agent, not settled by the user. The design and its reasons are in docs/capture.md, section 5, with the same numbers.

1. **Where a screenshot lives until it's saved.** Taken: as a draft in the app's state, not among the person's files. Built as a PNG file in the state folder (`drafts/`), so that opening, restoring and unsaved changes work as for any file.
2. **Closing an unsaved screenshot.** Taken: closing keeps the draft, and the search lists closed ones ("draft" narrows to them). Like unsaved changes, a draft isn't forgotten after a time: it stays until somebody saves it or deletes it in its window. Open: whether drafts that nobody opened for long should go by themselves.
3. **Whether the window closes after Copy or Save.** Taken: yes for one that the key from anywhere started, no otherwise, as one setting. Not built: no window closes after Copy. After Save, the draft's window is replaced by the saved file's.
4. **An ordinary window, or the frozen screens with the editor on top.** Taken: the ordinary window first; the covering form later.
5. **What is captured.** Taken: all screens, without the pointer. Screens with different scales are joined at the densest one's, the others enlarged, and the window says so.
6. **Whether the app may write `portals.conf`.** Not taken: asked of the user.
7. **Which portal interfaces, in what order.** Not taken: asked of the user.
8. **Whether a program's request may start the app.** Not taken: asked of the user.
9. **The app's own dialog or the system's.** Taken: its own, which is what is built. The system's as a choice isn't built.
10. **The command line.** Taken: `bin/pdog do <action id> [arguments as a JSON object]`, for actions that need no window. A file called `do` is opened with `pdog -- do`.
11. **The key.** Taken: Print is proposed, and nothing is bound by the app: `desktop.global_shortcuts` is empty until the person names an action in it, and then the desktop is asked. The app never writes a compositor's configuration; where a desktop has no such shortcuts, the person binds a key to `pdog do capture_screen`. Each action that proposes a key has two actions that turn it on and off ("Take a screenshot with a key from anywhere"), and they say the command to bind where the desktop gives programs no keys. The shelf's key is the same mechanism (`pdog do shelf`).
12. **The wheel in Edit.** Taken: four actions (next and previous tool, thicker and thinner), the plain wheel changes the size while a drawing tool is active, Ctrl+wheel stays zoom. Built as bindings like any other: `thicker` and `thinner` on the plain wheel, `next_tool` and `previous_tool` on `]` and `[`. Open: which keys; the tools go around from the last to the first.
13. **A font for the text tool.** Taken: the app's font chooser, after everything else. Not built.
- **A name that is taken.** Taken: "Save as…" replaces nothing; the new file gets a number, as everywhere in the app. Open: whether to ask about replacing, as other programs do.
- **A name without a known ending.** Taken: a picture is saved as PNG and `.png` is added.
## The shelf

[shelf.md](shelf.md) has the reasons.

- **The shelf inside the clipboard history,** as its pinned part. Taken: yes, one store.
- **Opening it during a drag.** Taken: only a key, Ctrl+Alt+S. An edge of the screen could be added.
- **A file dragged in from another program is moved when it's dragged out into a folder of ours.** Taken: yes, if that program allowed moving.
- **Things stay on the shelf after they were copied somewhere.** Taken: yes; only moving takes them off.
- **Ctrl copies and Shift moves.** Taken: yes, in every drag.

## Another program asking the person

[asking.md](asking.md) has the design and what is built.

- **The buttons** are "Accept" and "Give up" for a file or text that was handed in, and "Send" and "Don't send" for something new. The user said "accept/cancel buttons possibly". Taken by the coordinating agent: these words; "Cancel" beside a window reads as canceling the edit.
- **Keys.** Taken: Ctrl+Enter accepts. Nothing gives up by a key: Escape closes too many other things first. Both are actions, so a key can be bound.
- **After Accept or Give up the window closes.** Taken: yes, as an editor that a program started would. Give up with something typed into a file leaves it as unsaved changes for the next time the file opens.
- **Closing the window** (the usual `"closing": "ends"`) answers with status 2 and the file as it is on disk; what was typed and not saved stays as unsaved changes, and isn't written. `"accepts"` writes it.
- **One ask per thing.** A second ask about the same path is refused (status 4) while the first is open.
- **A path where nothing is.** Taken by the coordinating agent: an empty text that is written there on Accept, as an editor does; nothing is created before.
- **The thing that is asked about** opens with Edit on for an ask. Taken by the coordinating agent. It then opens that way the next time too, as a window remembers how it was. Open: whether an ask should leave that as it was.
- **What was typed and not accepted** stays as unsaved changes of the file. When the asking program writes the file anew before it asks again, as `git commit` does after a commit that was aborted by closing the window, the old typing comes back inside the new content, at the place it had. Taken: left so, as nothing typed is thrown away anywhere in the app. Open: whether Give up, or closing, should discard what was typed for an ask.
- **A file that is asked about opens with the cursor at the start,** and the size, place and view that its window had the last time are forgotten, unless it has unsaved typing. Taken: that; `git commit` writes its message file anew each time, and the remembered cursor landed inside its comment lines.
- **A wrong `do ask` when the app isn't running** (status 4) still starts it, with the search window. Taken: left so.
- **`git` prints the path** that `ask` answers with, since an editor's standard output goes to the terminal. Taken: left so; the result of an ask is its output.
- **Who asks** is the program that started the waiting command, passing over shells that run a command line (`sh -c`). Wrappers like `env`, `timeout` or `sudo` are named as they are. Taken: that; a caller can't say its own name, so it can't pretend to be another.
- **A view that can't save without asking for a place** (a picture that isn't a draft, in some states) answers Accept with "save or discard the changes first". Taken: that, instead of a dialog inside an ask.
- **"Waiting for you" is a list in the search window,** like the clipboard history, not a folder in a window like the shelf. Taken: that; it has no key by default.
- **A notification only when the window isn't in front** one second after the ask began, and none for `show`. The need `"notify"` for `show` isn't built.
- **A new window can't be opened behind the others:** the compositor decides whether it gets the focus. Taken: the app doesn't ask for the focus without a token from the caller, and nothing more.
- **`getsockopt` is bound from the manual, not from the kernel's code** (data/c/claims/libc/looked-up.claims): the kernel's source wasn't on the machine. Open: have the claims that nothing is kept checked against net/socket.c and net/core/sock.c.

## Loading from the web and PDF
- **Pictures from the web in a document:** the user wants to allow them, by conditions: "eventually arbitrary conditions right? host, host+path, https only, all (i personally would be fine with enabling all) etc. optionally blocklists for e.g. tracking pixels too :0", "a global whitelist + per file, folder etc although folder maybe cant be 100% reliable", and the conditions "eventually the same language as everything else". Taken: nothing is loaded until allowed (web_access.md). Lists of trackers aren't read yet.
- **PDFium,** which reads PDF files: the user said "acceptable cost for now perhaps". Taken by the coordinating agent: it isn't in the repository, but downloaded after asking when a PDF is first opened, with its checksum in the repository.
- **Who builds PDFium.** Taken by the coordinating agent: the builds of github.com/bblanchon/pdfium-binaries for now, a third party. Open: whether to build it ourselves.

## Archives
Taken by the agent that built docs/archives.md, not settled by the user.

- **Changing an archive in the app** (dropping files on it, renaming and deleting inside). Taken: not possible, and the app says so; the readers could do it for ZIP, tar and asar, but it has no undo yet.
- **A drag out of an archive without a key.** Taken: it copies, and the archive keeps the entry.
- **Which files open as a folder.** Taken: every file that one of the formats recognizes and that no earlier view shows, so a docx, epub or jar opens as a folder of its parts. "Extract Here" is only offered by name (zip, tar, 7z, …) or in a window that shows an archive.
- **The name of the action.** Taken: "Extract Here", found in the search as unpack, unzip and untar too.
- **7z, RAR, xz, zstd and bzip2 need libarchive of the system.** Taken: found by the loader or `LD_LIBRARY_PATH`; it isn't shipped with the app, so on NixOS these formats don't open by default. Open, three ways:
  - *A setting for its path:* one field in `settings.toml` (say `archives.libarchive_path`) read through `pdog/settings.lua` and handed to `linux/libarchive_process.lua`, which already takes a path. Its dependencies (libz, liblzma, libzstd, libbz2) are found from the library itself on NixOS. Small, but the person has to know a store path that changes with updates.
  - *An installed `7z` as an implementation:* a Format beside `files/formats/libarchive_archives.lua` that lists with `7z l -slt -ba` and reads an entry with `7z x -so`, run through `linux/commands.lua` in its sandbox, found on `PATH`. Reading one entry starts a process each time, and for a solid archive unpacks what is before it, so unpacking everything should be one `7z x -so` of all entries read in the listing's order. It also covers formats that libarchive doesn't read (and `unrar` the newest RAR). About 200 lines; on NixOS `7z` isn't installed by default either.
  - *Shipping libarchive* in `native/`, built as the other libraries are: works everywhere without a setting, and costs about 1 MB per platform and its dependencies.
- **A failed or stopped unpack** removes what it wrote. Open: keep it when it was stopped by the person.
- **A ZIP with only DOS times** gets the time of unpacking, because its time zone is unknown. Other unpackers take the reader's zone.
- **The limit against archives that unpack to too much.** Taken: the free space of the disk; no limit of its own and no question before a large one.
- **Files for other programs** are unpacked into the app's cache folder when a program asks for them, and removed after a week. Open: whether that is soon enough, and Flatpak programs can't read them.


## Krita and OpenRaster files
Taken by the agent that built it (docs/media.md, "Files with a flattened image inside"), not settled by the user.

- **Which image for what.** Taken: `mergedimage.png` wherever the image is looked at; `preview.png` only for thumbnails and tiles that ask for at most 4/3 of its size (it's 256 px at most).
- **A file without the full image** (`.krz`). Taken: its preview opens as the image, 256 px, with "Preview only: the file has no full-size image." kept beside the name. Open: whether it should rather open as an archive.
- **A layer is one line:** "Paint layer · visible · 100% · normal". Taken: that. Open: whether kind, visibility, opacity and blend mode should be separate entries, which is four times the lines.
- **Hover previews.** Resting on an item of a list for 0.5 s shows its small picture or the first lines of its text next to the pointer. Only what the list has loaded anyway, so no file is read for it. The pointer passes through; it goes on a key, a press, scrolling or leaving. Not in tiles, which show the same, nor beside an open side preview. It's opaque even if menus are transparent, as text over the text of other rows can't be read. `hover_previews = false` turns it off. Open: colors and links in texts, and whether tiles should show a larger one.
- **A board opens for reading, as everything else.** Items can be selected and copied, links open, and a double click on an item or "Edit" (Ctrl+E) begins changing it; the first tool is "Select". Taken: that (before, a drag moved an item at once, and "Edit" only showed the tools). Open: whether boards should be an exception, as they are in Excalidraw.
- **"Show as archive" is a view in the file's own window,** as "Show as text" is, on Ctrl+T with the other views, and is offered by the content. Taken: that (it was a second window before).
- **Blend modes are shown as the file names them** (`normal`, `svg:multiply`), not translated.
- **A full image over 256 MB** isn't shown, and the preview isn't shown instead. Taken: that, as the preview would pass for the image.
- **A file whose full image can't be decoded** opens as an archive with the reason. Taken: that, not the preview.
- **`.kra` files that older versions of this program couldn't show** had that remembered among the thumbnails. Taken: all remembered failures are tried once more (`FAILED_THUMBNAILS_VERSION` in `image.thumbnails`).

## Boards
Taken by the app's agent for the design in [boards](boards.md), not settled by the user.

- **Space+drag pans a board** (step 4 of the boards). Taken, all changeable later:
  - Space alone does nothing on a board today. If a key is bound to it (`key_bindings`), that runs when Space is let go, and not if a drag began while it was held. A click without a movement while Space is held counts as a drag here. Or should only a real movement count?
  - Letting Space go during the drag doesn't end the pan; the button does.
  - The pointer becomes a hand only once it moves after Space went down.
  - Everything that can be moved in its window pans with it (the coordinator's word): images larger than their window, also while they're cropped, 3D models, folders, texts, PDFs. Where Space also does something, such as playing a sound in a folder, that happens when Space is let go, and not after a drag. On a video Space still acts at the press. Not in the page, except for boards, and not on Windows, which doesn't tell the app when a key is let go.
  - In a table or tree that has the keyboard, Space selects, and in a text that is edited it types, so neither pans with it.
- **Clicking a file on a board** selects it; a double-click or Enter goes into it, so that the wheel scrolls its text. Otherwise the wheel moves the board.
- **Dragging from empty space** selects an area, as in Excalidraw, although it pans a picture. Panning is the wheel, the middle button, or a drag with Space held.
- **A finger** that drags from empty space pans, as a finger has no wheel. Taken: an area is only selected with a mouse or pen.
- **Ctrl+plus, Ctrl+minus and Ctrl+0 in the page** zoom the whole page, as the browser does, both over pictures and boards; Ctrl+wheel and two fingers zoom the picture or board. Taken: this, as people with poor sight rely on those keys.
- **A tool stays in use after something was drawn,** on boards as on pictures; Excalidraw goes back to selecting. Taken: it stays, so that several can be drawn; Escape ends it.
- **Duplicating what the app can't show** (an item of a kind it doesn't know). Taken: it's left out; the item itself stays in the file as it is.
- **What is on the clipboard after copying items.** Taken: the items as the app's own type (`application/x-pdog-board`), and their texts as plain text for other programs. Not Excalidraw's own clipboard format, so Excalidraw can't paste what was copied here, and elements copied in Excalidraw arrive here as a text of JSON. Open: whether to offer and read that format as well.
- **Where pasted items go.** Taken: the middle of the visible part, and each further paste there 20 units to the right and down. Excalidraw pastes at the pointer.
- **Ctrl+C and Ctrl+X with nothing selected** on a board mean the file, as in any window. Ctrl+V always means the board (and the drawing, while the select tool is in use on an image): pasting the clipboard as a new file is still in the menu as "Paste", beside "Paste items".
- **The labels "Copy items", "Cut items", "Paste items",** as the menu also has "Copy", "Cut" and "Paste" for the file. Open: better names.
- **A pasted image on a JSON Canvas** is left out, with a notice: the format has no embedded images, and writing an image file beside the board at the moment of pasting (as Obsidian does) would write a file before the person saves. Open: whether to do that anyway.
- **Pasting between kinds of boards** leaves out what the target can't hold and says how many ("Pasted 5 of 16 items. The others aren't supported here."). A shape with text becomes a text; shapes without text, pen lines and images don't go onto a JSON Canvas; files of a JSON Canvas don't go into Excalidraw; arrows only where both ends came along. Colors aren't carried between Excalidraw and JSON Canvas, as a card's color is its whole background.
- **A pasted file** becomes, in Excalidraw, an embedded image if it is one (up to 16 MB), otherwise a rectangle with its name and a link to its path; on a JSON Canvas a file node, if the file is in the vault. In the page, only images of the device can be pasted, as other files aren't on the computer.
- **Over an image, pasting takes items and text only.** Taken: an image pasted while the select tool is in use is refused with a notice, instead of opening as a new file.
- **Excalidraw's hand-drawn look.** Taken: clean lines at first; the file keeps its look for Excalidraw.
- **How many files on a board are live at once.** Taken: 12, of these 2 films and 2 models; the others show their preview.
- **The background color that Excalidraw keeps in a drawing** is shown, opaque, in the dark mode turned around as Excalidraw does it. Taken: if the settings say how opaque windows are, it has that opacity.
- **Web addresses on a board** are cards. Taken: nothing is loaded before a click.
- **tldraw.** Taken: reading only, and later.


- **A text file on a board is live** (built for JSON Canvas in windows; docs/boards.md). Taken, each open:
  - A Markdown file is shown formatted there, as in its window, and Ctrl+E in it switches to its text. The alternative is its text from the start.
  - Escape ends editing first and leaves the file with the next press. A click outside leaves at once.
  - Its controls ("Done editing", Save, "Unsaved changes") are only there while the focus is in it; a text with unsaved changes has no sign on its card otherwise.
  - Its text is drawn at the board's zoom, so at a small zoom it's too small to read; below 96 by 64 pixels the preview is shown instead.
  - A double-click on a live file goes into it and no longer opens its window; "Open file in new window" is an action for the selected file.
  - Closing the board asks nothing about the text's unsaved changes: they're kept as those of a closed window.
- **A very large change that isn't saved yet, and a crash.** A step of more than 500 edits (20,000 items moved at once) is written to the kept state in slices over about a second, so that the drop doesn't stutter. Closing the window or the app in that time keeps it; a crash or loss of power in that second loses that one step. Taken: accepted. The alternative is the stutter at the drop.
- **After saving, the board is read from its file again** and drawn anew, which for 20,000 items takes about 400 MB for a moment. Taken: kept, as that shows what is really in the file, also when another program changed it meanwhile. The alternative is to keep what is shown and trust that it equals the file.
- **A closed line with a fill** (a filled triangle drawn with Excalidraw's line tool) is only selected by a click on its outline, as every line is; a click inside it selects nothing. Excalidraw selects it from inside. Taken: left so. Open: whether the inside of a filled line should count.
- **A text field that is open on a board when its editing ends** ("Done editing", Ctrl+E) stays open, and what is typed into it is still applied, although the board is view-only by then. Taken: left so, as the field was opened while editing. Open: whether ending the editing should apply the text at once, or discard it.

## Lists of things that aren't files
Taken by the agent that wrote the design in [lists](lists.md), not settled by the user. Nothing is built.

- **Squares, while the pointer rests.** With nothing selected, scrolling goes toward the square under the pointer, and after each step the squares are laid out anew. Taken: the folder first scrolled toward stays the target until the pointer moves 8 pixels or a button is pressed, and is drawn as hovered meanwhile. Otherwise each step would go toward whatever landed under the pointer.
- **Squares, when the selection is the shown folder or above it.** It gives no direction then. Taken: the square under the pointer is the target.
- **Asking before ending things.** Taken: only "Kill" asks, as the one function marked destructive; "End" and stopping a service don't, and say that they can't be undone or offer Undo. Ending something that the app itself runs under, such as the desktop session, asks too.
- **A list that re-sorts while you look at it.** Taken: the order stands still while a pointer button is down on it or a menu of it is open, and otherwise follows every update. Open: whether it should only change on a key or click.
- **Whose processes are listed.** Taken: everyone's, as far as the system shows them; only your own can be ended.
- **How often processes are measured.** Taken: every 2 seconds, a setting, and only while a window shows them.
- **Sizes in disk usage.** Taken: the files' own sizes, with a note that holes, compression and shared blocks aren't seen. Space actually taken on disk is later.
- **Which systemd units.** Taken: services and timers; sockets, mounts and targets not yet.
- **Processes and services in the page shared with other devices.** Taken: not handed to them.

## Character cards
- **"Show as card" and "Show as chat" are views in the file's own window,** as "Show as text" is, on Ctrl+T with the other views. Taken: that (it was a second window before).
- **`default_view.character_card = "card"`** opens a file with a card as the card; "Show as image" goes back, and a window that went back stays so after a restart. Taken: that.
- **"Show as card" is offered only for a file with a card:** JSON that begins as one, and a PNG whose chunks hold one, for which the bytes that the image's view has read are walked once. Taken: that.
- **What the card shows:** name, creator, character version, tags, the long texts, alternate and group-only greetings, example messages. Taken: no picture, lorebook or extensions, which the info panel has.
- **`{{user}}` is shown as "You",** `{{char}}` as the nickname or name. Taken: other placeholders, such as `{{time}}`, stay as written.
- **A card field with the escapes `\r\n` as text** (a card that was escaped twice) shows them as text. Taken: left, as that is what the file says.
- **A long text unfolded in the metadata window** is at most 320 pixels high and scrolls inside its row, as every document that isn't a window's main part. Taken: that. Open: whether it should be as high as its text, so that only the window scrolls.
- **Which texts fold there:** those of more than 80 bytes or more than one line; shorter ones are shown as before, with `{{char}}` as written. Taken: that.
- **A version 1 card as JSON whose description is longer than 4 KB** isn't recognized by its beginning, as only `name` and `description` are seen there and many other files have both. Taken: left; such a file has no "Show as card".
- **The index reads every file again once,** as the properties reader has a new version (the property `contains`). Taken: that.
- **A chat opens at its first messages,** as every document does, and "Last" goes to the end once the file was walked. Taken: that. Open: whether it should open at the latest messages, as chat programs do.
- **A recognized chat still opens as JSON Lines,** with "Show as chat" beside the other views; `default_view.sillytavern_chat = "chat"` opens it as the chat. Taken: that. Open: whether the chat should be what opens.
- **What a message shows:** name, `send_date` as the file has it, the text, other swipes folded. Taken: nothing of `extra` (model, reasoning, token counts), which the tree view has.
- **Cards in the web page.** Taken: not there. A page can't read the bytes of a PNG, so the computer has to read the card for it.

## Checking scripts, and running them

- **A missing interpreter is a warning, not an error.** `#!/bin/bash` is right on most computers and wrong on this one. Taken: warning; a file that isn't executable is a hint.
- **Checkers run when a file opens,** not only in edit mode, also in the side preview. Taken: yes, as they are shut in.
- **Checkers are shut in by default** (`text_checking.confine_checkers`), which needs bubblewrap; without it they don't run, and nothing says so but the setting's description. A shut-in checker is handed the person's own settings files for it, which its entry names (`~/.shellcheckrc`, `shellcheckrc` and `shellcheck` in the XDG config folder), read-only. It doesn't see a checker installed below the home folder, or files that a script sources from outside the folder it was handed. Taken: that.
- **Which folder a shut-in checker reads:** the nearest one from the file's upwards with its settings file, else the file's. The search stops below the home folder, so `~/.shellcheckrc` never makes the whole home folder readable.
- **Servers for code are on by default** (`code_help.enabled`), always shut in, and start only with "Edit" or a question. Taken: yes. There is no setting to run one that isn't shut in.
- **Keys for definitions and uses:** F12 and Shift+F12, as in VS Code. Taken: those.
- **A definition in another file opens in a window of its own,** as every file does, and Back leads to the window one came from. Taken: that.
- **Trusting a folder,** so that servers such as rust-analyzer can work there. Not built; documents.md, "Help while writing", says what it would take.
- **Sourced files:** ShellCheck follows them only if its settings say so (`external-sources=true`). Taken: its own default.
- **The first line of a script is always checked;** only `problem_markers` turns its marks off. A switch of its own?
- **ShellCheck itself wasn't run:** it isn't installed here. Built against shellcheck(1) (`--format=json1`), tried with a stand-in that prints one finding in that format.
- **The web page** gets neither yet. The path exists (`pdog/device_helpers.lua` gives a LanguageAssistant by file name, `page/helped.js` marks what it finds). Needed: these LanguageAssistants added there, and a decision, as a device's text would be checked by programs of this computer: the first line tells the device which programs this computer has, and a checker would have to run with no folder at all.
- **Run starts a file with all that the person may do,** not shut in: a script is run to do something on this computer. So "Run…" is only an action, never what opening a file does, and it asks first. A setting to shut runs in?
- **The question is asked once per version of a file** (its size and times), and again after the app restarts. Enter is on Cancel. Taken: agreement isn't kept on disk. The question isn't marked as dangerous yet: that marking (`is_destructive`, commit 7704509e) isn't in `together`.
- **What runs is the file on disk.** With unsaved changes the question says so and its button is "Save and run"; nothing is saved without that.
- **A run ends with its window, and with the app.** The program is told that its terminal is gone, and ended 3 seconds later if it's still there. The keeper process that lets terminals outlive the app isn't used. Should a run go on when its window closes?
- **A window that comes back after a restart starts nothing:** it says "Not running." and has "Run again", which asks.
- **Which files get "Run…":** in a folder those that can be executed (their rights only, no file is read for a menu); in a file's own window also one whose first line starts with `#!`. No arguments, no `.desktop` entries, no file without a `#!` line that can't be executed.
- **While a program runs, its window has the keyboard,** Ctrl+K too, as in any terminal; "Stop" is a button above the window. After the end the keys are the app's again.
- **The web page** has no "Run…": it would start programs on this computer from a device.
- **"Move to trash" and "Rename" are offered in a run's window** as in every window of a file, and mean the file.

## Texts that are long because the interface lacks something
From the rewrite of the app's texts ([texts.md](texts.md)). Each of these texts was cut to the fact; what would let it be shorter, or say more where the person asks for it, isn't built. Most valuable first.

- **A notice can't carry an action.** A notice is a string: `say(text)` in `lua/pdog/resource_window.lua` keeps it in `said` and clears it on a timer, `pdog.notice.open(options, text, clicked)` makes the whole notice one button, and the 68 `around.say` calls in the views pass a string through. So notices name an action in quotes and the person has to search for it. Texts it would shorten:
  - "Files dropped on the desktop now open in Pandora's Glass. … To turn off: “Stop accepting drops on the desktop”." (button: Turn off)
  - "Clipboard history is on. … To turn it off: “Turn off clipboard history”." and "Clipboard history off. … To delete them now: “Clear clipboard history”."
  - "Notes in “x” are now searched. Names only. “Index this folder” adds their text." (button: Index)
  - "Pasted the browser's converted copy. “Download original” gets the original file."
  - "Large model: shown as a picture." (button: Load anyway, which exists as an action)
  - "Not saved. Saving removes the result of the formula. Save again to confirm." (`lua/tables/table_edits.lua`: a confirmation done by saving twice)
  - "Connection lost. This may not have been done." in a web page (button: Retry)
  - "The schema is on this computer or the local network: X. To use it, choose it with “Choose schema…”." (button: Allow)

  What the notice code would need: `say(text, action)` with `action` an action id from `shipped.people`, so the label, the key and the search entry are the action's own and nothing is worded twice; the control that shows `said` beside the window's name draws that action as a button after the text, and the page's twin does the same; a notice with an action stays while the pointer is over it or the keyboard focus is on its button, and otherwise as long as now; `pdog.notice.open` gets a second button beside the text, which today is the only one. `say(text)` without an action stays as it is, so no call has to change at once. Taken: nothing built.
- **A notice has no details.** A window shows one line. A model shows only the first notice that isn't minor, and nothing displays `lack.details` (which textures, which primitives), so the others are never seen. The same for "Unsaved changes that no longer apply: 3." on boards and tables (which ones), "items whose "x" can't be read: 12" in an index, and "No errors. Schema keywords not checked: …". A place in the info panel (Alt+Enter) for the notices of a window and their details would hold all of them. The models agent is moving the downscaled-textures note to the line beside the name; the list of textures still needs this place. Taken: nothing built.
- **The sharing window explains in paragraphs:** the proxy, that the URL isn't encrypted, the warning about the home folder, what happens to previous versions. Shortened, still five. They need a help page or a part that opens on demand; a notice with an action doesn't fit, as they are about a state and not an event. Taken: nothing built.
- **Missing libraries tell the person to run a script:** "Videos need FFmpeg, which isn't installed. To build it, run X.", "Can't load FFmpeg (…). To rebuild it, run X.", and the same for the image libraries. PDFium already has a Download button in its view. With an action on the notice (first entry) these become "FFmpeg isn't installed." and a Build button. Taken: nothing built.
- **The global shortcut hint is a command line in a notice:** "To use “Shelf”, bind a key to this command in your desktop's keyboard settings: pdog do shelf", and two lines of Hyprland configuration. It can't be selected or copied from a notice. A Copy button on the notice, or a help page with the line per desktop. Taken: nothing built.
- **Upload progress in a web page is a sentence** with a percentage and "Press Esc to cancel." There is no progress bar and no Cancel button, which a phone needs, as it has no Esc. Taken: nothing built.
- **A limit that was hit has no way to the setting.** "… Using the CPU instead." (the GPU setting), "some folders are rescanned every 15 minutes: inotify watch limit reached" (a system limit, with nowhere to say how to raise it), the model limits (`max_texture_memory_mebibytes` and the others), and a read-only settings file ("Changes apply and are kept, but not in this file.", with nowhere to say where they are kept). An action on the notice that opens the settings file at that setting would do for those that are settings. Taken: the texts name no setting.
- **The link for a browser on this computer says when it expires in a sentence:** "It works once and expires after 5 minutes." A countdown beside the link would replace it. Taken: nothing built.

## Reading and editing

- **Unbound letters in a text that is read** show "View only. Press Ctrl+E to edit.", as tables do. Taken: that, and no type-to-find, as Ctrl+F is there and letters can be bound.
- **Delete in a text that is read** does the same and doesn't move the file to the trash, unlike in images. Taken: that, since somebody who selects a word and presses Delete means the word.
- **Double click in a text that is read** begins editing, so it doesn't select a word there. Asked for so; selecting a word needs a drag then. Open: whether to select the word and leave editing to Ctrl+E.
- **A copy of an SVG** is as large as it's shown, so zooming chooses the size. Taken: that, with the size in the list of formats and no field to type one.
- **The width of a line drawn over an image** counts pixels of the file, so "2 px" over a 16 × 16 icon is an eighth of it. Taken: left so.

## Audio played in a folder
Built on the user's "we still cant play mp3s in file browser itself" (media.md, "Audio in a folder"). Taken without asking:

- **A video or audio file in its own window and a file that a folder plays** can play at the same time; only the folders' files end each other, and the window of the same file takes it over. Or does starting anything pause everything else?
- **Keys in the folder:** Space (and K), M, and the media keys while a window of the app has the keyboard. Left, Right, Up, Down and Home keep moving through the folder, so seeking and volume are on the bar. **MPRIS** (media keys when another window has the keyboard, and the desktop's display of what plays) is not built: see media.md.
- **In the list layout** an audio file's cover isn't shown, as the control is in its place.
- **The control is a character** (▶, ⏸), not the bar's drawn sign: a `ui.page_description` ButtonElement takes a text or a named picture.
- **In a page** nothing moves with the sound yet (an AnalyserNode behind `Voice.look()` is missing), and a visualization chosen there couldn't be kept in the computer's settings.
- **A renamed or moved file** that plays is stopped, as it's found by its name in the folder.

## Model weights and programs
- **What opening a .gguf, .safetensors, .exe or ELF file shows.** Taken: its metadata as a tree, since it has no other view (metadata.md). A program that is also an archive opens as the archive, and "Show metadata" shows the rest.
- **A long text in the tree** (a chat template, a manifest) is shown whole and wrapped, as for image metadata. Taken: that; folding long texts would be a change to the tree for every file.
- **The tensors' table** is reached with "Show as table" on the "Tensors" row, not shown at once. Taken: the facts first. Its totals are in the facts ("Parameters", "Tensor data"), not a row of the table.
- **A vocabulary of 150,000 tokens** is in the tree as one folded row; making it took 0.28 s and 110 MB in a trial, in the app's own process. Taken: accepted. Reading it in another process, or leaving large arrays out until they are unfolded, would avoid the pause.
- **`quantization` of a safetensors file** is the data type of most of its parameters ("F16"). Taken: yes, so one column and one search name cover both formats.
- **The icon of a Windows program isn't in its info window,** only in folders. Taken: nothing built; the tree would need a row that is a picture.
- **"Signed by"** names who the file says signed it. Taken: no check of the signature or the chain, and no word for "not verified" beside it.
- **Programs on Linux have no ending,** so "Show metadata" isn't offered for them in a folder, where only the name is known; opening one shows it. Taken: left so.
- **In a web page** none of this is shown: the page has no tree for data files and no image metadata either.

## Shortcuts from the search window

- **Where a shortcut is set.** Taken: only in the search window, which lists every action that applies now. The marking menu and ☰ show shortcuts, but a press there runs the action. An action that doesn't apply now, such as "Save" without changes, isn't listed, so its shortcut can only be set in the settings then.
- **A new shortcut replaces all that the action had.** Several for one action are still possible in `settings.toml`.
- **A shortcut that was taken from another action** doesn't go back by itself when the taker gives it up; Delete on the other action restores it. Taken: this, as in other programs.
- **In a web page** the search window shows shortcuts but can't set them.

## Comparing two files

- **Which one is the base.** Taken: the older one, by when it was changed. There is no action to swap them.
- **What is typed in the older file and not saved** isn't compared; what is on the disk is.
- **One file with one from elsewhere** can't be chosen yet: both have to be selected in the same list. "Compare with…" could ask for the second.
- **Images** aren't compared. **In a web page** there is no "Compare", as a file has one window there.

## Thumbnails on the disk

- **Where.** Taken: in the app's own cache folder. The desktop's standard folder (`~/.cache/thumbnails`) would share them with other file managers, both ways: theirs appear here at once, ours there. It would also mean that permanently deleting a file here deletes other apps' thumbnails of it, as the standard asks. Should they be shared?
- **How much.** Taken: up to 500 MB (`max_thumbnails_megabytes`; 0 keeps none).
- **Nothing is kept** of files on an encrypted or removable disk, unless the cache is on the same disk.
- Permanently deleting a folder doesn't delete the thumbnails of the files in it yet; they go once the limit is reached.

## Folders in one window (December 27, 2026)

- **Settings of a folder, such as its side preview,** stay the folder's: going from one with a preview to one without hides it, and the window keeps its width. Taken: that.
- **What a window grew by for a side preview** is the window's, not the folder's (`preview_grew` in what the window remembers). The user hasn't said. Taken: going to a folder without a preview leaves the window as wide as it is; a preview that is then shown, there or in the folder gone back to, takes that room instead of making the window wider again; hiding a preview gives the room back, in whichever folder. After that, Back to a folder with a preview brings back the wider window of that visit, and hiding the preview there doesn't narrow it. Should the window get narrower already when a folder without a preview is gone to?
- **A frame from within a row of the list layout** begins left or right of what the row shows, at any height of the row: beside the picture, the name and the other texts. Taken: only how far across counts, as a name is 16 pixels high in a row of 30, and only where rows reach across the window; a tile is carried from anywhere in it, as before.
- **Backspace** goes to the parent folder, as on Windows. Moving to the trash is Delete only, as before.
- **A folder that is open in another window already** is shown in both when it's gone to; that other window doesn't come forward.

## Hide all windows (December 27, 2026)

- **What it is.** One action, "Hide all windows" (in the search it reads "Show all windows" while they're hidden): every window goes away and comes back on its workspace, at its place and size, the one used last focused. Nothing is closed or saved. Taken: that.
- **Sound while hidden.** The user hasn't said. Taken: it keeps playing, as with a minimized player on every desktop, and because pausing would leave no way to have music without windows, while the media keys still pause it. The setting `sound.while_windows_hidden` is `play` (default) or `pause`: with `pause`, every audio and video that plays (a file's own window, a file played in a folder) is paused when the windows go and plays again when they come back. Is `play` the right default, and should a video be treated differently from audio?
- **Hyprland:** through its socket, the windows go to a special workspace of the app's own (`special:pdog`). Stacking order is Hyprland's after the move back; only the last used window is raised by its focus.
- **sway:** through its socket, the windows go to the scratchpad and come back. Taken: the scratchpad and not a workspace of the app's own, since a workspace shows in the bar; the cost is that the person's own "scratchpad show" brings up one of the hidden windows. Windows the person had put into the scratchpad themselves stay there. A floating window comes back as it was, a fullscreen one fullscreen, a tiled one beside the container it stood beside with its share of the split, and a split that held only the app's windows is made again. Each output keeps showing the workspace it showed. Not exact: the share of a tabbed or stacked container, and which tab of it was in front.
- **KDE:** the windows are minimized by a KWin script and unminimized by another (`data/kwin/placing.js`). They stay in the task bar and the task switcher while hidden; a click there brings one back alone. Should they leave the task bar too (`skipTaskbar`)? Not tried: KDE isn't installed here.
- **GNOME:** only with the app's Shell extension (`data/gnome/pinning@pdog`), which minimizes and unminimizes; a copy of the extension installed before this has to be replaced. Without it the action says "Can't hide windows: needs the app's GNOME Shell extension." A program can minimize its window on GNOME by itself (`xdg_toplevel.set_minimized`) but can't bring it back, so that isn't used. Not tried: GNOME Shell isn't installed here.
- **Other desktops** (labwc, niri, COSMIC, river): "Can't hide windows: not supported on this desktop." On Windows: "not supported on this system".
- **The global shortcut through the portal needs `pdog.desktop`.** xdg-desktop-portal 1.22 refuses a program without one ("Could not register app ID: App info not found for '…'", then "An app id is required"), and the file has to name an `Exec` that exists. The app then tells which command to bind, as on a desktop without the portal. “Add Pandora's Glass to the applications menu” writes it ([screens.md](screens.md), "The entry in the applications menu"), and the hint about the command names that action.
- **On Hyprland the portal gives no key by itself:** the person binds one in Hyprland's configuration, either to the command the app tells (works without the portal) or to the portal's shortcut, `hl.dsp.global("pdog:hide_all_windows")`. The app only tells the first.
- **Keys.** Taken: Ctrl+Alt+H inside the app, and the same proposed as the global shortcut, which is off until "Enable global shortcut for hiding all windows" (the desktop's portal asks the person; where there is none, the app says which command to bind: `pdog do hide_all_windows`).
- **A window opened while the others are hidden** is shown, and the others stay hidden until the action is used again.
- **Quit while hidden:** the windows are shown first, so the next start has them where they were.

## The tray icon (December 30, 2026)

- **One color or glass.** Decided: "nah the transparent stuff for the tray plz". Then, of variants with darker edges for the tray: "third it is". So the tray has the glass icon with darker edges, the same on every bar; everywhere else the approved icon stays as it is.
- **What is in its menu.** Taken: “Search files and actions…”, “Shelf”, “Take a screenshot”, “Hide all windows” (or “Show all windows”), and below a line “Hide tray icon” and “Quit”. A press opens the search window, or closes it.
- **On from the start.** Taken: yes, as the app "shouldn't it have a tray item". It doesn't make the app stay after its last window.

## Tabs (December 27, 2026)

- **"New tab…" is Ctrl+N,** as Ctrl+T is "Next view". It opens the search window, and what is chosen there becomes a tab of the window it was asked from. Taken: that; an empty tab has nothing to show.
- **Ctrl+Page Down and Ctrl+Page Up** are "Next tab" and "Previous tab" as well as the next and previous table of a database or spreadsheet. Taken: in a file with several tables they are the tables', as in Excel and LibreOffice Calc, also from the list of tables (to the first and the last one), so that they never do two things in one file; everywhere else they are the tabs', as in browsers; Ctrl+Tab and Ctrl+Shift+Tab are always the tabs'. A browser with a spreadsheet in a tab does it the other way round (the browser keeps the keys); here the view that is worked in comes first.
- **Ctrl+W closes the tab,** and the window with its last one; "Close window" closes all tabs and has no key.
- **The strip is always there** while a window has more than one tab, also without the pointer over it; the other controls still come with the pointer. Taken: that, as otherwise nothing says that there are tabs.
- **In a window with several tabs no tab sets the size or shape:** a picture is shown inside the window as it is, and zooming it scrolls instead of resizing the window. With one tab left, the window follows that again from its next zoom or resize.
- **A plain open of a file** gets a window of its own (`open_file_in`, `new_window` by default); the same tab is for going into places, folders and what is gone through like one (`open_folder_in`, `same_tab`). The user: "wtf, it was about opening folders no??? who made it about everything", "its about folders and folder-like things bc what if you wanted to open something 7 levels deep". For a day the default for files was the same tab, by a wrong reading. On a new tab by mouse the user: "???? new tab should be ctrl+click no?", "possibly both yes. whatever's intuitive right?". Taken: Ctrl+double click and middle click for a new tab, Shift+double click for a new window, as Ctrl+click and Shift+click choose. In the squares view the two double clicks with a modifier aren't bound yet.
- **What counts as a place** is what is shown as one, not a list of file endings: a folder, a link to a folder, and a file whose view is its contents. The user on files that are both: ".kra are both images and folders no? not sure how to open as image vs poen as folder". Taken: a plain open shows such a file as itself, in a window of its own; shown as an archive ("Show as archive" in its window, "Open as…" from a folder) it's a place from then on. No gesture of its own. Open:
  - **`.jar` and `.apk` open as their contents** today, as no other Way shows them, so a plain open goes into them like into a ZIP. The "Open as…" default per kind decides this once it's there.
  - **A window that was left showing a file as an archive** opens that way again (its state is kept), and then a plain open goes into it in the same tab. Whether that should stick is the user's "should depend on what users are actually doing", and nothing measures it yet.
  - **What the search finds, asked from a folder's window,** goes on in that window if it's a place and has no window yet. Before, it always got a window of its own. Is that wanted, or is the search for jumping elsewhere?
  - **With `open_folder_in` other than `same_tab`,** an archive opens where `open_file_in` says, as it isn't known to be a place before it's opened.
  - **In a web page** (another device) a folder still opens a window of its own: the page has no Back yet (`travel = nil` in `browser_client/program.lua`).
  - **The trash and a list of disks** have no view of their own in the app; as plain folders they go in the same tab.
- **With `open_file_in = "same_tab"`, a file in a folder's place keeps the folder's window size:** an image is shown inside it. Taking the image's shape and returning to the folder's size and place on Back comes with "Next item".
- **What is dropped on a window that doesn't take it as a file to put somewhere only opens.** Taken: if a window shows it already, that window comes forward as the desktop allows and gets no keyboard focus from the app; dropped on its own window, nothing happens. Going to a window from the search still focuses it, and the pointer stays where it is.
- **A tab that plays and moves to another window** (dragged there, dragged out, "Move tab to new window") plays on from where it was, after the short gap of opening the file again; one that was paused stays paused. After a restart nothing plays by itself, as before.
- **A tab that isn't shown** still follows changes of its file or folder. Decoding, drawing and timers stop.
- **A tab dragged out** becomes a window with its middle at the pointer on Hyprland, whose socket says where the pointer is, and as near to that as all of it is on the screen. Elsewhere it becomes a window where new windows go: Wayland doesn't say where a drag ended that nothing took, and sway's socket has no message for the pointer's place (sway-ipc(7): the seats come without it). On sway and others it would be known if the surface that takes drops on the empty desktop (`drop_surface`, off by default) took tabs too, as a drop on it comes with its place; not done. Taken: the middle, as for everything else that opens at a place; a browser puts the tab under the pointer.
- **A file dragged out of a folder and let go on the empty desktop** opens in a window of its own with its middle at the pointer, as a dragged-out tab lands (the user: "probly"). Only on Hyprland, and there by asking its socket at each drop where the pointer is: Hyprland 0.57.2 says nothing when what is dragged leaves all windows, and tells a drop on the empty desktop to the window, or the controls, that it left last. So before, such a file became a tab if it left over the controls, and nothing happened if it left over the folder's list; now nothing that is let go on the empty desktop is taken by a window any more, also if another program dragged it. Taken:
  - **Several items** each get a window, all with their middle at the pointer, so they lie on top of each other; more than 50 open none and the folder's window says so, as for other drops that only open.
  - **A folder** gets a window of its own as well, whatever `open_folder_in` says: dragging it out asks for one.
  - **One that a window shows already** only brings that window forward; it isn't moved to the pointer.
  - **A tab dragged from the strip straight onto the empty desktop** now becomes a window too, as its drop no longer goes to the strip that it left.
  - **On other desktops nothing opens:** there a drop on the empty desktop, a drop that another program refused and Escape all end the same way for the program (Wayland's `cancelled`), so opening would also open after Escape. The surface for drops on the empty desktop (`drop_surface`, off by default) opens them there, at the place. A dragged-out tab does become a window on those, and after Escape as well, also on Hyprland (seen there before and after this change); left as it was. Should Escape leave the tab where it is?
  - **While it's dragged over the empty desktop,** the window that it left still shows its controls and what a drop would do there ("Move to …"), as before: Hyprland doesn't say that it left.
- **A window dragged by its handle onto another window** doesn't join it: there the desktop moves the window and the program hears nothing until it's over. Taken: two windows with one tab each are joined by dragging the name below one (which drags the file) onto the controls of the other; the window goes there as a tab with its state. The same drag into a folder copies or moves the file as before. Dragging the thing itself out of its window (a picture) does the same. "Move tab to new window" still has no action as its counterpart.
- **What is seen while a tab is dragged** is a small picture of the window's content, as for a dragged file, not the tab.
- **With the strip above the controls** (`strip_position = "above_controls"`), where the strip stands while the controls are hidden has not been looked at.

## Next item, previous item
What is settled is in settled.md ("Opening and windows"); these were taken while building and nobody has said anything on them.
- **Keys:** Alt+Page Down and Alt+Page Up in every view; Right and Left where the view has no use for them.
- **The order and filter are those of the moment of opening.** Sorting the folder's window otherwise afterwards doesn't change where an open image steps to; opening another one from it does.
- **A folder that is opened from a list** is handed nothing, as it is a place itself: only files (archives among them) get "Next item". Stepping from a file still arrives at a folder that is its neighbor, and goes on from there.
- **A file whose window exists already** and is opened again from another place steps through that place from then on.
- **From the command line and a typed path** only files are handed the folder that their path names; a folder that is named is the place itself. The path is taken as it was typed, so a link steps through the folder that the link is in.
- **After a restart and "Reopen closed window":** a folder's stepping is made again from its address, sort and filter; if the folder is gone, there is no next item. A search's results aren't kept.
- **The slider opens the item when the drag ends,** not while it rests on one. Reason: the row with the slider belongs to the content of the window, and each step replaces that content and makes its controls anew, so a drag that opened something on the way would lose its slider. Opening while it rests needs the slider to live outside of the content.
- **While the slider is dragged, only the name is shown,** no small picture: a folder that isn't shown has none loaded, and the app's previews read the file when asked.
- **A count that grows:** the search window closes when something is picked and ends its search, so the count stays "at least" for that window. No place is followed while it still searches.
- **The audio player's next and previous** weren't changed: they act on the folder's own window and skip what isn't audio.

- **Unsolved: a window resized by hand, then "Next item".** The person can have meant this item ("I want to see this one bigger") or the
  window ("I want it to be this big"), and dragging an edge doesn't tell which. Not supported for now, as the user said: each item gets
  the size that it would have if it was opened by itself.

## Sound connections: the sound server
- **How the app talks to PipeWire.** Taken: PipeWire's own protocol over its socket, in Lua (`lua/audio_io/pipewire_protocol.lua`), for what there is, connecting and disconnecting; no library and no `pw-link`. Levels come through the PulseAudio protocol that PipeWire also serves, as a volume meter gets them. On PulseAudio alone nothing can be connected, and the view says so.
- **"Plug the game into the voice chat" is plain connections.** PipeWire mixes everything that is connected to an input, so nothing is put between: the game is connected to the voice chat beside the microphone. Taken: no virtual microphone. A voice chat that cancels noise or echo may treat the game as noise; not tried with a real one.
- **A connection made here stays after the app quits,** until one of its two ends goes away. Taken: that, as a person asked for it, and quitting shouldn't cut a call. It's made again when the game or the voice chat is restarted only while the app runs (see "Remembered connections" below).
- **What the desktop connected by itself and a person removed here stays removed** while both ends live (seen with WirePlumber 0.5.18; other versions and pipewire-media-session not tried). It comes back when the program starts its audio again.
- **Which connections count as the person's.** Taken: every one that the session manager (WirePlumber, pipewire-media-session) didn't make: from here, `pw-link`, qpwgraph, or a module of the server.
- **A level meter listens.** Each meter is a recording stream of this app on the thing it shows, so a desktop that shows who records may show the app while the view is open. Taken: meters only on what is shown, only while the view is visible, and they don't keep a device awake.

## Sound connections (December 27, 2026)

What the first version of the view took (docs/sound_connections.md); the user has said nothing on any of these.

- **Two columns, "Audio from" and "Audio to",** placed by the app. Taken: programs before devices, by name; a tile keeps its row while the view is open, so the order isn't the one with the fewest crossing lines after something was connected.
- **What is shown without "Show idle audio":** programs and devices that sound goes through now, everything at a connection that a person made, and what such things are connected to. Monitors, idle devices and apps' own level meters are hidden. Is that "what does the user care about"?
- **A program that records nothing after it was disconnected here** stays shown until the view closes, then it's hidden like anything idle.
- **Window titles only on sway and Hyprland,** which tell them with process numbers over their own sockets. Elsewhere a tile says what the program says that it plays. Taken: not the foreign-toplevel protocols, which give no process number and which GNOME and KDE don't offer to ordinary programs either.
- **Icons only from the "hicolor" folders and "pixmaps",** where programs install their own; the desktop's icon theme (which may redraw them) isn't read.
- **A thing that gives and takes** (a made-up microphone) is one tile in a middle column below the others, when both its sides are shown. A sound card's output and input stay two tiles: they're different things that share a name.
- **One program with several inlets** is a box with a tile per inlet; inlets that say the same are one tile, and a drag onto it connects to the first of them only. Which word an unnamed inlet gets ("Microphone", "Recording", "Playback") is taken.
- **Which things are one program:** those of one process number. A program whose streams come from several processes (a browser's) shows as several.
- **Plugging a game into a voice chat leaves the game on the loudspeakers and the microphone in the chat.** With that line selected, the search offers "Disconnect “Game” from “Speakers”" and "Disconnect “Microphone” from “Chat”". Should the drag ask, or offer these at once on the line?
- **Undo** takes back a connect, a disconnect, a forget and a moved end, by the window's own undo. Taken: a step is by the streams as they were, so after the game restarted its audio it can't be undone (the window says so; "Skip step" removes it), and steps don't survive a restart of the app. One that the session manager made and a person removed comes back by Undo as a connection of the person's.
- **Movement:** stripes in the meters' blue run along a line, wider and faster the louder it is (by dB); a silent line is a thin still line; each tile has a meter. Taken: wider, not denser, as stripes that change their spacing jump. Pulses may read better.
- **Keys.** Before, no key chose anything in the view: a plane gives keys to its tool only. Taken: Right and Left follow the sound (tile, its line, the tile at the other end), Up and Down stay within a column or among the lines; Enter on a tile, the arrows and Enter again connect, as a drag's two ends chosen one after the other (ARIA has no pattern for connecting two things; its listbox keys are what moving and selecting follow). A ring or halo shows where the keys are only after a key was used, as browsers do. Is "Right goes onto the line" what a person expects, or should Right go to the next tile and lines be reached another way?
- **The page** doesn't have the view: devices aren't handed the computer's sound.

## Windows in a state: unfocused, over another window (December 27, 2026)

The user: "is it possible to make stacked windows non transparent", "not opaque just more opaque (configurable)", "also potentially configurable transparency or other effect(s) for unfocused windows", "also considering clipping windows below", "only if image counts as ui that would make things unreadable!", "every possible interpretation should be possible, and a lot of what we're implementing would be stepping stones to full generality". Built: [settings.md](settings.md), "Windows in a state".

- **Defaults.** Taken: a window that shows text (a folder, a text, a table, a document) and lies over another window is halfway more opaque (0.75 becomes 0.875), and a window of the app under it is half as strong there. An image, video or model on top changes nothing. Nothing changes for unfocused windows unless the settings say so. Open: whether half and half is the right "mild".
- **"Over" is any overlap,** even of a few pixels, with a window of any app that is lower in the desktop's order. Taken: that, without a setting for a least share. With a tiled window behind every floating one, each of the app's floating windows is always over one, so a folder there is always the more opaque one.
- **Where the app knows it:** Hyprland and Sway. On KDE and GNOME the app can only ask where one of its own windows is by a script for each question, which is too slow to follow a move. Taken: no window is ever "over" there.
- **How it follows.** Hyprland tells when windows open, close, change order or workspace, not when one is moved. Taken: the app looks then, when one of its windows gets or loses the keyboard, is resized or the pointer enters it, and about 30 times a second while one of its own windows is being moved, until all have been still for a second. A window of another app that is dragged with the desktop's own binding is only seen at the next of those. On Sway only the app's own events lead to a look; its `window` events (which do tell moves) aren't listened to yet.
- **Not built, the further steps:**
  - Regions. A view can say where in its window the text is (`readable(w, h)` of a View, which the states already take), so that only those parts count and only what is under them fades; no view says it yet, so it's the whole window. The gain in opacity is still for the whole window, as opacity is one number per window.
  - Shapes. What fades under a window is its rectangle, also under a window with round corners or a shape of its own.
  - Other states: the pointer over the window, hidden behind another, on a workspace that isn't shown, fullscreen, tiled or floating.
  - Other effects for a state than the appearance settings: a transition instead of a jump, a tint, less color.
  - The search window, menus and the controls beside a window are in no state.
  - Several things in one window (a preview beside a list, nested parts): only the window's own thing takes the states.
  - A web page has no states.

## Painting a value (December 27, 2026)

The user asked: "should e.g. drag on a list of checkbox controls toggle them all to whatever value the first one was? too ad-hoc?". Built on the coordinator's design (docs/ui.md, "Painting a value"); the user has said nothing on these.

- **Which value.** Taken: the one the pressed checkbox gets from the press, so a drag that begins on an unchecked one checks. "whatever value the first one was" can also be read as the value it had before.
- **Which checkboxes.** Taken: those at the same place in a sibling of a keyed element around the pressed one, so the other checkboxes of a group (also side by side, as the options of Find) or the same checkbox in the other rows of a list or table. Rows of a table with two checkboxes are painted along the row or down the column, whichever the pointer reaches first.
- **A checkbox that shows "mixed"** isn't painted and doesn't start a stroke. Taken: this, as only undo could put it back, and not everything has undo.
- **After Escape, redo brings a stroke in a text-backed tree (JSON, TOML, YAML) back.** Taken: left so.
- **The list doesn't scroll** when the pointer reaches its edge during a stroke; the wheel works meanwhile. Taken: not built.
- **Filters of a list where one choice excludes the others** (a group that isn't text) are painted like checkboxes, and the last one crossed stays on. Taken: left so.
- **In a web page** checkboxes are the browser's, and nothing is painted.
- **Columns and filters of a list aren't undone at all** (Ctrl+Z does nothing after choosing one, painted or clicked; that was so before). Taken: left so; a stroke there can only be taken back with Escape while it's made.

## Open as… (December 27, 2026)

The user asked "how can i open a kra as folder without opening preview". "Open as…" (Ctrl+Shift+Enter, the marking menu, the search) lists a file's views and opens it in the chosen one; in that list, Ctrl+Enter opens it in a new tab and Shift+Enter in a new window.

- **A choice holds for that one open.** The coordinator's decision, from the user's "it should depend on what users are actually doing in those cases": a file that is also a place (`.kra`) opens as itself on a plain open, and "Open as…" is the way in. Taken: that; the window doesn't keep the chosen view for the next plain open.
- **"Always open … files as…"** is the last line of the list. It opens a second list of the same views, and the one chosen there becomes the `default_view` for the kind; a choice in the first list still holds for one open only. Taken: two lists, since the line itself is the highlighted one when it's run, so there is no "highlighted view" to take. Open: whether a key on a view's line should set it at once.
- **A kind names itself:** the view that can be a default says which `default_view` entry it is and what the kind is called ("layered image", "SVG", "audio", "JSON", "character card"). New entries: `layered_image` (image, archive), `svg` (image, text), `audio` (player, spectrogram). The entries themselves are still declared in one place (`declared_settings`), as every setting is. A file under two entries follows the more specific one: for a card in a JSON file, choosing the card sets `character_card`, and choosing the tree or the text sets the format's entry and turns the card off. The line then reads "Always open files of this kind as…", as the views name two kinds.
- **The mark:** "✓" before the label of the view that the settings open such files in.
- **"Close" isn't in a list item's menu anymore:** there it closed the folder's window, not anything of the item. "Open as…" stands next to "Open". A person's own arrangement is kept; one that had only adapted to use starts over.
- **The action is offered for every file,** also for one with a single view, where choosing it says "“notes.txt” has only one view." Which views a file has is only known once a Way has opened it, and nothing is opened before the person chooses the action. Taken: that.
- **The list names the views as the open window does** ("Show as archive", "Show as image"), the one that "Open" gives first. Open: whether the order should stay the same when the default changes.
- **A file that a window shows already** comes forward in that window and changes to the chosen view there, where "Open" would only bring it forward. Taken: that.
- **Only the keys** open the chosen view in a new tab or window; Ctrl+click and Shift+click on a line of the list do what a click does.
- **The page** doesn't have the action.

## Sound connections: remembered connections (December 27, 2026)

The coordinator ordered remembering; the user has said nothing on it. What was taken:

- **Every connection made in the view is remembered,** without asking and with no switch. Is that wanted, or should remembering be chosen per connection ("Remember this connection")?
- **Only while the app runs.** Nothing makes a connection again when the app isn't running; the app has no part that starts with the session.
- **Disconnect leaves it remembered;** only "Forget this connection" ends it. A disconnected, remembered line stays in the view as a dashed line, so that it can be forgotten.
- **The end of a line dragged onto another tile** forgets the old connection and remembers the new one. Dragged off into nothing is a plain disconnect.
- **Two instances of a program** both get the connection as givers; as takers, one stream per process does (the keeper's rule).
- **By application id, and with it every stream of the program** unless the program had several of that direction when it was remembered: a game remembered while it played one stream is connected with all its later streams.
- **A dot at each end** marks a remembered line that is connected. Taken as cheap; whether it reads as "this stays" is open.
- **Kept in `sound_connections.json` in the state folder,** beside `devices.json`, written at once, and not in `open.json` with the recently closed windows: that file is written by `program.lua` a second after a change and only it knows its fields.
- **A tile that isn't there can't be connected to.** Dragging onto it could mean "remember this for when it's back"; not built.
- **Other windows of the view** learn of a change to what is remembered at once; a second app process (another device's page) doesn't have the view.

## Sound connections: Discord's stream (read, not tried)
From public sources, nothing run against a real client. The official client's parts have no public source: they are others' reverse engineering and users' reports.
- **The official Discord client** records a shared stream's audio with one recording stream for each thing that plays through the PulseAudio protocol (`application.name` "discord_capture", `media.name` "game capture"), only while a share with audio runs; its voice input is "WEBRTC VoiceEngine" / "recStream". So it already takes every PulseAudio-protocol program, and misses programs that talk to PipeWire directly. Taken: the two names belong to one program by its process, the captures show as one inlet, and a game dragged onto it is connected to one of them. Not known: whether Discord would make its captures anew and drop the connection, and whether its noise suppression touches the stream.
- **Vesktop (venmic)** makes two devices after sources were picked in its own dialog, "vencord-sink" and a made-up microphone "vencord-screen-share", and records from the latter; it never removes connections that it didn't make. Taken: these show as devices, and a game dragged onto "vencord-screen-share" should be in the stream; "vencord-sink" is muted until Vesktop unmutes it.
- **A remembered connection into such an inlet** is made again when the inlet appears, to one capture per process.

## Sound connections: the things as a list (December 27, 2026)
"Audio apps and devices" (lists.md, "As built: audio apps and devices") was ordered by the coordinator, not by the user, whose words on lists of sound are "too hard to read" for a list with a target per stream and "ditto" for "Send to…". Taken without asking:

- **What it is for.** Finding a thing in the search and seeing what it's connected to; a row leads to the view. It has no way to connect.
- **A row per tile of the view, not per stream:** with "Show idle audio" on, so idle apps, devices and monitors too; not the app's own level meters, and not the end of a remembered connection that isn't there.
- **Columns:** App, Direction ("plays", "records", "both"), Connected to, Active; Type (app, device, monitor) is there and hidden. A speaker "plays" and a microphone "records", as an app that gives or takes sound does; a monitor has no direction. No level.
- **Opening a row** opens "Sound connections" in a window of the row, with the thing selected and shown though it may be idle; not a window with the row's properties, as for a running program.
- **"Disconnect from everything"** is the one thing offered on a row, without a question and without Undo (the lists have none). Open: whether it should be there at all, as the session manager connects an app's audio to the usual device again when it starts playing anew.
- **Its names:** "Audio apps and devices" for the list and the search source (`audio`, `sound`), while the view is called "Sound connections".
- **The search finds a row by its name and by the texts of its properties,** as it does every list's rows since "Things that aren't files" (below): "Level 1" is found, and by its app "Trial Game" too (the second not tried: the box of that work had no sound server).
- **A window title that changes** shows in the list with the next change of the sound server, not by itself: the view asks for titles every 2 s while it's drawn, the list asks nothing between changes.

## Sound connections: not in the page (December 27, 2026)
Decided by the coordinator of this work, not by the user.

- **The page is what a device gets from "Share with a device…":** one folder, and nothing of the computer outside it (`lua/pdog/web_page.lua`, its `begins`). A device with a link was handed that folder. What plays and records on the computer, and connecting it, isn't part of that, and `can_change` of a share is about the folder's files. Taken: the sound view and the list "Audio apps and devices" are not in the page until sharing can hand over something other than a folder. The same holds for running programs and services, which aren't there either.
- **Ready for that day:** `SoundGraph` and the keeper of remembered connections are carried as they are (`lua/audio_io/sound_graph_codec.lua`, `connection_store_codec.lua`), and the view's Way only uses `reach`.
- **Still to do then:** a line in the share's `begins`; the Way in `lua/browser_client/viewers.lua`, with icons served to the page and no window titles; an action in the page's search; a trial in a browser.

## Installed software (December 27, 2026)
The list (lists.md, "As built: installed software"; software.md) was ordered by the coordinator from the user's "why cant we edit and manage every os' settings/packages", "we wouldnt specialcase nix" and "install kde plasma. how? pray". Taken without asking:

- **Everything installed is a row, pulled-in software too,** and the list opens unfiltered: on this NixOS computer that is about 2,800 rows of which about 250 were asked for. Open: whether it should open with "Requested" only.
- **"Asked for by a person" on NixOS.** Answered: the app may read the NixOS configuration ("sure"). Built: it reads `/etc/nixos` (or the copy in `/run/current-system`) as text and takes the packages listed by name; the others that the system links to stay a guess, and the row says so (software.md, "The NixOS configuration"). Taken without asking:
  - A configuration changed after the system was built is set aside whole, and everything is a guess again.
  - A package that a module brings (`programs.X.enable`) stays a guess; the option's name isn't taken for the package's.
  - The list shows a column "Guessed", and the opened row "Requested (a guess)". Open: the words, and whether the column belongs in the usual view.
  - Open: a configuration that isn't in `/etc/nixos` (a flake elsewhere) isn't found. A setting that names it? Reading a standalone home-manager configuration? And still open: whether the app may run `nix` to evaluate, which is the only way to know all of it; and editing the configuration.
- **The row is called as its desktop entry is** ("Firefox"), and as its package where there is none or several ("coreutils"); the package name is a hidden column. The search finds a row by that one name only.
- **The same program from two sources is two rows;** the same store path in the system and in a profile is one row with both sources.
- **Outputs of one Nix package are one row** (`-man`, `-dev`); single files in the store are no rows.
- **A process of a wrapped program is shown at the wrapper's row too,** when exactly one asked-for package needs the package that has the program file. A guess.
- **Settings found by name** (`~/.config/NAME`) are shown, marked "(found by name)". Open: whether a guess belongs there at all.
- **The source's words:** the filter's choices are "NixOS system", "NixOS user packages", "Nix profile", "Flatpak (system)", "Flatpak (user)", "dpkg", "pacman", "apk", "Files only" ("programs that are only files" in the order), and "Requested", "Dependency". The columns show one word each ("NixOS", "NixOS-user", "Nix-profile", "Flatpak-system", "Flatpak-user", "Files"; "requested", "dependency"), as a filter's choice matches a whole value of one word. Open: the words, and whether the column should show the choice's label.
- **In the search, an application, its installed software and its running program are three results.** Open: whether they should be one result with three things to do.
- **`PDOG_SYSTEM_ROOT`** stands before the system's paths, for trials. Open: whether another system's root (a mounted disk, a container) should be a place to open instead of a variable.
- **Updates:** no source says what can be updated, as that needs its tool or the network. Open: whether the app may run a source's own tool to ask (`flatpak remote-ls --updates`, `apt list --upgradable`), and whether it may fetch.
- **The mapping of one project across sources** (software.md, "The same thing across sources"): Repology's code is GPL, its data has no stated license. Open: whether to ask Repology's maintainer for the terms of the data.

## Drives (December 27, 2026)
"Drives" (lists.md, "As built: drives") was ordered by the coordinator, not by the user, whose words near it are "task manager, disk usage, io usage?" as ideas for lists and that the same tab is for "folders and folder-like things". How it's tried was left to the coordinator ("up to u"), who decided: nobody calls the real disk service. **Pressed in the box** against a stand-in for that service on a private bus (a stick with a plain and a locked volume, a card that is plugged in, image files; "mounting" makes a folder): the list, a card appearing while it's open and its notice clicked, opening a volume in the same window and Back, Mount, Unmount, Eject, Eject while a program has a file open, the passphrase asked, wrong and right, "Mount" on an image file, the search source. **Never in the app:** real disks, a real encrypted volume, a disc, the system's password dialog. Earlier, scripts without windows ran the same code against the real UDisks with a made-up 8 MB image. Picked by the agent without asking, each one line to change:

- **Dividing and formatting aren't offered.** They destroy data. Code for dividing exists (`plan_partitioning`), was never run and is reached by nothing. Open: whether the app should have them at all, and with what in between ("Erase…" with the name typed?).
- **Unmount and Eject ask nothing and aren't red.** They lose nothing that's saved; a program that still writes makes them fail with its name. Open: whether Eject should ask when files are open instead of failing.
- **"Eject", not "Safely remove"** (picked; open for the user): the one word for a stick, a disc and an image. After it a removable drive says "“DRIVE” can be removed.".
- **Images are attached read-only.** Open: whether a `.img` should be writable.
- **Built-in volumes that aren't mounted are listed** (picked; open for the user). "Mount" on one, such as another system's partition, makes the system ask for the administrator's password in its own dialog. Not tried.
- **Hidden rows:** recovery and system partitions, swap, other users' loop devices, built-in disks without volumes. Empty removable drives show as "no file system" with nothing to do.
- **A connected drive gets a notice, it doesn't open by itself** (picked; open for the user): "“NAME” connected. Click to open.", for removable and optical drives only, not for images a person mounted themselves; a click opens the volume in a window of its own. The setting is `notify_connected_drives` (on).
- **The bar** shows the used share and is a range that can't be moved, as the app has no meter: it has a slider's knob, which a meter shouldn't. "Free" is a column beside it. The user has since asked "maybe size could have logarithmic bars on their columns?"; not built here.
- **No Undo** for any of these, as in the other lists.
- **With no drive at all the list says "Empty folder",** the list view's text for every list without rows. Left as it is: the list view is another agent's.
- **Encrypted volumes** were never met for real: no tool here makes one without privileges. A locked one says "locked" in the State column and is called "5.0 GB encrypted volume" until it's unlocked; opening it asks "Passphrase for “NAME”" in a field that hides what is typed, and a wrong one says "Can't unlock “NAME”: wrong passphrase.". The real service's text for a wrong passphrase is from memory.
- **Phones** that offer their files as MTP aren't volumes of UDisks and aren't listed.
- **Windows** has no implementation; the interface is `disks.disk`.
- **"Drives" is offered where UDisks isn't running too;** the list then says why it can't be shown.
- **A row's address** is the volume's UUID with the device's name, so it stays the same while the drive is plugged in, not across plugging it into another port.

## Signs on controls (December 27, 2026)
Taken without asking; each is one line to change.
- **Which actions have a sign** is in program.md ("Signs"). Edit, New tab, Maximize, Reset zoom, Side preview and Delete permanently stay words, as their signs would read as something else beside the others.
- **Close is an X in the row beside a window,** next to the trash of "Move to trash". Both are what everybody knows, but side by side the X could be read as "delete". Taken: both signs; the name is under the pointer.
- **"Squares"** has a sign (one large and two small rectangles) so that the three layouts are one control; alone it could be read as a side panel. Taken: the sign, with its name under the pointer.
- **Copy and "Copy path"** look alike: the control below a window that copies its path draws two sheets, as the sign of Copy does.
- **The setting is `button_content`** (`icon`, `label`, `icon_and_label`) in `appearance`. The player's bar always shows signs, as its labels change with what plays.
- **The search window (Ctrl+K) shows no signs yet:** its first cell takes pictures, not drawn shapes. The marking menu has them.
- **In the page** the signs are pictures made from the same shapes in the colors of the settings, as its other signs already were, not shapes in the text's own color.

## Popups and the menu with all actions (December 27, 2026)
- **How large a panel of choices can be.** The menu with all actions was larger than the screen (from a folder 1369 × 1350 logical pixels on 1920 × 1080). Taken: every panel is at most 720 wide and half as high as a window can be on its screen, and scrolls; groups that don't fit side by side continue below the others. Both numbers are constants, not settings.
- **Group headings scroll away with their entries.** Taken: not kept in sight, as the groups stand in several rows of columns once the width is limited, so there is no single heading that belongs at the top.
- **Typing doesn't narrow the menu with all actions.** Taken: not built. The search (Ctrl+K) lists the same actions and narrows them; what the menu itself becomes is undecided.

## Several selected, and "Compress…"
Taken by the agent that built them, not settled by the user.

- **Two to four previews** are laid out in a grid that fits the pane (two beside each other, four as two by two), not always in one row.
- **"Read all" in the side preview** reads the selected files that weren't read, not the whole folder.
- **Texts of a column** are only said when all selected share one; numbers and dates as "from – to".
- **In the squares layout and in search results** the side preview only says how many are selected. Open: the grid and the sums there too.
- **Formats of "Compress…":** ZIP, tar.gz, and tar.zst through the system's libarchive. 7z isn't offered, as the app can't write it. tar.xz and tar.bz2 would come with the same libarchive; left out, as nobody asked.
- **tar.zst is only offered where libarchive can be loaded,** which is asked once, when the formats are first listed. No tar.zst has been written in a trial: the trial box (NixOS, no `LD_LIBRARY_PATH`) can't load libarchive, so there the format isn't in the list; the tar stream is the one that tar.gz writes, and the packer is the one `files/formats/libarchive_single_file.lua` already used.
- **The proposed name:** one item gives its name without the ending ("clip.mp4" gives "clip.zip"), several give the name of their folder. Open: the ending kept ("clip.mp4.zip").
- **Two questions,** the format and then the name. Open: one question with both.
- **Everything is packed with "deflate",** also films and pictures that don't get smaller. Taken: simple; about 8 MB a second here.
- **Owners and exact modes aren't kept,** only whether a file is a program; links are stored as links; special files are left out and counted in what is said afterwards.
- **Where the archive goes** when the selection is from several folders (search results): beside the first. Two items of the same name stop it with a message.

## What is drawn as dangerous (December 27, 2026)
The user: "also idk why 'move to trash' isnt marked as destructive", and "clearly for normal people its basically delete right?". The coordinator decided: "Move to trash" is drawn in the danger color and still doesn't ask. In `shipped.people`, `shows_danger` is the color and `question` is the asking, apart from each other.
- **Also drawn so, taken by the agent that built it:** "Delete item" of the clipboard history (it reads as deleting, though Undo brings the item back), "Uninstall…" of a font (its file goes to the trash), and "End" of a running program (it can't be undone, and the program may lose what it had).
- **Not drawn so:** Cut; deleting items, rows or matches inside a document (an edit with Undo, and nothing is written before Save); "Remove from shelf" and "Clear shelf" (the items stay in the clipboard history); the "Disconnect" actions and "Forget this connection" of sound (connecting again brings all of it back); "Stop" of a run in its own window (closing the window does the same); Close and Quit (unsaved changes are kept).

## History (December 27, 2026)

The view of undo steps ([history.md](history.md)), after "btw no undo history view yet?". The outline came from the coordinator; the user's words on history are "history is just a graph of values", Undo "depends on ***INTENT***" and "ideally should be obvious what is being undone". Taken without asking:

- **One list for everything, filtered for one thing.** "History" lists the steps of all open windows; "Show history" opens the same list with the thing's name in its filter. So a file of the same name elsewhere shows too, and the column "In" tells them apart. Open: whether a thing's history should be exact (by address), which needs the filter to take a condition on a property.
- **"Show history" with one item selected in a folder** filters by that item's name, which finds the steps that name it ("Rename “a.txt”"), not the steps of its own window, such as typing in it, unless that window is open.
- **Steps belong to windows, as before.** A step done in a folder's window is listed under the folder, not under the file it changed. A closed window's steps leave the list until "Reopen closed window". Open: whether history should stay with the thing rather than with the window. It would need steps kept by address, as texts already keep theirs.
- **No branches:** a new step after undoing still discards what was undone, and the list shows nothing of it. history.md says what a graph would take. Open: whether to build that next, and for which things first.
- **Sorted by time, while Undo goes by window:** in a window that has both typing and other steps (a setting changed between two edits), Undo takes all typing first. The list shows them as they happened, so "Go to this step" on the setting's row also undoes typing that the list shows below it. Open: whether Undo itself should go by time.
- **Two actions on a row:** "Go to this step" (the state right after it) and "Undo this step and later ones" (the state before it). Enter opens the row's properties, as in the other lists, and doesn't go there. Open: whether Enter or a double click should go to the step.
- **Taking a jump back** is "Go to this step" on the row marked "Current state before the last jump"; a jump isn't a step of its own. A jump is as many Undos or Redos as it spans, in the step's own window: each is said there, and one that fails ends the jump and is marked "failed" with the reason.
- **No preview** of what a step looked like. The rows say which steps are done and undone; nothing shows the content at a step. A cheap one would be the comparison view on a text's earlier state.
- **Typing from before the last start has no time,** and sorts before everything of this run. A text's edits keep a clock of their own that says nothing after a restart.
- **Not in the list:** a table's cell edits and typing in a board's text (Undo works, the steps can't be listed yet), and what never was a step: "Delete permanently", "End", "Stop service", "Disconnect from everything", closing a window, copying. Open: whether those should be rows that say "can't be undone", which is the uniform log (program.md, "Planned") rather than this list.
- **Nothing is written down beyond what Undo already kept** ("preserved history doesnt mean write everything all the time"): the list reads the windows. A window's steps now keep their time across restarts.
- **Not in the page.**
## The trash as a place (December 27, 2026)
"Trash" (lists.md, "As built: the trash") was ordered by the coordinator from another session's words that the user passed on, not designed with the user. Taken without asking:

- **Its names:** "Trash" for the place, "Put back" for moving an item to where it was (found by "restore", "undelete", "recover" too), "Empty trash…", "Original location", "Date trashed".
- **A name that is taken:** the question has "Keep both" (the item comes back with a number), a red "Replace" (the coordinator's pick) and "Cancel", which is the button that Return presses. Taken: "Replace" moves what is there to the trash first, as a step of its own before the putting back, so Undo twice brings it back; it doesn't delete it. With several items, one question for all of them.
- **Buttons:** "Put back" and the red "Empty trash…" are among the buttons beside the trash's window; "Delete permanently…" keeps its place. Open: whether "Empty trash…" should be that near.
- **Undo:** putting back, trashing and dragging out of the trash are undone; an item that goes back into the trash keeps where it was and when it was trashed, but may get another name inside the trash. Deleting permanently and emptying aren't, and say so.
- **Opening:** from a folder's window the trash shows in that window; from anywhere else it opens as any list does. Items open as files do, though they're in the trash; other file managers refuse that.
- **Original location** shows the folder with `~` for the home folder (the coordinator's pick), as paths are written elsewhere.
- **Several items that were at the same place under the same name,** put back at once, get numbers without a question.
- **The trash of a shared folder on another disk** (`.Trash/$uid`) is shown and emptied, but "Move to trash" still makes `.Trash-$uid` there, as before.
- **Not handled:** notes without an item and items without a note in a trash's folders (they aren't shown and "Empty trash…" leaves them), the `directorysizes` file of the specification, a search source for what is in the trash, the page, Windows.
- **Cost:** each row is carried as any list row (about a third of a millisecond), then its folder is listed; a trash with tens of thousands of items wasn't tried.
## Controls beside a window on Sway (December 27, 2026)
The user said: "can be popups on compositors that arent wrong right". The adapter per compositor and the setting that overrides it came from the coordinating agent's brief, not from the user (screens.md, "Part of the window"). Also taken without asking:

- **The other way is a part of the window** (a subsurface), and only for a floating window that draws its own frame: sway cuts it off at the edge of any other window. A tiled window on sway keeps popups, which are drawn over a floating window that lies on it. Open: whether its controls should be inside the window there instead; that is the choice of inside or outside that the user is still thinking about.
- **Everything beside or over a window that has no grab goes that way**, not only the controls: tips, notices, panels such as the filter's. Menus stay popups.
- **The setting** is `controls_beside_windows` under `desktop`, with `by_desktop`, `popups` and `part_of_window`. `part_of_window` does something only where the desktop says where windows are, and was tried on sway only; on Hyprland it changes nothing, as a part outside of a window gets no pointer there.
- **They're fitted to the workspace**, or to those of all monitors that the window lies on, not the whole screen as sway fits popups: a part of a window is under sway's bar.
- **A move that no event tells of** (a key binding of sway while the pointer rests in the window) is seen within a second.

## Keys in hover texts

"Previous item" and "Next item" now show their key when the pointer rests on them, and Page Up, Page Down, Home, End, Tab and Backspace are named as on the keyboard wherever a key is shown (they were "PAGE_UP", "TAB"). Not asked, and left as they were:

- **Two forms beside the same window:** a button of a row says "Close · Ctrl+W", a button of a toolbar (the player, the items) says "Next item (Alt+Page Down)". Taken: the toolbars' form, as the player has it. Open: which one it should be everywhere.
- **Left and Right** also step where the view has no use for them; the hover text names only Alt+Page Up and Alt+Page Down.
- **The controls with a gesture text** (the path, the metadata, the handle) say "Click to copy the path" and never the key (Ctrl+Shift+C, Alt+Enter, Menu), and "All actions" has no key of its own id. Open: whether they should name the key too.
- **The media keys** are still shown as "MEDIA_NEXT", "MEDIA_PREVIOUS", "MEDIA_PLAY" on the player's buttons. Open: what to call them.

## The waveform on an audio file's tile (December 27, 2026)
The user said: "audio waveform in the folder item preview kinda really small", and of which preview: "thumbnail; it might be very quiet but still tiny line not super useful". What was built is the coordinating agent's pick, not the user's (media.md, "The waveform timeline"):

- **The tile's waveform is scaled to the file's own loudness,** by one factor for the whole file, so that its shape fills the tile's height. So two tiles can't be compared: a quiet file and a loud one look alike. A different answer (true levels with a floor, or a logarithmic height) would keep them comparable and change only `picture` in `pdog/sound_peaks.lua`.
- **Nothing is cut off, but for a click** (the coordinator's correction of its first pick, which scaled by a high share of the stretches and so cut a file that is loud throughout flat): the scale is what makes the loudest stretch just fit. Only where that stretch is more than twice as loud as what all stretches but one in a hundred stay below, the scale is by those and the louder ones end at the edge, so a single click in quiet material doesn't bring the thin line back. Taken without asking: twice (6 dB), and one in a hundred. Just below twice, the body of the waveform has half the height; just above, it fills it.
- **At most 1000 times (60 dB),** so a recording of silence shows a thin line and not its noise as sound. Taken without asking.
- **Flat tops that are in the measured values:** a stereo file with like channels near full scale is cut at 1 when its channels are mixed (their sum times √½), in the timeline as on the tile. Open: whether the waveform should be of the mean of the channels instead, which would show every stereo file 3 dB lower in the timeline.
- **It uses the tile's room:** the picture is as high as it is wide; it was a strip half as high. In the list layout the 24 px picture is the same one.
- **The player's timeline keeps true levels,** in the folder's bar, a row's bar and the file's own window.
- **The kept waveforms grew** from 8.5 to 25 kB a file for it (int16 beside int8), so the default limit of 128 MiB holds about 5,000 files instead of 15,000. Open: whether the limit should grow with it.

Also taken for "we might want to make sure we can preview even for 1gb audio file": of a file of more than 34 minutes only a quarter second of each of its 4096 stretches is decoded, so the time no longer grows with the length. Open: the marks for clipping in a long file's spectrogram overview come from those bursts now and miss clipping that is shorter than a stretch more often than before; A long file's tile shows the first coarse round and is drawn again as more is known, and its measuring gives way to files that have no picture yet and begins anew after them (taken: ended and begun anew, not paused, so that one process measures at a time).

## Properties that people set (December 27, 2026)
The shape is the coordinator's, from the user's "'tags' are a subset of arbitrary metadata no?" and what they said of bookmarks; what is built and what isn't is in [properties.md](properties.md). Open, with what was taken:

- **May a property be set with no declared kind at all?** The user: "ideally we'd want to not just allow arbitrary untyped metadata, not least for perf. but anyone can theoretically arbitrarily make new kinds". Taken: yes, and it's text then. Kinds are built since (properties.md, "Kinds, and where set properties show"): a name gets one when a person declares it.
- **A kind declared for a name that already has values** changes nothing that is kept: a value that isn't of the kind stays the text it was, is shown as that, and sorts last. Taken by the agent that built kinds. Open: offering to convert them, or refusing the declaration while such values exist.
- **Which names get a column.** Taken by the agent: those with a declared kind, those set lately (forty), and `tag`; not every name that the things of a folder have, which would need all of them read before the menu of columns can open. Open: whether a name that only another program wrote (Dolphin's `user.baloo.rating`) should show up by itself.
- **A date is a day without a time and without a time zone** (`times.days.Day`): `2026-12-27` is the same day everywhere. Taken by the agent. A moment with a time has no kind yet.
- **`>` and `<` leave their bound out, everywhere** (`rating:>3` finds no 3, `length:>90s` no film that `length:90s` finds); `>=` and `<=` have it. One rule since the
  faults of December 27, where a film's length had had the bound in it. The coordinator asked for one rule; which one was taken by the agent that made it: if `>` had the
  bound there would be no way to ask for more than it. With it, a typed length stands for the half second around it also at the ends of a range, so `length:10min..`
  begins at 9:59.5 and `length:1:30..2:00` ends at 2:00.5.
- **Every index reads its files again once** after this version, as a file's own properties now also come as what their texts are written as (`4` as the number 4), so that
  `rating:>3` finds files in indexed folders. Taken by the agent. The other way, giving the declared kinds to the processes that read files, would read every file again
  at each declaration.
- **Properties that the store keeps go along with a move or rename made in the app,** and come back with Undo. Taken (the coordinator's). Not along: with a copy, and
  with a move that another program makes. Open: whether a copy should get them, and whether a thing that disappears from a followed folder while another with the same
  content appears should count as moved.
- **A command with arguments in the settings** is written `set_property name=rating value=5`, the values as words or in double quotes, as the key of the table (`key_bindings`). Taken by the agent. Open: a form for it in the settings window, where a binding is made by pressing the key (`key_setting`), which knows no arguments.
- **May the app write into other programs' data** (a browser's bookmarks, GTK's and KDE's lists of places)? Taken: never. A browser's bookmarks are read when a person asks for an import (bookmarks.md); GTK's and KDE's lists aren't read.
- **A file that doesn't take a property** (it can't be written to, or its file system has no extended attributes) gets it in the app's store, without a word. Taken by the agent that built it. Open: saying so, as such a property doesn't travel with the file and no other program sees it.
- **Folders** keep their properties in the app's store, not in their own extended attributes, though the disk would take them and Dolphin writes them there. Taken: the folder interface has no properties; open until it has.
- **`comment`** is what `user.xdg.comment` is called as a property, and a property set without a value is written to `user.xdg.tags`. Taken by the agent. A tag with a comma can't be written there and fails with that reason.
- **A name with a colon in the search** is now the property of that name (`for:harbor`), where it was a plain word before, unless a slash follows the colon (`https://…`). Taken by the agent. A file whose name has such a word in it is found by typing the word without the colon.
- **Two questions to set a property,** the name and then the value, with "No value" first. Taken by the agent. Open: one line for both, an editor of all of a thing's properties at once, and where they are shown (no column, no line in "Show metadata" yet).
- **What a saved search searches.** Taken by the agent that built it: what the search window searches at that moment, so the folders opened recently, which change as other
  folders are opened; the same words can find other things next week without any file having changed. Open: whether a saved search keeps the folders it was made over, or
  searches everything that has an index.
- **A saved search shows at most what the search window would** (300 by content), without saying that there is more. Open: no limit for a place, or a line that says so.
- **"Remove saved search" isn't drawn as dangerous**, as "Remove from saved servers" isn't: it deletes no file and Undo takes it back. Taken by the agent.
- **A window still shows a search after it was removed**, so that Undo is in reach there. Taken by the agent. Open: closing it, or going back to the folder.
- **The words are the search's name.** Taken by the agent: no name of its own, and the same words can't be saved twice. Open: renaming.
- **Undo of "set" on several things** takes it back from all of them as one step. A property that another program changed in between is removed or put back as the step recorded it.


### Conditions as tokens (December 27, 2026)
The user: "are we gonna get airtable/discord style pills? tbf sounds a bit difficult to get the ux right", then "up to u". Built by the coordinator's pick (properties.md, "Conditions as tokens"). Taken by the agent that built it, where the patterns it was to follow (Discord's search, the ARIA Authoring Practices) are silent or disagree:

- **A token is text, not a thing in the text.** The Practices have no pattern for tokens in a text field, and nothing public says what Discord's keys do. Taken: arrow keys go through a token by characters, Backspace deletes a character, and a token is edited where it stands. Open: Backspace that first selects a whole token and then deletes it (as mail programs do with recipients), or arrows that step over one.
- **Where suggestions are listed.** Taken: in the list that the field already has (the search window's items, the filter panel's rows), not in a popup of their own at the caret, which would cover the first results.
- **In the search window Enter takes the first item,** so a value offered for a typed name (`status:` → `status:open`) is put in by Enter before anything is opened; the Practices' "manual selection" would leave the text alone until something is picked. A name offered for a word never comes before the things whose names begin with it.
- **A date is picked from a list of days** (today, yesterday, this month, …), not from a calendar.
- **Values offered are those set lately,** not all that exist on any item.
- **In a filter, `for:"the harbor project"` is now one condition,** as in the search; before, quotation marks kept nothing together there.

### Importing bookmarks (December 27, 2026)
Built as [bookmarks.md](bookmarks.md) says. The outline is the coordinator's; these were taken by the agent that built it and are the user's to decide:

- **One action for each browser** ("Import bookmarks from Firefox…" and five more) instead of one that asks for the browser first. Taken, as a question's choices can't depend on an earlier answer yet, and nothing of a browser is to be read before the browser is named.
- **The list of profiles is the question before reading.** Calling a browser's action reads its `profiles.ini` (or lists its folder) to offer the profiles; each choice says which file it reads, and choosing one reads it. There is no further "Read this?". Open: whether listing the profiles is already more than "nothing until asked" allows.
- **The names:** `bookmark` (the flag, with the source as its text), `title`, `folder`, `tag`, `added_at`, `note`.
- **Gone from the browser stays here.** An import adds and updates; it never removes a thing because the browser no longer has it.
- **Removed here stays removed,** also when the browser changes that bookmark later. The only way to get it again is to undo the import, or to remove and add it in the browser. Open: an import that brings everything again.
- **Changed here wins** over a change in the browser for the same property; other properties of that bookmark still follow the browser.
- **The same address in two browsers, or twice in one, is one thing** with a `bookmark` and a `folder` for each.
- **An imported bookmark opens in the desktop's browser,** whichever it came from. A failure to open is said in the window.
- **Not looked in:** Flatpak's and Snap's profile folders, and browsers other than the six.
- **What an import remembers** is one text for each source in the store, rewritten when the source changed; the store keeps its earlier values, so many imports of a large, changing profile grow it.

### A browser's bookmarks as one end of a sync (not built)
The user: an "explicit import", "or explicit sync i guess", and of every way: "any source/target, any direction, any method of reconciliation (for example)". The coordinator's reading: sync is one general thing with ends, a direction and a way of reconciling, and a browser's bookmarks are one kind of end. The import is built ([bookmarks.md](bookmarks.md)); its source (`lua/bookmarks/bookmark_source.lua`) has "read all" and an identity, and nothing to write one or to notice changes.

What such an end has to offer, per browser. The first author wrote this table from memory. On December 27, 2026 the agent that built the import compared it with what is published, and each statement now says which it is: **[checked]** was read in the named source that day, **[memory]** was not.

| | Firefox | Chromium and what is built on it |
|---|---|---|
| Where | `places.sqlite` in the profile. `moz_bookmarks` has `id`, `type`, `fk`, `parent`, `position`, `title`, `keyword_id`, `folder_type`, `dateAdded`, `lastModified`, `guid`, `syncStatus`, `syncChangeCounter`; `fk` is the row of `moz_places`, which has the `url` **[checked: nsPlacesTables.h]**. Type 1 is a bookmark, 2 a folder, 3 a separator; the folders at the top have the guids `root________`, `menu________`, `toolbar_____`, `unfiled_____`, `mobile______`, `tags________` **[checked: Bookmarks.sys.mjs]**. The times are microseconds since 1970; the file is SQLite with a write-ahead log; a tag is a folder below the tags folder whose rows point at the places that have it **[memory; Bookmarks.sys.mjs only says that tags are still bookmarks below that root, and that this is to end with bug 424160]**. | `Bookmarks` in the profile, one JSON file: `roots` with `bookmark_bar`, `other` and `synced`; a node has `type` (`url` or `folder`), `name`, `url`, `guid`, `id`, `children`, and `date_added`, a text with the microseconds since January 1, 1601; beside `roots` a `checksum`, a `checksum_sha256` and a `version`. No tags: the nearest is `meta_info`, texts by name on a node **[checked: components/bookmarks/browser/bookmark_codec.cc]**. |
| Read all | Three ways, none of which the browser offers. (1) Opened by SQLite like any reader: a WAL database can be read without write access if its `-shm` and `-wal` are there and readable, but while a reader has a read transaction open, a checkpoint can't run to its end or reset the log **[checked: sqlite.org/wal.html, 5 and 6]**, so the browser's own work would wait on the reader. (2) Opened with `immutable=1`: no locks and no change detection, and "incorrect query results and/or SQLITE_CORRUPT errors" if the file changes anyway **[checked: sqlite.org/uri.html]**; what is only in the log isn't read then **[memory]**. (3) A private copy of the file and its `-wal`, read by SQLite elsewhere: no lock on the browser's file, and what is in the log is read. This is what the import does (bookmarks.md says what can be stale). Firefox holds the file with an exclusive lock while it runs, so (1) would fail there instead of disturbing it **[memory]**. | Reading the file. The browser replaces it as a whole, so a read sees one state or the next **[memory]**. |
| Write one | Not from outside while it runs, and the browser doesn't expect it when it doesn't **[memory]**. What the browser offers is a WebExtension with the `bookmarks` permission: `create`, `update`, `move`, `remove`, `removeTree`; the root can't be changed; a `BookmarkTreeNode` has no tags **[checked: MDN, WebExtensions API, bookmarks and BookmarkTreeNode]**. Its sync service with an account is another **[memory]**. The remote protocol (the user's "worst case cdp or something"): WebDriver BiDi has the modules session, browser, browsingContext, emulation, network, script, storage, log, input and webExtension, and none for bookmarks **[checked: w3c.github.io/webdriver-bidi]**; through `webExtension` an extension can be installed into a running browser, which is then the extension way again **[memory for what the module's commands are]**. Marionette can run privileged script, if the browser was started with it on **[memory]**. | Not while it runs: it holds the bookmarks in memory and writes over the file **[memory]**. An extension with the `bookmarks` permission: the same eleven functions as in Firefox; entries can't be added to or removed from the root folder; write operations are no longer limited **[checked: developer.chrome.com, chrome.bookmarks]**. The DevTools protocol has no domain for bookmarks **[memory: its published list of domains couldn't be read that day]**. |
| Notice changes | The extension's `onCreated`, `onRemoved`, `onChanged`, `onMoved`, `onChildrenReordered`, `onImportBegan`, `onImportEnded` **[checked: MDN]**; from outside only the file's time, then read all and compare **[memory]**. | The same seven events in `chrome.bookmarks` **[checked]**; from outside the file's time **[memory]**. |
| An identity that survives edits | `guid` in the file **[checked: the column]**. An extension sees `id`, "unique within the profile, unchanged across browser restarts" **[checked: MDN]**; that it is the same text as the file's `guid` is **[memory]**. | `guid` in the file **[checked: the key]**. An extension sees `id` and no guid: `BookmarkTreeNode` has `children`, `dateAdded`, `dateGroupModified`, `dateLastUsed`, `folderType`, `id`, `index`, `parentId`, `syncing`, `title`, `unmodifiable`, `url` **[checked]**. So an end that reads the file and one that goes through an extension don't name a bookmark alike. |

**Getting bookmarks from a running browser through its remote protocol** (the user named it as a fallback; not built). What it would take: the browser has to have been started with the protocol on (`--remote-debugging-port` or `--remote-debugging-pipe` for Chromium, `--remote-debugging-port` or `--marionette` for Firefox), which a person's everyday browser isn't, and which opens the whole browser to whoever reaches that port. Neither protocol has bookmarks, so the way goes through an extension that the app would bring: installed through BiDi's `webExtension` module in Firefox, loaded with `--load-extension` in Chromium, asking `bookmarks.getTree()` and handing the answer back, for which it needs a channel to the app (native messaging, which needs a manifest written into the browser's folders, or a local socket). In the app that is a WebSocket client with the protocol's messages, the extension in both manifest forms, and a third implementation of the source. It reads what the browser has in memory, which is the only thing this has over reading the file; tags don't come this way in either browser. The switches and the ways to load an extension in this paragraph are from memory.

The codebase reads SQLite already (`lua/c/rows.lua`; for files of other programs in a process of its own, `lua/linux/databases.lua`), so Firefox's file needed no new library.

## Folders in a repository (December 27, 2026)

Built on the coordinator's pick of what comes next, not on words of the user's; program.md, "Folders in a repository", says what is there. All of these were taken by the agent that built it.

- **Where the sign is.** Taken: before the name, in tiles and in the list alike. Other file managers put an emblem on a corner of the icon; here a tile's picture can be a photo, a text or a folder's color, and a sign over it would need a plate of its own.
- **The signs.** Taken: `!` conflicted, `●` changed, `+` new, `–` ignored, in the colors of the marks beside changed lines (red, blue, green, pale), and the words "Conflicted", "Changed", "New", "Ignored" for the column and the filter. Git's own words are "modified" and "untracked". Open: the characters, the words, and whether ignored things get a sign at all or are only paler.
- **A folder with something new in it counts as changed,** not as new; only a folder that no commit has is new.
- **Staged or not is the same,** as in `repositories.repository`: a file is changed if it isn't as in the last commit.
- **Git is only run shut in.** A repository's own settings can make `git status` start programs. Taken: with bwrap, always; without bwrap, no signs. There is no setting for it, unlike `text_checking.confine_checkers`. Open: whether there should be one, and whether a repository the person trusts may run git as it is.
- **The search window doesn't know the status.** A search for everything changed in a repository would ask git for the whole repository, which is right when somebody asks for it; it would be one more source of the search. Not built. In a folder, the filter has it.
- **The column is called "Repository status".** Open: a shorter name.
- **When it's read again.** Taken: whenever the folder is listed again, so after a change in it, Reload, and when its window is looked at again. A commit or a change of branch made elsewhere that touches no file of the folder shows only then; nothing follows `.git`.
- **The next version control system.** Only git is installed on this machine (jj, hg, svn, pijul, fossil, bzr and darcs aren't), so git is the only implementation. Jujutsu would be next, as `lua/repositories/jj.lua` already runs it for the other interface. A Jujutsu repository that keeps a `.git` beside its `.jj` gets Git's signs now; what its own implementation would add is where the folder stands as Jujutsu sees it (a change, not a branch).
- **In a web page** folders have no signs: the reading would have to be served to the page.

## Things that aren't files (December 27, 2026)

The coordinator's pick, after the user's "not everything is a file. probably very little": each list of things that aren't files was pressed for what a file gets, and what was missing in the mechanism that all lists share was built (lists.md, "What a file gets, and a row", has the table and what was changed). Left unbuilt, as they are the user's to decide:

- **A thing that isn't a file, kept somewhere.** (Built since for the shelf and a board, with the question still open: "Things kept by their address", below.) The shelf, a board and a folder keep files. "Put on shelf" isn't offered for a running program, a drive, a step or installed software; dropped on the shelf it says "This can't be put on the shelf."; dropped on a board or into a folder its window opens and nothing is kept. All three would need the same thing: a reference to what is at an address. Open: what such a reference is when the thing is gone (a program that ended, a drive that was unplugged): a link that leads nowhere, as the shelf shows a deleted file? A copy of its properties as they were? And whether a row dropped into a folder should make a file at all. Taken: nothing is kept.
- **Undo of what was done to a row.** Pause, Continue, End, Mount, Unmount, Eject, starting and stopping a service and "Disconnect from everything" are no steps: Ctrl+Z does nothing after them and "History" doesn't list them. lists.md ("Actions that need care") proposes the opposite action (Continue for Pause, Unmount for Mount, Start for Stop if it ran), and nothing for End and Eject. Open: whether the opposite action is what Undo means there, given "Undo depends on ***INTENT***": a program that was paused may have been continued and paused again by something else in between, and unmounting a drive that a program writes to since fails. Taken: no Undo.

Taken without asking, while building:

- **"Next item" from a row goes through the list as its window shows it at that moment,** and ends when that window closes; after a restart a row's window has none. A folder's is the order and filter of the moment of opening and goes on without the folder's window (above, "Next item, previous item"). Reason: such a list sorts itself anew every few seconds, and listing it again per step would start its measuring. Open: whether both should be the same, and which.
- **The search finds a row by every text of its properties,** not only by those shown as columns: a running program by its command line, user and state. Rows that fit by name come first, and each list offers at most 20. Open: whether the command line is too much (the name of a folder finds every program started from it).
- **"Open as…" is offered for every single thing in a list,** as for every file: a row's views are its properties as a tree or as text, a software row's its page or the page's source. Ctrl+Shift+Enter on a drive opened the volume before, as Enter does.
- **A thing that isn't a file, dropped on a folder, opens in a window there.** Before, the folder tried to move it and failed with its key. Open: whether it should say so instead ("Can't move “NAME”: not a file.").
- **"Select an item to preview it"** in the empty side preview of every list, a folder's too (was "Select a file to preview it"). The page still says "file": it lists only shared folders.
- **Not built:** search sources for the trash and for services (each typed text would list all of it again); a notice per new row that a filter hides, which in "Running programs" is every program that starts.

## Things kept by their address (December 27, 2026)

The coordinator's pick: anything with an address (a web address, a row of a list) can be on the shelf, on a board, in a saved search's place and in the search's results,
by one mechanism (lists.md, "Things kept by their address"). Open, and the user's:

- **What a kept thing is once the thing is gone** (a program that ended, a drive that was taken out, a history step after a restart). The agent that pressed the lists
  before left this open, and it still is. Taken: the reference stays where it was put, under the name that the thing had when it was kept, dimmed and marked "Missing", as
  the shelf already showed a file that was deleted; opening it says that nothing is there. Nothing of the thing is copied when it's kept, so its properties as they were
  (a program's command line, a drive's size) are gone with it. Open: whether that is right, or a copy of its properties as they were should stay; whether a gone thing
  should leave by itself after a while; and whether "the same thing" can come back: a program that is started again is another row (another process number), a drive that
  is plugged in again is the same row, so the first stays missing and the second is found again.
- **A saved search doesn't ask the lists.** It finds what the search window's "Files" finds, and the things that the store has properties of, whatever they are. A
  running program is in a saved search if it has a property that fits (`tag:watch`), not because its name fits the words: asking every list at each new search would
  list the processes, the drives and the software again whenever a searched folder changes. Open: whether a saved search should find rows by their names too, and
  what that may cost.
- **How an address of the app is written where a web address is expected.** A link item on a board, and a link in a Markdown file, hold a URL. Taken: `pdog:`
  and the address (`pdog:programs/list/4321-88`), which this app follows and no other program does. Open: the name of the scheme, whether the desktop should
  be told that this app opens it, so that such a link works from other programs, and whether a link in a document (`[Running programs](pdog:programs)` in a
  Markdown file) should be followed: it isn't, as the document viewer lets only `http:`, `https:`, `mailto:` and addresses without a scheme through, and a document can
  come from anywhere.
- **A thing dropped into a folder of the disk** still opens in a window there and makes no file (as before; "Things that aren't files" above). A link file would be the
  same reference as on the shelf. Not built: a file is written into the person's folder then, which nobody asked for.

Taken without asking:

- **On the shelf, a thing that isn't a file is a link to it,** not the thing itself with its columns and actions: the shelf is a folder, and a folder's entries are files,
  folders and links. Enter opens the thing, dragging it out hands on its address, and "Remove from shelf" takes it off. It stays on the shelf when it's dragged out, as
  nothing is moved.
- **"Missing" is as old as the last look.** The shelf looks when it's listed (opened, reloaded, or changed), a saved search when it searches. A program that ends
  while the shelf is open is marked at the next of these, not at once: following every list that has something on the shelf would keep the lists measuring.
- **A web address is never marked missing:** nothing is fetched to find out.
- **A name on the shelf has "∕" where the thing's name has "/",** as a folder's entry can't have a slash in its name; a web address without a title is called by its URL, written so.
- **A window on something that is moved or renamed in the program shows it again where it is by then,** in the same window, with what was selected, typed and
  unsaved (`docs/properties.md`, "A window on what is moved"). After a move to the trash it stays and says "In the trash"; after a move by another program it says
  "cannot find". Should a window of something that went to the trash close instead?

## The removed tests (December 28, 2026)

The folders `lua/pdog_tests/`, `lua/annotated_lua/tests/` and `lua/annotated_lua/javascript/tests/` were removed in bb5eb663, as nothing ran them. They are in the
history at 04d9584b.

`lua/annotated_lua/tests/` is back, unchanged from 04d9584b: of it the user said "regression tests as in what if our checker becomes unsound
again", so it is kept and run. `lua/annotated_lua/javascript/tests/` came back after it (below). Of `lua/pdog_tests/`, what can catch a mistake is back, as "no tests" was a
misreading: the user doesn't want tests that assert that the feature is the feature. `lua/annotated_lua/all.lua` runs `lua/pdog_tests/*_test.lua`; `lua/pdog_tests/all.lua` runs what is slow or needs
the development shell, by hand. `lua/annotated_lua/tests/attacks.lua` is the
collection of programs written to get something unsound past the type checker; `docs/types.md`, "Implementation and tests", says
how it is run and what the first run after the restoring found. Open: what of it runs with every `lua/annotated_lua/all.lua`. Taken until that is
settled: the programs that attack it, those with a known outcome, and the guard of what it keeps between runs and of its processes
(`tests/attack_test.lua`, `tests/known_test.lua`, `tests/kept_test.lua`; together under a second more for a run that finds everything
kept). `bin/pdog start=annotated_lua.run tests/all.lua` takes minutes, so `lua/annotated_lua/all.lua` doesn't run it, but fails until it has passed with the current
checker (`docs/types.md`, "Implementation and tests").

Also open: the mistakes that `bin/pdog start=annotated_lua.run tests/plant.lua` plants in `kept.lua`, `uses.lua`, `workers.lua` and `check.lua` and that only cost
time, or that an error elsewhere hides, are not in `unnoticed.txt`, so a run with another seed can name one. Taken: none was added
there; whether they are listed is the user's to say.

`lua/annotated_lua/javascript/tests/`, the guard of the compiler from Lua to JavaScript, is back as well. It was the only thing that ran TypeScript over
what the compiler makes. Asked whether that should come back, the user said (as the coordinating agent passed it on): "yeah although it
should be as a regression test not necessary for sound standard builds or no?", and "we can always check/fuzz against ts right?". So it is
run on its own, by hand after a change to the compiler; `lua/annotated_lua/all.lua` and `lua/annotated_lua/page.lua` neither run it nor need Node or TypeScript.
`docs/javascript.md`, "Tests", says what it covers and what its first run found. Open, for the user:

- **TypeScript ran on December 28, and fails.** The first runs had no `tsc`. The tools are declared in `flake.nix` now and pinned by
  `flake.lock` (Node 24.22.2, TypeScript 7.0.2, Chromium 158, Firefox 160): `nix develop --command bin/pdog start=annotated_lua.run javascript/tests/all.lua`, or
  `.envrc` with nix-direnv. With them, TypeScript finds 573 errors in the page as `lua/annotated_lua/page.lua` makes it, and errors in all 40 random
  modules. So "TypeScript checks the output in strict mode" does not hold of today's page. Open: whether the compiler, the page's own
  JavaScript or the settings in `tsconfig.json` change for it.
- The random module of seed 25 is not the same in every run (two of three runs of `bin/pdog start=annotated_lua.run javascript/tests/random_test.lua 25 40`
  printed the same, one another), so the number of errors TypeScript counts in it varies. Not looked into.
- The shell of `flake.nix` leaves out what `lua/built_from_source/native.lua` and `lua/built_from_source/luajit.lua` need: they build on Alpine with `apk`, and for
  Windows with MinGW-w64, so they don't run from that shell as written. Open: whether the shell should be able to rebuild the bundled
  libraries.
- Five programs of the removed `tests/page/` (they drive the UI's modules with random steps and say what happened, for the comparison of
  LuaJIT, Node and the browsers) and `tests/apart` (it keeps a test's browsers from the folders, the screen and the network of whoever runs
  it) came back with it, as `lua/annotated_lua/javascript/tests/page/` and what is `lua/pdog_tests/apart.lua` now. Taken, as the collection compares nothing of
  the UI without them.
- `line_cases.mjs` and `line_random.mjs` test the line and not the compiler: `lua/pdog_tests/by_hand/line_test.lua` runs them. TypeScript over a page with a
  `handed.js` can't come back to this folder as it is: `to_js.lua` puts `handed.lua` into the first folder of the path of the types it is made from, so for
  types under `lua/annotated_lua/` it can't require the library.

## Things found again after another program moved them (December 28, 2026)

[kept.md](kept.md) has the rules. The user said only that a file's kind may not decide ("but we don't know about EVERY program that touches it") and that what was seen
of a thing's absence decides the unclear case ("well if we didnt see it disappear for longer than [duration]..."). The rest was proposed by the agent that built it
and answered by the coordinating agent. Open:

- **How long must a path be empty before something new there is another thing?** Taken: 5 s, as seen by the program.
- **And if the program didn't see it** (it didn't run, or the folder is one of more than 1024 that hold kept things)? Taken: the same thing.
- **Is a file that was replaced by a save the same thing?** Taken: yes, whatever program and kind. A file deleted and another made with its name while the program
  doesn't run is then the same thing too.
- **Does a copy share what is kept?** Taken: no. But the properties that are in extended attributes (`user.*`, properties.md) do travel with a file that is copied
  with its attributes (`cp -a`, `rsync -X`), as they did before: a copy made so has the tags, one made by `cp` doesn't. No identifier is written into attributes.
- **Should a move to another folder be found without listing that folder?** Not built: it needs the token of every file in the search index (about 110 bytes for
  each file, estimated), or on btrfs the kernel's lookup of an inode's path (`BTRFS_IOC_INO_LOOKUP_USER`, without root from Linux 4.18), which finds it at once but
  only there.
- **Should a move to another file system be followed?** Taken: no, it is "Missing"; only size, times and content could say that it's the same, and each of those can be wrong.
- **The look settings of a folder stay paths,** rewritten when a move is learned of; links on a board stay as they are.
- **Should a thing on the shelf that another program moved to the trash leave the shelf,** as one that our program trashed does? Taken: its entry isn't written anew with the path in the trash;
  what it shows once the trash was listed wasn't pressed.
- **Detecting a copied state folder** (two lines of writing with one maker id): not built.
- "After a move by another program it says "cannot find"" (above, "Things kept by their address") no longer holds for a rename, or a move that is found.


## The type checker's speed (December 28, 2026)

Taken without asking:

- **No more processes unless asked.** `lua/annotated_lua/all.lua` starts worker processes only if `CHECK_WORKERS` is set, as each takes a core and up to 0.6 GB, and agents
  are held to four cores. Open: what the number should be on a person's own computer when nothing is set, such as one per core.
- **The garbage collector's settings stay** (`setpause` 160, `setstepmul` 400 in `lua/annotated_lua/starting.lua`). Measured on a full check: pause 180 with stepmul 1000
  takes 6 to 9% less time and 6% more memory (0.80 GB for 0.76), pause 200 takes 12% less time for the same memory as 180. Open: whether the time is worth
  the memory.
- **Generated files are checked like any other.** The 323 files under `lua/dbus/made` and `lua/commands/made` are written by `lua/dbus/from_descriptions/write_modules.lua` and
  `lua/commands/from_manuals/write_lua.lua` with their annotations. Their types could be written out by the generator only if the checker trusted them without walking the
  code, and then a mistake in the generator would be code that no check has seen. They are walked once and kept; they only cost in a check from an empty
  cache, where worker processes take them in parallel.

Open:

- **Where a node of another file is in its source** (`places` in `lua/annotated_lua/interface.lua`) is kept beside a file's types and is in no unit, so a comment added
  to a file doesn't make the files that require it be checked again. This was so before units. Only messages read these positions; nothing keeps code that
  decides a type from reading them. Making that impossible means that positions of other files are handed to `errors.lua` alone.
- **Types are unpacked whole.** A full check unpacks 11 million values of kept types, of which the files that require them can reach 6.1 million (13,326 of
  35,677 units). Unpacking a unit only when something leads to it would take about 150 MB and the garbage collector's share of them off a full check, and off
  each worker process. Not built: a file's returned table would have to get its fields as they are asked for, and every message that lists the fields of a
  table would have to load them all first.
- **A run where nothing changed takes 0.33 s, of which 73% is hashing every source** (33 MB with SHA-256 in Lua, 135 MB/s), 11% checking the hashes of
  the entries read from the cache, 4% reading the files. Looking at a file's size and time first and hashing only where they differ would bring it to
  about 0.08 s, but a file changed without either changing would then be taken for unchanged, and a wrong "0 errors" is the worst thing the checker can do.
  Not built. The kernel's own hashing (a socket of family AF_ALG, no library) would be sound and about ten times as fast, but the kernel here refuses it
  (`bind` fails with ENOENT), so it couldn't be measured and isn't built either. A checker that stays running would also save the start, about 0.01 s.
- **A field added to a widely used type walks every file that can reach the type**, 431 for `Gap` in `lua/results.lua`, of which 355 require that file
  themselves. 430 of them come out with every unit of their own unchanged. They are walked because a result depends on all that the units it used lead to
  (`reach_of`), and that passes through every file between: a file that hands on a value of the type lets the next one read its fields without requiring
  `results`. To walk only the files that read the type, the checker would have to know which units a walk looked into, not which it could have reached.
  Units that are unpacked when first read would give that, if nothing can read an object of another file without it being noticed; with plain Lua tables
  that holds for `object.key` but not for `pairs` or `rawget`, so it isn't sound by construction yet.

## GitHub CI (December 28, 2026)
The user: "not on push eww", "i mean see fucking crescent master ci". Three workflows after crescent's (`.github/workflows/`), none of which has run:
"Build vendored binaries" builds what of `bin/` and `native/` has another pin than the recorded one and commits it; "CI" is `lua/annotated_lua/all.lua` and the claims
comparison; "CI (full)" is those and `bin/pdog start=annotated_lua.run tests/all.lua` on Linux x86-64, Linux aarch64 and Windows, and `bin/pdog start=annotated_lua.run javascript/tests/all.lua` with the tools of
`flake.nix`. Taken by the agent that wrote them, not settled by the user:

- **Nothing runs on a push.** crescent's "CI" runs on each push and pull request to master, and its build of binaries on each push that changes a
  vendored source. Taken: all three only by hand ("Run workflow"); the triggers of crescent are in `ci.yml` and `build-vendored.yml` as comments. Open:
  whether "CI" (a few minutes, nothing installed) should run on a push to master after all.
- **Nothing recorded what built the binaries that are there.** No file named a compiler, a system or a run for any of them, and
  `native/linux-x86_64/libffmpeg.so` isn't the build whose checksum `lua/video/ffmpeg_libraries.lua` has (the same size, another SHA-256).
  `data/built_from_source/vendored.txt` records them now as "by-hand" with the pins of today, so that the first run doesn't put all 104 MB into the history a second
  time. Left out are the two `libcolors.so` for Linux, which are older than the last change of `data/c/colors/source/colors.c`: the first run builds those two
  (0.5 MB). Open: whether everything should be built once by the workflow, so that each binary has a run that made it; that adds about 50 MB to what
  a clone downloads. To do it, delete a unit's lines from `data/built_from_source/vendored.txt`, or the file.
- **The workflow commits to the branch it was started on,** as crescent's does, and what it commits has run nowhere: the libraries for Windows would
  come from Alpine's MinGW-w64, and nothing says what the present ones came from. Open: a pull request instead of a commit.
- **Windows in "CI (full)"** needs `bin/luajit` to start `luajit.exe` in the shell that Git for Windows brings; that line is new and untried, as is every
  check on Windows and on aarch64.
- **crescent's fourth workflow** publishes its documentation as a site. Taken: none here, as `docs/` isn't built into one.

## Rules of form
Taken by the agent that built the first step (`lua/annotated_lua/form/`, run with `bin/pdog start=annotated_lua.run form.lua`), not settled by the user. No rule is in force: `forms` in `lua/pdog/conventions.lua` is empty.
- **What a pattern of several statements is matched against.** Taken: any list of statements. One that begins or ends with a sequence begins or ends where the list does.
- **How a `where` names a kind of node.** Taken: as a name (`kind($x) == Table`), which is refused when the rules are loaded if no such kind exists. In quotes it is a text, and a misspelled one is never equal to anything, silently. Kinds and types share names (`String`, `Function`). Taken: what is asked decides, `kind($x) == String` about the kind and `is($x, String)` about the type.
- **`function($$p) $$b end` doesn't match a function that takes `...`**, since the reader keeps that as a field and not as a parameter. Taken: left so; such a rule needs a second pattern, `function($$p, ...) $$b end`. A change lists those functions as left to look at.
- **What a rule writes** is shown in messages only, without the parentheses that a change adds (`form/rewrite.lua`).
- **Whether a change is saved while places are left to look at.** Taken by the agent that built `change.lua`: yes, as they are listed and the checker has to find nothing new. Only new errors stop it. The same goes for old names that are left. The last line then says "not finished" next to "saved", and the program fails. No option saves in spite of errors.
- **Whether refusing happens while the file is read or in a pass after it.** Taken: a pass over the finished tree, which costs about a tenth of reading the file again (0.15 to 0.2 s for all files) before any rule is looked at; with no rules it isn't made. Doing it as each node is made would cost a lookup a node and puts that lookup into the reader that the type checker uses.
- **A renamed field with one use missed** compares as "renamed" in `lua/annotated_lua/form/same.lua`: where one string names a renamed field and one that keeps its name, bytecode can't tell the missed use from the other field. Taken: the comparer says so in its header and leaves that to the type checker.

## JavaScript written by hand (December 28, 2026)

`docs/javascript.md`, "JavaScript written by hand", has the rule that `lua/annotated_lua/all.lua` holds now: what stands in a page for a Lua module has what a use of that module can reach. The rule and where it is weaker are the pick of the agent that built it. Open:

- **A field's text.** `field.edited_text` is a `text.edit` in a window, and code that a page gets reaches into it (`field.edited_text.caret`, `field.edited_text:set_text`, twelve members in seven files). A page can't have all of `text.edit`, so what it has there is held only to what compiled code uses by name. If a field offered these as its own (`field:caret()`, `field:set_text(text)`) and nothing compiled read `edited_text`, a page's field would be held to all of its class like every other, and the weaker rule would have nothing left to cover. That changes `lua/pdog/list_view.lua`, `open_text.lua`, `resource_window.lua`, `viewers/text.lua`, `lua/ui/persistent_state.lua`, `palette.lua` and `style_sheet_css.lua`. Not done: taken as it is.
- **Modules of which a page has a part.** `page/ui/text_field_renderer.js` has `list_available_commands` of `lua/ui/text_field_renderer.lua` and none of its six other functions, which are about drawing a field in a window; `page/web/json.js` has no `read_at` and `read_in_order`, `page/web/json_validation.js` no `count` and `only`. Nothing compiled uses these, so nothing is wrong, and the day something does it's an error. Whether such a module should be two, one that both have and one for windows, so that the page's has all of it: not decided.
- **What stands for a class without having its path.** `page/drawings/svg_display_list.js` is what a page has for `draw.display_list`'s DisplayList, and nothing a program can read says so; compiled code calls `round_rect`, `stroke`, `shape` and `filtered_group` on one, of which `SvgDisplayList` has all but `filtered_group` (in `lua/backdrop/effect_types`), and `close`, `popup` and `window` on a `ui.attached_popup` (in `lua/ui/marking_menu.lua`), for which nothing was found. Whether these are reached in a page wasn't tried. Holding them needs the JavaScript to name the Lua class it stands for.
- **Types.** Only TypeScript compares them, and nothing runs it by itself. The step that would need no second checker: the modules of `page/` that replace Lua become Lua themselves, written against `lua/web/browser.lua` as `lua/in_page` is, and the type checker compares the two modules.
- **Conditions in a page.** A page's search window and its lists' filters get no conditions (`pdog.condition_input`, `set_parts`), so `tag:blue` is words there and has no plate, though a page's field draws plates now (`page/tokened.js`).
