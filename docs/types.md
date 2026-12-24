# The type system

A design. `check/types.lua` checks by it, except for section 7, `Distinct`, and generic types that a program declares.
"Open" marks what the user hasn't decided.
Counts are over `lua/` at dd58f54 without the generated data, `sandbox.lua` and `linux.lua`: 13,156 lines, 910
functions.

**The idea.** A checked program is translated into a small, ordinary ML. ML programs that type-check don't go wrong.
A Lua construct is allowed if this document says what it becomes there; everything else is refused. Checking is:

1. find the names that weren't written (section 5),
2. translate (section 3),
3. check the result, which has all its types, with ML's rules (section 2).

A mistake in step 1 can pick a wrong name or refuse good code, but step 3 still checks what it picked.

**The promise.** A program that passes never indexes, calls or calculates with a value of the wrong kind, and never
uses a missing value as if it were there. It can still raise an error (a library function refuses its argument, an
index into memory is out of range, the stack overflows), run forever, or compute NaN. Section 9 lists what the
promise rests on that isn't proven.

## 1. Types

| Written | Meaning |
|---|---|
| `Number`, `String`, `Boolean` | as in Lua; NaN and infinity are numbers |
| `Optional(T)` | a `T` or `nil`. `T` can't be an `Optional` itself |
| `Map(K, V)` | a table from `K` to `V`. Neither can be an `Optional`: in Lua, a key with the value `nil` is no key |
| `List(T)` | another way to write `Map(Number, T)` |
| `Function({ A, B }, { R, S })` | takes exactly these arguments and gives exactly these results |
| `Song` | a declared record, a class (its instances), or a definition table (section 3) |
| `Method({ A }, { R })` | only as an entry of a declared record: called as `x:m(a)` |
| `Given(List(A))`, `Given(Map(A, B))` | only as a whole parameter or result of a `Method`: who hands it over keeps nothing of it. For all but `membrane`, see "Wrappers", it is a `List(A)` |
| `OneOf(A, B)` | one of several declared records. At least one field is a tag: a string literal in every one of them, and a different one in each: `type = "key"` |

- Each `{ ... }` in a declaration makes a new type. `local Song = glue.Song` is another name for the same one.
- A record's fields are constant keys, strings or numbers: `{ Number, Number }` has the fields `1` and `2`.
- A field whose type is a string literal takes only that literal, written in a table literal, and can't be assigned.
- Classes and definition tables are types under their own name: `Queue`, and `glue.Queue` in a file that requires
  `glue`. This includes those made inside a function. If a file has two of one name, neither can be named from outside.
- There's no type for "anything", no union besides `OneOf`, and no 64-bit integer.

**A value goes where another type is wanted** in three cases, also combined:

- a `T` where an `Optional(T)` is wanted;
- a `Song` where `Named` is wanted, if `extends(Song, Named)` was declared, directly or in steps;
- a case, or a `OneOf`, where a `OneOf` with those cases and more is wanted.

Otherwise the types must be equal. There's no conversion inside a `Map` or a `Function`: a `List(Song)` isn't a
`List(Named)`, and a function on `Named` goes where one on `Song` is wanted as `function(s) return f(s) end`.

`extends(Song, Named)` demands that `Song` has every field and method of `Named` with an equal type. It is checked
once, where it is written. Two types that extend each other are an error. A class gets the `Optional` fields of its
parents without writing them. A definition table has no fields, so it can only extend a type made of `Method`s.

## 2. The core

ML-the-calculus of Pottier and Rémy, "The Essence of ML Type Inference" (*Advanced Topics in Types and Programming
Languages*, chapter 10; "EMLTI" below): functions, application, `let`, constants and a store. Subtyping isn't needed:
the three conversions become ordinary functions. So `≤` is equality, in what EMLTI calls an equality free tree model.

| Part | In EMLTI |
|---|---|
| numbers | Example 10.1.1, Exercise 10.7.2 |
| tuples, sums, recursive functions (`fix`) | Exercises 10.7.3, 10.7.4, 10.7.6 |
| `ref`, `!`, `:=` | Definition 10.5.3, Exercise 10.7.5 |
| declared types, which may refer to themselves and each other | Definition 10.7.8, Exercise 10.7.12 |

**Its theorem:** well-typed programs don't go wrong (10.5.11, from subject reduction 10.5.8 and progress 10.5.10).

**Its assumptions, and why they hold:**

- *C-Arrow*: "in an equality free tree model [...] it is always satisfied".
- *Isolated `→` and `ref`*: isolated constructors must be incompatible with each other. "In an equality free tree
  model, any two distinct type constructors are incompatible." `ref` is invariant because everything is.
- *Definition 10.7.8*: with equality, "the requirement is trivially satisfied".
- *Declared types are closed*: "the definition must be closed", and "all algebraic data types are defined at once at the
  beginning of the program". So no field, method or entry of a type can mention a type parameter of a function around
  it, and none can be generic itself. Section 5, step 3 keeps to this.
- *Labels*: "a label ℓ cannot be shared by two distinct variant or record type definitions". So the field `name` of
  `Song` is the label `Song.name` in the core, and that of `Named` is another. Step 1 has found the type of every
  record before the translation, so it always knows which label is meant.
- *Value restriction (10.5.6)*: we generalize only function definitions, which are values.
- *Definition 10.5.5*, for each constant: (i) reducing it keeps the types, and (ii) applied to values of its types it
  can be reduced. EMLTI leaves the four exercises above to the reader; they are the standard cases. Ours are next.

**Constants we add:**

| Constant | Type | Why 10.5.5 holds |
|---|---|---|
| arithmetic, unary minus, the operations on bits | `Number × Number → Number` | defined for all doubles, NaN and infinity included |
| `<` and so on, for numbers and for strings; `..`; `#` of a string | | defined for all arguments |
| `equal` | `∀α. α × α → Boolean` | always gives a Boolean. For functions either answer is allowed |
| `truthy` | `∀α. α → Boolean` | gives `false` for the value `false`, else `true` |
| `new`, `get`, `set`, `remove`, `next`, `length` of a `Map` | `get : ∀αβ. Map α β × α → Optional β` | a `Map` is `ref` of a list of pairs, so these can be written in the core. `length` may give any border, as in Lua |
| `may_fail` | `Unit → Unit + String` | gives either |
| `texts`, `finally`, `Caretaker`, `Membrane` | see "Wrappers" in section 3 | |

**Errors.** EMLTI has no exceptions ("exceptions are not discussed"), so the core has none either. Every function gives
`Ok results` or `Failed String`. A call is `case f x of Failed s → Failed s | Ok r → ...`, and `error(s)` is
`Failed s`: like `return`, it ends the path it is on. Whatever can fail at any time in Lua, such as a call that
overflows the stack, is `may_fail` before it. So errors are plain sums, and the theorem covers them.

**A program is several files,** each a term. `File f` runs `f` unless it has run before, and what `f` has bound at its
end is bound from there on. So a program is the same as one term with each file at the place where it is first run, and
that is what the theorem is about. But each file can be checked by itself, once, with what the files it runs have bound.

## 3. The translation

### Which Lua value stands for which core value

| Core | Lua |
|---|---|
| number, string, boolean | the same |
| `None`, `Some v` | `nil`, and what stands for `v` |
| a record: a tuple with a `ref` for each field | a table; each `ref` is the place of one key in it |
| a class instance: the same, and one function for each method | the table with its metatable |
| a definition table: a tuple of its entries, without `ref`s | the table |
| a case of a `OneOf` | the record's table; the tag tells which case |
| `Map` | a table |
| a function with `n` results | a function that behaves like it for that number of arguments, ignores further ones, and returns at most `n` values. Those it doesn't return are `None` |

This only works under three conditions, and most of the rules below come from them:

1. **A Lua value never stands for two core values of one type.** So `Optional(Optional(T))` doesn't exist, `Map` holds
   no `Optional`, and tags differ.
2. **What can change in Lua is one `ref` in the core, and what isn't a `ref` can't change.** So nothing can be assigned
   through a definition table, or to a method or a tag.
3. **What is absent in the core is absent in Lua.** A field that is `None` has to read as `nil`, and a function never
   returns a value that its type doesn't mention.

The three conversions give a core value that the *same* Lua value stands for: `Some`; a tuple with some of the
`ref`s, so both share their contents; another case of a sum. At runtime nothing happens. As `Named` shares the `ref`s
of `Song`, assigning through one is seen through the other, with the same type on both sides.

### Locals

- **A local that some closure captures and that is assigned after its declaration** is a `ref` with one type. Each
  mention reads it anew, so a test says nothing about the next mention.
- **Every other local** is a `let`. An assignment starts a new variable with that name, and where branches or loops
  meet, the variable is a parameter of what follows. This is static single assignment, which Appel, "SSA is Functional
  Programming", describes as nested functions.
- A loop is a recursive function whose parameters are the locals that the loop assigns. The variables of `for` are new
  in each round.
- Where paths meet, a local that none of them assigned has the type it had before, minus the cases and the `nil` that
  every path excludes. After `x.type == "a" or x.type == "b"`, `x` is a `OneOf` of those two.
- **`is(x, T)`** is `x = x` with the result converted to `T`. At the start of a function, for a parameter, it gives the
  type of the parameter. A local that is a `ref` has one type everywhere, so there `T` has to be that type.
- `local floor = math.floor`, `local M = require("m")` and `local close = M.close`, never assigned again, are other
  names for the same constant or definition.

### Tests

A condition decides between two continuations. For a value `x`, `if x` becomes:

| Type of `x` | |
|---|---|
| `Optional(T)` | `case x of None → else \| Some v → if truthy v then ... else ...` |
| other | `if truthy x then ... else ...` |

- **If `x` is a local that is a `let`**, it is `v` in the first branch, so its type there is `T`. If `T` is a record,
  `Map`, `Function`, `Number` or `String`, then `truthy v` is always true, and nothing is known in the other branch
  that matters. If `T` is `Boolean`, a type parameter or a newtype, the other branch still has an `Optional(T)`.
- `x == nil` and `x ~= nil` are the `case` without `truthy`.
- **`x.type == "key"`**, with a local `x` that is a `let` of type `OneOf`, `type` a tag and a literal on the right, is
  `case x of`. In the first branch `x` is that record, in the other the `OneOf` of the rest, or the record if only one
  is left. `~=` swaps the two. If `x` is a record with that tag, the types decide: one of the branches never runs. With
  any other field it is an ordinary comparison, which says nothing about `x`.
- `not e` swaps the continuations. `a and b` continues with `b` only if `a` holds, `a or b` only if it doesn't.
- As a value, `a and b` gives `a` or `b`, and `a or b` too. Each of them that can arrive must fit the one result
  type. In `c and x or y`, a false `c` never arrives, so its type doesn't matter.
- **A branch that the types rule out**, like the one after `not x` for a `String`, is checked like any other. What
  leaves it doesn't count where paths meet. In a test of a local that is always `nil`, nothing is known of that local.
