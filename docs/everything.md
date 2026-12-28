# What this is, and what is settled

Read this before anything else. Quotes are the user's own words. Everything else was concluded from them by an LLM and may be wrong; where it
contradicts a quote, the quote wins. Add new decisions here as they're made.

## One app

- "i want an everything app". What is wrong with computers: "lack of automation. lack of direct manipulation. lack of history. lack
  of uniform logging. etc etc". And: "apps ARE the issue".
- "nothing was supposed to be its own program". Asked for a second and a third time: "why tf is bin/loose its own thing too", "why do
  we have 7 million apps that are windows INSTEAD OF the everything app????"
- So there is one program. No file type or feature gets its own window class, launcher, storage or settings. A document viewer or a terminal is a
  component that can go anywhere. There can be many windows, and each can show anything.
- "why are there demos at all. why have we been overfitting on demos". No example programs, no features built around made-up content, no
  arbitrary performance targets. Tests create their own data and stay tests.
- "design is meaningless if it's just substrate". Don't build infrastructure before a real feature needs it.

## Everything is an API

- "everything is just api", "everything is just ocaps". On what computers lack: "lack of automation / just api", "lack of direct
  manipulation / just api", "lack of history / just dip", "lack of uniform logging / just wrapping".
- "if everything is just a fucking api what the fuck is so hard". Before adding a new mechanism, check whether an ordinary function or an
  existing standard already covers it: "if we should already support http api wtf do we need to do specially".
- Windows, web pages, the command line, HTTP and MCP are all frontends to the same functions. The user has built this twice, in
  ~/git/rhizone/server-less and ~/git/rhizone/fractal. Start from those.
- One general rule instead of a list of cases. Special-casing each type drew "oh my fucking god monkeypatches".
- "thin client", "for showing ui over tailscale", and "not fucking vnc": on a phone, the UI runs in the page and responds immediately, while data and work stay on the
  computer. "reloading refetching everything is bad": cache what was already loaded and fetch only changes.
- "partly the webui should 'just' be another projection", and it isn't specific to phones. Asked how a device reaches the computer: "everything has to work no?". So the listening address and the way
  in front of it (LAN, Tailscale, a reverse proxy) are configuration, not design. On what a browser can't do: "tbf we're supposed to be a compositor ish".
- "high quality html/js output": the generated HTML is semantic (the element that exists for something, not a `div` with a role), and the JavaScript reads as if written by hand. "maybe not super mega high priority".
- "if the user is allowed to see it/can see it it's not very private anymore right": a device may cache anything it's allowed to display. If
  it shouldn't have something, don't send it. Passwords are the only exception; they're never displayed or cached.

## Interfaces

- "the goal here is the DIP": the caller and the implementation both depend on the interface, not on each other. It does not mean "this
  code says what it needs, and anything that fits can be handed in" ("thats not what dip is").
- An interface is a table with functions, never a bare function. "function names should be verbs", and names "should ideally be fully
  self-descriptive".
- Behavior that depends on an object's source is a method on the object: "game.launch()". Its internals stay in the closure, so callers don't
  pass IDs or addresses around. Not every operation belongs on the object, though: "not necessarily?", "its just dip".
- No empty abstractions. "A number that changes over time" was "slop"; for "Action": "is it a useful abstraction".
- "obviously we'd have to be a superset of unshape, pandoc, settings, run-game, steam, ffmpeg, magick etc". Don't limit an interface to what
  the weakest implementation supports. Features only some support are Optional (interfaces.md).
- Don't derive an interface from a button ("a button just calls functions") or from a single program's features.
- Existing programs are implementations, and the user can choose which one is used. "never exposing raw programs". "swapped out" doesn't mean "delete
  imagemagick". "we wouldnt specialcase nix".
- Use machine-readable descriptions instead of handwritten bindings: "dbus, openapi, mcp, symbols, manpages, --help, document format/protocol
  formal specs, rfcs, etc etc".

## Performance

- "asymptotics. 'just' go through a list", "sounds like bad asymptotics :/". Never assume how many items there will be. "There are only a few dozen" isn't an argument: for
  a "few dozen" rules the user said "you mean a few hundred thousand". The cost of a frequent operation may depend on the size of its result, not on the total amount of data.
- This isn't a request for benchmarks or synthetic datasets. It's about complexity, which is visible in the code.
- Known problems are listed in finding.md.

## Data

- "folders are wrong". A file's name and location are just metadata, and a file can be found by any of its metadata. Folders are a
  special case.
- Files can contain files: "tar, tar.gz, zip, rar, 7z, asar, zstd, jar, exe". An archive is a way of viewing a file, not a separate type.
- "web email is still email, web messaging is still messaging", and "the web isn't just [web thing 1] [web thing 2]".
- "history is just a graph of values". Undo "depends on ***INTENT***".
- There is one kind of search. Of "by text or by properties", the user said "wtf do you mean two", and of words and conditions as separate things "tf". So text is a property too, and
  a query can leave out which property it applies to.
- Pasting works without a target, "nowhere in general", and doesn't need an app for it.

## UI

- "there is no correct ui", "direct manip applies to the ui itself too", "why would anything have one form".
- "'direct manip' does not mean 'drag and drop and call it a day'".
- Interaction beyond drag and drop: "wysiwyg css + html editor", "diegetic", "dont games do direct manip". For finding out what is under the pointer: "id buffer". "cranking is not direct
  manip".
- Pasting onto the desktop: "it's just what the mouse hits when there's no window there. nobody really *means* 'put things on desktop' that often. and we shouldnt really have a desktop at all i think". On a pasted
  image being there "as itself, on the screen the same way a window is now": "on most systems that'd be as an actual window".
- "ms office toolbars SUCK no?", "youd have to rearrange the entire toolbar to get something usable". What is missing today: "lack of marking menus/gestures (hello it's 2026)", "lack of composed actions (vocabulary too big)".
- "its complicated bc what about hover controls near/outside the thing itself". For discovering menus: "right click?". On touch: "handle + flick?", "what about tapping the handle".
- "i hope none of this gets hardcoded". "what about interact's keybinds architecture": actions, key bindings and menus follow ~/git/interact.
- "conventional ui should still technically be possible right".
- "basic ui is still ui yes? how to make it fun is separate question". The user named ARIA for how standard controls behave.
- "not ur place to design": where an established pattern exists (ARIA, platform guidelines), use it. Look and feel is
  decided with the user, using something they can try.
- Undo "ideally should be obvious what is being undone". Everything is restored after a restart, including half-typed text.
- "lots of ux issues just assume everything not very good but not ur place to design".
- "dude i hope we dont manually virtualize": in a web page, leave long lists to the browser.
- Searching the current view (Ctrl+F) is part of the UI framework and has to work everywhere. So far it only works in documents.

### Settled by using it (December 26)

- Things open in view mode. "edit mode" is one toggle for all editing, off by default: of crop marks "idk if that (edit mode) should be default
  behavior", and of texts that they're "editable by default too which is maybe not ideal".
- "preserved history doesnt mean write everything all the time". History is stored separately, and files are only written when the user saves.
- "i want to quit the app and have it bring back all the windows next time".
- Labels say what the action does, and to what: "what does 'remove' mean here on a picture". Use the standard word where there is one (Cut, Close).
- UI text uses standard wording, as in the GNOME and Apple human interface guidelines: Reload, Unsaved changes, Drag to move. Of "Once more removes “port” and the comment
  that belongs to it": "this ui prose idk about".
- "i prefer transparent background, i guess we should be able to do theming". Transparent images have no background either.
- "my standard setup is fully transparent": opacity goes down to 0, with no minimum for readability. Clicks on the transparent parts of an image go to the window behind it
  ("transparent image no have clickthrough" was a complaint). An image being dragged is blocked by its own window where it's opaque: "it's intentional".
- Selection: "why click away from selection (but still in window) no unselect?", and after that "clicking away unselects but still have blue border". New items get selected: "'new folder' didnt select the folder once it was done".
  Windows can be closed from the context menu: "why right click cant close !!". Previews: "also why previews not rounded corner".
