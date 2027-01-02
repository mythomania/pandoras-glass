# Type checker

`lua/annotated_lua/` is a static type checker for this repository's Lua. It infers most types; the rest are annotations in `--:` comments, which LuaJIT ignores.

    bin/pdog start=annotated_lua.run all.lua                          # the whole repository
    git ls-files -z '*.lua' | bin/pdog start=annotated_lua.run check.lua lua/text/editor.lua  # one file and everything it requires

`lua/annotated_lua/run.lua` runs any program of that folder so, with the words after it as its arguments. The second command needs the list of Lua files on standard input to resolve `require`. `lua/annotated_lua/all.lua` type-checks the files listed as `typed_places` in
`lua/pdog/conventions.lua`, and checks only syntax and names in the others ("Files without types"). `untyped` in the same file lists the exceptions, mostly FFI code and process entry points, with reasons.

**Guarantee:** an accepted program never indexes, calls or does arithmetic on a value of the wrong type, and `nil` never appears where the type
excludes it. It can still fail in other ways: `error`, a malformed pattern, a list with a gap, a wrong key given to `next`, stack overflow, an endless loop.
The guarantee is tested, not proven, and it holds as far as all files are checked: what an `untyped` file hands in, also as the `...` of a file, isn't.

There is no `any`, no cast and no comment to suppress an error. An unchecked spot would make errors show up in other code that is correct.

A Lua block below that is followed by an error produced exactly that error, and the others were accepted, when `lua/annotated_lua/tests/document_test.lua` last ran them.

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

In this repository, a function that other files can get also declares all its parameters and results: "Our conventions" below.

## Annotations

```lua
--: Song = { name = String, seconds = Number }
--: Single = { name = String, seconds = Number, year = Number }
--: extends(Single, Song)

local function play(song, volume)
	--: is(song, Song); is(volume, Number)
	--: returns(Number)
	return song.seconds * volume
end

local function find(songs, name)
	--: is(songs, List(Song)); is(name, String)
	--: returns(Song, Nil)
	--: returns(Nil, String)
	for _, song in ipairs(songs) do
		if song.name == name then
			return song, nil
		end
	end
	return nil, "there is no " .. name
end

local single = { name = "One", seconds = 180, year = 1999 } --: is(single, Single)
local song, why = find({ single }, "One")
return song and play(song, 0.5) or why
```

- `Name = ...` declares a type for the whole file. It can be recursive.
- `extends(A, B)` makes `A` a subtype of `B`, and is an error if `A` lacks something `B` has. It applies in its own file and in files that require it.
- `is(x, T)` and `returns(R)` are checked, not trusted. The signature of a function stands at the top of its body, above all code: "Functions and results" below.
- `is_function(f, { A, B }, { R })` says the same of something that has no body here, such as a field, a C function or a local that gets several functions. For a function with a body it's an error, as is
  `is(f, Function(...))`. The error shows the lines to write; the editor offers to write them, and `bin/pdog start=annotated_lua.run move_signatures.lua <file>...` does it for whole files.
- `is_whole(x, T)` is `is(x, T)` for a local with a table literal that has to name every field of `T`, also the optional ones: `year = nil` says that it's left out on purpose. When `T` gets a new
  optional field, the literal is an error until somebody has decided. `lua/browser_client/program.lua` uses it for what a page doesn't have.

| Type | Meaning |
|---|---|
| `Number`, `String`, `Boolean`, `"left"` | as in Lua; a string literal is a type with one value |
| `Nil` | only `nil`, as a result that isn't there |
| `Optional(T)` | `T` or `nil` |
| `List(T)`, `Map(K, V)` | a table with keys 1, 2, 3 ..., or with any keys of type `K` |
| `Set(K)` | a table whose values are all `true`; remove an item with `set[key] = nil` |
| `{ name = String }` | a table with these fields |
| `Function({ A, B }, { R })` | parameters and results |
| `Function({ A }, { R, Nil }, { Nil, S })` | the same with several ways to return, as with several `returns` lines; also in `Method` and `is_function` |
| `Method({ A }, { R })` | a field of a declared type that is called as `x:name(a)` |
| `Rest(T)` | last in a parameter or result list: any number of further values |
| `OneOf(A, B)` | a union |

`List(T)`, `Map(Number, T)` and `Set(Number)` are distinct types. `#`, `ipairs` and the `table` functions need a list. An unannotated table literal
becomes whichever it's first used as.

### Declared types are nominal

Two declared types with the same fields or signature are different types unless `extends` relates them, because equal structure rarely means equal
meaning. So is a `String`, `Number` or `Boolean` that gets a name, see below. For now, a `OneOf`, `List`, `Map`, `Set` or `Optional` is
the exception, and what another module's type with parameters makes, such as `Told = results.Told(Song)`: the name is only an alias for it.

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

A named `String`, `Number` or `Boolean` costs nothing when the program runs:

```lua
--: SongName = String; AlbumName = String
--: extends(SongName, String)

local function play(name)
	--: is(name, SongName)
	--: returns(String)
	return "playing " .. name
end
local name = "One" --: is(name, SongName)
return play(name)
```

- A `String` isn't a `SongName`, not even one that is written there: `play("One")` is an error. `is` on a local makes one of a `String`.
- With `extends(SongName, String)`, a `SongName` can be used as a `String`. Without it, as with `AlbumName`, `..`, `<`, `#` and the methods of strings refuse it.
- A `OneOf` can't have two cases that are the same when the program runs, such as `SongName` and `AlbumName`.

`--: local Song = songs.Song` declares nothing. It's a short name in this file for the type of the other module.

### Functions and results

A signature is written before the code, so that it's decided before the code:

- `is(songs, List(Song))` for each parameter, and `is(..., Number)` for each further value of `...`. `self` needs none: it is what the method is defined on. Where parameters share a name, as with
  `_`, each `is(_, T)` is of the next one.