- **Fields and index reads aren't narrowed.** `x.f` is `!f`, and each mention is a new read. Put it in a local first:
  `local next = a.next; if next then use(next) end`.

### Statements

One row for each node that `check/syntax.lua` produces, so nothing is left to "everything else".

| Node | Lua | Core |
|---|---|---|
| `Chunk` | a file | a function without parameters, called once: at the first `require`, which has to be code that certainly runs once, at the top of a file. In a function or a branch it is refused: put `local m = require("m")` at the top and use `m` there. Its `return` is what `require` gives, or `true` if there's none |
| `Local` | `local a, b = e`, `const a = e` | `let` or a new `ref`. Without a value it is `None`. The parser already refuses assigning a `const` |
| `LocalFunction` | `local function f` | a definition, see below |
| `FunctionDecl` | `function M.f`, `function M:f`, `function f` | a definition. On a record, `function r.f` is `r.f = function`, and `function r:f` is refused |
| `Assign` | `a, b.c = e, f` | all parts of the targets and values, then the stores. A target is a local, a field or a key of a `Map`. A global is refused: write `local` |
| `CompoundAssign` | `a op= e` | `a = a op e` with the parts of `a` evaluated once, for the operators `+ - * / % & \| ~ << >> ~>> ..`. As a `Map` read is `Optional`, `m[k] += 1` is refused: `m[k] = (m[k] ?? 0) + 1` |
| `CallStatement` | `f()` | the call; its results are dropped |
| `Do` | `do ... end` | its statements; the locals end with it |
| `While` | `while c do` | a recursive function; the test as above |
| `Repeat` | `repeat ... until c` | the same; `c` sees the locals of the body |
| `If`, `Clause` | `if`, `elseif`, `else` | tests as above |
| `NumericFor` | `for i = a, b, c` | a loop with `Number`s, evaluated once. `i` is new in each round |
| `GenericFor` | `for i, x in ipairs(xs)`, `pairs(m)`, `s:gmatch(p)` | `next` until `None`; `i` and `x` aren't `Optional`. From `gmatch`, only the first capture isn't |
| | `for x in f do` | calls `f()` until its first result is `None`. LuaJIT also passes two values, which `f` ignores |
| | `for ... in a, b, c` | refused: write `pairs(m)`, or one function |
| `Return` | `return a, b` | the results; see "The number of results" |
| `Break`, `Continue` | | a call of what follows the loop, or of its next round |
| `Goto`, `Label` | `goto x`, `::x::` | refused: write `continue`, `break`, or a function with `return` |
| `Annotation` | `--: ...` | section 4 |

### Expressions

| Node | Lua | Core |
|---|---|---|
| `Nil`, `True`, `False`, `String` | | `None` and constants |
| `Number` | `1`, `0x10`, `0b1` | a constant |
| | `1LL`, `1ULL`, `1i` | refused, as there's no such type: write a plain number |
| `Name`, `Id` | `x` | the variable, `!x` for a `ref`, or a library function. A name that is nowhere declared is refused |
| `Paren` | `(e)` | the first result of `e`, or `None` if it has none |
| `Function` | `function(a, b) ... end` | a function with exactly these parameters. A callback that doesn't need one writes `_` |
| | `x -> e` | `function(x) return e end` |
| | `function(a, ...)` | only a definition, and what a wrapper takes; otherwise refused: take a list |
| `Vararg` | `...` | only at the end of a `return` or of arguments: see "Wrappers". Anything else is refused: take a list |
| `Table`, `Item` | `{ a = 1, 2, c = 3 }` | see "One syntax, two meanings". A constant key that comes twice is refused |
| | `{ [k] = v, [j] = w }` | with a computed key, no value may be without a key, and none with a constant key may come after it: LuaJIT stores constants first, so in `{ [k] = 1, a = 2 }` the 1 wins if `k` is `"a"` |
| `Index` | `x.f`, `x["f"]`, `x[1]` | likewise |
| | `x[k]` with a computed `k` | `get` of a `Map`, always an `Optional`. Refused for a record |
| `Call` | `f(a, b)` | arguments from left to right, then `may_fail`, then the call |
| `MethodCall` | `x:m(a)` | the method of the instance; for a `String`, the function in `string`; for a field or an entry `m` that is a `Function`, `x.m(x, a)` with `x` evaluated once |
| `Chain` | `x?.f`, `x?.[k]`, `f?.(a)`, `x:m?.(a)` | `case` of what stands before `?.`: with `None` the whole chain is `None`, otherwise it goes on with `v`. As a target, the statement does nothing. If a local that is a `ref` stands before `?.`, also in parentheses, it is refused: copy it to another local first |
| `Ternary` | `c ? a : b` | the test, then `a` or `b`, which fit one type |
| `Binary` | `+ - * / % ^` | both `Number`. A string isn't converted |
| | `& \| ~ << >> ~>>` | both `Number`; the result is one of 32 bits, as in `bit` |
| | `..` | each a `String` or a `Number` |
| | `==`, `~=` (also `!=`) | both of one type, after conversion |
| | `< <= > >=` | two `Number`s or two `String`s |
| | `and`, `or` (also `&&`, `\|\|`) | tests as above |
| | `??` | `case a of None → b \| Some v → v`. Unlike `or`, it keeps `false` |
| `Unary` | `not` (also `!`), `-`, `#`, `~` | a test; `Number`; the length of a `String` or a `Map(Number, T)`; `Number` |

`x?.f = g()` is why a `ref` can't stand before `?.`: if `g` sets a captured `x` to `nil`, LuaJIT tests the old `x`,
stores into the new one, and crashes. In the core, the test and the use have to be of one value. A field before `?.` is
read once, so it can stay.

### One syntax, two meanings

The type decides, and section 5 has found it before the translation.

| | Its type | Core |
|---|---|---|
| `{ ... }` | a record | the tuple of new `ref`s. A field left out is `None`, so it has to be `Optional`; a field that the type doesn't have is refused. `{ a, b }` gives the fields `1` and `2` |
| | a type with a `Method` | refused: only classes and definition tables have methods |
| | a `Map` | `new` and `set`s; no value may be `Optional` |
| | a `OneOf` | the case whose tag the literal has |
| `x.f`, `x[1]` | a record | `!f`, or `f := v` |
| | a `OneOf` | `case`, then `!f` in each. Every case has to have the field, with one type. Assigning it, and calling a method, is refused |
| | a `Map` | `get`, or `set`, or `remove` if `v` is `None` |
| | a definition table | the entry. Assigning it is refused |
| | a class | a field, as in a record. A method without a call is refused: in Lua it is a function of `x` and `a`, in the core of `a`. A dot function is refused too: write `C.f` |
| `#x` | a `String`, or a `Map(Number, T)` | |

**If nothing decides whether a table is a `Map`, it is a record**, and section 5 looks for its name. If it finds none,
that's an error, which mentions `is(x, List(T))`. These make it a `Map`: a computed key, `#`, `ipairs`, `pairs`, a
library function that takes one, a written type, and being joined with a table that is one. Of the 261 literals in
`lua/` with a first item without key, none is in a local that is only read with constant keys.

### Lists of values

A call at the end of a `return`, of arguments, of a table literal, or of the values of a `local` or assignment stands
for all its results. Everywhere else, also inside `(...)`, `??`, `and`, `or` and `? :`, it stands for the first.

**A chain that ends with a call**, such as `x?.f()`, stands for all results or for as many `None`s at the end of a
`local` or an assignment. At the end of a `return`, of arguments or of a table, LuaJIT makes it exactly one value.
`b, c = 1, x?.f()`, an assignment with as many values as targets, is refused: our LuaJIT then also stores a result of
`f` in `b`. `b, c = 1, (x?.f())` is right.

**A call of a function without results is refused where a value is expected**, also at the end of a list. Only
`return f()` is fine, if that's all it returns: it gives as many results as `f`, which is none.

Then the list is adjusted, as in Lua: missing values are `None`, so what receives them has to be an `Optional`. In
`local` and in assignments, extra values are dropped. In a call, extra arguments are refused; `h((f()))` passes one.

### The number of results

It is part of the type of a function. A `return` whose last value isn't a call has as many results as values. One that
ends with a call of `g`, after `k` other values, has `k` and those of `g`. Running off the end has none.

- **A function that is written** has the largest number among its `return`s. The others return `None` for the rest.
- **Functions that call each other in this way** get the smallest numbers that satisfy that. If nobody in a circle adds
  a value, all have the same number: the largest that comes in from outside, or 0. If somebody does, as in
  `return n, count(n - 1)`, there's no such number, which is an error at that `return`.
- **A function that is only called**, such as a parameter, has the number in its type, if a type or a function from this
  file arrives there. Otherwise it is the largest number of values that a call of it has to give: 0 as a statement, 1 in
  an expression, 2 in `local a, b = f()`. If such a call is at the end of a `return` or a table, or of the arguments of
  a function that isn't known either, nothing says how many, and it's an error: write `(f())`, or the type.

The number of parameters works the same way: as many as are written, or the largest number that a call passes.

Two function types with different numbers of results are different. A function with one more result can't go where fewer
are expected: a call at the end of a list would let the extra one through. Write `function() f() end`.

### Order

LuaJIT evaluates from left to right and stores from right to left: `a.x, a.x = 1, 2` leaves 1. But a local isn't copied
when it is mentioned. If it is captured, and a later call in the same statement assigns it, some places see the new
value: `x + f()`, `x < f()`, `x[f()]`, `{ [x] = f() }`, `x += f()` and so on, and the target in `x.n = f()`,
`x[k] = f()` and `t[k] += f()`. Others see the old: `g(x, f())`, `{ x, f() }`, `x(f())`, `x:m(f())`, `x .. f()`,
`x ..= f()`, and what `t[k] += f()` adds to: it reads from the old `t` and stores into the new one.

- **Only a local of the function itself is seen late.** One of a function around it is copied when it is mentioned.
- **A target that an earlier target uses** is copied before the values: `u[i], i = f(), 5` stores at the `i` from before
  `f()`, but `u[i] = f()` at the one from after.

Such a local is a `ref`, and the core program reads it at the moment when LuaJIT does. For the types that moment doesn't
matter, as a `ref` has one. It would matter only between a test and a use of the same mention, which only `?.` has.

### Definitions, modules and classes

**A definition** is `local function f`, `function M.f`, `function M:f`, or `local f` and one later `f = function` or
`function f` in the same block, with no other assignment to that name.

**A definition table** is `local M = {}` where every assignment to one of its keys is `M.k = v`, `function M.k` or
`function M:k`, as a statement of the same block and once for each `k`. Each `M.k` is a `let` of its own.

- **`local N = M`, `K.m = M`, `return M` from the file and `require`** give another name to it. No definition can be
  made through another name, so `N.k = v` is refused.
