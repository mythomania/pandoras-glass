# The program

The desktop app in `lua/pdog/`, started with `bin/pdog`. What is settled is in settled.md; the rest here was concluded by an LLM. Pictures, texts, folders, tables and structured data (such as JSON) are shown. *The log isn't built.*

**Each window shows one thing** and nothing else. The search window opens with a shortcut and closes again. It also opens at the start if there are no windows to restore.

## Things and addresses

Windows use the same representation as web pages (interfaces.md): a thing is its address (`at`), the functions that can be called on it (`can`) and its fields. `lua/web/resource_server.lua` resolves an address and calls functions, and the windows only have access through `lua/pdog/resource_client.lua`. So they could show things of another computer in the same way.

- **A window only stores addresses,** not the objects. This is also how things are found again after a restart.
- **An address without a hash refers to whatever is there now;** with a hash, to exactly the version that was displayed. Windows are saved without it, but actions use it, so a file that has changed since isn't deleted.
- **A list item without a `Key`** can't be found again after a restart, and the window says so.
- **The descriptions of functions** (parameters, results, marks) are in generated `_types.lua` files, separate from the `_codec.lua` files, because a page doesn't need them.

`lua/computer/platform_interface.lua` declares `Computer`: everything that the program can use of the computer it runs on, by name. `lua/linux/system.lua` and `lua/windows/system.lua` each make one, and the checker proves there that nothing is missing. `lua/pdog/start.lua` isn't checked for types, because it takes `arg`, `io`, `os` and `dofile` from LuaJIT, so it does nothing but hand them on. With `start=MODULE` it starts that module instead of the app, from where it is: the checker (types.md), the language server and ssh's question (`startup/ssh_askpass.lua`) start so. Without, `startup/single_instance.lua` reads the arguments and passes them on to the program if it runs already. Else `startup/main.lua` puts the program together: it's the only one that is given the whole `Computer`, and it and the other parts in `lua/pdog/starting/` are the only ones that select implementations. LuaJIT allows 200 local variables in a function, and `main.lua` is one function: what belongs to one subject goes into a module in `starting/`, which gets what it uses as a table and returns what others need. There is one each for the Ways (`ways`), what checks texts (`checkers`), running a file (`running`), 3D models (`models`), fonts, the clipboard history (`clipboard`), schemas and web access (`schemas`), notebooks, indexes, sources of the search window (`search_sources`), sharing and the page (`sharing`), archives, files made for other programs (`given_files`), checking names in the settings (`checking_names`), and keys from other programs (`anywhere`). What is available from the start is its table `begins`. It has one entry, `pdog.resource_opener`, with a function `open_folder` that takes a path. So the user only gets folders that they named.

## Showing things

**A Way** (`pdog/viewer.lua`) shows one kind of thing. `startup/viewers.lua` has the list, and the first one that supports a thing is used. A Way provides its own actions (`actions`), editing tools (`tools`) and the things it contains (`things`). It doesn't define shortcuts, gestures, menus or anything around the thing. Things without a Way are shown by name.

**One thing, several ways to see it:** a tree, a table, a board, an image or a formatted document that is also text. Every way offers all others in the same window, by the actions `as_…`, whose labels name what comes: "Show as text", "Show as tree", "Show as table", "Show formatted". They share Ctrl+T, and `slot_group = "view"` in `pdog/default_configuration.lua`, so they take turns in one slot of the marking menu; the button beside the window has the same place in each way. `viewers/text_alternative.lua` adds the text to any Way. The window stays, and what isn't saved too, except where only one way can have changes (images, boards).

**Everything opens for reading,** and editing is begun: with "Edit" (Ctrl+E), or a double click in a text (the pointer input `text:double`). "Done editing" (Ctrl+E, Escape) ends it and discards nothing. Editing is a tool of the View (`tools`), for a text as for a table or an image.

- **A text that is read** (`is_editable` of `ui.text_field` is false) has no caret and no marked brackets. Selecting, copying, searching, folding and explanations work; arrows and Page Up and Down scroll, Home and End go to the ends. Letters are free for key bindings. A letter, Enter, Backspace or Delete that nothing is bound to says how to edit; Delete never deletes the file from there.
- **Opens in edit mode,** as it exists to be typed into: a new text file, a draft, and what another app asks to have written.
- **Escape** closes a search bar or the completion list first (`yields_escape`).
- **It's kept with the window** (`editing`), so after "Quit" and a new start it's as it was. `edit_on_open = true` in the appearance settings, for everything or by type, opens files ready to edit.
- **In the web page,** the text field of the browser is `readonly` until then.
**Formats that a name doesn't tell** are in one list, `pdog/content_detection.lua`: an id and a check on the first 4,096 bytes of the file, which the Ways ask ("picture", "film", "png", "character_card", "sillytavern_chat"). Another format is one more entry.

