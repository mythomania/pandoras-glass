# Calling C

Built in `lua/bind/`, and tested by `tests/bind_test.lua` and `tests/bind/all`. The library in `lua/` calls C in no other
way. It replaces section 7 of `types.md`, and uses the words of that document. Section 9 has what is open, and section 10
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

**Limits are the one kind of fact that can be missing without a sign.** Nothing in a header says that a function is only
for wheels, that two points may not be the same, or that an angle ends at π. So nobody can ask for it. This came up with
Box2D and Box3D; section 5 says how such facts are found, and what is left.

**Where facts come from.** On somebody's machine, `everything` reads what programs can read: headers, comments in a
fixed notation, tables. Nothing there asks a model, and what's missing stays an error. While a library's claims are
developed, agents and people may also look facts up, in the source code or in prose. They write them down as claims that
ship with it, each with the place that shows it.

**What it gives today.** All that the library uses can be called: 38 functions of the C library and 76 of HarfBuzz. Of
Box2D 487 of 506 functions can be, and of Box3D 533 of 578. The
numbers here and in section 7 are from before it moved, when it used 126 C functions, needed 114 of them from C, and 7 more that name the
objects by which HarfBuzz reports failure. With what programs read, 12 of these 121 are callable. With claims that were
looked up, it's 118. The other three aren't needed (section 7). Neither number counts two questions that are answered
once for a library or a type, not for a function: whether it has to be started, and whether there's an order. That took
16 claims, all looked up.

## 1. Claims

Each question comes from the C type of a parameter or result. "Needed" says whether a call is refused without an answer.

### Pointers that go in

| Question | Claims | Needed | Enforced | If the claim is false |
|---|---|---|---|---|
| What does it point to? | `is_string(p)`: bytes up to a zero | yes, unless the C type is a struct that is only declared, which makes it a handle | a `String` with a zero byte inside is refused, as C would see less of it | C reads past the end |
| | `is_length_of(n, p)`: `n` elements of the C type; `is_size_of(n, p)`: `n` bytes | | `n` isn't a parameter in Lua. The wrapper passes what the memory knows | C reads or writes past the end |
| | `has_length(p, 2)`: always so many | | memory that is shorter is refused | the same |
| | `is_one(p)`: one value | | the wrapper makes the place | the same |
| | `is_length_at(n, p)`: `*n` is the room before the call and the count after; `is_size_at(n, p)`: both in bytes, only for memory that `is_plain` or of bytes | | the wrapper sets `*n`, and refuses a count above the room | the same |
| | `is_list_of_strings(p)`: addresses of texts, and NULL after the last | | a `List(String)`. The wrapper makes the list, and refuses a text with a zero byte. As a result: not built | the same |
| | `is_data_for(p, callback)` | | always NULL: a Lua function has its own data | C reads address 0 |
| Is any content safe? | `takes_any(p)` for a text or an array, `takes_any(T)` or `takes_any(T.field)` for structs, or what is said about a number, for a field | yes, unless C only writes there | fields are checked just before each call, also those that C wrote | an array of indexes is as dangerous as an index |
| Does it hold addresses? | `is_plain(p)`. For a struct that others start with, such as `sockaddr`, it means bytes of any length | yes, for `void *` | addresses inside a struct have no reader or writer in Lua | checked code can write an address, and C follows it |
| Does C keep it? | `keeps_nothing(p)`; `is_kept_by(p, x)` with a handle or the result as `x`, and `takes_reference(p)` if `x` gets one of its own; `is_kept_forever(p)`° | yes, also for each address inside of a struct: `keeps_nothing(p.bytes)` | what is kept stays alive as long as `x`, and can't be written to, unless `may_change(p)`° | C uses memory that is freed |
| Does the call end it? | `releases(p)`; `releases_on_success(p)`°, as for `realloc` | yes, as part of the question before | the handle is empty before C is called. Using it later raises an error. Only the function that `is_released_by` named for this very object may end it | freed twice, or used after that |
| | `releases_at(p)`: ends the object whose address is there, and leaves NULL, as `av_frame_free(AVFrame **)` does | | Lua gives the handle, and the wrapper makes the place | the same |
| What has to be in a place for an object? | `is_null_before(p)`: NULL, or C would take what's there for an object | yes, unless `only_writes(p)` | the wrapper makes the place, with NULL in it | C follows what is there |
| Does C write to it? | `only_reads(p)`. `const` in the header counts as this | no. Without it, a `String` can't go there | with it, memory that can't be written is accepted | a Lua string changes, also as a key in tables |
| Does it have to be prepared? | `takes_any_order(hb_font_t)`, once for the type; or `needs_order(T)`, and then for each function `is_ready_after(p, f)`°: only once `f` has worked with this very object, or `is_always_ready(p)` | yes, for a handle to an object of C's | a function that isn't always ready can't be called | C reads what was never written |
| Is it only handed back? | `is_only_handed_back(p)`: C never looks at what a `void *` leads to, as with user data | no | it's a whole `Number` in Lua, and no address | C follows a number |
| May it be NULL? | `may_be_null(p)`. With `is_one_of(p, NULL)` it's nothing else, and no parameter in Lua, such as the other side's address for `accept4` | no. Without it, `nil` is refused | by the type | C reads address 0, which kills the process |

° Understood, but not built: a function with such a claim can't be called. Section 10 has the list.

### Numbers that go in

`is_length_of`, `is_handle(fd, Descriptor)`, `is_between(n, 0, 255)`, `is_one_of(whence, SEEK_SET, SEEK_CUR)`,
`is_flags(flags, O_RDONLY, O_CLOEXEC, ...)`, or `takes_any(n)`. A parameter with an `enum` type takes the constants of
that enum. **Needed**, since a number can be as dangerous as a pointer: `MAP_FIXED` in `mmap` replaces memory that is in
use, and an offset past the end of a text is a pointer. The same goes for number fields of structs that Lua fills in.
Whatever is claimed, a number outside of its C type raises an error: today `abs(2^32 + 5)` gives 5.
`is_never(n, 0)` takes single numbers out of those that something else allows.

A number that stands for something that needn't be there, such as the one `dup` takes, is a number and no handle: `overrules` says
so where a source calls it one.

**If the bits of a number mean something, `takes_any` isn't allowed**, only `is_flags`. The wrapper collects the flags
of the list whose whole mask is in the number, and refuses it if any bit is left. So `O_TMPFILE` is refused although it
contains the bit of `O_DIRECTORY`. An unknown bit may be ignored today and mean something tomorrow: `open` ignores them,
and bit 26 became `O_EMPTYPATH`. For constants that aren't bits, a list is better for the same reason.

`is_flags` only says what may be added. What the number is without any of them, says `is_one_of`: `is_one_of(flags, 0)`,
or the access modes of `open`. If nothing does, that's a missing fact. The first version took 0 then, so leaving out a
claim allowed one more number.

**What a flag changes belongs to that flag**: another parameter (`O_CREAT`, see "Variadic functions"), or other claims
about the memory, as `MSG_ZEROCOPY` makes the kernel use it after the call. A flag that needs a claim nobody has written
isn't in the list.

### Results

| Question | Claims | Needed | Enforced | If the claim is false |
|---|---|---|---|---|
| Which value means failure? | `is_failure(-1)`, `is_failure(MAP_FAILED)`, `is_failure(hb_blob_get_empty())` for an object that stands for failure, `never_fails()` | yes: a `-1` that looks like a count hides something | becomes `nil` | -1 is used as a count, or an address of -1 is read |
| | `is_failure_below(0)`: a smaller result is a failure, and its reason | | becomes `nil` or `false`, and the reason the second result | the same |
| | `is_failure_if(ZSTD_isError)`°: the library's own function decides, and `has_reason(ZSTD_getErrorCode)`° names the one that gives the reason | | | the same |
| | `gives_error_number()`: 0 means that it worked, and all else is the reason, as with `posix_spawn` | | becomes `nil` or `false`, and the reason the second result | an error is taken for a result |
| What do the places hold after a failure? | `is_written_on_failure(p)`°, as for the position of an error in a pattern | no. Without it, they are `nil` | | a number that means nothing |
| Is the reason in `errno`? | `sets_errno()` | no. Without it, there's no second result | `errno` is set to 0 before the call and read right after it | a wrong reason, nothing worse |
| What does it point to? | as for parameters, and `is_same(result, p)`; `has_size_at(result, d_reclen)`: a struct whose size is in its own field; `has_length_from(result, f, x, 2)`: twice as many elements as `f(x)` says | yes | text is copied at once. Each field and text is checked against the size that is really there, which can be smaller or larger than the struct | C's memory is read past the end |
| | `is_string_at(p)`: a place for a text that C makes for us, with `is_released_by(p, av_free)` | | copied and ended at once | the same |
| How long does it live? | exactly one of `is_released_by(result, close)`; `points_into(result, x)`; `is_valid_until(result, f)`; `is_static(result)` | yes, also for a descriptor: `dirfd` gives one that isn't ours | see section 3 | used after it is freed, or never freed |
| Did this call make it? | `is_new(result)`: nobody else has it. `is_new_or_kept_by(result, x)`: new, or an object that `x` keeps | only if it keeps something | see "Ours to give" in section 3 | what it keeps is freed too early |
| May it be NULL? | `never_null(result)` | no. Without it, the result is `Optional` | the wrapper compares | a handle with address 0 |

