# One UI for windows and web pages

A UI is described once, by meaning rather than by boxes. `ui.shown` displays it in a window, `ui.page` and `ui.markup` turn it into HTML and CSS of the kind a person would write: real buttons, tables and dialogs, readable without scripts.
In a page, the UI code runs in the browser (javascript.md), and the data stays with the program.

Alternatives that don't work: running our layout in the browser produces absolutely positioned boxes without meaning. Attaching layout to each element produces nested `div`s. Using HTML and CSS as the source would require implementing CSS for windows.

- **`ui.things`** describes the content. The kinds are `page`, `heading`, `text`, `picture`, `link`, `button`, `field`, `check`, `one_of`, `unfold`, `group`, `table`, `plane` and `document`, plus menus and dialogs. Add a kind only if HTML has an element or the ARIA practices a pattern for it.
- **`ui.looks`** describes the appearance, as data.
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

**Planes** show something larger than the view, such as a map or a scan. `ui/plane.lua` calculates zoom and position for both windows and pages.

- Zoom by Ctrl+wheel, two fingers (only in pages), `+`, `-` and `0`, from 1/64 to 32. Add buttons as well, because multi-finger gestures need an alternative (WCAG 2.5.1).
- Marks on a plane only react to the pointer. Give the plane and a table the same `list`: the table then provides keyboard access and the screen reader's text, and selection and scrolling stay in sync.
- `plane:give(done, area)` asks the user to draw or change a rectangle, by dragging, by clicking two opposite corners (WCAG 2.5.7), or by keyboard: arrows move it, Shift+arrows resize it, Enter confirms, Escape cancels. The rule `draft` styles it.

## Large tables in pages

The browser scrolls the page. Rows are grouped in `tbody` elements of 100. Groups near the visible area contain real rows. The others contain only the names with `hidden="until-found"`, so the browser's search finds them. For 100,000 songs this took 228 MB in Chromium instead of 1.7 GB for all rows.

- When the data comes over the network, only names near the visible area are known, so the browser's search doesn't find the rest.
- Safari supports `until-found` only partly.
- An element can't be higher than about 33 million pixels, 18 million in Firefox ([source](https://meyerweb.com/eric/thoughts/2025/08/07/infinite-pixels/)). That's roughly 1,000,000 and 500,000 rows.

## Differences between window and page

- An open drop-down list looks like the browser's own.
- In a page, a button is pressed on releasing Space, and holding Enter repeats it. A window presses once, immediately.
- A click outside a menu also activates what's there in a page. In a window it only closes the menu.
- Without scripts, table selection, arrow keys in menus and context menus don't work.
- Browsers scroll to content that sticks out because it's `turned` or `scaled`.
- The page's Content-Security-Policy blocks inline styles, so a plane's picture and marks only appear once the script has run.

`tests/page_test.lua` shows the same descriptions in a window and in Chromium and Firefox and compares every box (within 0.35 px, text vertically within 1.5 px), pixels, and what a screen reader is told. `tests/plane_test.lua` compares planes. If you add a property or kind, add it there.

## Connecting other devices

`lua/web/server.lua` and `devices.lua` serve a UI to other devices; `connecting.lua` is the UI for managing them. Nothing is reachable by default. A connected device can do everything that the objects it was given allow, so give it only those it needs (javascript.md, "Security").

The live connection is a WebSocket, because browsers allow only six HTTP/1.1 connections per host across all tabs. With server-sent events, the seventh tab would hang.

### Authorization

1. The program shows a link and a QR code with a random token that works once and for five minutes. It's after the `#`, so it isn't sent or logged with the address.
2. The device exchanges it for a cookie (32 random bytes, `HttpOnly`) and a private path (16 random bytes, `/3f9a…/`). The program stores only a hash of both together.
3. The user can see the connected devices and disconnect each one, which takes effect immediately. Their names come from the browser and aren't trustworthy.

