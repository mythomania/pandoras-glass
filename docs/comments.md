# Comments

Write comments as the [Google developer documentation style guide](https://developers.google.com/style/api-reference-comments) describes API
reference comments: what a function does, starting with a present-tense verb ("Returns", "Opens"), then its parameters, results and failures.
Use full sentences and standard technical terms ([vocabulary.md](vocabulary.md)).

- A comment holds what the code can't say: contracts, units, invariants, reasons, sources. Delete one that repeats the code or its annotations.
- Work out from the code what is true, then write it. Don't rephrase an old comment sentence by sentence; that keeps what makes it unreadable.
- Rename first. A comment that only makes up for a bad name goes when the name is fixed.
- A file's header says in one or two sentences what the file is for and what applies to all of it. Describe each function, type and constant at
  its declaration (for a type in a `--:` line, directly above).
- Describe what other files use. A local function gets a comment only if its name, signature and body don't show something.
- For a file format or protocol, use the specification's terms, such as "block scalar" in YAML.
- If a claim isn't obvious from the code, run the code to check it.
- At most 140 columns.
- Keep every true and useful fact. Report it if code and comment disagree or the meaning can't be found out.

## Examples from this repository

In each block, the first comment is the old one and the second the rewrite.

```lua
-- position(from) -> its number there, from 1; nil: unknown, such as before the place was read
-- count() -> how many there are, and whether that is only the least it can be, as while more are found; nil: unknown

-- position(item): Returns the item's 1-based position, or nil if it isn't known yet.
-- count(): Returns the number of items, and whether it is only a lower bound because the listing is incomplete. Returns nil if unknown.
```

```lua
-- is_strict: that something seems to be broken is an error then, and otherwise as much is shown as there is.

-- is_strict: Fail on damaged input instead of decoding as much of it as possible.
```

```lua
-- How long it has to end by itself after stop, and how long its pipes may stay open after it ended, which another process that it
-- left behind can do.

-- GRACE_MS: How long the process may take to exit after stop().
-- LEFT_OPEN_MS: How long to wait for its pipes to close after it has exited. A child process can keep them open.
```

```lua
-- Something that has to be opened before it can be used, can end at any time, and is opened again: a session with a server, or a
-- program that is spoken with.

-- Keeps a session with a server or another program open, and reopens it when it closes.
```
