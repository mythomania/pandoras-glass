# Changing the pages of PDF files

A design, written December 30, 2026. Nothing here is built. It covers putting several files together, taking pages out, and reordering, turning and removing them. Changing what is on a page, filling in forms and signing are not part of it.

Everything was concluded by an LLM and may be wrong. The user's own words are only quoted in section 3; other quotation marks are texts of the interface, or name their source. What was tried is in sections 5 and 6, with what wasn't. What only the user can decide is in section 12, each with what would be taken meanwhile.

## 1. In short

- **The pages are a view of the file,** beside the document as it's read: "Show pages". There, a page is a thing like a file in a folder: it's selected, dragged, cut, copied and pasted the same way.
- **What is edited is a list of pages, not the file.** Each entry says which page of which file it is and how far it's turned. Nothing is written until Ctrl+S, and undo goes to an earlier list.
- **PDFium only draws the pages. A small writer of our own saves them.** PDFium's functions for moving, removing and importing pages damaged the trial files: sizes, links, tags and form fields went wrong (section 5). A prototype of a writer in Lua kept them.
- **If pages only moved or turned, the original's bytes stay** and about 1 MB is added for 5,000 pages. If pages were removed or added, a whole new file is written, so that removed pages aren't in it any more.
- **What would be lost is said before saving,** and a signature that becomes invalid is asked about.

## 2. What the person sees and does

### The pages

"Show pages" is one more view of the same thing, in the slot group "view", so Ctrl+T goes between it and "Show document". It shows the pages as tiles, each with its number, and its label if the file has labels and it differs ("iv"). Ctrl+wheel changes their size. A double-click or Enter shows the document at that page.

Selecting works as in every list: click, Ctrl+click, Shift+click, a frame, arrows, Shift+arrows, Ctrl+A.

Looking changes nothing. As everywhere, editing is begun with "Edit" (Ctrl+E). Without it, pages can still be copied out, as that leaves the file alone; keys and drops that would change it say how to edit.

### Each need, step by step

| Need | With the pointer | With the keyboard |
|---|---|---|
| **Put files together** | Select them in a folder, "Combine PDF files" in the menu. A window opens with all their pages, in the order that the folder showed, and Edit is on. Drag pages where they belong. Save asks for a place | The same action from the search window; then as below; Ctrl+S |
| **Add a file to one that is open** | Ctrl+E, then drop the file between two pages. A line shows where it goes | Copy the file (Ctrl+C), select the page before the place, Ctrl+V |
| **Take pages out** | Select them and drag them into a folder. A new file is there: "report, pages 3–5.pdf". The original stays as it is | Ctrl+C, and Ctrl+V in the folder. Or "Save pages as…", which asks for a place |
| **Reorder** | Ctrl+E, drag the selected pages. A line shows the place | Alt+Shift+Left and Right by one page, Alt+Shift+Up and Down by one row. Further away: Ctrl+X, then Ctrl+V after the selected page |
| **Turn** | Ctrl+E, "Rotate clockwise" beside the window or in the menu | R, and Shift+R for the other way |
| **Remove** | Ctrl+E, "Remove pages" | Delete |

- **Pages that were pasted, dropped or moved are selected afterwards,** so the next key goes on with them.
- **Ctrl+V puts pages after the last selected one,** or at the end if none is selected.
- **Ctrl while dragging copies the pages,** in the same window as well. A page can be in the list twice.
- **Delete never means the file while pages are shown,** as on a board.
- **All pages can't be removed.** A PDF file without pages isn't valid. "Remove pages" isn't offered while all of them are selected.
- **"Select pages…" takes "3-7, 12"** for a file of thousands of pages. It's a way to select, not a way to do each thing.

### Saving

- **Ctrl+S writes the file.** A combined one has no place yet, so it asks, as other drafts do. Until then it's kept as unsaved, also after a restart.
- **Beside the name is what saving would lose,** as soon as a change causes it: "Saving invalidates 1 signature", "Saving removes the password", "3 links lead to removed pages".
- **Only a signature and a password are asked about** when saving. The rest is said there, and once more after saving.

## 3. Why a list of pages

The user on controls from a signature: they "should internally be just another projection of the api" (backlog.md, "Controls from a signature"). So the functions come first:

| Function of an open PDF file | Parameters |
|---|---|
| `remove_pages` | pages |
| `turn_pages` | pages, one of 90°, 180°, 270° |
| `move_pages` | pages, a gap |
| `insert_pages` | pages of any PDF file, a gap |
| `extract_pages` | pages → a new file |

