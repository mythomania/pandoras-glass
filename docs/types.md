# Type checker

`check/` is a static type checker for this repository's Lua. It infers most types; the rest are annotations in `--:` comments, which LuaJIT ignores.

    check/all                                                          # the whole repository
    git ls-files -z '*.lua' | check/run check.lua lua/text/editor.lua  # one file and everything it requires

The second command needs the list of Lua files on standard input to resolve `require`. `check/all` type-checks the files listed as `typed` in
`check/repository.lua`, and checks only syntax and names in the others. `untyped` in the same file lists the exceptions, mostly FFI code and process entry points, with reasons.

**Guarantee:** an accepted program never indexes, calls or does arithmetic on a value of the wrong type, and `nil` never appears where the type
excludes it. It can still fail in other ways: `error`, a malformed pattern, a list with a gap, stack overflow, an endless loop. The guarantee is tested, not proven.

There is no `any`, no cast and no comment to suppress an error. An unchecked spot would make errors show up in other code that is correct.

A Lua block below that is followed by an error produced exactly that error, and the others were accepted, when `check/tests/document_test.lua` last ran them.

## When to annotate

Local variables, results, and parameters that are only computed with, compared, passed on or called are inferred, including generic functions:

```lua
local function twice(f, x)
	return f(f(x))
end
local sum = twice(function(x) return x + 1 end, 5)
local text = twice(function(x) return x .. "!" end, "a")
return sum + 1, text:upper()
```

A parameter needs a type if the function accesses its fields, methods or items. Otherwise a misspelled field would only be reported at the callers, or never.

```lua
--: Song = { name = String, seconds = Number }

local function title(song)
	return song.name:upper()
end
return title
```
```
main.lua:3:22: error: parameter 'song' needs a type
  3 | local function title(song)
    |                      ^^^^
  help: write --: is(song, Song)
```

## Annotations

```lua
--: Song = { name = String, seconds = Number }
--: Single = { name = String, seconds = Number, year = Number }
--: extends(Single, Song)

local function play(song, volume)
	--: is(song, Song)
	return song.seconds * volume
end

local function find(songs, name)
	for _, song in ipairs(songs) do
		if song.name == name then
			return song
		end
	end
	return nil
end
--: is_function(find, { List(Song), String }, { Optional(Song) })

local single = { name = "One", seconds = 180, year = 1999 } --: is(single, Single)
play(single, 0.5)
return find({ single }, "One")
```

- `Name = ...` declares a type for the whole file. It can be recursive.
- `extends(A, B)` makes `A` a subtype of `B`, and is an error if `A` lacks something `B` has. It applies in its own file and in files that require it.
- `is(x, T)` and `is_function(f, parameters, results)` are checked, not trusted. For a function, write them directly below its `end` or at the start of its body.
- `is_whole(x, T)` is `is(x, T)` for a local with a table literal that has to name every field of `T`, also the optional ones: `year = nil` says that it's left out on purpose. When `T` gets a new
  optional field, the literal is an error until somebody has decided. `lua/in_page/program.lua` uses it for what a page doesn't have.

| Type | Meaning |
|---|---|
| `Number`, `String`, `Boolean`, `"left"` | as in Lua; a string literal is a type with one value |
| `Optional(T)` | `T` or `nil` |
| `List(T)`, `Map(K, V)` | a table with keys 1, 2, 3 ..., or with any keys of type `K` |
| `Set(K)` | a table whose values are all `true`; remove an item with `set[key] = nil` |
| `{ name = String }` | a table with these fields |
| `Function({ A, B }, { R })` | parameters and results |
| `Method({ A }, { R })` | a field of a declared type that is called as `x:name(a)` |
| `Rest(T)` | last in a parameter or result list: any number of further values |
| `OneOf(A, B)` | a union |

`List(T)`, `Map(Number, T)` and `Set(Number)` are distinct types. `#`, `ipairs` and the `table` functions need a list. An unannotated table literal
becomes whichever it's first used as.

### Declared types are nominal

Two declared types with the same fields or signature are different types unless `extends` relates them, because equal structure rarely means equal
meaning. A `OneOf` is the exception: its name is only an alias for its cases.

```lua
--: Animal = { name = String }
--: Dog = { name = String, age = Number }

local function greet(animal)
	--: is(animal, Animal)
	return "Hello " .. animal.name
end
local dog = { name = "Rex", age = 3 } --: is(dog, Dog)
return greet(dog)
```
```
main.lua:9:14: error: 'greet' needs an Animal, but 'dog' is a Dog, which isn't declared as one
  9 | return greet(dog)
    |              ^^^
  help: Dog has everything an Animal needs. If it's meant to be one, write --: extends(Dog, Animal)
```

A literal written where a type is expected gets that type, so callbacks need no annotation. A named function type such as `Blur` only accepts function
literals, functions annotated with `is(f, Blur)`, and subtypes. The reverse is allowed: a `Blur` can be used as a plain `Function(...)` with the same
signature. To accept any callback, use `Function({}, {})`.

### Functions and results

- A function returns exactly as many values as its type says, so write `return nil` or `return x, nil` explicitly. Trailing `nil`s after the first
  result can be omitted if another `return` lists all values, as in `return x` next to `return nil, "why"`.
