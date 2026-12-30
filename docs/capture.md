# Screenshots, a dialog for places, and being a portal backend

A design. Nothing here is built. Branch `capture`, December 27, 2026.

What the user said, and all of it: the app's "Edit" begins the way the screenshot editor of their own shell does ("see qti's screenshot tool for reference"); "ooh maybe if we get
parity enough we can replace the existing qti screenshot editor"; told that the app would then have to take the screenshot itself: "on every os !! umm also ctrl+c and ctrl+s
which requires save dialogs."; and "possibly we wanna provide xdp also". Everything else in this document was concluded by an LLM and may be wrong. What the user has to decide is
collected in "For the user to decide", each with what I would take; nothing there is settled.

Marks: [C] read in this repository's code or docs. [Q] read in `~/git/qti`. [S] looked up on December 27, 2026, in a primary source unless it says "secondary" (list at the end).
[M] from memory, not checked. [T] would have to be tried; nothing was tried for this document, since no app and no compositor was started.

## The three things are one thing each, and none is about screenshots

1. **A screen capture is a picture that has no file yet.** The app shows and edits pictures [C]. What is missing is a source of pictures that isn't a file (the screen), and a
   thing that exists before it has a place. Both are general: a pasted picture, a converted file and a new text are also things without a place.
2. **A save dialog is how a window asks for one argument of an action: a place.** "A button just calls functions" (settled.md). `save_as(place)` is a function; from the command
   line or over HTTP the place is an argument; in a window somebody has to be asked. The app already asks for a folder this way for "Move to folder…" [C]. "Open" is the same
   question for one or several existing things.
3. **A portal backend is the same two functions offered over D-Bus.** `org.freedesktop.impl.portal.FileChooser` is "ask the person for a place or for things";
   `org.freedesktop.impl.portal.Screenshot` is "take a picture of the screen" and "pick a color". D-Bus is one more frontend, as the web page and the command line are.

So there is no screenshot tool, no screenshot window, no screenshot store and no screenshot settings, and the dialog is not a second file manager.

## 1. Parity with the qti screenshot editor

What `~/git/qti/app/screenshot-editor/screenshot-editor.qml` (665 lines) and `plugin/screenshot/src/screenshot.cpp` do, in order [Q], and what the app has today [C].