The function named in `is_failure(f())` is called once, when the library is loaded. It needs `is_always_same(result)`
and `never_fails()`.

**A descriptor** also needs an answer to where writing to it leads: `is_new(result)` if it's a file, pipe or socket that
nobody had before. Without it, the handle can only be read (section 6).

### Fields of C's objects

Some libraries have no functions for what is in their objects: whoever uses them reads the fields, and writes some. **So a field of an object is a
function of its own**, with the same questions and claims as any other, only that the wrapper reads or writes the memory instead of calling C:

| | Claims | Enforced |
|---|---|---|
| `c.AVFrame_width(frame)` | none: a number is a number, whatever is in it | the handle, as for any function |
| `c.AVStream_time_base_num(stream)` | none. A path goes through structs inside of the object | |
| `c.AVFrame_linesize(frame, 0)` | none, for an array in the object | the index is less than the array's length |
| `c.AVDictionaryEntry_value(entry)` | `is_string(AVDictionaryEntry.value)` | copied at once |
| `c.AVFrame_data(frame, 0)` | `is_length_of(AVFrame.linesize, AVFrame.data)`, so many elements for each of them | copied at once. The length is read just before |
| `c.AVFormatContext_streams(context, 0)` | `is_length_of(AVFormatContext.nb_streams, AVFormatContext.streams)`, and `points_into(result, context)` in a block for the function `c.AVFormatContext.streams` | the index is less than what the other field says just then |
| `c.AVFrame_set_width(frame, 640)` | as for a parameter: which numbers are safe | the same |

`is_one(T.f)`: the address in a field leads to one struct, through which a path may go. If it's NULL, the result is `nil`. What is claimed about a field with an address has to be true whenever Lua can
have the handle. Reading is always possible, writing only with a claim in a block for the function that writes. **What an object may only have in some state**
says `is_only_for` as for any function, and here it can name fields, too: `is_only_for(frame, AVFrame.data.0, NULL)` for writing the width, as a larger one
would lie about a picture that is there. `is_never_for` is the opposite.

**What a union holds**, another field of the same struct says. The same two words say which, only that they are said of a field instead of a call:
`is_only_for(AVStreamGroup.params.tile_grid, AVStreamGroup.type, AV_STREAM_GROUP_PARAMS_TILE_GRID)`. Reading through a wrong member takes a number for an
address, so:

| | Enforced |
|---|---|
| An address in a union, or in anything that is in one | without such a claim, the function is missing, and the error says so. With it, the other field is compared just before each read. That is refused if it has another value |
| A number in a union | can be read without a claim, as a number is a number. A claim about it is enforced likewise |
| Unions in structs in unions | each needs its own claim. They are compared from the outside to the inside, so that no address is followed before what says that it's one. In a list, an index is compared with the length in between |
| NULL on the way | the result is `nil`, as without a union |
| Writing a number into a union | needs the claim, else it could end up in an address |
| Writing the field that decides, or anything that shares bytes with it | never possible, as another kind of address would be taken for the one that is there. Only the library changes it |

**One element of an array of addresses** is a field of its own, `AVSubtitleRect.data.0`, as each can point to something else. Claims about it count for that element alone.

**How much memory an address leads to** is said as for parameters: `has_length(AVSubtitleRect.data.1, 1024)`, or
`has_length_times(AVSubtitleRect.data.0, AVSubtitleRect.linesize.0, AVSubtitleRect.h, 0)` for the product of two fields, minus the last number each. Both are read just before the
memory is given out, and a number below 0 is an error. **Lua can't write a field that says a length**, as a larger number would lead beyond the memory.

A claim can be about any struct around the field, as those in unions often have no name: `AVStreamGroup.params.tile_grid` goes through an unnamed union. The
number that decides is in the struct that the claim begins with, and has at most 32 bits.

**A function that takes several fields of one object** gets the object: `is_field_of(src_data, AVFrame.data)`, `is_field_of(width, AVFrame.width)` and so on. The
first of these parameters is the object in Lua, and the others are none. So the addresses, the lengths of the rows and the format always belong together.
If C wants the same whole numbers in a larger type, as `av_image_fill_color` does with `linesize`, it gets a list of its own with all of them. Only if it just reads them, and none can
change by it.
This may also make a case: `c.av_dict_get_string.AVStream`.

### Callbacks

| Question | Claims | Needed | If the claim is false |
|---|---|---|---|
| When is it called? | `is_called_until(cb, x)`: as long as `x` lives; `is_called_during(cb)`: only until this call returns, and by the thread that made it | yes | a call into a callback that is gone |
| By which threads? | `is_called_on_other_threads(cb)`; `is_called_on_same_thread(cb)` | yes, if the library starts threads and keeps the callback | two threads run Lua at once |
| By which functions? | `is_called_through(cb, x)`: only by calls that are given `x`, or something connected to it | no. Without it, any function of the library may call it | a compiled loop calls C, which calls back, and the process ends; or an object changes while C uses it |
| What does it get? | the claims above, for its own parameters, and `is_valid_during(p, cb)`: until the callback returns | yes | as above, the other way round |
| Is an object it gets one that others use? | nothing to claim if Lua has a handle to it, as the core compares addresses. Otherwise `is_new(p)`: it was made for this call, nothing else depends on it, and it needs nothing but what the call was given and what the library's callbacks are connected to. All of that is kept with it | only to call something with it | C goes on with an object that was changed or freed |
| What to answer after an error in Lua? | `is_answer_after_error(cb, 0)` | only if it has a result | C goes on with a wrong answer |
| Is any answer safe? | `takes_any_answer(cb)`; `answers_between(cb, 0, 10)` | only if it has a result | memory corruption inside C, see `qsort` in section 8 |

### Variadic functions

They need **cases**: `is_case(flags, O_CREAT)` in a claim with three parameters says that `open` has a third one then.
Each case is a function of its own in Lua, picked by the constant: `c.open(path, flags)` and `c.open_O_CREAT(path,
flags, mode)`. Claims about `c.open.O_CREAT` win over those about `c.open`, question by question. Each has its own list
of flags, so the first refuses `O_CREAT`: without a mode, C takes whatever is left in a register. The independent check
got a file with the setuid bit that way. A function without cases can't be called. Cases also serve functions that
aren't variadic but mean something else for some constant, such as `hb_blob_create` with its `mode`, or `ioctl`.
`c.syscall(SYS_x, ...)` in man-pages is read as a case, whose types are those of the page: `c.syscall_SYS_landlock_restrict_self`.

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

A function that the header marks with `noreturn` or `returns_twice` can't be called.

**Nor does it show an order**, so two questions ask for it that come from no single C type:

- **For each type of object: may its functions be called in any order?** A block for the results of a match in PCRE2 can
  be created and then read before any match has filled it. Then `pcre2_substring_copy_bynumber` follows a pointer that
  was never written. The answer is `takes_any_order(hb_font_t)` or `needs_order(pcre2_match_data)`. After the second,
  each function that takes one has to say `is_ready_after(match_data, pcre2_match_8)` or `is_always_ready(match_data)`.
  Without an answer, no function that takes such an object can be called. So a missing order is a missing fact, and
  nobody has to think of it. One question for each type is enough, as most have no order: HarfBuzz needs 13 answers, not
  one for each of the 82 parameters. It isn't asked for descriptors, as the kernel checks each call itself.
- **For each library: does it have to be started?** `needs_no_start()`. `is_started_by(sodium_init)` is understood, but
  not built: no shipped library needs it.

### More claims never hurt, and fewer never help

Whether a claim is missing, misspelled, about something that isn't there, true only for another version, or simply not
used by any rule: the function can be called with less, or not at all. The first version broke this in several ways, all
silently. Now:

- Each word says what its arguments have to be: a parameter, a constant, a function of the header, and so on. Anything
  else is an error. `is_kept_by(arguments, image)` had its two arguments the wrong way round, and was ignored.
- **A claim has to be about something that its word is for**: only an object can take a reference, and only a number can
  be the length of something. Otherwise it's an error. `is_static(data)` made a function callable about which nothing
  said whether C keeps `data`.
- **A claim that no rule used is an error** for that function. So nothing can be said and not heard. That also refuses a
  true claim which another one makes superfluous.
- Claims that can't both be true are an error, also between a function and its cases, a type and a function, and this
  version and an older one.
- Two tests try this out. One leaves out each of the shipped claims, one at a time: 888 times a function can't be called
  any more, and never one more. The other puts each word into each place of one function, in addition to what is true
  and instead of it. Somebody looked at each of the 128 ways that get through.