**The path is a secret, too.** Browsers send cookies to every port of a host ([RFC 6265, 8.5](https://www.rfc-editor.org/rfc/rfc6265#section-8.5)), so another program on the same host could receive ours. The cookie is therefore limited to the private path, which other programs don't know. Consequences:

- All addresses in a page must be relative.
- The page keeps its path in `localStorage`, which is separate for each port, never in a cookie. Never put it into logs or error messages.
- An unknown path and a wrong cookie get the same answer.
- Several programs can't share one origin under different paths; the server refuses that.

The server also answers only requests with its own `Host` and `Origin`, which prevents DNS rebinding and cross-site requests, and its Content-Security-Policy allows only our own scripts.

**Not protected against:** programs of the same user on the computer; another program on the same host that deletes our cookie by setting many, or imitates our page on its own port.

### HTTPS

The server listens only on localhost and doesn't do TLS itself. Put a reverse proxy such as `tailscale serve` in front, which must pass `Host` on unchanged, and tell the program its public address (`address=` in `examples/run.lua`).
Without HTTPS, browsers disable clipboard access for scripts, and others in the network can read along. `tailscale serve` publishes the computer's name in the certificate transparency log. This setup was tested with a similar proxy (`tests/front.js`), not with Tailscale itself.

If the address is `localhost`, no QR code is shown, because it would lead a phone to itself.

## Proposal: the app on a phone

Not built yet. Goal: open the app's address on a phone, browse folders, view images and read text files. The views run in the page; files, thumbnails and image decoding stay on the computer.

### Shared with the desktop

- **The views** in `lua/everything/ways` (`folder`, `picture`, `text`; `data` later), compiled to JavaScript. They already get everything through `Around` and reach files only through `everything.reach`, which was designed to work over HTTP as well.
- **The look** (`everything/look.lua`), including the user's changes to it, and names of actions (`shipped.lua`).
- **The interfaces.** The page calls `Folder` and `File` through `web.reaching`. Changes in a folder arrive over the WebSocket.

Not shared: `thing_window.lua`. It handles windows, dragging, handles beside the window and marking menus, none of which a phone has. The page gets a shell of its own.

### Missing

1. **`Reach` in the page**, on top of `page/web/asking.js`.
2. **The views don't compile yet.** `unknown` does. The other causes, by view:
   - `folder`: it requires `draw.paint` only for the type of an image, which pulls in the renderer and text layout. It also uses `:lower()` and `<` on names. An image needs a type that is pixels in a window and an address in a page.
   - `picture`: decodes and crops pixels. Opening an image becomes a function that the view is given; the page's version uses `page/web/pictures.js` (tiles). Cropping isn't offered in the page at first.
   - `text`: `open_text.lua` compares bytes to merge changes and to keep line endings. The page needs a JavaScript version of those few functions.
3. **A shell for the page.** One thing at a time, with its name, a button to the parent folder, and download. The location is in the address after the `#`, so the phone's back gesture works, a reload returns to the same place, and paths don't reach the server's or proxy's logs as page addresses. Scroll positions are kept per location.
   It also shows when the computer can't be reached, and what is displayed from the cache meanwhile.
4. **Touch.**
   - A tap opens; today a list only opens on a double click. A long press opens the context menu, which works already.
   - Rows, buttons and menu items are at least 48 px high on touch screens (needs a condition in `looks`, `(pointer: coarse)` in CSS).
   - Text opens read-only, so a tap doesn't bring up the keyboard.
   - Pinching and scrolling an image work already; double tap to zoom is added.
5. **The server in the app.** `start.lua` doesn't use `web/server.lua` yet, and `Tiles` isn't among the things a device can reach. The JavaScript is compiled in a separate process when web access is first turned on (about 2 s), and again only after an update.

### Loading

- **The page's program** has a hash in its address and is cached permanently. After an update only the changed file is fetched.
- **Files and image tiles** have the time of their last change in the address and are cached permanently as well (`results.Lasting`).
- **Folder listings** appear from the cache immediately. The page then asks whether they changed; if not, the answer is an empty 304.
- Opening the page without a connection doesn't work. That needs a service worker, which can be added later.

### Access

- **Off by default.** Nothing listens until the user chooses "Connect a device…" in the app. It then listens on 127.0.0.1 and ::1 only, always on the same port, because the proxy's configuration and the page's stored path depend on it.
- The window shows the QR code and the connected devices, each with "Disconnect", and "Turn off web access". `web/connecting.lua` has most of it. Turned on, it stays on after a restart, and the app shows that it's on.
- **A device gets a list of folders**, not a function that opens any path. It can go into subfolders, but not up or along symbolic links, since a listing doesn't follow them.
- **Read-only is enforced by the server**, not by hiding buttons: `web.reaching` without `change_key` offers and executes only functions that read. `web/server.lua` always sets a `change_key`, so it needs an option for that.

### Decisions for the user

1. **How the phone reaches the computer.** Recommended: `tailscale serve`, which the user sets up once; the app shows the command and never runs it. It encrypts and gives the page a real HTTPS address. It publishes the computer's name in the public certificate log.
   The alternative, listening on the Tailscale address directly, needs no setup, but it opens a port to all devices in the tailnet, and browsers disable some functions without HTTPS.
2. **What a phone may see.** Recommended: folders chosen when connecting it, changeable later. The whole home folder is simpler, but includes SSH keys and browser profiles; whoever holds the unlocked phone can read them until it's disconnected.
3. **Whether it may change files.** Recommended: read-only at first. Renaming, moving to the trash and editing text can follow with the same functions as on the desktop.

### Order

Each step is usable and can be merged on its own: (1) folders with the shell and touch, (2) images, (3) text, (4) the server and "Connect a device…" in the app. Until step 4, it's tried through a script on localhost with test files, in a headless browser with a temporary profile.
Steps 1 to 3 change `everything/ways`, `open_text.lua` and `ui/list.lua`; step 4 changes `everything/start.lua`, `program.lua` and `shipped.lua`.