Later ones take pages as well: converting them to images (converting.md), printing, copying their text. The view knows none of these functions. It knows what a kind of parameter looks like:

| A parameter that is | Is given by |
|---|---|
| a list of pages | what is selected in the view of pages. If nothing is selected, the action says "Select pages" and runs when they're confirmed |
| a gap between pages | where something is dropped, or the end of the selection when it's pasted |
| pages of any PDF file | what is dropped or pasted: pages, or a file, which stands for all its pages |
| one of a few values | a menu, or a key for each value |

So a new function that takes pages appears there without a change to the view. `actions/action.lua` already has the parts: a `Param` says what kind of value it `wants`, and an `Ask` gets it from the person. What is new is two kinds of values, "pages" and "page gap", and the Ask for them. Making a control for *every* parameter of *every* function is the larger idea in the backlog and isn't designed here.

**Not a sidebar with pages and a separate dialog for merging:** that would be two ways to do the same thing.

## 4. The parts

```
 pages view (list_view) ──> arrangement (values) ──> page_writer (interface)
        │                        │                          │
        │                        └─> arranged_document      ├─ appended: the bytes stay
        └─> pdf.pdf Document: draws pages                   └─ assembled: a whole new file
```

### `pdf/arrangement.lua`: values and pure functions

```
PageOrigin       = { origin_address = String, origin_version = String, origin_size_bytes = Number }
ArrangedPage     = { arranged_key = String, origin_key = String, page_number = Number, turned_degrees = Number }
PageArrangement  = { page_origins = Map(String, PageOrigin), arranged_pages = List(ArrangedPage) }
SpanReplacement  = { first_position = Number, pages_before = List(ArrangedPage), pages_after = List(ArrangedPage) }
ArrangementStep  = { step_text = String, span_replacements = List(SpanReplacement) }
```

- `arranged_key` stays the same wherever a page goes, so that the selection and the scroll position follow it. A page that is there twice has two.
- `page_number` counts from 1 in its origin, as in `pdf.pdf`. `turned_degrees` is added to what the file says.
- Each function gives a step, and `apply_step` and `reverse_step` give the next arrangement. A step contains the pages that it changed, so its size doesn't depend on the length of the document.

### `pdf/page_writer.lua`: the interface for saving

```
PageWriter  = { plan_writing = Function({ PageArrangement, Map(String, OpenedOrigin), Told(WritingPlan) }, { Running }) }
WritingPlan = { keeps_original_bytes = Boolean, writing_losses = List(results.Loss), next_piece = Function({}, { Optional(String), Optional(String) }) }
```

The plan is made after each change, and its losses are what the window says. `next_piece` is what `way.Around`'s `replace_parts` takes, so saving is the one that exists: in pieces, under the real name only when it's complete, and refused if the file is another by now.

Implementations:

1. **`pdf/structure.lua`** reads a file's structure: cross-reference tables and streams, object streams, the tree of pages with what they inherit.
2. **`pdf/appended.lua`**: for one origin of which every page is still there exactly once. Only the changed page entries, a new tree of pages and the catalog come after the original's bytes (ISO 32000-1, 7.5.6).
3. **`pdf/assembled.lua`**: everything else. It copies what the kept pages need, with new numbers, and builds outline, named places, form, tags, attachments, layers and page labels from those of the origins. What else is in the catalog is kept from the first origin.

A plan is a list of pieces, each either bytes or a range of an origin. The contents of pages and images are copied as ranges and never decoded.

### Where it runs

- **PDFium stays in its locked process per file** (`pdf/sandboxed_pdf_reader.lua`). It gets one more question: a plain copy of the whole file, repaired and without encryption (`FPDF_SaveAsCopy`), for files that `data_outline.lua` can't read. That function and its callback need claims in `lua/bind`.
- **The writer gets a locked process of its own,** in Lua without a C library, which may compile (`allows_jit` in `SandboxLimits`, as `lua/svg/svg_image_renderer.lua` has it). It needs all origins of one result, and `sandboxed_process/process.lua` says of `readable`: "Not a user's files: whatever takes the process over can put what is in them into its answers". Here the answer is a file made of just these files, except for pages that were removed. Whoever builds it has to settle this exception with whoever answers for that rule. The alternative is a process per origin and joining the parts outside.

### Showing it