- `returns(Song, Nil)` for what it returns. `returns()`: nothing. `return stop()` is fine there if the type of `stop` states no results either, so a function can end in a call of itself without filling the stack; returning anything else is an error. Without `returns`, the results are inferred.
- A function that returns in several ways has a `returns` line for each. All have as many types, and any two have a place where no value fits both, such as `Song` and `Nil`. After
  `local song, why = find(songs, name)`, a test of `song` then tells what `why` is, until one of them gets another value, which any loop around that does from its start. The same goes for `return find(songs, name)`
  and `return song, why` in a function with the same lines.
- In a type, each way is a list of its own: `read = Function({ String }, { Content, Nil }, { Nil, ReadError })`. The same rules hold, and a call through `folder.read` tells as much. Of a parameter without a
  type, nothing is known when it's called, so its results tell nothing of each other.
- Where a type with several lists is asked for, each way in which the function returns has to be one of them. So a function with one list fits if that is one of them, as `{ Content, Nil }`, but not
  `{ Optional(Content), Optional(ReadError) }`. Where one list is asked for, a function with several fits if each of them does.
- A function that is handed over directly, as in `on_click(function(event) ... end)`, gets its type from there and needs no signature. One that has a named type gets it by `--: is(f, Blur)` below its `end`.

What follows goes for all functions:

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
	--: is(signal, Signal(T)); is(listener, Listener(T))
	--: returns()
	listener(signal.get())
	signal.changed(listener)
end

local volume = {
	get = function() return 0.5 end,
	changed = function(listener) listener(1) end,
}
--: is(volume, Signal(Number))
follow(volume, function(value) return value * 100 end)
```

- In a function's signature, an undeclared single capital letter, optionally with a digit (`T`, `T2`), is a type variable. It's also in scope in the function's body.
- A value of type `T` can be `nil`, and testing `type(value)` doesn't narrow it. `T` can't be a case of `OneOf`, only `Optional(T)`.
- Variance is inferred. `T` is covariant in results, contravariant in parameters, and invariant in fields, `List`, `Map` and `Set`, because those can be assigned.
- `extends(Setting(T), Signal(T))` holds for every `T`.
- A type can't contain itself with growing arguments, as in `function Nested(T) return { inner = Optional(Nested(List(T))) } end`. Comparing such types might not terminate.

### nil

Every read with a computed key can give `nil`, even `names[i]` in `for i = 1, #names`. `ipairs` and `pairs` never give `nil`. Any condition narrows:
`if`, `and`, `or`, `not`, `while`, `assert`, or a comparison with `nil`. After `?.`, the rest of the expression is a branch in which the object isn't `nil`:
in `song?.play(song.name)` the arguments aren't evaluated without a `song`. A `local x` without a value is `nil`, just as `local x = nil`, also for the
functions that use it before it is assigned.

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

Results are correlated only in a `for`, which ends when the first one is `nil`: there the others are what they are beside a first one that isn't. That
holds for `pairs`, `ipairs`, `next`, `gmatch` with a known pattern, and any function of yours that returns `nil` first on some paths, unless its results are
annotated. Elsewhere they are where the function has a `returns` line for each way ("Functions and results"). Otherwise, after `local value, why = open(name)`, testing `value` says nothing
about `why`, and after `local a, b = text:match("(a)(b)")`, testing `a` says nothing about `b`.

### Unions

The cases of a `OneOf` must be distinguishable with `type(x)` or by a field that has a different string literal in each. An `if` without `else` must cover every
case, unless all its branches leave the block. What follows a branch that is always taken is not reached, and that is no error.

A field with a string literal only tells what a table is where nobody can assign another text. Once a file has tested such a field of its own table, assigning
another text to it is an error; if it hasn't, a file that requires it can assign any text and learns nothing from testing the field.

```lua
--: Key = { discriminator = "key", key = String }
--: Scroll = { discriminator = "scroll", distance = Number }
--: Event = OneOf(Key, Scroll)

local function describe(event)
	--: is(event, Event)
	local text = "?"
	if event.discriminator == "key" then
		text = event.key
	end
	return text
end
return describe
```
```
main.lua:8:2: error: this 'if' has no branch for Scroll, which 'event' can also be
  8 |     if event.discriminator == "key" then
    |     ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^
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

Only this form is supported: `C.__index = C`, and `setmetatable` with a table literal, which can't be passed on as a value. A class gets no other metamethod,
however it is written, since operators would then do something else than their types say: such a name is refused as a field of any table, and a class has no
computed keys. The class is also a type. A field that is missing or `nil` in the literal can be `nil` in every method. Instances only have named fields, so
put a list in one of them. Write `extends` below the methods.

### Interfaces

An interface is a local table with its functions, each with a signature and no code. The checker takes the type of the same name from it:

```lua
-- clock.lua
local Clock = {} --: is_interface(Clock)
function Clock.get_time(time_zone)
	--: is(time_zone, String)
	--: returns(Number, Nil)
	--: returns(Nil, String)
end
Clock.clock_name = {} --: is_interface_field(Clock.clock_name, String)
Clock.set_time = {} --: is_interface_field(Clock.set_time, Optional(Function({ Number }, {})))

local AlarmClock = {} --: is_interface(AlarmClock); extends(AlarmClock, Clock)
AlarmClock.get_time = Clock.get_time
AlarmClock.clock_name = Clock.clock_name
AlarmClock.set_time = Clock.set_time
function AlarmClock.set_alarm(unix_seconds)
	--: is(unix_seconds, Number)
	--: returns()
end