- `Function({}, {})` accepts a function with any results, but they can't be used.
- A function can have fewer parameters than its type, but not more, even if the extra ones are optional: use `|text| -> tonumber(text)` instead of `tonumber`.

### Generics

```lua
--: function Listener(T) return Function({ T }, {}) end
--: function Signal(T)
--:     return { get = Function({}, { T }), changed = Function({ Listener(T) }, {}) }
--: end

local function follow(signal, listener)
	listener(signal.get())
	signal.changed(listener)
end
--: is_function(follow, { Signal(T), Listener(T) }, {})

local volume = {
	get = function() return 0.5 end,
	changed = function(listener) listener(1) end,
}
--: is(volume, Signal(Number))
follow(volume, function(value) return value * 100 end)
```

- In a function's annotation, an undeclared single capital letter, optionally with a digit (`T`, `T2`), is a type variable. It's also in scope in the function's body.
- A value of type `T` can be `nil`, and testing `type(value)` doesn't narrow it. `T` can't be a case of `OneOf`, only `Optional(T)`.
- Variance is inferred. `T` is covariant in results, contravariant in parameters, and invariant in fields, `List`, `Map` and `Set`, because those can be assigned.
- `extends(Setting(T), Signal(T))` holds for every `T`.
- A type can't contain itself with growing arguments, as in `function Nested(T) return { inner = Optional(Nested(List(T))) } end`. Comparing such types might not terminate.

### nil

Every read with a computed key can give `nil`, even `names[i]` in `for i = 1, #names`. `ipairs` and `pairs` never give `nil`. Any condition narrows:
`if`, `and`, `or`, `not`, `while`, `assert`, or a comparison with `nil`.

Narrowing a field lasts until something might change it: any function call, an assignment to a field of the same name or with a computed key, or a loop
boundary. Copy the field to a local to keep it:

```lua
--: Player = { song = Optional(String) }

local function stop(player)
	--: is(player, Player)
	player.song = nil
end
local function show(player)
	--: is(player, Player)
	if player.song then
		stop(player)
		return player.song:upper()
	end
	return ""
end
return show
```
```
main.lua:11:10: error: 'player.song' is possibly nil again after 'stop(player)'
 10 |         stop(player)
    |         ^^^^^^^^^^^^ this may set it to nil
 11 |         return player.song:upper()
    |                ^^^^^^^^^^^
  help: test a local instead, which nothing else can change: local song = player.song
```

Results aren't correlated: after `local value, why = open(name)`, testing `value` says nothing about `why`. The exceptions are `pairs` and captures of a literal pattern.

### Unions

The cases of a `OneOf` must be distinguishable with `type(x)` or by a field that has a different string literal in each. An `if` without `else` must cover every
case, unless all its branches leave the block.

```lua
--: Key = { kind = "key", key = String }
--: Scroll = { kind = "scroll", distance = Number }
--: Event = OneOf(Key, Scroll)

local function describe(event)
	--: is(event, Event)
	local text = "?"
	if event.kind == "key" then
		text = event.key
	end
	return text
end
return describe
```
```
main.lua:8:2: error: this 'if' has no branch for Scroll, which 'event' can also be
  8 |     if event.kind == "key" then
    |     ^^^^^^^^^^^^^^^^^^^^^^^^^^^
  help: add a branch for Scroll, or 'else'
```

### Classes

```lua
--: Shape = { area = Method({}, { Number }) }

local Square = {}
Square.__index = Square

function Square.new(side)
	return setmetatable({ side = side, name = nil }, Square)
end
function Square:area()
	return self.side * self.side
end
function Square:rename(name)
	--: is(name, String)
	self.name = name
end
--: extends(Square, Shape)

local shapes = { Square.new(2) } --: is(shapes, List(Shape))
return shapes
```

Only this form is supported: `C.__index = C`, and `setmetatable` with a table literal. The class is also a type. A field that is missing or `nil` in the
literal can be `nil` in every method. Instances only have named fields, so put a list in one of them. Write `extends` below the methods.

### Files

```lua
-- shapes.lua
--: Point = { x = Number, y = Number }
local shapes = {}
function shapes.length(point)
	--: is(point, Point)
	return math.sqrt(point.x * point.x + point.y * point.y)
end
return shapes
```

Refer to another file's types through the local that holds the module:

```lua
local shapes = require("shapes")

local function longer(a, b)
	--: is(a, shapes.Point)
	--: is(b, shapes.Point)
	return shapes.length(a) > shapes.length(b)
end
return longer({ x = 1, y = 2 }, { x = 0, y = 1 })
```

A file's errors depend only on the file and what it requires, never on its users. Its types are therefore fixed once it has been checked: a user can't
determine the item type of an unannotated list, or add a field to the module. Files can't require each other in a cycle.

## Unsupported Lua

