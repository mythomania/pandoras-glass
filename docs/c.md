# Calling C

`lua/bind/` is the FFI layer. It turns C headers and additional facts, called **claims**, into type-checked, memory-safe Lua functions. The library calls C in no other way.

A header contains the types of a function, but not what makes a call safe: how long a buffer is, whether C keeps a pointer, who frees the result. Claims state these facts one by one, each with its source. `derive` generates both the Lua type and the wrapper from the C signature and the claims, so they can't disagree.

```lua
--: from("man-pages", "man2/readlink.2")
--: function c.readlink(path, buf, bufsize)
--:   is_length_of(bufsize, buf)
--:   is_failure(-1)
--:   sets_errno()
--: end
-- derived: is_function(c.readlink, { String, Bytes }, { Optional(Number), Optional(Number) })
```

## One principle

**A missing claim may restrict a function or make it unavailable. It must never hide a danger.** If nothing says whether `path` may be NULL, the parameter isn't `Optional`. If nothing says whether C keeps `buf`, the function can't be called at all, and the error names the missing fact.

**Exception: limits.** Nothing in a header shows that a function only accepts certain values, such as angles up to π, so a missing limit can't be detected. The libraries we build therefore keep their own assertions.

## Using a library

- Shipped libraries are listed in `lua/bind/libraries.lua`, their headers are in `data/c/`, their claims in `data/c/claims/`. `bind.all(libraries.libc)` opens a library with every callable function, `bind.load(libraries.libc, { "open" })` with some.
- `lua/c/*.lua` declares the generated types: `--: is(c, libc.Library)` with `local libc = require("c.libc")`. A function that can't be called is missing there.
- `lua/bind/from_headers/write_bindings.lua why libc mmap` shows which facts a function lacks.
- **After changing a header, claim, library or anything in `lua/bind/`, run `lua/bind/from_headers/write_bindings.lua`.**
- Load all libraries at startup. After the first call into C, `bind.load` refuses to read files (see "Security").

## Writing claims

Look the fact up in the documentation or the source code, and name the place that proves it:

```lua
--: function c.hb_blob_create
--:   is_length_of(length, data)
--:     documented("harfbuzz 15.2.0", "src/hb-blob.cc:55")
--: end
```

- `documented` is a promise and also holds for other versions. `seen_in_code` describes only what this version does. With another version of the library, the claim doesn't count until someone has checked it again.
- The kernel belongs to the user's system, so such claims also need `concluded_for_every_kernel` with the reason: the kernel doesn't break existing programs.
- The place must prove the claim. For "C doesn't keep it", that usually means checking every field that could store the pointer. **If nothing proves it, don't write the claim.**
- A claim that is unknown, misspelled, contradictory, unused or about the wrong kind of parameter is an error. Contradictions between sources are resolved with `overrules(source, function)`.

Some claims are generated from machine-readable sources: man-pages, syzkaller, LLVM's `BuildLibCalls`, Vala bindings, HarfBuzz's annotations (`lua/bind/from_headers/claim_extractors.lua`), and assertions in Box3D (`c_assertions.lua`). Rules for these readers:

1. They read notation and a fixed list of sentences, never free prose.
2. The number and types of the parameters must match the header, because functions with the same name can differ.
3. A source about another implementation, such as glibc for musl, is only used for comparison.
4. What a source doesn't mention is unknown.

Little can be generated: of 121 functions the library used at first, 12 were callable with these sources alone and 118 after looking facts up. For eight other libraries, it was none from the headers alone.

## Claims

`WORDS` in `lua/bind/call_plan_builder.lua` lists all of them. In the tables, "required" means that the function can't be called without an answer.

### Pointer parameters