- **The view of pages is `pdog/list_view.lua`** with a new kind of list, not a new view. The rows are `pdog/page_rows.lua`, made like `history_rows.lua`, with generated `carried` and `watched` files, so that the page in the browser has them too. Two things are missing in `list_view`: a kind whose order is its own, without sorting; and a drop between two items, with a line that shows it.
- **`pdf/arranged_document.lua`** is a `Document` of `pdf.pdf` over the origins' Documents: it maps page numbers, and turns tiles, letters and link boxes. So `pdf/view.lua`, search and "Go to page…" show the unsaved order without knowing of it.
- **Small pages** are asked for as `tile`. Only the visible ones are drawn, at 1.5 ms each for pages full of text and 8 ms for a scan (200 pixels, measured with PDFium directly).

## 5. What PDFium does to a file

Tried with PDFium 8230, the build that the app downloads (from a copy that an earlier trial had left; its fingerprint is the one in `lua/bind/libraries.lua`), called directly from Lua. The files were made for it: 3 and 4 pages with size, turn and crop box inherited from the node above the pages, a shared font, links by page and by name, an outline, a form, an attachment, labels, layers and tags.

| | PDFium, moving and removing in place | PDFium, importing into another file | Prototype of our writer |
|---|---|---|---|
| **Page boxes, turning** | **Broken.** A page moved to the front got the size and turn of its new neighbors: 380 × 280 turned became 595 × 842 upright. What a page inherits isn't copied | kept | kept |
| **Links** | follow. Links to a removed page stay and lead nowhere | those to a later page are lost, those to an earlier one kept. Named ones are lost, or **lead to a page of the other file** that has the same name | follow. Those to removed pages are left out and counted |
| **Outline** | follows. Headings of removed pages stay and lead nowhere | not copied | follows, from all files. A heading of a removed page goes, unless it has others below it |
| **Form fields** | those of removed pages stay in the form, with their values | on the page, but not in the form. Two fields of the same name | in the form. A name that is taken gets "-2", as fields with one full name have to have one value (12.7.3.2) |
| **Attachments** | kept | not copied | kept, from all files |
| **Page labels** | stay at their position | not copied | appending: stay at their position. Whole file: **not in the prototype** |
| **Tags for screen readers** | kept | **wrong:** pages of the second file got the descriptions of the first one's | follow their page, also with pages of two files mixed |
| **Layers** | kept | not looked at | a list of all; whether they still switch wasn't tried |
| **Shared fonts** | once | once per call, so three times for three calls | once |
| **Encryption** | kept, or removed on request | the result has none | appending: kept (below). Whole file: none |
| **Text of a removed page** | the page's content is gone after a whole save; its heading, field value and description are **still there** | gone | none of the four found |

Also found:

- **PDFium counts an empty signature field as a signature** (`FPDF_GetSignatureCount` gave 1 for a field that nobody has signed). Whether it has a value has to be looked at.
- **PDFium's own way of only adding** wrote every object that it had read, changed or not, fonts included. After turning one page of the 4-page file it added 9 objects, and 34 if the pages had been shown before.
- **Labels belong to positions,** not to pages (12.4.2). In the app they follow their page, as that is the number printed on it: the writer makes a new range wherever the sequence breaks.
- **Tags and outline keep the order of the files,** not of the pages. When pages of several files are mixed, a screen reader that follows the tags reads them file by file. The writer should sort the topmost entries by their first page; the prototype doesn't.

**On a real file:** the PDF standard itself, 756 pages, 22 MB, encrypted, with 823 headings. PDFium's plain copy of it was read by the prototype. After reversing all pages, 45 of them were drawn and compared with the original's, pixel by pixel: no difference, and all headings and 1,689 named places were there. With every other page removed, 23 were compared: no difference.

## 6. Keeping the original's bytes, and 5,000 pages

A made file of 5,000 pages and 102 MB with a link and a heading for each page. Everything was in memory; the disk isn't included.

| | Time | Result | Most memory of the process |
|---|---|---|---|
| Prototype: read the structure | 21 to 25 ms | | 200 MB, most of it the file |
| Prototype, **bytes kept**: last page to the front | 22 ms | + 0.96 MB | |
| Prototype, **bytes kept**: all reversed and turned | 22 ms | + 1.01 MB | |
| Prototype, whole file: every other page | 130 ms | 51 MB | 382 MB |
| Prototype, whole file: all pages | 231 ms | 103 MB | 561 MB |
| PDFium, bytes kept: last page to the front | 65 ms | + 0.68 MB | 409 MB |
| PDFium, bytes kept: all turned | 1.2 s | + 55 MB | 674 MB |
| PDFium, whole file: every other page removed | 1.0 s | 29 MB | 296 MB |

