# Backlog

What is in progress, what comes next and what waits for an answer, as of December 28, 2026. What the user has decided is in
everything.md; the choices here that aren't marked as the user's were made by the assistant. "Report" names the transcript
of the agent whose last message holds the design or findings, in the `subagents/` folder of the session.

## In progress

Each on a branch of its own, from `together`.

| Work | Then |
|---|---|
| Checker: close nine causes of unsoundness by general rules, replace the special cases (report a433a7de4b1eebfbb) | annotations |
| Formatter: engine, composable styles, the shared part that writes fixes into files (report a1d2d395083dbe166) | format the repository |
| Tests removed in bb5eb663: those that can catch a real mistake come back | – |

## Next, in this order

1. **Write inferred annotations in** (report ab25e3cc5f6427ef5), once the checker's branch is merged. Candidates: the types of
   the file and of the modules it requires directly. Calls count within the file. If a type and its declared parent both fit,
   a person is asked. Every parameter and return type gets written, locals don't; the report's design writes only where the
   checker demands one, which is too narrow. Look at what it writes for the 21,900 places it wasn't tried on, generic
   functions above all, before applying it. List every annotation it writes. Where a written one no longer fits: an ordinary
   error, and a comment in `check/walk.lua` that rewriting is to be built only once it is needed.
2. **Format the repository** in one commit with nothing else in it, once the branches above are merged, then list it in
   `.git-blame-ignore-revs` in a second commit.
3. **`check/` and `tools/` under the type checker,** in one tree with the rest. With it, `io` in the tools: about 50 files may
   reach outside, and the user wants one.
4. **UI description that holds everything** (report a5c556aa5dafe744b): only data, reads and tells; the app runs on the
   computer and is put together once; a page is real HTML without hand-written JavaScript. Its first step, a rule in the type
   checker, is dropped: the types in `lua/ui/things.lua` and the generated code that sends them do that. Unsolved: nothing
   notices a read that answers differently for the same question.
5. **The other C:** `tls.c`, `colors.c`, `write.c`, `comb.c`, then Windows. The Windows steps are tried in the virtual machine;
   it has no graphics card or sound.
6. **Files that are one huge function,** divided once annotations are written by the tool.

## Not planned yet

- Trials of the app are driven by screenshots and pixel positions. The UI work may give them text to read instead.
- `bin/luajit` and `bin/everything` as shell made from Lua: open obstacles.
- "Who uses this" and "what else changed when a similar feature was added" worked as lookups; asking for a place with all it is
  linked to didn't (45 % of what a change needed).
- The checker should refuse a table with the same key twice (`lua/everything/thing_window.lua` has one).
- Password fields are written into a page as ordinary text; whether a page can reach one wasn't checked.
- The compressed files in `data/x11-locale/` differ in bytes, not in content, when made anew.
- The workflows in `.github/workflows/` have never run.
- SQLite is bound directly now (`lua/c/sqlite.lua`). Its aarch64 library was never run. The layer can't say two things yet that the
  next libraries need: memory that C allocates and Lua has to free, and a pointer that C both reads and moves forward.
- `rows.open_to_read` makes a missing file, though its comment says that the file has to exist.
- What the computer gives the program has types now (`lua/computer/abilities.lua`), and the files that start the app are checked.
  Not run since: Windows, and anything that needs D-Bus.
- The build scripts are Lua now. Not run for real since: ffmpeg, `write` and the grammars, anything for Windows, aarch64 or
  glibc, and `tools/films.lua` and `tools/pictures.lua` from start to finish. Six short shell scripts are left, which only
  find and start LuaJIT.

## Questions for the user

- Blank lines in this repository's style: keep the author's (at most one), or decide by rule? The best rule found disagrees with
  the code in 16 % of places. Both are being built.
- Opening the page on another device: the windows and unsaved text of the desktop, or a fresh start there?
