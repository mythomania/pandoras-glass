# Displaying documents and HTML

`lua/pages/` displays Documents (documents.md) and HTML pages. The user asked for "viewing markdown files, optionally webview fallback for css outside a subset we can handle natively", so everything must work without a web engine.

```
HTML ──────── pages.html ──────┐                 ┌─ pages.unsupported_features: reports unsupported features
Document ──── pages.from_document ─ Tree ─ pages.styles ─ pages.page_layout (layout) ─ pages.document_element: UI element
                                                 └─ pages.sandboxed_iframe: sanitized HTML for an iframe
HTML ─────────────────────────────────────────── pages.web_engine: browser engine in a separate process
```

- **Documents and HTML share one tree, style system and layout.** A Document is converted to the same tree, with our own style sheet.
- **Unsupported CSS is detected by the code that implements CSS.** A value that `pages.properties` can't read still takes part in the cascade, and is reported with its source position if it wins. So there's no separate
  list to keep in sync. `pages.unsupported_features` needs neither fonts nor a width, and checks every `@media` width range in light and dark mode.
- **Nothing is loaded and no script runs unless the caller allows it.** All external access goes through one function, `load_resource`; without it there is none. Engines have to use it as well. Blocked requests are reported.
- **HTML for a web page is rebuilt from known names and values,** never copied from the source.

## Usage

`document_view.create(options)` holds the state of a displayed document: selection, search, unsupported features. It's the same in windows and web pages, where it's the kind `document` (`ui.page_description`). `pages.document_element` turns it into an element that scrolls by itself and,
unless it's the main content, is at most 20 em high. Links are passed to `options.open_link`. `pages.watched_file` reloads a file when it changes and keeps the reading position; `watched_file.create_folder_loader` restricts loading to the document's folder.

- **Unsupported CSS** is ignored, as in browsers. `describe_unsupported_features()` returns a message such as "Not fully supported on this page: display: flex (12 places)".
- **Engine fallback** is optional: `pages.engine_element`, with `when` set to `"if needed"` or `"always"`. The native rendering is shown until the engine is ready, and again if it fails.
- **In a web page**, the document is displayed in an iframe by the browser itself, so its own search works. Chromium lays out all of Moby Dick (1.5 MB) in about 60 ms.
- **In a window**, layout is incremental, because of whole books: Moby Dick takes 2.1 s in one go, but 15 to 90 ms until the first screen appears.

## Supported subset

`pages.properties` is the authoritative list.

| | Supported | Not supported, reported |
|---|---|---|
| Boxes | block, inline, inline-block, list items, tables, `flow-root`; margins, padding, borders, rounded corners, shadows, `box-sizing`, min and max sizes | flex, grid, `float`, columns, `position` other than static or relative without an offset, `transform`, `aspect-ratio` |
| Text | fonts, spacing, alignment, `white-space`, line breaking, both directions, text decoration | font features and variants, `text-overflow`, vertical writing, automatic hyphenation |
| Color | `color`, `background-color`, `opacity`, light and dark mode | background images and gradients, filters, masks, blending |
| Rules | the cascade, `!important`, `@media`, `@import`, structural selectors of level 4 | conditions that can't be evaluated in advance |
| Elements | text, images, tables, `<details>`, formulas, checkboxes | `<svg>`, `<canvas>`, audio, video, frames, form fields |

**Known errors that aren't reported:** in a test with 153 real pages, mostly mail templates, 103 were reported as fully supported. 90 of those matched Chromium to the pixel; the other 13 differed, mostly in column widths of nested tables.

## Browser engines

`pages.chromium` and `pages.webkit` run a headless browser as a separate process and communicate in JSON over a pipe. `pages.engine_control` contains the common part: the content security policy, URLs, and our script, which runs in an isolated world.

- Three layers keep requests in: a restrictive policy, interception of every request, and an unreachable proxy for what bypasses both, such as `dns-prefetch`. Interception alone isn't enough, because Chromium still resolves names. In a sandbox (`linux.commands`) there's no network at all.
- Frames arrive as PNG, which is slow: for 900×1200, about 70 ms from input to image in Chromium and 150 ms in WebKit, and up to four times that on high-density screens. WPE WebKit with shared memory would avoid it; not built.
- For iframes, `pages.sandboxed_iframe` rebuilds the source, because Chromium resolves names even for requests the policy blocks. Links lead to a URL of ours that answers 204, so the page stays and we learn which link was pressed.

Not built: input method composition, audio and video, search inside frames, checked and expanded states for screen readers.

## Formulas

TeX, MathML and Word's notation are converted to one MathML tree (`formulas.parse_formula`). Web pages get it as it is; `formulas.layout_formula` lays it out by MathML Core using the font's MATH table. Unknown TeX or Word commands make
reading fail with their name, rather than being guessed. `formulas.find_unsupported_features` reports unsupported MathML. Page CSS that applies to elements inside a formula is ignored and reported.
