# One UI for windows and web pages

A UI is described once, by meaning rather than by boxes. `ui.window_renderer` displays it in a window, `ui.page` and `ui.markup` turn it into HTML and CSS of the kind a person would write: real buttons, tables and dialogs, readable without scripts.
In a page, the UI code runs in the browser (javascript.md), and the data stays with the program.

Alternatives that don't work: running our layout in the browser produces absolutely positioned boxes without meaning. Attaching layout to each element produces nested `div`s. Using HTML and CSS as the source would require implementing CSS for windows.

- **`ui.page_description`** describes the content. The kinds are `page`, `heading`, `text`, `picture`, `link`, `button`, `field`, `check`, `one_of`, `range`, `unfold`, `group`, `table`, `plane`, `document` and `formatted_text`, plus menus and dialogs. Add a kind only if HTML has an element or the ARIA practices a pattern for it.
- **`ui.style_sheets`** describes the appearance, as data.
- **Actions are named functions** such as `press` and `done`, with `keys = { "ctrl+z" }`, not handlers for raw input. So the browser knows in advance which keys are taken.

## Looks

A look is a set of rules. A rule named after a kind applies to all things of that kind. Other rules are assigned to individual things (`look = sheet.card`) and apply on top of it.

- **Properties:** `lay`, `across`, `down`, `before`, `after`, `top`, `bottom`, `least_w`, `most_w`, `least_h`, `most_h`, `size`, `weight`, `color`, `align`, `fill`, `line`, `round`, `ring`, `behind`, `front`, `shadows`, `solid`, `turned`, `scaled`, `blend`, `cut`, `spread`, `of`. `looks.lua` documents them.
- **Conditions:** `hovered`, `pressed`, `chosen`, `active`, `open`, `off`, `state` (defined by the program), `within` (inside something with that name or kind), `above` and `below` a width, `dark`, `still` (reduced motion), `no_hover`. A condition can change any property.
- **Layouts:** `down` (stacked), `across` (wrapping row), `places` (named grid areas) and `tiles` (equal columns). Each is a module in `lays/` that implements both the window and the CSS version. Other layouts need a new module.

Differences from CSS that avoid common mistakes: the last matching rule wins, without specificity. There are no margins, only padding and gaps. Only text properties are inherited. Borders take up space. Lengths are multiples of the user's text size.

`looks.check` refuses what would differ between window and page, such as shadows on the page itself, or `turned` on the main table. If a look says nothing about `active`, a 2 px focus ring is drawn.

A look refers to pictures by name, never by address, so a look from someone else can't cause requests.

## Special cases

- **Tables** with many rows should be the `main` content of the page. Elsewhere a table is as high as its rows, up to `most_h`. A table with a selection is an ARIA grid, so its cells can contain fields and buttons. Items of a list to choose from can only contain text.
- **`side`** is placed beside a plane or a multi-line text that fills the page: 22 em wide, or below it in pages narrower than 48 em. It can't be combined with a table as `main`.
- **Initial focus:** in a window, the element that asks for it, else the last focused one, else the first control in `main`. In a page nothing has it unless something asks, so the arrow keys scroll.
- **Long press** opens context menus. Android sends `contextmenu`; for iOS we detect it ourselves (500 ms, 10 px). Untested on an iPhone.
- **Text direction** within a text follows its content; the alignment follows the page, unless a look sets it.

**Planes** show something larger than the view, such as a map or a scan. `ui/zoomable_plane.lua` calculates zoom and position for both windows and pages.

- Zoom by Ctrl+wheel, two fingers (only in pages), `+`, `-` and `0`, from 1/64 to 32. Add buttons as well, because multi-finger gestures need an alternative (WCAG 2.5.1).
- Marks on a plane only react to the pointer. Give the plane and a table the same `list`: the table then provides keyboard access and the screen reader's text, and selection and scrolling stay in sync.
- `plane:give(done, area)` asks the user to draw or change a rectangle, by dragging, by clicking two opposite corners (WCAG 2.5.7), or by keyboard: arrows move it, Shift+arrows resize it, Enter confirms, Escape cancels. The rule `draft` styles it.