- **What is inside a file beyond its beginning** is said by its read properties, the ones that the index and the folder columns have (`files.file_search`'s ReadProperties), as a text property `contains`: a character card in a PNG's text chunk by the metadata reader, which reads the chunk table and not the pixels; a card or a chat in a `.json`, `.jsonl` or `.ndjson` file by one read of its first 4 KB (`recognized.found_by`). So such files are also found by `contains` in the search.
- **Several views of one thing in one window** (`pdog/viewers/alternative_views.lua`): a Way is wrapped with its other views, each with the action that shows it and a check whether the thing can be shown so (a text, a card, a chat). Each view stays open once shown; which one is shown is kept with the window, and so is that the person went back from a view that the settings open first. `text_alternative.lua` is the same with the text alone, for the page.
- **Still by name:** data files (`data/languages.lua`), documents (`pdog/formatted_document_types.lua`), boards and archives.

**Documents open formatted** (`pdog/viewers/document.lua`): Markdown, HTML, Org, EPUB, Word (docx) and OpenDocument (odt), by their names (`pdog/formatted_document_types.lua`) and read by `lua/documents`. In a window, `lua/pages` draws it (`pdog/drawn_document.lua`); in a web page the computer sends HTML made from the same tree (`pdog/rendering_texts.lua`) and the browser lays it out (`page/pdog/drawing_documents.js`).

- **"Edit"** (Ctrl+E) shows the text at the place that was read, ready to type, and "Done editing" goes back to the formatted document. "Show as text" and "Show formatted" (Ctrl+T) only switch. Both show the same open text, so undo, saving and what isn't saved are those of the text. `markdown` under `default_view` in the settings is `formatted` (default) or `text`, and what was chosen for a file stays with its window. Files over 1 MB open as text and offer to format them.
- **Only what is text has "Edit"**, so EPUB, Word and OpenDocument files don't. HTML looks like the other documents and not as its own style sheets have it; forms and what scripts add aren't there. Org hides what isn't text: TODO, priorities, tags, dates and drawers, which "Edit" shows. A document in another format of `lua/documents` (such as rtf) needs an installed program, and opens as before.
- **OpenDocument** (`documents/odt.lua`): text with its looks, headings, lists, tables, notes, comments, tracked changes, links to headings and bookmarks, formulas and pictures. Text in frames comes after the paragraph that has the frame. Headers, footers and drawings aren't shown, and files with a password say so.
- **EPUB:** all chapters are one page. Links to another chapter, or a place in it, go there. In a web page the computer reads the file, and only what is shown is sent.
- **Previews** in tiles show the beginning formatted (`pdog/document_previews.lua`), without pictures. Of text only the first 4 KB are read for it, of EPUB, Word and OpenDocument files all. For a web page, the computer reads the beginning (`read_beginning` of `pdog/rendered_texts.lua`) and the browser lays it out.
- **Links** (`pdog/link_targets.lua`): to a heading, to a file seen from this one (an address that begins with `/` begins at the root of the file system, in a web page at the shared folder), or on the web, which opens in the browser. Other schemes do nothing.
- **Pictures** are files that the text names, read when they come into view. A picture on the web is only loaded if a rule allows it (web_access.md), as its server learns when the file is opened and from which network address. Otherwise a link stands there, which offers to load it once, or always
  for the file, the folder, the host or everything.
- **Code** has the editor's colors if its language is given and known, up to 256 KB each.
- **HTML in Markdown** is read by `lua/documents/html.lua`: paragraphs, headings, lists, tables, pictures, links, emphasis, `<kbd>` and `<details>` become what they are, though `<details>` is always unfolded. Left out: comments, sound, video, frames and scripts, `style` except `white-space: pre-wrap` of paragraphs and headings, `class`, and the attributes for size and alignment, such as `align="center"`, except `width` and `height` of pictures. In place of a picture that is missing, its `alt` text is shown.

**Krita and OpenRaster files** show as images (docs/media.md, "Files with a flattened image inside"). "Show as archive" shows what's inside one as a folder, in the same window (the Way `contents` in `pdog/startup/viewers.lua`, which is the archive Way asked for by an action).

**Character cards** (`pdog/viewers/character_card.lua`, `lua/character_cards`): "Show as card" (Ctrl+T) shows the card in a PNG (text chunk `ccv3` or `chara`) or a JSON file as a document, in the same window: the name, then each long text folded under a line such as "Description · 3,000 words". "Show as image" or "Show as tree" goes back. The action is only there for a file with a card. With `character_card = "card"` under `default_view`, such files open as the card. Not in the web page.

- **The card becomes Markdown** (`character_cards/markdown_from_card.lua`), which the Way for documents shows, in the format `chat_markdown` (`lua/documents/chat_markdown.lua`): a line break is one, quoted speech has a color, `<details>` folds, and `{{char}}` and `{{user}}` show the values that the front matter names, underlined with dots. Copying gives the placeholder, and "Show as text" shows the Markdown as written.
- **In the metadata window** (Ctrl+I) a card's texts of more than a line are folded rows that say their length ("Description", "4,431 words"); the arrow, Enter, Right and Left unfold one, and its cell then holds the same document as the card's view. The Way for metadata says which texts those are (`render` of `way.Around`), and the Way for data draws them (`pdog/viewers/data.lua`), so other derived data can do the same. A cell's document is at most 320 pixels high and scrolls by itself beyond that. What is unfolded is kept with the window.

**Running a file.** "Run…" (`pdog/viewers/script.lua`, started by `pdog/startup/script_runner.lua`) is a Way that only its action opens, in a window of its own. It starts the program that the file's first line names (`writing/shebang.lua`, found through `commands/installed_programs.lua`), or the file itself if it can be executed, in the file's folder, in a terminal of this process (`terminals/local_terminals.lua` over `linux/terminal_programs.lua`) that `terminals/terminal_element.lua` shows. It asks before the first run of each version of a file, runs what is on disk and saves unsaved changes only if the person agrees to that in the question. Closing the window ends the program.

**SillyTavern chats** (`pdog/viewers/chat.lua`, `lua/chat_logs/sillytavern.lua`): "Show as chat" (Ctrl+T) shows a `.jsonl` chat as a document, in the same window as its tree, table and text views: for each message who speaks and when, then the message, read like a card's texts. Of a message with swipes the chosen one is shown, and the others are folded after it. With `sillytavern_chat = "chat"` under `default_view`, such files open as the chat.

- **Recognized by content** (`pdog/content_detection.lua`): the first lines are JSON objects, the first with `chat_metadata` or with `user_name` and `character_name`, the next with `name`, `mes` and a boolean `is_user`. At most three lines of the first 4 KB are parsed. Anything else stays JSON Lines.
- **In pieces.** A piece is 100 messages, or fewer if they have 256 KiB; the row above the document says which ("Messages 101–200 of 700,000") and has First, Earlier, Later and Last. The file is never read whole: it's walked once, 1 MiB at a time, to learn where the pieces begin, and a piece is read from its place. A 216 MB chat of 700,000 messages took the app from 69 MB to 96 MB, 150 MB at most while it was walked. A message of more than 16 MiB isn't shown.
- **Not there:** search across pieces (Ctrl+F finds in the piece that is shown), going to a message by number, reasoning and other fields of `extra`, group chats' avatars, and the page.

**Problems in a text file** are marked by LanguageAssistants (`writing/language_assistant.lua`, documents.md), which `pdog/startup/text_checkers.lua` gives the text view. Not in the web page yet.

- **The first line of a script** (`writing/shebang.lua`), without starting anything: a warning on `#!/bin/bash` if that path isn't there or can't be executed, and on the name after `/usr/bin/env` (also after `-S`, options and `NAME=value`) if no folder of the app's `PATH` has it; the hover names the first six folders and how many there are. `env NAME ARGUMENT` without `-S` looks for one program of that whole name, and the fix inserts `-S`. A hint on `#!` if the file itself isn't executable. It looks when the file opens, when the first line is another one, and when the file changes on disk, which includes a save and a `chmod` by another program.
- **Installed checkers** (`writing/external_checker.lua`): a Checker says how one program is called and what its output means, and is one file in `lua/writing/checkers/` plus one line of `text_checking.checkers` in the settings, by language. ShellCheck is the first (`--format=json1`; its fixes are offered as fixes). A checker that isn't on `PATH` is skipped without a message; the settings' descriptions say which exist. It runs when the file opens, 250 ms after the last edit and when the file changes on disk (a save), on the text as it is in the window, which it gets on standard input, in the file's folder. A run is ended when the text changes again or the window closes, after `max_check_seconds` (10), or when it has written more than `max_output_mebibytes` (16).
- **Servers for code** (`pdog/startup/code_help.lua`), such as clangd: documents.md, "Help while writing".
- **What a checker is handed.** It's the person's own program, and the text can be anybody's; some checkers run code from settings files beside the text (ESLint, luacheck). So with `confine_checkers` (on by default) it runs in bubblewrap: it reads the system's programs and libraries and one folder, the nearest from the file's upwards that has one of its settings files (`.shellcheckrc`), or else the file's (the search stops below the home folder), and the person's own settings for it that its entry names (`~/.shellcheckrc`, `shellcheckrc` and `shellcheck` in the XDG config folder); it writes only to a `/tmp` of its own and has no network. Of the environment it gets `HOME`, `XDG_CONFIG_HOME`, `PATH`, `LANG` and `LC_ALL`. Without bubblewrap installed it doesn't run. With the setting off it runs as the person, with everything they may do. Not handed when confined: a checker installed in the home folder.

**Model weights and programs** (GGUF, safetensors, ELF, PE) open as what their headers say, in the tree of image metadata (`pdog/viewers/file_header.lua`, metadata.md).

**PDF files** (`pdog/viewers/pdf.lua` in windows). PDFium reads them, in a locked process that gets nothing but the open file and a few fonts (`lua/pdf/sandboxed_pdf_reader.lua`), so a file that is made to break it can't reach anything else. If it crashes, the process is started again without that page.

- **The library** isn't in the repository. When a PDF is first opened, the window asks to download it (8 MB, github.com/bblanchon/pdfium-binaries, a third party's builds). `lua/pdf/libraries.lua` has the checksum of the download, `lua/bind/libraries.lua` that of what is kept, in `libraries` of the program's data. About half of the file is for debuggers and is left out. "Licenses" shows where it's from.
- **Another reader** can take its place: `lua/pdf/pdf.lua` has the interface (Reader and Document) that the view uses.
- **Pages** are drawn as they're seen, in tiles of 1024 pixels at exactly the size on the screen, so they're sharp at any zoom. Until a tile is there, the page is white. Without a zoom of its own, each page is as wide as the window.
- **Text** can be selected, copied and searched; words that are divided at the end of a line are whole then. Search reads the text of all pages, about 1 ms each. Scans have no text.
- **Going somewhere:** links, the outline (in the search window, as headings of other documents) "Go to page…" (Ctrl+L in a PDF) and "Go to location…" (Ctrl+L in a folder: its path in the search window, where a typed or pasted path is completed and Enter goes there).
- **From place to place in one window** (`pdog/navigation.lua`, `pdog/navigation_history.lua`). A place is what is shown as one (`is_place` of the view, which the Way for folders sets): a folder, a link to a folder, an archive that opens as its contents (ZIP, tar, jar, apk), and any file while its window shows it as an archive ("Show as archive", or "Open as…" with that view). No list of file endings decides it. Opening a place from a window that shows a place shows it in the same window. So do "Go to location…" and, asked from such a window, what the search finds (one that has a window already is gone to instead). Whether a file is a place is only known once a Way has made its view, so it's opened once and then shown either there or in a window of its own. Files open in windows of their own, and so do places opened from anything else, such as the shelf.
  - "Back" (Alt+Left, the mouse's back button), "Forward" (Alt+Right, forward button), "Go to parent folder" (Alt+Up, Backspace). From the top of an archive the parent is the archive, and from there its folder.
  - Back and Forward bring back each visit's selection and scroll position. After going to the parent, the folder that one came from is selected.
  - "Open in new window" (Ctrl+Enter, Shift+Enter, middle click) opens a folder beside this window.
  - Steps asked for while a folder is still loading are done one after the other.
  - The history is a `Visits`, which knows nothing of windows: a window's `Own` has one, and hands it on to what is shown there next. It's part of the window's state, so that it's there after a restart and in a reopened window. At most 50 folders in each direction. Leaving a folder isn't closing a window, so "Reopen closed window" doesn't list it.
  - Below, `replace` (`ui/window.lua`, `WindowContentHandle`) puts another content into a native window: position, size, session and focus stay, everything else is made anew.
  - What is particular to paths on a disk, in archives and on other machines (which addresses can be places, and the folder above one) is in `pdog/disk_navigation.lua`, so that the page uses `navigation.lua` as well.
  - **In a web page** (`browser_client/navigation.lua`) it is the same, with a window's element replaced on the desk (`Window.replace` in `browser_client/presentation.lua`, `desk.show`): Back, Forward, "Go to parent folder", "Open in new window" (Shift+Enter, Shift+double click), and what the search finds from a folder's window. A click on a folder in the path at the top of a folder's window goes there in that window. A place may have several windows there; a file still has one. The page shows no archive as its contents yet, so only folders are places there.
    - Each step into a folder is a step of the browser's history, so the browser's Back and Forward (and the mouse's side buttons, which are the browser's there) do what the window's do when they lead where the window's Back or Forward leads; otherwise they show the window of that address, or open one. The window's own Back and Forward add no step to the browser's history. Alt+Left in a window with nowhere to go back to is the browser's Back.
    - After a reload each window has its Back and Forward again (`sessionStorage`). Of a folder that was left, only its view, selection and scroll position are kept.
  - Windows doesn't report the mouse's side buttons yet.
- **From a thing to its neighbors** (`pdog/neighbor_navigation.lua`). "Next item" and "Previous item" (Alt+Page Down, Alt+Page Up; Right and Left where what is shown has no use for them, as an image) show the neighbor in the same window, each as itself, and Back returns.
  - **Whatever opens a thing hands the stepping along,** a table of functions: `step(from, by, told)`, and, each only if the place can, `position`, `count`, `go`, `glance`, `follow` and `out`. A folder is handed none, as it is a place itself. The window keeps what it was handed (`Own.steps`) and knows nothing else of the place: no address is looked at, and a window that was handed none has no such actions. It doesn't change the place's selection.
  - **A folder's view** (`things.steps` of `way.View`) hands `pdog/folder_neighbors.lua` with the order and the filter that it shows then, so "only images" is the folder's filter and stepping skips nothing by kind. It lists the folder anew at each step, so it goes on after the folder's window is closed. What is in an archive is listed the same way. Sorting or filtering by what is inside files isn't read for it: such files come last, or not at all.
  - **The search window** hands what it listed, in that order (`stepping.fixed`); a file that is gone is passed over. If the search was still going on when something was picked, the count is "at least". A path that was typed there, "Go to location…" and the command line hand the folder that the path names, sorted and filtered as the settings have that folder.
  - **Beside the window** there is a row with the two actions, where the thing is ("14 of 230", "14 of at least 230", "230 items") and, if the place can go to a position and its count doesn't grow, a slider through the place (`stepping.toolbar`). While it's dragged, the name under it is shown; the item opens when the drag ends, as one visit.
  - **Kept:** the window's state has what `out()` wrote (`steps`), and so has each visit of its history; a folder's is its address, sort and filter. The results of a search aren't kept: after a restart such a window has no next item.
  - **The window's size:** what takes another's place in a window with one tab gets its own size, as in a window of its own (`ui/window.lua`, `replace`), except a folder that is gone to from a folder. A visit keeps the size that the window had, and Back and Forward bring it back.
  - Not there: the page, the shelf and the clipboard history as places, a small picture while the slider is dragged, and the audio player's next and previous, which stay the folder view's own (`pdog/inline_playback.lua`): they play in the folder's window, in its order, and pass over what isn't audio.
- **The file** is read as PDFium asks for it, not all at once: 5000 pages (23 MB) open in about 16 ms.
- **In a web page** the browser's own viewer shows the file (`page/pdog/framed_pdf.js`), so nothing has to be downloaded on the computer. The viewer gets the file's address and asks for the parts it needs, if the browser does that. When a file opens, the app keeps the keyboard. After a click into the viewer, all keys go to it, and the app's shortcuts don't work (Firefox and Chrome) until a click outside of it, or Shift+Tab until its toolbar is behind. A page can't change that. In a browser without a viewer, such as Chrome on Android, the window says so and has a "Download" button.
- **Not there yet:** forms, comments, signatures, printing, changes. Fonts that aren't in the file are replaced: by the app's font for Chinese, Japanese and Korean text, and otherwise by PDFium's own, which have no Arabic, Hebrew or Thai, among others. Windows has the code, but it wasn't tried there.
- **Chinese, Japanese and Korean text whose font isn't in the file** is drawn with the font that the app takes for such text itself (`lua/pdf/fonts.lua`). The locked process gets the paths of at most four font files and opens them before it's locked. So the lock then also allows reading these files, and still no other: no system call was added, and it can't open anything. HarfBuzz makes a font of the regular weight out of a variable one there, as PDFium would take its thinnest. That takes about a second per language, only when a page needs it, and 200 MB while it's made. On Windows the process can only read fonts that Windows lets every such container read, not one that only the user installed.

**All actions have the same form,** `{ id, needs, run }`, based on ~/git/interact (`lua/actions/`). The actions of a thing come from the functions of its interface, and their parameters are what the action needs (`pdog/undoable_actions.lua`). If something is missing, it's requested in a way that fits how the action was started: after a gesture, by clicking a folder; from the command palette, with a picker; for an area, on the picture itself.

These present the actions, and can be replaced without changing things, Ways or actions:

- **Marking menu** (`ui/marking_menu.lua`): right-click opens it around the pointer; holding the button and moving runs an action directly. The positions adapt slowly to use, and dragging an entry changes them (`actions/menu_slot_assignment.lua`).
- **Command palette** (`ui/palette.lua`, `pdog/command_palette.lua`), which is also the search window.
- **Controls next to the thing** (`ui/adjacent_controls.lua`): the name and handles. They appear on hover, can be outside of the window, and stay while the pointer moves to them (WCAG 1.4.13). While the pointer is in a row of them, and for 400 ms after, no control of that row changes its place or width: one that goes away leaves its room empty, one whose content changes keeps its width and is cut off (the last of a row is free), and a new one waits unless it comes after the others. While a panel opened from a control is open, as the filter's, the row follows what is typed. No two on a side cover each other: one that has no room after the one before it, as the screen ends there, begins a new line beyond those before it (below them at the bottom of the window, above them at its top), and if there is no room either, on their other side. Whether it has room is what the compositor answers when the popup is opened, so it's opened, and opened again in the new line, before it's drawn; what follows it waits for that. One that was drawn doesn't change its line while the pointer is in its row. The rows that stand beyond another row, as the name below the player's and the neighbors' bars, or the controls above the tab strip, stand beyond all of that row, keep their place while one of it is drawn anew, and go to its other side, over the content, where the screen ends. Not covered: a window that reaches off the screen, where the handle at its right can lie on the row above it, and controls with a box of their own inside the window. The name is for renaming, and dragging it copies or moves the file. Dragging the handle moves the window. **On Sway**, which draws popups above all windows, they are part of a floating window instead, so that the controls of a window behind another are behind it too (`controls_beside_windows` under `desktop`; screens.md, "Part of the window"). A tiled window keeps popups there, which lie over a floating window on it.
- **Layout around the thing** (`pdog/window_layout.lua`): a function that receives the page and the actions. Currently it adds nothing. A toolbar, menu bar or tabs would be another function there, selected by `shipped.around`.

**Defaults are data in `pdog/default_configuration.lua`:** labels, shortcuts, menu positions and the look. Every text a person sees (labels, notices, errors, prompts, tooltips, setting descriptions) is worded to [texts.md](texts.md). A text's own actions are in `ui/text_commands.lua`. The user's changes are in `settings.toml` (`key_bindings`, `pointer_bindings`) and override them.

**Two files are compared** with “Compare”, which is offered when two are selected that can be texts by their names. The newer one opens as text in a window of its own, named “b.txt compared with a.txt”, with the lines that only the older one has above its own. It's an ordinary window of that file: it can be edited, shares its text with others, and comes back after a restart. If the older file changes on the disk, so does the comparison.

**An action gets another shortcut where it's listed** (`pdog/key_setting.lua`): in the search window, the shortcut of the selected action is a button, "Add shortcut" if it has none, and Ctrl+Shift+K does the same. The next key becomes the action's only shortcut. Backspace removes it, Delete restores the default one, Escape cancels. A key that others have is only taken from them when it's pressed a second time. A key that types or edits, such as J or Delete, never applies while a text is typed.

Differences from ~/git/interact: actions report their end by a callback, since there are no promises here, and pending work is an object with `cancel` (`actions/cancelable_operations.lua`). The menu only appears after a third of a second, or on a click. Bindings have no releases, holds, sequences or gamepads. Search results aren't ranked by use, only actions are.

### A thing inside another window

`pdog/embedded_viewer.lua` shows a thing by its Way in a part of another window: with its own page, state, focus and actions, but without a window. Its toolbar, buttons and messages are around its part. The part is a *guest* of the window's UI ([ui.md](ui.md)).

**The side preview** (Alt+P, `pdog/side_preview.lua`) shows the selected file beside a folder that way. It's off by default, and whether it's shown and how wide it is are kept as settings of that folder (`lists.folder.side_preview`, `side_preview_width_pixels`). It follows the selection after 120 ms, so that moving through many files opens only the last one. **Several selected:** two to four are shown side by side, each as one is; more as a grid of their small pictures, all of them and not only the rows in view. Below either is how many they are and what the folder's columns say of them together (`arranging.summed`): how many of each kind, sizes and lengths added up, with "at least" where a folder isn't measured or a file isn't read, dates and other numbers as a range, and a text that all share once. Nothing is read for it that the list hasn't read; "Read all" reads the selected files that weren't. Then the actions that the menu has for the selection, as buttons (`presentation.Beside.actions`, from `thing_window`'s `actions_for`). In the squares layout and in search results it only says how many are selected. Films don't start by themselves in it. What is typed in it is kept like in a window. It doesn't exist in the web page yet. In a web page (`browser_client/side_preview.lua`) it's docked in the right part of the folder's window (`desk.dock`), which grows by its width where there's room. It's read-only there (`Place.is_read_only`), as a file has one window in a page, which alone keeps what is typed. Where only one window is shown at a time, such as on a phone, it's hidden.