- No rule may take the absence of a claim as an answer. Where that is tempting, the header has to say it (`const`).

## 2. The derived signature

In the order of the C parameters:

| In C, with claims | In Lua |
|---|---|
| a length, the data of a callback | nothing |
| a constant that is always the same | nothing |
| `is_string` | `String` |
| memory that C only reads | `View`: `get`, `size`, `text` and `view`, a part of it, but no `set` |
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
one whose only method is `is_open`, and `get_number` if it's a number, such as a file descriptor. That number is for names
of the system that have it in them (`/proc/self/fd/7`); no function takes it for the handle.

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

**The checker gets these types from an ordinary file**: `tools/claims/keep.lua` writes `lua/c/libc.lua` and
`lua/c/harfbuzz.lua`, together with the wrappers and from the same plans. Each only declares types: `Library`, with a
field for each function and constant that both architectures have, and one type for each struct and object. A file that
uses C says so as it does for any other module, and is handed the library itself:

```lua
local libc = require("c.libc")
return function(c, memory)
	--: is(c, libc.Library)
```

So a wrong call is an error while writing, and the checker needs to know nothing about C. What it can't do is say *why* a
function isn't there: `no field 'mmap' on type Library`. For that there's `tools/claims/keep.lua why libc mmap`, which
lists the missing facts as below.

**If a fact is missing**, the function still has a type: "can't be called, because". Mentioning it is the error, once
for each place:

```
fonts.lua:12:14: `hb_blob_create` can't be called: nothing says whether C keeps `data` after the call
  looked in: HarfBuzz's comments (hb-blob.cc:53 is marked `(skip)`), hb.h
  a claim that says it: keeps_nothing(data), is_kept_by(data, result), or is_kept_forever(data)
```

It lists all that's missing for that function, and never says which answer is likely.

## 3. Memory, structs and handles

Only `lua/bind/raw.lua`, with what it needs of the system in `raw_linux.lua` and `raw_windows.lua`, uses `ffi`: it touches C's values, and `lua/bind/core.lua`, which has none, says when. What `derive`
decides is plain data (`lua/bind/plan.lua`), from which `lua/bind/wrappers.lua` writes one text of Lua for each function and each struct. They
can be printed and read: `data/c/kept/` has those that ship. Which things live how long is in `lua/bind/cells.lua`, which
knows no FFI and is checked. `lua/linux.lua`, which a program starts, opens both libraries with
`bind.all(libraries.libc)`: all functions that can be called, and nothing else. It hands them to `lua/linux/`, which has
files, sockets, descriptors and processes, and to `lua/text/harfbuzz.lua`. No other file gets them. For fewer functions,
there's `bind.load(libraries.libc, { "open", "readlink" })`. Nobody gets `ffi.C`.

### What the rules assume

Claims are written one by one and hold together. An attack on the first version found 13 kinds of calls that did harm,
nearly all with claims that were true: the rules had been judged by examples, and not against anything. This is what they
are judged against now.

**Things.** Everything that C may use is a *thing*. There are five kinds, by who ends it:

| | Who ends it |
|---|---|
| *ours*: memory that Lua made, or a `String` | LuaJIT, when nothing needs it any more |
| *owned*: an object of C's with a reference that is ours to give up | we, with the one function that a claim names for it |
| *borrowed*: an object or memory that lies inside others, its *owners*, or that is static | nobody apart from them |
| *shown*: an object that a callback was given | C, when the callback returns |
| a *callback* | we, when nothing needs it any more |

**One relation: a needs b.** As long as a is there, C may read b through it. It comes from `is_kept_by(b, a)`,
`points_into(a, b)` and `is_called_until(b, a)`, and for what a callback is shown from what the call may use. What
something needs isn't ended, and if it's ours, not changed.

**What is the same is decided by the declaration and the address, never by a name.** A type is a declaration in the
header of one library, under whatever names. Two types with one name are an error, and so are the types of two libraries
if one is given to the other. An object is its address, whichever function gave it; if it comes back as an object of
another type, that is an error. Numbers that stand for objects are told apart within their kind and library.

**Before each call, seven things hold.** Each rule of `derive` and each check of a wrapper is there for one of them:

1. *Alive.* What C is given is open, and so is all that it needs.
2. *Idle.* No call that is still running uses it. While a callback runs, C is in the middle of something: with what the
   call was given, with everything that is connected to that by needs, in either direction, and with everything that is
   connected to any callback of this library. A group is in use when one of its objects is, and the other way round.
3. *Apart.* Two arguments aren't the same thing, and neither needs the other, unless C only reads both. Two memories
   don't overlap, likewise. A claim is about its parameters, and nobody who writes one thinks of `list_append(l, l)`.
4. *Known.* Every value that C reads is one that a claim allows, at the moment of the call: numbers, texts, what memory
   holds, and each field of a struct. What C itself wrote into a struct is no exception, as one function may write what
   another can't take.
5. *Room.* Each length is right for each memory that it is about, in the unit of that claim.
6. *Ours to give.* What C ends is owned, by the function that ends it, and nothing else needs it. What C keeps lives as
   long as what keeps it. If that is borrowed, nobody knows how long it lives, so its owners keep. If it's owned, a claim
   has to say `is_new`: otherwise somebody else may have it as well, and go on with it after our reference is gone. What
   was only shown can only be kept by what `takes_reference`.
7. *Awake.* If the library has any callback, C may call it from every function, unless `is_called_through` says which
   object it takes. LuaJIT can't be called back from compiled code, so calls that can lead to one aren't compiled.

**After the call**, each result is one of these things, and exactly one claim says which.

**What the words mean** follows from this. These were too loose:

- `keeps_nothing(p)`: when the call returns, C has no address of it, nor of anything that it needs, and it's still
  there. LLVM's table only promises the first, also for `closedir` and `free`. That is another word,
  `is_not_captured(p)`, and only enough together with a claim that C only reads or only writes.
- It's about what `p` itself points to. Each address inside of a struct needs its own.
- `is_kept_by(p, x)`: x has its address, or that of something it needs, until x ends. x doesn't end it, and expects it
  not to change.
- `releases(p)`: the reference is given up *in this call*, and nobody goes on with what the object needed. A function
  that takes something over has no word yet.
- `points_into(p, x)`: valid as long as x is there, whatever is done with it. If something ends it earlier, that's
  `is_valid_until`, and only a copy is safe.
- `is_new(p)`: this call made it, nobody else has it, and it needs nothing that no claim names.
- An object can also be made in memory that the caller gives, as by `posix_spawn_file_actions_init`: `only_writes(p)`, `is_handle(p, T)` and
  `is_released_by(p, f)`. Then the wrapper gives the memory, which stays as long as the handle, and Lua only sees the handle.
- A claim about a type or a field holds for every function that takes it.

A claim that is true and incomplete can't be noticed, if no question asks for the rest. "Random libraries" in section 5
looks for those.

### How that is built

**All that C may use is a cell**, with a count: an object of C's, or memory of ours. Its handle counts for one, each cell
that keeps it, and each running call that was given it. At zero, C frees it, and only then what it kept.

**Memory** is a table with the address and the size. The fields aren't visible to checked code, as the type doesn't have
them. `get` and `set` check with `not (i >= 0 and i < size)`, because of NaN.

- `m:part(from, n)` is another object, for "an offset and a length". It keeps the whole alive.
- **It can't be closed.** LuaJIT frees it when nothing has it any more, neither Lua nor C.
- **`set` also checks the count of its cell**, which isn't 0 while C has the memory. HarfBuzz checks a font once and then
  trusts it, so changing its bytes afterwards would be memory corruption in C.
- New memory is filled with zeros, so nothing uninitialized can be read, also if C wrote less than it could.

**A struct** is memory with a function for each field: `infos:get_codepoint(i)`, and `set_codepoint` for writing. The
index of the struct is the first argument. What a claim says about a field is checked when it's set. New memory has
zeros, or the first number that is allowed. A field that nothing is claimed about can't be set and stays 0. If it's a
pointer that C reads, the struct can't be given to C. A field that holds an address is set to a memory or a handle,
never read as an address. The wrapper writes the addresses just before the call, and checks again what Lua put there. A
record is ordinary Lua on top, for whoever wants one.

Copying each struct into a record, as `types.md` says so far, is worse in two ways. It takes 45 times as long, and it
fails for fields nobody asked for: `readdir` gives a 64-bit number for each file, and if that's above 2^53, listing the
directory would raise an error. With functions, only reading that field does. Of the numbers beyond ±2^53, only the smallest with 64 bits is
given, -2^63: a Number has it exactly, and libraries use it for "none", as FFmpeg does with `AV_NOPTS_VALUE`.

**A handle** is a table with C's value in it and a count, as in `types.md`: what C keeps something for counts, and what
reaches zero is freed. Four additions:

- **One C object has one handle.** The core has a table from addresses to handles. If C returns an object again, the
  same handle comes back, and C's second reference is given up at once. HarfBuzz does this: a table added to a face comes
  back as the very blob that was added. A handle that was closed stays closed: then a new one comes back.
