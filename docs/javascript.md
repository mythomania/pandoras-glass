# The UI's own code in the page

How the Lua of the UI becomes JavaScript, what of it runs in a browser, and what then crosses the network. It replaces "in the
program's own place, not in the browser" in `web.md`, section 5. How the page looks and what HTML it consists of stays there.

**[T]** tried, **[R]** read in the source named, **[C]** concluded, **[M]** from memory. *Not built* means nobody has tried it.

**The compiler is built** (`check/javascript/`; `page/build` runs it). Sections 1 to 3 and 6 describe it. What they say of a *prototype*, the counts in
section 2 and all of sections 4 and 5 come from the one before it, on commit f747ee2, which is thrown away.

## The short version

- **The checker knows enough** to turn our Lua into plain JavaScript: objects, arrays, `Map`, `Set`, classes, modules. Eleven modules of `lua/ui`, among them
  `list`, `choice`, `menu` and `select`, go through without a place that is refused, once `type_ahead` uses `unicode/texts` and `bar` says what one field holds. [T]
- **TypeScript checks the output** with the options of `@tsconfig/strictest`. It has no error. [T]
- **Both sides do the same.** 190,000 lines of what random steps on lists, selects, menus, arrangements and texts come to are the same in LuaJIT, Node,
  Chromium and Firefox. So are 7,280 random functions made of what the languages see differently, in LuaJIT and Node. [T]
- **What isn't the same in both is refused,** with a message and what to write instead. Nothing is imitated. What Lua has and
  JavaScript hasn't is 6 functions, 70 lines with their comments.
- **The code of the UI runs in the page. The things stay on the computer.** Only reading, being told, and changing cross the line.
- **What a page is handed is a thing with functions, and it can call all of them.** Leaving a button out protects nothing any more.

## 1. What comes out

One file of Lua gives one file of JavaScript, a source map, and the same whether it is compiled alone or with others. For that, it is compiled as soon as it
is checked, before those that require it: they add to what the checker knows of its classes. So a field that its own file only ever sets to nil needs its type
written down there. From `ui/type_ahead.lua` [T]:

```lua
function Ahead:find(source, text, active)
	--: is(source, elements.Source)
	--: is(text, String)
	--: is(active, Optional(String))
	local before = self:going() and self.typed or ""
	local letters = texts.fold(text)
	local typed, count = before .. letters, source.count()
	self.typed, self.at = typed, self.now_ms()
	local again = before ~= "" and texts.repeats(typed, letters)
	if again then typed = letters end
	local at = active and source.index_of(active) or 0
	-- With more letters the active item may still be the one.
	if before ~= "" and not again then at = at - 1 end
	for i = 1, count do
		local key = source.key_at((at + i - 1) % count + 1)
		if key and texts.starts(texts.fold(source.name(key)), typed) then return key end
	end
	return nil
end
```

```js
	/**
	 * @param {elements.Source} source
	 * @param {string} text
	 * @param {string} [active]
	 * @returns {string | undefined}
	 */
	find(source, text, active) {
		const before = this.going() ? this.typed : "";
		const letters = texts.fold(text);
		let typed = before + letters;
		const count = source.count();
		this.typed = typed;
		this.at = this.now_ms();
		const again = before !== "" && texts.repeats(typed, letters);
		if (again) typed = letters;
		let at = active !== undefined ? source.index_of(active)[0] : 0;
		// With more letters the active item may still be the one.
		if (before !== "" && !again) at--;
		for (let i = 1; i <= count; i++) {
			const key = source.key_at(mod(at + i - 1, count) + 1);
			if (key !== undefined && texts.starts(texts.fold(source.name(key)), typed)) return key;
		}
		return undefined;
	}
```

