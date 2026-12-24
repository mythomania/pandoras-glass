# Calling C

Built in `lua/bind/`, and tested by `tests/bind_test.lua` and `tests/bind/all`. The library in `lua/` doesn't use it
yet. It replaces section 7 of `types.md`, and uses the words of that document. Section 9 has what is open, and section 10
what isn't built. Names of claims are first tries.
Measured on a Ryzen 9 9900X with `bin/luajit`, medians, while the machine was busy with other work.

**The idea.** A header says what a function is called and which registers its arguments go in. It doesn't say what makes
a call safe. What's missing is written as **claims**, one fact each, with where it's from. From the C signature and the
claims, one function, `derive`, makes two things: the type that checked Lua sees, and the wrapper that calls C. Both
come from the same claims, so they can't differ, and no binding is written or generated as code.

```lua
--: from("man-pages", "man2/readlink.2")
--: function c.readlink(path, buf, bufsize)
--:   is_length_of(bufsize, buf)
--:   is_failure(-1)
--:   sets_errno()
--: end
-- derived: is_function(c.readlink, { String, Bytes }, { Optional(Number), Optional(Number) })
```

**One principle decides what happens when a fact is missing:**

> A missing fact may make a function accept less. It may never hide something.

If nobody says whether `path` may be NULL, `path` just isn't `Optional`, and passing `nil` is an error that names the
missing fact. But if nobody says whether C keeps `buf` after the call, no signature would show that danger, so the
function can't be called. Its neighbors in the same library can.

**Where facts come from.** On somebody's machine, `everything` reads what programs can read: headers, comments in a
fixed notation, tables. Nothing there asks a model, and what's missing stays an error. While a library's claims are
developed, agents and people may also look facts up, in the source code or in prose. They write them down as claims that
ship with it, each with the place that shows it.

**What it gives today.** The library uses 126 C functions, and needs 114 of them from C, and 7 more that name the
objects by which HarfBuzz reports failure. With what programs read, 12 of these 121 are callable. With claims that were
looked up, it's 118. The other three aren't needed (section 7).

## 1. Claims

Each question comes from the C type of a parameter or result. "Needed" says whether a call is refused without an answer.

### Pointers that go in

| Question | Claims | Needed | Enforced | If the claim is false |
|---|---|---|---|---|
| What does it point to? | `is_string(p)`: bytes up to a zero | yes, unless the C type is a struct that is only declared, which makes it a handle | a `String` with a zero byte inside is refused, as C would see less of it | C reads past the end |
| | `is_length_of(n, p)`: `n` elements of the C type; `is_size_of(n, p)`: `n` bytes | | `n` isn't a parameter in Lua. The wrapper passes what the memory knows | C reads or writes past the end |
| | `has_length(p, 2)`: always so many | | memory that is shorter is refused | the same |
| | `is_one(p)`: one value | | the wrapper makes the place | the same |
| | `is_length_at(n, p)`: `*n` is the room before the call and the count after | | the wrapper sets `*n`, and refuses a count above the room | the same |
| | `is_data_for(p, callback)` | | always NULL: a Lua function has its own data | C reads address 0 |
| Does it hold addresses? | `is_plain(p)` | yes, for `void *` | addresses inside a struct have no reader or writer in Lua | checked code can write an address, and C follows it |
| Does C keep it? | `keeps_nothing(p)`; `is_kept_by(p, x)` with a handle or the result as `x`; `is_kept_forever(p)` | yes | what is kept stays alive as long as `x`, and can't be written to, unless `may_change(p)` | C uses memory that is freed |
| Does the call end it? | `releases(p)`; `releases_on_success(p)`, as for `realloc` | yes, as part of the question before | the handle is empty before C is called. Using it later raises an error | freed twice, or used after that |
| Does C write to it? | `only_reads(p)`. `const` in the header counts as this | no. Without it, a `String` can't go there | with it, memory that can't be written is accepted | a Lua string changes, also as a key in tables |
| Does it have to be prepared? | `is_ready_after(p, f)`: only once `f` has worked with this very object | **nothing asks for it**, see "What a C type doesn't ask" | a handle that isn't ready is refused | C reads what was never written |
| May it be NULL? | `may_be_null(p)` | no. Without it, `nil` is refused | by the type | C reads address 0, which kills the process |

### Numbers that go in

`is_length_of`, `is_handle(fd, Descriptor)`, `is_between(n, 0, 255)`, `is_one_of(whence, SEEK_SET, SEEK_CUR)`,
`is_flags(flags, O_RDONLY, O_CLOEXEC, ...)`, or `takes_any(n)`. A parameter with an `enum` type takes the constants of
that enum. **Needed**, since a number can be as dangerous as a pointer: `MAP_FIXED` in `mmap` replaces memory that is in
use, and an offset past the end of a text is a pointer. The same goes for number fields of structs that Lua fills in.
Whatever is claimed, a number outside of its C type raises an error: today `abs(2^32 + 5)` gives 5.

**If the bits of a number mean something, `takes_any` isn't allowed**, only `is_flags`. The wrapper collects the flags
of the list whose whole mask is in the number, and refuses it if any bit is left. So `O_TMPFILE` is refused although it
contains the bit of `O_DIRECTORY`. An unknown bit may be ignored today and mean something tomorrow: `open` ignores them,
and bit 26 became `O_EMPTYPATH`. For constants that aren't bits, a list is better for the same reason.

**What a flag changes belongs to that flag**: another parameter (`O_CREAT`, see "Variadic functions"), or other claims
about the memory, as `MSG_ZEROCOPY` makes the kernel use it after the call. A flag that needs a claim nobody has written
isn't in the list.

### Results

| Question | Claims | Needed | Enforced | If the claim is false |
|---|---|---|---|---|
| Which value means failure? | `is_failure(-1)`, `is_failure(MAP_FAILED)`, `is_failure(hb_blob_get_empty())` for an object that stands for failure, `never_fails()` | yes: a `-1` that looks like a count hides something | becomes `nil` | -1 is used as a count, or an address of -1 is read |
| | `is_failure_below(0)`: a smaller result is a failure, and its reason. `is_failure_if(ZSTD_isError)`: the library's own function decides, and `has_reason(ZSTD_getErrorCode)` names the one that gives the reason | | the reason is a second result. The functions that are asked have to take any result and never fail | the same |
| What do the places hold after a failure? | `is_written_on_failure(p)`, as for the position of an error in a pattern | no. Without it, they are `nil` | | a number that means nothing |
| Is the reason in `errno`? | `sets_errno()` | no. Without it, there's no second result | `errno` is set to 0 before the call and read right after it | a wrong reason, nothing worse |
| What does it point to? | as for parameters, and `is_same(result, p)`; `has_size_at(result, d_reclen)`: a struct whose size is in its own field | yes | text is copied at once. Each field and text is checked against the size that is really there, which can be smaller or larger than the struct | C's memory is read past the end |
| How long does it live? | `is_released_by(result, close)`; `points_into(result, x)`; `is_valid_until(result, f)`; `is_static(result)` | yes | see section 3 | used after it is freed, or never freed |
| May it be NULL? | `never_null(result)` | no. Without it, the result is `Optional` | the wrapper compares | a handle with address 0 |

