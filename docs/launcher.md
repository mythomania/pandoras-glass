# Launcher

A design; "As built" at the end says what of it exists. The user asked: "launcher? see e.g. ~/.config/quickshell/io/search/ (but also actual prior art, maybe launchy and its plugins) for prior art". Everything else here was concluded by an LLM. Section 5 lists what depends on the user and isn't decided.

**[S]** was read in the program's source or official documentation on December 27, 2026. **[R]** was read in the user's reference, `~/.config/quickshell/io/search/`. **[C]** was read in this repository's code on `together` (1fba8dc4). Nothing was run or tried.

## In short

- A launcher isn't a part of this app. It's the search window the app already has (Ctrl+K), with two things added: it can be summoned while another program has the keyboard, and it searches more than files and actions.
- More sources need one list of sources in `everything/start.lua`, as there is one of Ways. Today `everything/finder.lua` names its four sources in code.
- Most sources are a `Findable` (finding.md), which exists. Twelve interfaces already have one and aren't connected to the search window. A few sources don't find things: they read the typed text as something else, such as a calculation or a web address.
- A result is a thing, and Enter runs the default action of its type, which the user can change like any other default. The reference and most launchers attach a closure to each result instead; that would lose the thing's other actions, its preview, and searching from a browser.
- No source is asked while it's switched off or out of scope, and none is loaded before it's first asked. Sources that start a process or use the network only run when the user chooses their line, never while typing.
- Summoning works on every desktop by starting `bin/everything` again from a key the user binds in the desktop. A key the desktop grants to the app is faster where it exists. Both end in the same command.
- **Two things are missing that this depends on:** the app ends with its last window, so there's nothing to summon; and nothing in the app starts an installed program that isn't a game.

## 1. What a launcher is here

**What a person wants.** They're somewhere else, with something in mind that they can name: a program, a file, a window, a game, a setting, the result of a calculation, a web page. They want to be there, or have it, without first going to the place where such things are kept. So they need:

1. a key that works wherever they are,
2. a field that has the keyboard at once and never waits for anything,
3. to name the thing by whatever they remember of it,
4. Enter to do the obvious thing with the best match,
5. and the field gone again.

**The general thing** is "find a thing by what is known about it, and act on it", which is search. docs/everything.md has it settled that there's one kind of search, that nothing gets "its own window class, launcher, storage or settings", and that existing programs are implementations of interfaces. So the launcher is the search window. What makes it a launcher is where it can be called from (point 1) and what it knows (point 3).

**The expectation I was given** was: the search the app has, summoned without an app window, over more sources, each an implementation of one interface that others can add. It holds, with three corrections.