- **Any other use of `M`**, such as passing it, or `return M` from a function, is a value of the type `M`: the tuple of
  its entries, without `ref`s. That's one declared type for each definition table, so `api.k = v` is refused for every
  `api`, and so is passing `M` where a record with assignable fields is wanted. `{ k = M.k }` makes such a record.
- Entries that are generic, classes, or variadic library functions have no single type, so that tuple doesn't have
  them. They can be used through a name of `M`.
- In `function M:k`, `self` is of type `M`.
- Using `M` as a value counts as using all entries.

**Definitions become one recursive group.** A function is placed after the last name it uses, directly or through other
definitions. Moving it there changes nothing, since making a function has no effect and the names it uses don't change
afterwards. Using it earlier is refused:

```lua
function M.a() return M.b() end
M.a()                         -- refused: M.b is defined below
function M.b() return 1 end
```

**A class** is a definition table that starts with these two statements, one directly after the other:

```lua
local C = {}
C.__index = C
```

- Every other entry must be a function; any other name that starts with `__` is refused, also as a field.
- `setmetatable({ ... }, C)` with a new literal makes an instance. This is the only use of `setmetatable`, and counts as
  using all entries. The class itself isn't a value, only a name.
- `C` in an annotation, and `self` in `function C:m`, is an instance.
- **Fields** are the keys in those literals, those assigned as `self.k =` in methods, and those of its parents. One that
  isn't in every literal is `Optional`.
- **Each name is one thing**: a field, a method (`function C:m`), or a dot function (`function C.f`). Lua looks in `C`
  for whatever the instance doesn't have, so a missing field with the name of any entry would read as that function.
- Methods aren't generic, since a type is closed. Dot functions can be.
- `C.m` for a method is the definition, a function whose first parameter is the instance.
- Instances are made in the file of the class, and the literal has only constant names as keys. For other files, that
  file exports a function that makes one.

An instance in the core is

```
fix make. fun () → C (id, r1, ..., rn, fun a → C.m (make ()) a, ...)
```

the same `ref`s, with each method already given its instance. Only `setmetatable` on a new literal makes one, so a
plain table never passes for one, and an instance never changes its class. A parent type sees some of the methods; no
question of `self` arises, as it isn't among their arguments. The same goes for a definition table that extends a type
with `Method`s.

**There are no unfinished values.** `local t = {}` that isn't a definition table is a finished table with no fields. If
it is to be a `Song`, its fields have to be in the literal.

**Cyclic data** uses an `Optional` field that is set later, or a definition that comes later.

### Generic functions

A definition that never needs to know more about a parameter works for every type: `∀α`. Everything else has one
type. Inside, an `α` can be passed on, stored, compared with `==`, and tested. It never stands for an `Optional`. How a
user writes a type parameter in an annotation, and generic declared types, are open.

### Wrappers

**A wrapper** stands for an object: it has the same functions, and does something around each call.

| | |
|---|---|
| `caretaker(object, around)` | a value of the same type. Each call of its functions goes to `around(name, call, ...)`. What it hands out isn't wrapped, on purpose |
| `caretaker(object, around, { read = f })` | the same, but `read` goes to `f(call, self, ...)`, and not to `around` |
| `membrane(object, around)` | the same type. `around(is_inward, name, call, ...)` is asked for this object and for everything that goes through, in both directions |
| `finally(after, what, call, ...)` | what `call(...)` gives. Then, or when it raised an error, calls `after(what, why)`. The error goes on |
| `texts(...)` | a `List(String)`: what `tostring` gives, but only "table" or "function" for those |

```lua
local function revocable(object)
	local is_revoked = false
	local made = membrane(object, function(is_inward, name, call, ...)
		if is_revoked then error("'" .. name .. "' was revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end
```

`revocable` works for every object, also of types that are declared later or in other files, and returns what it got: a
`File` for a `File`. After revoking, the files that a folder has given are dead, too, and so is what the folder got from
the caller. With `caretaker` it would only be the folder. `is_inward` is `false` when the object calls something of the
caller's.

**`...`** stands for any number of values of which nothing is known. The function is generic in how many there are and in
their types. So `...` can only be handed on whole: at the end of a `return`, to `call`, `texts` or `finally`, or to a
definition that takes `...`. The same goes for what `call` gives. As there is no other way to come by a result,
`return call(...)` can't be forgotten, and no argument can be left out or added. `call` isn't a value, as it is another
function each time.

**The table of a caretaker** has functions for single names, in which the types are known. `call` takes only `self` as
the instance: a method of one class can't run on another's instance, and through a `File` nobody sees which class it is.
A membrane has no table, since `around` is asked for objects of many types. A caretaker that wraps by hand what it hands
out is half a membrane, where one function is easily forgotten, or what goes back in. So `caretaker`, `membrane` and
generic functions that use them are refused in that table. That stops the accident, not every way of doing it.

**What happens to each part of an object:**

| | From outside | In its methods, through `self` |
|---|---|---|
| a method, an entry of a definition table, a field that is a function | `around`, or what the table has for it | the same |
| reading any other field | `around("text", call)` | reads the object, without `around` |
| assigning a field | `around("text =", call, value)` | assigns to the object, without `around` |
| a tag | the same | the same |

**In a method, `self` is the wrapper.** So the calls that an object makes on itself go through `around`, through all
layers: one that logs sees them all, and one that forbids `write` also stops a `read` that calls `self:write()`.