The function named in `is_failure(f())` is called once, when the library is loaded. It needs `is_always_same(result)`
and `never_fails()`.

**A descriptor** also needs an answer to where writing to it leads: `is_new(result)` if it's a file, pipe or socket that
nobody had before. Without it, the handle can only be read (section 6).

### Callbacks

| Question | Claims | Needed | If the claim is false |
|---|---|---|---|
| When is it called? | `is_called_during(cb)`: only until this call returns; `is_called_until(cb, f)`: as long as something lives, or until `f` | yes. `is_called_on_other_threads(cb)` is never callable | a call into a callback that is gone |
| What does it get? | the claims above, for its own parameters, and `is_valid_during(p, cb)`: until the callback returns | yes | as above, the other way round |
| Is an object it gets one that others use? | nothing to claim if Lua has a handle to it, as the core compares addresses. Otherwise `is_new(p)`: it was made for this call, and nothing else depends on it | only to call something with it | C goes on with an object that was changed or freed |
| What does such an object need, if it's kept? | `is_kept_by(arguments, p)`: all that the running call was given | only to keep it | C uses memory that is freed |
| What to answer after an error in Lua? | `is_answer_after_error(cb, 0)` | only if it has a result | C goes on with a wrong answer |
| Is any answer safe? | `takes_any_answer(cb)` | only if it has a result | memory corruption inside C, see `qsort` in section 8 |

### Variadic functions

They need **cases**: `is_case(flags, O_CREAT)` in a claim with three parameters says that `open` has a third one then.
Each case is a function of its own in Lua, picked by the constant: `c.open(path, flags)` and `c.open_O_CREAT(path,
flags, mode)`. Claims about `c.open.O_CREAT` win over those about `c.open`, question by question. Each has its own list
of flags, so the first refuses `O_CREAT`: without a mode, C takes whatever is left in a register. The independent check
got a file with the setuid bit that way. A function without cases can't be called. Cases also serve functions that
aren't variadic but mean something else for some constant, such as `hb_blob_create` with its `mode`, or `ioctl`.

### Threads

No claim is needed while one thread runs Lua. A library's own threads can reach us only through a callback, which is a
claim above, or through memory it keeps, which is another. `is_thread_safe(f)` is worth collecting, as man-pages has it
for nearly every function, but nothing would use it.

### What a C type doesn't ask

`vfork` has the same C type as `getpid`, but returns twice and shares its memory with the child. Nothing in a header
shows that, and no source says of a normal function that it is normal. So this is on trust: **a function returns once,
in the thread that called it, unless a source says otherwise.** glibc marks some that don't (`returns_twice`,
`noreturn`). For the rest there's a list: `vfork`, `setjmp`, `longjmp`, `clone`, `pthread_exit`, and what installs
signal handlers.

**Nor does it show an order.** A block for the results of a match in PCRE2 can be created and then read before any match
has filled it. Then `pcre2_substring_copy_bynumber` follows a pointer that was never written. All claims about it are
true, and no question is left open. `is_ready_after(match_data, pcre2_match_8)` makes it safe, but only if somebody
thinks of it. So this is on trust, too: **a function can be called at any time in the life of what it's given, unless a
claim says otherwise.** Whoever looks up claims has to check that for each function that takes a handle.

## 2. The derived signature

In the order of the C parameters:

| In C, with claims | In Lua |
|---|---|
| a length, the data of a callback | nothing |
| a constant that is always the same | nothing |
| `is_string` | `String` |
| memory that C only reads | `View`: `get` and `size`, no `set` |
| memory | `Bytes`, `Floats` and so on: one type for each C element type |
| a struct, or several | the type of that struct, see section 3 |
| a place for one number that C fills | another result |
| a handle | its type. For a struct that is only declared, that is its C name |
| a number; `_Bool`, or a type its own header calls a boolean | `Number`; `Boolean` |
| a callback | `Function(...)`, derived in the same way with in and out swapped |
| `may_be_null` | `Optional` of the above |
| a result that can fail or be NULL | `Optional(T)` |
| `sets_errno` | one more result, `Optional(Number)` |
| a result of 0 or failure, and nothing else | `Boolean` instead of a `Number` that is always 0 |

`extends(Bytes, View)` holds, so memory goes where a `View` is wanted, and `view(s)` makes one from a `String` without
copying. No new rule of the type system is needed: all of these are declared types with `Method`s, or a handle, which is
one whose only method is `is_open`.

**Why this is sound.** In the core, each derived function is a constant, so Definition 10.5.5 asks for two things.

*Everything the program holds stays true.* Call this I:

- a memory object with size `n` has `n` elements that are allocated and filled with something, as long as it is open;
- nothing reachable from Lua holds an address that Lua can read or write;
- a `String` never changes;
- an open handle is one that C considers alive, and there is one for each C object.

Lua code alone can't break I: memory checks its range, and there's no way to make an address. A call can't break it if
its claims are true: C touches only what it was given or keeps (what it points to, lengths), all of that is alive
(keeping), what C ends is emptied first (releasing), and strings only go where C doesn't write.

*(i) The results have their types.* Each result is a new object that meets I by the claims on it; a number is a double,
or an error is raised; and NULL or a failure is `None`. *(ii) A call with arguments of the right types can go on*: every
check either passes or raises an error, which is `may_fail` in the core. The core allows a constant that takes a
function and calls it, so callbacks need nothing new.

This is an argument, not a proof, and it rests on section 6.

**If a fact is missing**, the function still has a type: "can't be called, because". Mentioning it is the error, once
for each place:

```
fonts.lua:12:14: `hb_blob_create` can't be called: nothing says whether C keeps `data` after the call
  looked in: HarfBuzz's comments (hb-blob.cc:53 is marked `(skip)`), hb.h
  a claim that says it: keeps_nothing(data), is_kept_by(data, result), or is_kept_forever(data)
```

It lists all that's missing for that function, and never says which answer is likely.

## 3. Memory, structs and handles

Only `lua/bind/core.lua` has `ffi`: memory, structs, handles, callbacks, and the loading of libraries. What it's told
to do comes from `derive` as plain data (`lua/bind/plan.lua`). A part of the program is given the functions it uses, by
name, with `bind.load(libraries.libc, { "open", "readlink" })`, by the file that starts it. Nobody gets a library, or
`ffi.C`.

