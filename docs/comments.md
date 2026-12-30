# Comments

Write comments as the [Google developer documentation style guide](https://developers.google.com/style/api-reference-comments) describes API reference comments: what a function does, starting with a verb in the present tense ("Returns", "Creates", "Opens"), then its
parameters, its results and when it fails. Full, ordinary sentences and standard technical terms, see [vocabulary.md](vocabulary.md).

- A comment has what the code can't say: contracts, units, invariants, reasons, sources. Delete one that repeats the code or its annotations.
- Work out from the code what is true, then write it down. Don't rephrase the old comment sentence by sentence: replacing its words keeps what makes it unreadable.
- Rename first. A name that says what something is needs no comment, and a comment that only makes up for a bad name goes when the name is right.
- The head of a file says in one or two sentences what it's for, and what applies to all of it. Each function, type and constant is described where it's declared: for a type in a `--:` line, directly above it.
- Describe what other files use. A local function only gets a comment if there is something about it that its name, its signature and a glance at its body don't show.
- For a file format or a protocol, use the terms of its specification, such as "block scalar" in YAML.
- If a claim isn't obvious from the code, run the code to check it.
- At most 140 columns.
- Keep every fact that is true and useful. If the code and the comment disagree, or the meaning can't be found out, report it.

## Examples

All of them are from this repository.

Callbacks and results:

```lua
-- position(from) -> its number there, from 1; nil: unknown, such as before the place was read
-- count() -> how many there are, and whether that is only the least it can be, as while more are found; nil: unknown

-- position(item): Returns the item's 1-based position, or nil if it isn't known yet.
-- count(): Returns the number of items, and whether it is only a lower bound because the listing is incomplete. Returns nil if unknown.
```

A parameter:

```lua
-- is_strict: that something seems to be broken is an error then, and otherwise as much is shown as there is.

-- is_strict: Fail on damaged input instead of decoding as much of it as possible.
```

Constants:

```lua
-- How long it has to end by itself after stop, and how long its pipes may stay open after it ended, which another process that it
-- left behind can do.
local GRACE_MS, LEFT_OPEN_MS = 3000, 500

-- GRACE_MS: How long the process may take to exit after stop().
-- LEFT_OPEN_MS: How long to wait for its pipes to close after it has exited. A child process can keep them open.
```

```lua
-- How often it's asked whether it ended (ms): soon at first, as most commands are short.

-- Initial and maximum interval (ms) for checking whether the process has exited. Starts short because most commands finish quickly.
```

A reason:

```lua
-- by_origin: weak, as what nobody can reach any more isn't the origin of another error

-- by_origin has weak keys: an unreachable origin can't cause further errors.
```

The first sentence of a file:

```lua
-- Something that has to be opened before it can be used, can end at any time, and is opened again: a session with a server, or a
-- program that is spoken with.

-- Keeps a session with a server or another program open, and reopens it when it closes.
```

Behavior that has a condition:

```lua
-- What was never sorted by a field is in the order of the titles until it is (kept:tidy).

-- Until kept:tidy has sorted the objects by a field, they are ordered by title.
```