- "should preserve aspect ratio *unless* a modifier is held maybe?"
- Anything replaceable is a function, and the default can be changed globally, per type, per item or per place: views, sort orders ("its just a type of
  sort"), image interpolation ("what about changing default/current interpolation mode"), file associations, the font for code ("not necessarily" fixed-width).
- Sorting and filtering: "sort controls when", "also what about filter". "should they be outside window on hover too bc funny": the controls are beside the window on hover, like the six-dot handle.
- Image metadata: "what about image metadata", pointing to ~/git/silliest/src/slices/image-gen-tools (sd-webui, ComfyUI, NovelAI, stealth bits) and chatbot-tools (character cards in PNG).
- Private, invisible Hyprlands may run on the user's 7900 XTX: "sure". Drawing with our own GPU renderer on a real card is a separate question and still unanswered.
- Blur: a switch isn't enough. "true vs false is a bit...", "its not like theres a single blur algorithm (nor setting) right?". The user's own system has no blur ("my system is zero blur").
- Marking menus mustn't be the only way to something: "marking menus are hard to discover right? theyre convenient but not necessarily as the only option". The user also asked for visible buttons: "is there a visible button to save a copy instead of save", "no visible button to edit then?".
- 3D models: "glb/gltf preview how hard". "we'd need to support both software and hardware rendering anyway right? although if hardware rendering is easier software can go in backlog, idk up to u". Asked "May the app draw 3D models on your RX 7900 XTX when you open one?": "sure". That covers the app drawing a model the user opens, nothing else on the real cards. Dragging turns the model: "makes sense, how pan though".
- The app's own drawing on the real cards: "why not let anything be drawn on gpu". Asked "May the agents run the app's drawing on your built-in graphics, and may the app then draw everything on your RX 7900 XTX?": "sure". The built-in graphics of the 9900X is where agents try it: "the idea is simulating a constrained igpu system bc like it basically is one kinda". So it also stands for a computer that only has weak built-in graphics, and the app has to be good on that.
- Drawing tools as in their screenshot editor: "not necessarily all, whatever makes sense imo". Controls that only appear when hovering the window: "yeah thats probably fine".
- Cropping: "why crop start inset?", "should crop not have no outline and instead darken areas outside it?". Reference for editing an image: `~/git/qti/app/screenshot-editor/` ("check ... maybe").
- JPEG crop edges snapping to the JPEG's blocks, so that nothing is encoded again: "probably not". Open questions go to `docs/questions.md` instead of waiting for the user: "feel free to bypass for now, and instead put the questions in a backlog or something so i can revisit later".
- Mouse wheel and click on a film: "scrubber, play/pause? /hj". So the wheel moves through the film and a click plays or pauses.
- A JPEG crop that keeps a few hidden pixels beyond its right and bottom edge: "probably fine with warning".
- Whether an exact JPEG crop becomes a PNG or a JPEG: "jpeg png etc... idk? some of it might be format conversion which we might want? ezgif, ffmpeg, magick, handbrake, batch conversion (automation)". And: "some of the stuff we can't design properly (automation probably would need a 'dsl' via interpreter pattern or something)".
- The repository is on GitHub: "feel free to use gh cli to create repo at pterror/everything, making sure we have the initial vanity commit so git user/email are correct, and then push stuff?". Created private on December 27, 2026; `together` is pushed as `master`.
- Launcher: "launcher? see e.g. ~/.config/quickshell/io/search/ (but also actual prior art, maybe launchy and its plugins) for prior art". That reference lists applications first: "tbf that's quickshell. in our case... applications probably an escape hatch". So installed applications can be found and started, but they aren't what the launcher is about or what it shows first.
- A translucency-aware eyedropper: one that gives the real color and alpha of the thing under the pointer ("yup"), and "for fully transparent parts it would (?) go through".
- A window about another thing shouldn't cover it: "ctrl+i on the image itself... brings up the info on top of the image itself".
- Controls beside a window stay while a menu from them is open: "'sort by' menu being open should keep extra ui open right?"
- Fonts: "do we support font fallbacks and font customization", and the system's default fallback order should stay in effect ("what about system default fallback order (?) if there is one").
- File sizes belong in the folder view ("file sizes not shown on file browser?").
- Language servers: "we'd want to make our own eventually. also why language servers at all right now? i mean if we can implement them decently i dont mind". The user's own projects, such as normalize, get no special support: "ideally my stuff kinda doesnt get support cuz it has 0 users".
- Don't target a single machine or version: "we should support this for all versions of hyprland, + the new wayland version right". The versions in current Debian
  stable and Ubuntu LTS are the minimum that has to work, not a cutoff, and workarounds stay when a newer protocol replaces them: "cant, we should support old versions".
- "ideally we work on any hardware someone could grab a hold of this thing". Don't rely on a GPU, a recent CPU or a lot of memory. Running it on old and ARM hardware "shall have to wait".
- Data files (JSON, YAML, TOML) open as a tree: "yes OR depends on size BUT text means you can break syntax". The default view is chosen by a
  function of the file, including its size.
- "super careful about repo size", and "it's kinda fair that we can't fit EVERYTHING in a git repo. just almost everything". Git keeps every version of a binary forever, so only
  commit one when there's a reason. The full FFmpeg for video is built or downloaded, with its checksum in the repo. Images, databases and everything else work in a fresh clone.

### Ideas, neither settled nor requested

- **Clipboard manager:** "we need a proper clipboard manager perhaps. bonus points if it survives app restarts". It came up because copied content is lost when its window closes. Asked whether it should remember everything or only what is copied in the app: "the question is seldom a or b no?". So what is remembered, from where and for how long is adjustable.
- "interactive images": "images with hyperlinks in certain areas", "interactive layers", "layered images in general, e.g. paperdoll dress up or scratch off one image to see another
  below", and "multiple layers to scratch off". "you mean images are fields??": an image is a function from position to color, so layers, masks, link areas and scratch depth are fields as
  well. Scratched areas can be kept, reset or grow back: somebody may "want to scratch it off every time".
- Comparing two versions of an image: "the standard way is one of those bars you can drag", and "imagine lasso tool mask". Which area shows which version is a field, too.
- Low priority, by the user's word: "armature, rigging, drawing guides (perspective, ortho etc)" and "midi controllers". A "3d model preview" is wanted, after GPU rendering;
  ~/git/rhizone/unshape has glTF, meshes and rigs.
- "diff tool", and "previewing edits": the same view, comparing the current state with an earlier one or with a proposed one.
- "lsp support eventually would be funny". ~/git/rhizone/normalize has its own language server and gets its grammars from arborium.
- "would/could we be managing and wrapping tuis". "viewing markdown files, optionally webview fallback for css outside a subset we can handle natively".
- "hw accel eventually i guess", for video.
- A magnifier as "window we can drag", over "stuff on our own windows" for now; and "fisheye and/or glass effect, gravitational lensing etc". All of these are functions from a position in the lens to a
  position in the content, so drawing and hit testing can use the same function. Distorting clicks is optional: "some people would find distorting clicks annoying". Comes after GPU rendering. On Wayland, a window doesn't know its own position; Hyprland's socket tells it.
- Rotating and scaling a whole window, momentum, controls dragged "to another monitor for funsies", transparent click-through windows "for art references", sounds "for arbitrary
  things", "file bundle".

## Platforms

- "ideally we must run seamlessly on gnome too", "this all has to work on windows too", "keep in mind every linux + windows + macos method". No platform is the default
  with the others as exceptions: platform-specific features live in implementations, and no interface assumes them. Windows support is in progress; nothing exists for macOS yet.

## Security

- "taking away ambient authority, my beloved". Code only gets the capabilities it's given, already restricted.
- "make wrong stuff impossible to the fullest extent possible": no way around the type checker, and no `any`.
- The log stores values, not text ("is logging text..."). Reading it grants the capabilities in it: "that's just ocaps".
  Private content is left out unless requested.
- An LLM "doesnt belong here", except as one service behind an interface.

## Working on it

- Ask when something is unclear. "authority laundering": never present a conclusion as something the user said.
- "it's safe to assume a llm is probably wrong so the goal here is to figure out how to build things in a way that doesn't fix any decision".
- Look at the user's own projects under ~/git/rhizone before inventing something.
- Don't delete, overwrite or move anything without the user's approval.
- **Write normally**, in docs, comments, reports and messages to other agents: standard technical terms, common words, ordinary sentences. Most of the older docs and comments
  avoid technical terms by paraphrasing them ("where the window takes the pointer" for input region, "whoever", "what is there", "can be had"). An LLM's instructions caused that, and
  agents copied it from each other; the user calls it "poisoned context". Don't imitate it, and fix it in the text you're changing anyway.

### Answered from the question list (December 27)

The user went through docs/questions.md. Their words, by entry:

- **Publishing:** "repo: yeah public it". Branches: "yes together as master. eventually we want just master locally again similarly". FFmpeg sources in git: "depends on repo size mostly". CI: "arent we on gh already. ci... eventually".
- **Demos and `bin/loose`:** "mess poisons context".
- **Converting between formats:** "would be neat to ahve".
- **Dropping on empty space of the desktop:** "ideally on eventually, not sure how we can guarantee that it doesnt break anything of the user's". How large a previewed picture may be: "configurable, anything reasonable i think". A preview on empty desktop space: "up to u".
- **Deleting permanently:** "use common sense and standard behavior i guess".
- **Checking the page's hand-written JavaScript:** "idk i have a feeling we should look into checking if we can write the 'handwritten js' in lua using type annotations for dom idk".
- **Clipboard history:** "imo other programs' from the start as long as we are clear we are a clipboard manager too and behave as users expect and the clipboard manager can be turned off".
- **Default handlers:** "also maybe we can start taking over as default handlers for file types we support, eventually. this one needs asking the user. also part of folding in `~/git/rhizone/settings` support i guess".
- **Blur in the page only if `blur` is on:** "idk :) default depends on what users expect i guess".
- **Fonts:** "sensible defaults means app's default starts as the system's default no?"
- **Dragging turns a 3D model:** "standard contoles were confirmed no?"
- **Git marks beside lines:** "i mean we should behave as usefully as possible ootb i guess".
- **Go to definition and find uses:** "i like the idea of being very useful eventually :) just not sure if lsp is worth the investment rn".
- **Line and column only on hover:** "possibly :) maybe vim/emacs controls and relative lines etc in the far future".
- **☰ stays in the web page:** "sure". **New windows on top of the previous one:** "sure for now". **Marking menu at least 90 % opaque:** "sure".
- **The same file can't be open in two windows:** "no what that's restrictive".
- **The search window at opacity 0:** "yes configurable. on that note idk how to make it not opacity 0 lmao".
- **A cropped image keeps its location:** "ya".
- **Dropping a cropped, unsaved image onto a folder:** "not sure. what does the user expect".
- **An exact crop of a JPEG saved as a PNG copy:** "who said users expect image editing to be lossless. not to mention pngs are often huge relative to pngs + ur preservog jpeg artifacts then".
- **Edit begins with the crop tool:** "see qti's screenshot tool for reference".
- New ideas in the same message: "ooh what about tiling images/various modes of background tiling/fit" and "also what about 9patch".
- Later the same day. **A model whose numbers a graphics card can't calculate with:** "we can optionally pre-scale on cpu iff we think it makes sense". **Settings for models in look.json:** "for now. things like single point source e.g. seem arbitrary"; of `field` and `file_camera`: "these settings names aren't self-contained". **Limits for models:** "sure". **A model that can't be read:** "sure". And: "why tf is it called look.json anyway". On a tile of a folder with 30,000 files taking 735 MB: "yeah that seems wrong lmao". They asked "btw do we have previews for md files yet" (no: Markdown opens as text).
- Also that day: "why md files opens in editor and highlighted instead of previewed"; "certain things can perhaps open in popover tooltip if judged cheap enough to preview"; "similarly we gotta be at least on par with windows with optional 'side preview', although how we do it... up to u as we can open many types of files properly". On the settings files (look.json, clipboard.json, sharing.json, indexing.json, notebooks.json beside open.json): "oh my fucking god what?????", then "explain reasoning behind split" (there was none: each came with a feature; what replaces it is open). On ☰: "hmm surely we can do better? what would games do". On names of settings: "our two priorities are avoiding ambiguity, and consistency". On a tile of a large folder at 48 MB: "still big for a tile i think. keep in mind subfolders probably dont need inotify". "do we have a clipboard 'area' i can drag files into instead of ctrl+x ctrl+v" (no). "glb: zfighting :c. also why normal scroll doesnt zoom".
- On the design for converting (docs/converting.md): "what about e.g. batch naming etc etc. keep in mind i'm not a fan of string formatting in general, as an underlying most general form"; "proprietary formats we should eventually support if theres external software that users could run for it right"; and on "No resizing inside a conversion, since resizing is an edit and doing it over many files is automation": "isnt batch anything technically automation. hmm i guess automation stays deferred then, up to u, definitely sketchy to just do it".
- Later answers: on converting starting with PNG and JPEG: "damn only those two? quality settings, most major formats?". ☰ on a phone only or the desktop too: "up to u". A shelf to drag files onto: "probably". On the settings files: "explain why we need multiple settings files" (we don't). `~/git/rhizone/settings` may be read: "yes". Names of the model settings: "idk standard". Tiling, fit modes and 9-patch for a picture's window or the background: "both probably". Deleting the demos and the tests that only cover them: "yes". "we should probably do some things in terms of usefulness soon".
- On "In a web page, the computer draws a model" and sends pictures (a default taken in docs/questions.md): "bandwidth AND latency????????", then "consider downscaling textures + progressive streaming idk". So the browser draws the model.
- On "Behind a model": "clickthrough?", then "oh god maybe videos should be clickthrough too (although clickthrough should be able to be turned off for any format)". Settings in JSON or TOML: "idk :) evaluate tradeoffs? the idea behind toml is partly clean diffs" (taken: one `settings.toml`). On unpacking archives: "and drag out of archives! also alt+drag (whatever windows does with alt) for anything thats missing it". On usefulness: "i mean general usefulness"; to default handler, a document view, unpacking archives, trying GNOME, KDE and Windows: "sure but also things like playing media and conversion right? and the markdown thing unless thats being handled :)".
- On editor completion from a schema: ";) eventually we should have our own editor". Deleting the remaining demo files, the tests that depend on them, and `lua/c/box2d.lua` and `lua/things/reading.lua`: "sure". "ooh maybe if we get parity enough we can replace the existing qti screenshot editor".
- On "Pictures from the network aren't loaded" in a formatted Markdown file: "huh?" (they load; the rule had been the assistant's). On the app replacing qti's screenshot editor, which would mean taking the screenshot itself: "on every os !! umm also ctrl+c and ctrl+s which requires save dialogs.", "possibly we wanna provide xdp also", "also also possibly being able to have firefox use our file browser to save although idk if viable". "also what about webp, x quality".
- Then, on pictures from the network in a document: "ah links. probably user can manage a global whitelist + per file, folder etc although folder maybe cant be 100% reliable due to me not liking tree based fs". So nothing is fetched until the person allows it, in general, per file or per group.
- On what an entry of that allowing is: "eventually arbitrary conditions right? host, host+path, https only, all (i personally would be fine with enabling all) etc. optionally blocklists for e.g. tracking pixels too :0". On a PDF reader: "damn mupdf so good but sadge"; PDFium: "i think acceptable cost for now perhaps".
- On those conditions: "eventually the same language as everything else i think". So no part of the app gets a condition language of its own.
- Asked which language: "conditions, filters etc i dont imagine would be distinct things but idk".
- And: "and automation etc. anything we'd need arbitrary precision or logic i feel like would need to become code sooner or later".
- An idea, nothing ordered: "ooo maybe sync, s3, backup etc". On the typed quality's row: "unnecessarily wordy", "or quality 60/100"; on a number meaning JPEG's scale for other formats: "what." (it is the format's own).
- Asked whether that means their files in a bucket like a folder, or the app's own data kept in step across machines: "both probably? like think of them as general capabilities".
- Ideas, nothing ordered: "hmm i guess maybe also being able to save and load window arrangements and have multiple open at a time and/or groups and arbitrary metadata for filtering etc"; "also thinking about adapters for the user's data like pad/lumens goals"; "standard things too like todo, calendar, alarm, stopwatch etc idk like a home assistant".
- And as examples of such adapters: "e.g. categorizing bookmarks and/or browser history and viewing them in something that isn't big list. YouTube and Spotify history idk how impossible to fetch, possibly doable if we open the folders although iirc Spotify has an api and for YouTube we can handle pc using similar approach as web scrobbler".
- More ideas, nothing ordered: "should we/could we support excalidraw/tldraw etc and in general our own infinite and/or finite canvas"; "maybe kanban too idk".
- On a canvas format of the app's own: "sounds difficult to design so optional for now". On collaboration on canvases: "up to u, collaborative entire desktop would be funny" (taken: not now).
- On several people at once, an idea: "we could consider supporting both e.g. wayland multi seat and x11 multi cursor, but also our own remote cursors".
- And on drawing such cursors: "for cursors we'd possibly want to be able to draw them as separate windows so not clipped by windows right? so might need clickthrough and/or window resize + move depending on observed latency".
- An idea: "hmm the mouse could carry its own inventory- ahem i mean marking menu. its trigger condition would probably need to be slightly different vs standard ones to avoid conflict and idk what could use it. temp clipboard?"
- Its reference: "warframe gear wheel/emote wheel...".
- On the pointer's own menu and the gear wheel: "well the gear wheel is a slightly different concept". On the old settings files: "migrate them for me and remove the back compat?". On one opacity line per surface: "cascade? hierarchy? general settings should maybe still exist"; "plus points if the entire settings file is statically typed in our app". On the page: "also hopefully we mostly omit e.g. virtualization on browser if it makes sense, like play to the browsers' strengths".
- Ideas, nothing ordered: "adapters? systemd/other init systems?"; "our own systemd service? daemon?"; "a way for e.g. claude code to surface things to me? files etc? what about e.g a way for claude code to use this 'everything' to show me an editor which i can send and when i press accept or whatever it returns to claude code with e.g. image path or file path or text content epending on e.g. length". On PDFium being downloaded on first use from a third-party build: "ya thats whatever".
- On another program asking the person through the app: whether the app has a reason to decide what is returned, rather than the caller: "probably not :)". Whether surfacing means opening a file in a window for them, or also a list of things waiting for them with notifications: "ya".
- On another program asking through the app ([asking.md](asking.md)). Closing the window of an ask: "up to you, imo it can return the path BUT also make it clear that it was closed instead of saved. and/or configurable what closing would do, ideally we'd have accept/cancel buttons possibly". Where something new lives after sending: "up to u!". An ask arriving while they do something else: "up to u.". "notifs/tray in the backlog or nah?". "Load anyway" as a visible button and turning a model from the empty space beside it: "up to u".
- "can i paste clipboard into a folder?". On deleting look.json, which nothing reads anymore: "sure :)". An idea, nothing ordered: "task manager, disk usage, io usage?".
- An idea, nothing ordered: "disk space squares view with scroll going one step towards selected square? and temporary 'pinning' of the hovered folder while the mouse hasn't moved? hmm or rather hover as a backup selection and scroll should use that idk".
- On ordering, instead of a task manager, the one missing piece (a list of things that don't come from a folder, shown and searched like a folder): "no complaints about more general".
- On "hover as a backup selection" in the squares view: "what i mean is like scrolling in shouldn't change selection".
- On the name field not opening by itself after a paste, because the next key press would go into the name: "would it not depend on whether the next keypress has modifier key held". On arrows keeping their folder meaning then: "idk about left/right arrows tbf"; "idrc up to u. ideally everything eventually fully configurable but no hacky ad hoc config".
- From using it: "hmm sometimes window control positions get out of sync with the window itself". On a model's notice: "'4 pictures on it are shown less sharp, as the pictures of a model may take 256 MB together' wtf is this slop"; when told the same roundabout style is all over the app's messages and offered a fix for what they point at: "dies. i shouldnt need to point". "should wasd on model browser work".
- From using it: "no svg preview? D:"; "crop video?"; "show webm length?". On SVG: "hmm. svg? it's sort of like format conversion right? kind of. or related to imates as fields".
- "ooo can we colorpick a color to show transparent as background". On an agent having fetched trial files from GitHub, which had been called a break of a no-network rule for agents: "network for agent is fine". On LuaJIT's compiler staying on in the locked SVG process, which means allowing executable memory there: "sure".
- From using it: "delete/destructive buttons should be red maybe?"; "can we set default volume (and/or master volume?) for everything"; "video controls sometimes switch between up down cursor and link cursor every frame"; "scrollbar height computation for image info is broken (in my case if rows have significantly different heights)"; "0.25x speed mp3 stutters"; "hmm also thumbnails in folders seem to not be vertically centered. possibly intentional idk".
- Character cards: "ooo btw for character cards, description, scenario, first message, alternate greetings, example messages could/should be rendered properly". In the info panel or as a view of its own: "up to u? on paper both should be supported no? like projections are just projections". "~/git/silliest/src/slices/chatbot-tools/ had tools to show sillytavern chats right?"; may the agent read those source files as reference: "ya". Chats shown in the app too: "sure, the thing would be detecting format". On "no ST in the everything app": "well rather st is super specific. ideally we'd have a fully general llm app someday but that's VERY difficult to design i think and my st fork is nowhere near fully general".
- Every text a person sees in the app is written by [texts.md](texts.md). On its vocabulary questions (picture or image, and the like): "common sense plz up to u".
- From using it: "ooh what about font file preview/install windows"; "foldable ranges are cool but wrong cursor, same with the ellipsis"; "ooo we could highlight the range that would be folded"; "ooh and see if the shebang would work by e.g. checking PATH"; "ooo and offer to run various files with shebangs"; "ohh and run e.g. shellcheck too".
- From using it: "ooh how do i like re-open a window i accidentally closed"; "can ctrl+k factor in selection?"; "also file search feels a little expensive so maybe need to be configurable and/or explicitly triggered".
- From using it: "sometimes closing image window takes a while idk why".
- Custom actions, backlog: "eventually i'd want custom actions like e.g. ~/filekbd.js"; "part of automation mostly, and would need to be integrated better with our shortcuts, but can potentially go in backlog". That file is a userscript of theirs for the browser's file pages: keys that open a random image, video or folder of the current folder, step to the next or previous numbered file, go to the containing folder, copy the path, and open a web address built from a pattern in the file's name.
- From using it: "oh yeah we still cant play mp3s in file browser itself i think"; asked whether that means playing a sound file from within the folder view, without it opening a window of its own: "ya". And: "also ctrl+l when".
- From using it: "the hover text on file name should be in a different window maybe otherwise it reflows so i cant click the i".
- From using it: "hmm ctrl+i doesnt display \r\n in character card fields properly i think possibly?". The hover text that reflows is on the name in the row with the window's controls: "ya the one at the bottom".
- Backlog: "low prio: token count with various tokenizers".
- Where the token count goes: "card's fields for now mostly probably".
- "ooh gguf/safetensors metadata readers?"
- From using it: "hmm opening glb in zip no worky?"
- From using it: "whats the difference between save as and save a copy as (as opposed to save vs save as)"; on renaming "Save a copy as…" so that it says it converts: "up to u". "maybe magnifier could show % and go below 100%".
- "exe metadata reading?"
- From using it: "why json show as text: - no show as the other thing again - why is in edit mode (or at least has cursor)".
- Reversed, December 27: text was to be editable by default; after a JSON shown as text had a caret ("why is in edit mode (or at least has cursor)"): "uhhh hmm i guess nothing editable by default skull". So nothing starts in edit mode; editing is begun on purpose.
- ".kra's have preview.png and mergedimage.png? idk which is relevant"
- The player: "thoughts on visualization? waveform, fft or whatever etc idk"; offered a waveform as the timeline and a spectrogram first, live displays last: "i dont mind, i do mean live kind BUT useful kind important too". On the choices left open in running a file and playing in a folder: "up to u".
- On four open choices ("Save as…" replacing "Save a copy", the video library for crop and trim, whether the page opens archives, deleting five old page files): "idrc tbh i think". So they're the coordinator's, not the user's: "Save as…" on Ctrl+Shift+S, after which the window shows the new file, and "Save a copy" goes; the video library gets muxers and an AV1 encoder; the page opens archives as folders; the old page files go once it's checked that nothing else uses them.

- Folders and windows: "hmm not every folder should open in new window right?"
- Tabs: "also thoughts on tabs for stuff in general". A tab is "1 tab = 1 mental context/multiple 'windows' in one 'window'". The two
  ideas apart: "'window arrangements' -> treating multiple windows as one unit", "'tabs' -> multiple windows in one location".
- Where a file opened from a folder in a tab goes: "i think it depends what users typically want".
- The app's own tabs and a compositor's (Hyprland's groups): "both should be supported no?"
- Selecting with a frame: "blender has different behavior for drag down right vs drag up left, right?"
- The tab strip: "tab strip would be 'just' ui above right? either above or below the above-window controls"
- Connecting sound: "audio drag connection ui when". On a patchbay: "idk. on paper yes in practice people hate node based ui bc like
  hard to read i guess? not sure how to easily let users connect x to y". A list with a target per stream: "too hard to read"; a
  matrix and a "Send to…" action: "ditto". The task: "like what if people just want to plug x game into discord etc". "i think the
  slow part of patchbay is reading it". To the app's icon and window title in place of a stream name, and a level meter on each
  thing: "YES or like little pulses on the line like the funny drops of blood things. or wide stripes or something for a first
  attempt". To showing fewer things: "also probably yes although probably more likely to be 'what does the user care abuot'". To
  asking from the thing itself (select it, see only its path): "possibly".
- Windows and weak machines: "also re: our multi window jank - how badly do u think itd work on windows or less powerful machines"
- A patchbay: "patchbay is where u put ur spagetti for it to be spagetti all in one place i guess 💀 just looked up the irl one"
- Many windows on Windows: "but isnt multi window well established (e.g. windowkill)". Drawing on the CPU by default: "for now*".
- Priorities: on the 23–33% of a core with any window open: "imo going wide more important but yes we'd have to look at that
  eventually". On about 100 MB per process: "oof. but yeah backlog too maybe. the goal here is to be a thing people would actually
  use first"
- While a folder was measured for the squares: "while squares was loading the x and 'squares' text wasnt clickable, not sure if
  still the case"
- Hiding everything: "ooh can keybind to hide/unhide all"; all the app's windows: "yeah the windows at once"; as a global key: "yeah"
- On Squares against ncdu: "is ncdu still faster than squares"
- A compositor that stacks a window's popups above other windows (sway), and replacing popups by another kind of surface: "can be
  popups on compositors that arent wrong right"
- Agents deleting their own scratch files, under "anything we for sure no longer need, you're free to delete": "yes can confirm"
- Which end of Discord a game's sound goes to: "true but i mean discord stream capture"
- Dead controls while a folder was measured: the row above the window; the pointer "idk, probably tried both"; "visible but dead yes.
  the other controls worked iirc"; later "hmm seems fine now". Measuring the home folder: "im only getting 60k/s on ~"
- The dead controls again: "oh god the x/squares not working is back. maybe its when its opened in squares mode like e.g. 'reopen
  last window'"
- Painting a value: "should e.g. drag on a list of checkbox controls toggle them all to whatever value the first one was? too ad-hoc?"
- The side preview with several items chosen: "'several items are selected' in side preview is weird"; "hmm what would a user
  expect there"; to what other file managers do: "going by what users want?"; then: "i guess we *would* possibly want
  summaries/aggregate statistics or whatever as well right?", "tangentially related, possibly quick actions for multi-select
  (contextual actions)", "e.g. archive into any of various formats".
- Where the side preview is: "also idk if side preview opening on the right (in the same window too) is not ad-hoc", "although tbf i
  think things opening in separate windows vs same window should both be supported. not sure which side preview should be by
  default, but global toggle for default (e.g. controls inside window and/or 'standard' controls, and sidebar inside window etc)",
  "idk!!!"
- A preview on a held key, and what shows on hover: "would be possibly neat if you could hold a key to open a hover preview possibly
  inside the window but not sure if that makes sense (ok maybe 'inside the window' is copout and restrictive), or (sorta like
  windows but less ass) hover contextual actions and stuff (info, open in x/y/z, i guess kinda like a marking menu + info and stuff)"
- Several things in one window, to my "the missing sibling: a split": "*layout? grid, rows, cols, canvas/freeform etc etc? timeline?
  idk what timeline is tbf"
- Next and previous: "should left/right on an image preview go to next/prev item? is it ad hoc for it to bring its directory context?"
- Layouts, after timeline: "possibly calendar too. idk of course not exhaustive"
- Next and previous, to my "a window opened from a list remembers that list and where it was in it": "seems arbitrary and
  potentially unnecessary for it to be mandatory"; to asking the thing's containing folder instead: "implying single containing
  folder"
- Next and previous, continued: to the following window telling the list to move its selection: "seems forced"; to a list shown one
  item at a time: "but what if i want to browse things in their native preview format", "to browse only images there's a thing for
  that (filter)", "??? but what if i opened a picture but i want to move between items"; to "opening it any other way gives it
  none": "no"; to "the address it was opened by": "no", "it's completely semantically wrong", "it's trivially true that the image
  was opened from somewhere"; then: "but what if it's opened from somewhere the app doesnt know how to step through- hmm DIP"
- With next and previous: "what about a scrubber and count"
- With a scrubber and count: "what if no known index and count"
- A fault: "a failed drag onto one of our windows seems to... force the cursor to the center?"
- Opening a .kra: "how can i open a kra as folder without opening preview"
- Tabs and opening: "did we ever establish when to open the file in the same tab"; to my asking when the same tab is the right place:
  "???? new tab should be ctrl+click no?"; to middle click and Ctrl+double click, since Ctrl+click toggles the selection in a list:
  "possibly both yes. whatever's intuitive right?"
- Icons: "also why almost everything names instead of icons"; to icons for the handful everyone knows with the name on hover and
  words for everything else: "yes sounds about right"; on list/tiles/squares: "these could be a radio button bar sorta thing with
  icons maybe but up to u"
- Windows over other windows: "is it possible to make stacked windows non transparent"; windows lying on top of each other on
  screen: "not opaque just more opaque (configurable)"
- Avatars: ".vrm/.vroid previews how hard"
- Unfocused windows: "also potentially configurable transparency or other effect(s) for unfocused windows"
- A folder in pieces: "splitting a folder down the middle into two windows would be funny"; "i was thinking like a split kb so it'd
  be one 'synced' window with two discontinuous halves"; "it's a thought experiment for now. how hard would it be for e.g. resizes
  and moves and scroll state etc to be synced for example without ad hoc everything"; "what about splitting folders into a deck and
  animated shuffle"; "uhh i mean a deck of windows not a deck of items"; not one window per item: "no, e.g. 2/3/6/13/52 subsets of
  the folder"
- Windows over windows, continued: "i would maybe like to think about uhh as an alternative to the darkening stacked windows, also
  considering clipping windows below (we'd have to track our own geomety tho)"; to files under a dragged image vanishing: "only if
  image counts as ui that would make things unreadable!"; per view or per region: "up to u :)", "possibly. i think in the end every
  possible interpretation should be possible, and a lot of what we're implementing would be stepping stones to full generality"
- The sound player: "mp3 scrubber too choppy? and why's its waveform made of little rectangles", "spectrum inconsistently sometimes
  works and sometimes doesnt", "smooth vs pars", "etc etc"
- Priorities, to my taking full generality as the measure for briefs: "maybe. i think our goal more or less for this initial stretch
  is breadth in the sense of usefulness. 'what is/are the most useful tasks that we still can't do'"
- The disk, December 27: agents' made-up trees of millions of small files filled the btrfs metadata of the user's root file system
  until renames failed. Since then: no trial tree over 100,000 files, run folders deleted when a run ends, no run above 21 GiB of
  metadata used.
- Same tab is for places, not for every file. I had made a plain open of any file go in the same tab; the user: "when did i say
  ????", "wtf, it was about opening folders no??? who made it about everything", "its about folders and folder-like things bc what
  if you wanted to open something 7 levels deep"
- A thing that is both itself and a place: ".kra are both images and folders no? not sure how to open as image vs poen as folder";
  whether the folder view gets its own gesture: "*for now* depends on how often users would want one vs the other"; whether a choice
  sticks: "??? for both questions it should depend on what users are actually doing in those cases no?"
- "ooo imagine telemetry (esp. for things the app thinks are friction)"
- The menu with all actions: "oh also btw the burger menu is like. bad. intractable kinda. its like command palette but everything in
  one place. we gotta think about ui carefully. i guess its fine to leave the ui hanging around possibly but this is absolutely 100%
  not ideal at all"
- Trash and danger: "also idk why 'move to trash' isnt marked as destructive"; same red or a milder degree: "up to u but clearly for
  normal people its basically delete right?"
- The breadth list from another session (trash view with restore, drives, remote folders, bookmarks and tags, git status, printing,
  help; then mail, calendar, chat, photo library, passwords, system settings), most useful first: "order most useful first: yeah"
  Asked about on December 28 and added to it: "music/anime/manga/library/etc apps", and "local documentation/help for stuff".
  Where they go in the order is open. By "One app" above, they are kinds of things in this program, not programs of their own.
  `lua/linux/manuals.lua` finds and reads installed manual pages about commands; nothing shows them as documentation yet.
  On the documentation: "need this for many languages as well! as well as apps. bc like what if ur offline bc internet die."
  And for our own: "eventually we'll want best in class quality docs for our stuff (through doc generator and/or reader)
  because an 'everything' without docs just doesnt meet the bar".
- The menu with all actions, the fact: "no i just opened it and it LITERALLY takes up the full screen. ~110% height; ~97% width"
- History: "btw no undo history view yet?"
- Settings and packages: "ooo i wonder if ~/git/rhizone/settings/ would be important"; to my talk of wiring it in: "??? who said
  anything about wiring it in"; "why cant we edit and manage every os' settings/packages"; "similarly with ~/git/rhizone/run-game/.
  although this is super niche so fine to not move up"; to my listing the per-program work as an obstacle: "irrelevant, if we dont
  do it who will. idk if you understand our goal here for `everything` as a whole"; to it being what lets the app manage a computer
  and not only its files: "possibly"
- `~/git/rhizone/run-game`: "manages ren'py, nwjs etc runtimes; save editing; eventually 'native' running/saves for twine (sugarcube,
  harlowe) by running it in somewhere we control"; "the motivating problem is some renpy games not coming with the linux part"
- What `everything` does to all the software out there, in one word. To my "OS": "ok wouldn't disagree, but that's what it is not
  what it does to all the software out there"; to "subsumes": "right part of speech, yes it is a goal but not how i'd phrase it
  either"; the user's word: "unifies."

- Whether a file dragged from a folder onto the empty desktop should become its own window (it became a tab of the folder's
  window): "probly"
- How drives may be tried: "up to u"
- Whether the app may read the NixOS configuration to know what was asked for: "sure"
- What comes next from the breadth list: "hmm. feel free to put that on hold, there's no rush so i might as well think carefully
  about it"

- On what the app covers: "huh... i guess we have a lot of file stuff. but... but not everything is a file. probably very
  little". Told that running programs, services, software, sound connections, history steps, settings and clipboard entries are in
  as lists: "but a lot of them are still *things*. what people do on a computer is... *doing*". Asked where doing goes wrong today,
  on any computer: "everything is all over the place". Asked which of three readings (the things one doing needs are scattered;
  the ways of doing differ from program to program; where one was and what is half done is scattered): "all"
- The thumbnail of an audio file: "audio waveform in the folder item preview kinda really small"; which preview: "thumbnail; it
  might be very quiet but still tiny line not super useful". And: "we might want to make sure we can preview even for 1gb audio
  file"
- "maybe size could have logarithmic bars on their columns?"

- What it would be like if it weren't all over the place: "well. i'd have an thing i want to do. and i could just assemble the
  pieces which would be right there. and then it gets done". On "assemble": "im describing writing a program". On "right there"
  not meaning every piece: "right. it means 'what i mean'." On finding pieces by their types: "types are... they're *okay* but
  what about something that'd need 3 conversions but on paper be more intuitive". Then: "maybe we should first think about what a
  mind is. how concepts are related in a mind". On concepts being linked more strongly the more often they occurred together:
  "'shortcuts' between multiple concepts", and: "'shortcut' = 'composition' = 'function definition'"

- "maybe doing at a high enough level IS programming". Of spreadsheet formulas, which many people write: "which are intractable".
  "i think the question then is: 'why don't people program'". What stops the user from writing a program for something:
  "having to learn apis???", and: "also choosing between apis. this unmaintained one, or this untyped one, or this one that would
  work but interacts badly with this other library"
- On "people are good with examples and poor with cases that aren't present": "i think this can be dissected". "firstly: what
  happens if someone has more than one example. secondly: 'with cases that aren't present', some part of it may be 'with cases
  that aren't relevant'". On several examples: "with a large enough sample size it IS a function. or close enough that we
  can/maybe should surface them". On people not thinking of the odd cases: "part is correct, part is not thinking about it. we'd
  have to think how to surface the special cases, since imo if there are special cases surely that means there is *some* property
  that can distinguish the apart". On the type checker accounting for every case: "we dont do refinement types so we probably
  wouldnt catch a lot of the logic errors. also good luck catching boolean logic errors"

- Whether "surface" means at the moment of doing, beside what is about to be acted on, or somewhere to go and look at what was
  noticed: "possibly both". And: "although i think 'everything app' undersells what i really want"

- "let's say, we have sillytavern. someone doesnt like how it works. what do". "what do they do? give up. look for stuff
  elsewhere. ask llm. but why. *why*." Told it is because the program is someone else's sealed composition: "nonono. remember.
  most people arent programmers". Then: "what is a button": "it's a function call. and a trigger." "but we HAVE new functions".
  "how do you make a new button": "drag and drop". On what a function is dropped onto for "every time I send" or "when a drive
  connects": "whats stopping you". On accidents, given "nothing editable by default": "not editable by default doesnt mean not
  editable"

- On a function being surfaced where it shows as a button: "well yeah but even if it's not on screen as a button. why can't every
  verb be surfaced if the entire codebase is *there*". Asked whether dragging actions should be built now: "that's not the point
  i think." On who hands a function its abilities: "didnt crescent solve this & hasnt it been brought up in this session
  (powerbox + presets or whatever)" (~/git/rhizone/crescent, research/capabilities.md: the person's choosing of a resource is
  the grant). On most functions being below the level anyone means things at: "'every time I send' -> send what? how? why not
  surfaced there." and "where drive? why not surfaced there." On a verb sitting at the thing it concerns: "a verb is related to
  *whatever the user thinks about when they think about it*"

- What the button questions were getting at. Told that a person's only contact with a program is its buttons: "no". "which part
  of the ui does a user not understand" (none: the interface is the part made to be understood). On what they don't understand,
  everything behind it: "a composition". On going down as far as needed to change the one thing they didn't like: "but the issue
  is even if they understood, they *can't*". Asked whether the point is that a button, which everyone understands, should also be
  something anyone can make and change, and the same for everything else on the screen and behind it: "yes"
- Whether where a verb shows up is learned about each person and fixed by nobody in advance: "hm. possibly, not sure how but
  that's a problem for later"

- On the cost of changing one thing in a program today: "also imagine downloading an entire rust toolchain and learning rust to
  change 1 thing. and then probably never use rust for the next half a year"
- On the app's own interface being authored by agents on the user's word: "it's not ideal yes. but there's a long way to go just
  to get the important functionality in. testing DIP is important too". On typed verb-named functions, calls kept apart from
  triggers, handed abilities and history as values happening to fit all this: "may or may not have been extremely intentional".
  On key and pointer bindings being the one composition a person can change: "1 > 0"

- On bindings being "the first" composition a person can change: "well not 'first', ideally it's homogeneous. but it's a step in
  the right direction". On functionality having to exist before there is anything worth changing by hand: "it's not necessarily
  more or less important than each other. but like... yeah without being able to do the things then... there's nothing to
  do...". On usefulness and exercising the interfaces as the measures for picking work: "not sure :) up to u tbh"

- "'tags' are a subset of arbitrary metadata no?"
- Bookmarks: "well bookmarks are things to be annotated right? or i guess whatever the bookmark refers to". Asked whether
  bookmarking is marking the thing or keeping a pointer to it: "the latter, i dont see how they're different though. 'bookmarks'
  are just... a flag. if they were more than a flag i'd understand if people would treat it some other way. but bookmarks are...
  like they're not moveable now are they. they can be named which... well, i think a lot of the time it's a bad version of
  metadata as a string. perhaps seldom the name indicates something that's not associated with the pointed item itself"

- On having the flag: "which is a subset of arbitrary metadata and often a poor stand-in for something richer". Asked whether
  richer means a property whose value is another thing: "arbitrary metadata means arbitrary metadata... tbf ideally we'd want to
  not just allow arbitrary untyped metadata, not least for perf. but anyone can theoretically arbitrarily make new kinds". And:
  "also by the original 'bookmarks' whatever i probably meant to say browser bookmarks (for example)"

- Whether the app may read the browsers' bookmark files read-only: first, taken as being about agents, "idk, if they do, ideally
  don't read their contents. if that's difficult or risky, worst case cdp or something, idk"; then: "oh the APP, the app can yeah.
  probably would want explicit import, you know how people react to ms edge import"

- After explicit import: "or explicit sync i guess. every way (that's been set up) sync as well wouldnt be out of the
  question...", and what every way means: "'every way' as in like... any source/target, any direction, any method of
  reconciliation (for example)"

- "was ~/git/paragarden/legacy/public/content/world/lumen-* ~/git/pad/ at all relevant" (pad: anything captured becomes an object
  with its source, annotations, tags and typed edges to other objects; thin adapters around a core; a browser extension that
  talks to a local daemon. Lumen: a made-up personal information manager whose author decides each feature for everyone). On
  the people using Lumen still not being able to change it: "well. because lumen still is software. only the truly insane would
  even conceptualize of 'ah yes we shall make anti-software'"

- "when will it be not?" (software), meant as "what will it be when it's no longer software". Offered "a medium", the user's
  own word, with its question mark: "atmosphere?"

- On the strain that nobody makes or changes an atmosphere, while anyone should make and change what's in it: "what's in it is
  not *it*". Whether "it" is then the groundwork and everything built on top is contents: "possibly yeah. but there's still a
  criterion (arguably many, but one i'm thinking of) for 'good enough'": "it doesn't look like there's anything missing?"

- Asked what they leave the app for: "im a terrible comparison 💀 i only use claude code, firefox (st, youtube) and discord". On
  those: "tbf the biggest issue with claude code is that it's proprietary so... i mean anthropic may have changed their stance
  but like there's inevitably stuff that's proprietary right? it sucks so just like. L". On Discord's terms forbidding the
  automation of a normal account: "exactly". "like. idk. i don't think it makes sense to puncture the walled gardens"

- "we just have to make the outside better than the walled gardens /j". On people staying in Discord for who's there, whatever
  the software: "doubt". On enough better software having moved people every time: "but we aren't making software". On that
  meaning it isn't in the contest: "no no. that's how high the bar is. we *need* to compete with something that picked a
  direction and spent years refining it, and come out immeasurably better. that sounds impossible." On refinement coming from
  everyone in it: "unreliable, we need to be better from the start". What better from the start has to rest on: "architecture i
  guess? i havent thought hard enough to have a solution yet, and tbf that's partly not the point (yet) there are other points
  to get to"

- Thinking aloud, not decisions. On gardens' polish: "polish is easy when it's special case 1 through special case 9001"; agents
  reach for the special case "because it's the standard fix". "anyway technically we have an advantage": "unification"; "they
  have silos"; "our data is all there"; "what about combining x and y"; told that combining has to come for free: "??????????
  DIP".
- Thinking aloud on undo. "what does undo mean." "what about pause though". "how about this: does the user consider it as a
  state". "it's complicated, because a lot of the stuff *is* technically state, right? like if it is a factor in what you're
  seeing right now, *technically* it's state"; "scroll should porbably count a bit as position". "history is a graph of
  mutations? perhaps depends what people count as objects... because scrubber position perhaps isn't conventionally considered a
  'thing'". On a suspended program being the object: "wouldn't the execution be the object (similar to the playing of some
  media, depending)". On a function, an execution and a history step being the same thing in three states: "idk about 'the same
  thing' but would concede that they're related"
- Search conditions as pills like Airtable's or Discord's: "damn. are we gonna get airtable/discord style pills? tbf sounds a bit
  difficult to get the ux right"; whether to build them once property kinds exist: "up to u"

- December 28, on a window whose thing went to the trash: "i mean, if it still exists... is the window expected to know its item is
  in the trash? does the user viewing the window expect it?"; and on showing where a thing is: "but 'where it is' shouldn't be a
  property of the file/window". Asked what "location" means when it was called a relation: "what do you mean location".
- Thinking aloud on identity, December 28. "raw bytes cant be identity either imo". "identity is related to semantics right?".
  "what distinguishes something from a copy or something that happens to be identical": what happens next, "not identity"; where
  it came from, "ditto"; what someone means by it ("A backup is 'the same document' to me"), "not wrong"; that a thing has no
  identity of its own and gets one from outside, "can't immediately disagree with that at least. things aren't in a contextual
  vacuum".
- On the file tree (the user had said earlier "me not liking tree based fs"): "dont i dislike the file tree". Stated: "folders are
  containers, paths are optional properties". What is disliked about the tree: "how do you find things". "who said a folder has a
  path". "what about a tag". That tags being a subset of arbitrary metadata is a point "about filtering", not about containers.
  "well arbitrary metdata includes what character(s) are in the image"; "arbitrary metadata also includes e.g. clothes, colors,
  expressions, dialogue etc. if someone fills it in at least."
- The type checker's speed, December 28 (a full check took 28.7 s in another session's audit): "might as well at least take a
  look right? i imagine the checker is a nontrivial part of iteration speed". How far the look goes was not said.

- Continued, December 28. That the pairing matters when filtering ("the one where she's in the red coat"): "yes, key note not the
  one where 'she' + 'red coat'". Asked what else is unresolved, the answers: who fills metadata in, "whoever"; what a thing is if
  not a path, "we need to define identity"; what holds that two things belong together, "metadata"; folder versus directory,
  "container vs directory. the folder 'view' feels more like a container view to me"; the disk not cooperating, "ya rip";
  filtering into structure, "optics?" ("prisms etc etc etc"). On identity being the reference, as in object capabilities: "i feel
  like we would have established this at some point in the past" (it had been: callers "don't pass IDs or addresses around"). On
  having it looked at: "worth a shot, i dont actually remember what crescent does about that". Nothing here is an order to build.

- December 28, on keeping hold of a file other programs change: "file paths survive a save"; "also we KNOW how many apps save, per
  file type", then "but we don't know about EVERY program that touches it"; for a path that stands with another file behind it:
  "well if we didnt see it disappear for longer than [duration]..."; an identifier in an extended attribute: "as long as it makes
  nothing sensitive leak"; "L just subsume everything"; on btrfs device numbers changing: "L but yeah has to be handled". The
  design for it and whether set properties travel with a file were left to the assistant ("up to u").
- On every piece of work going through one long-lived agent: "quadratic" (its history is read again at each wake). The summarizing
  of the main conversation: "unavoidable".
- A concept of the user's from years ago, "amorphous intelligence", "although the concept as a whole isnt necessarily whats
  relevant here". What is: "no fixed number of parts"; to "the same with one computer or with five": "or 3 (thing 1) + 2 (thing
  2)"; that wholes can split apart and come together again: "yes, the most critical part". Thinking aloud; nothing ordered.

- December 28, the type checker. Of the collection in `check/tests/`, removed that day with the other tests: "regression tests",
  "regression tests as in what if our checker becomes unsound again": it is kept and run, an exception to "no tests" for that
  folder (new guard programs there: "up to u"). On speed: "i think we should be as fast as https://blood-lang.org/"; of that
  project's 83 s for 1.6 million lines from nothing: "DAMN. we gotta do way better than that"; "tbf i feel like ideally we should
  approach at least 100kloc/s for full typechecking. do we know what our asymptotics are like in terms of type propagation";
  "but annotated = not inferring"; "fully annotated should mean cost shouldnt escape individual functions no?", and "tbf the same
  should be true for unannotated ones too"; "also idk if gc pressure is still really bad but idk if it should at all". The
  standard, a decision: "i mean what i think is subpar perf at all feels kinda unacceptable... like if we are basically
  intentionally slower than we could be then why". On types as tables compared by a string: "ffi........"; on FFI values having
  no types the checker can see: "bad checker"; on files without code checking at only 350,000 lines a second: "wait if no
  typechecking is already only 0.3mloc/s..."; "why not streaming parser".
- Of the repository's size against what the app does: "how do we have so little in 600k lines XDD".
- Thinking aloud, December 28, tangents. "something else is missing direct manip", "about in general". "why is 3d animation
  harder than vrchat"; to "performing and editing, both at once": "'both' is wrong", "there's no two ways nor one way", what
  there is: "everything"; "hmm what does that mean for pose editor, timeline, graph editor etc". On a camera and a hand as input:
  "this is about input in general"; "i think everything is heavily bandwidth limited"; "input and intent being the two perhaps
  most prominent/obvious bottlenecks"; to people putting out ten bits a second: "that doesn't excuse us measuring in the wrong
  bases." "sculpting"; "sculpting vs naive is like vector vs raster"; programs don't keep strokes: "nor drawing programs,
  however. pen inputs. are just pen inputs." (meant: to the program they are only inputs), and of a kept stroke being raw:
  "firstly the original hand motion can be approximately modeled, secondly it's irrelevant since it can still be manipulated".
  "does this apply at all to information in general though? what is the 'vector' for that" (not answered).

- December 28, decisions on the checker and on what code may reach. To "no syntax tree": "well not necessarily 'no tree'
  specifically just... all sources of slowdown.........". To FFI memory operations "allowed only in files named as trusted with
  memory": "??????? ocaps": an ability is handed in, never granted by a list of files. To whether the checker's own code gets
  type-checked: "wtf do u think is the point of the checker otherwise". "i hope ffi and io arent imported/accessible in any
  file"; to "each tool would have one start file": "only one file ever is allowed io/os/ffi". Found that day: 5 files of `lua/`
  take the FFI and 9 use `io` or `os`, listed by name in `check/repository.lua`; in `check/` and `tools/` 5 and 27, unconfined
  and not type-checked.

- December 28, on the language and its checks (decisions unless marked). Failure: a function's needs and failures are its
  "parameters, return type"; "we should forbid error maybe?" (asked, not decided); of handling at each call: "i dont understand
  how rust is any different". Consistency: "also forbidding inconsistency in general: module object name / whether it's present
  at all / name case / name construction / `local function` vs other ways / etc etc / when multiple assignments are used";
  names: "csg with defined vocab only and checked against signature" ("constrained sentence generation or whatever"), a name is
  "just an ast"; "our checks cant be ad-hoc manually written nor can they slow down the checker/linter"; a refused form "should
  be understood and warned though, no?"; "consistency must be composable", meaning "configurable": which form is the one form
  is a setting, because "hard coding is forbidden". Thinking aloud: "i think maybe the codebase is wide enough to spend the next
  stretch on consistency (one way to do things, far beyond where python stopped) but idk".
- Thinking aloud, December 28, on changing and owning. A call that makes the checker forget what it knew: "wouldnt this actively
  degrade code by forcing workarounds"; "`immutable(var, T)`", as a fact about the value: "probably, what about linear though";
  "but what about temporary immutable when you know you're the only owner"; "how do we stop the type system from runaway
  complexity"; "can we infer linearity/mutability?"; of an error at each caller: "impossible to rootcause?", "it's still three
  errors in three callers"; of using the previous run: "it can't rely on deltas no? wouldnt that make it slower too"; "but
  inference needs to be correct too"; "if callers consistently rely on it being immutable.......".
- December 28, the compiler to JavaScript. "i dont understand how generating sound typescript would cost anything at all";
  "we can always check/fuzz against ts right?"; its guard comes back "as a regression test not necessary for sound standard
  builds"; "how do we avoid having to translate lua specific semantics"; targets: "only lua and js?", "most languages... 😈"
  (a direction, not ordered). "how expensive would it be to make refactoring tools" (asked). On speed: "for now we dont have to
  maximize everything, BUT 1.26s for just parsing is... not ideal perhaps. our goal is to be unilaterally better than blood
  someday B)", "not just better in terms of speed".

- December 28, decisions on the language, continued. Rules of form: "hardcoding this form vs that form pick one is forbidden";
  "wondering how far we can go in terms of eliminating all inconsistency" (thinking aloud); "doesn't normalize do similarity"
  (it does: the user's project `normalize` holds exact and fuzzy clone detection, counting of forms without thresholds, and
  design notes this work repeats); to my asking whether normalize is "meant to be the tool": "why do you always assume
  external". `continue` and `??` (the bundled LuaJIT is stock: "we ship stock luajit...") stay: "tbf we can compile to older
  lua anyway". `error` forbidden: "necessarily for compilation no?". Names: "full consistency". Whether short statements stay
  on one line: "irrelevant, formatter should be configurable/composable". Asked: "also is tree sitter lua too slow for us"
  (not measured yet); "transition rate matrix useful at all?"; "roadmap now?".

- December 28, decisions on annotations and consistency. What the checker infers goes into the source: "inferred annotation ->
  autofix?", "write it in", "similarly with the future immutable/linear work". What counts as inferable was said on
  December 23: "maximal intent with minimal marginal annotations, but mandatory annotations (etc) where intent would otherwise
  be missing"; "inference should collect candidates from everything in scope". `check/` doesn't do this yet: it demands the
  type of every parameter whose fields are used. Edits after which a written annotation no longer fits: "however rare,
  possibly we shouldn't build it and instead leave a 'landmine' that tells any future user to build it only when needed" (a
  leaning). "writing annotations and formatting should be configurable but enabled by default? kinda like golang"; "we should
  enforce consistency by default :) we just shouldn't care whose consistency". Agreed to: with no majority to go by, a person
  is asked; what can't be rewritten safely is reported, not rewritten. Proposed by the assistant and not ruled on: a form
  without a choice takes the one the code uses most, written into the settings once; the check command writes, continuous
  integration only checks, the app writes on Ctrl+S.

