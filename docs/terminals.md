# Terminals

`lua/terminals/` runs programs in terminals. They keep running when nothing displays them, and code can control them. There is no terminal window or app: `terminals.terminal_element` is a UI element that any window can contain.

## Architecture

```
terminals.terminal_element (UI element), terminals.terminal_automation (code)
       │ terminals.terminal: interfaces Terminals and Terminal
terminals.client ── Unix socket ── terminals.server, in the keeper process        terminals.tmux
                                       │ terminals.local_terminals
                                       ├─ terminals.screen           emulator: bytes in; rows, history and replies out
                                       └─ linux.terminal_programs    pseudoterminals
```

- **The keeper process owns the state** (`linux.terminal_daemon`; what it shares with the one for [agent sessions](agent-sessions.md) is in `linux.daemon`), so terminals survive a restart of our program. It answers the programs' queries exactly once, however many clients are connected. Clients receive rows, not raw output.
  Its socket is in a directory only the user can access. When it ends, its programs end, which is reported as `unclear`. It exits after it has had no terminals and no clients for a while. It's killed at logout if systemd's `KillUserProcesses` is on.
- `terminals.screen` knows nothing about processes, windows or networks.
- `terminals.tmux` makes the panes of a tmux session available as Terminals, using control mode. Not available there: shell marks from before we connected, password prompt detection, images. Environment variables are sent over the connection, not in arguments, which other processes could read.
- `terminals.terminal_element` only reports events (bell, notification, command finished, wants to copy, wants to open a link, pasting would run lines). Whoever embeds it acts on them.
- A program has one size. The element that was used last sets it, like tmux's `window-size latest`. Other views show the area around the cursor. **Whether this is right is still open for the user.**
- Ctrl+F searches the screen and the scrollback, except in full-screen programs, which get the key themselves. So shells lose Ctrl+F (forward one character). **Also open for the user.**

## Why our own emulator

Results of esctest2 (640 cases) and throughput in MB/s for plain, colored, Unicode and full-screen output:

| | passed | known xterm bugs | failed | throughput |
|---|---|---|---|---|
| ours | 518 | 46 | 76, all left out on purpose | 4, 14, 4, 7 |
| libvterm-neovim 0.3.3 | 303 | 44 | 293 | 8, 43, 33, 58 |
| libghostty-vt 0.1.0-unstable | 256 | 45 | 339 | 124, 65, 34, 121 |
| xterm 412 | 428 | 41 | 171 | |

The libraries are 2 to 30 times as fast, but they parse untrusted output in C or Zig, don't expose marks, links and images the way we need them, and ghostty's API isn't stable. Ours is type-checked and memory-safe, and its state can be serialized.
If throughput becomes a problem, a library can be used behind the same interface.

Supported: ECMA-48 and xterm's VT100 to VT520 features, 256 colors and true color, underline styles, OSC 8 links, all xterm mouse modes, focus events, bracketed paste, synchronized output (mode 2026), the
alternate screen, the Kitty keyboard protocol (flags 1, 8 and 16), modifyOtherKeys, Kitty images, OSC 133 shell marks, OSC 7 directories, OSC 9;4 progress, notifications, OSC 52, and grapheme clusters (mode 2027).
The UI displays bidirectional text by UAX #9, with every row starting on the left.

## Security

Terminal output is untrusted: it can contain a file name or a mail.

| Attack | Handling |
|---|---|
| writing the clipboard (OSC 52) | only reported as an event; reading is never answered |
| making the terminal type something through a query reply | title queries and ENQ are never answered; other replies have a fixed format with only numbers. DECRQCRA is only enabled for test suites |
| misleading link text | the address is reported so that the user can be shown it before it opens; only http, https and mailto |
| hidden text | invisible, but still copied |
| pasting commands | control characters are removed, including the end-of-paste sequence. If the program doesn't support bracketed paste, multiple lines are only pasted after confirmation |
| images referring to files or shared memory | refused; image data must be inline |
| memory exhaustion | scrollback, images, decompression, titles, links and stacks are limited |
| forged marks, directory, title or progress | possible, so never act on them automatically |

Screen contents are `Content` and typed text is `Password`, so logs omit them. Nothing is written to disk.

## Controlling programs from code

`terminals.terminal_automation` can wait for text or for the output to settle, and find text on the screen and in the scrollback. Use it only if a program has no protocol, files or command-line interface: screens are made for people, change between versions,
and don't report success. An implementation that relies on it must return `unclear` where the screen doesn't show the result.

## Not built, and known limitations

- No terminal in web pages.
- zellij; terminals over SSH and in containers (`ssh -tt` and `podman exec -it` might work; untested).
- Input methods, middle-click paste, blinking, Alt with the pointer, announcing other rows than the cursor's to screen readers.
- Sixel and iTerm2 images, double-size characters, 8-bit C1 controls, Kitty placeholders, animations and key releases, images in the scrollback, resizing by the program, national character sets.
- While the user scrolls back, output that arrives at that moment can be missing or duplicated between the scrollback and the screen.
- Images are decompressed on the UI thread, so a large one (up to 16 million pixels) blocks it.