| Lua | JavaScript | |
|---|---|---|
| module table | `export`; `require` is `import * as` | [T] |
| `C.__index = C`, `setmetatable({…}, C)` | `class`. The one function that makes it is the constructor. A local function that takes `self` is a `#private` method | [T] |
| any other metatable | refused. Our UI has none | [T] |
| record | object, same field names | [T] |
| `List(T)` | array; `list[i + 1]` is `list[i]`, a loop that only reads at `i` counts from 0 | [T] |
| `Map(K, V)` | `Map`, so keys can be tables. `Set(K)`, whose values are only ever `true`, is a `Set` | [T] |
| `Optional(T)` | `T \| undefined`, `name?:` in objects | [T] |
| `OneOf` with a tag | union of `@typedef`s, which TypeScript narrows by the tag | [T] |
| several results | array, taken apart where it is received | [T] |
| `a and b or c`, `a or b`, `x and x.f` | `?:`, `??` or `\|\|` by type, `?.` | [T] |
| `ipairs`, `pairs` | `for … of` | [T] |
| `attempt(f)`, `error(x, 0)` | `attempt` with `try`, `throw` | [T] |
| `pcall`, varargs, coroutines, `goto`, own iterators | refused. Not one is in our four directories | [T] |
| comments | kept; before a function they join its JSDoc | [T] |
| `--: is(…)` | `@param`, `@returns`, `@type`, `@template` where TypeScript can't tell itself | [T] |

**What can't do without help** is in `page/lua.js`: `attempt`, `fail` (`throw` isn't an expression), `mod` and `compare` (see below), `by` (makes of "is a before b" what
`sort` wants) and `take_out` (`splice` counts from the end for -1). A module imports only what it uses. What is in `page/` by the same name replaces a Lua file.

**Names stay as they are in the Lua,** so there are `is_active` and `key_at` in the JavaScript. `names.field` and `names.bind` are the only places that know that.

## 2. Where the languages differ

How often: `lua/ui`, `lua/things`, `lua/example`, `examples`. [T] Conditions: 2,314 in all.

| | how often | what happens |
|---|---|---|
| 0 is false in JavaScript | 124, 9, 11, 19 conditions | `!== undefined`, as the type says that it's a number or nil |
| "" is false | 233, 34, 12, 28 | the same |
| type of a condition not known | 3, 0, 27, 33 | refused: write down the type. Most here are code that is never reached |
| `a or b` where `a` can be false *and* a text or number | 13 in the files that got through | compared with both `undefined` and `false`; what is more than a name gets a local first |
| index from 1 | 176, 43, 17, 25, not counting numbers written in place | shifted when it is compiled. A `source.key_at(i)` stays from 1: it's a function, and both sides mean the same |
| `#list` | 102, 35, 9, 7 | `.length`. The checker already refuses gaps |
| adding what may be nil to a list | 1 found in `list` | Lua adds nothing, `push` would add `undefined`. So `if (item !== undefined)` |
| `map[k] = nil` | 15, 10, 2, 0 with the lists | `delete`; if it only may be nil, `if … set else delete` |
| reading beyond the end | | `undefined` on both sides |
| order of `pairs` | 26, 4, 3, 0 | Lua has none, `Map` has that of adding. Code that depends on it is already wrong in Lua; the tests run LuaJIT with a random order |
| `==` | 485, 36, 18, 42 | `===`. Tables by identity in both. NaN too |
| `%` | 5, 0, 4, 2 | sign of the right side in Lua, of the left in JavaScript: `mod`. Left as `%` where both are known not to be negative |
| `/`, `^` | 53+2, 1, 4, 17 | the same: both only have doubles |
| `bit` | none | refused until somebody needs it. The results are signed 32 bits on both sides [M] |
| number into text | 7, 1, 3, 1 with `..` | the same only for whole numbers (Lua rounds to 14 digits). Provably whole ones: `${n}`; others refused: write `("%d"):format(n)` |
| `table.sort` | 3, 2, 0, 1 | ours is stable, as is JavaScript's. `a.x < b.x` becomes `a.x - b.x` |
| `return f(x)` | 136, 7, 13, 21 | an ordinary call. A function that calls itself that way becomes a loop. Several that call each other in a circle would run out of stack, so they are refused; through fields and parameters that isn't seen |
| patterns | 19, 7, 1, 1 calls, some for plain text | written as text in the call: a regular expression with the same classes, ASCII only. With `find` for whether it's there, `match`, `gmatch` and `gsub` with a text. `%b`, `%f`, back references, `()` and patterns that are computed: refused |
| `string.format` | 2, 3, 0, 3 | a template. `%d`, `%s`, `%02d`; others refused |
| changing a map while going through it | not counted | adding is undefined in Lua, and `Map` goes on to the new entry. The types can't see it. The shuffled test may |
| `a, b = b, a` | 82, 8, 2, 2 several at once | separate statements if nothing depends on the order, else values first |