- December 28, decisions on annotations and consistency, continued. To the three proposals in the entry above: "yes although
  for some things we'd want fuller composability and/or 'base' styling should never rule out composed (and we can possibly infer
  some conditionals depending on whether 'exceptions' can be grouped)"; to "the check command writes fixes": "optionally". A
  style is not a base with conditions on it: to "It's a base": "no". Asked of the primitives: "how would they encompass the
  entire syntax tree"; "indentation? how to change how much? what about continuation lines? etc etc". How to proceed was left
  to the assistant ("up to u"), who chose: annotations first, then the formatter; the check command writes unless that is
  turned off; keeping the author's blank lines is possible in a style but not used in this repository's; layout and spelling
  are covered completely, rewrites to another tree only where someone has added one.

- December 28, tests and Windows. "no useless tests, we can bring back tests that don't assert that the feature is the
  feature". This replaces "no tests" wherever it is written here: that was a misreading, and what was removed under it is
  being sorted. For trying things on a real Windows there is a virtual machine with Windows 11 ("loophole vm").

- Next and previous, December 28 and 29: "window should be able to swap sizes too right?"; that a small icon after a large photo makes
  the window small: "but this feels right". To moving the window so that the button stays under the pointer: "no". Instead, once
  "next" is clicked, "it'd be an extra standalone button" under the pointer: "if you move your mouse away from it it should go";
  "only after you click it". Taking the button out of the window's row for that "would violate reflows".
