# Terminals

The user asked: "would/could we be managing and wrapping tuis". So a program that needs a terminal runs in one of ours, goes on when nobody looks, and can be
used by code. How interfaces are made here in general is in `interfaces.md`. **[T]** is tried, **[C]** concluded.

## The parts

```
 whoever uses it: terminals.part (a part of the UI), terminals.using (code)
        │ terminals.terminal: Terminals, Terminal
 terminals.reaching ── a socket ── terminals.serving, in a process of its own      terminals.tmux
                                     │ terminals.kept: Terminals, too
                                     ├─ terminals.screen           what the program writes becomes rows, a history, answers
                                     └─ linux.terminal_programs    its other side: a pseudo terminal of this computer
```

- **`terminals.screen` knows nothing of processes, windows or the network.** Bytes go in, and out come rows, answers and what the program asks for.
- **The state is where the program is, not where somebody looks.** The process that keeps the terminals answers what programs ask, once, also when nobody looks or three do. Those who
  look get rows, not the program's bytes.
- **There is no terminal program.** `terminals.part` is given a Terminal and shows it, wherever somebody puts it: in `ui.shown` by the same hook as a document, or as an element. It opens no window, has no
  tabs, title or settings, and does nothing outside of itself. It says what happened: rang, a notice, a command or the program has ended, it waits for a command or a password, wants to copy or to open a
  link, or pasting would run lines. Which program runs and what stands beside it is up to whoever uses it.

- **Ctrl+F looks through all that is shown, also what scrolled away**, by the same interface as in documents (`ui.search`). While somebody searches, the screen stands still. A program that has all of the screen, such as vim, gets Ctrl+F
  itself, as only it knows what it doesn't show. In a shell the key is lost to the shell, which moves a letter on with it. **Open for the user.**

## The emulator is our own, not a library

Measured with esctest2 (640 cases, the same options for all) and by speed (MB/s for plain, colored, Unicode and full screen output):

| | passed | known bugs of xterm's | failed | speed |
|---|---|---|---|---|
| ours | 518 | 46 | 76, left out on purpose | 4, 14, 4, 7 |
| libvterm-neovim 0.3.3 | 303 | 44 | 293 | 8, 43, 33, 58 |
| libghostty-vt 0.1.0-unstable | 256 | 45 | 339 | 124, 65, 34, 121 |
| xterm 412 itself | 428 | 41 | 171 | |

Of random sequences, about 1 % leave another screen than xterm does. The libraries are 2 to 30 times as fast. But they'd parse what strangers write in C or Zig, they don't hand out
marks, links and pictures as we need them, and ghostty's interface isn't stable. Ours is checked, can't write past its memory, and its state is data that can be sent on. Plain output at 4 MB/s is what it costs: a program that
writes more than that waits. If that ever matters, a library fits behind the same Terminal.

**It understands** ECMA-48 and what xterm has of VT100 to VT520, with 256 and exact colors, five kinds of underlines (also colored), OSC 8 links, titles, the mouse in all of xterm's forms,
focus, bracketed pasting, drawing at once (mode 2026), the alternate screen, the keyboard protocol of Kitty (its flags 1, 8 and 16) and modifyOtherKeys, pictures of Kitty's protocol, the marks of shells
(OSC 133) and their directory (OSC 7), progress (OSC 9;4), notices and OSC 52. Letters are as wide as Unicode says, and clusters stay together (mode 2027). In the UI a row is ordered by UAX #9, always beginning on the left.

## Who looks, and how large

A program has one size. `terminals.part` asks for one that fits when it is first shown and whenever somebody uses it, as tmux does with "latest"; others who look see the part around the cursor. That's a rule for people to
decide on. **Open for the user.**

What keeps the terminals is a process of its own (`linux.terminal_keepers`), with a socket in a folder that only the user can enter. When ours starts anew, programs, screens and histories are there again. When
that process ends, the programs end, and that is told as "unclear". It writes nothing to disk, and logging out ends it where the system ends all processes then. It goes when it has kept nothing for a while.

tmux: one impl for each of its sessions, in its control mode. What it doesn't say is missing there: marks of a shell from before we looked, passwords being waited for, pictures. An environment goes over the line and not in arguments, which every program can read.

## What strangers' output can do

What a program shows can come from anybody, such as a file name or a mail.

| It could | What becomes of it |
|---|---|
| write to the clipboard (OSC 52) | nothing but an event with the text; whoever uses it decides. Reading it is never answered |
| have the terminal type something, by asking for the title, a color, the answer to ENQ | titles and ENQ are never answered. Answers have a fixed form and only numbers in them. A checksum of the screen (DECRQCRA) only with an option for suites |
| make a link look like another | `terminals.part` says the address before anything opens, and only http, https and mailto are links |
| hide text | it's hidden to see, and is copied as it's there |
| have pasted lines run | control characters are left out, the end of a paste among them; a program that can't tell pasting gets lines only if a person says so |
| read files by a picture's name | refused, and so is shared memory. Pictures come with the output itself |
| fill the memory | histories, pictures, what is unpacked, titles, links and all stacks have limits |
| claim that a shell is waiting, or where it is | it can. Marks, directory, title, progress are what the program says, and nothing may be done because of them |

What was shown can be secret: texts are `Content` and what is typed is `Password`, so logs leave them out. Nothing is written to disk.

## Using it from code, and wrapping

`terminals.using`: type, press, wait until something is there or nothing has changed for a while, find text with its place and look, search the history. Wrapping a program that way is the last resort: after a protocol, files and ordinary
commands. A screen is made for people, changes with the version, and doesn't say what was done. So an impl made like that tells "unclear" where the screen doesn't say it.

## Not built

- **The part in a web page.** Pages can show a document only as a frame of the same server, without scripts. A terminal there needs the rows as data and a part that runs in the page.
- zellij; programs over SSH and in containers as terminals of ours (`ssh -tt` and `podman exec -it` as words of a NewTerminal should do, with `unclear_codes` for a lost connection, but it's not tried); an impl made by wrapping.
- Typing with input methods; pasting by the middle button; blinking; Alt with the pointer; that a row beside the cursor's is read to who can't see it.
- Sixel and iTerm2's pictures, letters of double size, 8-bit C1, pictures by placeholders and animated ones, pictures of what scrolled away, resizing by programs, key releases, character sets of countries but the one for lines, explicit
  directions of text.
- While one looks at what scrolled away, what runs by just then can be missing between that and the screen, or be there twice.
- A picture is unpacked while the UI draws, so a large one, up to 16 million pixels, holds it up.
