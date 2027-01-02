# Loading from the web

What the app may load from other computers by itself: today pictures in formatted documents, and JSON Schemas that a file names. Following a link isn't covered: that is the person's own click.

Nothing is loaded unless a rule allows it. A server that is asked learns this computer's network address and when it was asked, so a picture on the web can tell the author of a document when and where it was opened.

## Rules for loading

`lua/pdog/web_access.lua` decides, `web_rules.lua` reads the rules, `remote_images.lua` loads pictures.

- A block rule wins over any allow rule.
- A mistake in an `allow` entry drops that entry. A mistake in `block` blocks everything in its scope until it is corrected, because what it was meant to block is unknown.
- Conditions are those of the search (`search.property`), so upper and lower case are the same, also in a path. Rules are stored as data by property name, such as `{ "domain": "example.org", "path": "/badges" }`. A browser extension's match pattern (`https://*.example.org/*`) could be a way to type or import a rule, but is never what is stored.
- "Load once" loads whatever the rules say.

Regardless of rules: an `http:` address is tried over https first, and over http only if that fails and a rule allows it. Neither cookies nor a referrer are sent. This computer and the local network are never asked, whatever a name resolves to. A redirect needs a rule for its new address.

## Scopes of rules

- **Everything** is in the [settings](settings.md): `web_access.allow` and `web_access.block`.
- **A file or a folder** is state of the app (`web_access.json`). It isn't written into the file or its attributes, because a file from elsewhere could then permit itself.
  - It is identified by device, inode number and creation time, so it keeps its permission when renamed or moved on the same disk. A copy, or a move to another disk, asks again.
  - Many programs save by replacing the file, so another file at the last known path counts as the same one. Whoever can replace the file there gets its permission, which is only a request to a host that was already permitted.
  - A folder's rule covers what is in it and below, as long as it is there.

A web page never loads from other computers itself: its Content-Security-Policy allows only our own origin. The computer decides, loads and sends the picture, so there is one set of rules and one cache, and a phone's network address isn't revealed. A page offers "Load once" and "Always in this file", and only if the device may change files. The other choices change the computer's settings.

## Loading and caching

The program speaks HTTP and TLS itself, with the system's TLS library. Pictures are decoded in the sandboxed decoder processes, like pictures in files. They are cached for up to 100 MB in all, reloaded after a day (the old copy is used if that fails). Nothing is cached from a document that is encrypted or on a removable disk.