### Common actions

| Action | Shortcut | |
|---|---|---|
| Search files and actions… | Ctrl+K, Ctrl+Space | searches all folders that were opened by name, and indexed folders also by content. For the others, "Search file contents for …" at the end of the list reads all files |
| Edit, Done editing | Ctrl+E; Escape ends it | a double click in a text begins it there |
| Save, Save as… | Ctrl+S, Ctrl+Shift+S | After "Save as…", the window shows the new file |
| Show changes, Hide changes | Ctrl+Shift+D | shows in the text itself how it differs from the saved file |
| Show changes since last commit | | the same for the last commit of the Git repository. Lines that differ are also marked beside the text (documents.md) |
| Show as text, tree, table, graph, board or image, Show formatted | Ctrl+T: the next of them | in the order of `M.offers` in `default_configuration.lua`, then from the beginning; for data files, CSV, boards, SVG, documents, character cards, chats and layered images |
| pan | Space+drag | whatever is larger than its window: images, boards, models, folders, texts (“pan view” in `pointer_bindings`). `pan_by` in `ui/control.lua` for what isn't a scrolled view |
| Zoom in, Zoom out, Reset zoom | Ctrl++, Ctrl+-, Ctrl+0, Ctrl+wheel | for everything with a Way. The window grows with a picture until it fills the screen |
| Next picture mode, or a mode by name | S | how a picture fills its window, see below |
| Rename, Move to trash | F2, Delete | |
| Delete permanently | Shift+Delete | Always asks first. A held key asks once, and Cancel has the focus. Not in the marking menu or the buttons; last in the search. |
| Magnifier | | a lens over the program's windows (`lua/lens/`). On desktops that don't report window positions, it stays within one window |

