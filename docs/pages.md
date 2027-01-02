# Displaying documents and HTML

`lua/pages/` displays Documents ([documents.md](documents.md)) and HTML. The user asked for "viewing markdown files, optionally webview fallback
for css outside a subset we can handle natively", so everything has to work without a browser engine.

```
HTML ──────── pages.html ──────┐                 ┌─ pages.unsupported_features: reports unsupported features
Document ──── pages.from_document ─ tree ─ pages.styles ─ pages.page_layout ─ pages.document_element: UI element
                                                 └─ pages.sandboxed_iframe: sanitized HTML for a web page's iframe
HTML ─────────────────────────────────────────── pages.web_engine: browser engine in a separate process
```

- **Unsupported CSS is detected by the code that implements CSS,** so there is no second list to keep in sync. `pages.properties` is the list of
  what is supported.
- **Nothing is loaded and no script runs unless the caller allows it.** All external access goes through one function, `load_resource`, also
  for browser engines.
- **HTML for a web page is rebuilt from known names and values,** never copied from the source. Chromium resolves host names even for requests
  that the content security policy blocks, so such elements must not be in the output.
- In a web page the browser lays the document out, so its own search works. In a window layout is incremental, because of whole books.
- **Browser engines** (`pages.chromium`, `pages.webkit`) have three layers against requests: a restrictive policy, interception of every
  request, and an unreachable proxy for what bypasses both (such as `dns-prefetch`). Interception alone isn't enough, as Chromium still
  resolves names.
- Engine frames arrive as PNG, which is slow (about 70 ms from input to image in Chromium and 150 ms in WebKit at 900×1200). WPE WebKit with
  shared memory would avoid that; not built.
- Formulas (TeX, MathML, Office) become one MathML tree. Unknown TeX or Office commands fail by name instead of being guessed.
- **Differences that aren't reported:** of 103 real pages (mostly mail templates) reported as fully supported, 13 didn't match Chromium, mostly
  in column widths of nested tables.
- Not built for browser engines: input method composition, audio and video, search inside frames, and checked and expanded states for screen
  readers.