## Formatted text

A `formatted_text` holds a list of blocks as `documents.document` has them, so whatever reads documents can fill it, such as `documents.markdown`. It is as high as its content and scrolls with what is around it. `ui.markup` turns it into real elements. A window lays out the same elements with `lua/pages` (`ui.formatted_text_view`), which is why both start from one style sheet, `ui.formatted_text_styles`.

- **Content:** paragraphs, headings, lists, quotes, code, tables, links, pictures and footnotes. What can't be shown yet, such as formulas and comments, is there as `[formula: x^2]`.
- **Looks:** the rules of `heading`, `heading_1` to `heading_6`, `text`, `link` and `picture` apply as elsewhere. The other parts have kinds of their own: `text_list`, `text_list_item`, `text_quote`, `text_code`, `text_code_block`, `text_table`, `text_cell`, `text_heading_cell`, `text_notes` and `text_line`, and those for the colors of code. Rules for `group`, `table`, `row` and `cell` don't reach into a text. The gap of a `down` layout is the space between blocks.
- **Refused looks:** gradients and pictures behind a part, `front`, `turned` and other properties that `lua/pages` can't draw. A page with a formatted text refuses them for `heading`, `text`, `link` and `picture` everywhere.
- **Pictures** are referred to by name, and the program resolves the names. A name that it doesn't know is an error.
- **Links** can lead where a `link` can, or to a heading of the same text: `#how-long` for "How long", as on GitHub. Other addresses are an error, including relative ones such as `other.md`; whoever hands over the text resolves those first. In the page, the ID of a heading begins with that of the text, because two texts can have the same headings.

### Colors of code in a formatted text

`pdog.highlighted_code` asks the computer's colorer (`pdog.text_colors`) what stands where. Its `get_ranges` is the option `get_code_ranges` of `ui.window_renderer`, `ui.page` and `browser_client.dom_renderer`, which know no colors of code without it. Each colored part becomes a `<span data-syntax="syntax_keyword">`, and the language is the class of the `code` element (`language-lua`).

- **Windows and live pages** show the code at once and color it when the ranges arrive. A rule for code can only have a `color`, so nothing moves.
- **Static pages** have to wait, since `ui.page` doesn't: `write_colored(create, on_written)` calls `create` again until everything that it asked for is there, and then hands over the page and the code that stayed plain, with the reasons.
- **Looks:** the kinds are `syntax_comment`, `syntax_keyword`, `syntax_string`, `syntax_number`, `syntax_function`, `syntax_type`, `syntax_constant`, `syntax_property` and `syntax_removed`. Without a rule they have the colors of `ui.code_colors`, for a light or a dark background depending on the color of the text around them. These have a contrast of at least 4.5 on backgrounds from white to `#f4f4f4` and from black to `#303640`. A look with a block between these needs its own colors.
- **Not the Custom Highlight API,** which colors text that is being edited ("Syntax highlighting" below): it needs a script, and these colors have to be there without one. The reasons for it don't apply here either: nobody types in this text, so its elements don't change with each letter.

## Large tables in pages