| Question | Claims | Required |
|---|---|---|
| What does it point to? | `is_string(p)`: zero-terminated. `is_length_of(n, p)`: `n` elements; `is_size_of(n, p)`: `n` bytes; `has_length(p, 2)`; `is_one(p)`. `is_length_at(n, p)`, `is_size_at(n, p)`: `*n` is the capacity before and the count after. `is_list_of_strings(p)`: NULL-terminated array. `is_data_for(p, callback)`: always NULL. `is_field_of(p, T.f)`: a field of an object. For a slot that C writes an address into: `is_place_in(p, text)`: the address is in `text` or right behind its end | yes, unless it's an opaque struct, which becomes a handle |
| Is any content safe? | `takes_any(p)`, also for a type or field | yes, unless C only writes |
| Does it contain addresses? | `is_plain(p)`: no | yes, for `void *` |
| Does C keep it? | `keeps_nothing(p)`, `is_kept_by(p, x)`, with `takes_reference(p)` if `x` holds its own reference; `is_kept_forever(p)` for memory that C only reads and never lets go of. `is_kept_in(p, x, name, i)`: `x` keeps one text or bytes in each of its places called `name`, here in the one with the number `i`, until something else is put there or `x` ends; `empties_place(x, name, i)`: the call puts nothing there | yes, also for each address in a struct |
| Does the call free it? | `releases(p)`; `releases_at(p)` for `free(T **)` | part of the previous question |
| Must an output slot be initialized? | `is_null_before(p)`, `only_writes(p)` | yes, for objects |
| Is an object in the slot after a failure, too? | `is_written_on_failure(p)`: then it's freed before the call returns | no; without it, such an object is never freed |
| Does C write to it? | `only_reads(p)`, or `const` in the header | no; without it, strings aren't accepted |
| Must it be initialized by another function first? | `takes_any_order(T)` once for the type, or `needs_order(T)` and then `is_always_ready(p)` for each function | yes, for objects |
| Is it opaque user data? | `is_only_handed_back(p)` | no |
| May it be NULL? | `may_be_null(p)` | no |

### Numbers

Every number parameter needs an answer, because a number can be as dangerous as a pointer: `is_length_of`, `is_handle(fd, Descriptor)`, `is_between(n, 0, 255)`, `is_one_of(n, …)`, `is_flags(n, …)`, `is_never(n, 0)`, `is_finite(x)` for floats, `is_bits(x)` for 64-bit patterns (two Numbers of 32 bits each), or `takes_any(n)`. Enum parameters accept the constants of the enum. Numbers outside of the C type are errors.

If the bits have a meaning, use `is_flags`, never `takes_any`: unknown bits are refused, because they may get a meaning later. The value without any flags needs its own `is_one_of(flags, 0)`. A parameter with one possible value isn't a parameter in Lua: `is_one_of(p, NULL)` leaves out a callback or an address that nobody needs. A flag that changes the rules for other parameters must not be listed until those claims exist.

### Results

| Question | Claims | Required |
|---|---|---|
| What means failure? | `is_failure(-1)`, `is_failure_below(0)`, `is_failure(f())` for a sentinel object, `gives_error_number()`, `never_fails()` | yes |
| Is the reason in `errno`? | `sets_errno()` | no |
| What does it point to? | as for parameters, and `is_same(result, p)`, `has_size_at(result, field)`, `has_length_from(result, f, x, 2)`, where `f` is asked right after the call with an object and with constants or numbers that this call got as well, `is_string_at(p)` | yes |
| How long is it valid? | exactly one of `is_released_by(result, f)`, `points_into(result, x)`, `is_valid_until(result, f)`, `is_static(result)` | yes, also for file descriptors |
| Did this call create it? | `is_new(result)`, `is_new_or_kept_by(result, x)` | if something keeps it, and for descriptors that will be written to |
| May it be NULL? | `never_null(result)` | no; otherwise the result is `Optional` |

### Fields of C's objects

Each field is a function: `c.AVFrame_width(frame)`, `c.AVFrame_set_width(frame, 640)`, `c.AVFrame_linesize(frame, 0)`. They need the same claims as functions, with the field as subject. Reading a plain number needs none.

- `is_length_of(T.n, T.p)`, `has_length_times(T.p, T.a, T.b, 0)`: the length is read just before each access. Length fields can't be written from Lua.
- `is_only_for(T.member, T.tag, VALUE)` says which union member is active. Without it, an address in a union can't be read. The tag can't be written either.
- `is_field_of(p, T.f)` for several parameters: Lua passes the object, so pointers, strides and format always belong together.

