# Another program asks the person through the app

A design, built on Linux as the paragraphs "As built" say. The user's words: "a way for e.g. claude code to surface things to me? files etc? what about e.g a way for claude code to use this
'everything' to show me an editor which i can send and when i press accept or whatever it returns to claude code with e.g. image path or file path or text content
epending on e.g. length". Asked whether the app should decide what comes back, they said "probably not :)". Asked whether surfacing means a window or also a list of
things waiting with notifications, they said "ya", read here as both.

Everything else below is the designer's, not the user's. Marks: [C] read in the code, [I] inferred, not tried.

## What it is

Nothing here is about Claude Code. A program that wants something from the person is the same case whether it's an agent, `git commit` calling `$EDITOR`, or a
script. And it's not a new kind of thing in the app:

- **Asking is an action with needs whose result goes back to whoever started it.** Actions and their needs exist; the Ask shows a need beside a window [C:
  `actions/action.lua`, `resource_window.lua`]. `pdog do ACTION` starts one from outside [C: `pdog/open_requests.lua`]. What's missing is the way back.
- **What is asked about is a thing in its ordinary window.** A text is edited where texts are edited, a picture where pictures are. No kind of thing gets a window or a
  start command of its own (docs/settled.md), so there is no "prompt window".
- **Something new is a draft.** A thing that has no place yet exists for screenshots [C: docs/capture.md, "As built"]. "Write me a text" and "draw on a screenshot"
  begin as one.

So three things are added: a result for `do`, two actions (`show`, `ask`), and a place where open asks are listed.

## The command

`do` gets one general rule: **it prints the action's result and ends when the action has finished.** Actions without a result finish at once, as today.

    pdog do show PATH                    show this to the person; doesn't wait
    pdog do ask PATH                     wait until the person accepts or gives up
    pdog do ask '{"new": "text"}'        nothing is handed: the person makes it
    … | pdog do ask '{"name": "reply.md"}'      the thing is the standard input

The arguments are the action's needs as one JSON object, as `do` has them now. One shorthand: an argument that isn't a JSON object is a path and fills the need
`thing`. That's what makes `EDITOR="pdog do ask"` work, since such callers append a path.

| Need | Means | If left out |
|---|---|---|
| `thing` | a path | the standard input if it isn't a terminal; else something new |
| `new` | `"text"`, `"picture"`, `"screenshot"`: what the person makes | `"text"` |
| `name` | what a thing from the standard input or a new one is called; its ending says how it opens | `Untitled.txt`, `Screenshot ….png` |
| `question` | one line shown with the window, in the caller's words | none |
| `returns` | `"path"` or `"content"` | `"path"` |

The caller says what comes back; the app never decides by length.

**What is printed** on standard output when the person accepts:

- `returns: "path"`: the path and a newline. For a path that was handed in, it's that path, and the changes are saved into it first. For something new or from the
  standard input, it's the path of the draft's file (question 3).
- `returns: "content"`: the bytes of the thing as accepted, nothing else. For a picture that's the PNG.

Nothing is printed otherwise. Messages for a human go to standard error.

| Exit status | Ending |
|---|---|
| 0 | the person accepted; also an action that asks nothing and is done |
| 1 | the person gave up |
| 2 | the person closed the window without answering: what is printed is the thing as it then was |
| 3 | the app ended, or couldn't be started or reached, before there was an answer |
| 4 | the command was wrong: no such action, arguments that aren't its needs, a path in a folder that doesn't exist, or for `show` a path that doesn't. Why is on standard error |

What closing the window does is a need of `ask`, `closing`: `"ends"` (the usual: status 2), `"waits"` (the ask stays in the list), `"accepts"` or `"gives up"`. The
user: "it can return the path BUT also make it clear that it was closed instead of saved. and/or configurable what closing would do".

**When the app ends meanwhile,** the caller gets 3 (above). What the person had typed isn't lost: it's unsaved changes of a file, or a draft, and both are restored [C]. The ask
itself is over; a restart doesn't revive it, because nobody is waiting.

