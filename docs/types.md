# Types

`check/` finds mistakes in Lua programs before they run: a misspelled field, a wrong argument, a value that can be
`nil`. It works out most types itself. You write types in comments that begin with `--:`, so LuaJIT ignores them.

    git ls-files -z '*.lua' | check/run check.lua lua/text/editor.lua

checks `lua/text/editor.lua` and all files that it requires. The list on the standard input is that of all files that `require`
can find. `check/all` checks the types of all files in `lua/` and `examples/` and of the tests that say theirs, and names those that can't be checked. In all
other Lua files of the repository it only checks syntax and names.

**What it promises.** An accepted program doesn't index, call or calculate with a value of the wrong kind, and `nil`
doesn't turn up where a value is expected. A program can still fail in other ways: `error`, a library function that refuses
a number, a pattern or a list with a gap, a stack overflow, no end. This promise is tested, not proven.

Each program below is run by `check/tests/document_test.lua`. If a block with an error follows, the checker prints
exactly that; otherwise it accepts the program.

## Writing programs

### What needs no type

Locals, results, and parameters that are only calculated with, compared, passed on or called:

```lua
local function add(a, b)
	return a + b
end
local function twice(f, x)
	return f(f(x))
end
local sum = twice(function(x) return add(x, 1) end, 5)
local text = twice(function(x) return x .. "!" end, "a")
return sum + 1, text:upper()
```

`twice` works for numbers and for strings: a function gets the most general type that fits its body.

### What needs one

A parameter whose fields, methods or items the function uses. `is` goes at the start of the function:

```lua
--: Song = { name = String, seconds = Number }

local function longest(songs)
	--: is(songs, List(Song))
	local best = nil
	for _, song in ipairs(songs) do
		if not best or song.seconds > best.seconds then
			best = song
		end
	end
	return best
end

local best = longest({ { name = "Intro", seconds = 61 } })
return best and best.name
```

Without it:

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

### Types

| Written | Meaning |
|---|---|
| `Number`, `String`, `Boolean` | as in Lua |
| `Optional(T)` | a `T` or `nil` |
| `List(T)` | a table with the keys 1, 2, 3 ... |
| `Map(K, V)` | a table with any keys of type `K` |
| `Set(K)` | a table that only says which keys of type `K` are in it: each value is `true`. `set[key] = nil` takes one out |
| `Function({ A, B }, { R })` | its parameters and its results |
| `OneOf(A, B)` | one of several types, see below |
| `{ name = String }` | a table with these fields |
| `"left"` | only this string |
| `Rest(T)` | last among parameters or results: any number of further ones, as in `Function({ String, Rest(Number) }, {})` |
| `Method({ A }, { R })` | only as a field of a declared type: it is called as `x:name(a)` |

The annotations are these four:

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

- `Song = ...` declares a type for the whole file. It may contain itself: `Tree = { left = Optional(Tree) }`.
- `extends(A, B)`: from there on, an `A` can be used as a `B`. It is an error if `A` lacks something that `B` has.
- `is(x, T)` and `is_function(f, parameters, results)` say what something is. They are checked, never just believed. That
  of a function is written directly below its `end`, or first in its body. It holds for every call, also for those above
  it and inside the function. That of a field, or of a local that a function captures, holds for all that is ever
  assigned to it.
- A function returns as many values as its type says, not more and not fewer: `{ f() }` and `g(f())` pass everything on.
  What it never returns is written as `nil`, as in `return x, nil`. If it returns all of them in one place, those that can
  be `nil` may be left out in another, as in `return x` next to `return nil, "why"`. But the first is always there: for
  `Optional(Number)`, a function that ends without `return` has to say `return nil`. So `assert(f())` and `tostring(f())`
  get a value from every function whose type has a result. Only `Function({}, {})` takes a function with any results, and
  then they can't be used. If one call can call several functions, they return the same number of values.
- `List(T)`, `Map(Number, T)` and `Set(Number)` are different types, although all are tables with numbers as keys. `#`,
  `ipairs` and the functions of `table` want a list. A table that is written out and has no stated type becomes the first
  of these that it is used as, and can't be another one later.
- A function can have fewer parameters than its type, but not more, not even optional ones: `tonumber` isn't a
  `Function({ String }, { Optional(Number) })`, as something else could arrive where it expects a base.
  `|text| -> tonumber(text)` is one.

Declared types are told apart by name. Two with the same fields are different until `extends` says otherwise:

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

This holds for functions, too:

```lua
--: Image = { width = Number, height = Number }
--: Blur = Function({ Image, Number }, { Image })
--: Sharpen = Function({ Image, Number }, { Image })

local function soften(image, blur) --: is(image, Image); is(blur, Blur)
	return blur(image, 2)
end
local function edges(image, amount)
	return { width = image.width - amount, height = image.height }
end
--: is(edges, Sharpen)
return soften({ width = 9, height = 9 }, edges)
```
```
main.lua:12:42: error: 'soften' needs a Blur, but 'edges' is a Sharpen, which isn't declared as one
 12 | return soften({ width = 9, height = 9 }, edges)
    |                                          ^^^^^
  help: Sharpen takes and returns what a Blur has to. If it's meant to be one, write --: extends(Sharpen, Blur)
```

What a table or a function is, is said in one of three ways:

- It is written right where a type is wanted: as an argument, in a field, as a result, or in a local with a type. So a
  callback needs nothing: `soften(image, function(image, amount) return image end)`.
- `is(edges, Blur)` says it where the function is defined. This also gives its parameters their types, and can stand in
  place of `is_function`.
- `extends(Sharpen, Blur)` says it for all of that type. For functions, parameters and results have to fit.

Any other function isn't a `Blur`, although it takes and returns the same: one in a local without a type, one that only has
`is_function`, one from the library. The other way around, a `Blur` can be used where only its shape is asked for,
`Function({ Image, Number }, { Image })`. So a function that takes any callback says `Function({}, {})`, and gives it a name
only if not every such function is meant.

A type of functions that take functions says exactly which. A function whose parameter is a `Blur` can't be used as
`Function({ Function({ Image, Number }, { Image }) }, {})`, as it could then be called with one that isn't a `Blur`.

`Resize = Setter(Number)`, where `Setter` is another declared type with a parameter, see below, makes no new type, only a
shorter name.

### Types with parameters

A type that is the same for many others is a function in an annotation. It takes types and returns one:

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

`Signal` alone is no type, `Signal(Number)` is one, with every `T` in it a Number. The body is one `return`, and can use
the type itself: `function Tree(T) return { value = T, children = List(Tree(T)) } end`. Other files write
`signals.Signal(Number)`.

In the annotation of a function, one capital letter that nothing declares, such as `T`, `U` or `T2`, stands for any
type. Each call decides which. In that function, and in all that is written inside of it, it is the same `T`, so
`is(found, List(T))` can stand there. Nothing is known of it, except that it is always the same type:

```lua
local function name_of(thing)
	return thing.name
end
--: is_function(name_of, { T }, { String })
```
```
main.lua:2:9: error: 'thing' can be of any type here, so it has no field 'name'
  1 | local function name_of(thing)
    |                        ^^^^^ T comes from here
  2 |     return thing.name
    |            ^^^^^
  help: write a type with this field instead of T
```

`T` can also be `nil`. So `thing` can only be a key in a table once it was tested, as in `if thing ~= nil`. Other tests
tell nothing of it: `type(thing) == "string"` doesn't make it a String.

A function with a `T` is defined once and not assigned again. A function that is written as a value, as in
`f(function(x) ... end)`, can use the `T` of the function around it, but have none of its own.

**When one can be used as the other.** `Listener(Animal)` can be used as `Listener(Dog)`, if `Dog` extends `Animal`: what
takes any animal also takes a dog. This depends only on where `T` is in the type:

| `T` is | Example | `X(Dog)` can be used as |
|---|---|---|
| only what comes out: a result, what a method returns | `Function({}, { T })` | `X(Animal)` |
| only what goes in: a parameter, or a parameter of a parameter's parameter | `Function({ T }, {})` | nothing else, but `X(Animal)` as `X(Dog)` |
| both, or in a field, a `List`, a `Map` or a `Set` | `{ value = T }` | only `X(Dog)` |

A field can be assigned. If a `Signal(Dog)` could be used as a `Signal(Animal)`, one could set its `get` to a function
that returns a cat, and whoever has the `Signal(Dog)` would get that:

```lua
--: Animal = { name = String }
--: Dog = { name = String, age = Number }
--: extends(Dog, Animal)
--: function Box(T) return { value = T } end

local function fill(box) --: is(box, Box(Animal))
	box.value = { name = "Tom" }
end
local kennel = { value = { name = "Rex", age = 3 } } --: is(kennel, Box(Dog))
fill(kennel)
return kennel.value.age
```
```
main.lua:10:6: error: 'fill' needs a Box(Animal), but 'kennel' is a Box(Dog)
 10 | fill(kennel)
    |      ^^^^^^
  help: the types in Box have to be the same, as its fields can be assigned
```