### Callbacks

| Question | Claims | Required |
|---|---|---|
| When is it called? | `is_called_during(cb)`: only during this call. `is_called_until(cb, x)`: as long as `x` exists; for a callback in a struct, `x` can be the result of the function that gets the struct. `is_called_forever(cb)`: for one in a struct that `is_kept_forever` | yes |
| On which thread? | `is_called_on_same_thread(cb)`, `is_called_on_other_threads(cb)` | if the library starts threads |
| By which functions? | `is_called_through(cb, x)`: only by calls involving `x` | no, but every call into the library is slow without it |
| Are its arguments valid later? | `is_valid_during(p, cb)`; `is_new(p)` for an object created for this call | yes; `is_new` only to use the object |
| What if the Lua function fails? | `is_answer_after_error(cb, 0)` | if it returns something |
| Is every return value safe? | `takes_any_answer(cb)`, `answers_between(cb, 0, 10)` | if it returns something |
| Does C only hand back the address that it returns? | `is_only_handed_back(cb)`: Lua returns a whole number in its place, 0 for NULL, and gets that number wherever a callback's parameter `is_only_handed_back` as well | if it returns an address |
| May a buffer that it fills be NULL? | `never_null(p)`, `may_be_null(p)` | yes |

An error in a callback is stored and raised once C has returned, because an error can't pass through C. A callback that refers to the object that keeps it is never freed, so close that object explicitly.

A library can have callbacks on other threads or start threads itself (`starts_threads`), but not use both: Lua runs on one thread.

### Variadic functions

Variadic functions, and functions whose behavior depends on a constant, are split into cases, each with its own claims: `is_case(flags, O_CREAT)` creates `c.open_O_CREAT(path, flags, mode)` next to `c.open(path, flags)`. A variadic function without cases can't be called.

### What a C type doesn't ask

- **For each library:** `needs_no_start()`, or `is_started_by(f)`: the function that has to be called once before all others. lua/bind calls it when the library is loaded.
- **For each object type:** the order question above.
- **Functions that don't return once on the calling thread.** `noreturn` and `returns_twice` in the header are recognized, and there's a list with `vfork`, `setjmp`, `longjmp`, `clone`, `pthread_exit` and functions that install signal handlers. For every other function this is assumed.

### Values, ids, and asking the library

Structs can be passed and returned by value. LuaJIT doesn't compile such calls, so they cost about 0.5 µs.

`is_id(b3BodyId)` marks a struct that only names an object. It needs `is_checked_by(b3BodyId, b3Body_IsValid)`, which is called before each use, so a stale ID is an error whatever destroyed the object. The same ID is the same Lua object. Box3D's generation counter has 16 bits, so after 65,536 reuses an old ID can refer to a new object; that's wrong, but memory-safe.

Other claims are checked before the call as well: `is_only_for(x, f, v)` (`f(x)` must be `v`), `is_below(n, f, x)`, `belongs_to(x, f, y)`, `is_another(x, y)`, `is_at_most(x, y)`, `is_never_after(x, f)`, `is_true(x)`, `is_unit(v, d)`, `are_apart(p, q, d)`, `are_below(x.indices, x.count)`, `is_unfinished_until(x, f, y)`. The functions used must have no side effects and accept every value.

- `starts_as(T, f)`: new structs are initialized with `f()` instead of zeros.
- `is_set_by_library(x)`: read-only in Lua.
- `is_sealed(p)` and `is_from(p, f)`: opaque data that only `f` can create, such as snapshots. They can't be loaded from files, because nothing proves who wrote them.

## In Lua