- That is what Lieberman argues for ("Using Prototypical Objects to Implement Shared Behavior in Object Oriented
  Systems", 1986) under the name of delegation. His example is a stream that logs what another prints: if `print` calls
  `self` for each character, and `self` is the original, the characters aren't logged. JavaScript's proxies do it by
  default: a method that is called on a proxy has the proxy as `this`. Spring's proxies for Java don't. Its manual warns
  of that, and describes ways around it. Miller's thesis on membranes ("Robust Composition", 2006) and Van Cutsem and
  Miller's papers on proxies say nothing about calls of an object's own that I found.
- His warning holds here, too: a wrapper that lets one call in at a time makes an object that calls itself wait for
  itself forever. Without threads, that is an `around` that raises an error, or puts the call off, while another call is
  running. It has to count how deep it is, and let the inner ones through.
- Returned to the caller, `self` is the wrapper they have: `w:me() == w`. Stored by anything, it stays wrapped.
- `M.count()`, `C.method(x)`, a local function, and a variable that a closure keeps name one certain thing, and don't
  pass a wrapper. `self:count()` and `self.count()` do.
- An object that compares `self` would get another answer. That is refused: section 6, rule 4.

**A membrane, for what goes through:**

- *One wrapper for each object*, so it can be compared and be a key.
- *Back is the original.* A file that goes back in is the folder's own, so `folder:remove(file)` finds it.
- *A function that is handed over* is asked for as `"a function"`, and what it is called with goes through as well.
- *Data is shared*: strings, and lists and records of data. A list of numbers that was handed out before revoking can
  still be read, and changed.
- *Lists and `Map`s of objects are copied*, as nothing can stand for one: `#`, `ipairs` and `pairs` look at the table
  itself. A copy loses changes, unless nobody else has the list. `Given` says that, and it is checked:
  - A result: each `return` has to return a table that is written there, or a local that starts as one, and is only
    filled, read, given to `ipairs`, `pairs`, `next`, `table.insert`, `remove`, `sort` or `concat`, and returned. If a
    class does something else with it, its `extends` is an error.
  - A parameter: who calls it writes the list there, as in `folder:take({ a, b })`.
  - A class or definition table that is wrapped itself needs nothing written: which results are given is found out.

In a caretaker nothing of this happens, except that `self` and the object itself come out as the wrapper. If a method
hands `self` to a function of the caller, that is a second face of the same wrapper. It asks the same `around` for calls,
but reads fields without asking, and isn't equal to the first. What the caller hands in stays what it is, so
`folder:remove(logged(file, lines))` finds nothing: the folder knows the file, and not this wrapper.

**What can be wrapped:** `caretaker` takes a declared type, class or definition table with a function that is always
there. For `membrane`, everything that goes through also has to be a function, plain data, such an object, or a `Given`
list or `Map` of such objects. "Everything" means its fields, and what its functions take and give, all the way down. At
runtime nothing knows types, so the library tells an object from data by whether it has a class or a function in it. The
rule only lets types through for which that is right. A class with a field `files = List(File)` can be handed on as a
type that shows only its functions, by `extends`.

**In the core**, a type parameter `P` can stand for any number of types. It can only be the last in a list of
parameters, results, arguments or variables. That is an ordinary type parameter if a list `{ A, B }` is read as the pair
`A × (B × Unit)`: `P` stands for the tail.

```
finally : ∀α P R. (α × Optional(String) → ()) × α × (P → R) × P → R
texts   : ∀P. P → List(String)

Γ ⊢ o : T        T is an object
Γ ⊢ h : ∀P R. String × (P → R) × P → R        h is a definition
for each k in s, T's function k being A → B:
    a method:  Γ ⊢ s.k : ∀S like T. ((S × A → B) × S × A) → B
    another:   Γ ⊢ s.k : ((A → B) × A) → B
──────────────────────────────────────────────────────────────
Γ ⊢ Caretaker o h s : T

Γ ⊢ o : T        T goes through a membrane
Γ ⊢ h : ∀P R. Boolean × String × (P → R) × P → R        h is a definition
──────────────────────────────────────────────────────────────
Γ ⊢ Membrane o h : T
```

- `S like T` is the type of `self` in the table: unknown, but with the parts of `T`. An `S` can be made a `T`, as with
  `extends`; nothing can be made an `S`. It is in scope only in that function, like a type parameter.
- A type parameter can be wrapped if it is marked so. Where such a definition is used, what the parameter stands for has
  to meet the condition. Nobody writes the mark.

Why that is sound, as a sketch. Both can be written in the core as it is, if objects are translated so that they can be
made again around another `self`:

1. An object has one more, hidden part: `again : Layer → T`. A `Layer` has one entry `(A → B) → (A → B)` for each
   function of each declared type. The types of a program are finitely many, so this is an ordinary record. An instance
   is `fix make. λlayer. C (same refs, m = λa. layer.m (λa. body_m (make layer, a)) a)`. Wrapping twice composes two
   layers.
2. `h` gives a layer, because it is generic in `P` and `R`.
3. What goes through is converted by functions `T → T` that follow the structure of the type, one for each direction:
   nothing for data, `h` around a function, a new record for an object, a new `Map` for a list of objects.
4. From outside, fields are read and assigned by functions, which can fail.
5. Instead of a type parameter, there is a copy of the definition for each type it is used for. A group of definitions
   uses itself only with its own type parameters, so there are finitely many.

`Given` isn't needed for that, only so that a copy isn't noticed. The core checks that the mark is there. Whether the
function deserves it is checked in the translation, like `extends`.

### Newtypes (open)

`--: Px = Distinct(Number)`. In the file that declares it, `Px` is `Number`. Everywhere else it is a type of its own
without operations, treated like a type parameter. The type inside can't be an `Optional`.

This is sound because replacing `Px` with `Number` in a program that passes gives one that passes too. The rules demand
that types are equal, or that one is a certain type, and replacing keeps both. They demand that a type is *not*
something in one place: `Optional` and `Map` can't contain an `Optional`, and neither is `Px`.

### The library

Every function that `lua/sandbox.lua` provides. Declared ones are constants, each with the obligation of Definition
10.5.5. `α`, `K` and `V` are never `Optional`. Any of them may raise an error for a value it doesn't accept, or for
lack of memory.

| | Parameters → results |
|---|---|
| `_VERSION` | a `String` |
| `assert` | `Optional(α)` → `α`, or `Optional(α)`, `Optional(String)` → `α`, `Optional(String)`: it returns its arguments |
| `error` | `String`, `Optional(Number)`. Ends the path; where a value is wanted, as in `x or error("no x")`, it fits any type |
| `tostring`, `type` | `Optional(α)` → `String`. `type(x) == "string"` says nothing about `x`. They tell no argument from `nil`, see below |
| `tonumber` | `String`, `Optional(Number)` → `Optional(Number)` |
| `next` | `Map(K, V)`, `Optional(K)` → `Optional(K)`, `Optional(V)` |
| `require` | only as `require("name")`, with a literal |
| `ipairs`, `pairs`, `string.gmatch` | only in `for` |
| `setmetatable` | only for classes |
| `bit.band`, `bor`, `bxor` | one `Number` or more → `Number` |
| `bit.arshift`, `lshift`, `rol`, `ror`, `rshift` | `Number`, `Number` → `Number` |
| `bit.bnot`, `bswap`, `tobit` | `Number` → `Number` |
| `bit.tohex` | `Number`, or `Number`, `Number` → `String` |
| `math.huge`, `pi` | `Number`s |
| `math.abs`, `acos`, `asin`, `atan`, `ceil`, `cos`, `cosh`, `deg`, `exp`, `floor`, `log10`, `rad`, `sin`, `sinh`, `sqrt`, `tan`, `tanh` | `Number` → `Number` |
| `math.log` | `Number`, or `Number`, `Number` → `Number` |
| `math.atan2`, `fmod`, `ldexp`, `pow` | `Number`, `Number` → `Number` |
| `math.frexp`, `modf` | `Number` → `Number`, `Number` |
| `math.max`, `min` | one `Number` or more → `Number` |
| `string.byte` | `String`, `Optional(Number)` → `Optional(Number)`. With a third argument, `Optional(Number)` for each target |
| `string.char` | any number of `Number`s → `String` |
| `string.find` | `String`, `String`, `Optional(Number)`, `Optional(Boolean)` → `Optional(Number)` for the first two targets, `Optional(String)` for each further one. Checks the pattern |
| `string.match` | `String`, `String`, `Optional(Number)` → `Optional(String)` for each target. Checks the pattern |
| `string.gsub` | `String`, `String`, a replacement, `Optional(Number)` → `String`, `Number`. The replacement is a `String`, a `Map(String, String)`, or a function that takes a `String`, then any number of `Optional(String)`, and gives a `String` or an `Optional(String)`. Checks the pattern |
| `string.format` | `String`, any number of `Optional(α)`, each with its own `α` → `String` |
| `string.len` | `String` → `Number` |
| `string.lower`, `reverse`, `upper` | `String` → `String` |
| `string.rep` | `String`, `Number`, `Optional(String)` → `String` |
| `string.sub` | `String`, `Number`, `Optional(Number)` → `String` |
| `table.concat` | `List(String)` or `List(Number)`, `Optional(String)`, `Optional(Number)`, `Optional(Number)` → `String` |
| `table.insert` | `List(α)`, `α`, or `List(α)`, `Number`, `α` → nothing |
| `table.move` | `List(α)`, three `Number`s, `Optional(List(α))` → `List(α)` |
| `table.remove` | `List(α)`, `Optional(Number)` → `Optional(α)` |
| `table.sort` | `List(α)`, `Function({ α, α }, { Boolean })` → nothing. Without the function, `α` is `Number` or `String`. Replaced |

**One type for each number of arguments.** `math.log(x)` and `math.log(x, nil)` differ in LuaJIT, and so does
`bit.tohex`. The number of arguments that are passed picks the type, and one that is passed can't be missing. `assert`
also has two types, for one result and for two, so `f(assert(x))` passes one argument. Its message may be missing.

`tostring`, `type` and `string.format` accept `nil`, but not fewer arguments. A function may return fewer values than
its type says, when the rest are `None`. So a call as their last argument, whose result there is an `Optional`, needs
parentheses: `tostring((f()))`.

**Any number of arguments** (`math.max`, `string.char`) means a list in the core, built at the call. **"For each
target"** means that the function gives as many results as something is waiting for: the names in `local` or `for`, the
targets of an assignment, or one inside an expression. At the end of a `return`, of arguments or of a table literal
nothing says how many, while LuaJIT returns all, so there it needs parentheses. Neither kind can be used as a value.

**Refused:**

| | Instead |
|---|---|
| `pcall`, `xpcall` | `attempt(f)`, with an `f` that gives one `α`: `Optional(α)`, `Optional(String)`. An error without a text gets one. What the text is, is unspecified, so nothing may depend on it |
| `select`, `unpack` | a list. To hand on arguments that a function knows nothing about, `...`: see "Wrappers" |
| `rawget`, `rawset`, `rawequal` | `m[k]`, `m[k] = v`, `==`: no table has a metatable that would make a difference |
| `getmetatable`, `setmetatable({}, { __mode = "k" })` | `weak_map()`, a `Map` that can lose entries at any time; otherwise nothing |
| a function that wraps any object by going through its keys | `caretaker`, `membrane`, `finally` and `texts`: see "Wrappers" |
| `table.foreach`, `foreachi` | `for` |
| `table.getn`, `maxn` | `#` |
| `coroutine.create`, `isyieldable`, `resume`, `running`, `status`, `wrap`, `yield` | callbacks. The type of what `yield` gives depends on who resumes, which no function type says |

`attempt`, `weak_map` and those for wrappers aren't in the sandbox yet: only the tests have them, in
`check/tests/library.lua` and `check/tests/wrap.lua`.

`load`, `setfenv`, `string.dump`, `debug`, `os` and `io` aren't in the sandbox at all.

**Replaced**, because the function as it is has no true type:

| | How | Cost, measured |
|---|---|---|
| `table.sort` | sorts a copy, raises an error if the list has a gap, writes back | 50.5 ms instead of 48.0 |
| `match`, `find`, `gmatch`, `gsub` | raise an error for a pattern that captures a position, which is a number | 182 ms instead of 177 for 5 million calls |

`sort` gets a copy because the comparison function could otherwise change the list. With a list that has no gaps,
LuaJIT's `sort` never passes `nil`: in `lib_table.c`, `auxsort` stops with an error before leaving its range.

A pattern captures a position where `()` stands outside of a set, and isn't part of `%(` or `%b()`. So the check has to
read the pattern: skip `%b` with two characters, `%` with one, and `[...]`. In 3 million random patterns, tried on 10
texts each, it missed none of the 478,608 matches that gave a number. `find` with `true` as fourth argument has no
pattern to check.

## 4. Annotations

| Annotation | |
|---|---|
| `is(x, T)` | `x` is a `T` from here on: one of the three conversions, or nothing. See "Locals" |
| `Song = { name = String }`, `Event = OneOf(A, B)` | declares a type, for all annotations of the file, also those before it. Once for each name, which no variable has there |
| `extends(A, B)` | |
| `is_function(f, args, results)` | an ordinary shorthand for `is(f, Function(args, results))` |
| `inline_for_typechecking()` | calls of this function in annotations are replaced by its body |

**What is called in an annotation has to be the name of a type constructor or of a shorthand.** It can't be a parameter,
nor the result of a call, as in `id(x)(x)`. And a shorthand can't call itself, directly or in a circle. So every call is
written in the text, each one unfolds to calls of shorthands further down, and unfolding ends. An error inside is
reported at the line that uses it.

**What has to be written:** a type for each record that is neither a class nor a definition table; a parameter that may
be missing, unless a call in the file passes such a value; what section 5 finds several names or none for; everything a
C function's header can't say (section 7).

## 5. Finding the names

### The rule

For a record whose name isn't written, look at the names of the values that flow in, and at the names of the places
it goes to. Those are the names **said** about it.

> Take the least said name that fits. If none fits, take the only name in scope that fits. Otherwise it's an error:
> write it.

- **Fits:** what flows in is that type or converts to it, the places it goes to are that type or it converts to them,
  and it has all fields, methods and entries used, here and at the places it goes to. If a table literal flows in, the
  type also has every key of the literal, no required field that the literal lacks, no `Method`, and the same tags.
- **A place that takes a `OneOf`** says that name, and to a table literal also the names of its cases. Tags differ, so
  at most one case fits a literal.
- **Beside a table literal:** if other values flow to the same place, their names are said about the literal too: that
  of `x` in `x or {}`, `x ?? {}` and `c ? x : {}`.
- **If nothing is said** (no name, no use, no key of a literal), it's an error, even if there is only one type in scope.
  Every type would fit. For `local v = {}` that says nothing, and the error would come up somewhere else.
- **If only one name is said and doesn't fit**, it's taken all the same, so that the error says what doesn't fit.
- **In scope:** all types of the file, and of the modules that it requires itself, in code or in annotations. Where in
  the file doesn't matter.

There's never more than one least said name. One that flows in and fits is above all others that flow in, so there is
at most one. Likewise at most one from the places it goes to. The first is below the second. A literal has no name
that flows in; if a case and its `OneOf` are both said, the case is below. Two names beside a literal can both fit with
neither below the other, which is an error.

A literal with a tag gets the one case that fits, not the `OneOf`. After `local e = { type = "a", n = 1 }`, a branch for
another case never runs, but it is checked, and `e.s` in it is an error. `is(e, Event)` helps.

The rule is ours. It affects which programs pass, not whether a program that passes is safe.

### The algorithm

1. **Files** in the order of `require`; a circle is an error. All steps are done for one file before the next begins.
   What is found out about a file depends on its text and on what it requires, never on who requires it. Collect the
   `extends` of the file and of everything it requires, directly or not. Calls in other files have no influence.
2. **Unfold** the shorthands. Give each parameter, result, joined variable, `ref`, field of a class, entry of a
   definition table, and key and value of a `Map` an unknown.
3. **Each group of definitions**, those it uses first: unify all it says, by itself. An unknown becomes a type parameter
   if it is free, no operation waits for it, and it doesn't occur in anything that exists outside of the group: a
   parameter, local or `ref` of a function around it, an entry like `M.cache = {}`, a class field, a method, or any
   entry of a definition table that the group uses as a value. That is the side condition of EMLTI's rule dm-Gen, and of
   closed types.
4. **The rest of the file**, repeating:
   1. *Shapes.* Unify everything known, treating all records as one type and leaving out `Optional`. A type that would
      contain itself is an error.
   2. *What waits for what.* Three things can be undecided: whether a table is a `Map`, which record it is, and how many
      results a function has.
      - An unknown record waits for each unknown that flows into it, for the unknown it is read from as a field, and for
        the owner of a field it goes to. A literal also waits for what flows to the same places.
      - The other way around, an unknown about which nothing is said but where it goes waits for that place, and that
        place not for it. An example is what `fail("no file")` gives after `function fail(m) return nil, m end`.
      - Whether a table is a `Map` is decided first. If nothing makes it one, it is a record, and which one is decided
        in a later round.
      - A table that may still be a `Map` also waits for all that the tables it is unified with wait for.
      - A number of results waits for the function called at the end of each `return`: which one it is, and its number.
        What receives those results waits for the number.
      - A class field waits for every unknown that a field of that name is assigned on.
      - An operation that stands for several constants (`..`, `<`, `#`, `x.f`, `x:m()`) waits for its operand.
   3. *Decide.* Take the groups that wait for each other and for nothing else undecided. In each, decide by the rule
      those records that a known name flows into; if there are none, all records of the group; if it has no records, the
      numbers of results, as in section 3. Do this for all these groups at once, from what was known before. Records
      that flow to each other in a circle are one unknown. The number of results of something that is only called, such
      as a parameter, comes last, when no other group is left.
   4. Operations that waited for something decided now add what they say.

   Whatever is looked at to find out what waits for what keeps who has looked. When it changes, only those look again.
5. **What is still open** is an error if the file gives it to importers, since two of them could fill it in differently.
   Otherwise nothing ever uses it, and any type will do. If only `..`, `<` or `#` uses it, it is a `String`. What a file
   gives to importers doesn't change any more after this, not even if it had an error: each importer unifies with a copy
   of its own.
6. **Translate and check.** The translation also finds `Optional`: a joined variable, parameter, result, `ref` or class
   field is one if something that may be missing flows in. It starts without any and is repeated until none is added.
   This is the least solution, so it's unique. Code that never runs adds none. How it is repeated is described below.

A few things follow from what is written:

- `nil` by itself says nothing about its type, and what is read from something that is always `nil` is `nil`.
- A function literal in a place with a written type has the number of results that this type says.
- Methods and entries with the same key in a parent, by `extends`, have the parent's type.
- `function M:f()` in a definition table isn't generic, as a class's methods aren't.
- Without its type, a function can be less than what was written: it may have fewer results, and a parameter that is a
  function has as many as its calls use. An entry of a definition table may become generic, and then it is no part of
  the table's value.
- Types that two other files export aren't changed by meeting in a third. If they differ, that's an error there.
- That another file passes `nil` is never found, by step 1. Such a parameter has to be written.

**Repeating the translation.** What isn't written about a file is learned by going through it in passes: the results of
its functions, its class fields, captured locals, what a loop carries. Each pass uses what is known so far and can only
add to it. When a pass adds nothing, a last one makes the terms and the errors. If a parameter or a result turns out to
be an `Optional` in the type of a function, what was learned may contain that type as it was. So all of it is forgotten
and learned again. That can happen once for each parameter and each result.

A definition doesn't have to be gone through again if it would say the same. That is decided as follows:

- **All that can change between two passes is read through one module,** `check/learned.lua`, and nowhere else. It is:
  what is known, the parts of the types of the file's classes and definition tables, what is bound around the
  definition, and what step 5 answers. The translation doesn't hold these values. It has to ask for them, and asking
  records the question with its answer. What a definition binds itself, and where its terms go, starts empty for each
  definition. The rest, such as the syntax and other files, doesn't change.
- **What a definition says is recorded too:** that something is learned, or that something may be missing.
- So going through a definition is a function of the recorded answers. If all questions have the same answers as in an
  earlier run, it would ask them again in the same order and say the same. Then that is said, without going through it.
- **The same answer** means the same for whoever reads it. Two function types with equal parts aren't the same if their
  parameters or results are different places, as finding out that one may be missing changes only one of them.
- The passes stay as they are, in the same order. So it also stays the same what comes first, which messages name.

**Checking again.** Whoever asks for errors, an editor or the command line, asks the same module, `check/typecheck.lua`.
It keeps what it found for each file, and uses it if a new check would find the same. What is found for a file depends
on:

- its text, which files its `require`s mean, and which of them come later in a circle. The second changes when a file is
  added, removed or renamed;
- what is done with it: it is run, or it is required;
- which of its `require`s aren't possible in this program, because the file would run there for the first time, or is
  running. That is decided for the whole program, from what each file says about its calls. So such a file is checked
  twice, before that is known and then again, and both results are kept;
- what it reads of the files it requires.

For the last, a file that is done is **sealed** (`check/seal.lua`). What it gives to others is plain data: types,
definitions, what they are generic in and whether such a parameter is wrapped or compared, which lists are `Given`, and
what rule 4 of section 6 needs, also from the files that it requires itself. All else, such as its code or why a type is what it is, is behind a gate. Only
messages need that. Whoever reads it is noted as having looked inside. When a file was checked again, the data of the
two versions is compared, whatever is in it. If it is the same, a file that uses it stays as it is, unless it has looked
inside. So nothing can be read that is neither compared nor noted. If something is behind the gate by mistake, a file is
checked again without need, but the result is right.

A type is only equal to itself. So before a file is checked again, all that it requires is made to refer to what is
there now, also those files that could have stayed as they were.

Errors in the syntax or the names of a file are found before all this. No types are looked for in that file or in those
that require it.

**It ends.** Unfolding does, see section 4. Unification with an occurs check ends. Each round of step 4 decides at least
one thing, or marks it as an error: there are finitely many undecided things, so some group of them waits for nothing
outside of it. No step adds unknowns: declared types are finite, generic functions are copied once for each
mention, and a number of results that would grow forever is an error before anything is made of it. In step 6, what is
known only grows. If no type fits all that one place gets, it has none from then on, instead of the last one.

But ending isn't enough. With `local function pair(x) return function() return x, x end end`, the type of
`pair(pair(pair(x)))` doubles with each call. So a type that is found has at most 10,000 constructors and is at most 200
deep, written types are at most 400 deep, and shorthands call each other at most 80 deep. Beyond that it's an error.

**The order doesn't matter.** A most general unifier is unique, each round decides from the same state, and "in scope"
doesn't depend on lines. The numbers of results are a least solution, which is unique too. So moving declarations or
functions around gives the same result, as long as definitions still come before their use.

**The cost.** Type inference for ML is DEXPTIME-complete (EMLTI, 10.6.11), because of generic functions in generic
functions. The same remark cites linear time when sizes and nesting are bounded. That is about unification alone. Two
steps go beyond it:

- Step 4 looks again only at what a change concerns. But "the only name in scope" looks at every type in scope.
- Step 6 starts again whenever a parameter or a result turns out to be an `Optional`. Then each definition of the file
  is asked whether something has changed for it, even if nothing has. So a file with `n` functions, of which `k` hand a
  `nil` on to the next, takes time for `n × k` questions, at about 5 µs each: 0.2 s for a chain of 250, 4.7 s for one of
  1,000.

Both are limited by the size of one file or of what it requires itself. The time for a program grows with its size.
`check/tests/growth_test.lua` fails if a program takes clearly more than its size, or an edit more than a few files. It
counts instructions, not time, so a busy machine changes nothing. Measured on a Ryzen 9 9900X, with everything from
parsing to the check of the core, by `check/tests/hostile_test.lua times`:

| | Size | ms | Twice the size |
|---|---|---|---|
| field reads in one expression | 300 | 14 | over the limit |
| a chain of functions, each calling the next | 400 | 34 | 115 |
| the same with a `nil` that goes through all of them | 60 | 31 | 51 |
| functions that all call each other: four times the text | 40 | 53 | 245 |
| a circle of functions | 400 | 87 | 197 |
| types with the same fields, and a function for each | 400 | 88 | 295 |
| fields of one class | 150 | 29 | 51 |

Whole programs, in seconds, while other work ran on the machine:

| | Files | KB | Lines | From scratch | After an edit |
|---|---|---|---|---|---|
| `lua/` without `bind/`, which has errors, so the core isn't asked | 55 | 850 | 17,000 | 1.2 | 0.06 to 0.5 |
| a generated program without errors, `check/tests/growth_test.lua times` | 55 | 991 | 39,000 | 3.0 to 3.6 | 0.03 to 0.24 |

An edit takes longest if it changes what a file exports that all others require. A file with errors is checked again more
often, as its messages say something about the files it requires. If nothing has changed, asking again takes 2 ms.

Shorthands can grow much faster than their text. If `P1(x)` mentions `x` twice and each `Pn(x)` is `Pn-1(Pn-1(x))`, then
`P5` has 65,536 leaves and `P6` 4.3 billion. So one use may unfold to at most 10,000 calls, and is an error beyond that.
The number is a guess that no sensible shorthand comes near.

**What the tests show.** `check/tests/removal_test.lua` leaves out types of random programs that pass. The type that is
found is the one that was there, or one that says less, or an error asks for it. `rule_test.lua` computes the rule a
second time, the slow and plain way, and compares. `order_test.lua` moves declarations of types and functions, and
checks a file with and without what requires it. `hostile_test.lua` has the programs that are made to take forever.
`edit_test.lua` makes random edits, also of the files of `lua/`, and compares what is kept with a check from scratch.

### `extends`

A new `extends` in an imported file can make a name ambiguous, which is an error. It can also make another name the
least fitting one, which isn't reported. The program is checked in full either way.

## 6. Rules that don't follow from the core

Four are left. None can break the promise.

1. **The rule for names** in section 5. Without it, every parameter that takes a record needs an annotation. The user
   asked for names to be found from everything in scope. "If nothing decides, it's a record" is part of it.
2. **The numbers of a function that is only called** (section 3): as many results as its calls use, as many parameters
   as they pass. Like a name, that is something unwritten which has to be found. Without it, every parameter that is a
   function needs an annotation.
3. **Every case has to be handled.** An `if` with a tag test in a condition and without `else` is refused if some case
   gets past all its conditions, and a body after a tag test can reach its end. The core would allow doing nothing for
   that case. A chain that tests each tag needs no `else`. If the bodies always end in `return`, `break`, `continue` or
   `error`, what follows the `if` is the `else`, so `if x.type ~= "a" then return end` is fine.
4. **An object that is known by its `self` can't be wrapped.** In a wrapped object `self` is the wrapper, and whoever
   knew the object before knows the object itself. The two are never equal:

   ```lua
   function Child:close() return self.owner:remove(self) end      -- hands on the wrapper
   function Root:remove(node) return node == self.one end         -- `self.one` is the object
   ```

   This is refused where a `Child` is wrapped, by itself or as part of a membrane, if both are true:

   - some method of the class or definition table uses `self` for anything but its fields, its methods and `return self`.
     Whoever gets `self` back from a method had that object already;
   - values of a type that a `Child` can be are compared by `==`, or are keys of a `Map` that is read or written by key.
     In a generic function, that counts for the types it is used for.

   It is found by types, not by following values. So it isn't silent for any object, but it may refuse one that never
   gets there. What helps is to compare something that both have, such as a number or a name. If a `Child` is wrapped as a
   `File`, all that extends `File` counts. The class, the wrapper and the comparison can be in three files, so this is
   reported by the first file that requires all three, at the latest by the one that is run.

   Why it can't be made to work instead: `self.owner` is the owner itself, so nobody is asked when `self` goes there. If
   that read gave a stand-in that puts the object back in place of `self`, the owner would be known in two forms, and the
   same question would come up for it. If `self` were the object when it is handed on, whoever gets it could go around
   the wrapper. `==` could be made true by an `__eq` that both share, though not for keys. But then anybody could make a
   wrapper that passes for the object in a test like `file == self.trusted`.

Two more things are chosen rather than forced. `#`, `<`, `..`, `.` and `[]` stand for several constants, picked by the
type of the operand: Lua has one spelling for them, so the translation has to pick. And unfolding has a limit.

What is refused only because nobody uses it, though the core could express it: `goto`, and a `for` over several values.

Gone since the first version: unfinished values, fields that keep their tested type, results that depend on each
other, `Text`, `Anything`, `Integer`, a separate list type, metamethods, loops over any iterator with its own rules, and
errors for pointless tests.

## 7. C

`ffi` exists in one directory, called `bind/` here. There's no way to switch checking off elsewhere, and no trusted
file: `system/files.lua`, `sockets.lua`, `harfbuzz.lua` and the others are checked like any code. They get single
functions, not `ffi.C` or a library.

**Memory** is an object that knows its size: `Bytes`, `Pixels`, `Floats`, and arrays of a C struct. `get` and `set`
raise an error out of range, so they meet Definition 10.5.5. The check has to be `not (i >= 0 and i < size)`, because
NaN passes `i < 0 or i >= size`; for a range, `not (from >= 0 and n >= 0 and from + n <= size)`. Fractions are cut off,
which stays in range. There is no pointer arithmetic: functions take memory, an offset and a length.

A part of a memory is another object with its own size. It shares the state of the whole, so after the whole is closed,
using the part raises an error too.

**Handles** (a file descriptor, a font, a mapping) are types of their own, without fields. Closing one empties it, and
using it later raises an error.

**What C holds is freed when a count reaches zero**, never by a finalizer directly. A handle counts as one, and so does
everything that C keeps it for: a font counts for its face, a blob for its memory. Closing a handle, or its finalizer,
takes one off; what reaches zero is freed, and then takes one off what it kept. This is needed because LuaJIT runs the
finalizers of things that die together in the reverse of the order they were made in, whatever refers to what. With
counts, the child was freed before the parent in 200 of 200 runs, whichever was made first. A finalizer refers to the
count, not to the handle, or the handle would never die.

**64-bit results** become a `Number` in the wrapper, and raise an error above 2^53. LuaJIT gives them as `cdata`, which
`string.rep` refuses and a table doesn't find as a key.

**Structs** are copied into records and back.

**Callbacks** never reach checked code. The wrapper collects what C reports and returns it as a list, because an error
can't be raised through C, and LuaJIT can't compile such calls. HarfBuzz's outlines and paint operations already work
like this in our code.

### Generated and checked

Declarations and wrappers are generated from the headers of what we ship: musl 1.2.6, zlib 1.3.1, HarfBuzz 15.2.0, for
x86_64 and aarch64. When loading, the size of every struct is compared with what the C compiler said.

Once per function, a description says what the header can't:

| | Example |
|---|---|
| which length belongs to which memory, and its unit | `read(fd, buf, n)` |
| memory of a fixed size | `sigemptyset(set)` |
| what counts as failure, and where the reason is | `-1` and `errno`; `MAP_FAILED` |
| whether a pointer may be NULL, in and out | `realpath(p, NULL)` |
| who frees the result, and with what | `opendir` and `closedir` |
| what C keeps after the call, and until when | `hb_blob_create` keeps `data` |
| callbacks, and what is collected | `hb_draw_funcs_set_move_to_func` |
| the types behind `...` | `fcntl`, `open` |

**A pointer without a description is an error of the generator.**

### What composer has

`checker-poly` at 3889641. "Yes" means that its descriptions can say it.

| | |
|---|---|
| declarations from headers, for each platform, with sizes checked when loading | yes, with libclang |
| constants and enums | yes |
| memory that knows its size | yes: `lib/packed.lua`, 603 lines, every access checked. It finds its state in a side table on each access; I haven't measured it on pixels |
| length of a memory in bytes, also when C changes it | yes (`buffers`) |
| length in elements; memory of a fixed size | no |
| results through parameters | yes (`out`), but a struct is handed out raw |
| failure | a negative or nonzero status, with the library's own function for the reason. Not `errno`, NULL or `MAP_FAILED` |
| NULL | only a returned string becomes `nil` |
| ownership | only for a value that is turned into a string and released at once (`results`) |
| what C keeps, callbacks, variadic functions | no |
| undescribed pointers | passed through raw, without an error |
| handing out single functions | no: `state(binding)` has the whole library as `C` |
| zlib's streams | yes (`transforms`): `inflate` with its state |

How far its three descriptions go, by a rough count from the declarations. Handles and strings going in count as
undescribed, as it says nothing about them:

| | Functions | With pointers | All described | Some | None |
|---|---|---|---|---|---|
| zlib | 87 | 32 | 4 | 3 | 25 |
| libuv | 319 | 284 | 8 | 5 | 271 |
| libclang | 367 | 79 | 4 | 4 | 71 |

**We use 126 functions**: 40 of the C library, 6 of zlib, 80 of HarfBuzz. Eight have no pointer. 73 take a handle, 61
memory, a struct or a place for a result, 17 a string, 20 a callback; 24 return a pointer; 2 are variadic. Composer
describes zlib, not the other two, so it covers 6 of the 126, and of the kinds above it can say strings, memory by
bytes, and results of simple types.

**What its generator needs and we don't have:** nix with the network, a pinned nixpkgs (this repository has no
`flake.lock`), libclang and a C compiler for a 20-line helper, the sources of HarfBuzz pinned like zlib's, and musl's
headers in the version we ship; it takes whichever nixpkgs has. The generated files need none of this.