A function that is to work with every box says `Box(T)` instead.

**extends.** `extends(Setting(T), Signal(T))` says it for every `T` at once. The first has only such letters in
parentheses, each once. `extends(Volume, Signal(Number))` is possible, too.

**Limits.** A `T` alone can't be a case of `OneOf`, as nothing would tell it from the others; `Optional(T)` can be
written. A type can't contain itself with ever larger types, as in
`function Nested(T) return { inner = Optional(Nested(List(T))) } end`.

### nil

What can be `nil` has to be tested before it is used. That includes every item that is read with a key:

```lua
local names = { "a", "b" } --: is(names, List(String))
return names[1]:upper()
```
```
main.lua:2:8: error: 'names[1]' is possibly nil
  2 | return names[1]:upper()
    |        ^^^^^^^^
  help: test it first, as in: if names[1] then
```

A test is any condition: `if`, `and`, `or`, `not`, `while`, `assert`, or a comparison with `nil`:

```lua
local names = { "a", "b" } --: is(names, List(String))
local first = names[1]
if not first then
	return ""
end
return first:upper() .. (names[2] or "none"):upper()
```

`ipairs` and `pairs` never give `nil`. A test of a field holds until something could have changed the field: a call of any
function, also one of the library, an assignment to a field of the same name or with a computed key, or a loop. A test
before a loop doesn't count in it or after it. A local keeps it:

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

This also holds within one statement: `x?.n = f()` tests `x`, calls `f` and only then uses `x`, as LuaJIT reads a local
again after the call. If some function assigns that `x`, it is refused: `f` may be the one that calls it.

### One of several types

The cases of a `OneOf` are told apart by their kind, as `OneOf(String, Number)` with `type(x)`, or by a field that has
its own string in each. An `if` without `else` needs a branch for every case, unless all of its branches end with
`return` or the like:

```lua
--: Key = { kind = "key", key = String }
--: Scroll = { kind = "scroll", distance = Number }
--: Event = OneOf(Key, Scroll)

local function describe(event)
	--: is(event, Event)
	local text
	if event.kind == "key" then
		text = event.key
	elseif event.kind == "scroll" then
		text = "by " .. event.distance
	end
	return text:upper()
end
return describe({ kind = "key", key = "a" })
```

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

```lua
local function size(value)
	--: is(value, OneOf(String, List(Number)))
	if type(value) == "string" then
		return value:len()
	end
	return #value
end
return size("abc") + size({ 1, 2 })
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

local function total(shapes)
	--: is(shapes, List(Shape))
	local sum = 0
	for _, shape in ipairs(shapes) do
		sum = sum + shape:area()
	end
	return sum
end
return total({ Square.new(2), Square.new(3) })
```

A class is written just like this: `C.__index = C`, and `setmetatable` with a table literal. A field that isn't in the
literal, or is `nil` there, may be `nil` in every method. An instance has only fields with names; a list goes into one of
them, as in `self.items[i]`. The class is also a type, `Square`. `extends` goes below the methods.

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

The types of another file are written with the local that has it:

```lua
local shapes = require("shapes")

local function longer(a, b)
	--: is(a, shapes.Point)
	--: is(b, shapes.Point)
	return shapes.length(a) > shapes.length(b)
end
return longer({ x = 1, y = 2 }, { x = 0, y = 1 })
```

Whether a file has an error depends on that file and on those it requires, and never on who else uses them. So once a file
is done, its types are fixed. Where it leaves open what something holds, another file can't add that:

```lua
-- names.lua
local kept = {}
local names = {}
function names.add(name) kept[#kept + 1] = name end
function names.first() return kept[1] end
return names
```

```lua
local names = require("names")
names.add("Blur")
```
```
main.lua:2:11: error: 'kept' needs a type in names.lua, as this puts a String into it
  2 | names.add("Blur")
    |           ^^^^^^
  in names.lua:
  2 | local kept = {}
    |              ^^ has no type here
  help: write --: is(kept, List(String)) there
```

It also counts as said if `names.lua` itself puts a String into the list, or uses what is in it as one. A field that other
files set has to be there already: `names.last = nil`. An `extends` counts in the file that says it and in those that
require that file.

### Errors

`attempt(f)` replaces `pcall`. It gives the result of `f`, or `nil` and the message:

```lua
local value, message = attempt(function()
	return assert(tonumber("12"), "not a number")
end)
if not value then
	return message
end
return value + 1
```