- **While a callback runs, everything that is connected to the call or to a callback of this library is blocked**: with a
  font, its face and the face's memory, and also what needs them. Using or closing one of them there raises
  an error. Without this, a callback could change the font that is being painted, and HarfBuzz
  would read freed memory.
- **An object that a callback gets** is looked up in that table. If it's there, it's that handle, and blocked like it.
  If not, nothing may be called with it, unless `is_new` is claimed. HarfBuzz gives the caller's font to
  `push_clip_glyph`, but a temporary one if the font is made bold or slanted. So a claim that they are the same would be
  false, and comparing isn't.
- **It's closed when the callback returns.** If something was told to keep it before, it lives as long as that, and with
  it everything the running call was given. That's how the bytes of an image stay while a font made from it uses them.
  Memory that such an object shows is copied, and an object that belongs to it can't be had, as its end wouldn't be
  noticed.

Building and attacking it added these rules:

- **Finalizers free nothing.** LuaJIT runs them in the middle of anything that allocates. They only write down that a
  handle is gone, and the next call that makes something frees it, before it looks at its arguments.
- **A handle's count can be taken over.** LuaJIT takes a collected handle out of a weak table first, and runs its finalizer
  some calls later. If C gives the same object again in between, both handles counted, and closing the new one didn't
  tell C until the old one's finalizer had run. Now the new one takes over the count.
- **What frees is never compiled**, as C may call back then. Until that is over, no handle can be used at all: what was
  connected to the freed object isn't known any more.
- **What C did is noted even if a callback failed**: the error is raised at the end of the wrapper. It was raised right
  after C before, and an object that the call had ended was never counted as ended.
- **Nothing can be kept by what it needs itself.** The two would never be freed.
- **A library stays loaded** as long as the process runs. LuaJIT unloads one that nothing mentions, even if functions
  from it are still there. AddressSanitizer found this.
- **Two memories whose lengths C gets as one number** have to have the same size.

**Results that are pointers:** text and small structs are copied at once, but only as many bytes as a claim says there
are: an entry of `readdir` had between 24 and 720 bytes, where its struct has 280. So it doesn't matter how long C's
stay valid, and `is_valid_until` is harmless in nearly all cases, such as `strerror` and `hb_buffer_get_glyph_infos`.
Copying 1,000 glyphs costs 1 ns for each. An object can't be copied, so for one `is_valid_until` isn't enough. Only what
is too large to copy, such as a font's table, stays where it is, as memory that keeps its owner alive.

**A pointer that means failure but isn't NULL**, such as `MAP_FAILED` from `mmap`, can't be noticed by the wrapper. So
each result that is a pointer needs a claim about failure, as numbers do. NULL shows as `Optional` in any case.

**Callbacks are checked Lua functions.** `types.md` wanted the wrapper to collect what C reports, but that needs a
wrapper written by hand for each library: HarfBuzz's color lines can only be read during the callback, and others want
an answer. The wrapper keeps an error, gives the claimed answer until C returns, and raises it then. Both are needed:

- An error that goes through C ends the process ("PANIC: unprotected error in call to Lua API").
- So does a compiled loop that calls C, which calls back ("bad callback"). So as long as a library has any callback of
  ours, a call is only compiled if each callback has `is_called_through`, and nothing that the call is given is
  connected to one.

LuaJIT has room for some hundred callbacks at once; one more is an error. One that C keeps lives as long as what keeps
it, also if another took its place. **If its function mentions the very handle that keeps it, neither is ever freed**:
LuaJIT holds on to the function, and that to the handle. Such a handle has to be closed.

### Values, ids, and asking the library

Box2D and Box3D have what no library before them had: structs that are passed as values, objects that are numbers in
such structs, and functions that say whether a value is good. All of this is general; section 7 has what it was tried on.

**A struct as a value.** A parameter takes a memory of that struct, and C gets its first element. A result is a new
memory with one element. Fields in it are checked as for any struct that C reads. If C gives back a struct with an
address and a length in it, what's there is copied at once, so it doesn't matter that it only holds until the next step.
A claim still has to say how long it's there.

**An id is a value that only names something**: `is_id(b2BodyId)`. It has no handle, needs nothing, and nothing ends it:
the body is there whether Lua has its id or not. The library knows what it names, so the library is asked, before each
call: `is_checked_by(b2BodyId, b2Body_IsValid)`, which an id has to have. So it doesn't matter *why* something is gone,
whether it was destroyed itself, with its body or with its world, and no claim has to say it. In Lua:

- an id is an object with `is_open()`. The same id is the same object, so `==` works, and it can be a key in a table;
- a result is `nil` if all its bytes are 0 and the library says that it's no valid id. An event about a shape that is gone
  still gives its id, which isn't open: a program needs it to clean up what it had for it;
- while a call of the library runs that can call back, none of its ids can be used, as for handles;
- **what an id keeps** (`is_kept_by(mesh, shapeId)`, `is_called_until(callback, worldId)`) lives until the library says
  that the id is gone. That's looked at now and then, not at the moment it happens: something may live longer than it has
  to, and never shorter.

Such ids have a generation of 16 bits. After 65,536 others in the same place, an old id names a new object. Then a program
moves the wrong body, and no memory is harmed.

**Asking the library** is general, too. The function is called just before the call, with what the call gets:

| Claim | The call goes on only if |
|---|---|
| `is_checked_by(T, f)` | `f(value)` is true: for each value of the type `T`, also inside of other structs |
| `is_only_for(x, f, v)` | `f(x)` is `v`, as for the functions of one kind of joint |
| `is_below(n, f, x)` | `n` is at least 0 and less than `f(x)` |
| `belongs_to(x, f, y)` | `f(x)` is the id `y` |
| `is_another(x, y)` | the two ids aren't the same |
| `is_at_most(x, y)` | the number `x` isn't larger than `y` |
| `is_only_through(x, g, f, v)` | `f(g(x))` is `v`: something about the body of a shape |
| `is_never_after(x, g)` | `g` was never called for this id |
| `is_true(x)`, `is_false(x)` | the truth value is that one |
| `are_apart(p, q, d)`, `are_apart_in_turn(p, d)` | two points are farther than `d` from each other; or each point of a memory from the next one, and the last from the first |
| `is_unit(v, d)` | the length of `v` is 1, give or take `d` |

A number in a struct can have narrower limits for one function than for others: `is_between(def.count, 3, 8)`.

`f` may have no effect and has to take any value of its type; that's part of what these claims say.

**Other words for values:** `is_finite(x)`: any number that a `float` can hold, without infinities and NaN. `is_bits(x)`: 64
bits that mean something to the caller, or a hash: two Numbers of 32 bits each, the low half first, as a Number can't hold
all of them. `starts_as(T, f)`: new memory of `T` has what `f()` returns, instead of zeros. `is_set_by_library(x)`: Lua
can read it, and has no function to change it; so it's what the library put there, or the zeros of new memory. If zeros
aren't allowed there, using it is an error that says that nothing has filled it yet.

**Memories that belong together.** These are about addresses inside of one struct:

| Claim | |
|---|---|
| `is_length_of(T.n, T.p)`, also for several | they have the same length |
| `is_count_of(T.n, T.p, 3)` | three elements of `p` count as one in `n`, as with the corners of triangles |
| `has_length_times(T.p, T.a, T.b, 1)` | the length is `(a - 1) * (b - 1)`, as for the cells of a grid of points |
| `are_below(x.p, x.n)` | each number in `p` is an index into the memory whose length is `n` |
| `are_together_between(x, 1, 4, x.p, x.q)` | the lengths of `p` and `q` add up to 1 to 4 |
| `is_handle(T.p, K)` | an object belongs there, and not memory |

**What only the library can make.** A snapshot of a world is bytes, and loading it trusts them: one changed byte can end
up as an index. `is_sealed(p)` says that Lua can't write what the function put there, and `is_from(p, f)` that only what
`f` made is accepted, whole. So a snapshot can be kept and restored while the program runs. **It can't be read back from a
file**, as nothing shows then who wrote it.

**Something can be unfinished.** `is_unfinished_until(recording, b3World_StopRecording, worldId)`: from this call on, what
needs `is_finished(recording)` refuses it, until the function named was called for that id.

**Callbacks for one call** (`is_called_during`) are made before it and freed after it. A field of a struct can be one, too.

**LuaJIT can't give a callback a struct as a value.** So the wrapper tells it what the calling convention makes of one:
an id of 8 bytes is a 64-bit number, two floats are a `double` on x86_64 and two `float`s on aarch64. `lua/bind/passing.lua`
has these rules, from the two documents that define them. A struct of more than 16 bytes is on the stack on x86_64, after
all registers. The callback then declares enough numbers to use those up, and the struct after them. On aarch64 it's the
address of a copy.

