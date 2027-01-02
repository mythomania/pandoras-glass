# Changing code everywhere

`lua/annotated_lua/change.lua` changes every place of the repository that a change is about, such as a rename or a new signature. The change is a file that says what the code looks like now, under which conditions, and what it becomes:

```lua
return {
	asked = "Moving says which path is moved and which has to be free",
	modules = { file_system = "files.file_system" },
	steps = {
		{ find = "$files.$name($from, $to)", where = "refers_to($name, file_system.FileSystem.rename_without_replacing)",
			write = "$files.move_to_free({ moved_path = $from, free_path = $to })" },
	},
}
```

```
git ls-files -z | bin/pdog start=annotated_lua.run change.lua move.lua
```

Without `--write` this only shows what it would do. `--write` saves, unless the checker finds errors that weren't there before. All files are saved, or none: the next run finishes one that was stopped while saving.

- Give it all files, of every kind, as it looks for the old names in each. It can't see a file that isn't given, such as a new one that git doesn't know yet.
- It fails, and the last line says "not finished", as long as there is a new error, an old name, another use or a place to look at, even if the rest was saved. That includes an old name that is meant to stay.
- `--in <folder or file>` only changes what is there. `--no-check` leaves out the checker, for trying out a pattern, and then nothing is saved.
- All steps are matched against the code as it is before the change. A step without `write` only finds.
- It can't see a name that is put together while the program runs, such as `"changed_" .. kind`, or one in a packed or encoded file. Once a change whose new names are computed (`with`, below) is saved, a second run no longer knows the old names, so look at what the first one lists.

## Handing something down

Code that is to use something it doesn't have yet has to be handed it, and so do all functions that call it, up to where it is. `handed` names the thing, and the steps use it as if it were there:

```lua
return {
	asked = "Who reads a file is handed the file system",
	modules = { file_system = "files.file_system", abilities = "computer.platform_interface" },
	handed = { files = { type = "file_system.FileSystem", available = {
		{ write = "$sys.files", where = "is($sys, abilities.Computer)" },
	} } },
	steps = { { find = "$sys.files.read_file($path)", write = "files.read_file($path)" } },
}
```

- **Where the thing is in reach,** tried in this order: what `available` says, a local of this type, a field of this type of a local or of `self`. For a type without a name of its own, such as `Function({}, { Number })`, the name has to be the same too. `available` is for where the chain of callers begins: a program's start, a test, or a wider object that has the thing. The hole in its `write` stands for a local there, and `where` says which.
- **Who is handed it:** the outermost function around the place, then each function that calls that one, with its annotation and the comment that shows how it's called. It becomes the first parameter, or a field of the record parameter if that record is only for this function and all calls write it out. `as = "parameter"` or `as = "field"` allows only one of the two.
- `field_of = "clocks.ClockNeed"` names the type that declares the field, as each field name is declared once. The records extend it.
- `other_names = { "time_source" }` are for where the name is taken.
- **What goes:** a parameter, field or local whose last use the change replaced, and what only brought it there, through all callers. A function that used `sys` only for `sys.files` gets `files` instead of `sys`.
- What is in reach is used as it is, so a function that has `sys` goes on with `sys.files`. To narrow that, replace the field itself: `find = "$sys.files"` with a `where`, `write = "files"`, and `available` where `sys` is to end.

Where the chain can't go on, all places that depend on it stay as they are, and what is in the way is listed with their number:

- A function that is handed on as a value, or that an interface declares, as its signature isn't its own. A step can say how: `find = "each(age)"`, `write = "each(function(n) return age(clock, n) end)"`.
- A function that nobody is found to call, such as a test, and code that runs while its file is loaded. Say in `available` where it gets the thing.
- Two things that fit equally, a name that is taken, a file that `--in` leaves out.

Calls that only may be meant are listed as other uses. So is a text that has the path or the name of the function's module, as the text may start it; a name without a dot, such as `results`, isn't looked for. A `require` that closes a cycle is a new error.

## Patterns

- `$x` is one node, and the same text each time it occurs. `$$x` is any number of items, arguments or statements. `$_` and `$$_` can be anything.
- Several statements match a run of them in any block.
- A pattern of `--:` lines finds single things that annotations state, and types are patterns too: `--: is($x, Set($t))`, `{ $$before, $name = Function({ String }, $results), $$after }`. Inside a larger pattern, the `--:` lines above a body are one list: end it with `--: $$types`.
- If a table has several items that fit, each is a place.
- A name in `modules` stands for that module under whatever name a file has it. If `write` needs it, the file requires it, and a `require` that nothing uses any more goes.
- In `write`, indent the lines inside a block. What is the same in `find` and `write` keeps its layout and comments. Parentheses are added where needed.
- `same_program = true` refuses a place whose bytecode would change.
- `with = { ["$Name"] = [[value($text):gsub("^%l", ("").upper)]] }` computes a text for `write`.

## Conditions

`where` is an expression:

| Conditions | What they tell |
| --- | --- |
| `refers_to($x, results.Gap.size, ...)` | whether what declares `$x` is one of these, whatever it's called there |
| `uses($$body, results.Gap.size, ...)` | whether something in it refers to one of these |
| `is($x, results.Gap)`, `is($x, Optional(String))` | its type, also if it only extends that one |
| `wants($x, results.Side)` | whether `$x` is of that type and its place takes exactly that |
| `declared($x).path`, `.type_name`, `.name`, `.text` | where its field or type is declared |
| `type_text($x)`, `role($x)`, `in_annotation($x)`, `path()` | its type as text; `"local"`, `"field"`, `"type"`, `"global"` or `"file"`; whether it is in an annotation; the file's path |
| `kind($x) == Call`, `text($x)`, `value($x)`, `count($$x)`, `above($x)` | how it's written |

## What it prints

Each group has a count and a few examples. `--list <name>` prints all of one group, a line for each place. Steps that have no place are named.

| `--list` | Group |
| --- | --- |
| `changed` | the places that are rewritten |
| `handed` | what functions are handed, and what goes because nothing needs it |
| `open` | places left as they are, to look at: it can't decide them, such as a key of raw JSON or a value without a type, or the result would be wrong: a comment or a call would be lost, or a name would be another variable |
| `uses` | other uses of what `find` and `refers_to` name, in a form that no step has. Often the change still lacks a step for them |
| `text` | old names that are left, in code, strings, comments, docs, data and any other file, also outside of `--in`. A name is old if `find` or `where` has it and `write` doesn't, or if a place had it where `write` has another one |
| `similar` | old names as parts of other names or in other spellings, such as `on_changed_rows` and `changedRows`. They don't keep a change from being finished |
| `others` | the same word meaning something else: a field whose type shows that it isn't the one meant, or, for a replaced text, the word outside of quotes. Nor do these |
| `errors` | new errors of the checker. A step can change a declaration as well, so a finished change has none |

It also says how many of the changed files programs make: those programs have to write the new form from now on.