local is_read_only = { [Clock.get_time] = true } --: is(is_read_only, Map(InterfaceMember, Boolean))
return { Clock = Clock, AlarmClock = AlarmClock, is_read_only = is_read_only }
```

```lua
local clocks = require("clock")
local clock = { clock_name = "Stopped", get_time = function() return 0, nil end } --: is(clock, clocks.Clock)
return clock
```

- `is_interface_field(Clock.clock_name, T)` declares a field that isn't a function, or a function that can be missing.
- `AlarmClock.get_time = Clock.get_time` says that it is the same member. `extends` has the same meaning as for other types, and needs each member of the other interface.
- A member has the type `InterfaceMember`. It can be a key, such as in a table with metadata, and can't be called.
- Members are declared at the top level of the file, once. An interface has no type parameters.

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
determine the item type of an unannotated list, or add a field to the module. What others can assign gets the type of its literal, `Boolean` for
`on = false` and `String` for `mode = "idle"`, unless the file itself needs less than that. A constant that has to stay one text, as a pattern or the
`kind` of a table, says so in a declared type. Files can't require each other in a cycle.

`require` of a file that returns nothing or `nil` gives `true`, as in Lua.

## Filled first

A table is filled, then put somewhere, and after that not changed through the name that it was filled by:

```lua
--: Page = { title = String, lines = List(String) }