### Text

Lua counts bytes, JavaScript units of 16 bits. A position in a text is a different number on each side, and no type sees that. So:

- **In the page, a text is a JavaScript string.** Byte strings, as run-game has them, have to be converted at each place where text meets the browser, and
  nobody reads `"\xe2\x99\xab"`. [R]
- **In code that runs in the page, no number comes out of a text and none goes in.** `==`, `..` and joining stay. `#text`, `:sub`, `:byte`, `:find` for its position, `:lower`,
  `<` and `:rep` with a computed number are refused.
- **Instead there is a module `unicode/texts`,** written once for each side, 27 lines: `starts(text, beginning)`, `fold(text)` for A to Z, `repeats(text, part)`,
  and in `page/lua.js` `compare(a, b)`. `contains(text, part)` and "the first n characters" come when somebody needs them.
- **The order** of UTF-8 bytes is that of code points. JavaScript's `<` puts 😀 before ！, as it compares units. `compare` corrects that, and `table.sort` of texts uses it. With
  JavaScript's own sort the test failed. [T]

Page code uses little of it: `type_ahead` and `kept` had to be changed, in about 8 lines. [T] The many byte operations are in `plain`, `sorted`, `history` and `songs`, which stay on the computer.

**Known and not refused,** as no type tells it: the last digit of `math.sin` and `^` can differ between engines; `%d` of what isn't finite or is beyond 2^53; -0; adding to a map while going
through it; an index beyond the end of a list plus one, where Lua makes a gap that the checker doesn't see. The random tests leave these out.

## 3. What the checker has to give

It already computes everything needed and throws it away: the type of each expression at its place, all results of each call, the type of each function and what each local held, and what an
empty table is meant to be. [T] Compiling eleven modules takes 0.9 s, checking and TypeScript included. [T]

**What had to change.** Done: the shapes of 1, and 3, 5, 6 and 7. The checker agent works on 2 and 4.

1. **A list and a map with numbers as keys are the same type today.** One is an array, the other a `Map`. `things/changes` has both (its log starts anywhere). The checker tells them apart by `shape`, but lets one go where the other is
   meant. The compiler refuses that itself (`flows.lua`), wherever a type is stated or known. [T]
2. **Each table has one form.** Each `{…}` has to be known as a record, list, map or object of a class, and everything it flows into has to agree. Where a function takes "a list or a record", it is refused. Not one such place was in the page's modules. [T]
3. **`Set(K)`** as a type of its own, for output that reads well.
4. **How many results** a function has must agree with the type it's passed as. A function with one result where two are expected gives a value, not an array.
5. **A public way in:** `check.facts(path)` instead of tables inside of `walk`.
6. **Being told when a file is checked,** before the one that requires it goes on (`on_checked`), so that what comes out of a file doesn't depend on who uses it. It can go once a file's types are fixed at its end.
7. **The type that an annotation gives a local,** also for one that several functions share.

**Where inference hurts, and doesn't:**

- *A place has several types* when a helper without annotations is used in several ways. All we need is how the values are represented, and that was one thing nearly everywhere. The rest is refused with "write down its type". For a generic function the simplified type of the paper is
  printed as `@template`.
- *TypeScript narrows less than we do.* `if l[i] then f(l[i])` is right for us and an error there. The compiler takes a local first, as somebody would. [T]
- *Code that is never reached* has no types. It's refused as well, which is right: it should go.
- *Types without names* become long. The checker's names for declared types are kept, so ours read well.

**TypeScript is a second opinion, not the proof.** Its types aren't sound, ours are. An error there is a mistake in our compiler. It found that `Optional` was printed where a function *returns* an optional. [T]

## 4. What runs where

