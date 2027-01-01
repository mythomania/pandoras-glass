# Changing code everywhere

`lua/annotated_lua/change.lua` changes every place of the repository that a change is about. The change is a file that says what the code looks like now, under which conditions, and what it becomes:

```lua
return {
	asked = "Moving says which path is the old one and which the new one",
	modules = { file_system = "files.file_system" },
	steps = {
		{ find = "$files.$name($from, $to)", where = "refers_to($name, file_system.Files.rename_to_free)",
			write = "$files.move_to_free({ moved_path = $from, free_path = $to })" },
	},
}
```

```
git ls-files -z | bin/pdog start=annotated_lua.run change.lua move.lua
```

That shows what it would do and writes nothing. `--write` saves, unless the checker finds errors that weren't there before. All files are saved, or none: a run that is stopped while it saves is finished by the next one.

It looks for the old names in every file that it's given, whatever kind it is, so give it all of them. A file that isn't given, such as a new one that git doesn't know yet, can't be seen.

The last line says "not finished", and the program fails, as long as there is a new error, an old name, another use or a place to look at, even if what could be changed was saved. An old name that is meant to stay keeps it so: somebody has to look at it.

- `--list changed`, `handed`, `open`, `uses`, `text`, `similar`, `others` or `errors` prints all of one part, a line for each place. Without it, each group has a count and a few examples.
- `--no-check` leaves out the checker, for trying out a pattern. `--in <folder or file>` only changes what is there.

The steps are all matched against the code as it is now. A step without `write` only finds.

## Handing something down

Code that is to use something it doesn't have yet has to be handed it, and so do all functions that call it, up to where it is. `handed` names the thing, and the steps use it as if it were there:

```lua
return {
	asked = "Who asks for the time gets a clock",
	modules = { clocks = "times.clocks", abilities = "computer.platform_interface" },
	handed = { clock = { type = "clocks.Clock", available = {
		{ write = "clocks.new($sys.now_ms)", where = "is($sys, abilities.Computer)" },
	} } },
	steps = { { find = "$o.now_ms()", write = "clock.now()" } },
}
```

- **Where it's in reach:** what `available` says, in that order, then a local of this type, then a field of this type of a local or of `self`. For a type without a name of its own, such as `Function({}, { Number })`, the name has to be the same as well. `available` is for where it begins: a program's start, a test, or a wide thing that has it. Its hole stands for a local there; `where` says which.
- **Who gets it:** the outermost function around the place, as the ones inside see what it has, then each function that calls that one, with its annotation and the comment that says how it's called. It comes first among the parameters. If a function takes a record that is only for it, and all its calls write that record out, it becomes a field of that record. `as = "parameter"` or `as = "field"` allows only one of them.
- `field_of = "clocks.ClockNeed"` names the type that declares the field, as each name of a field is declared once. The records extend it.
- `other_names = { "time_source" }` are for where the name is taken.
- **What goes:** a parameter, a field or a local whose last use the change replaced, and what only brought that, through all callers. So a function that used `sys` only for the time has the clock instead of `sys`.
- What is in reach is used as it is, so a function that has `sys`, which has a field `clock`, goes on with `sys.clock`. To narrow that, replace the field itself: `find = "$sys.clock"`, `where = "refers_to(...)"`, `write = "clock"`, and `available` where `sys` is to end.

Where it can't go on, all places that depend on it stay as they are, and what is in the way is listed with their number, under what is left to look at:

- a function that is handed on as a value, or that an interface promises, as its form isn't its own. A step can say how: `find = "each(age)"`, `write = "each(function(n) return age(clock, n) end)"`
- a function that nobody is found to call, such as a test, and code that runs while its file is loaded: say in `available` where it gets the thing
- two things that fit equally, a name that is taken, a file that `--in` leaves out

Calls that only may be meant are listed as other uses, and so is a file that has the name or the path of the function's module in a text, as it may start it. A module that is named in one word only, such as `results`, isn't looked for in texts. A `require` that closes a circle is a new error, so nothing is saved.

## Patterns

- `$x` is one node, and the same text each time it stands. `$$x` is any number of items, arguments or statements. `$_` and `$$_` can be anything.
- Several statements match a run of them in any block.
- A pattern of `--:` lines finds single things that annotations state, and types are patterns too: `--: is($x, Set($t))`, `{ $$before, $name = Function({ String }, $results), $$after }`. Inside a larger pattern, the `--:` lines above a body are one list: end it with `--: $$types`.
- If a table has several items that fit, each is a place.
- A name in `modules` stands for that module under whatever name a file has it. If `write` needs it, the file requires it, and a module that nothing uses any more goes.
- In `write`, indent the lines inside a block. What is the same in `find` and `write` keeps its layout and comments. Parentheses are added where they are needed.
- `same_program = true` refuses a place whose bytecode would change.
- `with = { ["$Name"] = [[value($text):gsub("^%l", ("").upper)]] }` computes a text for `write`.

## Conditions

`where` is an expression:

| | |
| --- | --- |
| `refers_to($x, results.Gap.size, ...)` | what declares it, whatever it's called there |
| `uses($$body, results.Gap.size, ...)` | something in it refers to that |
| `is($x, results.Gap)`, `is($x, Optional(String))` | its type, also if it only extends that one |
| `wants($x, results.Side)` | its place takes exactly that type |
| `declared($x).path`, `.type_name`, `.name`, `.text` | where its field or type is declared |
| `type_text($x)`, `role($x)`, `in_annotation($x)`, `path()` | its type as text, `"local"`, `"field"`, `"type"`, `"global"` or `"file"`, where it stands |
| `kind($x) == Call`, `text($x)`, `value($x)`, `count($$x)`, `above($x)` | how it's written |

## What it prints

- **Places,** and for each step that has none, that it has none.
- **What functions are handed,** and what goes because nothing needs it any more.
- **Left as they are, to look at:** places that it can't decide, such as a key of raw JSON or a value without a type, and those where the result would be wrong: a comment or a call would be lost, or a name would be another variable.
- **Other uses** of what `find` and `refers_to` name, in a form that no step has. They are often what a change still lacks.
- **Old names that are left** after the change, in code, strings, comments, docs, data and any other file, also outside of `--in`. A name is old if `find` or `where` has it and `write` doesn't, or if a place had it where `write` has another one.
- **Parts of other names, or other spellings,** such as `on_changed_rows` and `changedRows`. They don't keep a change from being finished, and neither do the next ones, but the last line counts them.
- **The same word as something else:** a field of that name whose type shows that it isn't the one meant, or, for a text that was replaced, the word outside of quotes.
- **Generated files,** and the programs that have to write it from now on.
- **New errors.** A declaration can be changed by a step as well, so a finished change has none.

It can't see a name that is only put together while the program runs, such as `"changed_" .. kind`, or one in a packed or encoded file. After a change whose new names are computed was saved, a second run no longer knows the old ones, so look at what the first one lists.