| C, with claims | Lua |
|---|---|
| lengths, callback data, constant arguments | not a parameter |
| `is_string` | `String`; strings containing a zero byte are refused |
| memory that C only reads | `View`; `view(s)` creates one from a `String` without copying |
| memory | `Bytes`, `Floats` and so on |
| struct | memory with accessors for each field: `infos:get_codepoint(i)` |
| output parameter | another result; with `is_place_in`, how many bytes after the beginning of the text it is |
| bytes that C only reads and `is_kept_in` | `String` |
| `const` bytes of a length that `has_length_from` says | `String`, copied |
| object | a handle, with `is_open`, and `get_number` if it is a number such as a file descriptor (for paths like `/proc/self/fd/7`; no function accepts it as the handle) |
| failure or NULL | `nil`; with `sets_errno`, the number is the second result. `Boolean` if a function only returns success or failure |

- Memory is zeroed and bounds-checked, and can't be closed: it's freed when neither Lua nor C needs it. While C holds it, Lua can't write to it.
- Pointer fields of a struct are set to memory or a handle, and can't be read as an address.
- Results in C's memory are copied immediately, except large ones, which keep their owner alive.
- 64-bit numbers beyond 2^53 raise an error, but only when they're read. Accessors instead of copied records make that possible, and are 45 times as fast.
- There is one handle per C object, however often C returns it.
- Finalizers only record that a handle was collected. The next allocating call frees the object, because LuaJIT can run finalizers at any point.
- Macros with arguments and `static inline` functions aren't available. Write them in Lua.

## What the rules assume

Every object and piece of memory that C may use is a *cell* (`lua/bind/lifetimes.lua`), and one relation connects them: *a needs b* if C may reach b through a (`is_kept_by`, `points_into`, `is_called_until`). A cell that is needed isn't freed. Identity is decided by address and declaration, never by name.

Seven conditions hold before each call. Every rule in `derive` and every check in a wrapper exists for one of them:

1. **Alive:** the arguments, and everything they need, are open.
2. **Idle:** no running call uses them. During a callback, everything connected to the call or to any callback of the library is blocked.
3. **Apart:** no two arguments are the same object, overlap, or need each other, unless C only reads them.
4. **Known:** claims allow every value C reads, including what C itself wrote into a struct.
5. **Room:** each length is correct for each memory it describes.
6. **Ours to give:** what C frees is owned by us and nothing else needs it. What C keeps lives as long as its keeper.
7. **Awake:** calls that can lead to a callback aren't JIT-compiled, because LuaJIT can't handle callbacks from compiled code.

**Exact meaning of the claims that are easily misread:**

- `keeps_nothing(p)`: after the call, C has no address of `p` or of anything it needs, *and `p` still exists*. LLVM's "nocapture" only means the first half, which is `is_not_captured`. It covers only what `p` points to directly; addresses within a struct need their own claim.
- `is_kept_by(p, x)`: `x` holds the address until it ends, doesn't free it, and expects it not to change.
- `is_kept_in(p, x, name, i)`: C reads the bytes until another call that claims the same `name` has succeeded for the same number, or `x` has ended, and doesn't expect them any longer after either. After a call that failed, the layer keeps the old and the new ones, as C may have either. Only for an `x` that this library made and that Lua alone ends. A function that lets C use a place while `empties_place` says it's empty is the danger here: SQLite's `sqlite3_clear_bindings` has no claims, because it doesn't check whether the statement is running.
- `has_length_from(result, f, x)`: `f` doesn't move or free what the result points to.
- `releases(p)`: the reference is given up during this call, and nobody uses what the object needed afterwards.
- `points_into(p, x)`: valid as long as `x` exists, whatever is done with it. Otherwise it's `is_valid_until`.
- `is_new(p)`: this call created it, nobody else has it, and it needs nothing that no claim names.
- A claim about a type or field applies to all functions that take it.

## Names, types, layouts and constants

`lua/bind/` has its own header parser with a preprocessor, 64-bit C arithmetic, and struct layouts, which are compared with LuaJIT's when a library is loaded. `lua/pdog_tests/bind/layouts.lua` compares it with gcc on x86_64; for aarch64 it was compared with clang until December 2026. `cparser.lua` wasn't usable: it gets constants wrong silently (`256 >> 3` is 0) and ignores missing includes. A constant that can't be evaluated is a missing fact.

Constants and layouts differ between platforms, such as `O_DIRECTORY` and `struct stat` between x86_64 and aarch64. Never write them into Lua as numbers.