**When the caller is killed meanwhile,** the window stays and the controls for answering go; the line beside it says that whoever asked is gone. The person's work
is theirs to keep or delete.

**How the answer travels.** Today a start writes a file into a directory that only this user can use and signals the running instance; the signal carries nothing
[C]. That can't carry an answer back or notice that either side died. A waiting `do` instead connects to a Unix socket in that same directory and keeps the connection
open: the answer comes back over it, and a closed connection tells each side that the other is gone. Starts that don't wait stay as they are.

As built (step 1): the action itself still travels as a file, with a ticket; the caller then connects to `asked/answer.socket` in the state folder and sends the
ticket, and the answer is the status, a newline and what to print (`linux/request_socket.lua`, `pdog/startup/action_results.lua`). That keeps one way in, and an action
that came with a start is still done before the windows of the last run return. If no instance runs, `do` starts one that doesn't end with the caller (`setsid`),
and waits for it.

**When the app ends before the caller has connected** (`quit` does that, as it's carried out at once): before the app stops listening, it answers everybody who is connected, and leaves the
result of every other action that it took as `asked/TICKET.result`. An action without a result by then gets status 3. Once the file with its action is gone, a caller therefore looks once:
the app either still listens or has left the result, and with neither it was killed (status 3). Nobody waits for the other side, so a killed caller holds nothing up; a result that nobody
fetched is removed by a start a day later. An app that is ending takes only `quit`. Every other action stays for the next instance, which its caller starts.

As built (step 2): `show` and `ask` are in `general_actions` (`pdog/program.lua`), and the open asks are in `pdog/external_questions.lua`, by the thing's path. The caller's side is
`pdog/startup/run_action.lua`.

- **Paths** are made absolute by the caller, which knows its working directory. **The standard input** is read by the caller if no `thing` and no `new` is given and it's neither a terminal nor
  `/dev/null`, and handed over as a file beside the action's.
- **Accepting** writes what isn't saved into the thing's own file and then answers. A text is saved as `save` does. A draft picture has no file that `save` writes, so the PNG that it would give
  another program is written into the draft's file, and what its window kept of crop and drawing is forgotten. A view that can't save without asking (a table, a picture that has a file
  and would lose data) says "save or discard the changes first".
- **Closing** with `"ends"` answers 2 with the file as it is: what was typed and not saved isn't in it, and stays as unsaved changes. `"accepts"` saves first, and answers 2 if that fails.
- **One ask per thing:** a second one for the same path gets 4 while the first waits.
- **A new picture** is white, 1280 by 720.
- `do` with `state=DIR` waits too, and starts its instance with that folder. A start whose instance never listened takes its action back, so the next start doesn't run it. An instance
  that was ending when it was told has taken nothing: the caller sees that the action's file is still there and goes on with the next instance.
- **Everything opens for reading** (docs/program.md), so an `ask` turns on Edit once the window is there (`begin_typing` in `pdog/resource_window.lua`), since being
  asked is being asked to write. A `show` opens it as usual. The window remembers how it was, as always, so the file opens that way the next time too.
- **A path where nothing is** (its folder must exist): an empty text opens as a draft with the path's name, and nothing is created. Accepting writes it at the path, drops the draft and
  answers with the path. Closed or given up, there is no file; closed, the draft stays in the app. `show` refuses such a path.
- **A file that is asked about opens as if for the first time,** with the cursor at the start and not where it was: the asker may have written it anew, as `git commit` does with its
  message file. Only if something typed into it is still unsaved, it opens as it was.
- **As `$EDITOR`:** `export EDITOR="$HOME/…/bin/pdog do ask"` in the shell's profile. The program adds the path. Ctrl+Enter or "Accept" is the editor's save and quit; closing
  the window answers 2, which `git commit` takes as a failed editor and aborts. So that closing the window accepts instead, the needs come before the path, quoted for the shell that
  runs the editor: `export EDITOR="$HOME/…/bin/pdog do ask '{\"closing\":\"accepts\"}'"`. The path, as it's the result, is printed on the standard output, where `git` shows it.

As built (step 3): the row is a control beside the window (`ask` in `pdog/resource_window.lua`, drawn by `pdog/desktop_presentation.lua`), first at the bottom left and always
visible while the ask is open: "*program*, in *folder*, asks", the question, and the buttons "Accept" and "Give up", or "Send" and "Don't send" for something new (`"new"`) that was made for the ask. Both are also actions of the window (`accept_ask`,
`give_up_ask`; `send_ask`, `not_send_ask`), so
they're in the search and can have keys; Accept and Send have Ctrl+Enter. Escape and Enter don't answer, unlike the design above: Escape closes too many other things first, and Enter types.
After either answer the window closes.

- **Who asks** (`pdog/startup/question_dependencies.lua`): the process at the other end of the socket (`SO_PEERCRED`) is the start that waits, so the name is that of the process that started it
  (`/proc/…/stat`, `comm`), passing over shells that run a command line (`sh -c`), as `git` starts an editor through one. The folder is where the start works (`/proc/…/cwd`). Wrappers
  such as `env`, `sudo` or `timeout` aren't passed over. If nothing can be read: "Another program asks".
- **A killed caller:** the row says "*program* asked and is gone" and has no buttons; the window and what was typed stay.
- **`show`** has the row "*program* shows this" with the question as its line, and no buttons.

As built (step 4):

- **The list** is the action "Waiting for you" (`waiting`), which opens the search window with only these rows, like the clipboard history: the name of the thing, who asks, the
  question, since when, the oldest first. Enter brings the window (or opens one, if it was closed with `"closing": "waits"`). It isn't a folder like the shelf: there is nothing in
  it to move, copy or delete. It has no key by default.
- **The search** has the same rows as a source of its own, "Waiting for you" (`asks` or `asked` before the words limits it to them), found by the thing's name, the program or
  the question. Such a row replaces the row of the thing's open window.
- **The notification** (`pdog/ask_notices.lua`, through `notifications/desktop.lua` on the session bus) comes one second after an ask began, if its window hasn't been in front
  by then; with Pandora's Glass as the program, the row's line as the title, and the question and the thing's name as the text. A click on it brings the window. It's closed when the ask is
  answered, when the caller is gone, when the window has been in front, and when the app ends. Each ask is told once. A `show` is in the list until its window has been in front, and
  has no notification. Without a session bus or a program that shows notifications, nothing is told, and the list still has it.
- A window that the app opens gets the focus or not as the compositor decides; the app only doesn't ask for it.

## What the person sees

- **The window** is the thing's own: the path's file, or a draft. A text opens ready to type; a picture opens in Edit, as a screenshot does now [C].
- **Beside it, the Ask's controls** [C: the same row that holds the name field of "Save as…"]: the line "*program* asks" with the caller's question under it, a
  button that accepts and one that gives up. Accept is the action `apply` (Ctrl+E, Enter where Enter doesn't type) and giving up is `cancel` (Escape), both bound
  already [C], so nothing new is learned.
- **Who asks is the app's finding, not the caller's claim.** From the socket the app has the caller's process id, and from that its program and working
  directory [I]: "claude, in ~/git/x, asks". The question is shown as the caller's words, apart from that line.
- **Closing the window is neither answer.** The ask stays in the list below, as closing loses nothing anywhere else in the app (question 1).
- **`show`** opens the window with the same "*program* shows this" line and no buttons. It doesn't wait, and the caller learns nothing about it afterwards.
- **Focus.** The window comes to the front only if the caller passed on the desktop's activation token (a terminal usually has one to give [I]). Without it, it opens
  behind and the person hears of it as below.

## Things waiting for the person

- **One list:** a place like the shelf and the clipboard history, "Waiting for you", with each open ask as a row: who, the question, the thing, since when. Opening a
  row brings its window. The search lists them too, as it lists open windows and drafts [C]. A `show` is in the list until its window has been in front once.
- **How they hear of it:** through `notifications/notifier.lua` [C], whose desktop implementation shows the system's notifications and whose `ntfy` one reaches a
  phone [C, not read further]. Text: who asks and the question. Clicking opens the window. It's taken away when the ask is answered or the caller is gone: on the
  desktop by stopping the running `show`, which closes the notification; `take_back` is only for one that was handed on to where nobody says what became of it, such
  as a phone. No notification when the window came to the front by itself.
- `lua/agent_sessions/waiting_notifications.lua` already uses notifications for agents that wait [C: it names them, not read]. Whether that becomes a caller of this is for whoever
  owns it.

## Authority

The app's rule is that code only has what it's handed. A caller on the command line is the person's own program: it can already read their files and start
programs, so this is not a wall against it. It's a statement of what the *app* does for it.

Through `ask` and `show` a caller may:
- put one thing in front of the person, with one line of its own words;
- learn one of three things about its own ask: accepted (with the thing), given up, or the app is gone.

It may not, through this:
- read anything else: no other window, no clipboard history, no list of what is open or waiting, no screenshot that the person didn't accept;
- answer for the person, or learn why they gave up or how long they looked;
- make the app write anywhere but the path it handed in, and only on accept;
- name itself: the "who asks" line is not an argument.

`do` as a whole runs any action that needs no window, and that stays: quitting, opening the shelf, taking a screenshot. None of them returns anything to the caller.
`ask` with `"new": "screenshot"` is the only way a picture of the screen goes back, and it goes back only when the person presses accept on what they see.

**A caller inside a sandbox** can't reach the directory or the socket, and shouldn't. It would need the same two functions offered where sandboxes are let through:
over D-Bus, behind a portal, with the thing handed as a file descriptor and the caller's identity taken from the portal, not from a process id. That's the serving
side that docs/capture.md plans for the file chooser (its steps 6 to 8). Not designed here.

## For the user to decide

1. **Closing the window of an ask.** Answered: it ends the ask with a status of its own, and a need says otherwise (above).
2. **What accept and give up are called.** The user said "send" and "accept or whatever". *I'd take* "Send" and "Don't send" for something new, "Done" and "Give up"
   for a file that was handed in, and not let the caller choose the words, so that a button always means the same.
3. **Where something new lives after it was sent.** The user: "up to u!". Taken: it stays a draft in the app's state, the path of its file is what the caller gets, and it's forgotten
   like any draft (today: never by itself; docs/questions.md). The other choice is a file in the caller's working directory, which leaves files behind.
4. **`"content"` for a long text.** The user's "depending on e.g. length" could mean that the caller wants a path above some size. *I'd take:* the caller says
   `"path"` or `"content"` and nothing in between; a caller that cares about length asks for the path and looks.
5. **May a window come to the front by itself** when the caller has no token to give? The user: "up to u." Taken: no. A notification and the list.
6. **Notifications for `show`.** *I'd take:* none unless the caller asks with a need `"notify": true`; an agent that shows ten files shouldn't ring ten times.
   Built: none; the need `notify` isn't built.
7. **Several things in one ask** ("look at these three files, then accept"). *I'd take:* not now; one ask, one thing.
8. **A thing that only the person may see** and the caller may not get back, such as a question with choices but no thing. *I'd take:* later, as a need with
   choices, which the Ask can show already [C].
9. **The name of the actions.** *I'd take* `ask` and `show`. `ask` also stands for the Ask in the code; `edit` is taken by turning Edit on in a window.

## Order of building

1. `do` prints a result and waits: the socket, the exit statuses, both sides noticing that the other is gone.
2. `ask` for a path, with the row beside the window. From here `$EDITOR` works.
3. The standard input and something new, on drafts; `returns`.
4. `show`.
5. The list, the search source, notifications.

## Not verified

Whether the caller's program and directory can be read from the socket on every system the app runs on (Linux: yes by peer credentials [I]; Windows and macOS not
looked at). Whether terminals pass an activation token to what they start. What `ntfy.lua` and `agent_sessions/waiting_notifications.lua` do beyond their first lines. How long
the start of a waiting `do` takes; a cold start through `do` took 266 ms to a finished screenshot in the trial box.