### What stays on trust

| | Lines |
|---|---|
| LuaJIT, musl, zlib, HarfBuzz | |
| that nobody shortens a mapped file while we read it: reading past its new end kills the process, and no check of ours sees it. Reading the file instead of mapping it avoids this | |
| code that runs: composer has 503 (`binding`, `declare`, `platform`), 170 for streams, and 603 for memory, which does more than we need. Handles with counts, `errno`, NULL, collected callbacks and structs are missing | about 950, estimated |
| descriptions of 126 functions, each a claim about C | about 250, estimated |
| the generator (`bind.lua`, `headers.lua`). A mistake shows up only partly, through the sizes | 1,164 today, more after |
| the replaced library functions of section 3 | about 50, estimated |
| `sendmsg`, `recvmsg`: structs that point to memory that points to memory. Written by hand, or a description that nests | about 60, estimated |

Our nine files with `ffi.` have 1,583 lines: 256 are C declarations, which get generated, and 249 others use `ffi` or a
C function, which get rewritten to call wrappers. Roughly 1,300 lines become checked code. The trusted code doesn't get
much shorter, but it stops growing with each new use, and can be reviewed function by function.

## 8. Performance

Measured with `bin/luajit` on a Ryzen 9 9900X, small loops, median of 5 or 7 runs, in ms.