| in the page | the browser's own, instead of ours | on the computer |
|---|---|---|
| `things/changes`, `ui/choice`, `list`, `select`, `menu`, `type_ahead`, `kept`, `person` | `tree` (a small writer of elements), `input`, `arrange`, `bar`, `place` | songs, files, histories, `things/sorted`, `things/plain` |
| what a program describes: `song_view`, looks as data, functions of numbers | `text.editor` and `ui/field`: a real `input` or `textarea` | checking what a device may do |
| | `text.*`, `window`, `atspi` | the first page, as HTML from the same description |

**That something exists on one side only is impossible,** as there is one description, and what isn't compiled is refused before the program is built. A replaced module has
its types printed from the Lua, and its JavaScript is checked against them. The types were printed, and TypeScript checked the modules against them. [T] Such JavaScript itself is *not built*.

The types of elements mention the editor, fonts and HarfBuzz today, 9 further files only for types. [T] `ui.elements` has to come apart from drawing, which `web.md` wants anyway.

**First the page comes as HTML,** made on the computer in LuaJIT, so it's there after one trip. Then the script takes over the elements that exist, with the data that the page was made of. Known as hydration. Its usual trouble, that the two versions differ,
is what section 6 is for. *Not built.*

**Size:** list, choice, select, menu, type-ahead and what they need: 9.8 KB, 3.4 KB packed. [T] With the program's view, the writer of elements and the line, about 15 KB packed. [C]

### The line

What the UI is handed are things with functions, as now. On the desktop these are the things themselves. In the page they are stand-ins of the same type, made from the type. Three kinds of functions, said in the type:

| | on the desktop | in the page |
|---|---|---|
| **reading** | at once | at once what is here. If it isn't, that is a value: `waiting`. Being asked is the time to get it; when it's here, `changes` says so and the part runs again |
| **asking** | answered as soon as the key press is dealt with | answered when it comes |
| **changing** | done; no result | shown at once, sent, confirmed or taken back |

**Reading.** The type has the case, so the checker insists that it's handled in both:

```lua
--: Got = OneOf({ is = "here", song = Song }, { is = "waiting" }, { is = "gone" })
```

`waiting` never comes on the desktop, but whoever writes a view can't leave it out. That's no `nil`, which would mean "gone". *Not built.* `Source.key_at` already has this case today, as nil.

**Asking** is needed where a decision depends on what isn't here: End, Page Down, Shift with a range, Ctrl+A, typing a name, undo. The function that goes on is called after the event, on both sides:

```lua
o.asked.step(from, by, function(key) … end)
```

- **No `async`.** A function that asks says so by what it takes, and only that place knows. The four questions `step`, `between`, `all` and `next` were enough for the whole list. [T]
- **While an answer is awaited, what is pressed next waits as well,** in this UI only. So End, then Shift+Up, ends where it does on the desktop. Whether a key is ours is
  known at once, since `key(e)` runs in the page.
- **Tried:** `ui/list` written that way does the same as today's in 30,000 random steps. And with answers after random times, 14,618 presses while one was awaited, it came to the same as LuaJIT without a delay. [T]
- **An event has to carry its own time.** Type-ahead asks how long ago the last letter was, and a letter that waited must not count as late. [C]
- If the line breaks while something is asked, the question is dropped, what waited too, and it's said so.

**Changing.** The page runs the same function on its copy, shows it, and sends it with a number. When the computer answers, the page takes the computer's state and does its unanswered
changes again on top. A refused one is then gone, with the reason. This is known from games and from Replicache. [M] Tried with rename and delete, two devices, broken lines and
refusals that only the computer knows: after 3,000 random runs, both pages always had what the computer had. [T] What it showed:

- What is sent again after a break had arrived before in 10,365 cases. The number makes that harmless, so the computer remembers the last number of each page.
- **A refusal can be lost with the line.** The computer has to keep it until the page says it got it. The prototype didn't.
- If the program on the computer is started again, it can't know about the last changes before. So that number is saved together with the change.
- Undo isn't guessed: what it does depends on what others did. It's asked.
- Which functions can run in both places is up to the thing: they get only its state and say why they can't. A thing without them works too, a trip later.

