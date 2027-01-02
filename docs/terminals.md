# Terminals

`lua/terminals/` runs programs in terminals that code can control and any window can show (`terminal_element`).

The app uses it only for "Run…" on a file, with terminals of its own process, so they end with it and show no images (program.md). The daemon,
tmux and automation below are built, but nothing in the app starts them.

```
terminal_element (UI), terminal_automation (code)
        |  interfaces Terminals and Terminal (terminal.lua)
client  -- Unix socket --  server, in linux.terminal_daemon            tmux
                             local_terminals
                             screen (emulator)   linux.terminal_programs (pseudoterminals)
```

- The daemon owns the state, so terminals survive a restart of the app. It answers a program's queries exactly once however many clients are
  connected, which is why clients get rows and not raw output. It writes nothing to disk. Its programs end when it ends, also at logout if
  systemd's `KillUserProcesses` is on.
- `screen` knows nothing about processes, windows or networks.
- `terminal_element` only reports events such as "wants to copy" or "wants to open a link". Whoever embeds it acts on them.
- A program has one size: the element used last sets it, like tmux's `window-size latest`. The user hasn't confirmed this.
- Ctrl+F searches, except in full-screen programs, so shells lose Ctrl+F (forward one character). The user hasn't confirmed this either.
- Use `terminal_automation` only for a program that has no protocol, files or command-line interface: screens change between versions and don't
  report success. Code built on it returns `unclear` where the screen doesn't show the result.

Tests: `lua/pdog_tests/terminals_screen_test.lua`, `terminals_test.lua` and `by_hand/terminals_test.lua` (with the daemon).

## Why our own emulator

Results of esctest2 (640 cases) and throughput in MB/s for plain, colored, Unicode and full-screen output:

| | passed | known xterm bugs | failed | throughput |
|---|---|---|---|---|
| ours | 518 | 46 | 76, all left out on purpose | 4, 14, 4, 7 |
| libvterm-neovim 0.3.3 | 303 | 44 | 293 | 8, 43, 33, 58 |
| libghostty-vt 0.1.0-unstable | 256 | 45 | 339 | 124, 65, 34, 121 |
| xterm 412 | 428 | 41 | 171 | |

The libraries are 2 to 30 times as fast, but they parse untrusted output in C or Zig, don't expose shell marks, links and images the way we need
them, and ghostty's API isn't stable. Ours is type-checked and memory-safe, and its state can be serialized. If throughput becomes a problem, a
library can go behind the same interface.

## Supported

ECMA-48 and xterm's VT100 to VT520 features, 256 colors and true color, underline styles, OSC 8 links, all xterm mouse modes, focus events,
bracketed paste, synchronized output (mode 2026), the alternate screen, the Kitty keyboard protocol (flags 1, 8 and 16), modifyOtherKeys, Kitty
images, OSC 133 shell marks, OSC 7 directories, OSC 9;4 progress, notifications, OSC 52 and grapheme clusters (mode 2027). Bidirectional text is
displayed by UAX #9, with every row starting on the left.

Not supported: Sixel and iTerm2 images, double-size characters, 8-bit C1 controls, Kitty placeholders, animations and key releases, images in the
scrollback, resizing by the program, national character sets, input methods, middle-click paste, blinking, Alt with the pointer, and announcing
rows other than the cursor's to screen readers. Over tmux there are also no shell marks from before connecting, no password prompt detection and
no images. PNG images are decoded on the UI thread, so a large one blocks it.

## Security

Terminal output is untrusted: it can be the content of a stranger's file or mail.

| Attack | Handling |
|---|---|
| writing the clipboard (OSC 52) | only reported as an event; reading it is never answered |
| making the terminal type something through a query reply | replies have a fixed form and never contain anything shown, named or sent before; title queries and ENQ aren't answered. DECRQCRA is only for test suites |
| misleading link text | only http, https and mailto; show the address before opening it |
| hidden text | invisible, but still copied |
| pasting commands | control characters are removed, including the end-of-paste sequence. Without bracketed paste, several lines need confirmation |
| images naming files or shared memory | refused; image data must be inline |
| memory exhaustion | scrollback, images, decompression, titles, links and stacks are limited |
| forged shell marks, directory, title or progress | possible, so never act on them automatically |

For the environment of programs in tmux, send it over the connection: other processes can read arguments.