**All that C may use is a cell**, with a count: an object of C's, or memory of ours. Its handle counts for one, each cell
that keeps it, and each running call that was given it. At zero, C frees it, and only then what it kept.

**Memory** is a table with the address and the size. The fields aren't visible to checked code, as the type doesn't have
them. `get` and `set` check with `not (i >= 0 and i < size)`, because of NaN.

- `m:part(from, n)` is another object, for "an offset and a length". It keeps the whole alive.
- **It can't be closed.** LuaJIT frees it when nothing has it any more, neither Lua nor C.
- **`set` also checks the count of its cell**, which isn't 0 while C has the memory. HarfBuzz checks a font once and then
  trusts it, so changing its bytes afterwards would be memory corruption in C.
- **Memory that C may still write to can't be kept as constant by something else**, and the other way round. That is also
  so for what C shows of such an object, as it can be the same bytes.
- New memory is filled with zeros, so nothing uninitialized can be read, also if C wrote less than it could.

**A struct** is memory with a function for each field: `infos:get_codepoint(i)`, and `set_codepoint` for writing. The
index of the struct is the first argument. What a claim says about a field is checked when it's set. New memory has zeros,
or the first number that is allowed. A field that nothing is claimed about can't be set and stays 0. If it's a pointer
that C reads, the struct can't be given to C. A field that holds an address is set to a memory or a handle, never read as
an address. The wrapper writes the addresses just before the call, and checks again what Lua put there. A record is
ordinary Lua on top, for whoever wants one.

Copying each struct into a record, as `types.md` says so far, is worse in two ways. It takes 45 times as long, and it
fails for fields nobody asked for: `readdir` gives a 64-bit number for each file, and if that's above 2^53, listing the
directory would raise an error. With functions, only reading that field does.

**A handle** is a table with C's value in it and a count, as in `types.md`: what C keeps something for counts, and what
reaches zero is freed. Four additions:

- **One C object has one handle.** The core has a table from addresses to handles. If C returns an object again, the
  same handle comes back, and C's second reference is given up at once. HarfBuzz does this: a table added to a face comes
  back as the very blob that was added. A handle that was closed stays closed: then a new one comes back.
- **A call blocks what it was given, and all that these keep**, until it returns: with a font, also its face and the
  face's memory. Using one of them in a callback raises an error, unless `may_be_used_during` is claimed. Closing one
  there takes effect afterwards. Without this, a callback could change the font that is being painted, and HarfBuzz
  would read freed memory.
- **An object that a callback gets** is looked up in that table. If it's there, it's that handle, and blocked like it.
  If not, nothing may be called with it, unless `is_new` is claimed. HarfBuzz gives the caller's font to
  `push_clip_glyph`, but a temporary one if the font is made bold or slanted. So a claim that they are the same would be
  false, and comparing isn't.
- **It's closed when the callback returns.** If something was told to keep it before, it lives as long as that, and with
  it everything the running call was given. That's how the bytes of an image stay while a font made from it uses them.
  Memory that such an object shows is copied, and an object that belongs to it can't be had, as its end wouldn't be
  noticed.

Building and attacking it added five rules:

- **Finalizers free nothing.** LuaJIT runs them in the middle of anything that allocates. They only write down that a
  handle is gone, and the next call that makes something frees it, before it looks at its arguments.
- **What frees is never compiled**, as C may call back then.
- **Nothing can be kept by what it needs itself.** The two would never be freed.
- **A library stays loaded** as long as the process runs. LuaJIT unloads one that nothing mentions, even if functions
  from it are still there. AddressSanitizer found this.
- **Two memories whose lengths C gets as one number** have to have the same size.

**Results that are pointers:** text and small structs are copied at once, but only as many bytes as a claim says there
are: an entry of `readdir` had between 24 and 720 bytes, where its struct has 280. So it doesn't matter how long C's
stay valid, and `is_valid_until` is harmless in nearly all cases, such as `strerror` and `hb_buffer_get_glyph_infos`.
Copying 1,000 glyphs costs 1 ns for each. Only what is too large to copy, such as a font's table, stays where it is, as
memory that keeps its owner alive.

**A pointer that means failure but isn't NULL**, such as `MAP_FAILED` from `mmap`, can't be noticed by the wrapper. So
each result that is a pointer needs a claim about failure, as numbers do. NULL shows as `Optional` in any case.

**Callbacks are checked Lua functions.** `types.md` wanted the wrapper to collect what C reports, but that needs a
wrapper written by hand for each library: HarfBuzz's color lines can only be read during the callback, and others want
an answer. The wrapper keeps an error, gives the claimed answer until C returns, and raises it then. Both are needed:

- An error that goes through C ends the process ("PANIC: unprotected error in call to Lua API").
- So does a compiled loop that calls C, which calls back ("bad callback"). So a wrapper isn't compiled if one of its
  arguments is a callback, or keeps one, as `hb_draw_funcs_t` does. `is_kept_by` says which those are.

LuaJIT has room for some hundred callbacks at once; one more is an error. One that is only called during a call is made
once for each function and used again. One that C keeps lives as long as what keeps it, also if another took its place.
**If its function mentions the very handle that keeps it, neither is ever freed**: LuaJIT holds on to the function, and
that to the handle. Such a handle has to be closed.

### Cost

| | Raw | Checked | |
|---|---|---|---|
| write 4 million pixels | 1.4 ms | 1.7 ms | the check leaves the loop |
| the same, with the size inside the memory itself (one `cdata`) | | 2.2 ms | so memory is a table |
| blend 4 million pixels | 5.1 ms | 5.8 ms | |
| read at scattered places, 4 million | 2.9 ms | 3.6 ms | the check can't leave the loop |
| read two fields of 1 million structs | 1.0 ms | 1.1 ms | |
| the same, and copy the array of 1,000 first | | 2.0 ms | |
| the same, and copy each struct into a record | | 51 ms | |
| `write` of 16 bytes to `/dev/null` | 74 ns | 66 ns | no difference beyond noise |
| `access` of a missing file, with the check for zero bytes and `errno` | 110 ns | 107 ns | likewise. The path was the same each time |
| `m:part(from, n)`, used and dropped | | 16 ns | |
| the same, stored | | 73 ns | |
| a handle without and with a finalizer | 20 ns | 497 ns | so small memory has none: LuaJIT frees it by itself |
| sorting 100,000 numbers: `table.sort`, `qsort` with a callback | 29 ms | 342 ms | callbacks are slow whatever the wrapper does |

## 4. Names, types, layouts and constants