- **Yes, saving can keep the bytes and only add to them.** It costs about 200 bytes per page, for all pages, as the tree of pages is made anew. PDFium opened every result.
- **It works with object streams too:** 5,000 pages in compressed ones were found in 41 ms and rearranged in 46 ms.
- **PDFium's whole files are smaller** than ours because it compresses what wasn't compressed. Ours copies streams as they are.
- **Without compiled code** the times were about the same (25, 24 and 137 ms).
- **The disk still writes all of it,** since a file is replaced as a whole. So the gain isn't time: it's that nothing in the file is lost that the writer doesn't know.

So the rule is: **if all pages are still there once and nothing came from elsewhere, append. Otherwise write a whole file.** A removed page must not be left in the bytes. In the trial, all of its text was still in the file after appending.

A file that was made for viewing over the web while it loads ("linearized") loses that when something is appended (the standard, annex F). Appending is still allowed then.

## 7. What has to be said before something is lost

| What | When | How |
|---|---|---|
| **A signature** | any change of pages | asked when saving: "Saving invalidates 1 signature." with "Save as…", "Save anyway" and Cancel |
| **A password** | a whole file, until step 5 of section 11 | asked when saving: "The new file has no password." |
| Links to removed pages | removing | a line beside the name, with the count |
| Fields renamed because two files have the same | putting together | said after saving, with the count |
| A page that is there twice has its fields only once | copying in the list | a line beside the name |
| Attachments belong to the file, not to a page | taking pages out: they aren't in the new file. Removing: they stay | a line beside the name if there are any |
| The file was damaged | any save | "The file is damaged. Saving writes a repaired copy." |

**On signatures.** For a certifying signature the standard is clear: at each of its three levels, changing pages invalidates it (12.8.2.2, table 254). For other signatures, the signed bytes are still in the file after appending, so a check of these bytes alone should still succeed. No signed file was checked, and how viewers show it isn't known. The app says "invalidates" for both, as the document isn't the one that was signed. In a whole file the signed byte ranges no longer fit, so its value is removed and its picture on the page stays. (The prototype copies the value as it is, which is wrong.)

`files/file.lua` already has the place for this: `data_losses_on_change`, "what every change of the content destroys, such as a signature". Folders on the disk leave it empty today, so it has to be filled in for PDF files.

## 8. Undo, and what is kept

- **A step is one thing that was done:** "Move 3 pages", "Remove page 7", "Insert “b.pdf”", "Rotate 2 pages". It gives the view's `history` (`way.View`) with `steps()`, so it's in "History" without more work.
- **While unsaved, the window's state keeps** the origins (address, version, size), the arrangement and the steps, as other views do. Never the pages themselves, and never a password.
- **Saving is a step too.** Undoing it brings the earlier content back into the file.
  - After appending, the earlier file is the beginning of the new one. Its size is all that has to be kept, and the next save adds to those same bytes again, so saving ten times in a row doesn't add ten times.
  - After writing a whole file, the previous one goes to the trash, as with images, and undo reads it from there. If the trash was emptied, the step says why it can't be undone.
- **After a restart** all of this is meant to hold, as the steps are data and not functions.

## 9. Passwords, damaged files, changes meanwhile

**A password** is asked for as today, once per file and start, also when a protected file is dropped into another one. It's kept in memory only.

- *Moving and turning* can keep the password: page entries and the catalog were appended to an encrypted file without encrypting anything, since unchanged texts in them stay valid under the same object number. Tried with RC4, 128 bits, without object streams. With object streams, the writer has to decrypt these first. That wasn't tried, nor was AES.
- *Whole files* need encryption. The repository has MD5 and SHA-256 in Lua (`web/hash.lua`). A search found no RC4, AES or SHA-512 that Lua code can call; Mbed TLS is in the TLS library, whose `tls.h` offers only connections. Until these exist (step 5), a whole file from a protected one has no password, and that is asked about.
- *A file from several* gets no password. Which one would it be?
- *Restrictions by the author:* a file can open without a password and still say that its pages may not be changed (bit 11, "Assemble the document"). PDFium reports that and changes the pages anyway. See question 2.

**A damaged file.** Tried: with a wrong pointer to the table, and with something before its header, PDFium opened the file with all pages, and its whole save was a sound file that the prototype read. So such a file is repaired that way, never appended to, and the window says so. A file that was cut off at 60 % couldn't be opened by PDFium either; that stays the message of today.

**A file that `data_outline.lua` can't read but PDFium can** takes the same way through PDFium's plain copy.

**The file changes on the disk meanwhile.** Page numbers of the old content mean nothing in the new one, so nothing is carried over by guessing.

