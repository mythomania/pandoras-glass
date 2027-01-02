# Another program asks the person through the app

The user: "a way for e.g. claude code to surface things to me? files etc? what about e.g a way for claude code to use this
'everything' to show me an editor which i can send and when i press accept or whatever it returns to claude code with e.g. image path or file path or text content
epending on e.g. length". Asked whether the app should decide what comes back, they said "probably not :)". Asked whether surfacing means a window or also a list of
things waiting with notifications, they said "ya", read here as both.

Everything else here was decided by agents, unless it quotes the user. Built on Linux only.

## Design

Nothing is specific to Claude Code: an agent, `git commit` calling `$EDITOR` and a script are the same case.

- **Asking is an action whose result goes back to the program that started it.** `pdog do` prints an action's result and ends when the action has finished.
- **The thing is opened in its ordinary window.** There is no prompt window ([settled.md](settled.md)). Something new, and standard input, become drafts.
- **The caller says what comes back** (path or content). The app never decides by length.

## The command

    pdog do show PATH                          show this to the person; doesn't wait
    pdog do ask PATH                           wait until the person accepts or gives up
    pdog do ask '{"new": "text"}'              the person makes something new
    … | pdog do ask '{"name": "reply.md"}'     the thing is the standard input

The argument is one JSON object; an argument that isn't one is the path (`thing`), which is what lets the command serve as `$EDITOR`.

| Field | Means | Default |
|---|---|---|
| `thing` | a path | standard input if it isn't a terminal; else something new |
| `new` | `"text"`, `"picture"` or `"screenshot"` | `"text"` |
| `name` | the name of a new thing or of standard input; its ending says how it opens | `Untitled.txt`, `Untitled.png` |
| `question` | one line shown with the window | none |
| `returns` (`ask` only) | `"path"` or `"content"` | `"path"` |
| `closing` (`ask` only) | what closing the window does: `"ends"`, `"waits"`, `"accepts"` or `"gives up"` | `"ends"` |

On accept, the changes are saved and the path (with a newline) or the content is printed. The path of something new or of standard input is the draft's file, except for a screenshot, which is given as a PNG file in the cache folder.

| Exit status | Meaning |
|---|---|
| 0 | accepted; or an action that asks nothing is done |
| 1 | gave up |
| 2 | the window was closed without an answer; the thing as saved is printed |
| 3 | the app ended, or couldn't be started or reached |
| 4 | the command was wrong; the reason is on standard error |

About closing, the user: "it can return the path BUT also make it clear that it was closed instead of saved. and/or configurable what closing would do". With
`"ends"`, what was typed and not saved stays as unsaved changes. With `"accepts"` it is saved; if that fails, the status is 2.

As `git`'s editor: `export EDITOR="$HOME/…/bin/pdog do ask"`. Closing the window gives status 2, which `git commit` treats as a failed editor and aborts. To accept
on closing instead: `export EDITOR="$HOME/…/bin/pdog do ask '{\"closing\":\"accepts\"}'"`.

## Behavior and reasons

- A path where nothing is (in a folder that exists) opens as an empty draft, which is written there on accept, as editors do.
- One ask per path: a second gets status 4.
- The action travels as a file, like paths to open, and the caller then waits on a Unix socket for the answer. A signal can't carry an answer or show that either
  side died, and the file keeps one way in: an action that came with a start is done before the last run's windows return.
- A restart doesn't bring an ask back, as nobody waits for it. What was typed is kept as unsaved changes or as a draft.
- If the caller dies, the window and the text stay, the buttons go, and the window says the program has exited.
- **Buttons:** "Accept" and "Give up" for a file or text handed in, "Send" and "Don't send" for something new. The caller can't choose the words, so a button always
  means the same. Ctrl+Enter accepts. No key gives up: Escape closes too many other things first, and Enter types.
- The window comes to the front only if the caller passed on the desktop's activation token (`XDG_ACTIVATION_TOKEN`). On this the user said "up to u."
  Otherwise a notification (after a second, not for `show`) and the list tell the person.
- **The list** "Waiting for you" (action `waiting`, no key) is in the search window, and the search finds the same rows. It isn't a folder like the shelf: there is
  nothing in it to move or delete.
- Something new stays a draft after it was sent, rather than leaving a file in the caller's folder (the user: "up to u!").

## What a caller is allowed

A program run by the person can already read their files and start programs, so this isn't a barrier against it; it limits what the app does for it. A caller may
put one thing in front of the person with one line of its own, and learns only the outcome of its own ask. It may not read anything else (other windows, clipboard
history, what is open or waiting, a screenshot that wasn't accepted), answer for the person, make the app write anywhere but the path it handed in, or name
itself: the app finds out who asks from the socket's peer process. Shells running a command line are skipped, so that the program behind them is named; wrappers
such as `env`, `sudo` or `timeout` aren't skipped.

A sandboxed caller can't reach the socket, and shouldn't. It would need the same two actions over D-Bus behind a portal, with the thing passed as a file descriptor
and the caller identified by the portal ([capture.md](capture.md) plans that side for the file chooser).

## Not built

- Windows and macOS.
- Sandboxed callers (above).
- Proposed, not asked for: a field `notify` so that a `show` can notify; several things in one ask; a question with choices and no thing.

Not checked: whether terminals pass an activation token on to the programs they start.