| | Slow | Fast | |
|---|---|---|---|
| 64-bit integers in a table, against numbers | 213.5 | 4.4 | there's no such type |
| numbers and strings mixed in a list, against one kind | 43.0 | 7.2 | there's no such type. Part of this is that the loop does different work for each |
| objects of 2 layouts at one place, against 1 | 46.0 | 15.5 | allowed: that's a `OneOf` or an `extends` |
| list with regular gaps, against none | 35.6 | 7.2 | linter |
| four fields added one by one, against a literal | 128.8 | 56.0 | mostly refused, since fields belong in the literal |
| closure made in a loop, against before it | 65.2 | 1.0 | linter |
| blending pixels, with bounds checks and without | 89.1 | 77.5 | the price of safe memory |
| setting pixels, with bounds checks and without | 23.4 | 10.2 | a wrapped `fill(memory, from, n, value)` checks once |

Calls through a wrapper that only hands on, in ns for each call:

| | Not wrapped | `caretaker` | `membrane` |
|---|---|---|---|
| a method of one object | 0.6 | 0.8 | 0.9 |
| the same, which calls a method of its own | 0.6 | 1.2 | 1.3 |
| 100 objects in turn | 5 | 59 | 55 |
| with `finally` in it | | 150 | |

Making a wrapper takes about 3 µs.

`xs[i] or 0` and `assert(xs[i])` cost nothing against a plain `xs[i]` (7.1, 7.2 and 7.1).

## 9. What is proven, and what isn't

**From the source:** the core, with the assumptions shown in section 2.

**Not proven:**

1. **The translation does what Lua does.** To prove it, one would show that each step of LuaJIT matches steps of the
   core, with the table in section 3 relating the values. I checked the unusual cases by running them, no more. If a
   row is wrong, the checker proves something about a different program. Both reviews found their mistakes here, not in
   the core, so expect more. `check/tests/run_test.lua` tests this: it runs random programs in LuaJIT and in a small
   interpreter for the core.
2. **EMLTI's exercises**, and our table of constants. The arguments are one line each.
3. **The declarations of the library**, each a claim about LuaJIT.
4. **What is on trust for C**, above. There, a mistake can corrupt memory.
5. **That section 5 ends, and doesn't depend on the order.** The arguments there are sketches, and tests look for
   programs that contradict them. A mistake would refuse or accept different programs, but step 6 would still check
   them. The same goes for what isn't gone through again. The last pass goes through everything, and fails if it learns
   something.
6. **Wrappers.** That their rules are sound is only a sketch, in section 3. At runtime the library does by looking at
   values what the rules do by types. The interpreter of the core has that written a second time, by types, and
   `check/tests/wrapped_test.lua` runs random programs with wrapped instances through both.
7. Nothing is machine-checked.

Finalizers only exist in `bind/`, and must not run checked code.

### The programs of the first review

All were run again; those listed as crashing do. Whether the rules refuse a program was worked out by hand, here and
below.