**The bits of a floating-point number can be anything, and LuaJIT doesn't look at them.** It writes `nil`, booleans and its
own addresses as NaNs with certain bits. A program that wrote bytes and read them as a `double` got a boolean, and could
as well have made a table at an address of its choice. So the bits are looked at before a number is read from memory, and
C isn't given such a NaN to read. Section 6 has what's left.

**Threads of the library.** `starts_threads(n, 1)`: with more than 1, the library starts threads. `is_called_on_other_threads(cb)`:
those may call the callback. Lua runs in one thread, so a library can have one or the other: whichever a program uses
first, the other is an error from then on. Threads that call nothing of ours are harmless. If a library has a claim of
the first kind, each callback that it keeps needs one about its threads.

### Cost

**A call that can lead to a callback of ours costs about 1.4 µs instead of 22 ns**: it isn't compiled, and all that is
connected is marked. HarfBuzz only calls the ones it has through the object they were set on (`is_called_through`), so
that only holds for drawing and painting a glyph. Without this word, it held for shaping and for looking up each
character, too, as soon as one glyph had been drawn.

**What checked memory costs in the library**, compiled, against the same code with pointers before. Pixels and bytes are
the same:

| | Before | Now |
|---|---|---|
| fill 1920×1080 | 390 µs | 395 µs |
| blend a color over 1920×1080 | 3.2 to 3.6 ms | 3.6 ms |
| one glyph of 12×16 pixels | 0.45 µs | 0.71 µs |
| an image of 64×64 | 9.0 µs | 11.4 µs |
| a rounded rectangle of 400×300 with a border | 133 µs | 188 µs |
| a line through 200 points | 742 µs | 738 µs |
| scroll 1920×1000 up; 800×800 to the right | 503 µs; 180 µs | 99 µs; 487 µs |
| rasterize a glyph at 18 px, HarfBuzz's callbacks included | 12 µs | 30 µs |
| a color glyph with a gradient, 60 px | 490 to 540 µs | 110 to 165 µs |
| decode a PNG of 512×512, by filter | 1.6 to 10.7 ms | 5.6 to 17 ms |
| decompress a font of 1.8 MB, zlib before | 5.4 ms | 18 ms |
| draw a page of 5,000 letters | 0.8 to 0.9 ms | 1.1 to 1.4 ms |
| lay it out | 1.4 to 1.5 ms | 1.8 ms |

Each access is checked, also in these loops. Only whole rows are an operation of the core: `fill` and `copy`, which
check once. Checking a row once before a loop over it needs an access without a check, and nothing would keep others
from using that.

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

An id costs almost nothing, a struct that is passed as a value costs a lot, as LuaJIT doesn't compile such calls. With
Box2D, the first column in C:

| | C | here |
|---|---|---|
| the angular velocity of a body: an id in, a number out | 4.2 ns | 5.4 ns |
| the position of a body: a struct of two floats out | 5.6 ns | 574 ns |
| pushing a body: such a struct in | | 253 ns |
| making and destroying a body | 53 ns | 5,800 ns |

So asking for 1,000 positions 60 times a second takes 3.4% of a core. `b2World_GetBodyEvents` gives all that moved as one
memory, which is read at full speed.
| sorting 100,000 numbers: `table.sort`, `qsort` with a callback | 29 ms | 342 ms | callbacks are slow whatever the wrapper does |

## 4. Names, types, layouts and constants

**No compiler is needed.** Our reader for headers is 2,350 lines of checked Lua: tokens, preprocessor, expressions with
C's types and 64 bits, and declarations with their layouts. An `#include` that isn't found, or anything it doesn't
understand in what is used, is an error with its place. LuaJIT computes the layouts, too, when a library is loaded, and
the core compares both.

`tests/bind/all` lets clang compare what it reads, on both architectures:

| | Functions | Structs, and offsets | Constants |
|---|---|---|---|
| musl 1.2.6, all headers but 3 that need more of the kernel's than we have, x86_64 | 1,413 | 299 and 1,586 | 7,816 |
| the same, aarch64 | 1,401 | 303 and 1,499 | 7,698 |
| HarfBuzz 15.2.0, both | 550 | 40 and 211 | 636 and 637 |
| Box2D 3.2.0, and the headers of the C library that it includes, both | 748 | 170 and 939 | 304 and 305 |
| Box3D 0.1.0, likewise | 848 | 221 and 1,358 | 353 and 354 |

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

### What is kept between starts

Reading headers and claims and deriving takes 100 to 200 ms, which is too much for each start. So the wrappers are
written before `everything` ships, by `tools/claims/keep.lua`, one file for each library and architecture in
`data/c/kept/`. It has the text of the wrapper for each function that can be called, what it declares in C, and every
constant. An index at the start says where each is, so a program only reads what it uses.

**What is kept is code, and as trusted as the core.** So it has to be as readable. This is `closedir`:

```lua
local core, library = ...
local C = library.find("closedir")

return function(it)
	core.handle("closedir, it", library.kinds.DIR, it)
	local cell = core.ending("closedir", it, "closedir", false)
	if not cell then return end
	local call = C
	if library.callback_count > 0 then call = core.calling(library, C, core.list(cell)) end
	core.errno[0] = 0
	local result = call(cell.pointer)
	local reason = core.last_errno()
	core.drop(cell)
	if result == -1 then
		core.raise()
		return false, reason ~= 0 and reason or nil
	end
	local o1 = true
	core.raise()
	return o1
end
```

A changed one could do anything. Three decisions keep it from being a new way in:

- **Nothing is written at run time.** There's no cache in the user's directories, which other programs could write to.
  The files lie beside the claims and headers they are made of, and whoever may write there can already write a false
  claim, or `core.lua`. A library that a program brings along gets its file from the same tool, by whoever packs it. Its
  library file is code that nobody checks, so a kept wrapper beside it gives nobody anything more.
- **A kept wrapper only saves time.** It's used if it was made from exactly what is there now. Otherwise everything is
  read and derived as if there were none: slower, and never wrong.
- **It's compared with what it's made of at each start**: each header, each file of claims, and each file of
  `lua/bind/`, by a digest of its content, and also that files which weren't found while reading headers still aren't
  there. The library's own file is compared in the same way, after it was copied to where nobody can change it. The
  digests are for mistakes, not for attackers: who can change one of these files can change the digest as well.

As a kept file isn't asked for its library's version any more, the tool refuses to make one unless the library's file has
the text by which it says that version. `tests/bind_test.lua` fails if a kept file doesn't belong to what is there now,
and `tests/bind/all` makes all of them again and compares them byte for byte.

What a start costs, with all 118 functions, and with 11 of them (4 of the C library, 7 of HarfBuzz):

| | 118 functions | 11 functions |
|---|---|---|
| reading what is kept, and making what C needs | 6 ms | 5 ms |
| the same with the version before, whose kept plans were data | 8 to 10 ms | 6 to 10 ms |
| deriving everything, on a busy machine | 187 ms | |

The library itself uses `bind.all` and has all functions of both libraries. Up to its first frame, the example takes
about 100 ms of processor time instead of 46 ms. About 10 ms of that are for loading; the rest is mostly LuaJIT compiling
more code.

The machine was never idle, so these are upper limits. A wrapper is
only compiled when it's called first, which costs that call about 0.1 ms.

**Everything is loaded before the first call of C.** A checked program may be allowed to rename files, and put its own
in the place of a header, a claim, a kept file or `lua/bind/derive.lua`. A process that loads later would run them. So
`bind.load` opens nothing any more once a wrapper has called C. From then on it only gives what was kept for a library
that is open already, from memory. All else is an error: "libraries have to be loaded before the first call of C, which
may change files that are trusted". The file that starts a program knows which libraries its parts use, so it can do
that.

**Platforms.** What differs between them:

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

3. **Its version**, since claims that are only seen in the code hold for one. The library says it itself:
   `tells_version(result, "")` names the function, and what stands before the number. If there's no such function, as in
   musl, the entry lists the build ids that are known, and the core reads the one of the C library that is really in
   memory. For a file it can list digests: PCRE2 only writes its version into memory it's given, which has no word. If
   neither gives an answer, the version is unknown, and such claims don't count.

**Another version doesn't refuse the library.** Claims that are documented still hold. A function that needs one of the
others can't be called, and the error lists those:

```
text.lua:3:9: `hb_font_set_scale` can't be used: nothing says whether C keeps `font` after the call, and 2 more facts are missing
  this is harfbuzz 15.3.0, and this claim was only seen in the code of harfbuzz 15.2.0
```

What this doesn't find is a library of the same version that was built with other options, so that a struct has another
layout.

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

**Claims are tested**, without a compiler, by `tests/bind/guarded.lua`. It stands between the wrappers and C. Memory is
placed so that it ends where a page begins that nobody may touch; what C should only read is made read-only; what it
shouldn't keep is taken away after the call. A false claim then kills the test's process. The kernel doesn't crash but
answers `EFAULT`, which also shows it. This only finds what a test reaches. It says "false", and never "true".

