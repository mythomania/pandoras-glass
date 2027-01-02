# Changing the pages of PDF files

A design; **nothing is built.** It covers combining files and extracting, reordering, rotating and removing pages, not editing page content,
filling forms or signing. Concluded by an LLM.

## What the user does to change pages

- "Show pages" is another view of the file (Ctrl+T), showing pages as tiles with their numbers and labels. Pages are selected, dragged, cut,
  copied and pasted like files in a folder.
- Changes need "Edit" (Ctrl+E); copying pages out doesn't. Delete removes pages, never the file, while pages are shown. R and Shift+R rotate,
  Alt+Shift+arrows move. A file dropped between pages is inserted there; pages dragged into a folder become "report, pages 3–5.pdf";
  "Combine PDF files" on a selection opens all their pages as a draft. "Select pages…" takes "3-7, 12". All pages can't be removed, as a PDF
  needs one.
- Nothing is written until Ctrl+S.

## How changed pages are saved and shown

- **What is edited is a list of pages** (which page of which file, and its rotation), not the file, so undo is an earlier list and the steps are
  data that survives restarts.
- **Functions come first,** as the user said of controls from a signature that they "should internally be just another projection of the api"
  ([backlog.md](backlog.md)): `remove_pages`, `turn_pages`, `move_pages`, `insert_pages`, `extract_pages`. The view supplies parameters by kind
  (selected pages, a gap from a drop or paste) and knows no specific function, so there's no sidebar or separate merge dialog.
- **PDFium only draws; a small writer of our own saves,** because PDFium damages files (below).
- **Append if every page is still there exactly once and nothing came from elsewhere** (incremental update, ISO 32000-1, 7.5.6); otherwise write
  a whole new file, so that removed pages aren't left in the bytes. Appending keeps everything the writer doesn't understand; it isn't faster to
  save, since the file is replaced as a whole.
- The writer is an interface (a plan of byte pieces and copied ranges, plus what would be lost), and saving goes through the existing safe
  replacement. It runs in its own sandboxed process. That process would hold several of the user's files and return a file made of them, which
  `sandboxed_process/process.lua` forbids for `readable` files; settle that exception (or use a process per source file) before building it.
- The view is `pdog/list_view.lua` with a new kind of list, which needs a custom order and dropping between items. A `Document` of `pdf.pdf` over
  the list maps page numbers, so viewing, search and "Go to page…" show unsaved changes.
- In the browser the computer plans and writes; the page sends only the list. Nothing of that was tried.

## What PDFium does to a file

Tried with PDFium 8230 on made files, and compared with a prototype writer in Lua.

| | PDFium, moving and removing in place | PDFium, importing into another file | Our prototype |
|---|---|---|---|
| Inherited page size, rotation, crop box | **lost** (a moved page took its neighbors') | kept | kept |
| Links | follow; those to removed pages stay, dead | links to later pages lost; named ones **can point into the wrong file** | follow; dead ones dropped and counted |
| Outline | headings of removed pages stay, dead | not copied | follows, from all files |
| Form fields of removed or added pages | removed ones stay with values | not added to the form; duplicate names | in the form; duplicates renamed "-2" |
| Attachments, page labels | kept; labels stay at positions | not copied | attachments kept; labels in a whole file not done |
| Tags for screen readers | kept | **attached to the wrong file's pages** | follow their page |
| Text of a removed page | page content gone, heading, field value and description remain | gone | gone |
| Shared fonts | once | once per call | once |

- `FPDF_GetSignatureCount` counts an empty signature field; check whether it has a value.
- PDFium's incremental save writes every object it has read, changed or not.
- Labels belong to positions (12.4.2); the writer should keep each page's label by starting a new range where the sequence breaks. Tags and
  outline keep file order, so the writer should sort the top-level entries by first page (the prototype doesn't).
- On a 756-page, 22 MB encrypted file (the PDF standard), the prototype's results matched the original pixel for pixel. On a made 102 MB,
  5,000-page file it took 22 ms and added 1 MB when appending, and 130 to 230 ms for a whole file, copying streams without decoding.
- Appending also works with object streams. A "linearized" file loses that property, which is allowed (annex F).

## Data losses, undo, passwords and damaged PDF files

Say losses beside the name as soon as a change causes them; ask at save only for a signature and a password.

- **Signature:** any page change invalidates a certifying signature (12.8.2.2, table 254). Another signature's signed bytes survive appending,
  but how viewers show that wasn't checked; say "invalidates" for both. In a whole file the signature's value must be removed (the prototype
  copies it, which is wrong). `File.data_losses_on_change` is where this is reported.
- Links to removed pages, renamed fields, attachments not taken along, and "saving writes a repaired copy" for a damaged file are said too.
- **Undo after saving:** after appending, truncate to the old size; after a whole write, the previous file is in the trash.
- **Passwords** are kept in memory only. Appending keeps the encryption (tried with RC4, not with AES or object streams). Writing a whole
  encrypted file needs RC4, AES and SHA-512, which Lua code here can't call; until then the new file has none, and the person is asked. A file
  combined from several gets no password.
- **Damaged files,** and files our parser can't read but PDFium can, go through `FPDF_SaveAsCopy` into a whole file, never appended to. That
  needs new claims in `lua/bind`.
- **If the file changes on disk,** page numbers mean nothing, so nothing is carried over. Keeping the old version to overwrite with relies on
  the other program having replaced the file rather than written into it (not tried).
- XFA forms: page changes aren't offered (`FPDF_MovePages` refuses some).

## Order of building and testing the PDF page features

1. "Show pages", read-only. 2. Extracting pages (parser, whole-file writer, sandboxed process), which proves the writer on copies. 3. Reorder,
rotate, remove, undo, save (appending, the losses). 4. Combining files. 5. Keeping passwords. 6. The browser.

Test by writing page lists over made files and reading the results with PDFium: pages, sizes, links, outline, tags, fields, and no text of
removed pages in the bytes. PDFium also opens damaged files, so check results in other viewers before step 3.

Untried: Acrobat, Firefox, Okular, Evince; files over 4 GB; hybrid cross-reference files; layers after combining; articles, JavaScript,
portfolios, PDF/A, PDF/UA; duplicated pages with tags or fields.

## Open questions about changing PDF pages

Each has what is assumed until the user answers.

1. Signed file: ask at save with "Save as…" first, or refuse to overwrite? Assumed: ask every time.
2. The author forbids page changes but no password is needed to open: assumed allowed, with a note.
3. After removing pages, the previous file goes to the trash (for undo), which may surprise someone removing a private page. Assumed: yes, and
   say so.
4. Dragging pages into another PDF window: assumed copy, and Shift moves if the source is being edited.
5. A pages view only, or also a strip beside the document? Assumed: a view; best decided by trying.
6. Keys R, Shift+R, Alt+Shift+arrows (configurable).
7. Before passwords can be kept, ask and save without one, or don't offer removing and adding for protected files? Assumed: ask.