### What is kept between starts

Parsing and deriving takes 100 to 200 ms, so the generated wrappers ship in `data/c/kept/` and load in about 6 ms. They're readable Lua, and as trusted as the core.

- Nothing is generated or cached at run time, so no other program can plant code in a cache.
- At each start, a hash of every input is compared. If one differs, everything is derived again. The hashes protect against mistakes, not attackers, who could change the hashes too.

### Where a library and its headers come from

LuaJIT is built for musl, so it can't load libraries built for glibc, which includes most of a distribution's. The core refuses them.

- Libraries we ship are built from source with `lua/built_from_source/native.lua`, from the downloads that `data/built_from_source/sources.txt` pins. On GitHub, the workflow "Build vendored binaries" builds those whose pin changed, in the Alpine Linux pinned there, and commits them. `data/built_from_source/vendored.txt` records the pin, the run and the SHA-256 of each; `lua/built_from_source/vendored.lua` explains it.
- LuaJIT's own Lua files are in `bin/lua/jit`, unchanged, and recorded with each executable. So `bin/luajit -jdump`, `-jv`, `-jp` and `-b` work from any folder, and so does `bin/luajit-gnu` for the LuaJIT for glibc. A script that requires `jit.p` itself finds it if an option stands before the script, such as `bin/luajit -ljit.p SCRIPT`. Code inside (`lua/sandbox.lua`) can't require them.
- Alpine's packages also work: they're built for musl and include headers. Unpacking them automatically isn't built.
- Libraries that must come from the system, such as graphics drivers and PipeWire, run in a separate process that is started with the system's own loader (`lua/library_process/loaders.lua`).

### Noticing the wrong library

On loading, the architecture, required libraries, presence of all functions, and version (`tells_version`, a build ID or hash) are checked. With another version, functions that need `seen_in_code` claims can't be called. A library of the same version built with other options isn't detected.

## Security

Everything else relies on these being correct:

- LuaJIT, the kernel and the libraries, and every claim.
- The type checker (`lua/annotated_lua/`) and the sandbox (`lua/sandbox.lua`), which keeps `ffi` and `debug` away from checked code. Nothing verifies at run time that a program was checked.
- `raw.lua`, `raw_linux.lua` and `raw_windows.lua`, the only files using `ffi`, which can't be type-checked. They only do what's impossible without it, and `core.lua` decides when.
- The rules in `core.lua`, `lifetimes.lua`, `call_plan_builder.lua` and `wrappers.lua`. They're type-checked, which doesn't rule out a wrong rule.
- Floating-point numbers returned by C. LuaJIT stores other types as NaNs, so a NaN with chosen bits could forge a value. Numbers read from memory are checked; those returned directly by C can't be.

A checked program can still end the process, by using up memory or the stack, or with an endless loop.

### Files that lead into memory

Writing to `/proc/self/mem`, or to a loaded library, changes the process's own memory. **While the process runs, no call from checked code can do that, whatever paths it uses:**

1. `open` writes only to files it creates (`O_CREAT | O_EXCL`). To replace a file, write a new one and rename it.
2. A received descriptor can only be written to if it's a pipe or socket.
3. `mmap` isn't available, because shortening a mapped file kills the process. The exception is `share` in `core.lua`, for pixels that the compositor reads: it only maps files in memory (memfd) that were made for it, and seals their size first. As other programs can change the content at any time, it can only be read and written as numbers: C functions refuse it.
4. Libraries are loaded from a sealed copy in memory.
5. After the first call into C, no trusted file is read any more.

**Not covered:**

- The next start. Whoever hands out directories must make sure that checked programs can't write where `pdog`, its libraries and its Lua files are, and must load all Lua files before that.
- Other programs acting for us. Only `lua/linux/` has the whole C library, and can start processes.
- File systems that don't honor `O_EXCL`, such as FUSE or old NFS.

## Performance