| # | qti | The app today | Gap |
|---|---|---|---|
| 1 | **It's started as a program of its own**, by whatever the person bound to it. The binding isn't in the editor's folder; I didn't read the shell's configuration. | A second start of `bin/pdog` reaches the running one, but only with files to open (`pdog/open_requests.lua`). A key from anywhere exists as an interface (`keys/global_shortcuts.lua`) with one implementation (the portal GlobalShortcuts, `keys/portal_keys.lua`) and one wish, "find" (`program.lua:755`). | **A.** An action "Take a screenshot". **B.** A second start can name an action to run. **C.** A second wish for the key from anywhere. |
| 2 | **At once, before any window, it takes a picture of every screen** (`Screenshot.capture(Qt.application.screens, …)`): `zwlr_screencopy_manager_v1` `capture_output` per screen, without the pointer (`captureCursor = false`); where the compositor lacks it, Qt's `QScreen::grabWindow`. If that fails, it quits. | `wayland/screen_pictures.lua` does the same call: one picture per screen by name, upright, without the pointer, 8- and 10-bit formats. Only the eyedropper uses it (`linux/system.lua:549`, `pdog/eyedropper.lua`). Nothing else on any other desktop or OS. | **D.** An interface for capturing, and the existing code as its first implementation. **E.** The other implementations (section 2). |
| 3 | **Several screens become one picture**, each drawn into its logical rectangle (`painter.drawImage(screen->geometry(), image)`). A screen with a scale above 1 is thereby reduced to logical pixels. | The eyedropper keeps one picture per screen and never joins them. | **F.** Joining, without losing pixels (section 2, "Several screens"). |
| 4 | **The picture is shown in a window**, scaled to fit, centered. It lives in memory (an image provider), not in a file. | A picture window shows a file (`viewers/image.lua`: `around.thing` is a `files.file.File`). There is no picture without a file. | **G.** A thing without a place (section 3). |
| 5 | **The first tool is crop.** Press and drag sets a new area; the rest is darkened; a click without a drag keeps the previous area. | Built: `crop` is the first tool, Edit begins with it (`resource_window.lua:540`), the rest is darkened (`left_out`), edges can be dragged. A picture opens in view mode; Edit is a toggle. | **H.** A capture opens with Edit on. |
| 6 | **Tools:** pointer (does nothing), crop, eraser (removes whole shapes under the pointer while dragging), pen, ellipse, rectangle, arrow, text (typed in place). Buttons on top. | Built in `drawings/drawing_tools.lua`: select (which also moves shapes and deletes the selected one), eraser, pen, rectangle, ellipse, arrow, text. Buttons beside the window. | none |
| 7 | **Stroke color, fill color** (Qt's color dialog), **size** (a number field). | Built: Color, Fill, Size (`stroke_color`, `fill_color`, `stroke_size`), with a palette, "Other…" and "Pick from screen". | none |
| 8 | **Font family for text**: typed into a field, with a preview "AaBbCc". | Not there: the drawing gets one style for letters (`tools.new`'s `style`). | **I.** A font for the text tool. |
| 9 | **The wheel** changes the line width, or the font size with the text tool. **Ctrl+wheel** goes to the next or previous tool. | The wheel has no meaning for a drawing. Ctrl+wheel zooms (`larger`, `smaller`). Bindings are data (`default_configuration.lua`, and the person's own in `open.json`). | **J.** Actions "Next tool", "Previous tool", "Thicker", "Thinner", so that they can be bound; which defaults is a question. |
| 10 | **Undo, redo:** Ctrl+Z, Ctrl+Shift+Z, Ctrl+Y, for crop, shapes and erasing. | Built, same keys, and the steps survive a restart. | none |
| 11 | **Escape:** leaves the font field or a text; else, with nothing done, quits; with something done, shows "Press Escape again to discard your changes" for 2.5 s, and the second Escape quits. | Escape unselects a shape or cancels a tool. Closing a window loses nothing, since unsaved edits are kept by the thing's address and restored (`edited_texts.lua`). A capture has no address yet. | part of **G**: what closing an unsaved capture means. |
| 12 | **Ctrl+C:** draws the cropped area with the shapes at the picture's own resolution (`grabToImage` at scale 1), puts it on the clipboard as an image, closes the window, and **stays alive without a window until another program copies something** (`copyDetection`), since a Wayland clipboard dies with its owner. | Copy of an edited picture offers the edited version as `image/png`, made when somebody pastes (`given` in `viewers/image.lua:378`). An unedited one is offered as its file. What happens after the window closes depends on the desktop and on the clipboard history (`docs/clipboard.md`). | **K.** Section 3, "Ctrl+C". |
| 13 | **Ctrl+S:** Qt's file dialog (save, `.png` by default), writes the same picture there, quits. | `save` (Ctrl+S) replaces the file's content and only exists for a changed PNG or JPEG that has a file. "Save a copy" (Ctrl+Shift+S) and "Convert…" write beside the original under a made-up name. Nothing asks where. | **L.** Section 3, "Ctrl+S". |
| 14 | **After Copy or Save it's gone.** | Windows stay until closed. | **M.** Closing after Copy or Save: a question. |

Where the app already does more than the reference: shapes can be moved and stay objects after a restart; JPEG and PNG with quality; metadata; an eyedropper that reads alpha; the
picture can be dragged out. What qti lists as its own TODO ("show decorations in a list") isn't part of parity.

**The gap is A to M.** A, D, G, H and K give "press something in the app, crop, Ctrl+C". B and C make it work from anywhere. L is the dialog. E is "on every OS". F, I, J and M
are details.

## 3. Ctrl+C and Ctrl+S on a picture that has no file

(Before section 2, because section 2 produces the thing that this section defines.)

### A thing without a place

Today every window shows something with an address, and unsaved edits are kept under that address [C]. Content pasted without a target is the one exception in spirit, and it's
solved by writing a file at once: into `$XDG_DATA_HOME/pdog/things` (`program.lua:544`, `docs/program.md`).

For a capture there are two candidates, and which one is the user's (question 1):

- **a. Like pasting today:** the capture is written as a PNG into that same folder and opened. Nothing new is needed: it has a file, Ctrl+S saves edits into it, "Move to
  folder…" gives it a place. Cost: every screenshot leaves a file that the person didn't ask to keep, and "save" then never asks where, which is what the user named ("ctrl+s which
  requires save dialogs").
- **b. A draft:** the picture is kept in the app's state, next to the unsaved texts and undo steps (`pdog/journal.lua`, `edited_texts.lua`), under an address that only says
  "draft" and a number. It's restored after a restart like any unsaved change ("i want to quit the app and have it bring back all the windows next time"), and it's not among the
  person's files until they save it ("files are only written when the user saves"). Save asks for a place; after that it's an ordinary file and the draft is gone.

I'd take b, and make it general rather than about pictures: `things/` gets one more kind of address, a draft, whose `File` has content, a suggested name and a type, and no
folder. A new text, a pasted picture and a conversion result can use it later; whether pasting moves over to it is not part of this design. The picture view needs almost nothing:
it already works on content (`Opener.of_content`), and what it calls on `around` (`replace`, `add`, `put_in_trash`, `thing.name`) is what a draft implements differently: `replace`
writes the draft, `add` and `save` need a place.

What a draft must not become is a store of its own with its own settings. It's kept by what keeps unsaved texts, and it's forgotten by the same rule: `edited_texts.lua` forgets what
wasn't opened for a number of days unless it has unsaved changes. A draft is by definition unsaved, so that rule would keep it forever; for drafts the rule has to be "after that
many days since its window was closed", and how many is the existing setting, not a new one (question 2).

### Ctrl+C

What exists: `copy` on a picture offers the edited version as `image/png`, encoded when somebody pastes [C]. What is missing for an unsaved picture:

1. **A draft always offers pixels, edited or not.** Today an unedited picture is offered as its file (a path, and the file's bytes under its image type, `item_transfer.lua:39`). A
   draft has no path, so `given` must return the PNG also when nothing was cropped or drawn.
2. **The copy has to outlive the window**, since the usual sequence is copy, close, paste elsewhere. qti solves it by staying alive until the clipboard changes [Q]. The app has
   three partial answers [C, `docs/clipboard.md`]: with data control (`wayland/data_exchange.lua`, wlroots, Hyprland, KWin, niri, COSMIC) it can own the clipboard without a window;
   on GNOME, Mutter itself keeps one image format when the owner goes away; and an agent was changing `selections.lua` so that a window's connection stays until the clipboard
   is taken over. None of them holds if the picture is still to be encoded when the window is already closed. So: **closing a window that owns the clipboard with something not
   yet made makes it first** (encode, then close), and the app doesn't end while it owns the clipboard and nothing else keeps the content (the loop in `start.lua:993` already
   stays for `sharing` and `stays`; this is one more reason).
3. **The clipboard history is not the mechanism.** It can be off, and it has rules about what it remembers. With it on, the copy is in the history like any other.
4. **Formats.** Only `image/png` is offered. That's enough on Linux and macOS [M]. On Windows the clipboard wants `CF_DIBV5` (and many programs only read `CF_DIB`), with "PNG"
   as an extra registered format [M]; `data/c/win/source/passing.c` would have to offer both. Not verified.
5. **Closing after copying** is question 3.

### Ctrl+S, and the dialog

What exists: `save` replaces the content of the thing's file; "Convert…" writes next to the original under a name the app makes up [C]. Nothing takes a
place. For asking, the app has: a text (`asks = "…"` in `default_configuration.lua`), one of a few values (`value_picker.lua`, in the search window), and a folder (`pick_folder`: the search
window with only folders, and while that question is open, a click on a folder in any folder window answers it, `resource_window.lua:1271`).

All of these are the same mechanism [C, `actions/action.lua`]: an action declares `needs`, a list of `Param` with `wants` (the kind of value); an `Ask` is a function that
gets a param of a kind from the person. What isn't given is asked for; what is given (from a key binding with arguments, the command line, HTTP) isn't.

**So the save dialog is an `Ask` for a new kind, and the open dialog an `Ask` for another:**

```
-- lua/actions/new_item_location.lua (types only, as keys/global_shortcuts.lua is)
--   Place: folder: the address of a folder. name: of what is to be there. replaces: Boolean: the person agreed that what has this name there is replaced
--   wants = "place": a Place as JSON. The param can say: name (the suggestion), folder (where to begin), kinds: List({ label, endings }) and which is current
--   wants = "things": a list of addresses of existing things. The param can say: only_one, folders (folders are the answer, not a way to go on), kinds, folder
```

New actions, on every thing that has content: **"Save as…"** (`needs = { place }`; on a draft, Ctrl+S is this, as in every program whose document has no file yet) and, in
general, **"Open…"** (`needs = { things }`), which today is the search window and stays that. "Convert…" keeps asking for the format and gains nothing here; whether its
format question moves into the place question (the `kinds`) is a detail for building.

**The Ask for a place is a folder window**, the ordinary one (`viewers/folder.lua`), with a question attached:

- It opens at the param's folder, else where the thing came from, else the folder last answered with. It's the same view with the same sort, filter, layout, previews, typed
  search, path field (`show_path`) and shelf. No listing code, no navigation code and no view is added.
- The question is a bar that belongs to the window while the question is open: the name (a text field, with the stem selected), the kind if there are several, and two buttons,
  the action's verb ("Save") and "Cancel". Escape cancels (the binding `cancel`). Enter in the name field answers. A click on a file puts its name into the field. Entering a
  folder goes on.
- **Any folder window can answer**, as today for "Move to folder…": the bar is offered on the folder window in front, so a folder that is already open is one click away. And the
  search window can answer too: a folder found by anything it's found by ("folders are wrong": a place is found, not only walked to).
- **A name that is taken** asks "Replace “name”?" with what will happen (`pdog/confirmation_dialog.lua`), as GNOME, Windows and macOS do. This is the one place where something is
  overwritten, and by the person's word. What is replaced goes to the trash first, as `save` does today.
- It isn't modal within the app: the question is pending on the window that asked, which says so where "Unsaved changes" stands; other windows go on working.

**The Ask for things** is the same window with a different bar: no name field, the verb "Open", and the selection is the answer (several unless `only_one`). Enter or a double
click on a file answers; on a folder it goes in, unless folders are what is asked for, where a button "Select folder" answers.

**Why this isn't a second file manager:** there's one folder view, and the dialog adds a bar and a way to answer. What a file dialog usually has and a folder window doesn't
(bookmarks, recent places) are things the folder window should have anyway and then has for both.

**Other implementations of the same Ask.** The system's own dialog is an implementation too ("existing programs are swappable implementations"): the portal `FileChooser` as a
client on Linux, `IFileSaveDialog`/`IFileOpenDialog` on Windows, `NSSavePanel`/`NSOpenPanel` on macOS. The app's own is the default everywhere; which one is used is a setting
(question 9). In a sandboxed build (Flatpak, the Mac App Store) the system's dialog is the only one that grants access to a file, so there it's not a matter of taste.

**In a web page** (the thin client) the same Ask shows the folder view of the page; "Download" stays the way to get something onto the device itself. Not designed further here.

## 2. Taking a picture of the screen, on every OS

### The interface

One interface, in `lua/screens/` beside the screens themselves, with the shape of `keys/global_shortcuts.lua` (types and a comment, no code):

```
-- lua/screens/capturing.lua
--   Capturing: describe(told): told(Can): what this implementation can do on this computer now, so that only that is offered
--              take(wanted, told) -> Running: told(Taken), or told(nil, why); told(nil, nil): the person refused or canceled. stop() gives up
--   Wanted: from: { discriminator = "screens" } (all of them), { discriminator = "screen", name }, { discriminator = "window", id } (one of Can.windows()), or
--             { discriminator = "chosen" }: the system lets the person choose what, with its own means
--           with_pointer: Boolean
--   Taken:  parts: List(Part), in no order. pointer: Optional({ picture, x, y }): only if it came apart from the pixels
--   Part:   picture: draw.raster's Image, upright, in the screen's own pixels. name: of the screen, or nil
--           x, y, w, h: where it is in the space that the screens share, in logical pixels; nil if the system doesn't say
--           colors: nil: sRGB; else what the pixels mean (primaries, transfer function, the white level), for a part that isn't
--   Can:    screens, chosen: nil (not possible), "free", "asked once", "asked each time": what it costs the person
--           windows: Optional(Function({ told })): the windows that can be taken one by one, with id, title and program
--           pointer: nil, "in the picture" or "apart". beyond_srgb: Boolean
```

What it deliberately doesn't have:

- **No region.** A region is a crop of something taken, and crop is the editor's first tool, which is the whole of qti's flow [Q]. Asking the system for a rectangle is only
  possible where everything is possible anyway (wlr-screencopy's `capture_output_region`, KWin's `CaptureArea`) [S]. Where only the system can let the person choose an area
  (the portal with `interactive`), that is `from = chosen`.
- **No file and no window.** An implementation returns pixels. What becomes of them (a draft in a window, the portal's answer, the eyedropper's backdrop) is the caller's.
- It isn't cut down to the weakest implementation: windows, the pointer and wide colors are optional parts, as `docs/interfaces.md` has them.

The eyedropper's `take_screens` (`Map(name, Image)`) becomes a caller of this, and `screens/picked_color.lua` stays as it is: picking a color through the desktop is another
function, not a capture.

**Which implementation** is a function of the system that the person can replace, as for views and fonts: a setting `screen_capture` in `settings.toml` naming one, by default
the first in an order that prefers "free" over "asked once" over "asked each time". Implementations are named below. An existing program is one too (`grim`, `spectacle -b -n -o`,
`gnome-screenshot -f`, `maim`, `screencapture -x` on macOS), described as data (a command line and how the result comes back), never offered as a raw program.

### What exists where

| System | Implementation | Asks the person | Can't |
|---|---|---|---|
| **wlroots compositors, Hyprland, niri, river, labwc, Wayfire** | `zwlr_screencopy_manager_v1` v3 (deprecated in favor of the next one, but the only one in Debian 13's sway 1.10 and Ubuntu 24.04's sway 1.9) [S]. **Built: `wayland/screen_pictures.lua`** [C]; add `overlay_cursor`. | Nothing. Hyprland from 0.49 can ask or deny per program (`permission = …, screencopy, ask`) if `ecosystem:enforce_permissions` is on, which it wasn't by default in 0.50; a denied program gets a black picture saying so [S]. | A window. Colors beyond what the shm formats say. |
| **Sway ≥ 1.11, Hyprland ≥ 0.54, COSMIC, river, labwc, Mir** | `ext-image-copy-capture-v1` with `ext-image-capture-source-v1`: screens, and windows through `ext-foreign-toplevel-list-v1` (Sway only from 1.12); the pointer either painted in (`paint_cursors`) or apart (a cursor session) [S]. Not niri 26.04, not KWin (refused: "we won't be adding this", bug 513785), not Mutter [S]. | Nothing (Hyprland as above). | The protocol says nothing about HDR or color [S]; whether a 10-bit format carries PQ can't be known from it. |
| **Hyprland, older** | `hyprland-toplevel-export-v1` for a window, by its address [S]. | As above. | No decorations or rounding, popups clipped [S]. |
| **GNOME** | Only through portals. `org.freedesktop.portal.Screenshot` (below). `org.gnome.Shell.Screenshot` is closed to all but GNOME's own media keys and portal backend (an allowlist of bus names) [S]. `org.gnome.Mutter.ScreenCast` can be called by anyone on the session bus as of May 2026, but its authors call it private and discussed closing it [S]; I wouldn't build on it. | See "The Screenshot portal". | Decide anything without the person, except the whole screen. |
| **KDE** | `org.kde.KWin.ScreenShot2` v5: a screen, the workspace (all screens), an area, a window, the active ones; options for the pointer, decorations, shadow and `native-resolution`; the pixels come through a pipe with their `scale` [S]. KWin only answers a program whose `.desktop` file lists the interface in `X-KDE-DBUS-Restricted-Interfaces` (secondary sources; I couldn't read the check itself). Else the portal. | With the `.desktop` entry: nothing. | HDR: "KWin and Spectacle do not support HDR screenshots right now" (bug 495111) [S]. |
| **Any desktop with a portal** | `org.freedesktop.portal.Screenshot` v3: returns the URI of a PNG the backend wrote. Non-interactive: the whole screen (from 1.21.2 a `target`, including the active window; not in Debian 13, Ubuntu 24.04 or 26.04). `interactive`: the desktop's own tool, where the person picks screen, window or area [S]. | Non-interactive: xdg-desktop-portal itself asks once per program ("Allow … to Take Screenshots?") and remembers; a program without an id shares one answer with all such programs. Interactive: no question, the tool is the question [S]. | A given window or rectangle; the pointer; choosing a screen without the person. The picture has been through a file. |
| **Any desktop with a portal, 2** | `org.freedesktop.portal.ScreenCast` v6: one frame of a PipeWire stream; screens, windows; pointer hidden, embedded or as metadata; `restore_token` with `persist_mode` 2 so that the question comes once [S]. | A dialog at `Start`, each time without a token [S]. | Needs a PipeWire client, which the app has for sound only [C: `audio_io/pipewire*`] and not for video. Much work for one frame; last resort for GNOME windows. |
| **X11** | `GetImage` (or MIT-SHM) on the root window; Composite's `NameWindowPixmap` for a window; XFixes `GetCursorImage` for the pointer [M]. The app speaks X11 by itself already, for the clipboard only (`x11/clipboard.lua`) [C]. | Nothing. | Without a compositing manager, covered parts of a window. The app has no windows on X11 at all today [C], so this serves XWayland-less X sessions only once that exists. |
| **Windows 10 1903+** | `Windows.Graphics.Capture` through `IGraphicsCaptureItemInterop::CreateForMonitor`/`CreateForWindow`: one item per monitor or window, the pointer optional (2004+), HDR as `R16G16B16A16_FLOAT` [S]. | The system draws a yellow border around what is captured; removing it (Windows 11) needs a consent and a manifest capability [S]. What applies to a program without a package I couldn't find out. | One picture of all monitors (one item each). |
| **Windows 8+** | DXGI Desktop Duplication: per output, unrotated (the app turns it), the pointer apart with its shape; `DuplicateOutput1` for the output's real format, so HDR [S]. | Nothing. | The secure desktop; at most four duplications at once [S]. Protected content: not verified. |
| **Windows, any** | GDI `BitBlt` from the screen. | Nothing. | HDR and overlays: not verified, widely reported as washed out [M]. |
| **macOS 14+** | ScreenCaptureKit `SCScreenshotManager` (`captureImage`), content chosen by `SCShareableContent` or by the person in `SCContentSharingPicker`; `showsCursor`; HDR from macOS 15 (`captureDynamicRange`), and `SCScreenshotConfiguration` in macOS 26 [S]. `CGWindowListCreateImage` and `CGDisplayCreateImage` are gone from the macOS 15 SDK (secondary). | Screen Recording permission (once, in System Settings), and from macOS 15 a recurring alert that the program "is requesting to bypass the system private window picker", also for a single screenshot; monthly, less in 15.1 for programs in regular use (secondary). Apple's answer is the picker or an entitlement that is only given to remote-desktop programs [S]; one report says the picker didn't stop it. | Be silent. Nothing of the app exists on macOS yet [C]. |

**Several screens with different scales.** No system here gives one picture of all screens at their own pixels: wlroots and ext give one buffer per output, Windows one item
per monitor, KWin a `scale` per reply, and GNOME's own tool one picture at one scale (which, with mixed scales, I couldn't determine) [S]. qti draws each into its logical
rectangle and so loses the pixels of a dense screen [Q]. The design: **`Taken` keeps the parts as they came.** A crop that lies on one screen is cut from that screen's own
pixels, exactly. Only a picture that spans screens of different scales is resampled, to the densest scale among them, and the window says so. Where the system doesn't say
where the parts are (the portal's single file), there's one part and nothing to decide.

**HDR.** Only Windows (WGC, `DuplicateOutput1`) and macOS 15+ hand out pixels beyond sRGB with a statement of what they mean [S]. Sway 1.12 shows HDR10 but its capture
protocol doesn't say what the copied numbers mean [S]; KDE can't [S]; GNOME: nothing found. The app's pictures are 8-bit sRGB end to end (`raster.Image`, `0xAARRGGBB`) [C],
so the first version tone-maps into that where the system gives more and says "HDR content was reduced" once; `Part.colors` exists so that this isn't a decision of the interface.
A wide-color picture type is its own work, outside this design.

**The pointer.** Off by default, as in qti. Where it comes apart (ext cursor session, Desktop Duplication, XFixes), it can become a shape of the drawing, movable and deletable,
instead of pixels; that's cheap once `Taken.pointer` exists, and nothing has to be decided now.

### From capture to window

`capture_screen` is an action like any other (`default_configuration.lua`), in the search as "Take a screenshot", with `needs = {}` and an optional argument `from`.

1. What must not be in the picture goes first: the search window if the action was run from it, and its fade (the eyedropper waits `FADED_MS` = 200 ms for that [C]).
2. `take({ from = screens, with_pointer = false })`.
3. The result becomes a draft picture (section 3) named by the time ("Screenshot 2026-12-27 14.05.09.png"), opened in a picture window **with Edit on and Crop as the tool**
   (gap H), which is what "Edit begins with the crop tool" already gives [C].
4. From there it's the picture window: Copy, Save, drag it out, draw, undo.

Whether that window is an ordinary one, or covers the screens with the frozen picture as the eyedropper does [C: `over_screens`, a pinned layer surface per screen], is
question 4. The second is what flameshot and the system tools do and needs layer-shell or the GNOME extension; the first works everywhere.

Other programs' requests (section 4) call the same `take` and skip step 3 unless they ask for interaction.

### Starting it when the app isn't in front

Who can give a program a key from anywhere, from `docs/launcher.md` and `docs/screens.md` [C], confirmed where marked [S]:

| | |
|---|---|
| KDE, GNOME ≥ 48, Hyprland | the portal GlobalShortcuts (v2): the program proposes (`preferred_trigger`), the desktop or the person decides [S]. Built: `keys/portal_keys.lua` [C]. Needs `pdog.desktop` to exist: “Add Pandora's Glass to the applications menu” writes it, and the Nix package has it ([screens.md](screens.md), "The entry in the applications menu"). On Hyprland the person still writes the bind into their configuration [C]. |
| Sway, niri, COSMIC, labwc, river, GNOME < 48 | no portal for it (xdg-desktop-portal-wlr and -cosmic don't have GlobalShortcuts) [S]. The person binds a key in the desktop's own settings to a command that starts the program again. |
| X11 | `XGrabKey` on the root window; fails if somebody has it [M]. |
| Windows | `RegisterHotKey`; fails if another program registered the same. Print Screen belongs to the Snipping Tool on Windows 11 unless the person turns that off in Settings → Accessibility → Keyboard; Microsoft only promises that a program can take the key over while its own window is in front [S]. Not built [C]. |
| macOS | Carbon `RegisterEventHotKey` (no permission, [M]); an event tap would need Input Monitoring or Accessibility [S]. |

Two things are missing, both general:

- **C. One more wish.** `program.lua` follows one wish, "find". Wishes become a list that actions contribute to: an action can say that it wants to be reachable from anywhere,
  with a preferred key. `capture_screen` proposes Print. The desktop asks once for all of them (the reason `Keys.follow` takes a list [C]).
- **B. A second start that names an action.** `bin/pdog do capture_screen` hands the action's id, and arguments as JSON, to the running instance the way paths are
  handed today (`open_requests.lua`: a file in a directory only this user can write, so the signal carries nothing). This is the command line as a frontend to the same functions
  ("everything is just api"), and it's what a line in sway's, niri's or Hyprland's configuration calls. It is not a screenshot command: `do` runs any action that needs no
  window. Its exact form is question 10.

**If the app isn't running**, `do capture_screen` starts it. Then the order matters: **capture first, restore windows after**, or the restored windows are in the picture and
the person waits for a restart before the screen freezes. Start-up cost before the first Wayland request has to be small enough that what was on the screen at the key press is
still there [T]. With "Keep running when all windows are closed" on, this doesn't arise.

The app never writes the bind into a compositor's or shell's configuration; it says which line does it, as it does for the search key [C].

## 4. Being an xdg-desktop-portal backend

### What it means

xdg-desktop-portal (the frontend) is one process on the session bus that programs call (`org.freedesktop.portal.*`). For anything that needs a window or the desktop, it calls a
**backend**: another program that owns a bus name and answers `org.freedesktop.impl.portal.*` at the path `/org/freedesktop/portal/desktop`. GTK, Qt, Firefox, Chromium and
Electron programs open their file dialogs through it when they're sandboxed, or when told to (`GTK_USE_PORTAL=1`, `QT_QPA_PLATFORMTHEME=xdgdesktopportal`, a browser setting) [M].
So "the app is the FileChooser backend" means: when another program wants a file, the app's folder window with the question bar appears.

### Which interfaces fit what the app is

| Interface | What it asks of a backend [S] | Fits? |
|---|---|---|
| **FileChooser** | `OpenFile`, `SaveFile`, `SaveFiles` `(handle, app_id, parent_window, title, options) → (response, results)`. Options: `accept_label`, `modal`, `multiple`, `directory`, `filters`, `current_filter`, `choices`, `current_name`, `current_folder`, `current_file`, `files`. Results: `uris` (only `file://`), `choices`, `current_filter`. | **Yes: it is the Ask for a place and the Ask for things of section 3,** nearly field for field (`filters` are `kinds`, `accept_label` the verb, `directory` is `folders`). `choices` (extra checkboxes and menus of the calling program) need a place in the bar. Only things with a `file://` path can be answered: something inside an archive, on another computer or a draft has to be refused or copied out first, and which is a question for building. |
| **Screenshot** | `Screenshot(handle, app_id, parent_window, options)` with `interactive`, `modal`, `target`, `permission_store_checked` → `uri`; `PickColor` → `color (ddd)`; properties `AvailableTargets`, `version` (3). | **Yes, where the app can capture by itself.** Non-interactive: `take`, write a PNG, answer. Interactive: the capture opens as in section 2, and "Done" answers with what is left after cropping and drawing. `PickColor` is the eyedropper (alpha is dropped: the portal has three numbers). **Not on GNOME**, where the app's only capture is this same portal: it would call itself. So `Interfaces` in the `.portal` file can't be one fixed list (below). |
| **Access** | `AccessDialog(handle, app_id, parent_window, title, subtitle, body, options)` with `grant_label`, `deny_label`, `choices`. | **Yes, and needed:** the frontend asks its permission questions through it, among them "Allow … to Take Screenshots?" before a non-interactive screenshot [S]. It is `pdog/confirmation_dialog.lua`: a question, what it's about, two buttons. |
| **AppChooser** | `ChooseApplication(handle, app_id, parent_window, choices, options)` → `choice`; `UpdateChoices`. The frontend does everything else of OpenURI itself: defaults, counting, launching [S]. | **Yes, later.** `choices` are ids of `.desktop` entries, which `lua/applications/` reads [C]; the list is shown as the search window shows a list (`value_picker.lua`). It is the app's own "Open with" offered to others, and belongs with default handlers. |
| **Settings** | `ReadAll`, `Read`, `SettingChanged`: `org.freedesktop.appearance` `color-scheme`, `accent-color`, `contrast`, `reduced-motion`. The frontend merges all backends that have it [S]. | **Not now.** A backend here says what the *desktop's* appearance is. The app isn't the desktop: it reads these (or should; `docs/screens.md` lists it as missing). It fits on the day the app is the shell or the compositor ("tbf we're supposed to be a compositor ish") and when `~/git/rhizone/settings` is folded in. |
| **Clipboard** | Only exists attached to a RemoteDesktop or InputCapture session [S]. | **No.** It isn't a clipboard API for programs; it's the clipboard of a remote-control session, which is the compositor's. The app's clipboard history has nothing to offer through it. |
| GlobalShortcuts, ScreenCast, RemoteDesktop, InputCapture | The compositor's. | No, until the app is one. |
| Notification, Wallpaper, Secret, Print, Email, Account, Inhibit, Lockdown, Background, DynamicLauncher, Usb | | Not looked at. `lua/notifications`, `lua/backdrop`, `lua/secrets` and `lua/printers` exist [C], so some may fit; nobody asked. |
| **Request** | For each call the backend exports an object at `handle` with `Close()`, for as long as the dialog is open. Newer frontends also expect a `Created` signal, and poll if it doesn't come [S]. | Required by all of the above: `Close` cancels the pending Ask. |

### How a backend is installed and chosen [S]

1. **A `.portal` file** names the backend: `DBusName=org.freedesktop.impl.portal.desktop.pdog` and `Interfaces=…` (`UseIn` is deprecated). The frontend looks in
   `$XDG_DATA_HOME/xdg-desktop-portal/portals`, then each `$XDG_DATA_DIRS/…`, then its compiled-in directory, **from 1.20.1 on** (Debian 13 has 1.20.3, Ubuntu 26.04 1.21.1).
   Before that (Ubuntu 24.04: 1.18.4) only the system directory counts, which needs root or a package.
2. **`portals.conf`** says which backend serves which interface: `[preferred]`, `default=a;b`, `org.freedesktop.impl.portal.FileChooser=pdog`. It's searched in
   `$XDG_CONFIG_HOME/xdg-desktop-portal/`, `/etc/xdg/…`, `/etc/…`, then the data directories; in each, `<desktop>-portals.conf` (from `XDG_CURRENT_DESKTOP`) before
   `portals.conf`. On current versions the files are consulted one after another until one settles the interface; at 1.18.4 only the first file found is read. A backend that is
   named but has no `.portal` file or lacks the interface is skipped. With nothing configured, the frontend falls back to `UseIn` and then to the GTK backend.
3. **The frontend reads both once, when it starts.** There's no reload; a change takes effect when `xdg-desktop-portal` is restarted (inferred from its code) or at the next
   login.
4. **D-Bus activation.** "The backend must be D-Bus activatable": a file `org.freedesktop.impl.portal.desktop.pdog.service` with `Name=` and `Exec=` (optionally
   `SystemdService=`) in a `dbus-1/services` directory. That `~/.local/share/dbus-1/services` works per user is from memory [M].
5. **There is no fallback while running.** The backend is chosen by its files, not by whether it answers. If it doesn't, the calling program gets response 2 and no file. GTK
   has code to fall back to its own dialog, with a bug report that it doesn't always notice [S, secondary]; Qt, Firefox and Electron: not verified.

### What that means for the app's rules

**"The app never writes into a compositor's or shell's configuration."** `portals.conf` is neither, strictly: it's the configuration of xdg-desktop-portal. But it's the same
kind of thing, another program's configuration that the person or their distribution owns, and on NixOS (the user's qti is packaged with Nix [Q]) it's generated and read-only.
And being the FileChooser backend is taking over as a default handler for every program, which "needs asking the user" (their words about file types).

So the design separates what is the app's own from what isn't:

- **The app's own files**, which only say "this backend exists" and change nothing by existing: the `.portal` file and the D-Bus service file. They ship in the repository as
  data (`data/portal/`), so that a package or a Nix module installs them, and an action can put them into the user's data directories. Existing alone doesn't make the app the
  handler of anything, because `portals.conf` (or the desktop's default) still names another.
- **The choice** (`portals.conf`). An action "Use Pandora's Glass for other programs' file dialogs…" (and one each per interface, since they're independent) opens a question that
  says what will change, for which programs, what happens when the app isn't running, and how to undo it. What it does on "yes" is question 6: write the line itself, or show
  it. Either way it first works out which file is in effect (the desktop-specific one wins), and never touches one it can't write or that is a link into a store.
- **Undo** is the opposite action and restores exactly the previous line; the app remembers what it replaced.
- Since the frontend reads its files once, the question also says that it takes effect at the next login, or offers to restart `xdg-desktop-portal` (a user service), which is
  one more thing to ask.

**The Screenshot interface and the fixed `Interfaces=` line.** Whether the app can serve Screenshot depends on the desktop it's running in, and one user can log into several.
Two `.portal` files (`pdog.portal` with FileChooser, Access, AppChooser; `pdog-capture.portal` with Screenshot) with the same bus name solve that: `portals.conf`
names the second only where it's true, and desktop-specific files (`sway-portals.conf`) keep it per desktop.

### What the app has for D-Bus, and what a backend needs

Has [C]: its own D-Bus in Lua (`lua/dbus/`: wire format, authentication, a connection that never blocks); typed client modules generated from the interfaces' XML
(`lua/dbus/from_descriptions/write_modules.lua` → `lua/dbus/made/`, among them all `org.freedesktop.impl.portal.*`, but only as a caller: `call`, `read`, `hear`, `follow`); taking a bus name
(`Bus.offer(name, serve, done)`, `RequestName` without queueing); answering calls (`connection:answer(serve)`: one function for everything that arrives, with
`call.answer(signature, write)` and `call.refuse(name, text)`, which can be called later, so a dialog that takes minutes is possible); sending signals (`connection:signal`).

Needs:

1. **The serving side generated from the same XML**: for an interface, a table of functions with typed arguments goes in, and a `serve` comes out that reads the arguments,
   calls the function and writes the answer. "Machine-readable descriptions instead of handwritten bindings". Today's only server (`answer`, for BlueZ agents) is by hand.
2. **Routing** by path, interface and member in front of the one `serve`, since Request objects come and go at their own paths.
3. **`org.freedesktop.DBus.Properties`** (`Get`, `GetAll`) for `version` and `AvailableTargets`, **`Introspectable`** and **`Peer`**. The frontend reads `version` to decide
   what it may ask [S].
4. **The parent window.** `parent_window` is `wayland:<handle>` from xdg-foreign, or `x11:<xid>` [S]. To put the dialog over the asking program's window, the app imports the
   handle (`zxdg_importer_v2.import_toplevel`, `set_parent_of`) [M]; the app has no xdg-foreign code [C]. Where the compositor lacks the protocol, or the parent is an X11
   window, the dialog is an ordinary window that comes to the front. `modal` would be `xdg-dialog-v1`, also missing, also optional.
5. **Nothing for file descriptors** in these interfaces (KWin's capture and the Clipboard portal would need them; the connection passes them already [C]).
6. **Where a screenshot for another program is written.** The answer has to be a `file://` URI; for sandboxed programs the frontend re-exports it [S]. The app writes into
   `$XDG_RUNTIME_DIR/pdog/` (memory, gone at logout), not among the person's pictures: the asking program gets the picture, and keeping it is its business (question 8).

### When the app isn't running and a program asks for a file dialog

The bus starts it from the service file. That start must not be an ordinary one:

- **It starts with no windows and doesn't restore the last session.** Restoring is put off until the person starts the app themselves; `program.start()` is what restores [C],
  and an activated start doesn't call it until then. Otherwise a "Save as" in a browser would bring back twenty windows.
- **It shows the dialog and stays** for a while afterward (the next dialog shouldn't pay the start again), then ends if nothing else keeps it: one more reason in the loop that
  already knows `stays` [C]. How long is a setting.
- **Time.** The frontend waits for the answer to its method call, which only comes when the person has chosen, so slowness shows as a late dialog, not an error; D-Bus gives up
  on an activation that doesn't take its name in time (25 s by default [M]). The app's cold start to first window isn't measured here [T].
- **If the app can't start or crashes**, every file dialog of every program that uses the portal fails until the line is removed, since there's no fallback. That is the real
  price of being the default, and the question to the person has to say it. A running instance that owns the name must also never block: an Ask that is open while the app
  restarts to update itself has to be answered (canceled) first.
- The running instance takes the name at start if the person turned the backend on, so the bus never starts a second one; `only_one` covers the race.

On Windows and macOS there's nothing like this: other programs' file dialogs belong to the system, and "provide xdp" has no counterpart. Screenshots for other programs neither.

## 5. For the user to decide

Each with what I'd take. None of these is settled, and none was said by the user.

1. **Where a capture lives until it's saved:** (a) a file in the app's folder for pasted things, as pasting does today, or (b) a draft in the app's state that becomes a file
   only on Save. *I'd take b*: it's what makes Ctrl+S ask where, and it leaves no files behind.
2. **What closing an unsaved capture does.** qti: Escape twice throws it away. The app keeps unsaved changes instead of asking. *I'd take:* closing keeps the draft and it can
   be reopened (from "Switch window…"/recently closed) for as long as the existing setting for forgetting unopened things says; "Discard" removes it at once. I'm least sure
   of this one: it trades qti's "gone means gone" for the app's "nothing is lost".
3. **Does the window close after Copy or Save?** qti: yes, both. The app's windows: never by themselves. *I'd take:* yes for a capture started by the key from anywhere
   (otherwise each screenshot leaves a window to close), no for one started from the search or for any picture opened from a file; one setting.
4. **Ordinary window, or the frozen screens with the editor on top?** *I'd take* the ordinary window first, since it works on every system and is the picture window as it
   is, and the covering form later as a second form of the same thing ("why would anything have one form").
5. **What the key captures:** all screens (qti), the screen with the pointer, or the window in front where the system can; pointer in or out. *I'd take* qti's: all screens,
   no pointer; the others as arguments of the same action.
6. **`portals.conf`: may the app write the line after asking, or only show it?** *I'd take:* write it after a yes when the file in effect is an ordinary file in
   `$XDG_CONFIG_HOME` or doesn't exist; show the line when it's generated, linked, or only a system file is in effect. If "never writes into configuration" is meant to cover
   this file too, then show it always, as for Hyprland's key.
7. **Which interfaces, in what order.** *I'd take:* FileChooser with Request and Access first; Screenshot and PickColor where the app captures by itself; AppChooser together
   with default handlers; not Settings, not Clipboard.
8. **May a program's request start the app when it isn't running?** The alternative is that dialogs fail while the app is closed, which nobody would accept, so the real
   question is whether turning the backend on may also turn on staying in the background (today "off unless switched on", `docs/questions.md`). *I'd take:* yes, said in the
   question, started without windows, ending again after a while.
9. **The app's own Save and Open: its own dialog on every system, or the system's on Windows, macOS and GNOME?** *I'd take* its own as the default and the system's as a
   choice, since "anything replaceable is a function"; a sandboxed build has no choice.
10. **The command line for B:** `bin/pdog do <action id> [arguments as JSON]`. *I'd take* that and nothing more now; a real command-line frontend (names, flags, help
    from the actions' own descriptions) is its own design.
11. **The key to propose:** *Print*. On GNOME and Windows the system has it, and the person frees it in the system's settings; the app only says so.
12. **Wheel and Ctrl+wheel in Edit** (gap J): qti changes size and tool; the app zooms with Ctrl+wheel. *I'd take:* add the four actions, bind the plain wheel to size while a
    drawing tool is active, leave Ctrl+wheel as zoom.
13. **A font for the text tool** (gap I): *I'd take* the app's font chooser (`docs/fonts.md`) in the tool's settings, after everything else.

## Order of building

Each step is useful without the next.

1. **Draft things, and "Take a screenshot" in the search** (gaps A, D, G, H, F): `screens/capturing.lua`; `wayland/screen_pictures.lua` behind it; a draft picture opened in
   Edit with Crop; Copy offers it. On wlroots compositors and Hyprland this is already the qti flow from inside the app.
2. **Copy that survives the window** (K): make before closing; stay while owning the clipboard. Useful for every edited picture, not only captures.
3. **`do <action>` and the second wish** (B, C), capture before restore on a cold start. From here the user can bind their key to the app instead of the qti editor.
4. **The Ask for a place and for things; "Save as…"** (L): the bar on the folder window. Ctrl+S on a draft. Parity with qti is reached here, on the systems of step 1.
   Useful alone for every thing: there's no "Save as" today.
5. **More implementations of `Capturing`**, each alone: `ext-image-copy-capture` (COSMIC; windows); the portal Screenshot (GNOME, and anything else); KWin's ScreenShot2;
   external programs as data; Windows (Desktop Duplication first: no border, no question); macOS with the rest of macOS.
6. **D-Bus serving generated from XML** (with Properties and routing), and with it **FileChooser, Request, Access**; the two data files; the action that asks. xdg-foreign
   for the parent window.
7. **Screenshot and PickColor as a backend**; then **AppChooser** with default handlers.
8. Details: I, J, M, the pointer as a shape, the covering form, wide colors.

## As built (steps 1 to 4)

Where what was built differs from the above:

- **A draft is a file,** a PNG in the state folder (`drafts/`), not an address that only says "draft". Everything that works by address (opening, restoring after a restart,
  unsaved changes) then works unchanged. `program.is_draft(at)` is the only place that knows; a view gets `around.is_draft`. Saving removes that file, with its unsaved
  changes and undo steps, as a permanent delete does. The search lists the drafts that aren't in a window. None is forgotten after a time: unsaved things never are.
- **Several screens** become one picture at the scale of the densest screen, and the others are enlarged by nearest pixel (`screens/combined_screenshot.lua`), instead of a crop being cut
  from its own screen's pixels. The window says so when it happened.
- **Copy** (K): a view that makes what was copied only when somebody pastes makes it before its window closes, and the program goes on without a window while a window's copy
  is on the clipboard (not for the primary selection, not for the clipboard history's own connection). It ends when another program copies.
- **`do`** runs the actions that need no window (`program.lua`, `general_actions`), without arguments so far. `asked.action_in` reads it from the command line. An unknown one is said beside the front window.
- **Keys from anywhere:** `desktop.global_shortcuts` lists action ids; they're asked for together with the search key. Only the portal's GlobalShortcuts implements
  `keys.Keys`, and it wasn't tried here: the trial compositor has no portal.
- **The place** (`actions/new_item_location.lua`): a Param that wants `"place"`. While one is asked, each folder window shows the name field; Enter there answers with that folder. It
  begins in the thing's folder, or for a draft where the last one went, else home. Nothing is replaced: a taken name gets a number. Pictures, texts and
  tables have "Save as…", after which the window shows the new file; a folder window that was only opened for the question closes. Nothing asks for existing things (Open) yet.
- **Not built of the gaps:** J (wheel and tool keys), I (font), and closing after Copy (question 3).

## Not verified

- Nothing was run. Every [T] and every statement about how the app would behave is from reading code.
- I didn't read the user's shell or compositor configuration, so I don't know which key starts the qti editor, with which window rules, nor whether `QtiWindow` is an ordinary
  window or a layer surface (the QML scales the picture to fit, which suggests a window).
- **X11:** all of it is from memory.
- **KDE:** the body of KWin's permission check for ScreenShot2 and whether `CaptureInteractive` is exempt (sources disagreed); what the KDE portal backend adds to the
  Screenshot permission.
- **Hyprland:** whether `ecosystem:enforce_permissions` is still off by default in 0.57.
- **niri and COSMIC:** only from wayland.app's support tables, which give the version they were generated for, not since when.
- **Mixed scales:** which scale GNOME's and KDE's own tools and portal backends use for a picture over screens of different scales. **HDR:** GNOME 49 to 51; BitBlt on Windows;
  whether a 10-bit buffer from Sway 1.12 is PQ.
- **Windows:** whether Windows.Graphics.Capture works without a question and without the border for a program that has no package; protected content in Desktop Duplication;
  whether `RegisterHotKey` gets Print Screen in the background while the Snipping Tool setting is on; the clipboard formats.
- **macOS:** whether the picker avoids the recurring alert (Apple's engineer says yes, one report says no); that `RegisterEventHotKey` needs no permission; Apple's own page
  on the removed CoreGraphics calls.
- **Portal:** that xdg-desktop-portal must be restarted for a changed `portals.conf` (inferred from the absence of reload code); the version that introduced `portals.conf`
  (1.17.0 inferred); per-user `dbus-1/services`; the backend side of xdg-foreign; the version with the Request's `Created` signal; what Qt, Firefox and Electron do when the
  backend fails; D-Bus's activation timeout; which toolkits use the portal for unsandboxed programs by default.
- Pages were read through a summarizing fetcher by a second agent, so quotations are as relayed.

## Sources

Read December 27, 2026.

- Wayland: [wlr-screencopy](https://wayland.app/protocols/wlr-screencopy-unstable-v1), [ext-image-copy-capture](https://wayland.app/protocols/ext-image-copy-capture-v1),
  [ext-image-capture-source](https://wayland.app/protocols/ext-image-capture-source-v1), [ext-foreign-toplevel-list](https://wayland.app/protocols/ext-foreign-toplevel-list-v1),
  [hyprland-toplevel-export](https://wayland.app/protocols/hyprland-toplevel-export-v1); [Sway releases](https://github.com/swaywm/sway/releases);
  [Hyprland 0.49](https://hypr.land/news/update49), [permissions](https://wiki.hypr.land/0.50.0/Configuring/Permissions/); [KWin bug 513785](https://bugs.kde.org/show_bug.cgi?id=513785).
- Versions in distributions: tracker.debian.org and launchpad.net pages of `sway`, `wlroots`, `hyprland`, `xdg-desktop-portal`.
- Portals: [Screenshot](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.Screenshot.html),
  [ScreenCast](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.ScreenCast.html),
  [GlobalShortcuts](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.GlobalShortcuts.html),
  [writing a backend](https://flatpak.github.io/xdg-desktop-portal/docs/writing-a-new-backend.html), [portals.conf](https://flatpak.github.io/xdg-desktop-portal/docs/portals.conf.html),
  [window identifiers](https://flatpak.github.io/xdg-desktop-portal/docs/window-identifiers.html), the `doc-org.freedesktop.impl.portal.*` pages beside them; in
  [the source](https://github.com/flatpak/xdg-desktop-portal): `NEWS.md`, `desktop-portal/xdp-portal-config.c`, `screenshot.c`, `file-chooser.c`, `open-uri.c`, `settings.c`, and
  `src/portal-impl.c` at 1.18.4. The `.portal` files of the KDE, GNOME, Hyprland, wlr and COSMIC backends.
- GNOME: gnome-shell `js/ui/screenshot.js`, `js/misc/util.js`; [Mutter ScreenCast security](https://discourse.gnome.org/t/security-for-mutter-screencast/35009).
- KDE: [`org.kde.KWin.ScreenShot2.xml`](https://invent.kde.org/plasma/kwin/-/raw/master/src/plugins/screenshot/org.kde.KWin.ScreenShot2.xml); bugs
  [435696](https://bugs.kde.org/show_bug.cgi?id=435696), [495111](https://bugs.kde.org/show_bug.cgi?id=495111), [496439](https://bugs.kde.org/show_bug.cgi?id=496439).
- Windows (learn.microsoft.com): `GraphicsCaptureSession`, `IGraphicsCaptureItemInterop`, "Screen capture", `IsBorderRequired`, "Desktop Duplication API",
  `IDXGIOutput5::DuplicateOutput1`, `RegisterHotKey`.
- macOS (developer.apple.com): `SCStreamConfiguration`, `SCScreenshotManager`, `SCScreenshotConfiguration`, `SCContentSharingPicker`, the persistent-content-capture
  entitlement, [forum thread 765103](https://developer.apple.com/forums/thread/765103).
- [D-Bus specification](https://dbus.freedesktop.org/doc/dbus-specification.html).
