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
Document ──── pages.from_document ─ Tree ─ pages.styles ─ pages.laid (boxes, lines, tables) ─ pages.part: an element of our UI
                                                 └─ pages.framed: a page for a frame, built anew from what was understood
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
outside. It is the same where we draw it and in a web page, and says `changes` like any thing (`ui.md`, section 2). In a description (`ui.things`) it is the
kind `document`.

**It is a part, and nothing more.** `pages.part` makes an element of it that can stand anywhere, as often as somebody wants: it scrolls by itself, and is as high as its
text up to 20 heights of a letter, unless it is all that a page has. It has no window, no menu and no list of what was open. What a link says goes to
`options.follow`, and whoever shows the document decides what happens then. A link within the document goes to its place there. Ctrl+F is the UI's (`ui.md`, section 17).

**A file that changes** (`pages.following`) is read again, and whoever reads stays at the same text. `following.beside` lets a document load only what lies in
its own folder or below.

**The fallback is chosen by who shows it:** `pages.borrowed`, with `when` either `"if needed"` or `"always"`, stands in for our own drawing. Without
it there is none. Our own is shown until the engine is there, and again if it ends.

**If a page is outside and there's no engine,** it is shown all the same. A declaration that we don't do is left out, as every browser does with one that it
doesn't know; CSS is made for that. So the text is there, in its order, with the rest of its look. `viewing.missing()` has what is missing, for a line above the
page: "Not shown as it was meant to be: display: flex (12 places)". An engine that doesn't start or dies says so, and the native way is there instead.

**When we are a web page ourselves,** the browser is the engine: nothing is started, and the page gets a frame with the source of the document, which is locked with
`sandbox` and a policy of its own. "If needed" and "always" make no difference there.
All of the text is in the frame, so the browser's own search finds it. Nothing is left out for speed, as nothing has to be: Chromium lays out all of Moby Dick (1.5 MB) in about
60 ms.

**Where we draw it ourselves, long documents are laid out piece by piece,** as somebody gets there. That is work of our own instead of a browser's, and only because of whole books:
all of Moby Dick takes 2.1 seconds at once, all of Pride and Prejudice 1.4, and what is seen at first takes 15 to 90 ms. No browser is there to do it.

## The subset

`pages.properties` is the list, and `outside.of(page, sheets, options)` says for a page what isn't in it. In short:

| | done | outside, and reported |
|---|---|---|
| Boxes | block, inline, inline-block, list items, tables, `flow-root`; margins, padding, solid, dashed, dotted and double borders, round corners, shadows, `box-sizing`, least and largest sizes | flex, grid, `float`, columns, `position` other than static and an unmoved relative, `transform`, `aspect-ratio` |
| Text | fonts, sizes, weight, italics, spacing, alignment, `white-space`, breaking, both directions, lines under and through it | `font-feature-settings` and variants, `text-overflow`, vertical writing, automatic hyphens |
| Color | `color`, `background-color`, `opacity`, light and dark | pictures and gradients in the background, filters, masks, blending |
| Rules | the cascade, `!important`, `@media`, `@import`, the selectors of level 4 that ask about the tree | what can't be answered beforehand, if it changes something |
| Elements | what HTML has for text, pictures, tables, `<details>`, formulas, boxes to tick | `<svg>`, `<canvas>`, sound, video, frames, and fields of forms |

What only counts while somebody points at something is told apart (`report.pointed`). What only matters on paper, or in ways that a document isn't used, is no loss and isn't reported.

**Where it's known to be wrong without saying so.** Of 153 real pages, mostly templates of mails, 103 are inside by this check. 90 of those are where Chromium has them, to a pixel. 13 aren't, mostly by the
width of cells in tables within tables, and the check doesn't see that. So "exactly" isn't reached yet for mails with nested tables. Of the 649 examples of CommonMark all are right but
one with a text field, which is reported, and two that Chromium has in a way of its own.

## A web engine

`pages.chromium` and `pages.webkit` are `pages.engine`: a browser in a process of its own, without a window and without a graphics card, spoken with in JSON over a
pipe (`pages.asking`). What they have in common is in `pages.steering`: the policy, the addresses, and our own script, which finds, copies and scrolls in a world that the
page's scripts don't see.

**Nothing leaves but through `load`.** The page is sent with a policy that forbids nearly everything, each request is asked for here, and what goes past both, such as `dns-prefetch`,
meets a proxy where nobody listens. Interception alone isn't enough: Chromium still asks for names. In a wall (`linux.commands`) there is no network at all.

**Pictures come as PNG,** which is the slow part: with a page of 900x1200, about 70 ms from the wheel to the picture in Chromium and 150 in WebKit on a busy computer, and up to four
times that on a fine screen. WPE WebKit with a platform of its own would hand over its memory instead. That isn't built.

**In a web page** the document gets a frame with an address and headers of its own (`pages.framed`). No script runs in it. Links lead to an address of ours that answers "No Content", so the
page stays and we know what was pressed. The source is written anew first, as Chromium looks up names that the policy then blocks.

Not built: preedit of input methods, sound and video, finding inside frames, and whether something is checked or expanded for a screen reader.

## Formulas

TeX, MathML and Word's notation all become one MathML tree (`formulas.read`), which a web page gets as it is and our own pages lay out (`formulas.laid`) by MathML Core, with the
constants, sizes and parts of the font's MATH table, or TeX's usual values if it has none. What isn't known in TeX or Word's notation isn't guessed: reading fails and names it. What a
stranger's MathML has that we don't lay out is listed by `formulas.outside`, from the same lists that the layout reads attributes by. Rules of the page's CSS for elements of a formula
aren't seen by it; the check says so.