| | |
|---|---|
| ordinary call | no measurable overhead |
| call that can lead to a callback | 1.4 µs instead of 22 ns. `is_called_through` limits this to the calls that need it |
| struct passed by value | about 0.25 to 0.6 µs |
| creating a handle with a finalizer | 0.5 µs |
| first call of a function | compiles its wrapper, 0.1 ms. After that the wrapper itself is in the table of the library, so take functions from the table at each call where speed without the JIT matters |
| memory access in a loop | up to 25% slower than raw pointers |

Use `fill` and `copy` for whole rows, and functions that return many results at once, such as `b2World_GetBodyEvents`, instead of asking for each object.

## Tests

`lua/annotated_lua/all.lua` runs `lua/pdog_tests/bind_test.lua`. The longer ones are in `lua/pdog_tests/bind/` and need a C compiler with AddressSanitizer. After a change to `lua/bind/`, `lua/bind/from_headers/` or a claim, run them in the development shell:

    nix develop --command bin/luajit lua/pdog_tests/all.lua bind

- `cases.lua` and `attack.lua` call a library made to be attacked (`victim.c`), with chosen and with random sequences.
- `words.lua` puts every word that a claim can have into every place of one function. It lists which combinations make the function callable, and each of those was looked at.
- `guarded.lua` runs calls with memory placed against guard pages, so a false claim crashes the test. It can only show that a claim is false.
- `random.lua` generates C libraries together with true claims, and random programs that use them under AddressSanitizer. Every report is an error in a rule.
- `mistakes.lua` plants 119 errors in `lua/bind/`, each of which a test must notice: `bin/luajit lua/pdog_tests/bind/plant.lua`. If you change a line it refers to, update it.
- `any.lua` calls everything in a library with everything the claims allow. This finds missing limits.
- `fewer.lua` removes each claim in turn: no function may become more permissive.

## Notes on particular libraries

- **HarfBuzz** validates a font once and then trusts its memory, so fonts are copied, never mapped. Large tables (`glyf`, `CFF` and bitmaps above 2 MB) aren't loaded: shaping uses a font without them, and each glyph is drawn from a small font containing only that glyph (`lua/text/one_glyph.lua`).
  Fonts with `COLR`, `sbix`, variations without `HVAR` or large subroutines are read whole. This saves up to 140 MB with CJK and emoji fonts, and costs 0.18 ms when a CJK glyph is first drawn.
- **Box3D** produces the same results for the same steps on x86_64 and aarch64, with any number of threads, if the library version is the same. So a history can store inputs instead of positions, as long as that version is kept.
  Some functions are restricted because of bugs in the library: `SetAwake` can only wake a body, pre-solve events are unavailable and meshes are static. `data/tests/bind/box_mistakes.c` reproduces them; they haven't been reported.
- **SQLite** is bound from its own header, without C of ours (docs/store.md). `sqlite3_reset` lets go of nothing that is bound; only a new value for the same `?`, or the end of the statement does.
- **`qsort`** isn't available: an inconsistent comparison corrupts memory in some C libraries, and `table.sort` is faster.
- **`setsockopt`** only allows `SO_REUSEADDR` and `TCP_NODELAY`. Each further option must be examined, since some take addresses.
- **`getsockopt`** only allows `SO_PEERCRED`, for the same reason. That the kernel keeps neither the buffer nor its length is claimed from the manual, not from the kernel's code.

## Not built

- Claims that are recognized but make a function uncallable: `UNBUILT` in `call_plan_builder.lua`, such as `releases_on_success` (`realloc`), `is_failure_if` and `is_ready_after`. So are libraries that must be started, `is_list_of_strings` for results, and failure addresses such as `MAP_FAILED`.
- `is_kept_in` for memory that Lua can write to, and `is_place_in` for a cursor that C reads as well (`unsigned char **p` with an end, as Mbed TLS reads ASN.1). Bytes that C allocated and Lua has to free with a function of the library, such as `ts_node_string` and `WebPDecodeRGBA`.
- Reading claims from compiled code. LLVM's attributes would answer 45% of the questions about keeping pointers, but only for libraries we build, and the other questions would remain.
- Tests on aarch64. They ran in an emulator until December 2026; the development shell has neither that nor a compiler for it.