- Whether a size that a person gave the window by hand stays when they go to the next item "depends on user's intent"; "for now it's
  fine to not support it and note down as unsolved".

- December 28, sum types: "how are sum types acceptable - for trace perf - for compiling to any language - for extensibility etc etc"
  (asked; nothing decided about `OneOf`). A name is an AST, not a sentence. How to say something in German is not a property of it.

- December 28, interfaces. `Destructive(…)` around a function's type: "why tf is it in the type". A field of an interface "has to be
  a thing", so an interface is code: "if not what's the alternative??". "for *our* usecases both interfaces and their fields need
  runtime 'things' to hang their metadata on"; but types aren't forced to exist at runtime: "why force types to exist at runtime".
  Classes: "why do we have classes at all :/", "i guess 'classes' are more ergonomic", "not an excuse to specialcase classes though".
  A signature's type is "just something satisfying the interface". How one thing becomes another: "square to shape is just `T => U`".
  A list of such functions is there "in the first place, to have defaults at all".
- December 28, member names of interfaces: "we should never ever have overlap in our own interfaces, and this needs to be enforced. not
  least because our interface member names must be self-descriptive". Something that is two interfaces with the same member is
  "a nonsense type [unless it typechecks as both]".
- December 28, one app: "wouldnt tools be in lua too? the app *is* everything, any scripts outside of it is a clear violation". Only
  what starts it stays outside: "yes but that's one". Building, packaging and checking are things the app can do, "however again it
  needs to be clear that it's our specific way". "other people's lua is other people's lua. our checker should be very clearly
  demarcated as ours even in the codebase. just not alongside tools in some weird sidecar folder". Our conventions come with the app;
  other people don't get them by default: "worst case just surface it like 'hey the config is here'".
