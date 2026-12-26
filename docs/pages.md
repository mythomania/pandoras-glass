# Documents on the screen

How a Document (`documents.md`) and a page of HTML are shown in our own UI (`ui.md`, `web.md`), and what happens with a page that needs more
than we draw. The user asked for "viewing markdown files, optionally webview fallback for css outside a subset we can handle natively". So all of
this has to work without a web engine.

## The design

**One tree, one set of rules, one layout.** A page of HTML is read into a tree of elements. A Document is made into the same tree, with a style
sheet of ours. From there on nothing knows which of the two it was. So there is one place that breaks lines, one that lays out tables, one that
selects text.

```
HTML ──────── pages.html ──────┐                 ┌─ pages.outside: what in it we don't do
Document ──── pages.from_document ─ Tree ─ pages.styles ─ pages.laid (boxes, lines, tables) ─ pages.shown: elements of a window
                                                 └─ pages.markup: elements of a web page, built anew from what was understood
HTML ─────────────────────────────────────────── pages.engine: a real web engine in a process of its own
```

**What we don't do is found by the code that does it.** `pages.properties` reads each value of CSS. What it can't read is a value of its own,
`outside`, and takes part in the cascade like any other. If that is what an element ends up with, it is reported, with its place in the source. There is
no second list that somebody could forget to change. What only shows in combination, such as a percentage height in a box that has none, is
looked at in the same way before anything is laid out: `pages.outside` needs neither a font nor a width.

**A width and the dark look change which rules hold.** So the check goes through all of them: the widths that a page's `@media` names cut the line into
stretches, and each is looked at once in the light and once in the dark look, if the page asks for that at all.

**Nothing is loaded and nothing runs, unless whoever shows it says so.** There is a single function through which anything comes from outside, `load`. Without
it there is none, and the native way has no other to the network. An engine is handed the same function: each of its requests ends up
there or fails. What was asked for and not loaded is told, so that a mail can say "2 pictures weren't loaded".

**What of a document gets into a web page is built anew,** from names and values that we know, never copied from the source.

## What is shown

`viewing.new(options)` is what a program has of a document that is shown: what it shows by now, what is selected, what was searched for, what is
outside. It is the same for a window and for a page, and says `changes` like any thing (`ui.md`, section 2). In a description (`ui.things`) it is the
kind `document`.

**The fallback is chosen by who shows it:** `engine = { open, when }`, with `when` one of `"never"`, `"if needed"` and `"always"`. Without
`engine` there is none.

**If a page is outside and there's no engine,** it is shown all the same. A declaration that we don't do is left out, as every browser does with one that it
doesn't know; CSS is made for that. So the text is there, in its order, with the rest of its look. `viewing.missing()` has what is missing, for a line above the
page: "Not shown as it was meant to be: display: flex (12 places)". An engine that doesn't start or dies says so, and the native way is there instead.

**When we are a web page ourselves,** the browser is the engine: nothing is started, and the page gets a frame with the source of the document, which is locked with
`sandbox` and a policy of its own. "Never", "if needed" and "always" mean the same as in a window.
