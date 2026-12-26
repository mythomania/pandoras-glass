# Terminals

The user asked: "would/could we be managing and wrapping tuis". So a program that needs a terminal runs in one of ours, goes on when nobody looks, and can be
used by code. How interfaces are made here in general is in `interfaces.md`. **[T]** is tried, **[C]** concluded.

## The parts

```
 whoever looks or uses it: ui.terminal in a window or a page, terminals.using, an impl that wraps a program
        │ terminals.terminal: Terminals, Terminal
 terminals.keeper_client ── a socket ── terminals.keeper (a process of its own)      terminals.tmux    terminals.zellij
                                          │ terminals.kept: Terminals, too
                                          ├─ terminals.screen    what the program writes becomes rows, a history, answers
                                          └─ terminals.program   its other side: a pseudo terminal of this computer
 terminals.places: a command for there (over SSH, in a container) is a command for here
```

- **`terminals.screen` knows nothing of processes, windows or the network.** Bytes go in, and out come rows, answers and what the program asks for. So it's
  tested without any of them.
- **The state is where the program is, not where somebody looks.** The keeper answers what programs ask of a terminal, once, also when nobody looks or three do. Those who look
  get rows, not the program's bytes.
- **Where a program runs is only another command.** `ssh -tt` and `podman exec -it` hand size, keys and output on by themselves. The one thing that differs is an end that
  isn't the program's: the way there was lost. So the command says which code means that, and such an end is told as "unclear".