- December 28, files: "what the fuck is a File"; "why the fuck do files have properties". Extended attributes are "the wrong place" to
  keep metadata in. This replaces what is said above on an identifier or properties in them.
- December 28, views: "how image viewer view iamge"; "what if it's an infinite image field/sdf"; "svgs?"; "shader viewer when btw", and
  GLSL mustn't become slow by it. The other viewers need to accept interfaces too.

- December 29, names: a member that means the same in two interfaces is a "DIP smell". What a container holds is an element:
  "rename_element". The browser's `Element` gets another name in our code, `dom_element`, as `html_element` could be taken for
  `HTMLElement`: "if the name may ever clash it's probably not too pedantic". On 21 types being called `Item`: "possibly worrying".

- December 29, priority: "consistency work & e.g. the interface name uniqueness lint would be pretty important". On
  `lua/formatting/repository.lua` being this repository's style: "that's terrible directory structure/naming".

- December 29, names of types and members: "type names should be globally unique too"; that members are unique in plain records as well as
  in interfaces: "yeah imo". "x, y fine, w, h not". The same field in several types, such as `x` in `Coordinate1D` to
  `Coordinate3D`: "field can occur multiple times but it needs to be explicitly the same field (somehow)". "adding all these hyper strict
  specialcases to the checker proper idk about". What a field is at runtime, so that metadata can be on it: "needs careful thought".