**No compiler is needed.** Our reader for headers is 2,350 lines of checked Lua: tokens, preprocessor, expressions with
C's types and 64 bits, and declarations with their layouts. An `#include` that isn't found, or anything it doesn't
understand in what is used, is an error with its place. LuaJIT computes the layouts, too, when a library is loaded, and
the core compares both.

`tests/bind/all` lets clang compare what it reads, on both architectures:

| | Functions | Structs, and offsets | Constants |
|---|---|---|---|
| musl 1.2.6, all headers but 3 that need the kernel's, x86_64 | 1,413 | 299 and 1,586 | 7,816 |
| the same, aarch64 | 1,401 | 303 and 1,499 | 7,698 |
| HarfBuzz 15.2.0, both | 550 | 40 and 211 | 636 and 637 |

No layout and no value is wrong. It treats `long long` as `long`, which has the same size on both.

**Why not `cparser.lua`**, which the design wanted (3,109 lines, by Leon Bottou, MIT)? It does well on declarations:

| | Functions | Structs, and offsets | Macros with a number |
|---|---|---|---|
| musl 1.2.6, all 183 headers, x86_64 | 1,512, all right | 287 and 1,475, all right | 8,032, about 30 wrong |
| the same, aarch64 | 1,512, all right | 288 and 1,393, all right; LuaJIT refuses 3 with 128-bit numbers | 7,934, about 30 wrong |
| zlib 1.3.1, with what it includes | 193, all right | 17 and 42, all right | 458, 8 wrong: limits of C types |
| HarfBuzz 15.2.0, likewise | 550, all right | 22 and 110, all right | 85, 13 wrong: limits of C types. 515 constants of enums, all right |
| glibc 2.42, 12 headers | 614, all right | not compared | see below |
| SQLite, FreeType, Fontconfig, Wayland, xkbcommon, libuv, Vulkan, curl | 3,217, all right | not compared | not compared |

I also gave it the headers of 28 other packages, each file alone. Of those that clang reads, it read 527 and failed on
9: one in FFmpeg, and 8 in libva with one cause. It fails on ALSA's main header, too. The slowest took 1.6 s. It even
keeps glibc's attributes for lengths, which libclang drops.

**So it's good enough for declarations, and not for constants.** Its arithmetic is wrong without saying so:

- `256 >> 3` gives 0. So glibc's `S_IRGRP` is 0 instead of 32. That comes from the operators of our LuaJIT.
- `1U << 31` is negative, so `EPOLLET` is wrong. Above 2^53, values are rounded. `-5 / 2` is -3 and `-1 < 0u` is true.
- `sizeof` in a constant isn't computed. In an array's length, LuaJIT does it.

It also goes on without a word if an `#include` isn't found, and runs the name of an included file as Lua code. The
checker can't check it, as it's built on coroutines and generated code. So we have our own. A constant that can't be
evaluated is a missing fact like any other.

**Macros that take arguments** and `static inline` functions aren't in the library. Mentioning one says so. Most are
arithmetic, and are written in Lua: `inflateInit2`, `CMSG_DATA`, `S_ISDIR`.

**What a compiler defines by itself** (`__x86_64__`, `__LP64__`, `__CHAR_UNSIGNED__`) is a small table for each
platform. What the build defines (`HAVE_UNISTD_H`) is part of the library's entry.

**Platforms.** Headers are read each time a library is loaded: about 40 ms for the C library and 55 for HarfBuzz when the
machine has nothing else to do, claims included. Keeping what `derive` gives, with the hashes of the files it came from,
would avoid that. It's plain data, but nobody has built it. What differs between platforms:

| | Constants that differ | Structs that differ |
|---|---|---|
| glibc and musl, x86_64, 17 headers | 56 of 898, mostly `termios`'s speeds; 13 of the 56 are only the parser's mistakes | 0 of 28 |
| musl on x86_64 and aarch64 | 7 of 1,213, such as `O_DIRECTORY` and `O_NOFOLLOW` | 4 of 33, such as `stat` and `epoll_event` |

So constants and fields have to come from the header of the platform, and never be written into Lua as numbers.

### Where a library and its headers come from

**Our LuaJIT can't load the libraries of most distributions.** It is a musl program, and they are built for glibc. zlib,
SQLite, Wayland and HarfBuzz from this machine all fail with "symbol not found". glibc itself does load, into a process
that already has a libc. So the core reads what a library needs, and refuses one that needs another libc.

**Alpine's packages work.** They are built for musl, for both architectures, and the `-dev` package has the headers. A
package is a compressed tar, which Lua can read, so nothing has to be installed and nothing is run. There are 2,419
`-dev` packages for x86_64 and 2,411 for aarch64. I tried SQLite: it loads and answers its version. That doesn't cover
what has to come from the machine itself, such as graphics drivers (section 9).

### Noticing the wrong library

`lua/bind/library_file.lua` reads the file. Checked in this order:

1. **The architecture, and the libraries it needs.** One that the process doesn't have is refused.
2. **Every function used is there.** For what we ship, all 126 are, and all 544 that HarfBuzz's two main headers
   declare, on both platforms.

**The version isn't checked**, which is a gap: claims that are only seen in the code hold for one version, and the entry
says which one it is, but nothing compares that with the file. The design had `is_version(zlibVersion, ZLIB_VERSION)`
for it, and the build id of the file. Neither finds a library that was built with other options, so that a struct has
another layout.

## 5. From sources to claims

**A source is a program that reads one format and prints claims.** For each library there's a file of claims from each
source in `data/c/claims/`, in the annotation language. `from(source, place)` says where the claims of a function come
from. The programs are in `tools/claims/` and only run while claims are developed, except for the one that reads a
header's own comments, which is part of `lua/bind/`.

**Claims that were looked up** are in a file of the same kind. Each names its place: the file and lines, with the
version of the source, or the sentence of the documentation, so that anybody can check it there. Who wrote it down is in
git. There are two kinds:

```lua
--: function c.hb_blob_create
--:   is_length_of(length, data)
--:     documented("harfbuzz 15.2.0", "src/hb-blob.cc:55")
--: end

--: function c.hb_buffer_add_utf8
--:   takes_any(item_offset)
--:     seen_in_code("harfbuzz 15.2.0", "src/hb-buffer.cc:1872")
--: end
```

`documented` is a promise. `seen_in_code` only says what the code does now, and an update can change it. So for a
library that we ship, such a claim holds for that version only: with another one, the fact is missing until somebody has
looked again.

**The kernel is the user's own**, so that can't work for it. 14 claims on 11 functions say that it keeps nothing after
a system call, and only its code shows that. They hold for every kernel, and say why:

```lua
--: function c.poll
--:   keeps_nothing(fds)
--:     seen_in_code("linux 7.3.5", "fs/select.c:1026")
--:     concluded_for_every_kernel("linux 7.3.5", "Documentation/admin-guide/reporting-regressions.rst:63-66")
```