All tests that call a library run that way, and random calls of everything in HarfBuzz that has claims: any order, any
arguments that the claims allow, callbacks that call back in. Nobody writes these calls, as the plans say what each
function takes. 60 runs made a million calls, and 60 more with HarfBuzz built with AddressSanitizer: no claim was shown
to be false. The second kind also tests `takes_any_order`. 89 to 91 of 95 functions were reached; four only destroy
objects that nothing callable makes.

Of 18 claims made false on purpose, it noticed 13: that C keeps nothing, only reads, needs less, or is given a length
that is twice too large. Two of the other five make no difference, as the function looks at the first bytes only. The
other three were hardly ever reached. It doesn't look at objects of C's, at memory that structs lead to, or at how long
C keeps something large.

A build of HarfBuzz with its assertions stops when a buffer is shaped twice: `hb-buffer.hh:591` wants characters, not
glyphs. Ours is built without them, and then it does no harm to memory. So that claim holds for how we build it, which
the comment beside it says.

Of the 313 answers that were looked up, 193 were tested in a similar way, with values that should fail too. HarfBuzz ran
on 2,647 font files, most of them made to break it, with AddressSanitizer; 7 files took too long. Each of 6 calls that
broke a claim on purpose was reported.

**The rules are attacked** in two ways. `tests/bind/victim.c` is a library that was written for that: it checks how it is
used, and aborts if an object was freed or its memory changed. Random calls close, free, collect garbage, fail inside of
callbacks and call back in. Its weakness is that whoever wrote the rules also wrote the library.

### Libraries that check what they're given

Box2D and Box3D begin their functions with conditions, such as `B2_ASSERT( b2IsValidFloat( hertz ) && hertz >= 0.0f )`.
`tools/claims/checks.lua` reads them, also through the functions that the parameters are passed on to, and makes claims
of them. What it can't read it prints, and somebody looks at it.

**These checks stay in the libraries that we build.** Nobody can ask for a limit that isn't claimed, so they are what
is left: the program ends at the function that a claim should have refused, instead of going on with memory that is
wrong.

They also show what is missing. `tests/bind/any.lua` calls everything that is callable, in random order, with everything
that the claims allow. When the library stops the program, a claim is missing, or the library has a mistake. Of the last 20
runs of Box3D with 5,000 calls each, 18 got through, and 10 of 12 of Box2D. The others ended where numbers that were
allowed one by one made another one too large for a `float`: a mass, or a speed some steps later. No claim about a single
call can say that.

### Random libraries

So `tests/bind/random` makes the libraries, too. Each has 2 to 4 types of objects, and about 60 functions: objects that
keep memory, texts and each other, with a reference or without; objects inside of others, which know where they are;
structs with addresses; callbacks that get new and old objects, and that any function may call; copies that move; numbers
that stand for objects and are given out again; indexes, also in arrays and in what C writes into a struct; objects that
have to be prepared. Two libraries at a time have the same names for different types.

**The claims are true by construction.** Each is written beside the C code that makes it true, by what section 3 says
that the words mean, not by what `derive` wants. Then some are left out, misspelled, or said of the version before,
which was different. A random program uses all that can be called, with random arguments of the right types. C looks at
everything that it can reach at each call, and runs with AddressSanitizer. So **every report is a wrong rule**, and
nobody has to think of the case before.