- **A source doesn't need a new interface in most cases.** `Findable(T)` is that interface, and games, people, events, tasks, feed entries, bookings, offers, mailboxes, shelves and notebooks have one [C]. What's missing is the connection: `finder.lua` asks four things that are written into it (the window's actions, recent things, the home folder, and files through `everything.looking`).
- **Not every source finds things.** A calculator doesn't search anything. It reads the text as an expression. The search window already has two such readings: text that begins with `~` or `/` is a path, and anything else is words [C]. A calculation, a unit conversion, a web address and a command line are further readings of the text. They need an interface that takes the text itself, not conditions.
- **"What Enter does" shouldn't come from the source.** In the reference, each result carries an `execute` function [R]. Launchy, GNOME, Ulauncher and PowerToys Run do the same [S]. Here a result should be a thing with an address, and Enter the default action of its type, for four reasons: the thing's other actions come for free (KRunner, Albert, Alfred and Raycast each added a list of actions per result later [S]); the default can be changed "globally, per type, per item or per place", as the user settled for every default; a thing can be found again after a restart and counted by use; and a browser on another device can search, because addresses cross the connection and functions don't (`everything/search.lua` returns `Match` with `at` [C]).

**What it isn't.** No separate program, window class, settings page or storage. No "launcher mode": the same window, opened from Ctrl+K inside the app or from the desktop's key, with the same sources. The only difference is which actions are listed: from inside, those of the window it was opened from; from outside, the ones that need no window [C: today that is only Quit].

## 2. What is there, source by source

"Interface" and "implementation" refer to `lua/`. "In search" means that typing in Ctrl+K finds it. Nothing in the third column is yes except files, actions and recent things, because `start.lua` gives the app one thing to begin with, the opener for folders [C].

### The reference's sources [R]

| Source in the reference | Interface and implementations here | In search | Missing |
|---|---|---|---|
| Files, by name | folders, with index; also by content and by image metadata, which the reference doesn't have | yes, in folders the user opened | whole disks: a Folder can only be listed (program.md, known limit 3) |
| Applications | none. `games/desktop_entries.lua` reads .desktop files but keeps only those with the category Game and leaves out `Terminal=true`. `linux/program_names.lua` reads their names | no | an interface for an installed application that can be started; Windows' Start Menu and packaged apps |
| Open windows | the app's own: "Switch between open windows", a separate list (`everything/open_windows.lua`) | own: partly, not in Ctrl+K itself | other programs' windows. `wayland/hyprland.lua` talks to Hyprland's socket for our own windows only |
| Calculator, ratios | none | no | all |
| Unit conversion | none | no | all |
| Currency | `money/amount.lua` has amounts with a currency, and no rates | no | rates |
| Weather | `places/place.lua` Weather; Open-Meteo, MET Norway; Nominatim for names | no | connection |
| Stocks | none | no | all |
| Domains and links | pages can be read (`pages/`) | no | reading typed text as an address |
| Web searches (DuckDuckGo, Google, Brave) | none for search engines. `stores/` searches Steam, itch and shops with product data | no | all |
| Games: Steam, itch, Lutris, Heroic | `games/game.lua` with `launch`; Steam, itch, desktop entries, built-in | no | Lutris, Heroic; connection |
| Packages: Pacman, Nix, Flatpak, apt, dnf, zypper, apk, Portage, xbps, eopkg, Guix, urpmi, Snap, slackpkg | `programs/program_source.lua` with `search`; apk and the Nix profile | no | the other twelve; connection |
| Tray | none | no | all. The reference's does nothing on Enter either (`/* TODO: */`) |
| Shell settings | the app's actions: appearance, indexed folders and the rest | yes | actions are only listed for the window Ctrl+K was opened from |
| Page for trying controls | not applicable | | |

The reference has two things in its window code that I didn't read, because the brief limited me to the search folder and its imports: how the weather, currency and stock objects of `Search.qml` get into the list, and what the keys do.

### Sources that other launchers ship, and the reference doesn't [S]

Ordered by how many of thirteen launchers ship them. Applications is the only source all thirteen have; files and a calculator follow with ten each, web search and commands with nine.

| Source | Shipped by | Here |
|---|---|---|
| Shell commands | KRunner, Albert, rofi, Alfred, PowerToys Run, anyrun, walker | `commands/` reads man pages and `--help` into descriptions; nothing runs a typed command line |
| Browser bookmarks | Launchy, KRunner, Albert, Alfred, walker | `marks/netscape.lua` reads bookmark files; a Shelf is a Findable. Not connected |
| Settings of the system | Launchy, GNOME, Alfred, Raycast, Spotlight, PowerToys Run | `settings/` (gsettings, sysctl, git). Not connected |
| Clipboard history | Albert, Alfred, Raycast, Spotlight, walker | built, as a separate list |
| Lock, sleep, shut down | KRunner, Albert, Alfred, PowerToys Run | `power/computer.lua`. Not connected |
| Dictionary, spelling | KRunner, Albert, Alfred, Spotlight, anyrun | none |
| Contacts | Albert, Alfred, Raycast, Spotlight | `people/`, a Findable. Not connected |
| Symbols and emoji | KRunner, Raycast, anyrun, walker | a separate list of symbols exists (told by `ae5773b9e22a64ad2`; I didn't read it) |
| Snippets | Albert, Alfred, Raycast, walker | none; a note or a clipboard entry that is kept comes close |
| Date, time, time zones | KRunner, Albert, PowerToys Run | `times/` has zones and days. Not connected |
| Ending a program | KRunner, PowerToys Run | `running/` has `ask_to_end`. Not connected |
| SSH hosts | Albert, rofi | `services/sftp.lua` only |
| Sound, Bluetooth, networks, screens | Albert, anyrun, walker | `sound/`, `networks/`, `screens/`. Not connected |
| Passwords | Alfred, walker | `secrets/`. Deliberately left out, see below |
| Mail, calendar, tasks, notes, feeds | Spotlight (mail, messages) | all have a Findable and an index source. Not connected |

So the gap is mostly connection, not code: of the reference's fifteen kinds of source, six have an interface here that only needs a place in the list (weather, games, packages, files, settings, the app's own windows), and the same holds for nine of the fifteen above.

### What I leave out, and why

- **Passwords.** docs/everything.md: passwords are "never displayed or cached", and finding.md never indexes them. A source that lists them by name is possible; putting one on Enter is a decision for the user, so it's question 12.
- **Tray.** A tray icon is something another program draws to be clicked. What a person wants from it is a window or an action of that program, which the windows and applications sources give.
- **dmenu and standard input** (rofi, fuzzel, wofi, anyrun, walker). That's the search window as a picker for other programs' scripts. The app has pickers for its own actions; offering them to scripts is the command line frontend's subject, not the launcher's.
- **One view per command** (Raycast): an extension takes over the whole window. Here a thing opens in a window with its Way.
- **A catalog rebuilt on a timer** (Launchy, Quicksilver: every ten minutes). The index follows changes instead.
- **Tags that plugins leave for each other on the query** (Launchy's labels). Readings of the text are separate and don't need to know of each other.
- **Fuzzy matching by letters in any order** (rofi's fzf, fuzzel, KRunner's applications). The app matches words and their parts, the same for every source (finding.md). Whether typing "frfx" should find Firefox is question 9.

## 3. The interface for a source

Two interfaces, because there are two kinds of source. The first exists. The record around them, the list, and the rules are new.

### Sources of things: `Findable(T)`

Unchanged (finding.md). It takes conditions and returns things in parts, with losses for what it couldn't examine. What it already gives that the reference's providers had to build each for themselves [R]:

- **Results that arrive later:** a part comes when it's there, and `list_more` gets the next.
- **A stale question is stopped:** `find` returns a `Running`.
- **A source that fails** is told as trouble for that source while the others go on (`finding.all`).
- **Cost that grows with the result:** `finding.indexed` over a `Source` from `finding/sources.lua`. A source that can only list everything, such as the installed applications, becomes one with `sources.listed`.

### Sources that read the text: `Reading`

For a calculation, a conversion, an address, a command line, and for offers such as "Search the web for …".

    Reading: read(text, told): what this text is when read this way, as a list of Read; an empty list if it isn't this. Returns a Running.
    Read: one of
      Answer: a value worked out from the text. text: as shown. note: such as the rate's date and where it's from. Its default action copies it.
      Thing:  a thing that the text names outright, such as the page at a typed address. at: its address.
      Offer:  something that isn't done until it's chosen. label. stays: whether the field stays open, to show what it brings.
              go_on(told): does it. What it finds is added to the list.

- `read` is given the text, never conditions, because the text isn't words here.
- An Offer is how a slow or far source is asked: "Search Pacman packages for “firefox”" runs nothing until Enter. The reference does exactly this for packages (`keepOpen`) [R], and the search window does it for file contents (`is_offer`, `stays`) [C].
- An Answer is the only result that isn't a thing with an address. Whether it should be one, so that it can be dragged and kept like a pasted value, can wait until somebody needs that.

### The list

One record per source, in a list that `everything/starting/main.lua` and `everything/starting/search_sources.lua` make [C]. Defaults that the user can change are data in `everything/shipped.lua`, like labels and shortcuts.

| Field | Meaning | Reference [R] | Others [S] |
|---|---|---|---|
| `id` | never changes: for settings, use counts and the scope | `settingKey` | all |
| `label` | "Games": beside results and in the list of sources | `settingsLabel`, `source` | all |
| `open(tools)` | makes the `Findable` or `Reading`, on first use. Returns nil and why if it can't be had on this computer | `available` | Albert, Raycast load on use; GNOME starts the provider's process on use |
| `scope` | words that address the text to this source, see below. In `shipped.lua` | `queryPrefixes`, `browsePrefixes` | KRunner trigger words, Albert triggers, PowerToys commands, rofi bangs |
| `asked` | "always", or "when named": only inside its scope. In `shipped.lua` | `scopedOnly` | PowerToys "Include in global result", Albert global and triggered handlers |
| `sends` | nil: nothing leaves the computer. Otherwise what is sent and to whom, as text for people: "the place name, to wttr.in" | written into subtitles by hand | none has it |
| `is_on` | the user's switch. In the state, not in `shipped.lua`; the shipped default is beside it | `enabledByDefault` | all |
| `default` | the action of its things that Enter runs, by id | `execute` | per result everywhere |

Left out from the reference:

- **`order`** as a number per source. Order is decided once for all sources, below.
- **`exclusive`**: a unit conversion hides every other result [R]. That's a guess that the text can't mean anything else, and "1 in 2" may be a file name. An Answer goes first instead, and the rest stays.
- **`showOnEmpty`**: what an empty field shows is one decision (question 6), not a flag per source.
- **`pending` and `failed`** as fields that the list turns into made-up result rows ("Loading results…") [R]. They are the state of a `Running` and its result, shown in one status line below the list: which sources are still looking, which failed and why. A row that looks like a result and does nothing on Enter isn't one.

### Scoping

The reference addresses a query by its first word: "pkg firefox", "steam portal", "game" alone to list all games [R]. KRunner, Albert, Ulauncher, Alfred, Raycast and walker do the same with words; PowerToys Run with signs such as `=` and `>`, and its documentation lists the collisions of those signs with paths and arithmetic [S].

Here a scope is a condition like any other, because there's one kind of search: which source a thing is from is a property of it. `everything/typed_search.lua` already reads `camera:x100` as a condition on one property [C]. So:

- `in:games portal` is the full form, and it can stand anywhere in the text.
- A scope word followed by a space, at the start, is a short form for it: `game portal`. The words are data, several sources can share one ("pkg" for every package manager that is there [R]), and the user can change them.
- The field shows the scope as a label, so that it's visible that "game" wasn't searched as a word. Backspace at its end turns it back into the word.
- A scope word alone lists what the source has, if it can list.
- A source that is `asked = "when named"` is never asked outside its scope. A source that isn't there says why inside its scope ("No package manager found") and is silent outside.

Which short forms there are is question 8.

### Order across sources

Today [C, confirmed by `ae5773b9e22a64ad2`]: actions and recent things first however poorly they fit; then files by how the name fits, 1 to 5; equal ranks in order of arrival; no counts of use. The caps of 200 names and 300 results are applied in walk order before ranking, so a perfect match found late in a large tree can be missing.

What the others do [S]: Launchy sorts by exact match, then use, then position of the match, then length. PowerToys Run adds five points per earlier choice to each plugin's own score. Albert multiplies a match score from 0 to 1 by a use score that decays with time, and the user sets the decay. Raycast and Alfred learn per typed text: what was chosen for "fi" comes first for "fi". KRunner and GNOME don't order across sources; they group by source in an order the user sets, and KRunner no longer counts launches at all. Sources that report their own scores drift apart: PowerToys Run needed a setting to stop the top result from jumping when a slow plugin arrives.

Proposed:

1. **How the text fits the name**, computed by one shared function for all sources, not by each source. `rank_of` in `everything/looking.lua` is that function, local to files today: the same, begins with it, has all words. Ranks 4 and 5 (only the path, only the content) generalize to "only another property".
2. **Use, for this text.** `actions/usage.lua` counts use by context with recent use outweighing old [C]. With the typed text as the most specific context and "anywhere" as the general one, what was chosen for "fi" leads for "fi", and what is chosen often leads within the same fit. Recent things then need no rule of their own: they're the things with use.
3. **The source's place in the user's list of sources**, for what is still equal.

Two exceptions. An Answer comes first when the whole text reads as one. An Offer comes last and is never run by an Enter that was pressed before it appeared, as today.

A result that arrives late can still go above what is shown, as today. Albert, PowerToys Run and KRunner all have this and none solved it; KRunner holds changes back for 250 ms [S]. The Enter rule above is what matters: Enter runs what was selected when it was pressed.

### What it costs

The two rules I was given, and how each is kept.

**No source may make typing wait.**

- No function blocks (interfaces.md), so `find` and `read` return at once. That isn't enough in one Lua process: a source that computes for 50 ms before returning its `Running` stops the field. So a source does per keystroke only work that grows with its result. Anything that grows with what it has (all applications, all bookmarks) goes through `finding.indexed`, which works in another process.
- The field is drawn before sources are asked, and the pause of 90 ms after the last key stays (`ui/palette.lua`) [C]. GNOME waits 150 ms, Ulauncher 50, PowerToys Run 20 [S].
- A new text stops every `Running` of the previous one. For a source that runs a program, stopping ends that program.
- A source that runs a program or asks a server is an Offer. It costs nothing until chosen. The reference came to the same for packages, after a timeout of 60 s wasn't enough to make them bearable per keystroke [R].
- Each source gives its first part only. More is fetched when the list is scrolled to its end.

**A source that isn't asked costs nothing.**

- **Switched off:** not loaded, no index. Switching it off deletes its index file (`give_up`).
- **Out of scope:** `asked = "when named"` sources aren't called.
- **Never used:** `open` runs at the first question, not at the start. That includes finding out whether it's there. The reference runs `sh -c 'command -v …'` for each of fourteen package managers at every start of the shell [R]; here nothing looks for `pacman` until somebody types "pkg".
- **Switched on and idle:** an indexed source follows changes, which costs by what changes, not by time. A source that can't follow is checked when asked and at most every 15 minutes (finding.md), and only while the search window is open.
- **In a browser:** the computer searches (`everything/search.lua`), in what the device's link gives. A source isn't in a link unless it was put there.

**A source that isn't on this computer:** `open` returns nil and the reason. The list of sources shows it greyed with the reason, and the scope says it. It isn't looked for again until the list of sources is opened or the app starts.

### An application, since there is no interface for one

The most-used source in every launcher has nothing here. I propose `Application` beside `Game`, with `start(told)` and nothing about how. `games.game`'s `launch` is the same idea, and the user's example for methods on objects was "game.launch()".

What an implementation for Linux has to do, as the others do it [S]:

- Read .desktop files in the order of the specification; honor `NoDisplay`, `Hidden`, `OnlyShowIn`, `NotShowIn`, `TryExec`; match `Name`, `GenericName`, `Keywords`. Each of an entry's `Actions` is an action of the thing.
- `Exec`: unquote, then expand field codes once; an unknown code makes the entry invalid. `DBusActivatable=true`: call `org.freedesktop.Application.Activate` instead and ignore `Exec`.
- `Terminal=true`: the specification names no terminal, and every launcher has a setting for one. This is question 5.
- Start it in a unit of its own, `app-<id>-<random>.scope` in `app.slice`, as KDE (since Plasma 5.19) and GNOME do, so that it doesn't end with the app and is accounted separately. Without systemd, as a detached process.
- Pass an activation token (`xdg-activation-v1`, in `XDG_ACTIVATION_TOKEN`) so that its window may take the focus. The compositor may refuse.
- `start` is `unclear` when nothing shows whether it started, as for games (interfaces.md).

For Windows: the Start Menu folders of the user and of all users, `App Paths` in the registry, and packaged apps from `shell:AppsFolder`, started with `IApplicationActivationManager::ActivateApplication`. That's what PowerToys Run's Program plugin does [S].

## 4. How it's summoned

One command, `program.find()`, which exists and opens the search window [C]. Three ways reach it. The first works everywhere and on every version; the others are faster or need less setting up.

| Way | Where | State |
|---|---|---|
| **A. Starting `bin/everything` again.** The second process tells the first and ends. The user binds a key to that command in their desktop | everywhere a key can run a command: every Hyprland, sway, GNOME, KDE, X11, Windows | built (`only_one`, `everything/asked.lua`). It passes the activation token along |
| **B. A key that the desktop grants to the app** (`keys/keys.lua`) | portal GlobalShortcuts: KDE from Plasma 5.27, GNOME from 48, Hyprland from 0.24.1 with xdg-desktop-portal-hyprland [S]. Not sway, not COSMIC, not the GTK portal. Windows: `RegisterHotKey` | the interface and the portal implementation are built; nothing follows them (told by `a73b444c073794419`). Windows: listed as still to come in windows.md |
| **C. A binding in the app's own table** | when the app is the compositor; and inside the app's windows today, as Ctrl+K | Ctrl+K is built |

**Per desktop:**

- **Hyprland.** A: `bind = SUPER, space, exec, everything` in the user's configuration, which no version lacks. Newer versions also have a configuration in Lua, `hl.bind(…, hl.dsp.exec_cmd(…))` [S]. B: Hyprland assigns no key by itself; the user binds its `global` dispatcher to the shortcut's name. So on Hyprland the user writes one line either way, and A is that line with nothing else needed. I'd document A and support B.
- **GNOME.** A: a custom shortcut in Settings → Keyboard, on any version. B: from 48, GNOME asks once, with the wished key filled in, and needs `everything.desktop` to exist (screens.md, tried). On Debian stable and Ubuntu LTS before 48, A is the only way, and the user settled that those must work.
- **KDE.** B from Plasma 5.27. Before that and on X11: A, as a custom shortcut in System Settings. KDE can also read a shortcut from a .desktop file; I found conflicting accounts of how on current Plasma and leave it out.
- **Windows.** B: `RegisterHotKey`. It fails if another program has the key, and combinations with the Windows key are reserved for the system [S]. So Win+Space can't be had, and the default has to be something else (question 7). A works as a shortcut file with a key, which Windows limits to Ctrl+Alt+letter. I didn't verify that limit.
- **As the compositor.** C. The key is a line in the same bindings table as every other key, in `shipped.lua`. Nothing else changes, because A and B end in the same command.

**Why A stays even where B exists:** it's the only way that needs nothing from the desktop but running a command, so it's what "all versions" means in practice. Albert and Ulauncher both tell their Wayland users to do exactly this [S]. Its cost is one process start per press. That has to be measured before anything is done about it: LuaJIT starts in a few milliseconds, but I don't know what `bin/everything` loads before it notices the running instance.

**The app has to be running.** Today it ends with its last window (clipboard.md). Then a press starts the whole app, which restores every window from last time before it shows the search window. A launcher needs the process to stay without windows. clipboard.md already designs that setting for the clipboard ("Keep remembering copies when all windows are closed") and it isn't built. This is one setting, not two, and question 4. Starting at login is the same question.

**Where the window appears.** Today it's an ordinary floating window [C]. It can be pinned instead: `Windows:open(options, where)` takes a place, and `desktop_palette.lua` passes none (told by `a73b444c073794419`, who hasn't opened it pinned). screens.md has the place for it: no edge, above all, all of the keyboard.

| | Pinned, above all, all of the keyboard | Otherwise |
|---|---|---|
| Hyprland, sway, KWin, niri, COSMIC | layer-shell, `overlay` layer, `exclusive` keyboard. Every version of the protocol has both; only "keyboard when clicked" needs version 4 [S] | |
| GNOME | Mutter has no layer-shell [S]. With the app's extension: yes | an ordinary window. Mutter centers it. It gets the focus only with an activation token: A passes the one from the shortcut, and the portal's `Activated` signal can carry one [S] |
| X11 | not built | an ordinary window, kept above |
| Windows | topmost; focus once, lost with a click elsewhere (screens.md) | PowerToys Run notes that it "might not get focus when triggered from an elevated window" [S] |

`windows:problem_with(where)` says what a desktop can't do, and then it opens as today. Which screen: the desktop decides unless a place names one; with several screens this isn't tried.

**Pressing the key while it's open** closes it. Albert, Ulauncher and the reference's shell all toggle.

**Clicking beside it.** With all of the keyboard there's no loss of focus to close it. A click outside only reaches the app if it has a surface there. So: Escape and the key close it, and closing on a click outside needs a transparent surface over the screen. That's question 10.

## 5. What the user decides

Each with what I'd take if they don't care.

1. **Is this the right idea of a launcher at all:** the same search window as Ctrl+K, with the same sources, and not a second, smaller thing for programs only? *I'd take: the same window.*

2. **Which sources are on at first.** *I'd take: on: files, actions, recent things, the app's windows, applications, games, calculator and units. Off until switched on: everything that asks a server (3), other programs' windows (needs a right on some desktops), mail, calendar, people and the rest of section 2, each of which needs an account or a folder first. Packages: there once somebody types "pkg", never otherwise.*

3. **Sources that ask a server.** What is typed would leave the computer: the place name to a weather service, a stock symbol to a quote service, the query to a search engine for suggestions. The reference sends a place name to wttr.in after 400 ms of typing "weather …", and wttr.in locates by IP address when no place is given [R]. Spotlight sends queries to Apple unless that is switched off [S]. *I'd take: all off at first. Each says what it sends and to whom before it's switched on. Even when on, nothing is sent while typing, only on Enter on its line. Where a table can be fetched instead of sending the question, do that: one file of exchange rates a day, and the conversion is worked out here. Web search stays an Offer that opens the address in a browser, with no suggestions. Two of the reference's package searches may fetch too (`nix search nixpkgs`, `snap find`); I'd treat them the same.*

4. **Staying without a window, and starting at login.** Without it, each summon after the last window closed starts the whole app. *I'd take: asked once, the first time a global key is set: "Keep everything running when all windows are closed?" No start at login unless switched on.*

5. **Starting other programs.** Three separate things. (a) Installed applications from the desktop's menu, on Enter: *I'd take yes; without it this isn't a launcher.* (b) Shut in or not: the app can run programs in a sandbox (`lua/locked`). *I'd take: as the desktop would start them, not shut in, because a shut-in browser that can't see the user's profile isn't what they asked for.* (c) A typed command line, as rofi's run mode and KRunner's shell runner have: *I'd take: not at first. It runs anything with all the user's rights from a field that also searches, and one wrong Enter does it. If wanted: only inside a scope, never as a result among others.* And for entries with `Terminal=true`: *leave them out until the app's terminal has a view, then open them in that.*

6. **Applications as raw programs.** *Answered:* "tbf that's quickshell. in our case... applications probably an escape hatch" (docs/everything.md). So applications can be found and started, but the launcher isn't built around them: an empty field never lists programs, a thing or an action of ours comes before an application that fits equally well, and where the app has a way for a file itself, that comes first and the application is another way to open it ("Open with").

7. **What an empty field shows.** The reference: all applications, alphabetically [R]. The app today: actions and recent things [C]. *Taken: as today, after the answer to 6.*

8. **The key.** Hyprland and GNOME let the user choose; Windows can't give Win+Space. *I'd take: propose Super+Space where the desktop asks, Alt+Space on Windows as Launchy and PowerToys Run do, and on Hyprland say which line to write.*

9. **Scope words.** *I'd take: the reference's, since they're in the user's fingers: `pkg`, `game`, `steam`, `web`, `ddg`, `weather`, and `in:` as the full form. All changeable.*

10. **Letters out of order.** Should "frfx" find Firefox? rofi, fuzzel and KRunner do; the reference and the app's search don't. *I'd take: no. Parts of words in any order, as now; learning by use covers most of what fuzzy matching is for.*

11. **Closing on a click beside it.** *I'd take: yes where it costs nothing (an ordinary window loses the focus), and no transparent surface over the screen for it.*

12. **Passwords as a source.** *I'd take: no.*

13. **Other actions of a result.** Albert shows them with Alt, Alfred with →, Raycast in a panel, PowerToys Run as buttons [S]. The app has marking menus and a planned menu button beside each window. *I'd take: the same menu as on a right-click, opened for the selected result by the menu key, and decide the look with the user on something they can try, as docs/everything.md says for look and feel.*

14. **Learning from use is a record of what was typed and chosen.** It's in the state file, which only the user reads. *I'd take: on, with "Forget what I chose" beside it; Raycast and Alfred both have that reset [S].*

## 6. What I couldn't find out

- **Whether the user ever said anything about widgets or a launcher before.** The brief said their words are in docs/everything.md. The only mention there is the sentence "No file type or feature gets its own window class, launcher, storage or settings", which isn't a quote.
- **How the reference's window uses the search** (keys, what Tab does, how weather, currency and stocks enter the list): outside what I was to read.
- **What a second start of `bin/everything` costs.** Not measured; nothing was run.
- **The search window pinned, on any desktop.** Nobody has opened it that way. Several screens: not tried by anybody.
- **Other programs' windows** on GNOME and KDE: which interface lists and activates them (KWin scripts and the app's GNOME extension are candidates; `wlr-foreign-toplevel-management` on wlroots compositors). Not looked up.
- **Not verified in a source** by the research: Alfred's ordering rules, whether Raycast sends what is typed in its root search, whether any KRunner runner uses the network while typing, KDE shortcuts from .desktop files on current Plasma, Hyprland's classic `bind =` syntax on the current wiki (which now documents the Lua form), the .lnk hotkey limit on Windows, LaunchBar (its documentation didn't load), and Spotlight's interface for developers.

## Sources

Launchy 2.5: [plugin_interface.h](https://sources.debian.org/src/launchy/2.5-3/Plugin%20API/plugin_interface.h), [catalog.cpp](https://sources.debian.org/src/launchy/2.5-3/src/catalog.cpp). KRunner: [abstractrunner.h](https://invent.kde.org/frameworks/krunner/-/raw/master/src/abstractrunner.h), [org.kde.krunner1.xml](https://invent.kde.org/frameworks/krunner/-/raw/master/src/data/org.kde.krunner1.xml). GNOME: [org.gnome.ShellSearchProvider2.xml](https://gitlab.gnome.org/GNOME/gnome-shell/-/raw/main/data/dbus-interfaces/org.gnome.ShellSearchProvider2.xml), [search.js](https://gitlab.gnome.org/GNOME/gnome-shell/-/raw/main/js/ui/search.js). Albert: [include/albert](https://github.com/albertlauncher/albert/tree/main/include/albert). Ulauncher: [extensions](https://docs.ulauncher.io/en/stable/extensions/intro.html), [hotkey in Wayland](https://github.com/Ulauncher/Ulauncher/wiki/Hotkey-In-Wayland). rofi: [rofi-script.5](https://github.com/davatorium/rofi/blob/next/doc/rofi-script.5.markdown), [rofi.1](https://github.com/davatorium/rofi/blob/next/doc/rofi.1.markdown). Alfred: [Script Filter JSON](https://www.alfredapp.com/help/workflows/inputs/script-filter/json/), [universal actions](https://www.alfredapp.com/help/features/universal-actions/). Raycast: [manifest](https://developers.raycast.com/information/manifest), [action panel](https://developers.raycast.com/api-reference/user-interface/action-panel). Spotlight: [Siri Suggestions and privacy](https://www.apple.com/legal/privacy/data/en/siri-suggestions-search/). PowerToys Run: [documentation](https://learn.microsoft.com/en-us/windows/powertoys/run), [Wox.Plugin](https://github.com/microsoft/PowerToys/tree/main/src/modules/launcher/Wox.Plugin), [MainViewModel.cs](https://github.com/microsoft/PowerToys/blob/main/src/modules/launcher/PowerLauncher/ViewModel/MainViewModel.cs). Quicksilver: [concepts](https://qsapp.com/manual/getting-started/concepts-and-terminology/). fuzzel: [fuzzel.1](https://man.archlinux.org/man/fuzzel.1.en). anyrun: [repository](https://github.com/anyrun-org/anyrun). walker: [repository](https://github.com/abenz1267/walker).

Starting programs: [Desktop Entry Specification](http://specifications.freedesktop.org/desktop-entry/latest/), [systemd for desktop environments](https://systemd.io/DESKTOP_ENVIRONMENTS/), [xdg-activation-v1](https://wayland.app/protocols/xdg-activation-v1), [Windows application registration](https://learn.microsoft.com/en-us/windows/win32/shell/app-registration). Keys and places: [portal GlobalShortcuts](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.GlobalShortcuts.html), [RegisterHotKey](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-registerhotkey), [wlr-layer-shell](https://wayland.app/protocols/wlr-layer-shell-unstable-v1).

## As built

On branch `launcher`, December 27, 2026. Tried once each with made-up files: in a private headless sway 1.12 with software rendering, the page in headless Chromium 158 in a network of its own, and the portal key in a private Hyprland 0.57.2 on the built-in graphics. Nothing was tried on the user's desktop, on GNOME or KDE, or on Windows.

**The list of sources** (`lua/everything/sources.lua`). The search window (`everything/finder.lua`) takes a list of `Source` and no longer names any itself. Actions, recently opened things, files, and the program's own two switches are four sources built in `everything/program.lua`, where the window is opened; calculator, units and applications come from `everything/starting/main.lua`. Labels and scope words are data in `shipped.sources`. The page in a browser has actions, recent things, files and its open windows itself (`page/everything/start.js`), and asks the computer for calculator, units, notes and tasks (web.md, "Search").

| Design | Built | Differs |
|---|---|---|
| `open(tools)` on first use | yes; `tools` has `copy(text)` | an unavailable source is only said inside its scope; there is no list of sources to show it in |
| `scope`, `in:` | yes: "file notes", "in:files notes" | the scope isn't shown as a label in the field |
| `asked` "when named" | in the type; no source uses it yet | |
| `sends` | not built, as nothing that asks a server is | |
| `is_on` | not built: every source is on | |
| `default` action per type | not built: each source says what Enter does | so a result's other actions aren't offered either |
| Order: fit, use for this text, source | yes (`sources.fit`, `sources.rank`, `sources.chosen`) | with nothing typed, actions and recent things keep their old order, as `a73b444c073794419` asked |
| A status line for sources that look or failed | yes: a line under the field, "Still searching: Files" after 0.7 s, and "Applications: the desktop's menu can't be read: …" when a source says why it couldn't look (`ended(why)`) | tried with made-up sources only: no real one was slow or failed. The page has no timer for it, so it says failures but not "still searching". A source that can't be had on this computer is still only said inside its scope |
| First part only, more on scroll | not built | the files source has its own limits; names are now limited per rank |

**What was chosen** is kept in `open.json` under `chosen`: for at most 200 typed texts, and at most 1,000 things for any text. Lists that replace the sources (clipboard history, window switching) aren't counted.

**Readings** (`lua/readings/`): `Reading` is `read(text) -> answers`, a function that only computes. The design's Offer and Thing aren't there, because nothing built needs them: no source is slow or far. `calculation.lua` and `units.lua` are loaded when a text is first read.

**Sources with a `Findable`: none was connected.** "Only needs a place in the list" in section 2 was wrong. Games, mail, calendars, people and the rest have a Findable, but none has an address that the windows can reach (`begins` in `start.lua` has only the opener for folders), a Way to show it, or an account or folder that somebody set. Each needs those first. The app's own open windows needed nothing: a found file that is open goes to its window.

**Summoning.**
- A second start of `bin/everything` took 69 to 78 ms until it returned (LuaJIT alone starts in 4 to 6 ms), nearly all of it loading the system module. Now a start looks for the running instance with the C library alone (`linux/calling.lua`), after it has written what is to be opened: 14 to 18 ms without a path, 25 to 33 ms with one (94 before). `state=`, `web=` and `change=` take the long way.
- It now closes the search window if that is open.
- "Open search with a key from anywhere" in the search window turns on following `keys.keys` (`sys.keys`, the portal). The preferred key is Super+Space. If the desktop gives a key, a message says how it's pressed; otherwise it says which command to set a key for. Nothing is written into any desktop's settings.
- **On Hyprland** the message has the line in both forms, as Hyprland reads `hyprland.lua` from 0.55 and no `hyprland.conf` from 0.57: `hl.bind("SUPER + space", hl.dsp.exec_cmd("…/bin/everything"))` and `bind = SUPER, space, exec, …/bin/everything`.
- **The portal, tried in a private Hyprland 0.57.2** with xdg-desktop-portal 1.22.1 and xdg-desktop-portal-hyprland 1.5.0 on a bus of its own:
  - Without an application entry `everything.desktop` the portal refuses: "An app id is required". Nothing installs that entry today (questions.md, "An application entry for the app"), so on a real desktop the app falls back to the message with the command. The reason is in the log.
  - With a made-up `everything.desktop` in the private home, the shortcut is registered as `everything:find`. Hyprland's `hl.dsp.global("everything:find")` opened the search, and closed it the second time.
  - Hyprland assigns no key itself, so the app still shows the line to write. The line with `exec_cmd` works whether or not the app runs; one with `hl.dsp.global` only while it does.
  - The key itself wasn't pressed: the typing tool's Super didn't trigger Hyprland's bind, so the dispatcher was called with `hyprctl`.
- The search window still opens as an ordinary window. Opening it pinned isn't built.

**Staying without windows:** "Keep running when all windows are closed" in the search window, off by default, kept in the settings. With it, the main loop waits instead of ending, and "Quit" ends it. Tried: all windows closed, the process stayed, a second start brought up search, Quit ended it. Starting at login isn't built. clipboard.md's setting of the same name should become this one.

**Applications** (`lua/applications/`): `Application` with `start`; `desktop_entries.lua` reads the menu's .desktop files (shared with the games' reader through `programs/desktop_entry.lua`); `starting.lua` runs one through `/bin/sh`, detached, in a systemd scope `app-everything-NAME-N.scope` where the user's systemd can be reached. The source (`everything/application_source.lua`) is the last one, gives nothing for an empty field, reads the list when first asked and keeps a trigram index of it (`finding.by_pieces`).
- Tried with one made-up entry that creates files in the trial's own folder: found by name and by keyword, started on Enter; an entry with `Terminal=true` wasn't listed. With `$HOME` and `;` in its quoted arguments, the files got exactly those names, and `%c` became the entry's name.
- **Who holds what.** `linux/apart.lua` can start any program as the user. Only `linux/system.lua` makes one, and hands it to `applications/on_linux.lua` and nowhere else. `sys.applications(folder_at)` gives the app the list of the menu's entries, each with a `start` of its own: whoever holds an `Application` can start that entry and nothing else, and nobody can pass a command, a path or arguments. What runs is what a `.desktop` file in the menu's folders names (or `systemd-run` with it); `Exec` is split and its field codes are expanded by the specification's rules in `programs/desktop_entry.lua`, each word one argument, and no shell is involved. The search window gets the applications source, and through it only `start` of entries. A second start of `bin/everything` and the key's message start nothing. The system module can run other programs in one more way, `sys.network.program` (for servers that are spoken with through their standard input and output, and ssh). Only `everything/start.lua` holds it, uses it for building the page, and hands out `prepare(told)`, which builds the page and takes no program, path or argument.
- **Standard outputs.** Where the user's systemd can be reached, it starts the program, as a service `app-everything-NAME-N.service` in `app.slice` with our environment and directory, and what the program writes is in the journal. The command line was tried by hand with a made-up command (the line it printed was in the journal); and from the app with a private user systemd (`systemd --user` with a runtime directory of its own, inside the trial's scope): a made-up entry ran as `app-everything-trial_speaker-N.service` in that systemd's `app.slice`, with its two arguments, the home folder as its directory and no activation token. Without systemd the app starts the program itself, and the program inherits the app's own standard outputs, as with any launcher: the journal or nothing where a desktop started the app, the terminal where a person did (tried: the line a made-up entry printed was in the app's own output). The C binding wasn't changed for this: it still opens files for a new program only for reading (c.md, "Files that lead into memory"). Opening exactly `/dev/null` for writing would need a new kind of claim in the binding's generator (none says that a text is one fixed text), which is a larger change than this rare case is worth unless somebody wants the outputs thrown away.
- Not tried: real applications, many entries.
- Not built: `DBusActivatable`, the activation token, the entry's `Actions`, entries in subfolders, Windows. "Open with" in the app registers the app with Windows' menus; it doesn't open a thing in another program, so an application isn't offered as another way to open a file yet.

**The message window** is now as high as its text (`everything/notice.lua`), by an estimate of the letters' width, so it can be a line too high.

**The page** was opened once after the change to `start.js`: empty field, "note", "file c", "in:nothing x" and "quit" gave what the app gives, with no error in the console. The offer "New text file" isn't in the page, as before.

**Staying, agreed with `a73b444c073794419`:** Quit always ends the process, and switching the setting off while no window is open ends it too, once the message about it is closed (tried).

**Known rough edges:** an answer's row says "Press Enter to copy" in its note, as there is no place for what Enter does.

### Our own things as sources: the pattern, and the first ones

`sources.found(findable, conditions, most, entry_of, add, ended)` asks anything that is a `finding.Findable` and turns what it finds into rows; `everything/typed_search.lua` makes the conditions of the typed text. A source of our own is that call plus three answers: what is asked, what a row says, and what Enter does.

| Source | What is asked | Enter | Where |
|---|---|---|---|
| Open windows | the program's list of windows, by name, for a typed text | goes to the window | `program.lua` |
| Recently opened | as before | opens it | `program.lua` |
| Notes | the notebooks of the folders that the person named (`notes/obsidian.lua`: Markdown files, Obsidian's vaults), by title, properties and text | opens the note's file in the text way | `everything/notes_source.lua`, wired in `start.lua` |

- An open thing is one row: the window's row has the key of its thing, so the row of the file or the recent thing doesn't come beside it. The same holds for a note and its file.
- **Naming a notebook:** with a folder in the front window, the search window has "Search this folder as notes" and "Stop searching this folder as notes". The folders are under `notebooks` in the settings. Nothing looks for notebooks by itself.
- Tried on a made-up folder with three notes: found by title ("pear"), by text ("varnish", in a subfolder, which the row names), Enter opened the file, and taking the folder away removed it from the settings.
- **Notes are found as the files they are.** The notes source asks the search that files have (`everything.looking`), with the notebook folders as its roots, and keeps the note files (`everything/note_files.lua` says which those are for each kind). No notebook is opened: `notes/kept.lua` reads, parses and keeps every note, which is what links and renaming need and a search doesn't (its header has the cost: 10,000 notes of 4 KB took over 20 s and 2 GB, and typed letters came late).
- **Names are found at once, texts where the folder has an index** (finding.md, "Indexed folders"). Naming a notebook doesn't index it: the message that names it says "By their names. Choose “Index this folder” to search their text, too." where there is no index. The index is on the disk, built and kept current outside the thread that takes keys.
- **Two searches run for each text:** by names to the end, with at most 20 rows for each kind of fit, so that the note that is called as the text is there however many others have the word; and in the indexed texts, stopped once 20 rows are listed. A file called as the text without its extension counts as the same (`looking.lua`'s rank 1), for files as well.
- **Kinds of notebooks:** a folder is a Markdown folder as Obsidian has it, a Logseq graph or a folder of Org files. The kind is found out when the folder is named (`logseq/config.edn` makes it a graph; files ending in `.org` and none in `.md` at its top make it Org) and written to its path under `notebooks` as `format`, where the person can correct it. A row is called as the file for Markdown, by Logseq's rule for file names (a day's page is called as its file, `2026_12_20`, not as Logseq writes the day), and as `#+title:` says for Org, read from the files of the rows shown.
- **Tasks in notes** are a source of their own (`everything/task_source.lua`, scope words "task", "tasks", "todo"): the unfinished tasks whose own text has the typed words, from the first 30 note files that the search finds, which are read and parsed for it and not kept. Enter opens the note. Without an index only notes whose names have the words are found, so a task is found by its own words only where the folder is indexed.
- Tried with made-up folders, without an index: a Logseq page (its copy in `logseq/bak` left out), an Org note under its `#+title:`, a Markdown note, tasks of the notes found (TODO and LATER, check boxes; DONE left out), "task rhu" listing only tasks. With an index: notes by words in their text, tasks by their own words, a note written while the app ran found by its text seconds later, and the one note called "zephyr" first among 800 that begin so.
- **Measured** with made-up notes of 4 KB each on 4 cores. The app alone holds 70 MB.

  | Notebook | Without an index: names | With an index: first rows | Search by names ended | App's memory after searches | Index on disk, built in |
  |---|---|---|---|---|---|
  | 1,000 Markdown (4 MB) | 0.2 s | 4 ms | 0.2 s | 80 MB | 6 MB, 13 s |
  | 10,000 Markdown (40 MB) | 0.5 s | 30 to 150 ms | 0.6 to 0.9 s | 100 MB, and 30 MB in helper processes | 50 MB, 60 s |
  | 10,000 Logseq | 0.6 s | 70 ms | 0.7 s | not measured alone | 50 MB, 53 s |
  | 10,000 Org | 0.6 s | 120 to 140 ms | 0.8 s | not measured alone | 50 MB, 52 s |

  That was with names listed anew for every search, which the next point replaced.
- **Names are known, not listed for every search** (`looking.lua`'s option `names`). Where a folder has an index that is whole, the index answers for names: it gives the paths that have a word, which are ranked, and only the best are looked at on the disk. Where it has none, `everything/known_names.lua` lists the names once and keeps them in memory, and a search is one pass over them. They're kept current by the folders' change times: a look every 2 s at most, while somebody searches, lists the folders that have folders in them and those that changed. Measured with made-up notes, 200 in a folder:

  | Files | Without an index: names known after | then a search by names ends in | With an index: a search by names ends in |
  |---|---|---|---|
  | 10,000 | under 1.7 s | 5 to 25 ms | 60 to 130 ms |
  | 100,000 | 6 s | 7 to 31 ms | not measured |

  The names are listed when the search window opens, and a search that comes while they're being listed waits for them: walking the folder beside the listing listed it twice at once. What the app holds after a first listing is the most that Lua held at once during it, which the system doesn't get back (traced: Lua's heap went to 100 MB and fell to 38 MB, 10 MB more than before the search; the process stayed at its peak). With one listing instead of two, and the collector told to keep closer while names are listed (`known_names`' `listing`): 23 MB more than at the start after searching in 10,000 files (60 before), 45 MB more with 100,000 (95 to 105 before). Listing through something that gives names only, not an entry with its functions for each file, would take most of the rest; not built.
  A `.gitignore` that says something else than before lists everything in its folder again (`left_out`'s `rules`): tried with one written new, one in a folder further in, and one emptied in place; each time the next search had the files it now ignores gone and the others back. Tried while the app ran, with and without an index: a new file, a new folder with a file, a renamed file and a removed one were found or gone at the next search.
- **Building an index took the app's own process:** for 10,000 notes it used 15 to 17 s of processor time, and the index's own work was about 3.4 s of it: 7.7 s went to the front window, which computes its controls on every turn of the main loop (`ui/beside.lua`), and 3.8 s to the loop's own waiting; helper messages turn the loop thousands of times. `disk.path_of` now keeps its last answers, which took 15 s to 10 s. `a73b444c073794419` limits the controls to once in 16 ms on its branch; not measured here yet. For 100,000 notes (391 MB): 678 s until the index of 495 MB was whole, 113 s of processor time in the app's own process (about a third of it the index's own work), at most 129 MB held. The 570 MB seen once didn't come again. With the controls limited to once in 16 ms it was 9 s for 10,000 notes.
- **An index is now kept up to date in the process that writes it** (`finding/keeping.lua`, `everything/index_start.lua`, finding.md "Indexed folders"). The app starts it, is told its state at most every 250 ms, and searches as before. Measured with the same notes: 10,000 notes, 1 s of the app's processor time while the index was built (9 s before) and about 35 s until it was whole; 100,000 notes, 4 s (113 s before), 615 s until whole (678 s before), the helper used 429 s of processor time and at most 38 MB. Then the helper's own time, profiled: nearly all of it was SQLite, and most of that one statement. Each put asked which texts of the thing were unread with `where thing = ?`, and `unread` had no index that begins with the thing, so every put read the whole table: the work grew with the square of the notes. With that index (`of_thing`, added to files that exist when they're opened) and texts read and put up to 256 things or 1 MB at a time: 100,000 notes whole after 352 s (615 s), 217 s of the helper's processor time (429 s); 10,000 notes after about 27 s (35 s), 15 s (20 s). Batching alone gave the 10,000 their gain and nothing at 100,000. Half of what is left at 100,000 is in commits (115 s); a larger page cache and checkpointing the log less often were tried at 10,000 and changed nothing, so neither is in. From the copy that the app runs from: the helper is started from the copy, is gone with the app after TERM and after KILL, and "Restart to update" left none behind: the new app had one helper, and searched the index. Tried: text and name searches during and after the build, a new, a renamed and a removed note found at the next search, the helper ended by hand (the app said so, started it again, and a note written meanwhile was found), the app started again on the index, and "Remove" in the window of indexed folders. Windows has the same code and wasn't run.
- **The index is larger than the text because it holds the text again:** of the 49.6 MB for 10,000 notes (40 MB), 40 MB are `records`, the folded text of each thing, which a search needs to check words that follow each other without reading the file; the word lists themselves (`postings`) are 3.4 MB. A third of the 40 MB is empty room in the pages, because each of these made-up notes folds to 2.6 KB and two don't fit a page of 4 KB; notes of mixed lengths fill pages better.
- **A Logseq day page is called as the graph says:** when the folder is named, the formats are read from `logseq/config.edn` and kept beside it (`journal_title_format` and the like). Tried with the usual format ("Dec 20th, 2026") and with one of its own in another folder ("Monday, 21.12.2026"). 
- **A note is found by what it's called** where that isn't its file's name: a Logseq page (a day page by the graph's format, others by Logseq's rule for file names) and an Org file with `#+title:`. The titles are kept with the names (`known_names`' `titled`, `note_files.titled`): Logseq's are worked out from the name, Org's are read from each file once, at most 1 MB of it, and again when the file changed; a folder with Org files whose time didn't change is listed again every 30 s, since a file changed in place doesn't change its folder's time: tried with 5,000 Org files, where the first search read all heads (rows after about 6 s, 2 s of the app's processor time), and a title written in place wasn't found 3 s later and was after 30 s. Eight more searches over 24 s cost 3 s of the app's processor time there, which is more than names alone cost and wasn't looked into. Such a notebook's names are kept in memory also when it has an index. Tried: "dec 20" found the day page of 2026_12_20.md, "pangolin review" an Org file called q3.org, a title written into another Org file was found 2.5 s later, and the same in the Org folder once it was indexed. Not there: in a shared notebook in the page, which searches without kept names; and a text whose words are partly in the name and partly in the title. The row that a note shares with its file shows the note's title (`replaces` on its item): seen with "q3" giving "Quarterly Pangolin Review".
- **An index offer that is refused:** "Index this folder" on a folder under /tmp asked "This folder may be on another computer or an encrypted disk. The index would keep a readable copy of its texts on this computer." with Index and Cancel. Escape closed it, nothing was written (no setting, no index), and the folder's menu offered it again.
- **The status line and the list:** rows were drawn where they belonged one layout before when the line appeared or went. Repaired by `a73b444c073794419` in `ui/tree.lua` on its branch.
- **With no window open, the search offers only "Quit"** besides what is typed for. The clipboard history and the program's other actions run in a window (`copies.lua`, `thing_window.lua`), so the launcher can't reach them when all is closed.
- **Copies while no window is open** (asked by `a60484ead01c5c27b`): with "Keep running" on, copies from other programs switched on and all windows closed, a text copied with `wl-copy` was in the clipboard history afterwards.

What each further one costs, from the app's own code:

| Source | Cost | Why |
|---|---|---|
| Joplin, Notion | medium, and they ask a server | an address and a secret to keep; nothing is built for keeping secrets of a source |
| Agent sessions | small for a row that opens the session's folder; large for showing the session | `agent_sessions.findable` over saved sessions exists; no way shows a session |
| People, calendars | medium each | something to ask is a file or folder the person names, as with notes; a way to show a person or an event is missing, and without one Enter can only open the file as text |
| Games | medium | libraries exist; `games/running.lua` starts them through the general way to run programs, which would have to become as narrow as the applications' first |
| Marks, money, cards to learn | medium each | each needs what it's kept in named, and a way to show one |
| Feeds, mail, chats | large | accounts, secrets, a server, and ways to show them; chats have no Findable |

### What each of our own sources needs before it can be found

Each has a `finding.Findable`, so asking it is one function. What is missing is the same three things nearly everywhere, and none is built for any of them:

1. **Something to ask**: an account, a folder or a file that the person has set, and code in `start.lua` that makes the library's object from it. Today `start.lua` makes none of these.
2. **An address** that a window can reach (`begins` in `start.lua` has only the opener for files and folders), with carried types (`*_carried.lua`) so that a page in a browser can reach it too.
3. **A Way** to show one result when it's picked (`everything/ways/` has data, film, folder, metadata, picture, table, text, unknown).

| Source | Has | Needs |
|---|---|---|
| Games (`games/`) | Findable over a library; libraries for Steam, desktop entries and others; `launch` | 1 (which libraries), 2, and what Enter does: start it, which needs no Way |
| Mail (`mails/`) | Findable per mailbox; carried types | 1 (accounts and their secrets), a Way for a message; asks a server, so `sends` and the person's yes first |
| Chats (`chats/`) | carried types; no Findable | a Findable, then as mail |
| Calendars (`calendars/`) | Findable over a period | 1, 2, 3; a period to search in when none is typed |
| People (`people/`) | Findable per address book | 1, 2, 3 |
| Tasks (`tasks/`) | Findable per list | 1, 2, 3 |
| Notes (`notes/`) | a notebook is a Findable | 1 (which folder is a notebook), 2; the text Way can show a note |
| Feeds (`feeds/`) | Findable per feed | 1, 2, 3; fetching asks a server |
| Money (`money/`) | Findable per account | 1, 2, 3 |
| Cards to learn (`learning/`) | a deck is a Findable | 1, 2, 3 |
| Marks (`marks/`) | a shelf is a Findable | 1, 2; picking one opens the thing it's about |
| Agent sessions (`agent_sessions/`) | Findable over saved sessions | 2, 3; where they are saved is known |
| Boards (`boards/`) | no Findable | all of it |

The shortest way to a first one is notes or agent sessions: both are files on this computer, and need no account and no server.