**100,000 songs.** The page gets those it shows, some around, and how many there are. All ids alone are 0.9 MB, 0.3 MB packed; all songs 4.7 and 1.2 MB. [T] That's 2.4 s at 1 Mbit/s, so never first. After Ctrl+A the page has all ids. If that is too much, `choice` needs "all but these". *Not built.* The words for the browser's search (`web.md`, section 6) come later, as there.

**When the line is lost,** what is here can still be read, chosen and scrolled. Changes are refused at once and say so, as `web.md` has it for presses. Text stays in its field.

**Two devices** are two UIs of the same things. `kept` lives in the page and is saved on the computer under the device's name.

## 5. Who is trusted

The page's code is in the hands of whoever holds the device. It can call whatever was handed to it, at any time, with anything.

- **What the program's view takes as parameters is what is handed out.** Nothing else has a name on the line. To hand out less, one hands a smaller thing: a record with `ids` and `get`, but no `delete`. The checker then refuses a view that wants more.
- **This is a change.** In `web.md` a device could do only what was *shown* to it. Now it can read each song of the thing it was handed, and call each function, also if no button does.
- **The line knows from the types** what may come: the function's name, how many arguments, their kinds, whole and finite numbers, valid UTF-8, a limit for size. What's wrong ends the connection. The thing checks what it means.
- **Results are written by type too:** only fields that the type names are sent. A function that returns a thing gives a handle that counts for this connection only.
- **The reason why** something failed can hold a path. So things say what to show, and the line sends "it failed" for every other error.

This is how Cap'n Web and CapTP hand out objects. [M] *Not built.*

## 6. How we know that both do the same

`check/javascript/tests/all` runs 1 and 3 to 10 in 10 to 15 s and skips what isn't installed.

1. **Tests are Lua too, and are compiled as well.** `tests/page/steps.lua` plays list, select and menu, with emoji, Japanese, "" as a key and things that vanish; `arranged.lua` arranges; `basics.lua` tries what is written by hand in `page/`. Their text is compared. [T]
2. **It notices.** `mistakes.mjs` plants random mistakes in the compiler, such as `and` for `or`. Of the last 240, 194 were noticed. Many of the other 46 change nothing or only how it looks; for some there is no test. [T]
3. **Random functions** made of 0, "", nil, `%`, lists, maps, texts and loops, 40 in each file. No difference. [T] They test the compiler where our code is tame.
4. **`pairs` goes in random order** in LuaJIT in all of these, to find code that depends on it. [T]
5. **TypeScript under strictest** over each output, and over what is written by hand in place of Lua against the types from the Lua. [T]
6. **With delays:** the same steps, with answers late, refused, and lost. In part [T].
7. **In browsers,** Chromium and Firefox. [T] Safari isn't here; it has a JavaScript engine that can be run alone. *Not tried.*
8. **What is refused:** each message has an example that has to give it, at the right place. And there are pieces of Lua with the JavaScript that somebody has looked at. [T]
9. **Source maps:** each name in the JavaScript has to lead to the same name in the Lua. [T]
10. **Alone or together:** each file gives the same. [T]

Speed: 2,000,000 steps took LuaJIT 26 s and Node 10.5 s, with the prototype. [T] Mostly joining text, so it says only that it isn't slower.

## 7. Something that exists?