- December 29, unions and results: "why do we have unions"; to "unclear" as an ending of every operation: "why is this in result".
  How an ending is told: "either `E = enum` or effects"; the nesting of callbacks is "not ideal"; coroutines are "difficult to retarget
  into other languages"; "weird control flow just seems... bad in general"; "my main concern is perf tbh". Nothing is decided.
- LuaJIT: "minor perf improvements were supposed to be in the backlog (unboxed 64 bit integers, basic automatic loop vectorization)".
  From other sessions, December 19 to 22: "no i mean vectorizing plain loops"; "isnt vectorization trivial"; "why not fork luajit";
  "not having real 64 bit ops in luajit" is "not ideal".

- December 29, how LuaJIT is changed: "own fork, i aint touching mike palls stuff with a 100 foot stick"; "patchset?".

- December 29, answers through callbacks: "why do our results need callbacks at all. this all just seems like excuses for poor api";
  "sigh, function coloring my beloathed"; a reason as text: "awful horrible"; "result still seems very sus". Whether waiting is marked
  in the code was left to the assistant ("up to u"). Its choice: a function returns its answer and can pause, nothing in the code marks
  it, and the editor shows where. How an ending is told is still open.

### Said from December 23 to 28, written down on December 29

A comparison of the whole conversation with these pages found that this was missing.