| | Instead |
|---|---|
| `goto` | `break`, `continue`, a function with `return` |
| metamethods, except `__index = C` in a class | a named function |
| `pcall`, `xpcall` | `attempt(f)`, which returns the first result of `f`, or `nil` and the message |
| `rawget`, `rawset`, `rawequal` | `t[k]`, `t[k] = v`, `==` |
| `select` | a list |
| coroutines | `in_pieces(f)` |
| `1LL`, `2i` | `Number` |
| weak tables through `__mode` | `weak_map()`, with weak keys |
| generic classes | a function that returns a table of functions, annotated with a generic type |
| `ffi` | not available in checked files |

`attempt`, `in_pieces` and `weak_map` are defined in `lua/sandbox.lua`. It also replaces `table.sort` with a stable merge sort that raises an error if the list
has a gap and tolerates an inconsistent comparison function.

## Known limitations

- List types don't express gaps. `table.concat` and `table.sort` raise an error at a gap.
- A parameter that is only passed on needs no type, so a mistake in its fields is reported at the caller of the outer function, or never if nothing calls it.
- Malformed patterns such as `("abc"):find("[")` aren't reported. Captures of a pattern that isn't a literal are `String` or `Number`, because `()` captures a position.
- A table literal meant to be a `OneOf` needs an annotation if nothing before it determines its type, as in `self.state = { type = "idle" }`
  above the method that reads `self.state` as a `State`. This is the only case where the order of definitions affects inference.

## What is kept of a checked file

The checker works through a file with its syntax tree, a variable for each expression, and the bounds between them. Files that require it need much
less: the type it returns, the types they can name, and for error messages where in the source these come from. So once a file is checked, `interface.lua`
packs just that into one flat list of numbers and strings, and everything else becomes garbage. The first file that requires it unpacks new tables from the list.

- **Memory** therefore follows the interfaces of all files plus the trees of the files being checked at that moment: one file, and the chain of
  files that require it.
- The list names each field that it keeps (`FIELDS`). A type has no way back to the syntax tree: a place is a stub with the kind of its node, its
  first and last byte, and the little that messages ask for.
- A type of another file is a reference to that file's list, so nothing is in two lists.
- Checking a file must not change the types of another one, or its result would depend on what was checked before. `closing.lua` closes everything
  that others can reach. Two things do add to foreign types: `extends`, and the ways between type parameters (`goes` in `generics.lua`). They are taken back
  when a file is packed, stored in its list, and added again when it is unpacked. They only count in files that require it, directly or not.
- Files that require each other in a cycle, and files that require one of those, are kept whole. A cycle is an error, so that doesn't last.
- With `has_facts`, as in `to_js.lua`, all files are kept whole, since the compiler needs the types of all expressions.

## Checking only what changed

`check.lua` keeps results between runs in `~/.cache/everything-check` (or below `$XDG_CACHE_HOME`), so a run only walks files whose result can differ. The
folder can be deleted at any time.

- **What a result depends on:** the path and source of the file, the checker, LuaJIT, which files its `require`s find, and the *identity* of each of those. A hash of all
  that is the name under which the result is kept, so an entry is never out of date and nothing has to be invalidated. Checkouts and
  simultaneous runs share the entries.
- **Identity:** a hash of what `interface.lua` packs, without the places, and of the identities of the files whose types occur in it. If a file changes but its identity
  doesn't, files that require it aren't walked again. The types of a file refer to nodes by number, so an error shows the current places even in a file that
  wasn't walked.
- **Errors are never kept.** A file with an error is walked in each run, and so are files in or above a cycle.
- **What is read:** a run always reads and hashes all sources. The types of a file are only read when a file that requires it is walked.
- **Size:** about 35 MB for the whole repository. Entries that are written or used are in `new`. When that exceeds 256 MB it replaces `old`, so there are never
  more than two such generations. An entry begins with its own hash, and a damaged one counts as missing.
- `kept.lua` decides what is looked up and kept, `cache.lua` stores it.

`to_js.lua` keeps nothing between runs, since it needs the types of all expressions.

## Implementation and tests

Inference is Simple-sub (Parreaux, "The Simple Essence of Algebraic Subtyping", ICFP 2020), extended with mutable fields, nominal types and flow-sensitive narrowing.
Comments in `types.lua`, `generics.lua`, `closing.lua` and `walk.lua` cite the sources of the individual rules. No proof covers the combination.

`check/tests/all` runs all tests, on at most a quarter of the cores. Many of them generate random programs, run the accepted ones and fail if a value has the wrong type.
`check/tests/mistakes` tests the tests: it plants bugs in the checker and reports those that no test detects. Known undetected ones are in `unnoticed.txt`.

`check/tests/attacks.lua` is the guard against the checker becoming unsound again: 1,964 programs written to get something unsound past it, each with the
outcome it must have, and `attacks.txt` with the errors of the refused ones. `check/run tests/attack_test.lua` runs them all in about 3 seconds.
These tests call the checker directly: they don't cover what `kept.lua` and `cache.lua` keep between runs, or `check.lua`'s workers.

`check/tests/` was removed with the other tests on December 28, 2026 and restored the same day, as it is the one set of tests that is to be run. The whole of
`check/tests/all` then passed: every test without a failure, and 24 planted mistakes all noticed, in 374 seconds one test at a time on four cores.
`check/all` doesn't run any of it yet.