This is a conclusion, not a promise: the kernel may change anything "as long as no existing application or use case
breaks", and one that used memory after the call would break nearly every program. The rule only compares a newer kernel
with an older one. For kernels before 7.3.5, the reason is weaker: programs that rely on this ran on them too.

**The place has to settle the question.** A line that only passes a value on doesn't. For "keeps nothing", that's often
a search: every field in the source that could hold such a pointer, with the reason why each doesn't outlive the call.
HarfBuzz has 14 for a font, and 7 for a buffer. If no place settles it, nothing is written, and the fact stays missing.

This part knows nothing about C. A claim is a name and arguments about a subject, with a source; which claims answer the
same question is a table that C brings along. Settings and file formats can bring their own.

Four rules keep a reader from guessing:

1. **Notation is read, prose isn't**, except whole sentences from a fixed list. `On error, -1 is returned, and errno is
   set to indicate the error.` is one. 12 sentences answered the question about failure for 32 of the 40 functions of
   the C library. A sentence that isn't on the list says nothing. If a page describes several functions, a sentence
   counts only if it names this one and no other. Without that, `munmap` got the failure value of `mmap`.
2. **A source has to be about the same function.** The number of parameters and their types must fit the header. This
   caught 9 wrong ones among our 40 functions: `readdir` in section 2 of the man-pages, say, is another function than
   the one programs call, and the kernel's `sigprocmask` has four parameters.
3. **A source says whose function it describes.** glibc's header describes glibc, and Cppcheck's files no particular
   library. For musl these are something else, so they're only compared with, and never answer. The same goes for
   FreeBSD, bionic and Frama-C.
4. **What a notation leaves out isn't known.** A parameter without a note in HarfBuzz's comments says nothing about
   whether C keeps it. And a list of the values that exist doesn't say which are safe: syzkaller's flags for `mmap`
   include `MAP_FIXED`, as it looks for what breaks.

**Contradictions are errors: confirmed**, with a limit. I compared the answers to 289 questions, on direction, length,
range, NULL, failure and release. 70 had more than one source. 8 had different answers, and 2 of those really contradict
each other:

- `poll`: glibc says that C only writes the list, syzkaller that it only reads it, Cppcheck and FreeBSD that it does
  both. The last is right. If the first source had been taken, or the majority of two, that would have been luck.
- `mmap`: Cppcheck says in one file that `fd` starts at 0, in another at -1.

A third was my reader's mistake with `munmap`. The other 5 only look different: bytes against elements of one byte, and
two ways to release something. So the table of questions has to say which answers exclude each other. The error appears
where the answer is needed, and only then: the direction of `poll` isn't, so `poll` can be called. A contradiction is
resolved with `overrules("syzkaller", "poll")` and the place that shows it, `man2/poll.2`. That stays visible.

**Agreement proves nothing**, as sources copy from each other. Of the 242 answers that programs read, 228 have exactly
one source.

**Claims can be tested**, without a compiler. Memory is placed so that it ends where a page begins that nobody may
touch; what C should only read is made read-only; what it shouldn't keep is taken away after the call. A false claim
then kills the test's process. In a trial, it found a length that was one too large (`crc32`), `strtok` writing to its
argument, and `hb_blob_create` keeping its data in one mode, while the true claims survived. The kernel doesn't crash
but answers `EFAULT`, which also shows it. This only finds what a test reaches. It says "false", and never "true".

Of the 313 answers that were looked up, 193 were tested in a similar way, with values that should fail too. HarfBuzz ran
on 2,647 font files, most of them made to break it, with AddressSanitizer; 7 files took too long. Each of 6 calls that
broke a claim on purpose was reported. But an independent check found what my tests had missed: claims that are true one
by one and unsafe together. The core stops all it found; `tests/bind_test.lua` has them.

**The core is attacked** by random calls on a library that was written for it (`tests/bind/victim.c`). It checks how it is
used, and aborts if an object was freed or its memory changed. The calls close, free, collect garbage, fail inside of
callbacks and call back in. The same runs with AddressSanitizer. `tests/bind/mistakes` puts 100 mistakes into the core,
one at a time, and the tests notice 97. The other three take away precautions whose absence nothing can observe.

### The sources so far

The number is how many answers for these 121 functions a source gives. An answer with several sources counts for each.

| | | Answers |
|---|---|---|
| H | the library's own header: handles, `const`, enums | 19 |
| Hb | HarfBuzz's comments, in the notation of GObject Introspection (GI) | 118 |
| M | Linux man-pages: `buf[count]`, `_Nullable`, sentences on failure, cases of `fcntl` and `ioctl` | 51 |
| S | syzkaller's descriptions of system calls, also inside of structs | 52 |
| L | LLVM's table of what C functions don't keep (`BuildLibCalls.cpp`) | 14 |
| V | Vala's bindings for POSIX | 2 |
| | looked up, documented | 126 |
| | looked up, only seen in the code | 187 |

LLVM's table is the only source I found that says of ordinary C functions that they *don't* keep something. Clang
relies on it for every C library it compiles for, musl included.

## 6. What stays on trust

| Kind | Lines |
|---|---|
| LuaJIT, the kernel, and each library do what they do when used as claimed | |
| each claim is true: 555 answers for what we use, of which 187 only rest on code | 1,810 were looked up, 6,010 are from programs |
| the core, `lua/bind/core.lua`: the only file with `ffi`. No type checker sees it | 1,550 |
| what `derive` makes of claims and C types. The type checker accepts it, which rules out crashes and mix-ups, but not a wrong rule | 1,675, checked |
| the reader for headers. Its result can be compared with a compiler's by us, as above, though not on the user's machine | 2,350, checked |
| the readers of sources. A mistake is a false claim | 510 |
| each function can be called at any time in the life of what it's given, unless a claim says otherwise: see "What a C type doesn't ask" | |
| the header describes the loaded library, beyond what section 4 checks | |
| a function returns once and in the same thread, unless it's on the list | |
| files don't lead into our memory: see below | |

Compared with section 7 of `types.md`, no wrapper is trusted because of the file it is in, `sendmsg` and `recvmsg`
aren't written by hand any more, and what's on trust grows by claims and not by code.

The core is twice as long as estimated. Callbacks, structs with addresses and what may keep what take most of it.

### Files that lead into memory

A program that may write to any file can leave every guarantee. I tried it with calls that each keep their claims:

- Writing to `/proc/self/mem` changes the memory of the process. That file has many paths, such as `/dev/fd/../mem`, so
  comparing names doesn't help.
- Writing to a library that is loaded changes its code: a function that returned 42 returned 7. Shortening the file
  kills the process.
- A descriptor that another program sends can be either of these.

**What this layer promises: while the process runs, no call of a checked program changes its memory, whatever paths it
uses.** Four rules give that, and none looks at a path:

1. `open` only writes to files that it creates. `O_WRONLY` needs `O_CREAT` and `O_EXCL`, with which `open` fails if
   there is anything at that path. All else is opened for reading. That's all `everything` does today: it writes a new
   file and renames it.
2. A descriptor that was received can be read. It can be written to only if `stat` on `/proc/self/fd/N` says that it's a
   pipe or a socket.
3. `mmap` isn't offered, so a file that gets shorter harms nobody.
4. Libraries are loaded before checked code runs, or from a copy in memory that is sealed. The kernel then refuses to
   change it. HarfBuzz loads that way in 1.3 ms, and works.

**What it can't promise:**

- **The next start.** `rename` can put a new file in the place of a library, of `bin/luajit`, or of a Lua file. The
  running process isn't affected, but the next one runs it.
- **What other programs do for us.** A program can be asked to write to our files. If it runs as the same user and is
  allowed to debug us, it can write to our memory. `prctl(PR_SET_DUMPABLE, 0)` stops the second, but debuggers and
  core dumps too, so I'd leave it out.
- **File systems that lie**: one that a program provides itself, or old NFS, where `O_EXCL` isn't kept.

**So whoever hands out files has to ensure two things:**

- No checked program can create, rename or delete anything where `everything` itself, its libraries or its Lua files
  are. This layer could only do that by judging paths, so it belongs where directories are handed out.
- If a program needs to change a file that exists, that's a function of its own, and part of the core. It opens the file
  and looks at what it got before it gives it away: an ordinary file, not in `/proc` or `/sys`, and not one that is
  loaded, by device and number. Nothing needs it today.

Reading is harmless in all of this: `/proc/self/mem` gives numbers, and there's no way to make an address of them.

## 7. Every C function the library uses

126: 40 of the C library, 6 of zlib, 80 of HarfBuzz. 12 aren't needed from C:

| Functions | |
|---|---|
| `inflateInit2_`, `inflate`, `inflateReset`, `inflateEnd`, `crc32`, `zlibVersion` | **not needed from C.** `lua/system/inflate.lua` does the same in checked Lua, with the same errors: 60,000 damaged inputs were accepted or refused alike. It takes four times as long: 30 to 40 ms instead of 8 for a font of 1.8 MB. zlib and its two binaries go away once `lua/` uses it |
| `realpath`, `free` | **not needed**: a loop over `readlink`, which is callable, about 30 lines. It is the only use of `free` |
| `strerror` | **not needed**: a table of names, from the constants in `errno.h` |
| `memmove` | **not needed**: the core has to have it for memory, with the ranges checked |
| `hb_tag_from_string`, `hb_tag_to_string` | **not needed**: four bytes as a number, and back |

The other 114, and the 7 functions that give HarfBuzz's objects for failure, raise 555 questions. A script took the
functions from `lua/`, their C types from the headers, asked the questions of section 1, and looked in the sources and
in the claims that were looked up. That includes the parameters and results of the 19 callbacks, whether a `void *`
holds addresses, which pointers mean failure, number fields that Lua fills in, and where writing to a new descriptor
leads.

| | Answers | Callable | C library | HarfBuzz |
|---|---|---|---|---|
| what programs read | 242 | 12 of 121 | 7 of 36 | 5 of 85 |
| and what was looked up | 555 | 118 of 121 | 34 of 36 | 84 of 85 |

The numbers of callable functions are from `derive`, on both architectures, and the answers from that script. It had
counted three more from programs, and `munmap`. In Lua, the 118 are 121 functions, as `open`, `fcntl` and
`hb_blob_create` have two cases. Of all functions that the headers declare, 52 of 503 can be called from the C library,
and 92 of 550 from HarfBuzz.

Of the 104 functions that only looked-up claims make callable, 19 rest on documentation alone: `kill`, `socket`, `open`,
`lseek`, `fcntl`, `ftruncate`, `munmap`, `access`, `mkdir`, `opendir`, `hb_blob_create`, `hb_buffer_create`,
`hb_draw_funcs_create`, `hb_paint_funcs_create`, and five of the seven objects. For the others, at least one claim is
only seen in the code, mostly that C doesn't keep something: nobody writes that down.

It's still taken for granted that a type called `hb_bool_t` is a boolean.

### Three libraries that nobody had looked at

With only their headers, from Alpine's `-dev` packages, all three could be read without a change, and clang agrees on the
layouts and values. None of their functions can be called then: 82 of Expat 2.11.0, 72 of Zstandard 1.6.0, 237 of PCRE2
10.49. The errors say which facts are missing, and where in the header. For 19 functions they were looked up, and
then parsing XML with callbacks, compressing, and matching patterns worked. That took five new words, which are in
section 1: a failure that only the library's own function recognizes, or that is any negative number; the function that
gives its reason; what places hold after a failure; and an object that isn't ready yet.

What still can't be said there: a list of strings that ends with NULL, which is how Expat gives attributes; and an array
whose length another function gives, such as the positions of a match.

### The three that aren't callable

| Function | What can't be said | Needed? |
|---|---|---|
| `mmap` | Whether the memory can be read or written depends on `prot`. Reading beyond the end of the file kills the process, and so does shortening the file later | no. Files can be read. Wayland's shared memory can be filled with `write`: 0.4 ms for 1920×1080. I haven't tried that with a compositor |
| `hb_paint_funcs_set_push_clip_path_start_func` | The callback leaves a pointer in a place, and there's no name for what's in a place | no. HarfBuzz 15.2.0 never calls it when it paints a font |

`munmap` isn't offered, as nothing would give it an argument.

### What changes for `everything`

- `mmap` goes, see above.
- `F_SETFL` gets what `F_GETFL` gave, plus `O_NONBLOCK`. That has other bits, which are refused now. They have to be
  taken out first.
- Text and struct fields are read through the core, `language` in the font's names included.

### What else the claims can't say exactly

Here the claims are safe but say less, or more, than what's true:

- **A glyph's memory in a buffer** is valid until the buffer changes, and there's no word for "any call that changes
  it". It's copied at once, so nothing goes wrong.
- **`hb_paint_push_clip_path_start_func_t`** returns an object that is used until another callback is called. The claim
  keeps it as long as the callbacks.
- **Blocking is coarse.** During a call, nothing can be done with what it was given, not even reading. That is enough
  for `everything`; another library may need many `may_be_used_during`.
- **States.** Changing an object after `hb_draw_funcs_make_immutable` does nothing, without a word. Adding text to a
  buffer that holds glyphs is a mistake that HarfBuzz only checks with asserts, which our build leaves out. It did no
  harm in my tests.
- **A failure that is also an answer.** `hb_face_count` gives 0 for a broken file and for a collection without fonts,
  `hb_ot_name_get_utf8` for a missing name and an empty one.
- **The scale of a font** is limited to 2^30 on both sides. At 2^31 - 1, HarfBuzz computes something that C leaves
  undefined. The exact limit isn't written anywhere; this one was tested.
- **A parameter that we always pass the same**, such as NULL to `mmap`, has no claim. It's a comment.

### All of them

"Read" is how many questions the sources that programs read answer, and which sources: the letters are in section 5.
"Documented" and "In the code" count the answers that were looked up.

| Functions | Read | Documented | In the code | What can't be said |
|---|---|---|---|---|
| `clock_gettime` | 2: M S | 1 | 1 |  |
| `getuid`, `getpid` | 1: M |  |  |  |
| `kill` | 1: M | 2 |  |  |
| `socket` | 1: M | 4 |  |  |
| `connect` | 4: M S | 1 | 1 |  |
| `sendmsg` | 8: M S | 2 | 1 |  |
| `recvmsg` | 8: M S | 3 | 1 |  |
| `poll` | 4: M S | 2 | 1 |  |
| `open` | 3: M S L | 4 |  |  |
| `close` | 2: M S |  |  |  |
| `read`, `write`, `readlink` | 6: M S L |  |  |  |
| `lseek` | 2: M S | 2 |  |  |
| `fcntl` | 4: M S | 1 |  |  |
| `pipe2`, `memfd_create` | 2: M S | 2 | 1 |  |
| `ftruncate` | 2: M S | 1 |  |  |
| `mmap` | 4: M S | 7 |  | what `prot` allows; how far it can be read |
| `munmap` | 3: M S | 2 |  |  |
| `stat`, `rename` | 5: M S L |  |  |  |
| `access` | 2: M L | 2 |  |  |
| `getcwd` | 3: M S | 2 | 1 |  |
| `mkdir` | 3: M S L | 1 |  |  |
| `unlink` | 3: M S L |  |  |  |
| `opendir` | 3: M L V | 1 |  |  |
| `readdir` | 1: M | 3 | 1 |  |
| `closedir` | 2: M L V |  |  |  |
| `sigemptyset`, `sigpending` | 1: M | 1 | 1 |  |
| `sigaddset`, `sigismember` | 1: M | 2 | 1 |  |
| `sigprocmask` | 1: M | 3 | 2 |  |
| `sigtimedwait` | 1: M | 5 | 3 |  |
| `hb_direction_from_string`, `hb_script_from_string` | 2: Hb |  | 1 |  |
| `hb_language_from_string` | 3: Hb |  | 2 |  |
| `hb_blob_create` | 2: H Hb | 7 |  |  |
| `hb_blob_destroy`, `hb_face_destroy`, `hb_font_destroy`, `hb_buffer_destroy`, `hb_set_destroy` | 1: Hb |  |  |  |
| `hb_face_count`, `hb_face_get_upem`, `hb_face_get_glyph_count`, `hb_buffer_set_language`, `hb_face_collect_unicodes` |  |  | 2 |  |
| `hb_face_create` | 1: Hb |  | 3 |  |
| `hb_font_create` | 1: Hb |  | 2 |  |
| `hb_font_set_scale` |  |  | 3 |  |
| `hb_font_set_variations`, `hb_buffer_add_utf8` | 2: Hb |  | 4 |  |
| `hb_font_get_extents_for_direction` | 1: H | 1 | 2 |  |
| `hb_font_get_glyph_extents` | 1: H | 1 | 3 |  |
| `hb_buffer_create`, `hb_draw_funcs_create`, `hb_paint_funcs_create`, `hb_blob_get_empty`, `hb_face_get_empty`, `hb_set_get_empty`, `hb_draw_funcs_get_empty`, `hb_paint_funcs_get_empty` | 1: Hb | 1 |  |  |
| `hb_buffer_clear_contents`, `hb_buffer_guess_segment_properties`, `hb_draw_funcs_make_immutable`, `hb_paint_funcs_make_immutable` |  |  | 1 |  |
| `hb_buffer_set_direction`, `hb_buffer_set_script`, `hb_buffer_set_cluster_level`, `hb_buffer_allocation_successful`, `hb_style_get_value`, `hb_ot_color_has_paint`, `hb_ot_color_has_layers`, `hb_ot_color_has_png` | 1: H |  | 1 |  |
| `hb_glyph_info_get_glyph_flags`, `hb_color_line_get_extend` |  | 1 | 1 |  |
| `hb_buffer_get_glyph_infos` | 3: Hb |  | 3 |  |
| `hb_buffer_get_glyph_positions`, `hb_paint_funcs_set_push_transform_func`, `hb_paint_funcs_set_pop_transform_func`, `hb_paint_funcs_set_push_clip_rectangle_func`, `hb_paint_funcs_set_push_clip_path_end_func`, `hb_paint_funcs_set_pop_clip_func`, `hb_paint_funcs_set_color_func`, `hb_paint_funcs_set_push_group_func`, `hb_paint_funcs_set_pop_group_func` | 3: Hb | 1 | 2 |  |
| `hb_shape` | 2: Hb |  | 7 |  |
| `hb_draw_funcs_set_move_to_func`, `hb_draw_funcs_set_line_to_func`, `hb_draw_funcs_set_quadratic_to_func`, `hb_draw_funcs_set_cubic_to_func`, `hb_draw_funcs_set_close_path_func` | 3: Hb | 2 | 3 |  |
| `hb_font_draw_glyph_or_fail` | 1: H | 2 | 3 |  |
| `hb_color_line_get_color_stops`, `hb_ot_name_get_utf8` | 2: Hb | 1 | 5 |  |
| `hb_paint_funcs_set_push_clip_glyph_func` | 3: Hb | 1 | 3 |  |
| `hb_paint_funcs_set_push_clip_path_start_func` | 3: Hb | 5 | 2 | what is in `draw_data` |
| `hb_paint_funcs_set_image_func` | 3: Hb | 3 | 7 |  |
| `hb_paint_funcs_set_linear_gradient_func`, `hb_paint_funcs_set_radial_gradient_func`, `hb_paint_funcs_set_sweep_gradient_func` | 3: Hb | 3 | 3 |  |
| `hb_font_paint_glyph_or_fail` | 1: H | 3 | 4 |  |
| `hb_blob_get_data` | 4: Hb |  | 2 |  |
| `hb_face_reference_table`, `hb_language_to_string`, `hb_ot_color_glyph_reference_png` | 1: Hb | 1 | 2 |  |
| `hb_face_builder_create`, `hb_set_create`, `hb_font_get_empty`, `hb_buffer_get_empty` | 1: Hb |  | 1 |  |
| `hb_face_builder_add_table` | 1: H |  | 3 |  |
| `hb_set_next_range` | 3: H Hb |  | 3 |  |
| `hb_font_get_nominal_glyph` | 2: H Hb |  | 3 |  |
| `hb_ot_name_list_names` | 4: H Hb | 1 | 3 |  |
| `hb_ot_meta_reference_entry` | 2: H Hb |  | 2 |  |
| `hb_ot_var_get_axis_infos` | 2: Hb |  | 5 |  |
| `hb_ot_color_glyph_has_paint` | 1: H |  | 2 |  |
| `hb_ot_color_glyph_get_layers` | 2: Hb |  | 6 |  |

## 8. Functions that behave unusually

Those marked "ran" were tried in a wrapper that does what `derive` would.

| Function | What's unusual | Result |
|---|---|---|
| `recvmsg` | structs that point to memory that points to memory | works, ran. The claims are on the fields of `msghdr` and `iovec`, and syzkaller has all of them. Lua passes a list of memory; the wrapper builds the structs and gives back the lengths C wrote |
| the same | descriptors arrive as numbers inside of bytes | a case of `cmsghdr`: with `SOL_SOCKET` and `SCM_RIGHTS`, the data are descriptors that the caller owns. No source has that in notation; it's documented in unix(7) |
| `getline` | takes the address of a pointer, frees what is there, and leaves something new, also after a failure | works, ran: `is_null_before(lineptr)`, and the place is a result, released by `free`, copied as text |
| `realloc` | ends its argument only if it succeeds | `releases_on_success` says it. Its argument has to be a handle from `malloc`, so our own memory can't get there. Nobody needs it |
| `ioctl` | the constant decides everything | cases. Many constants contain direction and size, such as `DRM_IOCTL_VERSION`. `TIOCGWINSZ` doesn't; man-pages has a page for it and many others |
| `ioctl`, `setsockopt` | a struct in the bytes can hold an address | **broke the first version**, which only asked for a length. `is_plain` comes from this |
| `qsort` | a comparison that contradicts itself | **can't be offered.** No type says that answers have to be consistent, and glibc's `qsort` had a [memory error](https://www.qualys.com/2024/01/30/qsort.txt) with ones that aren't, up to 2.38. `takes_any_answer` stays missing. `table.sort` is faster |
| HarfBuzz's callbacks | a font closed inside of its own callback; an error; a second call | see section 3: a count, a kept error, and refusal |
| the same | a callback changes the font that is being painted | **broke the last version**: it had a second handle, which nobody blocked. Now it's the same one, see section 3 |
| the same | a callback keeps the image it got | **broke the last version**: the font's memory could be freed. Now the image keeps it |
| `hb_face_reference_table` | gives back an object that already has a handle | **broke the last version**. See "one handle" in section 3 |
| `open` | flags that ask for one more argument, and unknown ones that are ignored | **broke the last version**, which took any number. Now there are two lists |
| `write` | a file can be memory or code | **broke the last version**. See section 6 |
| `hb_paint_push_clip_path_start_func_t` | a callback that returns a handle C uses after it returned | documented in a comment, but only in prose. See section 7 |
| `hb_blob_create` | whether C keeps the data depends on an argument | cases of `mode` |
| the same | the data may not change while C keeps it | **broke the first version**, see `set` in section 3 |
| `mmap` | a flag that replaces memory in use | `is_flags` without `MAP_FIXED` |
| `inflate` | a struct that lives across calls and holds pointers to memory of the last call | `is_kept_by(next_in, strm)`: the stream keeps the memory. Works, but needs more claims than any other |
| `vfork` | returns twice | **not found from the claims**; it's on a list, see section 1 |
| `readdir` | NULL means the end or an error | `errno` is 0 before the call. Both are `nil`; at the end there's no second result |
| the same | the entry is shorter than its struct | **broke an earlier version**, which copied the struct. It can also be longer, up to 720 bytes in a test. `has_size_at` |
| `mmap` | a file that gets shorter | **can't be offered**: `has_length` is true when the call returns, and false later |

## 9. What the user decides

### Libraries of the machine itself

Alpine's packages cover libraries that a program brings along. Graphics drivers are built for the distribution's libc:

```
vulkan.lua:3:15: libvulkan.so.1 needs libc.so.6, and this LuaJIT is built for musl
```

**Recommendation:** Alpine's packages first. If drivers are needed later, a second LuaJIT built for an old glibc.

## 10. What I couldn't determine

- **Whether the sources are right.** I compared them with each other and checked a few by hand. The questions with one
  source, most of them, could be wrong without a sign.
- **Whether each looked-up claim is right.** A script checked that each quote is at the place it names. Whether it shows
  the claim is for a reader to judge, and 120 of the 313 answers weren't tested. For the largest functions, such as
  shaping, nobody has read every line: the claims rest on the search through all fields, and on tests.
- **How many functions of 1,000 libraries would be callable.** Names, types and layouts should work for nearly all. But
  zlib, Expat, Zstandard and PCRE2 show the normal case: precise prose, no notation, none callable without looking facts
  up. HarfBuzz has more notation than most, and still only 5 of 78 functions are callable from it. A program that reads a
  library's source could find more; [one from 2009](https://llvm.org/pubs/2009-06-PLDI-LibraryBindings.pdf) annotated about 40% of
  functions.
- **Which claims are unsafe together**, beyond those the check found. The rules of section 3 are meant to catch the
  kind, but only two libraries were tried.
- **aarch64 on a real machine.** The tests pass there in an emulator, HarfBuzz included.
- **Whether constants are right on glibc**, beyond the mistakes of the parser listed above.
- **How long the claims of a large library take to load.** All of them are read each time.
- **What a compiled loop keeps.** LuaJIT can hold on to an object that was the same each time the loop ran, until it
  throws the compiled code away. Such an object is closed late.

### What isn't built

- Libraries of the machine itself, see section 9, and unpacking Alpine's packages.
- Keeping what `derive` gave, and checking the version of a library: see section 4.
- A test of claims on a page that ends where nobody may read: only the trial of it exists.
- **The connection to the type checker.** `derive` gives each function's type and the types it mentions as text, in the
  notation of `types.md`; `tests/bind/all` checks that the checker reads them. What's left is that the checker takes
  `bind.load(libraries.libc, { ... })` with constant names as a declaration of these types, and shows what's missing
  there as its own errors. They already have its form.

## 11. What changes in `types.md`

Section 7 goes. Its counts with finalizers and its checks against NaN are kept here. Besides, "Structs are copied into
records" and "Callbacks never reach checked code" don't hold any more, "A pointer without a description is an error of
the generator" becomes an error where the function is used, and sections 4, 9 and 10 refer to section 7.