The browser scrolls the page. Up to 30,000 rows, all of them are real elements, so that the browser's search, printing and screen readers have the whole table. They are grouped in `tbody` elements of 100: the groups near the visible area are made at once, the others while the browser has nothing else to do, and `content-visibility: auto` keeps it from laying out what isn't near. Rows that nobody can see yet are made without previews (`is_unseen` in `ui.page_description`' Table), so nothing is fetched for them.

| 30,000 files in Chromium | memory of the tab | one step of fast scrolling |
|---|---|---|
| rows near the visible area only | 252 MB | 16 ms |
| all rows, in groups of 100 | 380 to 460 MB | 20 ms (at most 63 ms) |
| all rows in one group, `content-visibility` for each row | 1.7 GB | 115 ms |

Making them all takes 0.5 s of work, spread over about 2 s. In larger tables, the groups that aren't near contain only the names with `hidden="until-found"`, which the browser's search finds. For 100,000 songs this took 228 MB instead of 1.7 GB for all rows.

- When the data comes over the network, only names near the visible area are known, so the browser's search doesn't find the rest.
- Safari supports `until-found` only partly.
- An element can't be higher than about 33 million pixels, 18 million in Firefox ([source](https://meyerweb.com/eric/thoughts/2025/08/07/infinite-pixels/)). That's roughly 1,000,000 and 500,000 rows.

## Differences between window and page

- An open drop-down list looks like the browser's own.
- In a page, a button is pressed on releasing Space, and holding Enter repeats it. A window presses once, immediately.
- In a formatted text, only links react to the pointer in a window: `hovered` on a paragraph or a heading in it applies only in pages. Checkboxes of lists are gray in pages, because browsers draw disabled ones so.
- A click outside a menu also activates what's there in a page. In a window it only closes the menu.
- Without scripts, table selection, arrow keys in menus and context menus don't work.
- Browsers scroll to content that sticks out because it's `turned` or `scaled`.
- The page's Content-Security-Policy blocks inline styles, so a plane's picture and marks only appear once the script has run.

`lua/pdog_tests/by_hand/page_test.lua` shows the same descriptions in a window and in Chromium and Firefox and compares every box (within 0.35 px, text vertically within 1.5 px), pixels, and what a screen reader is told. `lua/pdog_tests/by_hand/plane_test.lua` compares planes. They take minutes and run in the development shell: `nix develop --command bin/luajit lua/pdog_tests/all.lua page plane`.

## Connecting other devices

`lua/web/server.lua` and `device_registry.lua` serve a UI to other devices; `device_connection_view.lua` is the UI for managing them. Nothing is reachable by default. A connected device can do everything that the objects it was given allow, so give it only those it needs (javascript.md, "Security").

The live connection is a WebSocket, because browsers allow only six HTTP/1.1 connections per host across all tabs. With server-sent events, the seventh tab would hang.

### Authorization

1. The program shows a link and a QR code with a random token that works once and for five minutes. It's after the `#`, so it isn't sent or logged with the address.
2. The device exchanges it for a cookie (32 random bytes, `HttpOnly`) and a private path (16 random bytes, `/3f9a…/`). The program stores only a hash of both together.
3. The user can see the connected devices and disconnect each one, which takes effect immediately. Their names come from the browser and aren't trustworthy.

**The path is a secret, too.** Browsers send cookies to every port of a host ([RFC 6265, 8.5](https://www.rfc-editor.org/rfc/rfc6265#section-8.5)), so another program on the same host could receive ours. The cookie is therefore limited to the private path, which other programs don't know. Consequences:

- All addresses in a page must be relative.
- The page keeps its path in `localStorage`, which is separate for each port, never in a cookie. Never put it into logs or error messages.
- An unknown path and a wrong cookie get the same answer.
- If another program is reachable at the same origin under a different path (see "How it's reached"), its pages can read our `localStorage` and so learn the private path. They still can't read the cookie, but they can send requests with it, so only put programs you trust on the same origin.

The server also answers only requests with its own `Host` and `Origin`, which prevents DNS rebinding and cross-site requests, and its Content-Security-Policy allows only our own scripts.

**Not protected against:** programs of the same user on the computer; another program on the same host that deletes our cookie by setting many, or imitates our page on its own port.

### HTTPS

The server listens only on localhost unless it's told otherwise, and doesn't do TLS itself. Put a reverse proxy such as `tailscale serve` in front, which must pass `Host` on unchanged, and tell the program its public address (`addresses` in the sharing settings, `lua/pdog/sharing.lua`).
Without HTTPS, browsers disable clipboard access for scripts, and others in the network can read along. `tailscale serve` publishes the computer's name in the certificate transparency log. This setup was tested with a similar proxy (`data/tests/front.js`), not with Tailscale itself.

If the address is `localhost`, no QR code is shown, because it would lead a phone to itself.

## The app in a browser

"this is about webui not phone. partly the webui should 'just' be another projection", and "we're supposed to be a compositor ish". So the page runs the same program as the desktop: the same windows, views, actions and looks, shown by the browser. Files, thumbnails, image decoding and search stay on the computer.

What works: folders, pictures, films and sound, texts and 3D models (models.md), and downloading files, in windows of their own; sorting, filtering and layout of folders; and appearance settings. If the device may change things, also editing texts, showing what was changed in them, "Save as…" (a new name in the same folder), cropping pictures, drawing on them, saving them without their metadata, creating, renaming, moving, copying, removing, undo, pasting, dragging and uploading files.
**To other programs,** a file can be dragged in browsers based on Chromium, which download it where it's dropped (`DownloadURL`): one file at a time. Firefox and Safari have nothing like it, so there, and for several files, "Download" saves them. It's the browser's own download (`lua/browser_client/file_urls.lua`), so its progress and stopping it are where the browser has them, and it goes on if the page is closed.

**Contents that the browser loads itself:** `content/{address}` in `lua/web/server.lua` sends a file as it reads it, a quarter of a MiB at a time, and reads the next piece when the one before has left. So its size doesn't matter for memory, and other windows and requests aren't kept waiting. A part can be asked for (`Range`), which is how `<video>` seeks and how a download goes on after an interruption. The address is resolved anew for each request, by the same way as everything else a device asks for, so it gives nothing more, and links that lead out of the shared folder are refused.
Only sound, films and pictures are sent with their own type; HTML and all others only as downloads, because they would run with the rights of the page. SVG files are shown in an `<img>`, where browsers run no scripts and load nothing from outside. For someone who opens the address itself, they're sent with `Content-Security-Policy: default-src 'none'; style-src 'unsafe-inline'; img-src data:; font-src data:; sandbox`: no scripts, an origin of their own, and only what is in the file. A paused film may leave its connection waiting for 10 minutes; after that the browser asks again.
Measured with a film of 2.3 GB, 20 Mbit/s and 15 minutes in Chrome with the size of a phone, on the same computer: the program took 64 to 97 MB while it played, 117 MB at most, and 75 MB before; seeking took 0.3 to 0.45 s (0.4 s in Firefox); other requests took 1 to 3 ms while it played, and up to 12 ms while the file was downloaded at about 100 MB/s.
Browsers open at most six connections to a server that has no HTTP/2, so more than five downloads at once keep the page waiting until one is complete.

**Films and sound** are played by the browser's own `<video>` with its controls (`lua/browser_client/playing.lua`). What it can't decode isn't converted; the page says so and offers the download. They're recognized by the ending of their names.

**Links in a shared folder** open what they lead to if that is shared as well. The computer never follows them; it only says where one inside leads, and the page opens that by its own address. For any other link the page says that it leads to something that isn't shared.

**Search** is the same command palette as on the desktop (`pdog/command_palette.lua`), with the same shortcuts, in a modal `dialog`. The computer searches (`pdog/search.lua`), only in what the device's link gives, and sends results as it finds them. A search that nobody asks for any more ends after 10 seconds.
The page itself has the actions, the open windows and what was opened recently. Calculator, unit conversion, notes and tasks are sources of the computer (`ask` in `pdog/search.lua`): an entry says as data what picking it opens or copies, and one that says neither, such as an application, isn't sent.
Notes and tasks are only searched in notebooks inside what is shared, or in the shared part of a notebook (`pdog/shared_notebooks.lua`). As on the desktop, texts are found if the folder has an index, otherwise only names; for a single shared file its folder's index isn't asked.

```sh
bin/pdog web=~/Pictures              # shares it until the program ends, and prints a link that connects one browser on this computer
bin/pdog change=~/Pictures           # the same, and the browser can change it
```

- The app builds the page's program when sharing is turned on, if the sources have changed since; that takes about 10 s the first time, and then only what changed is compiled again. The result and what was compiled are in the cache directory. That's another process of the repository's LuaJIT (`lua/annotated_lua/page_companion.lua`, started as in `lua/worker_process.lua`), which runs `lua/annotated_lua/page.lua`; it needs no shell and nothing from PATH. `lua/annotated_lua/page.lua` runs the same for other pages.
- `lua/pdog/web_page.lua` serves the page and says what a device can reach.
- `lua/browser_client/program.lua` is the page's program, started by `page/pdog/start.js`: it opens what the address says with `resource_window.lua`, as `program.lua` does on the desktop, and keeps what belongs to the UI in `sessionStorage`.
- `lua/browser_client/presentation.lua` shows the windows, with `window_layout.lua` (their places), `bar.lua` (the bar at the top of each) and `palette.lua`. The first line has the path, messages, ☰ with all actions, and ×; the second has buttons for the most used ones. Buttons that don't fit are left out from the end, never cut off, as ☰ has them all. "Hide action buttons" hides the second line's actions; ☰ stays, since a touch screen has no other way to them.
- Where the desktop uses image types or bytes, a file in `page/` with the same path replaces the one in `lua/`, such as `pdog/text_files`, `unicode/encodings` and `ui/text_field`; or `lua/in_page` has its own, which the page's program hands to the views, such as `browser_client/opening_images.lua` for `pdog/opening_images.lua`. The views themselves are the same.
- `lua/browser_client/canvas_document.lua` has the `<canvas>` of a document that the program draws itself, such as a model, and tells it what the pointer, the wheel and two fingers do.
- `lua/browser_client/sheets.lua` turns looks into style sheets in the page, so the settings and the size of things apply there, too.

### Where the two implementations meet

Not at `lua/window`: that interface passes drawings and raw input. A page made of drawings would lose what the browser provides: text input and spelling, selection, find in page, zoom and screen readers.

The interface is one level higher, `windows:open(options)` of `lua/ui/window.lua`, which takes a description (`ui.page_description`), a size, a shape, drag and drop, and callbacks. `ui.window` implements it on `lua/window`; the page implements it with elements.

`resource_window.lua` is shared: what a window shows, what can be done with it, and which controls there are. How they are shown and reached is up to an `pdog.presentation`: `desktop_presentation.lua` draws the handle, the name and the marking menu and handles raw input. `lua/browser_client/presentation.lua` creates elements: a bar at the top of each window with the path, messages, the menu and Close, because a finger can't point at something without pressing it. Dragging the bar moves the window, and a double click on it maximizes it.

### Windows in a page

- **`lua/window/window_stack.lua`** (no DOM and no drawing): which windows there are, their position and size, stacking order and which is active. It's a module of its own because a compositor needs the same logic.
- **Layout depends on the space.** If two windows don't fit beside each other, the active one fills the page, which the browser scrolls as usual. The others are hidden but stay loaded (at most 8), so the browser's back button returns to them at once. Otherwise they overlap freely.
- **`lua/browser_client/dom_renderer.lua` shows a page in any element.** `prefix` begins the IDs of each window, `lua/browser_client/viewport.lua` says what is scrolled (the document or the window), and `styles.css(page, pictures, within)` limits a style sheet to one window with CSS nesting.
  Width conditions of looks still refer to the browser's window, not to the window in the page (`@container`); no view of the app uses them yet.
  An `iframe` per window would have needed none of this, but menus would be cut off at the window's edge, and every window would load the program again.
- **Transparency:** what is behind a window shows through it, as opaque as the settings say. Effects on it (`backdrop-filter`) only apply if `backdrop_effects` is set: without these it's up to the desktop, which a page doesn't know. A window with opacity 0 has no border and no shadow either. Clicking through the transparent parts of a picture isn't there yet.

### Appearance settings

The page begins with the `appearance` of the computer's settings. What is changed in the page (`lua/browser_client/browser_appearance.lua`) lies over it and never changes that file: a phone may need something else, and a device that can only read can have its own appearance. It's kept in the browser's `localStorage`: the dark or light theme and the settings of everything and of types for all shares, those of single things by share. That includes how folders are sorted, filtered and laid out. "Reset the appearance in this browser" in the command palette removes it all.

### HTML

"one thing i wanted was high quality html/js output". For everything the page shows:

- The element that exists for something, not a `div` with a role: a window is an `article` with a heading; the names in a folder are links, so "Open in new tab" and "Copy link" work; an image is an `img` with alt text. Other elements only where the layout needs them.
- Every thing has an address of its own, which those links use. Opening it shows that thing.
- A `heading` has a `heading_level` from 1 to 6. Without one it is an `h1`.
- Without CSS, and in reader mode, the page is readable and in a sensible order: the elements of windows are in the order in which they were opened, and stacking is only `z-index`.
- The browser's find, zoom, selection and printing keep working.


### Changing files

`pdog/undoable_actions.lua` does and undoes things in the page as on the desktop. What differs is behind its interface `Files`: `local_file_operations.lua` works on the disk, `remote_file_operations.lua` asks the computer (`pdog/remote_files.lua`), so that copying a folder doesn't send its content to the browser and back. `pdog/clipboard_actions.lua` is shared, too.

- **Saving** fails if the file has changed since it was read. The page then offers to overwrite it or to load it, as the desktop does. A request that is sent again after a broken connection isn't carried out twice.
- **Unsaved text** is kept in the browser's `localStorage` until it's saved, and is there again when the file is opened. If the browser refuses to keep it, the page says so.
- **"Show changes"** lists what is different from the saved file beside the text, or below it in a narrow window, also while typing (`page/differences.js`, by lines). A button at each change goes to its place in the text. On the desktop the changes are shown in the text itself, which a `textarea` can't do.
- **Drawing** uses the desktop's tools (`lua/drawings/drawing_tools.lua`). `page/drawings/drawing_pixels.js` replaces `lua/drawings/drawing_pixels.lua`, and `page/drawings/over.js` makes elements of an SVG over the picture from what the tools draw. Mouse, pen and finger draw while a tool is in use, and two fingers still zoom. When it's saved, the page sends the shapes and the computer draws them into the picture (`pdog/image_editing.lua`), with its own font: a text can be slightly wider or narrower than it was in the browser. "Pick from screen" isn't offered.
- **Cropping** looks the same as on the desktop. The page only sends the area; the computer cuts the picture (`pdog/remote_image_edits.lua`, `pdog/image_editing.lua`), so it keeps its bit depth, color profile and format. The computer keeps the result until the page has said where it goes: into a new file, or in place of the original, which goes to the trash. Undoing "Save" reads the original from there. Results that no longer fit into the memory (256 MB per device) are made again. Neither happens if the file has been changed since.
- **Text encodings** are the same as on the desktop. The browser decodes them (`page/unicode/encodings.js`): the tables come from its `TextDecoder`, and are used the other way round for saving. The page guesses an encoding with the desktop's lists (`unicode/encoding_lists.lua`).
- **Uploading:** files and folders can be dropped, pasted or chosen with "Upload files…". Above 1 MB they are sent in pieces of 4 MB. Escape stops it. Dropped files never replace the page.
- **Clipboard:** browsers don't pass on our own type everywhere, so the page also remembers what was copied in it. Files copied in other programs can be pasted if the browser hands them over.

### Syntax highlighting

The computer runs tree-sitter (`pdog/coloring_texts.lua`) and answers with ranges and names; the page chooses the colors (`page/colored.js`) and applies them with the CSS Custom Highlight API, so the text stays one plain text without a `span` for each word. That API doesn't reach into a `textarea`. There, a `pre` with the same text lies over the field, hidden from screen readers and find in page, and the field's own text is transparent; the caret, selection and undo remain the browser's.

- After each pause in typing the whole text is sent, so texts longer than 262,144 characters stay plain.
- Browsers without that API show plain text. With forced colors the text also stays plain.
- The page knows the languages that come with the program (`writing/languages.lua`). There is no way to add others yet, on the desktop either; once there is, the page needs their names and endings from the computer.

### Errors, suggestions and explanations

For data files (JSON, YAML, TOML and so on), the page shows the same help as a window (`page/helped.js`). The computer finds it (`pdog/text_helping.lua`, `pdog/helping_texts.lua`) and gets the file name and the whole text with each request, so texts longer than 262,144 characters get no help.

- **Schemas:** the text comes from the device, so it decides neither what is read on the computer nor what is downloaded. Only schemas from the shipped list and schemas that were already downloaded are used, never local files or the user's own choices (`pdog/device_helpers.lua`).
- **Limits:** 1 MB per text, 4 requests at once, 10 s each.
- **Markdown** in explanations is read on the computer and sent as paragraphs and runs of text. The page only creates elements with text from it. Links have no address and images are their alternative text.
- **Drawing:** underlines are in a transparent copy of the text over the field, because Firefox can't underline with the Custom Highlight API. Accepting a suggestion uses `execCommand("insertText")`, so the browser can undo it.
- On touch, tapping an underlined place shows its message and fixes.

### Input depends on the device, not on the page

- Opening an item is a binding (`open` in `default_configuration.lua`): a double click with a mouse, a tap with a finger, on the desktop as well.
- Controls are at least 44 px high if the primary pointer is a finger (a condition of looks, `(pointer: coarse)` in CSS).
- Text opens in view mode, so a tap doesn't open an on-screen keyboard.
- The browser keeps Ctrl+W, Ctrl+N and Ctrl+T, so the page has other keys for these actions. In fullscreen, and if the page is installed as an app, some browsers pass them on.

### What a page can reach

What is shared is a thing: a file, a folder, or the whole app, which can open any path. The page gets that thing and whatever can be reached from it (`web.resource_server`). There's no separate list of allowed folders.

"View" or "View and change" is chosen for each link; "View" is preselected. What a device gets is stored with it (`gives` in `web/device_registry.lua`, in `devices.json`), and the list of devices shows it. To change it, disconnect the device and make a new link.

- **View:** the server offers only the functions that read (`web.resource_server` without `change_key`), so it doesn't depend on hidden buttons.
- **View and change:** saving, creating files and folders, renaming, moving, copying and moving to the trash, only within what is shared (`pdog/shared_folder.lua`). Not possible: deleting permanently, creating links, making files executable, changing the app's settings. For a single file, only saving.
- **The trash:** a page doesn't get the trash of the computer, only what was removed from that device (`removed`), so that it can undo that.
- **Symbolic links** that lead out of the shared folder can't be followed, neither for reading nor for changing.
- **Whoever can change scripts or settings files can run programs on the computer.** The window says so, and warns more clearly if the home folder is shared.

"Share with a device…" in the menu of a file or folder opens `pdog/sharing_window.lua`, with a link, a QR code and the connected devices. A single file is shared as a folder in which only that file can be seen (`folders/single_entry_folder.lua`). A device keeps its access until it's disconnected, also if sharing is turned off and on again.

### How it's reached

Off until the user turns it on. `pdog/sharing.lua` has its configuration under `sharing` in the [settings](settings.md). The window offers "Only this computer" and "Devices in the same network"; everything else is in the file:

```toml
[sharing]
enabled = true
listen_addresses = ["localhost", "/run/user/1000/pdog.sock"]
port = 8427
public_addresses = ["https://machine.example.ts.net", "https://example.org/files/"]
allow_changes_without_encryption = false
keep_previous_versions = true
```


- **`listen_addresses`:** `localhost`, an address of the computer, `0.0.0.0` (all IPv4 addresses), `::` (all addresses), or the path of a Unix socket. If one of them doesn't work, the others still do, and the window shows the reason. Everyone who can enter the directory of a socket can connect to it, as with localhost; they still need a link. On Windows only `localhost` works so far.
- While sharing is on, the program keeps running without windows. "Quit" ends it, and at the next start sharing is on again. The window says so.
- **`public_addresses`:** how it's reached through a proxy or a name. The first is used for links, and the window lets one choose another. These decide which `Host` and `Origin` are accepted. The proxy in front (tailscale serve, Caddy, nginx, SSH) may remove the path prefix or keep it. If it listens on more than localhost, IP addresses are accepted as well: no other website can have one as its name, so DNS rebinding doesn't work with them.
- **`allow_changes_without_encryption`:** whether devices can change files over a connection that isn't encrypted. Otherwise they can only view there, because others in the network could take over their access. The window explains this, marks which addresses are encrypted, and can turn it on. Connections from this computer don't need it.
- **`keep_previous_versions`:** when a device saves over a file, the previous version goes to the trash, once per series of saves. The trash is temporary: these versions belong in the store with its history (store.md), but the app has no history of files there yet and no way to restore from it. `keep` in `pdog/shared_folder.lua` is the only place that has to change.
- **Under a prefix,** the cookie, `/enter` and `/enter.js` are below it, too.
- **Without HTTPS** browsers disable the clipboard, installing the page and service workers, and others in the network can read along. The window says so.

### Loading

- The page's program has a hash in its address and is cached permanently. Files and image tiles have the time of their last change in the address and are cached permanently, too (`results.Lasting`).
- Answers of `results.Content` are sent as bytes, without JSON. In the page they become a text. For large contents that aren't texts, such as a model's geometry, `buffers()` of `lua/browser_client/resource_requests.lua` gives a `Side` that keeps the browser's `ArrayBuffer` instead.
- Pictures that a browser can show and that are no larger than their tiles would be, films and PDF files don't pass through the page's program: an element gets the address of the file's content (`lua/browser_client/file_urls.lua`), and the browser loads, keeps and decodes it. The address has the file's version, so a changed file has another one. Large pictures come in tiles (`lua/browser_client/remote_images.lua`).
- Only JSON is compressed, not bytes. `lua/deflate.lua` makes geometry 27 to 52 % of its size, at 7 to 14 MB/s: up to 0.5 s for a piece of 4 MiB, during which the computer's app would stand still. That is faster only below about 40 to 75 Mbit/s, so it would have to be done in parts, and only for slow connections.
- Folder listings appear from the cache immediately and are then checked; if nothing changed, the answer is an empty 304.
- Opening the page without a connection comes later, with a service worker. Until then nothing may prevent it: no addresses that work only once, and no data that only exists in the first HTML.

### Limits

Nothing can be shown outside the page, and files can only be dragged from it to other programs in browsers based on Chromium.

### Order

1. **Views:** `folder`, `picture` and `text` in the page, without window controls, one filling the page. Input types as above. Done.
2. **`resource_window.lua`:** separate what it does from how it's drawn. The desktop looks and behaves as before. Done.
3. **Windows in a page:** `window_stack.lua`, several windows in `dom_renderer.lua`, and the controls around a window. Done.
4. **Sharing and reaching:** the dialog in the app, what each device gets, listening addresses, Unix sockets and prefixes. Done.
5. **Changing:** editing, files, pasting, dragging, uploading, syntax highlighting. Done, except for what is listed at the beginning.