- Saving and history: "saving in general should be composable"; "save to x backend, save to y backend, periodic keyframe, exponential
  discard or whatever, tee, whatever". History: "sometimes history IS prohibitively expensive though", "it should be free just not
  mandatory"; to not storing what can be made again: "doesnt mean dont store".
- "make notifications from arbitrary hooks". On sounds for what happens: "it still needs to be configurable by the user for arbitrary
  conditions somehow".
- Why modern computers are bad: "they are so fucking plain", in looks and in use; "websites used to be interesting..."; "carrd,
  neocities". "what's missing from computers being fun is important too"; "'fun, later' but it's pretty important for achieving
  everything no? we need to try to figure out if there's a way to avoid baking in assumptions while designing".
- Breadth: "it needs to be at least as broad as kde right"; "i think its potentially fragmented and our job is unifying first".
- "what if i want to save a manga image where i tag individual characters, ocr the dialogue, etc etc".
- To having to hand an app each ability one by one: "and presets????".
- Systems: "our own distro when"; "we must support every package manager anyway"; "well we wouldnt specialcase nix..."; a second one in
  a virtual machine inside the first, "both ways", "as many vms, as many levels".
- Our declarations: "im still not seeing sort/filter/search/docs for the declarations. think crates.io. also impls". Of ways to see a
  system from above: "obviously uml and interfaces (+ impls + connections) arent the only projections".
