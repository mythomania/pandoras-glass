# Loading from the web

What the app may load from other computers by itself: pictures in a formatted document, JSON Schemas that a file names, and later previews of links, fonts and styles, and libraries that are too large for the
repository. Following a link isn't part of it: that's the person's own click.

What of this is built is said at the end.

## The rule

Nothing is loaded unless a rule allows it. A server that is asked learns the network address of this computer and when it was asked, so a document with a picture on the web can tell its author when and where it's opened.

A rule has **conditions** on the request, a **scope**, and allows or blocks. A request is what would be loaded and for which thing.

- If any rule that applies blocks, it isn't loaded. Otherwise it's loaded if any allows it.
- An entry with a mistake is reported. In `allow` it's left out. In `block` it blocks everything in its scope until it's corrected, as what it was meant to block isn't known.
- A picture that is allowed but can't be loaded shows why in its place, with "Try again".
- **Conditions are those of the search** (finding.property), as filters of folders are, too, and property.fits decides. For that, a request is described by properties:

  | property | of `https://img.example.org/badges/a.png` |
  |---|---|
  | `scheme` | https |
  | `host` | img.example.org |
  | `domain` | img.example.org, example.org and org: the host and everything above it |
  | `path` | /, /badges and /badges/a.png: the path and everything above it |
  | `kind` | picture |

  So "example.org with all below it" is the condition that `domain` is example.org, and no conditions at all are "everything". As everywhere in the search, upper and lower case are the same, also in a path.
- They are stored as data, by the name of the property: `{ "scheme": "https" }`, `{ "domain": "example.org", "path": "/badges" }`, and `{}` for everything. A match pattern of browser extensions, such as
  `https://*.example.org/*`, could be a way to type or import one. It's never what is stored.
- What is missing until rules, filters and searches are one thing for the person as well: all three store conditions in their own short form (everything.arranging's Filter, the words of the search field, and this one). They
  need one stored form of finding.property's Condition, with "not" and "any of", and one editor for it. The meaning is the same already.
- Where a redirect leads elsewhere, the new address needs a rule, too.
- **Lists of trackers** are more blocking rules, for the scope "everything". Two formats are worth reading, from files that the person chooses: that of Adblock Plus, which EasyPrivacy has (only its rules for requests:
  `||host^`, `||host/path`, exceptions with `@@`, and the options `image` and `third-party`), and hosts files (`0.0.0.0 host`). None is shipped or downloaded. With tens of thousands of entries they need an index by domain.
- What the person loads with "Load once" is loaded whatever the rules say.

Regardless of rules: an http: address is first asked over https, and over http only if that fails and a rule allows http. Neither cookies nor a referrer are sent. This computer and the local network are never asked, whatever
a name resolves to.

## Scopes

- **Everything** is a setting: `web_access.allow` and `web_access.block` in the [settings](settings.md), lists of conditions such as `{ domain = "example.org", kind = "picture" }`. The hosts from which schemas were always loaded (`schemas.sites` in look.json) became entries of `allow`, for schemas alone.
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

Where a picture isn't loaded, its alternative text stands there, with what it needs: "Picture from example.org", and clicking it offers "Load once", "Always in this file", "Always in this folder", "Always from example.org" and
"Always from anywhere" at the top of the window. "Load once" remembers nothing. If a document has several from one host, they're loaded together. No dialog, and the text doesn't wait.

Rules can be taken back: those for everything in the settings file, those for a file or folder in its own window.

A library that the app needs is asked for in the same place where the content would be: "Opening PDF files needs a component from github.com (4 MB)", "Download". It's one download of a file with a known checksum, so there is
nothing to remember.

## In the web page

The page never loads from other computers: its Content-Security-Policy only permits our own origin. The computer decides, loads, and sends the picture to the page as it does with pictures in files. So there is one rule
and one cache, and the network address of a phone isn't revealed. A device that may change things can allow it for a file; one that may only look sees the text without the buttons.

## Where it's loaded

The program itself speaks HTTP and TLS, as for schemas, in Lua and with the system's TLS library. The bytes are decoded in the sandboxed reader process, as those of a picture in a file. Loaded pictures are kept in the cache folder for a day, up to 100 MB
in all, but not if the document is encrypted or on a removable disk.

Possible later: a separate process for loading, which can reach the network and nothing else.

## Built

- The rules, with the scopes "file", "folder", "host" and "everything" (everything.web_access, everything.web_rules), for pictures in documents and for schemas. Blocking works by the settings file; there's no button for it.
- Loading (everything.remote_pictures), at most 20 MB and 30 seconds each, six at a time. A server that sends nothing for 20 seconds counts as not answering.
- "Always in this file" and "Always in this folder" are taken back with the action "Stop loading pictures from the web", in windows. Pages don't have that action yet.
- A page offers "Load once" and "Always in this file". The other two choices change the computer's settings, so they're only there.

Not built: groups by tags or other searches, lists of trackers, blocking from the window, and everything that isn't a picture or a schema.