- *The file that is edited:* the two choices of today. "Load the version on disk" drops the arrangement, as a step that can be undone. "Overwrite with my version" is only offered while the old content can still be read: on Linux an open file keeps it if the other program replaced the file under its name, and not if it wrote into it. This wasn't tried here, and what holds on Windows isn't known.
- *Another origin, before it was saved into the new file:* its pages are marked "Missing", as gone things are elsewhere, and saving says which file it is: "Can't save: “b.pdf” has changed." The person can put its pages in again, remove them, or undo.

**XFA forms** have a description of their own beside the pages. PDFium's `FPDF_MovePages` refuses some of them ("Don't manipulate XFA-full PDFs" in its source). Taken: changing pages isn't offered if the file has XFA. No such file was tried.

## 10. In the browser

Today the browser's own viewer shows the file, and nothing of the app can reach into it. That stays for reading. "Show pages" is the app's own view:

- **The same list** (`pdog/list_view.lua` runs in the page already), with the same functions, keys and undo. Dropping a file from the device uploads it first, as in a folder.
- **The computer draws the pages,** so PDFium has to be there. If it's missing, the page offers the download as the window does. A small page is an image with an address that has the file's version, so the browser keeps it.
- **The arrangement travels, not the file.** The page sends it, the computer plans and writes, as with `pdog/remote_image_edits.lua`. For a phone with 100 MB on the computer that is some kB.
- **"Show document" with unsaved changes** shows what would be saved: the computer writes it into memory, and the browser's viewer gets that address.
- **Unsaved changes** are in the browser's `localStorage`, as texts are. A password is sent with the arrangement and kept in memory on both sides.
- **Whether browsers leave Alt+Shift+arrows to the page** isn't known.

Nothing of this section was tried.

## 11. Order of building

Each step is useful by itself.

1. **"Show pages", for looking.** The list, its own order, small pages, opening at a page, "Select pages…". In windows.
2. **Taking pages out,** by dragging, Ctrl+C or "Save pages as…". Brings `data_outline.lua`, `assembled.lua` with page labels, the locked process and PDFium's plain copy. No existing file is changed yet, so the writer can prove itself on copies.
3. **Edit: reorder, turn, remove, undo, save.** Brings `arrangement.lua`, `arranged_document.lua`, `appended.lua`, the drop between two items, and what is said before a loss. Signatures are asked about from here on.
4. **Putting files together:** "Combine PDF files", dropping and pasting files and pages. This is the need named first, but it needs everything above.
5. **Keeping passwords:** RC4, AES and SHA-512 in Lua, or in a C library that is there already.
6. **In the browser.**

**How to know that it's right:** a test makes files like those of the trial, writes arrangements, and reads the result with PDFium: which page is where, its size, where links and headings lead, its tags, its fields, and that no text of a removed page is found in the bytes. Before step 3, results also have to be opened in other viewers. The trials only used PDFium, which also opens damaged files, so its opening one proves little.

**Not known, to be tried when building:**

- how Acrobat, Firefox, Okular and Evince show the results, and signatures after appending;
- files over 4 GB (the standard's classic table allows 10 digits, the prototype's stream entries only 4 bytes), and hybrid files with both kinds of tables;
- layers after putting files together, articles, JavaScript in the document, portfolios, PDF/A and PDF/UA files staying valid;
- pages in the list twice, together with tags and fields: only links and size were looked at;
- GNOME, Windows and the browser: nothing of the interface was tried anywhere.

## 12. Questions for the user

1. **A signed file: ask when saving, or refuse to write over it?** Taken: ask, with "Save as…" as the first button, so the signed file stays. Asked every time, not once per file.
2. **A file whose author doesn't allow changing pages, but that opens without a password.** PDFium does it all the same. The standard describes the bit; what other programs do wasn't looked at. Taken: "The author doesn't allow changing pages" is said beside the name, and it works anyway, as it's your computer and your file.
3. **The previous file goes to the trash after pages were removed.** That is how undo works for images, but whoever removes a private page may not expect it there. Taken: to the trash, and the message after saving says so.
4. **Dragging pages into another PDF window: move or copy?** Dragging files moves them. Here a move would leave two files with unsaved changes. Taken: copy, and Shift moves if the first file is being edited too.
5. **Pages as a view of their own, or also as a strip beside the document** ? Taken: a view of its own; the strip could be the same list, narrow, later. This is best decided with something to try.
6. **The keys:** R and Shift+R for turning, Alt+Shift+arrows for moving. Both are free today. Taken: these; they can be changed like all others.
7. **Until passwords can be kept** (step 5): ask and save without one, or not offer removing and adding pages for protected files? Taken: ask, as the person knows the password anyway.