- "for future we could target native ui too right? so platform apps plus qt etc?"; "not necessarily all equally high priority tbf,
  probably priority to have stuff working first".
- Resizing: "snapping"; "theres a way to specify what to snap to". Windows: "what about snapping windows".
- "what about airdrop". On using the app with the computer off: "no and termux".
- The checker: `extends` "should proably be linted to warn if it's lower than it strictly needs to be"; "also forbidding any kind of type
  that is known to result in bad luajit (possibly js too) perf characteristics", then "well, linters...".
- "the shell script shouldn't assume anything is installed".

## Status, December 27, 2026

There is one program, bin/everything, on the branch everything-program, and the user runs it on their own files. It
updates itself: it runs from a copy of its files and offers "Restart to update". What it shows and edits: folders, images (crop, drawing
tools, metadata, exact JPEG crops), texts and code, tables, JSON as a tree, films, 3D models (glTF), symlinks. Around that: the search
as launcher (files, actions, calculator, units, applications, open windows, notes and their tasks), the clipboard history, a color
picker that reads alpha, dropping in from other programs, Delete permanently, sharing with a browser on another device (off by default),
and drawing on a graphics card (off by default: `graphics_card` is "none").

Merged into the branch together, but not in the user's version yet: limits and actions for model settings, the search index kept by its
own process, notes found by their titles, links in shared folders. Being built: moving between file systems, comparing two things, edge
smoothing for models, a faster index build.

Not started, from what the user has named: converting between formats and automation (not designed), the diff view, language support
of our own, documents, terminals, the magnifier and lenses, layered and interactive images, GNOME, KDE and Windows tried for real, macOS,
the compositor. Open questions that work didn't wait for are in docs/questions.md.

Defaults that Claude chose and the user was told about, but hasn't answered. All of them are to be adjustable: devices can only change files over encrypted connections; a folder is
only indexed for search after a click; a cropped image keeps its location.

The demos are deleted: `bin/loose`, `examples/`, `lua/example`, `page/example`, and `lua/loose` except `handing.lua`, `naming.lua` and `taking.lua`, which the
program uses. With them went the tests and test cases that ran through a demo, and three modules that then only tests or nothing used: Box2D (`lua/c/box2d.lua`, its
headers, claims and library), `lua/things/reading.lua` and `lua/things/history.lua`. No test covers these any more:

- a page compared with the window for large text and for what is said (two parts of `tests/by_hand/page_test.lua`; its other parts are still there);
- the controls used in a page with real keys, and a script that takes over the HTML late (`tests/used_test.lua`);
- menus, selects and dialogs in a window (`tests/controls_test.lua`);
- the line and the store with several devices, restarts and power cuts (`tests/page/songs_random.mjs`), and a page compiled into one file from a hand-written script (in `check/javascript/tests/all.lua`).