| Program | |
|---|---|
| 01 closure, then reassigned | refused: `s` is a `ref`, so `s:upper()` is on an `Optional` |
| 02, 02b, 02c fields set later | refused: `{}` isn't a `Song` without `name` |
| 03 alias | refused at `c.song = s`, for the same reason |
| 04 `xs[1] and "yes"` | `has` isn't generic: the `false` of `xs[1]` could arrive, so its type must be `String`. `has({ false })` is refused |
| 04b `Anything` | refused: no such type |
| 04c `why` after `if not v` | refused: `why` is an `Optional(String)`, whatever `v` is |
| 05, 05b `__eq`, `__newindex` | refused: names with `__` |
| 06 `__mode` on a class | refused: likewise |
| 07 literal as a class | refused: only `setmetatable` makes one |
| 07b without `__index` | refused: not a class |
| 07c second `setmetatable` | refused: not a new literal |
| 08, 08b `sort` | raise an error: "invalid order function", "this list has a gap" |
| 08c, 08d | don't crash |
| 09, 09b varargs | refused |
| 10 `a.b.c.d` | refused: `a.b.c` is an `Optional`, tested or not |
| 11 `m.a:upper()` | refused: likewise |
| 12 `a.x.y` in a loop | refused: likewise |
| 13 `id` reassigned | refused: `id` is a `ref`, so not generic. It takes a `Number` |
| 14 `__tostring` | refused |
| 15 `t = {}` | refused: `t` is a `ref` of a `Song` |
| 16 errors of `pcall` | `pcall` is refused; the cases that gave no string need `error()` or a table, refused too |
| 17, 18 | raise errors or don't crash; `select` is refused |
| 19 `Queue:size()` | refused: the class isn't an instance. The callback has one parameter too many |
| 20 good code | passes: `v` waits for `u`, which is a `Gun`, so `v` is a `Named` |
| `W(W)` | refused: a shorthand can't call its parameter |
| `model_step4`: a list in itself | refused: the type would contain itself |

### The programs of the second review

Those named by a number crash when run, except `12` and `13`.

| Program | |
|---|---|
| `01`, `01c`, `mod/` a function of a definition table replaced through a parameter | refused: `M` is of type `M`, not a record with assignable fields |
| `01b` the same with an `Optional` field set to `nil` | refused: likewise |
| `01d` `local N = M; N.id = ...` | refused: no definitions through another name |
| `02` dot function `limit`, field `limit` | refused: one name for two things |
| `14` dot function `title`, field `title` | refused: likewise, also when only a parent declares the field |
| `03` `C.__index = C` at the end | refused: not directly after `local C = {}`, so not a class |
| `04` `pad(assert(x, "no match"))` | refused: the second result of `assert` is an `Optional(String)`, `width` an `Optional(Number)` |
| `05` `is(s, Named)` on a captured local | refused: it is a `ref` of a `Song` |
| `06`, `07`, `10` too generic | refused: the unknown belongs to a class, a module or a function around it, so it has one type |
| `08` a function in a literal for a `Method` | refused: only classes and definition tables have methods |
| `09` `kind` is a literal in one case, a `String` in the other | refused: a `OneOf` needs a tag, and `kind` isn't one |
| `11` `return line:match(...)` | refused: needs parentheses, which cut off the second capture |
| `12` `return n, count(n - 1)` | refused: no number of results |
| `13` `{ "a", "b" }` | a record only if a type with the fields `1` and `2` is found, else an error. After `is(xs, List(String))`, `xs[1]:upper()` is refused |
| `W(W)` with `id(x)(x)` | refused: the result of a call is called |
| `c/nan_read.lua` | raises an error with the check of section 7 |
| `c/`, finalizers | the parent is freed last, in both orders |

Two more of the same kind, found while correcting: `x?.f = g()` where `g` clears a captured `x` (refused, section 3),
and a callback of `gsub` with more parameters than the pattern has captures (all but the first are `Optional`).


## 10. Real files

The same nine files as before, by hand again, so expect mistakes in both directions. The first number is the first
version, the last this one; in the middle is the second, where it differs from this one. "Reads" are index reads (and a
few library results) that need handling. "Locals" are fields that have to go into a local before the test. "Small" are
other edits on one line. "Rewrites" change structure.

| File | Lines | Types | Annotations | Reads | Locals | Small | Rewrites |
|---|---|---|---|---|---|---|---|
| `draw/region.lua` | 56 | 1 → 1 | 1 → 1 | 8 → 8 | 0 | 0 | 0 → 0 |
| `window/wire.lua` | 36 | 0 → 0 | 0 → 0 | 4 → 4 | 0 | 0 | 0 → 0 |
| `text/glyphs.lua` | 92 | 2 → 2 → 1 | 3 → 2 | 0 → 0 | 1 | 0 | 3 → 3 |
| `window/buffers.lua` | 105 | 1 → 1 | 2 → 2 | 1 → 1 | 0 | 2 | 3 → 3 |
| `draw/list.lua` | 186 | 8 → 8 | 2 → 6 | 15 → 15 | 0 | 0 | 4 → 4 |
| `draw/raster.lua` | 305 | 4 → 4 | 7 → 6 | 7 → 7 | 1 | 0 | 3 → 2 |
| `system/descriptors.lua` | 152 | 2 → 2 → 1 | 7 → 2 | 0 → 0 | 0 | 0 | 2 → 8 |
| `input/dbus.lua` | 397 | 14 → 14 | 5 → 4 | 4 → 5 | 1 | 4 | 9 → 9 |
| `unicode/bidi.lua` | 568 | 2 → 2 | 24 → 4 | 29+ → 29+ | 2 | 0 | 1 → 2 |
| **Total** | 1,897 | 34 → 34 → 32 | 51 → 27 | 68+ → 69+ | 5 | 6 | 25 → 31 |

As before, 7 `require` lines in annotations come on top, and `bidi.lua` is the roughest.

- Annotations fall because nothing has to say whether a table is a list or a map (19 in `bidi.lua` alone). `list.lua`
  gains four parameters that may be missing.
- `glyphs.lua` and `descriptors.lua` return a definition table from a function, which no longer needs a declared type.
- The other corrections of the third version change nothing in these files. They have no function whose number of
  results can't be found, no `match` or `find` at the end of a `return`, and no class with a dot function named like a
  field. All four of their classes set `__index` directly after `local C = {}`.
- `descriptors.lua` was trusted before; now all functions that use C are rewritten to call wrappers.
- `bidi.lua` reads its 23 class numbers from a `Map`, where each may be missing, and has a function with varargs.

Over all of `lua/`:

| | |
|---|---|
| index reads used where a missing value isn't accepted | 392, and up to 207 more through a local |
| fields or index reads tested and then read again | 135: 90 in statements, 45 within one expression |
| locals that are `ref`s: captured and assigned | 36, against 550 assigned ones that aren't |
| definition tables | 64, of which 12 leave the function they are made in |
| classes that set `__index` directly after `local C = {}` | all 26 |
| classes with a field named like an entry | none found |
| calls of a parameter or a field, or of a method on a value, at the end of a `return` or of arguments | 49 and 34. Those of an unannotated parameter need parentheses or a type; I haven't counted how many that is |
| `match` or `gsub` at the end of arguments | 2, may need parentheses. None at the end of a `return` or a table |
| `goto`, `do ... end`, and syntax that Lua 5.1 doesn't have | none |
| uses of `coroutine`, `rawget` and the like | none; `getmetatable` 2 |
| functions used before what they need is defined | none found |
| tables filled by `t.f = v` before any other use, which need a literal | 14 |
| tables given a field after another use | 7 |
| classes made on something other than a literal | none of 29 |
| metatables that aren't classes | 3: `LANGSET` and `MATRIX` in `fontconfig.lua`, a weak map in `fonts.lua` |
| functions with varargs | 4 |
| `pcall` | 11 |
| `error` with a table | 12, all in `xkb.lua` |
| patterns with `()` | 7 lines |
| files that return a function | 23 |

These come from a script over the syntax tree that compares names and paths as text, so they are approximate too.

**What the checker says.** Over 55 files of `lua/`, all but those of `bind/`, it reports 604 errors, without section 7:

| | |
|---|---|
| a value that may be missing is used | 198 |
| a record without a declared type | 160 |
| a value of the wrong kind, or two kinds in one place | 75 |
| nothing says what something is, for importers (20) or at all (46) | 66 |
| a refused function or construct | 50 |
| no such field, often of a C pointer, which is a `Number` until section 7 is built | 38 |
| another number of parameters or arguments | 9 |
| the rest | 8 |

Before one mistake gave one error (section 11), there were 1,209. Now an error names the other places where it shows.
Errors behind a record without a type still only show once it has one. So I corrected copies of three of the nine files
until they passed:

| File | Types | Annotations | Reads |
|---|---|---|---|
| `draw/region.lua` | 1, as estimated | 0 instead of 1 | 8, as estimated, in 6 `assert`s |
| `window/wire.lua` | 0, as estimated | 2 instead of 0: `s .. "\0"` and `s:byte(1)` don't say that `s` is a `String` | 4, as estimated |
| `draw/raster.lua` | 5 instead of 4 | 1 instead of 6 | 16 instead of 7: each pixel read from `px` is one |

So the estimate holds for types, is too high for annotations, and too low for reads where memory is a list. For C memory
that changes with section 7. The other six files are still only estimated.

## 11. Errors

**An error is data:** its place, its message, and other places with what to say at each (`check/source_file.lua` says
how exactly). The parser, `names.lua` and the type checker all give errors of this form, and none of them knows who
asks or how it's shown. The text below is one way to print that; an editor will be another.

**The first line** is `file:line:column: error: message`. It's often the only line that is seen, so it says everything
important. It names the actual things and never a category: "'shout' takes a Named, but 'gun' is a Gun", not "mismatched
types". A missing value is `nil`, as in Lua.

**Below it** is the code with the place marked, and other places only where they explain why:

- For an argument, a missing one or one too many, the line of the function with its parameters, and the parameter
  marked. A library function has no line, so its parameters are written out:
  `string.rep(String, Number, Optional(String))`.
- If a type is written, the line where it is. If nobody wrote it, the line it was found from, with the reason. That is
  the real one: the solver keeps for each type, each number of parameters and each parameter that may be `nil` what
  decided it.
- For a value that may be `nil`, where the `nil` comes from: through locals, calls and what functions return, up to four
  places. A test that doesn't count is shown too, with why it doesn't.
- For a table without a declared type, the declaration it would need, as far as it is known.

No message suggests an `extends`.

**One mistake gives one error,** at the first place where it shows. The others are named there: "also in lines 14, 15
and 2 more". One mistake is what one edit repairs, so this is decided by what would be edited:

| | |
|---|---|
| one possibly missing value, used several times | by where its `nil` comes from. Uses of the parameter `width` in `line` are one error if a call leaves it out, even if they are in functions that `width` is handed to |
| a field that instances don't have at first, so that it may be `nil` | one for all methods. It is missing in one literal |
| `xs[i]` and `xs[i + 1]`, or a field of a record read again and again | one for each list and each field in a function, as the function decides whether it may be missing |
| arguments of one call that don't fit | one, at the first. If two are only swapped, the second isn't mentioned; otherwise it's marked with its type |
| functions with different numbers of parameters in the same place | one, comparing with the function that takes the most, as the others can take one more that they don't use |
| a table without a declared type | one for each set of fields, as one declaration is enough |
| a literal that has or lacks several fields | one |
| a local or field with the wrong type, used several times in a function | one for each function |

A value with an error gets no type, and what depends on it isn't reported. So correcting one error can show another.

## 12. Examples

`check/tests/document_test.lua` checks that these pass, and that the errors are printed exactly like this.

### Passes

```lua
--: Song = { name = String, seconds = Number }

local function longest(songs)
	local best
	for _, song in ipairs(songs) do
		if not best or song.seconds > best.seconds then best = song end
	end
	return best
end
```

Only `Song` has `seconds`. `best` isn't captured, so the test counts. The result is an `Optional(Song)`.

```lua
--: KeyEvent = { type = "key", key = String }
--: ScrollEvent = { type = "scroll", dy = Number }
--: Event = OneOf(KeyEvent, ScrollEvent)

local function describe(event)
	--: is(event, Event)
	if event.type == "key" then return event.key else return "scrolled " .. event.dy end
end
```

```lua
--: Song = { name = String, seconds = Number }

local Queue = {}
Queue.__index = Queue

function Queue:push(item)
	--: is(item, Song)
	self.items[#self.items + 1] = item
end

local function new() return setmetatable({ items = {} }, Queue) end

local queue = new()
queue:push({ name = "Intro", seconds = 61 })
```

```lua
--: File = { read = Method({ Number }, { String }), write = Method({ String }, {}) }
--: Folder = { open = Method({ String }, { File }), all = Method({}, { Given(List(File)) }) }

local function logged(object, lines)
	--: is(lines, List(String))
	return caretaker(object, function(name, call, ...)
		lines[#lines + 1] = name .. "(" .. table.concat(texts(...), ", ") .. ")"
		return call(...)
	end)
end

local function only_read(file)
	--: is(file, File)
	return caretaker(file, function(name, call, ...)
		return error("'" .. name .. "' isn't allowed")
	end, {
		read = function(call, self, count) return call(self, math.min(count, 100)) end,
	})
end

local function read_all(folder, lines)
	--: is(folder, Folder)
	local texts_read = {}
	for index, file in ipairs(logged(folder, lines):all()) do
		texts_read[index] = only_read(file):read(1000)
	end
	return texts_read
end
```

### Refused

```lua
--: Song = { name = String, volume = Number }

local function fade(song, seconds)
	--: is(seconds, Number)
	song.volume = song.volume - 1 / seconds
end

local function play(song, seconds)
	--: is(song, Song)
	--: is(seconds, Number)
	song.volume = 1
	fade(seconds, song)
end
```
```
play.lua:12:7: error: 'fade' takes a Song first, but 'seconds' is a Number
  3 | local function fade(song, seconds)
    |                     ^^^^ a Song, because of line 5
  5 |     song.volume = song.volume - 1 / seconds
    |                   ^^^^^^^^^^^ only Song has a 'volume'
    :
 12 |     fade(seconds, song)
    |          ^^^^^^^ a Number
```

Nobody wrote what `song` is, so line 5 is shown. That `song` is no `Number` either is the same mistake.

```lua
local function first(names)
	--: is(names, List(String))
	return names[1]:upper()
end
```
```
index.lua:3:9: error: 'names[1]' may be nil
  3 |     return names[1]:upper()
    |            ^^^^^^^^
```

```lua
local function line(text, width)
	return text:rep(width)
end

return line("-", 80) .. line("-")
```
```
repeat.lua:2:18: error: 'string.rep' takes a Number second, but 'width' may be nil
    | string.rep(String, Number, Optional(String))
    |                    ^^^^^^
  2 |     return text:rep(width)
    |                     ^^^^^
    :
  5 | return line("-", 80) .. line("-")
    |                         ^^^^^^^^^ 'width' isn't passed here
```

The call that makes `width` possibly missing is the reason, and the first line names the use, as either may be wrong.

```lua
local M = {}

function M.close(fd) --: is(fd, Number)
	return fd + 1
end

local function patch(api) --: is(api, M)
	api.close = function(_) end
end

return M
```
```
files.lua:8:2: error: 'close' of M can't be assigned
  3 | function M.close(fd) --: is(fd, Number)
    |          ^^^^^^^ defined here
    :
  8 |     api.close = function(_) end
    |     ^^^^^^^^^
```

```lua
local function pair(line)
	--: is(line, String)
	return line:match("(%a+)=(%a+)")
end
```
```
pair.lua:3:9: error: 'string.match' gives as many results as there are captures, and nothing here says how many are wanted
  3 |     return line:match("(%a+)=(%a+)")
    |            ^^^^^^^^^^^^^^^^^^^^^^^^^ put it in parentheses for one
```

```lua
--: Buffer = { width = Number }
--: Pool = { front = Optional(Buffer) }

local function draw(buffer) return buffer.width end

local function show(pool)
	--: is(pool, Pool)
	if pool.front then
		draw(pool.front)
	end
end
```
```
draw.lua:4:36: error: 'buffer' may be nil
  2 | --: Pool = { front = Optional(Buffer) }
    |              ^^^^^^^^^^^^^^^^^^^^^^^^
  4 | local function draw(buffer) return buffer.width end
    |                                    ^^^^^^
    :
  9 |         draw(pool.front)
    |              ^^^^^^^^^^ passed as 'buffer', may be nil: a test only counts for a local
```

```lua
local function start(names, later)
	--: is(names, List(String))
	--: is(later, Function({ Function({}, { String }) }, {}))
	local name = names[1]
	if name then
		later(function() return name:upper() end)
		name = names[2]
	end
end
```
```
names.lua:6:27: error: 'name' may be nil when this function runs
  4 |     local name = names[1]
    |                  ^^^^^^^^ nil if nothing is there
  6 |         later(function() return name:upper() end)
    |                                 ^^^^
  7 |         name = names[2]
    |         ^^^^^^^^^^^^^^^ the function may run before or after this
```

```lua
--: Song = { name = String }

local function play(song) --: is(song, Song)
	return "now playing " .. song.name
end

local song = {}
song.name = "Intro"
return play(song)
```
```
song.lua:9:13: error: 'play' takes a Song, but 'song' isn't one
  3 | local function play(song) --: is(song, Song)
    |                     ^^^^ a Song
    :
  7 | local song = {}
    |       ^^^^ a table that gets its entries one by one is a type of its own
  9 | return play(song)
    |             ^^^^
```

`song` is a definition table here, with an entry `name`. A finished `Song` is `local song = { name = "Intro" }`.

```lua
local function load(path)
	--: is(path, String)
	if path == "" then
		return nil, "there is no path"
	end
	return "text of " .. path
end

local text, why = load("a.txt")
if not text then
	error("cannot load: " .. why)
end
```
```
load.lua:11:27: error: 'why' may be nil
  6 |     return "text of " .. path
    |     ^^^^^^^^^^^^^^^^^^^^^^^^^ no second value is returned here
    :
  9 | local text, why = load("a.txt")
    |                   ^^^^^^^^^^^^^ nil because of line 6
 11 |     error("cannot load: " .. why)
    |                              ^^^
```

```lua
--: Song = { name = String }
--: Gun = { name = String, range = Number }
--: Named = { name = String }
--: extends(Song, Named)
--: extends(Gun, Named)

local M = {}

function M.title(x)
	return x.name
end

return M
```
```
title.lua:9:18: error: 'x' could be a Gun, a Named or a Song
  9 | function M.title(x)
    |                  ^ write which, as in --: is(x, Song)
 10 |     return x.name
    |            ^^^^^^ each of them has a 'name'
```

```lua
--: KeyEvent = { type = "key", key = String }
--: ScrollEvent = { type = "scroll", dy = Number }
--: Event = OneOf(KeyEvent, ScrollEvent)

local function press(event, keys)
	--: is(event, Event)
	if event.type == "key" then
		keys[#keys + 1] = event.key
	end
end
```
```
input.lua:7:2: error: not every case is handled: 'event' can also be a ScrollEvent here
  7 |     if event.type == "key" then
    |     ^^ add an 'elseif' for that, or an 'else'
```

```lua
--: File = { read = Method({}, { String }), close = Method({}, {}) }

local Folder = {}
Folder.__index = Folder

function Folder:remove(file) --: is(file, File)
	for index, one in ipairs(self.files) do
		if one == file then
			table.remove(self.files, index)
		end
	end
end

local Disk = {} --: extends(Disk, File)
Disk.__index = Disk

function Disk:read()
	return self.text
end

function Disk:close()
	self.folder:remove(self)
end

local M = {}

function M.new()
	local files = {} --: is(files, List(File))
	return setmetatable({ files = files }, Folder)
end

function M.add(folder, text)
	local file = setmetatable({ folder = folder, text = text }, Disk) --: is(file, File)
	folder.files[#folder.files + 1] = file
	return file
end

function M.revocable(file)
	--: is(file, File)
	local is_revoked = false
	local made = caretaker(file, function(name, call, ...)
		if is_revoked then error("revoked") end
		return call(...)
	end)
	return made, function() is_revoked = true end
end

return M
```
```
closing.lua:41:25: error: 'self' of a wrapped Disk is the wrapper, so 'one == file' takes it for another object, and a File can be a Disk
  8 |         if one == file then
    |            ^^^^^^^^^^^ compared here
    :
 22 |     self.folder:remove(self)
    |                        ^^^^ 'self' is handed on here
    :
 41 |     local made = caretaker(file, function(name, call, ...)
    |                            ^^^^ compare something that both have, such as a number or a name
```

`Folder:remove` would look for the wrapper and find nothing, and the file would stay in the folder.

At runtime:

```lua
descriptors.close(fd)
descriptors.close(fd)
```
```
this descriptor is already closed
```

## 13. Open

- `xs[i]` may be missing (working assumption).
- Whether several related names that fit are an error, as here.
- `OneOf`, `Map`, `Method`, `Given`, `Distinct` and `attempt` as names, and generic types declared by users.
- Whether to allow the syntax that Lua 5.1 doesn't have. All of it except `1LL` and `1i` has a translation, but nothing
  uses it.
- Where `attempt`, `weak_map`, `caretaker`, `membrane`, `finally` and `texts` go. `lua/` can't use them before that.
- Whether to say, on request, where `M.twice` calls `M.count` by that name, so that a wrapper of `M` doesn't see it.
- `Integer` apart from `Number`. It isn't needed for the promise, and brings a second type for every arithmetic
  operation.
- What the 23 files that return a function do about types that others need to name. The simplest is returning a table:
  `{ new = function(...) ... end }`, with the types declared on it.