### Patterns and formats

If they are written as a literal, the checker reads them:

```lua
local hours, minutes = ("12:30"):match("^(%d+):(%d+)$")
if not hours then
	return nil
end
return ("%s hours, %d minutes"):format(hours, tonumber(minutes) or 0)
```

Of any other pattern it only knows that each capture is a `String` or a `Number`, as `()` gives a number:

```lua
local function first(text, pattern)
	--: is(text, String)
	--: is(pattern, String)
	local found = text:match(pattern)
	return found and found:upper()
end
return first
```
```
main.lua:5:19: error: cannot use 'found' as a String: it can be a String or a Number, depending on the pattern
  4 |     local found = text:match(pattern)
    |                   ^^^^^^^^^^^^^^^^^^^ '()' in a pattern gives a Number, all else a String
  5 |     return found and found:upper()
    |                      ^^^^^
  help: test it first, as in: if type(found) == "string" then
```

## What isn't supported

| | Instead |
|---|---|
| `goto` | `break`, `continue`, a function with `return` |
| metamethods, except `__index = C` in a class | a function with a name |
| `pcall`, `xpcall` | `attempt` |
| `rawget`, `rawset`, `rawequal` | `t[k]`, `t[k] = v`, `==` |
| `select` | a list |
| coroutines | `in_pieces` |
| 64-bit integers and complex numbers, `1LL`, `2i` | `Number` |
| tables with weak keys through `__mode` | `weak_map()` |
| a class with a type parameter, `Stack(T)` | a function that returns a table of functions, with a type such as `Stack(T)` |
| C pointers, `ffi` | |

Also not known: that an index is within a list, so `names[i]` can be `nil` even in `for i = 1, #names`; and that one of
two results is there when the other is `nil`. After `local value, why = open(name)`, `return value or #why` is refused,
whether `open` has a type or not: `why` needs a test of its own, or a default, as in `why or "?"`. Only the library has
functions whose results are known to be there together: `for key, value in pairs(t)`, and the captures of a literal
pattern in `for a, b in text:gmatch("(%a)=(%d)")`.

Two mistakes are found late or not at all:

- A parameter that a function only hands on needs no type. So in `local function g(x) return f(x) end`, where `f` takes a
  `Song`, a misspelled field of what is handed to `g` is reported where `g` is called, and never if nothing calls it.
- A pattern that is malformed, such as `("abc"):find("[")`, isn't reported. It ends the program when it runs.

There is no type that turns the checker off, no cast, and no comment to ignore an error.

## Where the rules come from

| Rule | Source |
|---|---|
| Working out types with subtypes: variables with lower and upper bounds, one function for all constraints, generic functions by levels | Parreaux, "The Simple Essence of Algebraic Subtyping", ICFP 2020 |
| Adjusting levels in place, as a table can't be copied | Rémy 1992 |
| A field has a type that is read and one that is written | Reynolds 1988; Dolan's thesis on MLsub |
| What a test makes of a type: conditional constraints | Aiken, Wimmers and Lakshman 1994; Pottier 2000 |
| Tests narrow the type of a local | Tobin-Hochstadt and Felleisen, "Logical Types for Untyped Languages", ICFP 2010 |
| Each assignment of a local makes a new variable | static single assignment form |
| A local that a function captures and that is assigned later has one type | `ref` in ML |
| Types with parameters are compared by how each parameter is used | Emir, Kennedy, Russo and Yu, "Variance and Generalized Constraints for C# Generics", ECOOP 2006; that it is found out and not written: datatypes in OCaml |
| A `T` in the annotation of a function is a type of its own in the body, which may not leave it | skolem constants; found by levels, as in GHC |
| The same `T` inside of the function | `ScopedTypeVariables` of GHC |
| No type that contains itself with ever larger types | expansive cycles, ECMA-335 II.9.2; Kennedy and Pierce, "On Decidability of Nominal Subtyping with Variance", FOOL 2007 |
| Functions that use each other get their types together | Haskell 98 report, 4.5.1; Tarjan's algorithm |
| What is assigned before it is used | Java Language Specification, chapter 16; for fields, the initializers of Swift |
| Tests of fields hold until a call, an assignment or a loop | Flow |
| Patterns and formats are read | the formats of OCaml's `printf` |
| Any number of results, and that a function has as many as its type | the type packs of Luau |
| The first result is there wherever a function returns | `noImplicitReturns` in TypeScript |
| A table is a list, a map or a set, and stays that | declared types told apart by name; that the first use decides: type inference in ML for what isn't generalized |
| The types of a file are fixed when it is done, with what is known of them by then | rule 2 of the monomorphism restriction, Haskell 2010 report, 4.5.5; which type that is: the least solution, as in the paper's `coalesce`. OCaml refuses such a file |
| `false`, where others can set it, is a Boolean | the widening of literals in TypeScript |
| Where an `extends` counts | instances in Haskell |
| What has an error fits everything afterwards | the error types of compilers such as rustc |
| Types that are too large are an error | `type_length_limit` of rustc |