### Signs

An action that everybody knows by a sign names it (`sign` beside its label in `shipped.people`; the shapes are in `ui/icons.lua`, drawn by the app itself, one set for windows and the page). In a row of controls such an action shows only its sign, and the pointer over it shows its name and shortcut; in the marking menu the sign stands before the name. Everything else stays a word: a sign that needs its name to be understood isn't one. A view that words an action itself (`label(id)`) gets the word, as the sign is that of the usual name. Destructive actions keep the danger color.

`button_content` in `appearance` says what a control with a sign shows: `icon`, `label` or `icon_and_label`.

Where one of a few choices is picked and each has a sign, the chooser shows them side by side as joined segments with the current one marked (`is_segmented` on a group of `ui/chooser.lua`; a folder's layouts), and a last segment opens the rest of its panel. With more than five choices, one without a sign, too little room or words asked for, it's the menu button.

**No popup is larger than the screen or reaches off it.** Everything beside or over a window is a `ui/attached_popup.lua`: it lays its content out in at most the width of `window:get_available_popup_size()`, cuts off what is still larger, and is always moved onto the screen. For a window on one monitor, the compositor does that. If the window lies on several, its bars go across the border as it does, and what opens from them stays on one monitor ([screens.md](screens.md), "Across several monitors"). A chooser's panel is at most 720 logical pixels wide and half of `get_available_size()` high (`PANEL_WIDE`, `PANEL_HIGH` in `pdog/desktop_presentation.lua`): groups that don't fit side by side continue below, and the rest scrolls, with the wheel, the thumb at its edge, or the focus. It opens at its top.

By their signs: Close, Back, Forward, Up to parent, Search, New folder, Move to trash, Copy, Cut, Paste, Download, Upload, Undo, Redo, Reload, Save, Zoom in, Zoom out, Stop, the menu of all actions, and the player's and the image tools' buttons. With sign and word, as what is set is part of the control: Sort, Filter, Speed, Stroke width, Sound track, Subtitles. Left as words on purpose: Edit (a pencil is the pen tool), Rename, New tab (a bare plus says "add" of anything), Maximize (a square is Stop), Reset zoom and fit, Side preview, Delete permanently (the trash is "Move to trash"), Find in a list (a second magnifier beside Search), and all that has no common sign.

### Picking colors

`lua/pdog/eyedropper.lua` is used by "Pick a color from the screen" (which copies it), the color menus of the drawing tools and the colors in the appearance settings.

- **Our own windows give their own color,** with its alpha, before anything is mixed. It's read by drawing the window's display list again around the point, from front to back, until something isn't fully transparent. The magnified view shows the screen instead, as that is what one aims at.
- **Below them, only the mixed color is known,** and the view says so. It comes from a picture of each screen (`lua/wayland/screen_pictures.lua`, `zwlr_screencopy_manager_v1`: Hyprland, sway and others with wlroots' protocols), which stands still while picking.
- **Without window positions or a pinned surface,** as on GNOME, the view stays within our windows. A click on something fully transparent there lets the desktop pick (`org.freedesktop.portal.Screenshot`, `PickColor`: GNOME, KDE, Hyprland). Where that is missing as well, a notice says that the screen can't be read. Not built: `ext-image-copy-capture` (COSMIC) and Windows.
- **`color_notation`** in the settings is how a color is written: `hex` (with alpha, the default), `hex_opaque`, `rgb` or `hsl`.

### Links

A link opens what it leads to, with that path, so saving never replaces a link by a file. The folder's own functions never follow links (`lua/folders/folder.lua`); only the program does, for what the user opens and for previews.
- **Selecting with a frame.** A drag from the space between the items of a list draws a frame, which selects what it touches; with Ctrl or Shift, what is selected already stays selected. Beyond the edge the list scrolls. It is the binding of `select area` ("content:drag"), as on boards and images. The frame begins only where no item is: a drag on an item carries it. In the list layout a row reaches across the window, so there the frame also begins in a row, left or right of what it shows: a drag that starts at the height of the row but beside its picture, name and other texts draws a frame, and one that starts on them carries the item. A finger scrolls instead, and the page doesn't have it.

## Appearance

The look is data (`pdog/appearance.lua`): `shipped.look`, overridden by `appearance` in the user's [settings](settings.md). Everything that draws reads it while drawing, so all windows update immediately, also when another program changes the file.

```toml
[appearance]
color_scheme = "dark"

[appearance.default]
corner_radius_scale = 0
opacity = { window = 0.6 }
colors = { accent = "#c04a00" }

[appearance.by_type.picture]
transparent_picture_background = "checkerboard"
```

`pdog/settings_schema.lua` has all settings. With `color_scheme = "system"`, which is the default, the theme follows the desktop (org.freedesktop.portal.Settings). Actions such as "Make window more transparent", "Use dark theme" and "Settings…" change it too, with undo.

- **Fonts** can be chosen for text and for code, with an own fallback order: see [fonts.md](fonts.md).
- **The file is created with the first change** and written after a pause. Only changed values are edited, so the rest of the file is preserved.
- **Opacity applies to the background,** never to letters and pictures, and can be 0. The user's value is never corrected. It can differ for windows, search and menus.
- **Letters get an outline** in the opposite color if the contrast could be too low over black or white (`minimum_text_contrast`, calculated as in WCAG 2, in `pdog/theme.lua`). `text_outline_scale` sets its strength; 0 turns it off.
- **Empty areas of any window can pass clicks and drops through** (`click_through_empty_space`: for all windows, a type or one file; or "Click through empty areas"). It's on for pictures, films and 3D models, and off for the rest, as a click on empty space ends the selection in a folder. A window with a background, or with nothing in it, takes the pointer everywhere. Not in the web page. `way.taken` decides it.
- **Transparent parts of a picture** pass clicks and drops to the window below, if the picture has no background (`image/opaque_region.lua`; a few pixels around opaque parts count too). While the controls are visible, the window's edges can be grabbed. While cropping, the whole picture reacts. Folders and texts always react everywhere.
- **How a picture fills a space of another shape** has one set of modes everywhere (`ui/object_fit.lua`), in windows and in the page: `fit` (all of it is visible), `cover` (no empty space, the rest is cut off), `stretch`, `center` (original size), `tile`, `mirrored_tile` (every second one is mirrored, so the edges fit), `nine_patch` (corners stay as they are, edges and middle are stretched) and `tiled_nine_patch` (they are repeated).
  - *In a picture's window:* `picture.scaling_mode`, for all pictures or a single one. S goes to the next mode. The usual one is `fit`, in which the window has the shape of the picture and grows with it; in the others it can have any size. Zooming works in all but `stretch`: it scales the tiles and the edges of a nine-patch. Cropping and drawing always show the picture itself. Transparent parts pass clicks through in every mode.
  - *Behind a transparent picture:* `transparent_picture_background = "picture"` and the table `background_picture` with its `path`, `scaling_mode` (usually `cover`) and `scale`, or "Show picture on another picture…". `scale` is for the modes with an original size. Films and 3D models have no picture behind them. An animated background stands still in windows. If its file can't be read, a message beside the window says so, as for other values of the settings that can't be used.
  - *Nine-patches:* `nine_patch_edges_pixels = [top, right, bottom, left]`, next to `scaling_mode`. Without it, the marks of an Android `.9.png` count (`image/nine_patch.lua`), whose outermost pixels aren't shown then; without marks, the edges are a third of the shorter side. Several stretched parts count as one, from the first to the last.
  - Tiled, stretched and cut into nine, a picture is held in memory as a whole, with at most 2^24 pixels; a larger one is made smaller for that, unless something was drawn on it or it is a `.9.png` (`image/background_pixels.lua`). A device that opens the page gets the background pictures of the settings, but not their paths.
- **Rounded corners** (`corner_radius_scale`) are only drawn if the desktop leaves decorations to the program and the window isn't tiled. Pictures with transparent pixels keep their own shape.
- **Keyboard focus and selection are separate:** the focus ring only appears after a key was used, as with `:focus-visible`. The result of an action is selected and scrolled into view.

## Files and changes

**A file in several windows.** Opening a file that has a window brings that window to the front. "Open in new window" (Ctrl+Enter or Shift+Enter in a folder) shows it once more.

- **Texts** (also Markdown and structured data): all windows show the same text, with one undo history, one encoding and one saved state (`File` in `pdog/open_text.lua`). Selection, folding and comparison belong to each window. In memory, `text/edit.lua` has twins of a text, and `ui/text_field.lua` a field for each.
- **Tables and pictures:** each window has its own unsaved changes. When one is saved, the others read the file again. Changed cells stay; a crop is dropped, because it was of another picture.
- **Closing** one of several windows keeps its unsaved changes beside those of the others (`left` in `pdog/edited_texts.lua`). Opening the file again gives them back, the latest first.
- **In a web page** a file has one window, since a page's fields (`page/ui/text_field.js`) can't have twins.

**Files are only written by "Save".** Closing a window and "Quit" don't ask. Unsaved changes are kept, restored when the thing is opened again, indicated below its name, and can be discarded with "Discard changes". State without unsaved changes is deleted after 60 days.
If another program has changed the file, it isn't overwritten: the window offers "Overwrite with my version" and "Load the version on disk". The old content of a picture goes to the trash first.

**State** is in `$XDG_STATE_HOME/pdog/`:

- `open.json` has the open windows, with selection, scroll position, size, position and undo steps; what was open before; and how often actions were used. What the user chooses is in the settings instead. It contains no passwords. It's written one second after a change, and immediately after an action. If it can't be read, it's left alone and `open.new.json` is used.
- Typed text has one file per text (`journal.lua`, `edited_texts.lua`): the original content, then one line per step. A long content comes as it is, after a line that says how many bytes it has, and so does a long text that a step removed or put in: the program reads it from there when it's undone, instead of keeping it in memory. Each new start of the file copies them over before the old file is deleted. A step is written when the next one begins or after a one-second pause. If the program is killed, the last word can be missing; after a power failure, also what the disk hadn't stored yet, because the program doesn't wait for the disk.

**When its folders can't be written to,** the program starts all the same (`files/app_folders.lua`, `linux/app_folders.lua`). The start chooses a place for each folder and hands its path to whatever keeps something there:

- The place is the folder itself, or a stand-in for it on a file system in memory: in `$XDG_RUNTIME_DIR`, or else in `/dev/shm/pdog-UID`. SQLite, drafts and sockets need real paths, so what is in memory is files too, and nothing that writes has a case of its own for it.
- A stand-in begins with what can be read in the folder, except for the cache. That for the state or the data stays when the program ends, however it ends: the next start that can't write to the folder goes on with it. The file system in memory keeps it until the computer restarts, and `$XDG_RUNTIME_DIR` can be emptied when the user logs out.
- **The next start that can write to the folder takes over what is only in the stand-in** (`pdog/startup/fallback_folder_migration.lua`, `files/fallback_folders.lua`), before it opens anything there. The stand-in goes, in one step, once all of it is in the folder, on the disk. If that fails, as on a full disk, the program goes on in the stand-in. An attempt that was cut off at any point is made good by the next one.
- **If somebody else changed the folder meanwhile,** which the stand-in knows by how each file was when it was filled:
  - The session, typed text and drafts are joined (`pdog/joined_sessions.lua`). Of a text with two versions of unsaved changes, the one from memory becomes a draft, with its undo steps, and so does a draft of which there are two.
  - The store of the clipboard history, the shelf, properties and saved searches can't be joined, as joining two histories of a store isn't built ([store](store.md)). The one in the folder stays in use. The other one is put beside it, whole, as `stores/pdog.apart`, but the program shows it only as a file with tables. Other files that both changed are kept the same way.
  - The person is told of each of these once.
- In the data folder nothing is replaced or removed: a file whose name is taken gets a number. So what was deleted in the stand-in is there again.
- Instances with different `state=` share the stand-ins for the data and the cache. Each holds a lock (`flock`) on those that it uses, and only who has one alone may take it over or remove it. That for the cache is removed when the last one quits.
- "Your changes will be lost when you restart." is shown beside each thing and in the search window while the state or the data is in a stand-in, while one of these or the settings folder is itself in memory (tmpfs, ramfs), and while something in the state folder couldn't be saved. A cache loses nothing. In the last case nothing stands in, as only the start chooses a place: what couldn't be saved is gone when the program ends.
- Settings need no stand-in: what can't be written to `settings.toml` is kept with the state.
- The program is known by the path of the folder, not of the stand-in, so a second start finds the one that runs. Each start looks for itself whether the folder can be written to, and that can have changed since: the one that runs also takes what was handed over at the other places, and `do` also looks there for who answers.
- Not built for Windows.

**Updating while it runs.** `bin/pdog` runs from a copy of its files in `$XDG_CACHE_HOME/pdog/program`, so that modules, libraries and helpers loaded later are of the same version. The copy is named by the names, sizes and times of the files; it's made when there is none (about 95 MB, shared with the original on Btrfs and XFS), and the ones that nothing runs from are deleted then. When a window gets the focus, at most once a minute, the program looks whether the original has changed (`pdog/versions.lua`). Then "Restart to update" is the first button of each window and is in the search: it quits and starts the new version, with all windows as they were. A program in the Nix store runs from there, as it never changes. On Windows there's no copy yet.

**The program was called `everything`,** and so were its folders in `$XDG_CONFIG_HOME`, `$XDG_DATA_HOME`, `$XDG_CACHE_HOME` and `$XDG_STATE_HOME`. As long as there is one of these, `bin/pdog` starts `pdog/startup/folder_migration.lua` before it creates anything:

- Each folder gets its new name by one rename, and only where nothing has that name. If one can't be renamed, those that were go back, and the person is told. Where both exist, the new one is used and the person is told; for the cache, nothing is said.
- Nothing moves while a program that uses these folders runs, or while part of the state or the data is only in memory. Whatever hasn't moved is used under its earlier name (`files/former_app_name.lua`), so a start then reaches an earlier version that runs, and the next start tries again.
- After it, the start changes the paths of these folders in the session, in the table of kept things and in `settings.toml` (`pdog/startup/fallback_folder_migration.lua`, `pdog/startup/settings_path_migration.lua`), and the name of the store. The setting `code_help.pdog_lua` gets its new name in the file at any start that finds the earlier one.

- What else was stored under the earlier name is still read: links on boards (`everything:`), the formats of copies in the clipboard history, the mark of converted pictures, the current bookmark of jj repositories, the app's own sound connections, and the keys of devices that a page is shared with.
- `bin/everything` starts `bin/pdog`, for "Restart to update" in a version from before and for shortcuts that people have made.
- Not built for Windows, for which nothing has been published ([windows](windows.md)).

**Moving and copying** uses the clipboard or dragging (`pdog/item_transfer.lua`). Within the program, things are passed as themselves; to other programs, as files. "Cut" and "Paste" move, "Copy" and "Paste" copy, dragging moves. Content pasted without a target folder is saved in `$XDG_DATA_HOME/pdog/things` and opened in a window. Files from other programs are copied. The [shelf](shelf.md) keeps things between two drags.

**Keys while dragging** (`drops` in `pdog/default_configuration.lua`, `pdog/drop_actions.lua`) are those of Windows' Explorer: Ctrl copies, Shift moves, Alt or Ctrl+Shift creates a symbolic link to the path. The window under the pointer says what the drop does ("Move to “Pictures”"), and changes it with the keys. Where there's no folder, a drop only opens things, whatever is held. Limits of Wayland:
- The keys come from the window under the pointer. Hyprland reports them during a drag; sway doesn't, so there the ones held at the start of the drag count.
- Other programs are offered copying only, or also moving if Shift is held when the drag starts, as a drag can't change what it offers and file managers move whenever they may. Wayland has no action for links, so there are none in other programs. We never delete anything because another program said it moved it.
- Files from another program are moved with Shift if that program allows it, by us; it's told "copied", so that it doesn't delete anything itself. Texts and pictures without a file are always copied.

- Nothing is overwritten. If a name is taken, a number is added. The system call guarantees this, even if another program creates the file at the same moment.
- **Moving to another file system** copies everything, checks that nothing was changed meanwhile, and only then removes the originals (`files/disk_worker_tasks.lua`). If it fails or is stopped before that, the copy is removed. It isn't built for Windows.
- While a folder keeps changing, it's listed again more seldom the longer that takes (`pdog/rate_limiter.lua`).
- **A folder window keeps a name and about 100 bytes of status per file** (`pdog/folder_snapshot.lua`). The rest is made for the rows that are drawn. With 30,000 files, that's 13 MB more than an empty folder.
- **From 200 selected files on, a few stand for all of them** (`pdog/large_selection.lua`): one of each kind decides which actions are offered. An action that needs every thing gets them made first, in slices of 8 ms, and is offered anew for all of them, so a wrong guess can't change anything. Selecting 30,000 files takes 0.14 s. Copying or cutting them claims the clipboard at once; the list for it is made in the background, about 0.2 ms per file.
- **A folder's tile has a count and the first 12 names,** and isn't watched. It's made again when its folder's date has changed, which the window looks at when it gets the keyboard. In a web page, it needs "Reload".
- **From 200 items on, moving goes in batches of 500** (`move_all` in `folders/disk_folder.lua`), several thousand per second. The disk process checks each file, renames it, and syncs both folders once per batch. If the first one can't be moved that way, such as to another disk, they are moved one by one, which is much slower. Undoing and redoing use the same batches. Escape stops them too, after the current batch or item; undo or redo again does the rest. Fewer items, copying and the trash go one by one.
- Read-only files aren't replaced.
- Deleted files go to the system's trash (`files/trash.lua`). "Trash" shows it as a place, with "Put back" and "Empty trash…" (lists.md, "As built: the trash").
- "Delete permanently" (`permanent_deletion.lua`) counts what goes before it can be confirmed, deletes only the items that were counted (it stops at one that is another by then), and also removes unsaved changes, undo steps and index entries of it. Links are deleted themselves, except in a window that was opened through one: there the original is deleted, and the question says so. Folders that contain another file system are refused.
- **Copied content stays available after its window closes,** because the window's Wayland connection stays open until something else is copied. It's lost when the program ends. clipboard.md is the design for keeping it.

**Pasting into a folder** adds one file for what is on the clipboard, as one step to undo: files under their own names, a picture as "Picture <date> <time>.png", a text as .txt, a web address by itself as a link file (.url, `files/link_files.lua`). HTML is pasted as its plain text; if the other program offers none, as .html. The web page can do the same, except that HTML without plain text isn't pasted.

**The name of one new item is offered to be changed:** the field for it is shown, but the folder keeps the keyboard. A key that types a character begins the name, and Left, Right, Home and End go into the field if the folder has no use for them, as Left and Right in a list. Any other key and a press elsewhere do what they always do, and end the offer. The keys are those of "begin rename" in `key_bindings`; with an empty list, nothing is offered.

**Dropping from other programs** (`data_transfer/received_data.lua`, `pdog/clipboard_actions.lua`). Of several types, the file's own bytes come before converted ones, and a picture before its address. The page and the address are kept as properties (`xdg.origin.url`, `pdog/download_origin.lua`).
- Dropped on a folder it's saved there, on a folder's item in that folder. On a window that has no use for it, it opens as its own window.
- Firefox 160 only gives pictures that it encoded again (PNG or JPEG, so a GIF is a still), whatever types it offers. "Download original" (`net/downloading.lua`, up to 256 MB) fetches the address; nothing is fetched without that. Chromium gives the original bytes.
- A link becomes a `.url` file with a view of its own (`viewers/link.lua`): open, copy the address, download.
- **While something is held over a folder,** it's shown faded in its place there (`pdog/drop_preview.lua`): one file of this computer, or a picture of up to `max_drag_preview_megabytes` (16 MB; 0: never). It's read once the pointer has been over the window for 0.2 s, reading stops when it leaves, and nothing is written. Once shown, it keeps its space, and what moved under the pointer because of it isn't taken as the target until the pointer moves by 8 pixels.
- **Empty space of the desktop:** "Accept drops on the desktop" puts a transparent surface below all windows (`pdog/drop_surface.lua`). It's off at first, as Wayland has one input region for the pointer and for drags: the wallpaper and a shell's own background get no clicks while it's on.
- **Dragged out of a window of ours and let go on empty space, on Hyprland:** each item opens in a window of its own with its middle at the pointer (`tabbing.let_go`, which puts it where a dragged-out tab goes). Hyprland tells no "leave" when what is dragged goes where no surface is, and tells the drop to the surface that it left last, so at each drop its socket is asked where the pointer is (`wayland/window.lua`, `selections:check_drops`): if that isn't on the surface, the drop is told as a "leave", and a drag of ours ends with `ended(false, true)`. On other desktops such a drag ends like a canceled one, and nothing opens.
- **A shell can pass on what was dropped on it:** `bin/pdog drop=-` reads `{ "screen": name, "x": , "y": , "data": { type: base64 } }` from its input (`pdog/external_drop.lua`); `drop=FILE` reads it from a file. All types that were offered can be included. If the program isn't running, it's started and the command still ends at once. For quickshell, with `QtQuick`, `Quickshell`, `Quickshell.Io` and `Quickshell.Wayland`:

```qml
PanelWindow { // one per screen, such as an existing background window
	id: background
	WlrLayershell.layer: WlrLayer.Background
	DropArea {
		anchors.fill: parent
		onDropped: drop => {
			const data = {}
			for (const type of drop.formats)
				if (/^(image|text)\/|^application\/(octet-stream|x-moz-file-promise-)/.test(type))
					data[type] = String(Qt.btoa(drop.getDataAsArrayBuffer(type)))
			handOver.drop = JSON.stringify({ screen: background.screen.name, x: drop.x, y: drop.y, data: data })
			handOver.running = true
			drop.accept(Qt.CopyAction)
		}
	}
	Process {
		id: handOver
		property string drop
		command: ["/path/to/bin/pdog", "drop=-"]
		stdinEnabled: true
		onStarted: { write(drop); stdinEnabled = false }
		onExited: stdinEnabled = true
	}
}
```

**Undo** is separate for each window, continues after a restart, and says what was undone. If a step can't be undone, the window says why, and "Skip step" removes it. A text's own undo comes first.

Undo and redo of files only act on the item that the step put there (`find_again` in `undoable_actions.lua`), and otherwise change nothing and say why. In an ordinary folder, a file that replaced the step's file under its name counts as that file, since many programs save so. A step can't tell that from an existing file that somebody moved to that name, so it acts on that one, too. A folder or link has to be the same one, and so does everything in the trash, where names are given again.

**"History"** lists the steps of all open windows, and "Show history" those of one thing; a row goes back or forward to its step ([history.md](history.md)).
### Folders in a repository

A folder that is in a Git repository says so. Nothing is committed, staged or fetched for it, and the index isn't written.

- **A sign before a name,** in tiles and in the list: `!` conflicted, `●` changed, `+` new, `–` ignored, in the colors of the marks beside changed lines of a text. A folder is changed if anything below it is changed or new, and conflicted if anything below it is. What is as in the last commit has no sign.
- **"Repository status" is a column** ("Show or hide repository status"), an order ("Sort by repository status": conflicted, changed, new, ignored, then the rest) and a group of the filter, each choice with its count. They are offered where the folder is in a repository.
- **The branch stands beside the folder's name,** with how far it is from the branch it follows: "main · 1 ahead, 2 behind origin/main". That is as of the last fetch; the app never fetches. Without a branch: "No branch, at 1a2b3c4".
- **Behind an interface** (`repositories.folder_state`): `read(path, heard)` tells where the folder stands, then the status of the things directly in it, as they come. `pdog/startup/repositories.lua` has the list of implementations; `repositories.git_folder_state` is the only one so far, as git is the only version control system installed here. The view (`pdog.repository_signs`, used by `viewers/folder.lua`) knows nothing of Git.
- **Git is run shut in** (bwrap: it reads the repository and the person's settings for git, writes nowhere, has no network), because a repository's own settings can name programs that `git status` starts, and a repository can come from anybody. Without bwrap, git isn't run and folders have no signs.
- **Cost.** Nothing is asked before the folder's list is shown. Then the folders above it are looked at for `.git`; outside of a repository that is all. In one, `git status` runs for that folder alone: it reads the index, which is as long as the repository has files, and looks at the files below the folder only. The branch comes from `HEAD` at once, and ahead and behind from a run of its own, so neither waits for the status. It's read again when the folder is listed again, and what was shown stays until the new reading is complete.
- **Not there:** a status in the search window (Ctrl+K), in a web page, for folders on servers and inside archives; other version control systems; a commit or a switch of branch that changes no file of the folder shows when the folder is next listed (Reload does it).

### Folders on servers

"Connect to server…" in the search window takes an address: `sftp://[user@]host[:port][/path]`, `[user@]host:path` as `scp` writes it, or a host alone for the folder that the login leads to. An address with `sftp://` or `user@host:path` also works in the search window itself. The folder opens like any other, at the address `open/open_place={"address":…}/list/NAME…`, so a restart opens it again, saying "Not connected" until "Reconnect": only "Connect to server…", a saved server and "Reconnect" log in.

The connection is the installed `ssh` program (`ssh -s … sftp`), one per server and user, so keys, the agent, `~/.ssh/config` and `known_hosts` are ssh's own, and a host name from the config is an address. Forwarding is off. What ssh asks (an unknown host key with its fingerprint, a password, a key's passphrase) comes through `bin/pdog-askpass` to a question window; nothing that is typed there is kept. `lua/folders/remote_folders.lua` keeps the logins, `lua/pdog/startup/remote.lua` starts them.

A server that stops answering is noticed within about a minute. Its windows say so, and nothing is asked of it again until "Reconnect", so that a window that reloads doesn't ask for a password by itself. "Disconnect from server" ends a login.

Servers have no trash: "Move to trash" says so, and "Delete permanently…" asks and deletes. Copying and moving between a server and this computer, or between two servers, goes through this computer in pieces (`lua/pdog/remote_file_transfer.lua`), tells its progress and can be stopped; a folder is called `NAME.part` until it's complete. Within one server, the server moves.

"Add to saved servers" keeps a folder's name and address in the settings (`saved_servers`), and the search window offers it by name.

## Windows and starting

**Maximizing.** "Maximize or restore" (Alt+F10) fills the screen with a window. The size and position it had before are what is kept for the next start. Hyprland tells every window that it is maximized, so whether it really is comes from its answer about the window's position there. In the page and in a side preview the action isn't offered.

There is one process. "Quit" ends it, and the next start restores the windows, with the last used one in front. Starting it again opens the search window (`only_one`), so a system shortcut can be assigned to that.

**Each process names itself** on Linux (`prctl`, `PR_SET_NAME`; `pdog/startup/process_names.lua` has the names): the main one is `pdog`, a helper `pdog-` and up to four letters for what it does, such as `pdog-disk` or `pdog-pdf`, as the kernel keeps 15 bytes. Otherwise `ps` and the list of running programs would show all of them as `ld-musl-x86_64.`, the loader that `bin/luajit` starts LuaJIT through. In that list, a name that a process gave itself wins over what its arguments say (`processes/process_rows.lua`).
**A closed window can be reopened** with "Reopen closed window" (Ctrl+Shift+T), again and again for the ones closed before it, or from "Recently closed" in the search (`closed ` lists all). It returns with what a start restores: place, workspace, size, view, selection and undo steps. The last 25 are kept for 60 days, also across restarts (`pdog/recently_closed.lua`). Not in the list: windows that "Quit" ends, as the next start restores them; windows whose file was permanently deleted; and answered questions of other apps. Opening the file again in another way takes its window off the list. Browsers keep Ctrl+Shift+T for their own tabs, so a page has the action without a key.

**`bin/pdog PATH...`** opens files and folders in the running instance, or starts with them (`pdog/open_requests.lua`). Each start writes its request into `asked/` in the state folder before checking for a running instance, and then only notifies it. So nothing is lost if several are started at once, and other users of the computer can't make it open files, only the search window.
The desktop's token for bringing a window to the front (`XDG_ACTIVATION_TOKEN`) is passed along.

**Positions** are restored by the desktop if it supports xdg-session-management. For others, the program does it itself, including the workspace, without changing which workspace is visible:

- **Hyprland:** through its socket (`wayland/hyprland_ipc.lua`).
- **sway:** through its IPC socket (`wayland/sway.lua`).
- **KDE:** with KWin scripts, loaded over D-Bus (`linux/kwin_desktop.lua`, `wayland/desktop_script_positions.lua`).

On sway and KDE (`wayland/window_positions.lua`), a window is identified by invisible characters at the end of its title, as Wayland has no widely supported identifier.

If the monitors have changed, the window is placed inside the available area (`window/saved_position.lua`).

**Hyprland** needs further workarounds, tested with 0.57.2 and 0.49. They only affect the program's own windows, not the user's settings:

- It only starts moving a window from a press inside it. So controls outside of the window move it through the socket.
- It ignores input regions of floating windows, so the window gets the property `no_focus` while the pointer is over an empty part.
- It reports every window as maximized, which is ignored.
- It draws decorations and rounded corners itself, so windows are rectangular there. Shaped pictures have no border and keep their aspect ratio when resized with Hyprland's shortcuts.

### Tabs

A window holds one or more tabs, and a tab is what a window is otherwise: one thing with its view, its state, its undo steps and its own Back and Forward. A window with one tab looks and behaves as before.

- **Where things are:** `pdog/tabs.lua` knows which windows of things share a window, in which order, and what is kept of that. The window itself is the presentation's: `Window.add(options)` shows something else in the same window as another tab, `come()` shows a tab, `is_front()` says whether it's the one shown (`pdog/presentation.lua`). On the desktop, `ui/window.lua` keeps the contents that aren't shown (`hidden_contents`): they get no events, run no timers and draw nothing, and their controls beside the window are closed. What a thing does by itself goes on: sound plays, and a folder still hears of changes.
- **The strip** (`ui/tab_strip.lua`) is one of the controls beside the window (`tabs`), in a row of its own between the window and the controls above it; `strip_position = "above_controls"` under `tabs` in the settings puts it above those. It's there while the window has more than one tab, also without the pointer. A tab shows the name, with a dot before it for unsaved changes; the shown one and the one under the pointer have a close button, and the middle button closes too.
- **The size and the place are the window's:** with several tabs, no tab resizes the window or keeps its shape. Zoom, scroll position and selection are each tab's.
- **Opening:** a plain open (Enter, double click) of a folder, or of what is gone through like one (what opens as its contents: an archive, a link to a folder), goes in the same tab, and Back leads to where it came from; a file gets a window of its own. A file that is something itself and has files in it as well (`.kra`, `.docx`, `.xlsx`) opens as itself, so as a file; opened as an archive it is a place, and what is opened in it goes on in its tab. A file that turns out to be a place goes in the same tab only with `open_folder_in = "same_tab"`; otherwise it opens where `open_file_in` says. "Open in new tab" is Ctrl+Enter, middle click and Ctrl+double click; "Open in new window" is Shift+Enter and Shift+double click. Ctrl+click still toggles an item in the choice, and a Ctrl+double click leaves the choice as it was. Where a plain open leads is `open_folder_in` and `open_file_in` under `tabs`: `same_tab` (the default for folders), `new_tab` or `new_window` (the default for files). The gestures are pointer bindings ("mouse:ctrl+double", "mouse:shift+double") and can be changed; `ui/list.lua` calls its `on_modified_press(key, press)` for a press with Ctrl or Shift. With `open_file_in = "same_tab"`, a file that takes a folder's place keeps the folder's window size for now.
- **Dragging a tab** is a drag as of a file, with a type of its own that only this program takes: onto another tab of its strip it moves there; onto the strip or the other controls of another window, which show while a tab is over that window, it becomes a tab there; anywhere else it becomes a window, with its middle at the pointer where the desktop tells where that is (Hyprland, through `window.desktop_window_positions`' `pointer`), and where new windows go otherwise. A window with one tab has no strip: there the name below the window is dragged, which carries the file and the window as a tab with it (`tabbing.carries`), so on the strip or controls of another window the window itself goes there, and in a folder the file is copied or moved as before. A file or folder dropped on a strip or on the controls opens as a tab after the shown one. A tab that goes to another window is closed and opened there with its state, as at a start, and with `goes_on` in that state (`way.Around`'s `goes_on`), by which a view goes on with what it was doing: a film or audio file that played plays on from where it was.
- **Actions,** all in the search, with keys that can be changed: "New tab…" (Ctrl+N: the search window, and what is chosen there opens as a tab), "Next tab" and "Previous tab" (Ctrl+Tab, Ctrl+Shift+Tab, and Ctrl+Page Down, Ctrl+Page Up except in a file with several tables, where those two are "Next table" and "Previous table": their bindings come first in `pdog/default_configuration.lua`), "Go to tab 1" to "Go to tab 9" (Alt+1 to Alt+9), "Move tab to new window", "Close" (Ctrl+W: the tab, and the window with its last one), "Close window" (all its tabs).
- **Kept:** each tab is one of `windows` in `open.json`, with `tabs = { group, index, is_shown }`: which window, where in it, and whether it's the one shown. The place and session of the window are written into all its tabs, as only the shown one hears of them. A start opens the first tab of a window as a window and the others into it. "Reopen closed window" brings a closed tab back into its window if that is still open, and as a window otherwise.
- **In a web page** the same `pdog/tabs.lua` says which windows share one (`browser_client/navigation.lua`), and `browser_client/presentation.lua` has `add`, `come` and `is_front`: each tab is an `article` of its own, of which the desk shows one (`desk.show`); the others stay in the page, hidden. The strip is a line of the bar at the top of the window (`browser_client/bar.lua`), the last one, or the first with `strip_position = "above_controls"`; each tab is its name and a button that closes it. `open_folder_in` and `open_file_in` are read from the computer's settings as on the desktop.
  - "Open in new tab" is Ctrl+Enter, middle click and Ctrl+double click on an item. Ctrl+click on a name in a list, which is a link there, stays the browser's: it opens the address in a tab of the browser, which is another page.
  - Browsers keep Ctrl+N, Ctrl+Tab, Ctrl+Shift+Tab, Ctrl+Page Down and Ctrl+Page Up for their own windows and tabs and never give them to a page, so "New tab…", "Next tab" and "Previous tab" have no keys there; they are in ☰ and in the search, and Alt+1 to Alt+9 work. Ctrl+W closes the browser's tab, as before.
  - Kept in `sessionStorage` with each tab's state, so a reload brings the tabs back, in their order and with the same one shown. The page's address is that of the active window's shown tab.
  - Not there: dragging a tab (to another place in the strip, to another window, or out as a window; "Move tab to new window" does the last), dropping files on the strip, and the middle button on a tab to close it. A side preview belongs to its tab and is hidden with it.
- **A desktop's own tabs** (Hyprland's groups) are a second presentation behind the same three functions: each tab is a window of the desktop, `add` opens one and has the desktop group it with the first, `come` asks the desktop to show it, and no strip is drawn. Not built yet.

## Planned: the log, and undo everywhere

**The log is a thing** with `list_entries` and `follow_entries`. It gets what the watching wrappers report: the function, its object, its parameters and the Result. Things in an entry can be opened. Finished calls that only read are removed.

**Undo is a function that a change returns:**

    Done(T) = { discriminator = "done", value = T, take_back = Optional(Function({ Told(Nothing) }, { Running })) }

- Only the implementation knows how to undo: `rename` renames back, the store has its own undo, a mailbox moves the mail back. Without `take_back`, a change can't be undone, and the log says so.
- It fails if the object has changed since, as `replace` does. If its result has a `take_back` too, that is redo.
- Entries can be undone in any order. Ctrl+Z undoes the user's last action in the window.
- It needs one optional field in `lua/results.lua`, support in `lua/call_observer.lua`, and then each implementation as needed.
- *Rejected:* a table of opposite functions per interface. It would need knowledge that only the implementation has, and the previous content of a file would already be gone.
- **Limit:** functions don't survive a restart, so afterwards only changes in the store could be undone.

## Known limits

In the interfaces:

1. Marks identify a thing by `Kind` (`lua/resource_annotations/mark.lua`), but the program uses addresses. Marks would have to store the address instead, and `find` would be `Reached:find`.
2. A File doesn't have its name, and each of its properties needs a separate call.
3. A Folder can't be searched, only listed, so whole disks aren't searched.
4. Wrappers leave out content, so log entries for things with content in their fields, such as a Mail, could be read but not opened.
5. Converters and tables have no generated description, as they have no generated wrappers.

In `lua/ui`:

1. A page has one style sheet, one `pictures` and one `documents`. Combining parts of several Ways requires merging them under separate names.
2. Only a table that is the `main` element fills the window. Others are at most 20 lines high unless their style allows more.
3. A page in a browser only accepts pasted content in a field.

## Open questions for the user

The current behavior is given first.

1. **First start:** nothing is open. Or show the home folder?
2. **Pasted or dropped files:** copied. Or link to the original, so that edits change it? That needs permanent access to it.
3. **"Move to trash" with an open window:** the window stays, so that it can be undone there.
4. **Ctrl+Z:** the last action in this window. Or anywhere? They said "depends on intent, ideally should be obvious what is being undone".
5. **Log:** until the program ends, without content and without calls that only read.
6. **Passwords:** requested after each start. Or stored, for example in the desktop's keyring?
7. **Confirmation dialogs:** none, since everything can be undone.
8. **`lua/loose`, `bin/loose`, `examples/` and `lua/example`:** answered "yes". They are deleted, with the tests that depended on them; `lua/loose` keeps `offered_data.lua`, `suggested_file_names.lua` and `received_data.lua`, which the program uses.
