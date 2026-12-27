# Loading from the web

What the app may load from other computers by itself: pictures in a formatted document, JSON Schemas that a file names, and later previews of links, fonts and styles, and libraries that are too large for the
repository. Following a link isn't part of it: that's the person's own click.

Status: design; what is built is said under "Built".

## The rule

Nothing is loaded unless a permission says so. A server that is asked learns the network address of this computer and when it was asked, so a document with a picture on the web can tell its author when and where it's opened.

A permission is one notion: **who** may be asked, **for what thing**, and yes or no.

- **Who is asked: a host**, `example.org`, or `*.example.org` for it and all below it, or `*` for all. Not a whole address: the server learns the same from any of its addresses, and a document can have hundreds. Not only the
  registered domain either, as `alice.github.io` and `bob.github.io` are different people. Where a redirect leads to another host, that one needs a permission too.
- **For what thing: a scope.** One file, a group, or everything.
- What is loaded (a picture, a schema) isn't part of it, as the server learns the same.

The narrowest scope that says something decides: file, then group, then everything. Within one scope the most exact host decides: `cdn.example.org`, then `*.example.org`, then `*`. If two groups disagree, it's no. Without
any entry it's no.

Regardless of permissions: only https (an http: address is asked over https), neither cookies nor a referrer are sent, and nothing is asked of this computer or the local network, whatever a name resolves to.

## Scopes

- **Everything** is a setting: `web_access = { "img.shields.io" = true, "*" = false }`, in the settings file. The sites from which schemas are always loaded (`schemas.sites`) become entries of the same list.
- **One file** is state of the app about that file. It isn't written into the file or its attributes, as a file from elsewhere could then permit itself.
  - The file is identified by the file system: device, inode number and creation time. So it keeps its permission when it's renamed or moved on the same disk.
  - Many programs save by replacing the file, so another file at the last known location counts as the same one, and its new identity is noted. Whoever can replace the file there gets its permission with it, which is a request
    to a host that was already permitted.
  - A copy, or a move to another disk, asks again.
- **A group** is a search (finding.property's conditions), as everywhere in the app: a tag, a kind of file, a date, or the location. It isn't a list of files, and no path identifies it. Whether a file belongs to it is asked when
  something is to be loaded, so a file that is tagged gets the permission, and one that loses the tag loses it.
  - "In this folder" is the search for a location. The folder is identified as files are, so it can be renamed and moved. A file that is moved out no longer has the permission; one that is moved in gets it. That's as reliable as
    the folder is, so a tag is the better group.

## Asking

Where a picture isn't loaded, its alternative text stands there, with what it needs: "Picture from example.org", and buttons "Load" and a menu with "Always in this file", "Always in this folder" and "Always from
example.org". "Load" loads it now and remembers nothing. If a document has several, they're loaded together per host. No dialog, and the text doesn't wait.

A file, folder or host that was permitted is listed in the settings window with a way to take it back.

A library that the app needs is asked for in the same place where the content would be: "Opening PDF files needs a component from github.com (4 MB)", "Download". It's one download of a file with a known checksum, so there is
nothing to remember.

## In the web page

The page never loads from other computers: its Content-Security-Policy only permits our own origin. The computer decides, loads, and sends the picture to the page as it does with pictures in files. So there is one rule
and one cache, and the network address of a phone isn't revealed. A device that may change things can give permissions; one that may only look sees the text without the buttons.

## Where it's loaded

The program itself speaks HTTP and TLS, as for schemas, in Lua and with the system's TLS library. The bytes are decoded in the sandboxed reader process, as those of a picture in a file. Loaded pictures are kept in the cache folder for a day, up to 100 MB
in all, but not if the document is encrypted or on a removable disk.

## Built

Nothing yet.