## Our own decisions

- **A parameter with fields needs a type.** Simple-sub doesn't need one: it would accept any table with such a field.
  Then a misspelled field is reported at the callers, or never. rustc demands a type for every parameter, we only for
  these.
- **Declared types are told apart by name**, those of functions like those of tables. Two types that happen to have the
  same fields, or the same parameters, rarely mean the same, and messages can say `Song`. A `OneOf` is the exception: its name
  is only a shorter way to write the cases, which have names of their own.
- **`nil` is a type of its own**, and each read with a computed key can give it. It is the most common mistake in Lua.
- **No way out:** no `any`, no casts. Otherwise a mistake in one place shows up in another that looks right.
- **Functions of one table can use each other in any order**, as in `function M.a() return M.b() end` above `M.b`. But
  code that runs before a definition can't use it.
- **A table that is made for a `OneOf` needs a type if nothing before it says so**, as in `self.state = { type = "idle" }`
  above the method that reads `self.state` as a `State`. This is the only place where the order of definitions matters.
- **An error is reported once**, where it is most likely repaired. What depends on a wrong value isn't reported.

## Lists with gaps

The type of a list doesn't say whether it has a gap, as when `list[1]`, `list[2]` and `list[4]` are set.

- `table.sort` ends with an error that says where the gap is. It is our own, in `lua/sandbox.lua`: that of LuaJIT hands
  `nil` to the function that compares. A function that contradicts itself, such as one with `<=`, gives some order.
- `table.concat` ends with an error, too, also where its range goes beyond the list.
- What `unpack` gives can be `nil`, so `string.char(unpack(list))` is refused.

## What is tested, and what is proven

Nothing is proven. The paper sketches why Simple-sub is right, but for a language without assignment, `nil`, tables with
an identity, or tests; and nobody has proven the combination of the rules above. The tests are in `check/tests/`:

- `attack_test`: programs written to get past the checker, and good ones that are easily refused. The errors that they
  should have are in `attacks.txt`, as a program can also be refused for a wrong reason
- `known_test`, `messages_test`, `document_test`: programs with a known outcome or message
- `random_test`, `fields_test`, `routes_test`, `instances_test`, `parameters_test`: random programs. Those that are
  accepted run, and may not use a value of the wrong kind; planted mistakes have to be found
- `moments_test`: ways to test something and use it later in the same statement, with a call in between that sets it to
  `nil`, for parameters, locals, loop variables and fields. What crashes in LuaJIT has to be refused
- `functions_test`: random function types with names, compared with the rules above
- `variants_test`: the programs of the first two with random changes
- `facts_test`: what `facts.lua` tells the compiler to JavaScript about a file
- `patterns_test`: all short formats and patterns, compared with what LuaJIT makes of them
- `library_test`: right and wrong uses of each library function, and random calls with unusual arguments. What the
  checker says of them has to hold in LuaJIT. Each argument that LuaJIT looks at or can do without has to be one for the
  checker, too
- `runner_test`: whether the other tests notice when a program uses a wrong value. When an accepted program runs, each
  `is` in it is compared with the value that is there, and any error counts that isn't known to be harmless
- `mistakes`: plants mistakes in the checker, such as a condition that always holds or a type swapped with another, and
  prints those that none of these tests notices. `mistakes all` plants every one, `unnoticed.txt` has those
  that no test notices. For 630 of them that isn't explained: a search through many random programs found none that tells
  them from the right checker, which doesn't prove that there is none. 195 more, in what types with parameters and
  the names of function types need, were only tried with the tests
- `order_test`: moving definitions changes nothing
- `alone_test`: random files that use one module have the same errors alone, together, and in another order
- `hostile_test`, `growth_test`, `deep_test`: the checker ends soon, also for programs made to prevent it

**Speed.** `lua/`, 76 files, takes about a second. Files full of errors don't take much longer: once a parameter is
found to need a type, what is handed to it isn't looked at.