| | why not |
|---|---|
| **run-game's compiler,** master | each operation is a call into 2,000 lines that imitate Lua, as it knows no types. That's the output that was objected to. 1 to 3 times LuaJIT's time [R] |
| **run-game's, branch `idiomatic`** | the right output, and the source of much here: classes from metatables, `Map` and `Set`, shifted indexes, the printer, finding the Lua line for a TypeScript error. But it has a type checker of its own, 3,000 lines, that isn't sound; 1,900 lines still imitate Lua; it drops comments; texts are bytes. Not merged. Its ideas are worth taking, its code hangs on that checker [R] |
| **Lua in WebAssembly:** [wasmoon](https://github.com/ceifa/wasmoon) | the honest alternative. 130 KB packed, then all of Lua as it is, no compiler to write. By their own test 25 times faster than Fengari. But PUC Lua, not LuaJIT; each access to the page crosses a border; code is seen in the debugger as text in a string; and it's the opposite of a page written by hand [R, C] |
| **[Fengari](https://github.com/fengari-lua/fengari)** | Lua 5.3 in JavaScript, 69 KB packed. Texts are byte arrays, no weak tables [R] |
| **[castl](https://github.com/PaulBernier/castl), [TypeScriptToLua](https://typescripttolua.github.io/docs/caveats)** | the other direction. TypeScriptToLua lists the same differences: 0 and "", nil in arrays, length, order, stable sorting [R] |
| **[Melange](https://melange.re/v5.0.0/data-types-and-runtime-rep.html), [Fable](https://fable.io/docs/javascript/compatibility.html), Gleam** | another language. But they show the way: records are objects, an option is the value or `undefined`, and what differs is documented rather than imitated. Melange's strings are bytes in one form of literal and UTF-16 in another, with garbled output if one takes the wrong one [R]. That's why ours are refused |
| **GopherJS** | the whole of Go, with its runtime: 1.1 MB in one report [R] |

So: our own, on our own checker. TypeScript, esbuild and Node are tools for building and testing, not part of the program.

## 8. What changes elsewhere

- **`check/`:** the points 2 and 4 of section 3.
- **`lua/ui/`:** `list`, `select`, `menu` ask instead of searching (about 60 lines); `type_ahead` and `kept` use `unicode/texts`; events carry their time; `ui.elements` without fonts and drawing; `kept` without `text.editor`.
- **`lua/things/`:** things are written down as types, with what is read, asked and changed. A song's changes as functions of its state.
- **`docs/web.md`:** *short version:* the program's things run where they are, its UI where it's shown. *3:* the small language for looks is a part of what this compiler takes; the limit on loops stays, as looks can come from strangers.
  *4:* the grid's lines and what they do come from the view in the page. *5:* its first two paragraphs, "Down", "Up", the table for slow lines, and "typed before the field is there", which goes away, as F2 is dealt with in the page. Numbers that move: "the page has it" is now ordinary code. Physics can run in the page if a program wants it, once there is a library there.
  *6:* what is sent. *7:* "so leaving a button out is enough" is wrong now. *8:* the first point, and section 6 here. *9:* one script by hand becomes compiled code and a writer of elements. *11:* the lines of the script, quick games, the order. *What speaks against it:* "each press takes a trip" goes.

**In this order,** each with something to try. Lines without tests. [C]

| | | |
|---|---|---|
| 1 | The checker keeps and gives out what it knows; list and map apart; `Set` | 200 |
| 2 | The compiler with messages for all it refuses, `texts`, source maps, the comparison in Node and both browsers | built, 5,800 |
| 3 | `list`, `select`, `menu` that ask. Useful on the desktop alone: a source can be slow there too | 100 |
| 4 | The page's writer of elements, fields and focus, against `web.md`'s HTML. Whole program in the page, with invented songs and no network | 900 |
| 5 | The line: types to reader and writer, reading, asking, changing, breaks | 900 |
| 6 | First page from the computer, and taking it over | 300 |
| 7 | Handing out (`web.md`, section 7) | 300 |

After 2, one knows whether the output pleases; after 4, whether the page does.

## 9. What speaks against it

- **A compiler of 5,800 lines to look after,** more than twice what was expected, and each new part of the checker's language has to be taught to it.
- **Not all Lua goes into the page.** Who writes for it learns from messages what doesn't. Of the UI's modules, the ones for the page passed; that is our style, not everybody's.
- **More is handed out than is shown** (section 5).
- **Two copies of some data,** and taking back a guess can surprise. It's rare on a good line.
- **Asking is a function in a function.** Two in a row are still readable, five wouldn't be. `list` has at most two.
- **Things have to be designed for the line.** One that has twenty small questions takes twenty trips.
- **The first page is made by one engine and taken over by another.** Section 6 has to hold.
- **An old page and a new program** can meet. Page and things carry the same stamp, and a page with another one loads itself again, with `kept` saved. *Not built.*
- **Without script, a page can be read, and not used.**

**Not tried:** any of it with real elements, a real network, real fields or a phone; Safari; the reader and writer made from types; `kept` and the song view with the compiler, as they need modules that stay on the computer.