local function page_of(text)
	--: is(text, String)
	local lines = {}
	local page = { title = "", lines = lines } --: is(page, Page)
	for line in text:gmatch("[^\n]+") do
		lines[#lines + 1] = line
	end
	return page
end
return page_of
```
```
main.lua:8:3: error: 'lines' is changed after it was put into a table
  6 |     local page = { title = "", lines = lines } --: is(page, Page)
    |                                ^^^^^^^^^^^^^ put there here
  8 |         lines[#lines + 1] = line
    |         ^^^^^^^^^^^^^^^^^
  help: change it before that
```

So what is in a page is changed through the page, and nobody has to look for other names of the same table. Either fill `lines` first and make `page` below the loop, or, if something
has to find the page before it's complete, change it through what it's in: `page.lines[#page.lines + 1] = line` is allowed.

- **Put somewhere** is what is assigned to a field or an item, is an item of a table that is written out, or is added with `table.insert`. It doesn't matter whether that can be changed itself.
  Returning a table isn't that, and neither is putting it into itself.
- **Changed** is a table by an assignment to a field or item of it, or of anything in it, by a function defined in it, and by `table.insert`, `remove`, `sort` and `move`.
- One table can be in several places (`by_id[id], all[#all + 1] = one, one`), and be changed through each of them.
- All names of the table count, in all branches and rounds of loops: `local last = lines` is another name for it. A name that is read from where the table is put isn't: `local lines = page.lines`.
- Within one assignment there is no first and last, so `lines[1], page.lines = "a", lines` is allowed.

The rule holds for the locals of one function, and for tables that this function makes: a table that is written out, also in `setmetatable` or behind `or`. There is nothing to write for it, and no
way to make an exception. It isn't about:

- **A table that is handed to a function,** which may put it somewhere, or change it after it was put: `add(lines)` counts as neither.
- **A function inside** that changes or puts a table of the function around it: it can run at any time, or never. Such a table is mostly one that goes on changing,
  as what a window shows. A local that a function inside assigns isn't looked at.
- **A table from elsewhere:** from a parameter, the result of a call, or read from a field or an item. It may have been somewhere before, which the code there doesn't show.
- **A part with a name of its own.** After `local first = lines[1]`, `first.text = "a"` is a change of what is in `lines`, which isn't noticed even if `lines` was put somewhere.

It judges by names, not by what a condition says. So a way that can't be taken counts as well: after `if is_new then all[1] = one end`, `if not is_new then one.count = 1 end` is refused.

## Readonly

Not switched on yet (`mode` in `lua/annotated_lua/readonly.lua` is nil), as our code doesn't pass with it. Until then `Mutable(T)` is allowed in annotations and means `T`.

With it, what an annotation names can't be changed through that place, however deep, unless it says `Mutable(...)`:

```lua
--: Line = { text = String, at = Number }
--: Song = { name = String, lines = Mutable(List(Mutable(Line))), first = Line }

local function rename(song, name)
	--: is(song, Mutable(Song)); is(name, String)
	--: returns()
	song.name = name
end
```

- Whoever has a `Song` can change nothing in it. Whoever has a `Mutable(Song)` can set its fields and change `lines`, but not what is in `first`.
- What a function in a table gives or changes when it's called is up to its own signature.
- A `List(Dog)` can be used as a `List(Animal)` where it's readonly, as nobody can put another animal into it there.
- Some places need no word, as the checker works out whether they are changed, and holds whoever they come from to it:
  - `self` in a function without a `returns`; with one, not mentioning `self` says that the method doesn't change it, and `is(self, Mutable(Song))` that it does
  - what `is` says of a local
  - what `is` says of a parameter whose function has its type from elsewhere, such as `is(f, Blur)` or where it's handed over, which says it already
- A local that gets another value starts again: what was in it before has no say in whether the new one can be changed.
- What a function without a signature gives out of its file can be changed there if nothing in its own file speaks against it. What is in such a list or map can't, without a word.

`bin/pdog start=annotated_lua.run find_mutable.lua` finds all places where `Mutable` is missing, in one pass and without changing anything; with `--check` it prints the errors as if readonly were on.
Both read the list of files from the standard input, as `check.lua` does: `git ls-files -z '*.lua' | bin/pdog start=annotated_lua.run find_mutable.lua`

How it works: each place has a label, and "if all of these can be changed, that one has to be" is kept as a clause between labels (`readonly.lua`). What a changeable table needs in addition, that its items are of
exactly one type, is compared under the condition that it gets changeable.

## Files without types

In a file without types, such as the entry point of a process or a test, one thing is checked: the names that it uses of types that files with types declare. So after a renaming, no old name is left there.

- **An error** is a field or method that is read, called or set and that none of the types has that can be there; and a field that a table has too many. A table that is written where the type is asked for may have
  no other fields. One that is made elsewhere may, as it can serve several types, unless it lacks a field that has to be there: then the other one can be the old name of that.
- **Everything else** is not an error, as before: a wrong type, a value that can be `nil`, a parameter without a type. What such a file hands in isn't covered by the guarantee.
- **What is known** is what the checker infers. Of a parameter it knows nothing, so a file that gets its objects as parameters needs `is` for them, as `lua/pdog_tests/looks/cases.lua` has. What `is` says there is only used for the names.
- **Not noticed:** an old name in a table that another file made, a value that is loaded by a computed name, the name of an entry of a `Map`, and an old name that another type has that can be there.
- `dofile(root .. "/lua/linux.lua")` gives what that file returns, as `require` does, if the path is written out from "/lua/" on. So does `modules.require("web.hash")` in a file outside the sandbox, whatever the local before the dot is called.

`unchecked_names` in `lua/pdog/conventions.lua` lists the files where not even names are checked, each with the reason: the checker's own, those that call made-up C libraries, and tests with such names that nobody has gone through yet.

What a sandboxed process is handed is a `ModulePlatform` (`lua/sandboxed_process/child.lua`). Its module is loaded by a computed name, so nothing notices one that doesn't say `is(platform, child.ModulePlatform(...))`.

## Lua's library

What Lua and `lua/sandbox.lua` provide is declared in `lua/annotated_lua/lua_library.lua`, as our own functions are, with empty bodies. Only the checker reads that file, nobody runs it.
Hover and "go to definition" lead there.

```
function string.rep(text, count, separator)
	--: is(text, String); is(count, Number); is(separator, Optional(String))
	--: returns(String)
end
```

A function with several signatures is declared several times, each with another number of parameters. What no signature can say, such as that `error` never returns or that the pattern
in a call decides what `string.match` gives, is in `lua/annotated_lua/library.lua` with the reason. `tests/library_test.lua` calls LuaJIT's own functions and compares what they take and give with the declarations.

`pcall(f)` takes a function without parameters and gives its first result. Its two ways to return are linked as those of any function:

```lua
local worked, number_or_why = pcall(function() return 5 end)
if not worked then error(number_or_why, 0) end
return number_or_why + 1
```

Its declaration says `returns(True, T); returns(False, LuaErrorMessage)`. `True` and `False` are the types of `true` and `false`. A `LuaErrorMessage` can be used as a `String`.
So that it is always a text, `error` only takes a `String`, and the message of `assert` has to be a `String` or a `Number`, neither of them `nil`.

## Unsupported Lua

| | Instead |
|---|---|
| `goto` | `break`, `continue`, a function with `return` |
| metamethods, except `__index = C` in a class | a named function |
| `xpcall` | `pcall(f)` |
| `rawget`, `rawset`, `rawequal` | `t[k]`, `t[k] = v`, `==` |
| `select` | a list |
| coroutines | `create_step_function(f)` |
| `1LL`, `2i` | `Number` |
| weak tables through `__mode` | `weak_map()`, with weak keys |
| generic classes | a function that returns a table of functions, annotated with a generic type |
| `ffi` | not available in checked files |

`create_step_function` and `weak_map` are defined in `lua/sandbox.lua`. It also replaces `table.sort` with a stable merge sort that raises an error if the list
has a gap and tolerates an inconsistent comparison function.

## Known limitations

- List types don't express gaps. `table.concat` and `table.sort` raise an error at a gap.
- A parameter that is only passed on needs no type, so a mistake in its fields is reported at the caller of the outer function, or never if nothing calls it.
- Malformed patterns such as `("abc"):find("[")` aren't reported. A pattern is read where its type is one text: written in the call, in a local that isn't
  assigned again, or in a field whose type is that text. Captures of any other are `String` or `Number`, because `()` captures a position. A format has to be
  known in the same way.
- A table literal meant to be a `OneOf` needs an annotation if nothing before it determines its type, as in `self.state = { type = "idle" }`
  above the method that reads `self.state` as a `State`. The order also matters for a table literal without a type that is used both as a list and as a map: it is
  what it is first used as.

## What is kept of a checked file

The checker works through a file with its syntax tree, a variable for each expression, and the bounds between them. Files that require it need much
less: the type it returns, the types they can name, and for error messages where in the source these come from. So once a file is checked, `interface.lua`
packs just that into one flat list of numbers and strings, and everything else becomes garbage. The first file that requires it unpacks new tables from the list.

- **Memory** therefore follows the interfaces of all files plus the trees of the files being checked at that moment: one file, and the chain of
  files that require it.
- The list names each field that it keeps (`FIELDS`). A type has no way back to the syntax tree: a place is a stub with the kind of its node, its
  first and last byte, and the little that messages ask for.
- A type of another file is a reference to that file's list, by the unit that owns it there and its number in the unit (see "Units" below), so
  nothing is in two lists.
- Checking a file must not change the types of another one, or its result would depend on what was checked before. `closing.lua` closes everything
  that others can reach. Two things do add to foreign types: `extends`, and the ways between type parameters (`goes` in `generics.lua`). They are taken back
  when a file is packed, stored in its list, and added again when it is unpacked. They only count in files that require it, directly or not.
- Files that require each other in a cycle, and files that require one of those, are kept whole. A cycle is an error, so that doesn't last.
- With `has_facts`, as in `to_js.lua`, all files are kept whole, since the compiler needs the types of all expressions.

## Checking only what changed

`check.lua` keeps results between runs in `~/.cache/pdog-check` (or below `$XDG_CACHE_HOME`), so a run only walks files whose result can differ. It's one
SQLite database and its journal, and can be deleted at any time.

- **What a result depends on:** the path and source of the file, the checker, LuaJIT, which files its `require`s find, and the parts of those files that it
  used. A hash of all that is the key under which the result is kept, so an entry is never out of date and nothing has to be invalidated. Checkouts and
  simultaneous runs share the entries.
- **Errors are never kept.** A file with an error is walked in each run, and so are files in or above a cycle. What the conventions are about isn't
  such an error: functions without declared types, the types of which the file creates objects and its `require`s are kept with its result, and
  compared with the lists of exceptions in each run ("Our conventions").
- **What is read:** a run always reads and hashes all sources, once. The types of a file are only read when a file that requires it is walked.
- **What is removed** goes by frecency, how often and how recently a result was used, and recent is counted in new results, not in days. For each file, a use
  counts half as much after 16 newer results for that file, and a result whose uses count less than 1/2 together is deleted. So a result that was used n
  times stays for 16 × (1 + log2(n)) newer ones. Nothing goes because time passes, because a checkout is gone, or because much is kept: only new results for
  the same file push out its old ones.
- **Size:** about 38 MB for one version of the whole repository. Each change of the checker makes another one. There is no limit in bytes: the size follows from
  how many versions of each file are still in use. The results of files that don't exist anymore stay. Space that becomes free is used again, but the file
  doesn't shrink.
- **What is written:** a run that finds everything mostly writes nothing. Uses are counted by chance, each time for more than one, so few are written.
- **Damage:** nothing waits for the disk. A killed run leaves the database whole. After a power failure it can be damaged: a value is kept with its SHA-256, and a
  database that SQLite can't use is deleted. A run that can't write goes on without the cache.
- `kept.lua` decides what is looked up and kept, `cache.lua` stores it, `interface.lua` divides a file into units, `uses.lua` finds which fields a file reads.

`to_js.lua` keeps nothing between runs, since it needs the types of all expressions.

### Units

Adding one type to a file that 600 others require must not walk those 600 again, so a file depends on parts of another one, not on all of it. `interface.lua`
divides what it packs of a file into units:

| Unit | What it is |
|---|---|
| `:Name` | a type that other files can name |
| `.key` | a field of the table that the file returns. Only if it returns a table of its own with only string keys; otherwise the fields are part of `=` |
| `=` | the value that the file returns, without those fields |
| `+` | what the file adds to types of other files: `extends`, and the ways between type parameters |
| `=*` | the keys of all fields |
| `*` | the names of all types, and whether the fields are units |

Each packed object belongs to exactly one unit: a unit owns its root, and everything reachable from there that no earlier unit owns. An object's name is its
unit and its number within the unit. The packed lists of this file and of other files refer to it by that name, so the name survives changes to other units.
A unit's *stream* is everything the list holds about its objects, in the order of their numbers, with every reference written as a name. Its *edges* are the
units that the stream names. A stream holds no places, so moving code or changing a comment changes no unit.

### What a file uses

The walk of a file learns about a required file in three ways only, and `checker.lua` records each (`hand_out`):

1. **The value of `require`.** `uses.lua` looks at the syntax. If the call is the value of `local name = require(...)`, and every use of `name` is `name.key`
   with a key written out, read and not assigned, the file uses `=` and those `.key` units. Any other use (passing the value on, returning it, a method call,
   an index that is computed, an assignment to a field, `require(...)` inside an expression) means it uses `*`, which leads to every unit of the file.
2. **Types by name**, `module.Name` in an annotation. Each lookup goes through one function, which records the name: the file uses `:Name`. Asking for the list
   of all names, which only error messages do, means `*`.
3. **What the required file knows of the types of others** (`known_files`). The file uses the list of those files, and the `+` unit of each.

A unit that doesn't exist is recorded as absent. So a file that read a missing field or named a missing type is walked again when it appears; such a file
has an error anyway and is never kept, but the rule doesn't rest on that.

The result is kept under a hash of the source and of the stream hashes of all used units *and all units reachable from them by edges*, in this file and in
others. The list of what was used is kept with the source, so the next run can compute the same hash without walking.

### Why that is enough

A kept result may be used only if walking the file again would give the same result. The argument:

1. The walk is deterministic, and besides the source it reads only objects of other files, which it reaches through the three ways above. (This was already
   the premise of the cache: a result never depended on places or on the order of the checks.)
2. From an object the walk gets to other objects only by following references that the packed list holds. Every such reference is in a stream, and the unit
   it leads to is an edge. So everything the walk can reach from a used unit is in the units reachable by edges.
3. If all those units have the same streams as when the result was made, the objects are the same: same contents, same references, and the same *identity*,
   because a stream names each object it refers to. Two fields that share one object name the same unit and number; two equal copies have different names.
   This is why a hash per unit is sound although types are compared by identity.
4. So the walk would get the same answer to every question in the same order, ask the same questions, and produce the same result, including its packed list,
   whose references to other files are names that still mean the same objects.

Three places need more than "the reference is in a stream":

- **A field read doesn't see the other fields.** Reading `name.key` goes through `types.read`, which looks at `fields[key]` and at the rest of the table
  (whether it is open, its class, its index), never at other keys. The rest of the table is `=`. A missing field is an error.
- **A reference to the returned table from inside the file** (a function that returns the module, a method's `self`) leads to `=*`, so whoever can reach the
  table as a value depends on all its fields.
- **`of.table` of a kept file isn't the table.** Every variable below a field of a table has an `of` that names the table, so that a message can say
  "field x of M". If the kept `of` led to the returned table, each field would depend on all the others. So `pack` keeps, in place of a table of the file
  itself, a `shown`: what messages say of that table (`label`, `name`, `node`, `found_in`, `is_list`), and in the `of` the `set_at` of its field. A `shown` has
  no fields and leads to no type, so no code can get from a variable of another file to the table that it is in, whatever it reads; what it can read is in the
  streams like everything else. The `shown` of the returned table belongs to `=`. `errors.lua` reads `of.table` as either: the table while its file is being
  walked, the `shown` afterwards.

Whoever gives the walk a new way to learn about another file has to record it in `hand_out`, or make the file use `*`.

### Identity

The *identity* of a file is a hash of all its units and everything reachable from them. If the identities of all required files are unchanged, nothing the
file could have used has changed, so its result is found by one lookup (`way` in `kept.lua`) without reading any units. Only when an identity changed are the
units compared. A file whose result is reused this way keeps its identity, so files that require it are found by the one lookup again.

"A unit and everything reachable from it" is one hash, `reach_of` in `kept.lua`: of the units of the same file that it leads to, each with its key and the
hash of its stream, and of what the units of other files that those name reach. It is worked out once per unit in a run, so a key costs the edges of its own
units and not a walk over all that they reach. Two units have the same hash exactly if they reach the same units with the same streams: a stream names the
units it leads to, so equal streams have equal edges.

The hash of a stream is made while `divide` writes it (`stream`, `add` and `key_of` in `cache.lua`), so there is no list of its values.

## In an editor

`lua/annotated_lua/helper.lua` is the checker for open texts, as a `LanguageAssistant` (`lua/writing/language_assistant.lua`): problems with their other places, types, definitions and uses, also in other files. What the
editor has counts, not the file on disk, also for the files that require it.

- **Language server:** `lua/writing/language_server.lua` serves any `LanguageAssistant` over the Language Server Protocol 3.17. `lua/annotated_lua/language_server.lua` hands it the checker, and an editor starts
  `bin/luajit lua/pdog/start.lua start=annotated_lua.serving_editor`, which speaks over its standard input and output. Linux only so far.
- **Only what changed is checked again:** the results are those of "Checking only what changed", kept in memory while a text is being changed. Checking takes turns every 10 ms, or after the
  step that it is in (up to about 0.2 s): questions about a place come first, then problems, then uses.
- **A text that can't be parsed** shows its syntax error. Types, definitions and uses are then told from the last version that could be parsed, but only where the lines that changed since can't
  have made them different (`lua/annotated_lua/still_true.lua`): names and declared types, no inferred ones. Otherwise there is no type, and definitions and uses say why there is no answer.
- **Uses** are all or none: if a file that could contain some can't be parsed, the answer says which.
- Problems are told for open files only, as a `LanguageAssistant` has no way to tell others.

### VS Code

`lua/vscode_extension/extension.lua` is an extension for VS Code 1.100 or later, compiled by `lua/annotated_lua/to_js.lua` (docs/javascript.md, "For other programs"). It uses no packages. For each opened folder that has
`lua/annotated_lua/serving_editor.lua`, it starts that folder's own server, so each checkout is checked by its own rules. As this runs a program of the folder, it does nothing until VS Code
is told to trust the folder.

1. `bin/pdog start=annotated_lua.run extension.lua pdog-lua.vsix`
2. `code --install-extension pdog-lua.vsix`
3. Open the folder of the repository itself, not one above or below it, and trust it.

After a change of the extension, do both again with `--force`; after a change of the checker, run "Developer: Reload Window". What goes wrong is under "Output", "Pandora's Glass Lua". To remove it: `code --uninstall-extension rhizone.pdog-lua`.

### Tests

`bin/pdog start=annotated_lua.run tests/helper_test.lua [SEED [COUNT]]` makes random changes in random programs and in some of our files, and compares every answer with that of a checker that keeps nothing. For lines that aren't
finished, it compares with the same text without the mistake. `bin/pdog start=annotated_lua.run tests/language_server_test.lua [SEED [COUNT]]` speaks the protocol as an editor does, with unsaved, broken, closed and
changed files, and positions in UTF-16; and once with `lua/writing/language_client.lua` as the other side. `bin/pdog start=annotated_lua.run tests/all.lua` runs both.

## Several processes

`check.lua --workers N` starts N more processes of itself (`lua/annotated_lua/all.lua` passes `CHECK_WORKERS`, and starts none without it). They only fill the cache: each
checks the files it is told and keeps the results as any run does. The process that started them then checks every file as it always does, finds the results
kept, and prints. So what is printed can't depend on the processes, their number or the order: it is the output of one process over a cache, and a result in
the cache is the same whoever wrote it. A wrong order, a process that dies or a file that two of them check costs time only.

- `workers.lua` tells a process a file once the files it seems to require are done, so the process finds those kept and walks that file alone. What a file
  seems to require is every `require("...")` in its source, read as text: too many or too few only change the order.
- Before any process is started, `find_kept` in `checker.lua` finds what is kept without walking. If fewer than two files per process could be walked at
  once, the starting process walks those itself and looks again, up to three times: after an edit to one file, most others are usually found kept once that
  file is walked. Only if many files wait are processes started.
- A file with an error is never kept, so every process that needs it walks it, and so does the starting process, which reports the error.
- A process takes up to 0.6 GB in a full check, as it unpacks the types of all that its files require.
- A process is a companion (`lua/worker_process.lua`), started with `start=annotated_lua.worker`, that is told files and answers over the connection to it (`workers_apart.lua`). There are none on Windows.

## Writing types in

    git ls-files -z '*.lua' | bin/pdog start=annotated_lua.run write_types.lua lua/ui/interaction_state.lua                     # writes these files
    git ls-files -z '*.lua' | bin/pdog start=annotated_lua.run write_types.lua --check --say all lua/ui/interaction_state.lua   # only says what it would write, and what it leaves out

`write_types.lua` writes the types that the checker infers for the parameters and results of functions with a name into a file that has none for them, so that from then on each check compares
them. Locals and what is written already stay as they are. `inferred.lua` says how a type is found: from what the function does with a parameter, from what it is called with if it is a local
that is only ever called, and from what it returns.

With `--results` it only writes `returns`, and only for functions that state a parameter. Results of which more than one can be nil are left out, as `inferred.lua` doesn't tell which of them are there together:
that takes several `returns`, written by hand.

It only names types that the file or one that it requires declares, and never adds a `OneOf`. Where several fit or none does, it writes nothing and says why. A type that one declared type extends,
or a few fixed texts, are left to a person too, as either could be meant. What it wrote is checked, and taken out again if that finds an error, and a file is only written if the checker then accepts all of it.

## Formatting

    bin/pdog start=annotated_lua.run format.lua lua/text/editor.lua           # writes these files
    bin/pdog start=annotated_lua.run format.lua --check lua/text/editor.lua   # only says which would change, and fails if one would

`lua/annotated_lua/all.lua` does the first with all files before it checks them, and `lua/annotated_lua/all.lua --check` the second, once `formatting.is_on` in `lua/pdog/conventions.lua` is true. It is false
until all files were formatted in a commit of their own. After that commit's formatting, `lua/web/codecs_from_annotations/write_codecs.lua`, `lua/gpu/from_khronos/write_bindings.lua` and `lua/bind/from_headers/write_bindings.lua` have to
run, as what they write has hashes of sources. The generators format what they write by `lua/pdog/formatted_text.lua`, under the same setting.

**Guarantee:** a file is only written if its tree, annotations, comments and LuaJIT's bytecode are those from before, if formatting it again changes nothing, and if nobody changed
it meanwhile (`lua/text/source_edits.lua`; on Windows, which can't exchange two names, a change in the last instant before the rename would be lost). Any other file is named, with why.

A style is a value of `lua/formatting/style.lua` that says how each place of the grammar is written. `lua/formatting/repository.lua` is this repository's, made of `style_components.lua`; no
part is built into the engine (`layout.lua` for white space, `spelling.lua` for `and` or `&&`, quotes and the like). Before it formats, it names every place that the style leaves
unanswered or answers in two ways, so a style fails at once and not at the first file that has such a place.

`bin/pdog start=annotated_lua.run places.lua` finds the places in what the parser reads, in about three minutes, and compares them with `grammar_position_list.lua`. After a change of the syntax it says which
places are new, which of them only a general rule of the style answers, and which ways to write one program no style is asked about.
`bin/pdog start=annotated_lua.run tests/formatting_test.lua 1 200` holds random styles against random programs. For an editor, `formatter.lua` gives the separate edits of one text.

## Our conventions

`conventions` in `lua/pdog/conventions.lua` has what this repository demands of its own declarations. These aren't rules of the type checker, which knows nothing of them, and they hold
for no other code. Each convention is a record: what it is about (`type`, `member`, `function`, `undeclared_interface` or `loaded_implementation`), a condition that refuses a declaration,
what to write instead, and the file with its exceptions. `lua/annotated_lua/conventions.lua` applies any such record. `check_names.lua` applies those about types and members to all files together, and
`lua/annotated_lua/declared.lua` says what is known of a declaration. `check.lua` applies the others, as they need the inferred types.

Five are in force: a type name is declared once, a member name is declared once, a function that other files get has declared types, a type with functions is declared as an interface or as data, and
only the composition root loads implementations.

- A type is the same as another where the code names it: `--: local Rect = shapes.Rect`.
- A member is the same as that of another type where `extends` says that its type is one of those, directly or over others. The type checker compares the two in files that it checks.
- They don't hold for files whose first line says that a program of ours made them, or for those in `named_by_others`.

`data/conventions/repeated_types.txt` and `data/conventions/repeated_members.txt` list what broke them when they began. An entry that no longer applies is an error, so the lists get shorter; an addition
shows in the diff. After renaming or merging types, this removes what no longer applies, and never adds anything:

    git ls-files -z '*.lua' ':!bin/lua' | bin/pdog start=annotated_lua.run check_names.lua --shorten data/conventions/repeated_members.txt > shorter.txt

`extends` can't express these: the text that tells the cases of a `OneOf` apart (`is = "key"`), a field that is optional in only one of the two types, a field with a narrower
type, and one that is a `Method` in one type and a `Function` in the other. New code that needs one of them adds to the list, and so does a file that gets types for the first time, for the names that it already uses, and a rename that gives fields with the same meaning the same name; a type or field that is made up then needs a name of its own. A field can't be named as a type either (`x = Point.x`). `lua/annotated_lua/tests/conventions_test.lua` plants mistakes of each kind, and `undeclared_functions_test.lua` beside it has programs for each way in which other files get a function.

**A function that other files get has declared types** for each parameter and for its results. Otherwise, a mistake in its body becomes what the others are checked against:

    lua/a.lua:2:10: error: other files get 'P.take', but its results have no declared type: add --: returns(...)

- Other files get what the type of the returned value leads to: the returned function, a function in the returned table or in a table in that, and the methods and fields of each class of which they get an
  instance, also as a result, in a declared type or as the argument of a callback. `lua/annotated_lua/undeclared_functions.lua` follows these types, so it doesn't matter how the function got there.
- A signature at the top of the function declares its types, and so does the type that its place has: `is(name, Finder)`, or a declared type of the table or field that it is put into. `returns()` says that it
  returns nothing. A function that is written as an argument needs nothing.
- `extends(Queue, Sized)` doesn't declare the methods of `Queue`: they are compared with those of `Sized`, but others see what was inferred.
- What is in results that aren't declared isn't reported by itself, except for classes: once the results are declared, it is compared with their type.
- It holds for files that are checked for types and that no program of ours made.

`data/conventions/undeclared_functions.txt` lists the functions that broke this when it began, as `file: name name`, where `return` is a returned function without a name. An entry covers all that a function lacks, and
all functions of that name in the file. After declaring types, this removes what no longer applies:

    git ls-files -z '*.lua' ':!bin/lua' | bin/pdog start=annotated_lua.run check.lua --shorten data/conventions/undeclared_functions.txt --all > shorter.txt

**A type with functions is declared as an interface or as data,** if another file creates an object of it. The types alone don't tell the two apart: a menu item with a callback is data.

- An interface is declared as code ("Interfaces" above). `--: is_data_type(MenuItem)` says that a type is data, such as options, or what a constructor gets.
- Functions count that are in the fields of the type, also in lists and in records without a name. Those in a type with a name of its own count for that type.
- It holds for types of files that aren't made by a program of ours or listed in `named_by_others`.

`data/conventions/undeclared_interfaces.txt` lists the types that broke this when it began.

**Only the composition root loads implementations,** which is `lua/pdog/startup/`, and for a test the test itself (`lua/pdog_tests/`). An implementation is a file that creates an object of an interface that another file declares:

    lua/a.lua:1:15: error: 'lua/system_clock.lua' implements Clock, so only the composition root can load it: take the object as an argument

- A file creates an object where a new table or an instance of a class gets the type: from an annotation, a parameter, a result, or a type that `extends` the interface. Passing an object on isn't creating one.
- `lua/annotated_lua/object_creations.lua` collects this while the types are checked. An implementation needs no mark.
- `require` in an annotation only names types and doesn't count.
- It doesn't find an implementation in the file that declares the interface, in a file without types, or of an interface that isn't declared as one yet.

`data/conventions/loaded_implementations.txt` lists the files that broke this when it began, each with what it loads. `check.lua --shorten` shortens both lists, as above.

## Implementation and tests

Inference is Simple-sub (Parreaux, "The Simple Essence of Algebraic Subtyping", ICFP 2020), extended with mutable fields, nominal types and flow-sensitive narrowing.
Comments in `types.lua`, `generics.lua`, `closing.lua` and `walk.lua` cite the sources of the individual rules. No proof covers the combination.
"Filled first" is checked by itself, after the types (`filled.lua`), from names and the order of the code only.

`bin/pdog start=annotated_lua.run tests/all.lua` runs all tests, on at most a quarter of the cores. Beside the repository's LuaJIT it needs only `git`, which it finds on `PATH`; the shell of `flake.nix` (`nix develop`, or `.envrc` with nix-direnv) has it. Many of the tests generate random programs, run the accepted ones and fail if a value has the wrong type.
`bin/pdog start=annotated_lua.run tests/plant.lua` tests the tests: it plants bugs in the checker and reports those that no test detects. Known undetected ones are in `unnoticed.txt`.
`tests/all.lua` plants 24. They are chosen by a hash of the mistake, so a change to the checker leaves the choice as it is, except for mistakes in the changed code.

`lua/annotated_lua/all.lua` fails until `tests/all.lua` has passed with the current checker. When all tests pass, `tests/all.lua` writes a digest of the checker and its tests to
`data/tests/annotated_lua/tested_checker_digest.txt`, which is committed with the change. `lua/annotated_lua/tests/tested_checker_digest.lua` compares it with the current files (0.1 s) and says what the digest
covers. After a merge of two changes to the checker, the tests have to run again, as neither digest fits the merged files.

`lua/annotated_lua/tests/attacks.lua` is the guard against the checker becoming unsound again: 2,131 programs written to get something unsound past it, each with the
outcome it must have, and `attacks.txt` with the errors of the refused ones. `bin/pdog start=annotated_lua.run tests/attack_test.lua` runs them all in about 3 seconds.
`lua/annotated_lua/tests/lines_test.lua` generates functions with several `returns` lines and code that tests what they give. It lists every combination of values that can be there, and what never fails for any of
these has to be accepted, and nothing else, where no local gets another value; what is accepted elsewhere may not fail when it runs.
`lua/annotated_lua/tests/filled_random_test.lua` does the same for "Filled first": it runs random programs that put and change tables, and none that is accepted may change one too late.
These tests call the checker directly: they don't cover what `kept.lua` and `cache.lua` keep between runs, or `check.lua`'s workers.

Readonly is tested while it's off for everything else: `readonly_test.lua` has written programs. `readonly_random_test.lua` generates some, and runs those that are accepted with every stated place watched; nobody
may change something through a place that doesn't say `Mutable`. `readonly_growth_test.lua` and `readonly_kept_test.lua` run the measurements and the steps of the tests of those names with it.

`lua/annotated_lua/tests/kept_test.lua` guards those. A result that is out of date shows as a wrong "0 errors", which no other test sees. It edits a made-up
repository step by step (`kept_steps.lua`: 74 written steps, one for each thing a file can take of another; then random edits) and after each step runs
`check.lua` itself six ways, which all have to print the same: without a cache, with an empty one, with that of all steps before, with other processes
from an empty cache and over a kept one, and with a cache that loses entries while it runs. The cache is a table in memory with the interface of
`cache.lua`, and a process is `check.lua --worker` as a coroutine that stands still at any use of the cache, in an order that the seed decides. It also
counts what the output can't show: no file is walked that can't have another result, a file is parsed once (twice in or above a circle), a process is told
a file once those that it requires are done, and some written steps name the files that are walked. `bin/pdog start=annotated_lua.run tests/kept.lua` repeats the written steps with files
in a folder, `cache.lua` over a folder and real processes. Neither sees `cache.lua` writing a wrong entry that it also reads back wrongly the same way.

`lua/annotated_lua/tests/cache_test.lua` guards `cache.lua` itself: what goes and what stays, that the database stops growing, and that no value is ever wrong
while many processes use one database at once, some are killed, and its pages are damaged.

`lua/annotated_lua/tests/planted_test.lua` guards the way to the repository's own files: one file of each folder begins with a mistake in what `check.lua --all` reads, and one of each folder with files without types with a wrong name, and each
has to be found (3 s, only when the checker or the folders are others). `lua/annotated_lua/all.lua` also counts the files itself and compares that with how many were checked for names and for types, and `check.lua`
fails if a file that it was to check has no result.

`lua/annotated_lua/tests/` was removed with the other tests on December 28, 2026 and restored the same day, as a guard that is to be run (the compiler's, `lua/annotated_lua/javascript/tests/`, came back after it: docs/javascript.md, "Tests"). The whole of
`bin/pdog start=annotated_lua.run tests/all.lua` then passed: every test without a failure, and 24 planted mistakes all noticed, in 374 seconds one test at a time on four cores.
`lua/annotated_lua/all.lua` runs six of them each time: `conventions_test.lua`, `undeclared_functions_test.lua`, `interfaces_test.lua`, `attack_test.lua`, `known_test.lua` and `kept_test.lua` with 6 random steps. That adds about 2 seconds to a run
that keeps nothing (35 to 38 s on three cores) and under a second to one that finds everything kept (7.4 to 8.0 s), as they fill cores that are idle while
the types are checked. `bin/pdog start=annotated_lua.run tests/plant.lua` also plants its mistakes in `check.lua`, `interface.lua`, `kept.lua`, `uses.lua` and `workers.lua`.