**What it covers**: the last 2,000 programs could call 66% of the functions (the rest lack a claim, or have one that
isn't built), called 88% of these, and made 6.9 million calls. 2.9 million others were refused. No report. 300 programs
run in 40 s with 6 at a time.

**With its fix taken out, each of the 13 holes is found** within 33 programs: see the first 17 entries of
`tests/bind/mistakes.lua`. At first, 3 of them weren't. The reasons were in the generator: too few callbacks ran, C
copied memory onto itself where it should have read freed memory, and callbacks seldom touched what the call was using.

**What it found beyond them**: an object that a callback was shown could outlive what it pointed into, if the call
itself was given nothing; an object that a call had ended was never counted as ended if a callback had failed; and an
object that C was just ending was counted twice. The test for words in section 1 found that a claim about the wrong kind
of thing could answer a question.

**What it can't generate** is what I didn't think of as a building block: `errno`, failure objects, flags, cases of
variadic functions, `struct cmsghdr`, descriptors of the kernel, threads, functions that take unions, places for several numbers, and memory whose length is in another object. Its programs are made of calls with
the right types, so it doesn't test the checker. And it shares my understanding of the words: if section 3 gives one a
meaning that people who write claims don't have in mind, both are wrong together.

`tests/bind/mistakes` puts 119 mistakes into `lua/bind/`, one at a time, and each is
noticed by one of the tests. 17 of them are the holes that the attack found, and only the random libraries count for
those. Code that changes can lose the line that a mistake belongs to. So the quick tests ask whether each can still be put in.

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
| each claim is true, and means what section 3 says. For the C library and HarfBuzz, 511 were looked up, and 264 of them only rest on code; for Box2D and Box3D it's 1,268 and 312 | |
| **the type checker**, `check/`. The core trusts the types of its callers: a program that isn't checked, or a mistake in the checker, can pass a table that looks like memory | about 8,300 |
| **the sandbox**, `lua/sandbox.lua`, which keeps `ffi`, `debug` and the rest away from checked code | 150 |
| what touches C's values, `lua/bind/raw.lua`, `raw_linux.lua` and `raw_windows.lua`: the only files that use `ffi`. No type checker sees them, see below | 900 |
| the types of what `raw.lua` gives: declared at the top of `core.lua`, and for memory in `memory.lua`. Nothing compares them with it | 90 |
| `lua/linux.lua`, which gives `raw.lua` the FFI and opens the libraries | 40 |
| the core, `lua/bind/core.lua`: what C may be given and when, structs, callbacks, loading | 1,100, checked |
| when ids are gone, and what is kept for them; how structs are passed: `ids.lua`, `passing.lua` | 290, checked |
| which file belongs to a library, and what of it is read when: `bind.lua`, `deriving.lua` | 360, checked |
| which things live how long: `cells.lua`. Checked, but a wrong rule there is a hole | 510 |
| checks of numbers and texts, and `struct cmsghdr`: `checks.lua`, `records.lua` | 150, checked |
| what `derive` makes of claims and C types | 3,140, checked |
| the text that `wrappers.lua` makes of that | 1,160, checked |
| the reader for headers. Its result can be compared with a compiler's by us, as above, though not on the user's machine | 2,350, checked |
| the readers of sources. A mistake is a false claim | 1,060 |
| what is kept between starts, `data/c/kept/`: Lua that runs as it is, made by the files above. A test makes it again and compares | 8 files |
| the header describes the loaded library, beyond what section 4 checks | |
| a function returns once and in the same thread, unless it's on the list | |
| files don't lead into our memory: see below | |
| a floating-point number that a C function returns, or gives a callback, has the bits of a number. LuaJIT has it as a value before anything can look at it. A NaN that C calculates is harmless. C would have to take the bits from a file or from bytes, and hand them on without calculating | |

"Checked" only says that types fit. It rules out crashes and mix-ups, but not a wrong rule.

**Why no checker reads `raw.lua`.** What it handles has no type that could be written down:

- C's values: addresses, arrays, structs, C functions, and numbers of 64 bits.
- What is made at run time from a header: the functions and the methods of each struct. Their types are in `lua/c/`, for
  those who call them.
- What the text of a wrapper passes on: any number of arguments, of any types, `nil` among them. `raw.lua` sorts them and
  hands them to the core with their types.
- `pcall` around a callback, as an error may not go through C.

It decides nothing that can be decided without these: which memories may overlap, how long something lives, or when a
library may be loaded is in checked files. Everything else in `lua/bind/` has no errors in the checker.

The part that nothing checks was 1,740 lines at first, 910 when it was all in the core, 540 before structs were passed as
values, and is 730 now.

**Nothing makes sure at runtime that a program was checked**: all that is said here holds for programs that somebody did
check, with the types in `lua/c/`. `lua/system/`, which this replaced, had 1,440 lines in 8 files that used C without any
check.

**A checked program can still end the process**: with `kill` or `raise`, by using all memory, by an endless loop, or by
going so deep in coroutines or callbacks that LuaJIT has no stack left. That is an end, and not memory that is read or
written wrongly.

### Files that lead into memory

A program that may write to any file can leave every guarantee. I tried it with calls that each keep their claims:

- Writing to `/proc/self/mem` changes the memory of the process. That file has many paths, such as `/dev/fd/../mem`, so
  comparing names doesn't help.
- Writing to a library that is loaded changes its code: a function that returned 42 returned 7. Shortening the file
  kills the process.
- A descriptor that another program sends can be either of these.

**What this layer promises: while the process runs, no call of a checked program changes its memory, whatever paths it
uses.** Five rules give that, and none looks at a path:

1. `open` only writes to files that it creates. `O_WRONLY` needs `O_CREAT` and `O_EXCL`, with which `open` fails if
   there is anything at that path. All else is opened for reading. That's all `everything` does today: it writes a new
   file and renames it.
2. A descriptor that was received can be read. It can be written to only if `stat` on `/proc/self/fd/N` says that it's a
   pipe or a socket. One that was opened for reading only can go where a new program could write to it, as the kernel refuses that
   to everybody who has it: `lstat` on the same path says so.
3. `mmap` isn't offered, so a file that gets shorter harms nobody.
4. Libraries are loaded from a copy in memory that is sealed: the kernel refuses to change it. HarfBuzz loads that way
   in 1.3 ms, and works.
5. After the first call of C, nothing that is trusted is read from a file any more, see section 4. Without this, a
   program could rename its own file over a claim, and the next library that is loaded would believe it.

**What it can't promise:**

- **The next start.** `rename` can put a new file in the place of a library, of `bin/luajit`, or of a Lua file. The
  running process isn't affected, but the next one runs it.
- **What other programs do for us.** A program can be asked to write to our files, and since `posix_spawn` can be called, whoever has the
  whole C library can start one that does. No checked program gets it: `lua/linux/` has it. `locked.process` starts only
  our LuaJIT, but the module it names there has the C library until the process locks itself (`media.md`, section 2). So programs get
  what is made with it, such as `sys.open_film` later, and not that. If another program runs as the same user and is
  allowed to debug us, it can write to our memory. `prctl(PR_SET_DUMPABLE, 0)` stops the second, but debuggers and
  core dumps too, so I'd leave it out.
- **File systems that lie**: one that a program provides itself, or old NFS, where `O_EXCL` isn't kept.

**So whoever hands out files has to ensure two things:**

- No checked program can create, rename or delete anything where `everything` itself, its libraries or its Lua files
  are. This layer could only do that by judging paths, so it belongs where directories are handed out. **Lua files of
  `everything` itself that are loaded late are in the same danger**, and `lua/bind` can't see to those: the file that
  starts a program has to load all of them first, or read them into memory.
- If a program needs to change a file that exists, that's a function of its own, and part of the core. It opens the file
  and looks at what it got before it gives it away: an ordinary file, not in `/proc` or `/sys`, and not one that is
  loaded, by device and number. Nothing needs it today.

Reading is harmless in all of this: `/proc/self/mem` gives numbers, and there's no way to make an address of them.

## 7. Every C function the library uses

This is the count from before the library used `lua/bind/`, for which the claims were looked up: 126 functions, 40 of the
C library, 6 of zlib, 80 of HarfBuzz. `pread`, `pwrite`, `realpath` and `strerror` came later, and can be called; `mmap` and
`munmap` went. These weren't needed from C:

| Functions | |
|---|---|
| `inflateInit2_`, `inflate`, `inflateReset`, `inflateEnd`, `crc32`, `zlibVersion` | **not needed from C.** `lua/inflate.lua` does the same in checked Lua, with the same errors: 60,000 damaged inputs were accepted or refused alike. It takes four times as long: 30 to 40 ms instead of 8 for a font of 1.8 MB. Nothing in `lua/` uses zlib's two binaries in `native/` any more |
| `free` | **not needed**: `realpath` fills memory of ours |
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
`hb_blob_create` have two cases. Of all functions that the headers declare, 46 of 503 can be called from the C library,
and 93 of 550 from HarfBuzz. It was 52 before there was a question for the order: five take a `FILE`, for which nobody
has answered it, and one was `abort`.

Of the 104 functions that only looked-up claims make callable, 19 rest on documentation alone: `kill`, `socket`, `open`,
`lseek`, `fcntl`, `ftruncate`, `munmap`, `access`, `mkdir`, `opendir`, `hb_blob_create`, `hb_buffer_create`,
`hb_draw_funcs_create`, `hb_paint_funcs_create`, and five of the seven objects. For the others, at least one claim is
only seen in the code, mostly that C doesn't keep something: nobody writes that down.

It's still taken for granted that a type called `hb_bool_t` is a boolean.

### Box2D and Box3D

Box2D 3.2.0 and Box3D 0.1.0 are the first libraries that nobody had in mind when this was built. Both are built from
unchanged sources, and nothing in `lua/bind/` mentions either. `tests/box_test.lua` uses them.

| | Box2D | Box3D |
|---|---|---|
| functions in the library | 506 | 578 |
| callable, and called by `new`, for the first values of a struct | 487 and 4 | 533 and 4 |
| only in the header, as `static inline`: arithmetic with vectors, mostly | 91 | 119 |
| claims that `checks.lua` read from the code | 687 | 756 |
| claims that were looked up, for how many functions and callbacks | 503, 137 | 765, 175 |
| of the entries that say where a looked-up claim is from: documentation, and only code | 389 and 114 | 567 and 198 |

**Why so much had to be looked up**: no source says in a form that a program can read what an address leads to, whether C
keeps it, for how long a result is there, and when a callback is called. Neither library has a notation for it, although
the comments of both answer most of that in prose. All limits that are written as conditions were read by the program.

What isn't callable:

| | |
|---|---|
| `b2DestroyTreeProxy`, `b3DynamicTree_MoveProxy` and others that take a proxy | a number that only means something in one tree, and only until it's destroyed. There's no word for that yet. Trees can be filled and searched |
| `b3CollideSpheres` and eight others that compare two shapes outside of a world | the room for points is in a struct, and its length in another argument |
| `b3Shape_GetHull`, `b3GetCompoundHull`, `b2Replay_GetWorldId` and others | what they give is there until something else changes, which isn't built (`may_change`), or takes an index and nothing says how many there are |
| `b2CreateRecordingFromFile`, `b3LoadHeightField` and others that read files | nothing says that a file may contain anything, and the code trusts it |
| `b2SetLengthUnitsPerMeter`, and the one of Box3D | changes the limits of all others |
| `b2SetAllocator`, `b2SetAssertCallback`, `b2SetLogCallback`, and those of Box3D | called by any thread, and until the process ends |

What the claims take away because the library has a mistake there, or stops the program. `tests/bind/box_mistakes.c` has
the calls that show the mistakes, and how to run them. Nobody has reported them yet.

- `b2Body_SetAwake` and `b3Body_SetAwake` only wake a body. Putting one to sleep writes to the wrong place if the body was
  disabled, got another type, or was restored from a snapshot since the last step.
- In Box3D, contacts can't be asked about before they are solved (`enablePreSolveEvents`): a fast body then calls a
  callback without looking whether there is one.
- In Box3D, meshes, height fields and compounds are only for static bodies, which don't change their type, and give no
  sensor events. `b3Body_SetType` leaves the world locked for the last two.
- In Box3D, a recording is only read after `b3World_StopRecording`; `b3RecPlayer_Create` crashes otherwise. A kinematic body
  can't be disabled, as that stops the program if it has a joint. Cones have a height and radii of 0.1 to 3 m: if one is 50 times another, it stops the
  program. 600,000 random ones within these limits were fine.
- Other shapes are from 0.01 to 100,000 m large, positions up to 10⁸ m from the origin, and steps from 0.1 ms to 1 s long.

**The same steps give the same bits** in both, and both promise it, in their sources: Box2D in `docs/questions.md` and
`docs/simulation.md`, Box3D in `docs/faq.md` and `docs/simulation.md`. Compared: 12 scenes with Box2D and 9 with Box3D, among them the ones that upstream tests this with; with one
thread and four; with and without the checks; on x86_64 and on aarch64 in qemu. All bits were the same, and those of
upstream's scenes are the ones that upstream expects. What the promise asks for:

| | Box2D | Box3D |
|---|---|---|
| the same version of the library | yes | yes |
| the same order in which everything was made, and the same length and number of steps | yes | yes |
| a world that was restored goes on in the same way | yes, from `b2World_GetSnapshot` | there are no snapshots |
| a function that compares two worlds | `b2World_GetStateHash` | no |

So a history can store what was done instead of where everything was, **as long as it's played with the version of the
library that it was made with**. To outlive that, or to jump into the middle, it has to store positions, too.

### Three libraries that nobody had looked at

With only their headers, from Alpine's `-dev` packages, all three could be read without a change, and clang agrees on the
layouts and values. None of their functions can be called then: 82 of Expat 2.11.0, 72 of Zstandard 1.6.0, 237 of PCRE2
10.49. The errors say which facts are missing, and where in the header. For 19 functions they were looked up, and
then parsing XML with callbacks, compressing, and matching patterns worked. That took five new words, which are in
section 1: a failure that only the library's own function recognizes, or that is any negative number; the function that
gives its reason; what places hold after a failure; and an object that isn't ready yet.

Two things couldn't be said there and now can, and both ran: a list of strings that ends with NULL, which is how Expat
gives attributes (`is_list_of_strings`, which is only built for lists that go in), and an array whose length another function gives, such as the positions of a
match (`has_length_from`).

**All of this was taken out again.** No shipped library needs it, and several of the holes
were in it. The words stay, so that such a claim can be written down and makes a function uncallable instead of unsafe.

### What programs could answer about unknown libraries

Counted for these three and five more: LZ4 1.10.0, cJSON 1.7.19, libpng 1.6.59, Opus 1.6.1 and libsodium 1.0.23. The
headers of all eight declare 1,551 functions that their libraries export. None is callable from its header alone, and
9,446 facts are missing:

| Question | Missing |
|---|---|
| does C keep it? | 2,518 |
| what does it point to? | 1,991 |
| does the library have to be started? | 1,547, or 8 claims |
| which result means failure? | 1,238 |
| which numbers are safe? | 949 |
| is there an order? | 650, or 35 claims |
| all others | 553 |

What each source answers. The callable functions are counted as if the questions for the start and the order were
answered:

| Source | Answers | Callable by it |
|---|---|---|
| the library's code, compiled by clang to its intermediate form, whose attributes say what isn't kept | 1,143, all on keeping: 45% of that question | 14, 3 of them wrongly |
| the same: functions that always return one constant | 546, that they can't fail | 386, of which 367 are libsodium's sizes, which are macros too |
| sentences in the header that always have the same form | failure for 33 functions of zstd and LZ4 | 0 more |
| all three together | about a quarter | 401, or 34 without libsodium |
| debug information | none of the packages has any, and it has no answer to these questions | 0 |
| man pages | only PCRE2 and libpng have any, in prose. The most frequent sentence helps 13 functions | 0 |
| bindings by others | only libsodium has one, for Vala, which calls itself very incomplete | 0 |
| running functions in another process against guarded pages | can only show that a claim is false | 0 |

**The answers from compiled code only hold for a library that was compiled in the same way.** Two functions looked safe
only because the build left their feature out: `pcre2_jit_stack_free` without its compiler, and `opus_dred_free`. So it
can't be used for what a machine has installed, only for libraries that we build. In all of HarfBuzz it would raise the
callable functions from 93 to 131, and it contradicts none of the 86 claims on keeping that were looked up; it confirms
21.

None of these was built. What a function points to, which numbers are safe, and mostly also what means failure aren't
in any of them, and a function needs all of its answers. The reader of compiled code is the only one worth another
look, once a library that we build needs many more functions than now.

### The three that aren't callable

| Function | What can't be said | Needed? |
|---|---|---|
| `mmap` | Whether the memory can be read or written depends on `prot`. Reading beyond the end of the file kills the process, and so does shortening the file later | no. Files can be read. Wayland's shared memory is filled with `pwrite`, only the rows that changed: 0.4 ms for 1920×1080. The picture that is drawn into stays in our own memory |
| `hb_paint_funcs_set_push_clip_path_start_func` | The callback leaves a pointer in a place, and there's no name for what's in a place | no. HarfBuzz 15.2.0 never calls it when it paints a font |

`munmap` isn't offered, as nothing would give it an argument.

### What changes for `everything`

All of this is done.

- `mmap` is gone, see above. HarfBuzz checks a font only once, so a file that another program changes could corrupt memory.
  What HarfBuzz gets of a font is a copy, see the next section.
- If a program asks for the clipboard with a file instead of a pipe, it gets nothing, see rule 2 of section 6.
- `F_SETFL` gets what `F_GETFL` gave, plus `O_NONBLOCK`. That has other bits, which are refused, so they are
  taken out first.
- Text and struct fields are read through the core, `language` in the font's names included.

### What is read of a font

A copy of all fonts would be expensive: Noto Sans CJK has 33 MB, and the six fonts that the example needs have 52. Nearly
all of that are outlines and bitmaps, 29 MB in Noto Sans CJK, and a text needs few of them. So if these tables have more
than 2 MB together, they aren't read (`lua/text/one_glyph.lua`):

- **To shape**, HarfBuzz gets a font made of all the other tables (`hb_face_builder_create`).
- **To draw or measure a glyph**, its bytes are read from the file, and `everything` makes a font of them that has this one
  glyph. HarfBuzz reads it with all of its checks. If the glyph's bytes are wrong, only its picture is.
- What was read is never read again, so C's memory doesn't change when the file does. A file that changes while it's open
  can give wrong glyphs from then on, but nothing worse. The files of large fonts stay open for that.

HarfBuzz's own way to read tables later (`hb_face_create_for_tables`) reads a table whole, which wouldn't help here, and
needs a callback, which would make each call of HarfBuzz slower.

**Some fonts are still read whole**, because HarfBuzz itself needs other glyphs to draw one or to place it: those with
color layers (`COLR`), Apple's bitmaps (`sbix`), variable ones without `HVAR`, and those with more than 64 KB of
subroutines. A few texts also need it: HarfBuzz looks at outlines to place marks if the font doesn't say where they go.

On the 331 of 336 faces of a machine that can be read this way, shaping, outlines, sizes and bitmaps were the same as from
the whole file, for 397,200 glyphs. The `SVG` table isn't read, as nothing here draws it.

| private memory, time to layout, time until drawn | read whole | now |
|---|---|---|
| the example's text | 85 MB, 65 ms, 99 ms | 41 MB, 49 ms, 100 ms |
| one line in Noto Sans CJK | 36 MB, 22 ms, 37 ms | 7 MB, 11 ms, 30 ms |
| 800 different characters in it | 82 MB, 25 ms, 205 ms | 22 MB, 15 ms, 349 ms |
| 80 emoji in Noto Color Emoji | 31 MB, 12 ms, 93 ms | 17 MB, 7 ms, 79 ms |
| a line, with three CJK and two emoji fonts loaded | 146 MB, 60 ms, 76 ms | 10 MB, 14 ms, 32 ms |

The first line counts the whole process, the others what comes on top of a started one. The third line shows the price: a
CJK glyph that is drawn for the first time takes 0.18 ms longer. Its picture is kept after that.

### What else the claims can't say exactly

Here the claims are safe but say less, or more, than what's true:

- **A glyph's memory in a buffer** is valid until the buffer changes, and there's no word for "any call that changes
  it". It's copied at once, so nothing goes wrong.
- **`hb_paint_push_clip_path_start_func_t`** returns an object that is used until another callback is called. The claim
  keeps it as long as the callbacks.
- **Blocking is coarse.** While a callback runs, nothing can be done with anything that is connected to it, not even
  reading. If a program keeps the image that a paint callback got in a face builder, that builder is connected to the
  callback from then on, and can't take a second image inside of it. `everything` doesn't do that.
- **Two functions that end the same object**, such as `fclose` and `pclose` for a `FILE`: only the one that its
  `is_released_by` names is allowed. A function that ends it and also gives a result needs to be that one.
- **The same object twice** is refused in any call that may write to it, also where C could handle that.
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
| `prctl` with a filter for system calls | a filter can answer for the kernel that a call worked that never ran, and give it any result | the filter can only let a call through, end the process, or give an error that isn't 0: `is_never` on the field `k` |
| `setsockopt` | the option decides what the value is: a number, a struct with an address in it, or leave to use memory after a call | only `SO_REUSEADDR` and `TCP_NODELAY`, each a case with its own level, as the same number is another option at another level. Each further one has to be looked at |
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
  zlib and the eight libraries of section 7 show the normal case: precise prose, no notation, none callable without
  looking facts up. HarfBuzz has more notation than most, and still only 5 of 78 functions are callable from it. A
  program that reads a library's source could find more; [one from
  2009](https://llvm.org/pubs/2009-06-PLDI-LibraryBindings.pdf) annotated about 40% of functions.
- **Whether the model in section 3 is complete.** The random libraries found three more mistakes after all 13 holes were
  closed, so there can be others that they can't generate. Section 5 lists what I know of.
- **Whether people mean by a word what section 3 says.** The meanings of `keeps_nothing`, `points_into` and `is_new` got
  narrower, and I went through the claims that ship, but a true claim in the old sense can be a false one now.
- **aarch64 on a real machine.** The tests pass there in an emulator, HarfBuzz included.
- **Whether constants are right on glibc**, beyond the mistakes of the parser listed above.
- **What a compiled loop keeps.** LuaJIT can hold on to an object that was the same each time the loop ran, until it
  throws the compiled code away. Such an object is closed late.

### What isn't built

- **Words that are understood, but make a function uncallable**: `is_list_of_strings` for a result, `changes_limits`: what is safe for
  others depends on this call;
  `is_kept_forever`, `releases_on_success`, `is_failure_if`, `has_reason`, `is_written_on_failure`,
  `may_change`, `may_be_used_during`, `is_ready_after`,
  `is_started_by`. Also structs with addresses that C keeps.
- Libraries of the machine itself, see section 9, and unpacking Alpine's packages.
- A reader of compiled code, and the others that section 7 compares.
- **Missing facts as errors of the checker.** It only says that a function isn't there. What's missing has the form of its
  errors already.


## 11. What changes in `types.md`

Section 7 goes. Its counts with finalizers and its checks against NaN are kept here. Besides, "Structs are copied into
records" and "Callbacks never reach checked code" don't hold any more, "A pointer without a description is an error of
the generator" becomes an error where the function is used, and sections 4, 9 and 10 refer to section 7.
