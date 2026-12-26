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
| type of a condition not proven | 3, 0, 27, 33 | compared with both `undefined` and `false`, which is right for all values. If it's more than a name, it gets a local first |
| `a or b` where `a` can be false *and* a text or number | 13 in the files that got through | compared with both `undefined` and `false`; what is more than a name gets a local first |
| index from 1 | 176, 43, 17, 25, not counting numbers written in place | shifted when it is compiled. A `source.key_at(i)` stays from 1: it's a function, and both sides mean the same |
| `#list` | 102, 35, 9, 7 | `.length`. `list[i] = x` that may be past the end is refused, as it would leave a gap |
| adding what may be nil to a list | 1 found in `list` | Lua adds nothing, `push` would add `undefined`. So `if (item !== undefined)` |
| `map[k] = nil` | 15, 10, 2, 0 with the lists | `delete`; if it only may be nil, `if … set else delete` |
| reading beyond the end | | `undefined` on both sides |
| order of `pairs` | 26, 4, 3, 0 | Lua has none, `Map` has that of adding. Code that depends on it is already wrong in Lua; the tests run LuaJIT with a random order |
| `==` | 485, 36, 18, 42 | `===`. Tables by identity in both. NaN too |
| `%` | 5, 0, 4, 2 | sign of the right side in Lua, of the left in JavaScript: `mod`. Left as `%` where both are known not to be negative |
| `/`, `^` | 53+2, 1, 4, 17 | the same: both only have doubles |
| `bit` | none | refused until somebody needs it. The results are signed 32 bits on both sides [M] |
| number into text | 7, 1, 3, 1 with `..` | Lua rounds to 14 digits, and writes `1e+15`, `-0`, `inf` and `nan`. Those that are surely whole and below 10^14: `${n}`; others `${text(n)}`, which writes them as LuaJIT does. The same for `tostring`, `%s` and `table.concat`. [T] |
| `table.sort` | 3, 2, 0, 1 | ours is stable, as is JavaScript's. `a.x < b.x` becomes `a.x - b.x` |
| `return f(x)` | 136, 7, 13, 21 | an ordinary call. A function that calls itself that way becomes a loop. Several that call each other in a circle would run out of stack, so they are refused; through fields and parameters that isn't seen |
| patterns | 19, 7, 1, 1 calls, some for plain text | written as text in the call: a regular expression with the same classes, ASCII only. With `find` for whether it's there, `match`, `gmatch` and `gsub` with a text. `%b`, `%f`, back references, `()` and patterns that are computed: refused |
| `string.format` | 2, 3, 0, 3 | a template. `%d`, `%s`, `%02d`; others refused |
| changing a map while going through it | not counted | adding is undefined in Lua, and `Map` goes on to the new entry. Refused where it stands in the loop; through a function it isn't seen, but the shuffled test may |
| `n + f()`, where `f` changes `n` | not counted | LuaJIT may read `n` after the call. Refused: one of them goes into a local first |
| a function that gives two values | not counted | an array. Where it isn't proven how many come, it's refused |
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

**Known and not refused,** as no type tells it: the last digit of `math.sin` and `^` can differ between engines; `%d` of what isn't finite or is beyond 2^53; `math.max` and `math.min` of `nan`, and of 0 and -0, where in LuaJIT the order counts; the last of 14 digits below 1e-23 and from 1e53, which LuaJIT rounds wrongly for one of 30,000 random numbers [T]; adding to a map while going
through it; an index beyond the end of a list plus one, where Lua makes a gap that the checker doesn't see. The random tests leave these out.

## 3. What the checker has to give

It already computes everything needed and throws it away: the type of each expression at its place, all results of each call, the type of each function and what each local held, and what an
empty table is meant to be. [T] Compiling eleven modules takes 0.9 s, checking and TypeScript included. [T]

**What had to change,** and is done:

1. **A list and a map with numbers as keys are different types.** One is an array, the other a `Map`. `things/changes` has both (its log starts anywhere). [T]
2. **Each table has one form.** Each `{…}` is known as a record, list, map, set or object of a class, and everything it flows into agrees. Where a function takes "a list or a record", it is refused. Not one such place was in the page's modules. [T]
3. **`Set(K)`** is a type of its own, for output that reads well.
4. **How many results** a function has agrees with the type it's passed as. A function with one result where two are expected would give a value, not an array.
5. **A public way in:** `check.facts(path)` instead of tables inside of `walk`.
6. **A file's types are fixed at its end,** so what comes out of a file doesn't depend on who uses it. Everything is checked first and then compiled.
7. **The type that an annotation gives a local** is known, also for one that several functions share.

**Nothing is concluded from not having seen something.** The checker's types also say what was seen to arrive somewhere, and that can be less than what does: it isn't needed for checking, so it gets lost in places. That gave wrong results without a message. So `proof.lua` finds out what a value can be from what is certain: a type that somebody wrote, one without variables, what is demanded (the checker lets nothing else arrive), and all assignments, calls and returns that lead there. What isn't proven is compiled in the form that is right for all values, or refused. In the page's files that costs three lines and one annotation. [T]

**Everything that has more than one form in JavaScript,** what decides it, and what proves it where it's used. Where one place decided and another only assumed, results were wrong without a message, so each use asks the same proof. [T]

| What | Its forms | Decided by | At a use |
|---|---|---|---|
| Table | array, `Map`, `Set`, object, object of a class | its `{…}` and the type wanted there (`made_shape`) | `shape_of`: every table that can arrive there was made in the same form, also in another file, or it's refused |
| Empty table | the same | what is put into it, or the type written for it | the same; refused if neither says it |
| Whether it's empty | `length` or `size` | the form of the table | `count_of`, the only place that writes either |
| Module, class | what the file exports, `class` | `local M = {}`, and each field assigned once at the top of the file | anything else is refused, also `{ name = 1 }` to begin with |
| What is in a list, map or field | – | – | `proven_item`, `proven_field`: what is written into it here, by `table.insert` too, and what other files put there |
| `nil` and `false` | `undefined` and `false`; `or` is `??` or `||` | – | `kinds_of`: which of them it can be |
| Text or number | `+` adds or joins, `tostring`, the order in `table.sort` | – | `kinds_of`; both at once are refused where it matters |
| Number | in a text, one that isn't whole, is -0 or is large looks different | – | `size_of`: how large it can be, if it's surely none of those |
| Results of a function | a value, or an array for several | the function: whether any `return` has several | the proven type of what is called; it's refused if functions with one and with several can arrive there, and where the number of values isn't fixed |
| Function with its object | `this`, or a parameter | `function C:f()` or `function C.f(self)` | `is_method`: a call with `:` needs the first, and any other use the second |
| Function that makes an object | `new C()` | a `setmetatable` at its end | `maker_at`; as a value it's refused |

`check/javascript/tests/forms.lua` has every kind of value, every way that it can take, and every use of it. Of the 3,000 programs that come out of that, the compiler refuses half, and the others say the same in LuaJIT and in Node. It also makes random programs where a value takes two or three ways in a row; `tests/all` runs 1,600 with other seeds each time, if `SEED` says so. [T]

If all that's known of a table is what a use wants of it, its form isn't known, and the use is refused, even if everything else that can be there has the same form. [T]

**What a value can be goes in circles:** a list holds what a function gives, which gives what is in that list. `circles.lua` goes through such a circle again until nothing in it changes. Following each path to its end took minutes for some files of 100 functions. [T]

**Where inference hurts, and doesn't:**

- *A place has several types* when a helper without annotations is used in several ways. All we need is how the values are represented, and that was one thing nearly everywhere. The rest is refused with "write down its type". For a generic function the simplified type of the paper is
  printed as `@template`.
- *TypeScript narrows less than we do.* `if l[i] then f(l[i])` is right for us and an error there. The compiler refuses it and asks for a local, except where the item is only tested or compared. [T]
- *Code that is never reached* has no types. It's refused as well, which is right: it should go.
- *Types without names* become long. The checker's names for declared types are kept, so ours read well.

**TypeScript is a second opinion, not the proof.** Its types aren't sound, and ours are only where they are proven. An error there is a mistake in our compiler or a type that somebody has to write. It found that `Optional` was printed where a function *returns* an optional. [T]

## 4. What runs where

| in the page | the browser's own, instead of ours | on the computer |
|---|---|---|
| `things/changes`, `ui/choice`, `list`, `select`, `menu`, `type_ahead`, `kept`, `person` | `tree` (a small writer of elements), `input`, `arrange`, `bar`, `place` | songs, files, histories, `things/sorted`, `things/plain` |
| what a program describes: `song_view`, looks as data, functions of numbers | `text.editor` and `ui/field`: a real `input` or `textarea` | checking what a device may do |
| | `text.*`, `window`, `atspi` | the first page, as HTML from the same description |

**That something exists on one side only is impossible,** as there is one description, and what isn't compiled is refused before the program is built. A replaced module has
types of its own in JavaScript. TypeScript checks every place where the compiled files use them, so what is missing or different is found there. [T]

`ui.control` has the types of what a control does, without fonts or drawing. `ui.elements`, with both, is only for windows.

**First the page comes as HTML,** made on the computer in LuaJIT, so it's there after one trip. Then the script takes over the elements that exist. Known as hydration. Its usual trouble, that the two versions differ, can't happen
here, as both come from `ui.markup`. Tried in both browsers with the songs: no element is made anew, and what was typed, the caret, the focus and where it's scrolled to stay as they are. [T] What the person did before the script came is told to the program then, as if it were done at that moment. *Not built:* that the data comes along; the songs are invented on both sides.

**The page's side** is written by hand, in `page/`, about 1,000 lines without the examples: `show.js` hands on what is done, `match.js` brings the elements up to date with what `ui.markup` says, and `rows.js` has the lines of a table (`web.md`, section 6). `seen.js` repairs a fault of Firefox 160: on a busy machine it can go on showing the old place when a search makes the list shorter, and then presses reach nothing. It happened in 31 of 848 searches there, and in none of 887 with the repair. [T] `still.js` keeps what the page is about where it is on the screen when the top gets higher or lower, such as by a message, as `lua/ui/tree.lua` does in a window (`holds`). They leave to the browser what it does by itself: typing and taking it back, checkboxes, selects, scrolling, dialogs and where a menu is put. `bin/luajit examples/run.lua songs browser` prints a link for trying it, `controls browser` too.

**Size:** the whole song program: 55 KB, 19 KB packed. [T] That is made smaller by a tool; as `page/build` writes it, with comments, it's 188 KB, 51 KB packed. The line comes on top.

### The line

*This was made for the songs and can't carry the real interfaces. What is to replace it, once it's built: `interfaces.md`, "From elsewhere".*

What the UI is handed are things with functions, as now. On the desktop these are the things themselves. In the page they are stand-ins of the same type, made from the type. Three kinds of functions, said in the type:

| | on the desktop | in the page |
|---|---|---|
| **reading** | at once | at once what is here. If it isn't, that is a value: `waiting`. Being asked is the time to get it; when it's here, `changes` says so and the part runs again |
| **asking** | answered as soon as the key press is dealt with | answered when it comes |
| **changing** | done; how it ended is told before the call returns | sent; how it ended is told when the answer comes. *Not built:* shown at once, and taken back if it's refused |

**Reading.** The type has the case, so the checker insists that it's handled in both:

```lua
--: Got = OneOf({ is = "here", song = Song }, { is = "waiting" }, { is = "gone" })
```

`waiting` never comes on the desktop, but whoever writes a view can't leave it out. That's no `nil`, which would mean "gone". What is handed to a page is refused by the build if a reading lacks the case. [T] `Source.key_at` already has this case today, as nil.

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

**Changing** has an end, which whoever changes something can hear:

```lua
--: Ended = OneOf({ is = "done" }, { is = "refused", why = String }, { is = "unknown" })
--: rename = Function({ String, String, Function({ Ended }, {}) }, {})
```

- **It's told exactly once for each change,** also over a new connection. `refused` has a reason for people to read. `unknown`: nobody knows whether it was done, see below. [T]
- **The order is another one.** On the desktop the end comes before `rename` returns, in the page after it. What relies on the first works in a window and breaks in a page.
- **What takes long** has ended once it's begun, such as an installation or writing to a slow disk. How far it is, whether it worked and how to stop it is something to read. So is a change to very many things in a store: the thing tells its end when it's stored, and until then a reading says how far it is (`store.md`, section 8). Meanwhile the page can read and ask; only its other changes wait. A thing that never tells the end is a mistake: after a minute the page hears `refused`, and the program's log says so. [T]
- **A change may leave the function out,** such as `kept.save`. Then the thing has no way to say no. If it fails all the same, or nobody knows, the page itself says so. It can't go unnoticed.

*Not built,* and what works without it, a trip later: guessing. The page runs the same function on its copy, shows it, and sends it with a number. When the computer answers, the page takes the computer's state and does its unanswered
changes again on top. A refused one is then gone, with the reason. This is known from games and from Replicache. [M] Tried with rename and delete, two devices, broken lines and
refusals that only the computer knows: after 3,000 random runs, both pages always had what the computer had. [T] What it showed:

- What is sent again after a break had arrived before in 10,365 cases. The number makes that harmless, so the computer remembers the last number of each page.
- **A refusal can be lost with the line.** The computer has to keep it until the page says it got it. The prototype didn't.
- If the program on the computer is started again, it can't know about the last changes before. So that number is saved before the change, and how it ended after it.
- Undo isn't guessed: what it does depends on what others did. It's asked.
- Which functions can run in both places is up to the thing: they get only its state and say why they can't. A thing without them works too, a trip later.

**100,000 songs.** The page gets those it shows, some around, and how many there are. All ids alone are 3.5 MB (0.9 when they were short); all songs 4.7 and 1.2 MB. [T] That's 2.4 s at 1 Mbit/s, so never first. So after Ctrl+A the page has the name of a set and how many are in it, and says "all of this set, except these" (`store.md`, section 8). [T] A range with Shift still comes as ids. The words for the browser's search (`web.md`, section 6) aren't there: a page over the line only has the names of what is near.

**When the line is lost,** what is here can still be read, chosen and scrolled. Changes are refused at once and say so, as `web.md` has it for presses. Text stays in its field.

**Two devices** are two UIs of the same things. `kept` lives in the page and is saved on the computer under the device's name.

### Whose things they are

**Each device is handed its own things.** `hand_out` takes a function, `things(device)`, and the line calls it once for each device, when it first connects. What a device is handed does only what this device may: whoever has a thing can use all of it. So no function takes a device, and a page has no word for one.

- What belongs to a device, as its history, is found when its things are made, not by an argument when they're called. The compiler's names and types stay as they are.
- Windows are handed theirs the same way.
- When a device is ended, the line lets go of its things together with its pages.
- The name of a window stays an argument, `kept.save(window, …)`: the windows of a device are its own, and it may know of all of them.

### How a page starts

A trip is there and back. What it needs: the page, its program, its style, and what it shows first. Only then can somebody work with it.

- **The page brings its first values along,** those that its program reads before it can show anything. They stand in it as JSON, in a `script` that isn't run, as `[thing, name, arguments, value]` each. A stand-in that is read before the line is there gives that value instead of `waiting`. It's read over the line all the same, so what has changed since is put right with the first message. So the page works as soon as its program is there, and doesn't wait for the line: what is changed before that is sent when it's there.
- **The program is one file.** `page/build DIR one=FILE.js` puts all that FILE imports into it, each module as a function of its own, in their order. What it doesn't know, such as a circle, it refuses.
- **The program and the style sheets lie at an address with the hash of their content in it,** and may be kept by the browser: `private, immutable`, for a year. Nothing else may: the page, with what is in it, is `no-store` as before. So a new program has new addresses, a page can't get parts of an old one, and an old page that is still open is noticed by its `stamp`, as before.
- **If the program is replaced between a page and its script,** the script's address is of the old one. What is there then loads the page again.
- **Texts are packed** (gzip) if the browser takes that. A connection begins with about 14 KB, and more needs further trips. The first page with its values is above that and packed far below.

So it takes two trips the first time, plus those for a connection, for the key and for what is above 14 KB, and one trip after that. What it came to is in the next part.

`examples/run.lua controls browser` has one file, too, and is packed, but has no addresses that may be kept.

### The songs over it

`examples/run.lua songs browser` has one list of songs, for its windows and for all pages. [T] The files: `lua/example/song_handed.lua` is the type of what is handed out, `song_handing.lua` gives it, `song_view.lua` is the same for the window and the page, `song_pages.lua` gives the pages, `examples/songs_page.js` runs in them.

- **Songs come in parts of 100,** whole, with how many there are. Reading a part is one trip, and the page has those that it shows and some around.
- **While a search is on its way, the old list stays,** until the count and the first part of the new one are here. So the list isn't empty in between.
- **Undo takes back what was done from this device,** and only the songs that are still as that step left them. The rest stays as somebody else has made it, and it's said how many. If none is left, that is refused with the reason.
- **What is open** goes to the computer 0.3 s after something in it has changed, and when the page is left. Firefox has ended the connection by the time of `pagehide`, so it's saved at `beforeunload` as well. [T]
- **A refused change** is said beside the field where it was typed, as an alert; what has no field, such as Delete, above the list. A status says that there is no connection, and what was taken back. "There is no connection right now" goes when there is one again, and what was typed stays.
- **All is in the program's own store** (`store.md`, section 8): the songs, what each device did and has open, and what the line needs so as not to do anything twice.

**What runs late.** `tests/late.lua` has all answers and ends come late, and the tests of the window run a second time with it. Four things relied on the order: a second quick key acted on what was active before the first; Undo was off while a delete was on its way; how far a key goes was decided too early; a press was lost when an answer moved its button between down and up. [T]

**What a person notices,** in ms, 100,000 songs. The delay is each way, so a trip takes twice that. Chromium, median of three, over TCP as it is, with its slow start, on a computer that was busy with other things. [T]

| | nothing | 50 | 200 |
|---|---|---|---|
| **As `tailscale serve` hands it on,** HTTP/2: the page works the first time, by the link | 160 | 442 | 1,380 |
| loaded again | 127 | 256 | 551 |
| later, with a new connection | 143 | 465 | 1,316 |
| *before,* with 33 files asked for each time: the first time | 279 | 1,584 | 5,812 |
| *before,* loaded again | 291 | 1,553 | 5,028 |
| **Straight from the program,** a connection for each file: the first time | 166 | 632 | 2,140 |
| loaded again | 168 | 304 | 936 |
| *before,* loaded again | 192 | 2,376 | 8,889 |
| a rename is seen, after Enter | 44 | 141 | 445 |
| undo | 43 | 128 | 436 |
| End, to the last song | 63 | 235 | 840 |
| the first letter of a search | 49 | 265 | 857 |
| Down, to a song that's near | 15 | 16 | 10 |

The songs can be read as soon as the page works, or up to 0.4 s earlier. Firefox is about as fast. A rename takes one trip, End and a search two.

**What is left of the start** are trips that nobody can save: loaded again, it's one. A new connection takes two more, for TCP and TLS; straight from the program, each file needs a new one. The first time, the key is fetched first and then the program. The line is there two to four trips after the page works. What is changed before that waits for it.

**So before the line is there, the page shows what was so when it was made.** That's 1.6 s at 200 ms.

### The messages

What crosses the line, for whoever builds one of its two sides. The computer's side is built: `lua/web/line.lua` for the messages, `values.lua` for the arguments, `json.lua`, `frames.lua` and `server.lua` below them. The page's side too: `page/line.js` for the messages, `values.js` for the values, `live.js` for the WebSocket and the clock. What belongs to a program's things, on both sides, is made from their type. *Not built:* the guesses, the answers that come with the first page, and an example whose things are really shared.

**Both sides against each other** [T]: `line.js` in Node and `line.lua` in LuaJIT, with random delays, broken lines, times without a network and programs that are started again, with or without what they had saved. In the end the page shows what the computer has, each change has ended once, what is `done` was done once, and what is `refused` wasn't.

**A message is a text frame of a WebSocket with a list of entries in JSON,** and each entry a list that begins with its kind. All entries of a message belong together: whoever gets it deals with all of them, in order, and only then
shows something. `[]` says only that somebody is there.

| from the page | | |
|---|---|---|
| `["hello", stamp, page, known, sent]` | first, and only once in a connection | `stamp`: which program and types the page was made with. `page`: 32 hex digits, made anew by each page that is loaded. `known`: up to which change it has every answer; `sent`: the last one it has sent. Both 0 at first |
| `["read", r, thing, name, arguments]` | it shows what this gives, and wants to be told when that is something else | `r`: 1, 2, 3, … in this connection |
| `["drop", [r, …]]` | it doesn't show these any more | |
| `["ask", q, thing, name, arguments]` | one answer is wanted | `q`: 1, 2, 3, … in this connection. The function that goes on isn't among the arguments |
| `["change", n, thing, name, arguments]` | | `n`: 1, 2, 3, … for this `page`, over all of its connections |
| `["known", n]` | it has every answer up to change `n` | |

| from the computer | | |
|---|---|---|
| `["hello", last]` | the first answer | `last`: the last change of this page that was dealt with. `null`: the computer doesn't know this page, though it has `sent` some. Without `sent`, a page whose first change was cut off just before the program was started again would do it twice |
| `["value", r, value]` | the first time, and whenever it is something else | |
| `["answer", q, value]` | | |
| `["done", n]`, `["refused", n, reason]` | exactly one of them for each change | `reason`: what the thing says about it, for people to read |
| `["failed", "read" or "ask", number]` | the function raised an error | what it said is only in the program's log, as it can hold a path |

```
page      ["hello","5f0c…","a81b…",0,0]  ["read",1,"songs","get",["s12"]]
computer  ["hello",0]  ["value",1,{"is":"here","song":{"id":"s12","title":"Blue","artist":"Oaks","seconds":201}}]
page      ["change",1,"songs","rename",["s12","Green"]]
computer  ["value",1,{"is":"here","song":{"id":"s12","title":"Green",…}}]  ["done",1]
page      ["known",1]
```

**Which kind a function is follows from its type,** so nothing has to be written beside it:

| | the function | its result |
|---|---|---|
| asking | takes a function last, which takes one value | none |
| reading | takes none | one value that has the case `{ is = "waiting" }` |
| changing | takes none, or last one that takes exactly `OneOf({ is = "done" }, { is = "refused", why = String }, { is = "unknown" })` | none |

Every other function on a thing that is handed out is refused when the page is built, with the reason. So a reading whose type forgets `waiting` can't be taken for something else. Refused, too, is one that takes or gives something that can't cross (below).
What is handed out is a record of functions, `songs.get(id)`, not an object with methods, so nothing crosses that nobody named. An error is a mistake
in the program: the page is told `["refused", n, ""]` and says "it failed" in its own words.

**Values** are written and read by their type:

| type | in JSON |
|---|---|
| `String` | text. Valid UTF-8 or nothing: a lone half of a pair (`\ud800`) ends the connection, and what isn't valid in the program is an error there. So file names that aren't valid need an id of their own |
| `Number` | number, always finite. -0 is 0 |
| `Boolean`, nil | `true`, `false`, `null`. A field that is nil is left out |
| a record | object with exactly the fields of the type. One too many ends the connection; on the way out they are left out, so nothing gets out by accident |
| `List(T)`, `Set(T)` | list |
| `Map(K, V)` | list of `[key, value]`. As an object, a number as key would become a text, and `__proto__` is special in JavaScript |
| `OneOf(…)` | itself, if each case can be told by its kind or by a field that is another text in each, as `is`. Otherwise it's refused when the page is built |
| functions, objects of a class, anything else | can't cross |

**Things.** What the view takes as parameters, by name; `thing` is one of these names, or a path such as `songs.titles` for a thing that is a field of another. **No function gives out a thing yet:** the build refuses it. It will be needed, as a folder gives files and a file gives its text.
This is how it fits, *not built:*

- **A thing is named by the way to it,** not by a handle: `thing` is then a list, first the name of what was handed out, then each reading with its arguments. `["music", ["folder", ["Oaks"]], ["file", ["f7"]]]` is the
  file `f7` in the folder `Oaks`. So after a break nothing has to be brought back, and a page can ask for something in a file before it has heard whether there is one, without another trip.
- **The computer goes that way each time,** and checks each step like any other reading. In a reading, the steps run inside `changes.reading` too, so it runs again if one of them gives another thing. If a step gives nothing, a reading has the
  case `gone`, a question fails, and a change is refused.
- **What leads there has to stay the same thing:** arguments are ids, not places in a list. Otherwise a change that is sent again could reach another file.
- **The table of functions** is then by type, not only by what was handed out. In a message the value itself is only whether it's there.
- *What has to hold today so that this isn't blocked:* what looks up the thing of an entry is one function on each side, and nothing else takes `thing` for a text.

**What a function gives depends on its arguments and on the things alone,** never on what this page asked before. So a search text is an argument, not something one sets first. Then a page that comes back has only to read again.

**Reading.** The computer runs the function inside `changes.reading`. When something it read there is written, it runs again, and if the result is another one, it is sent. So no thing has to know of the line, and what the page doesn't show costs nothing. But what depends on the time has to write when it changes, as time passing writes nothing: otherwise whoever has read it already keeps the old answer.
`waiting` never crosses: it's what the page's stand-in gives until the first `value` is there. If the thing on the computer gives it, because it doesn't have it yet either, nothing is sent until it does. The page asks for all that a part reads in one message, when the part has run; it drops what no part has read for a few seconds, so scrolling back is quick.

**One message is one state.** The computer sends once after it has dealt with all that came and with its own window. Then a message has *all* values that are different by now, and every `done`, `refused` and `answer` that is due. A `done` never comes before
what it changed. The page then, in this order: takes the values, throws away its guesses, takes out what was answered, does the rest of its changes again on top, and shows that.

**On a slow line** nothing piles up: as long as more than 64 KB wait to be sent, the computer only notes which values are different, and sends the newest of each when there is room again. A page has at most 4,096 readings, and 64 changes and 32 questions without an answer,
and waits before it sends more. A change counts until the page has said `known`, so that comes before the next changes in a message.
What is read beyond 4,096, as when somebody scrolls quickly, is `waiting` until the readings that nobody needs any more are dropped, which then happens after 0.1 to 0.2 s instead of 5 s. If more than that are really in use, the rest stays `waiting`, and the browser's log says so. [T]

**When the line breaks:**

1. The computer closes the connection when it has heard nothing for 45 s, and the page after 35 s. Whoever has sent nothing for 15 s sends `[]`. The page also sends it in answer to one, as browsers slow down the timers of pages in the background.
2. All readings and questions of the connection are forgotten on both sides. What waits for an answer in the page is dropped, and it says so.
3. The page keeps its changes without an answer. New ones are refused at once, by the page, as long as there is no line.
4. It tries again at once if the line lasted for 10 s, then after 1, 2, 4, … up to 30 s, each a bit more or less by chance, and at once when the browser says that there is a network again or the page is looked at.
5. It says `hello` with the same `page`, `known` and `sent`, then all it reads now. The computer answers with `last` and again with each `done` and `refused` after `known`.
6. The page sends those of its changes again that are after `last`, with their old numbers. Those up to `last` get their answer without that.

| who remembers what | until |
|---|---|
| the computer: for each page the last number, and the answers after `known` | the device is ended. At most 16 pages for each device; the one that said `hello` the longest time ago goes first, and if it's still connected, that ends with 4000 |
| the program, if it hands the line `records`: the same, noted before and after each change, so that a new start can tell whether the last one was done (`store.md`, section 8) | as above. If it doesn't, `last` is `null` after a new start |
| the page: its changes without an answer | it is closed |

**If `last` is `null`,** also because the page knows of later answers than the computer, which then lost them, nobody knows whether the unanswered changes were done. The page doesn't send them again. It shows what there is now, says that these may not have been done, takes a new `page` and begins at 1. Guessing would do things twice.

**Asking changes nothing,** so dropping a question is harmless. Undo is a change that the page doesn't guess. **Changes that make something new** get its id from the page, as they have no result.

**What the computer checks.** In this order, and the first thing wrong ends the connection. It doesn't answer what it couldn't read, and says in its own log what was wrong, never the content.

| | |
|---|---|
| before there is a connection | the request (`web.md`, section 7): at most 16 KB, own name in `Host`, own page in `Origin`; else it's refused. A device that isn't let in gets 4001, below |
| frames | only text, masked, whole messages up to 4 MB (a range of 100,000 ids is 3.5), valid UTF-8 |
| JSON | one value; at most 32 deep; no field twice |
| entries | `hello` first and once; known kinds; the right number of parts, of the right kind |
| numbers | whole, from 1. `r` and `q` are always the next one. `n` is the next one, or one that was dealt with: then it isn't done again, only answered again. `known` never goes back and never beyond the last answer. In `hello`, `sent` is at least `known` and at least the last one that was dealt with |
| names | the thing and the function are among those that are handed out, and the function is of that kind. Looked up in a list made from the types, never in the thing itself |
| arguments | as many as the type says, each of its type |
| how much | 4,096 readings at a time, 64 changes and 32 questions without an answer |

*What it means* is up to the thing: whether there is such a song, whether a title may be empty. In one turn the computer deals with one message of each page, so that a page that sends without end slows down neither the window nor other pages.

**Ending a device** counts at once, for all of its pages, also while one of their messages is being dealt with, and also if that message is what ends it. So whether the device is still let in is looked up before *each entry*, not once
for each message. From then on nothing more is done, not even the rest of that message, and nothing is sent, neither answers that were due nor values, only the reason 4001. Its key, its pages, their numbers and readings are forgotten. What was
done before the end stays done. The same goes for one page whose connection ends.

**The page checks** the same way what it gets, except that numbers it has dropped are no mistake. A mistake there means that the program is wrong: it closes the line and says so.

**Why a connection ended** is said by its number, as a page can't see why a request was refused. So a device that isn't let in gets a connection that ends at once:

| | | the page |
|---|---|---|
| 4000 | something was wrong in what came | says so, doesn't come back by itself |
| 4001 | this device isn't let in, or not any more | says so, doesn't come back |
| 4002 | the same `page` has connected again | nothing: the newer connection counts |
| 4003 | another `stamp` | loads itself again, once. If it's still another one, says so |
| 1001 | the program ends | tries again as after a break |

**`kept`** needs no message of its own. It's a thing that is handed out, `kept.save(saved)`, a change; what was saved comes with the page. While there is no line it isn't refused but sent later, only the last one; the program names such changes (`latest` of `live.js`). If the line ends for good before that, the page says once that it's refused, and nothing more for later ones. [T]

**With the first page** come the values of what it reads first, as a list of `[thing, name, arguments, value]` in a `script` of the type `application/json`. They are read again when the line is there, which is simpler than saying what one has. After its `hello` was answered, the page doesn't look at them any more. [T]

**What the build gives the computer:** a Lua module that is made from the types, and checked like any other. It has a function that takes what is handed out and gives the calls (`Things` in `lua/web/line.lua`):

```lua
--: Reading = { kind = "read", prepare = Function({ List(Json) }, { Function({}, { Optional(String) }) }) }
--: Answer = Function({ Function({}, { String }) }, {})
--: Asking = { kind = "ask", prepare = Function({ List(Json) }, { Function({ Answer }, {}) }) }
--: End = Function({ Optional(String) }, {})
--: Changing = { kind = "change", prepare = Function({ List(Json) }, { Function({ End }, {}) }) }
--: Things = Map(String, Map(String, OneOf(Reading, Asking, Changing)))

local get = { kind = "read", prepare = function(given)
	values.count(given, 1)
	local id = values.text(given[1])
	return function() return write_got(songs.get(id)) end
end }
```

- **`prepare` reads the arguments, and what it gives does the call.** So an error of `prepare` is the page's fault and ends the connection, and an error of the call is the thing's: `failed`, or `refused` with `""`. A reading that runs again doesn't read
  its arguments again.
- **A reading** gives its value as JSON, or nil while it's `waiting`. **A change** is told where to say its end, with why it's refused, as it is, or nil. That can be later; the next changes of the same page wait so long, but not what it reads and asks, nor other pages. After a minute the page hears that it isn't known, unless `is_going()` says that the program knows its end will come, as for a large change.
- **A question** is told its answer as a function that writes it. If that raises an error, because a text isn't valid, say, the page hears `failed` and doesn't wait for ever.
- **Nothing describes the types a second time** while the program runs. A wrong name or type in this module is found by the checker.
- **The `stamp`** is a hash of all files of the page and of this module. It's written beside the module and into the page.

`page/build DIR handed=FILE:TYPE [one=FILE.js]` makes it from the type of what is handed out: `handed.lua` and `stamp` beside the directory, `handed.js` and `stamp.js` in it. `one=` joins that file with all that it imports. The module goes through the checker each time. A function or a value that can't cross is refused with the way to it and the reason. [T]

**Not part of this:** pictures and sounds, which have an address of their own; and numbers that move by themselves (`web.md`, section 5), which come when something needs them.

## 5. Who is trusted

The page's code is in the hands of whoever holds the device. It can call whatever was handed to it, at any time, with anything.

- **What the program's view takes as parameters is what is handed out.** Nothing else has a name on the line. To hand out less, one hands a smaller thing: a record with `ids` and `get`, but no `delete`. The checker then refuses a view that wants more.
- **This is a change.** In `web.md` a device could do only what was *shown* to it. Now it can read each song of the thing it was handed, and call each function, also if no button does.
- **The line knows from the types** what may come: the function's name, how many arguments, their kinds, whole and finite numbers, valid UTF-8, a limit for size. What's wrong ends the connection. The thing checks what it means.
- **Results are written by type too:** only fields that the type names are sent. A thing that a function gives is named by the way to it, so there are no handles (section 4, "Things").
- **The reason why** something failed can hold a path. So things say what to show, and the line sends "it failed" for every other error.

This is how Cap'n Web and CapTP hand out objects. [M] *Not built.*

## 6. How we know that both do the same

`check/javascript/tests/all` runs 1, 3 to 11 and the first two of 12, and skips what isn't installed.

1. **Tests are Lua too, and are compiled as well.** `tests/page/steps.lua` plays list, select and menu, with emoji, Japanese, "" as a key and things that vanish; `arranged.lua` arranges; `basics.lua` tries what is written by hand in `page/`. Their text is compared. [T]
2. **It notices.** `mistakes.mjs` plants random mistakes in the compiler, such as `and` for `or`. Of the last 240, 187 were noticed and 53 were not. Those were tried with about 230 small programs written for such places: 4 changed what a program does, or what is sent, and have a test now. For the other 49, and for others from before, no program was found that gives another result; `unnoticed.txt` beside it lists them. That isn't a proof. [T]
3. **Random functions** made of 0, "", nil, `%`, lists, maps, texts and loops, 40 in each file. No difference. [T] They test the compiler where our code is tame.
4. **`pairs` goes in random order** in LuaJIT in all of these, to find code that depends on it. [T]
5. **TypeScript under strictest** over each output, together with what is written by hand and what the compiled files use of it. [T]
6. **With delays:** the same steps, with answers late, refused, and lost. In part [T].
7. **In browsers,** Chromium and Firefox. [T] Safari isn't here; it has a JavaScript engine that can be run alone. *Not tried.* `tests/used_test.lua` also starts the songs as a person does, opens the printed link, searches, renames and reloads. [T] With real keys and presses it does the same steps in a window and in a page, written and random ones, and compares what one sees after each. [T]
8. **What is refused:** each message has an example that has to give it, at the right place, and one that does what its help says and has to compile. And there are pieces of Lua with the JavaScript that somebody has looked at. [T]
9. **Source maps:** each name in the JavaScript has to lead to the same name in the Lua. [T]
10. **Alone or together:** each file gives the same. [T]
11. **Every kind of value by every way to every use:** `forms.lua`, see section 3. It found what 3 didn't, as those functions stay in one file and use few kinds. [T]
12. **The line:** `tests/page/line_cases.mjs` has the page's side against a program that says exactly what a case needs, and `line_random.mjs` against the real other side; `tests/shared_test.lua` has two real browsers with one program, which is stopped, started again and changed meanwhile. [T]
13. **The songs over it:** `songs_random.mjs` has three pages on two devices and somebody at the computer do random things to the same few songs, while lines break, the program ends or loses its power, and a device is ended. The songs are in a real store, which sometimes has to wait, is cut back to an earlier change, or is left in the middle of the three steps of a change. A model written from what `stored_songs.lua` and the store say decides what each change has to do. Each change ends once and is done once, only the last second before a power cut is lost, and all pages show the same in the end. Of ten faults that were planted, it notices nine; the tenth, a change that is sent twice, our page never does, and `tests/web_test.lua` has it. [T]
14. **All in one file:** the programs of the page say the same joined as apart. [T]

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
- **`lua/ui/`:** `list`, `select`, `menu` ask instead of searching (about 60 lines); `type_ahead` and `kept` use `unicode/texts`; events carry their time.
- **`lua/things/`:** things are written down as types, with what is read, asked and changed. A song's changes as functions of its state.
- **`docs/web.md`:** *short version:* the program's things run where they are, its UI where it's shown. *3:* the small language for looks is a part of what this compiler takes; the limit on loops stays, as looks can come from strangers.
  *4:* the grid's lines and what they do come from the view in the page. *5:* its first two paragraphs, "Down", "Up", the table for slow lines, and "typed before the field is there", which goes away, as F2 is dealt with in the page. Numbers that move: "the page has it" is now ordinary code. Physics can run in the page if a program wants it, once there is a library there.
  *6:* what is sent. *7:* "so leaving a button out is enough" is wrong now. *8:* the first point, and section 6 here. *9:* one script by hand becomes compiled code and a writer of elements. *11:* the lines of the script, quick games, the order. *What speaks against it:* "each press takes a trip" goes.

**In this order,** each with something to try. Lines without tests. [C]

| | | |
|---|---|---|
| 1 | The checker keeps and gives out what it knows; list and map apart; `Set` | 200 |
| 2 | The compiler with messages for all it refuses, `texts`, source maps, the comparison in Node and both browsers | built, 5,700 |
| 3 | `list`, `select`, `menu` that ask. Useful on the desktop alone: a source can be slow there too | 100 |
| 4 | The page's writer of elements, fields and focus, against `web.md`'s HTML. Whole program in the page, with invented songs and no network | 900 |
| 5 | The line: types to reader and writer, reading, asking, changing, breaks | 900 |
| 6 | First page from the computer, and taking it over | 300 |
| 7 | Handing out (`web.md`, section 7) | 300 |

After 2, one knows whether the output pleases; after 4, whether the page does.

## 9. What speaks against it

- **A compiler of 5,500 lines to look after,** more than twice what was expected, and each new part of the checker's language has to be taught to it.
- **Not all Lua goes into the page.** Who writes for it learns from messages what doesn't. Of the UI's modules, the ones for the page passed; that is our style, not everybody's.
- **More is handed out than is shown** (section 5).
- **Two copies of some data,** and taking back a guess can surprise. It's rare on a good line.
- **Asking is a function in a function.** Two in a row are still readable, five wouldn't be. `list` has at most two.
- **Things have to be designed for the line.** One that has twenty small questions takes twenty trips.
- **The first page is made by one engine and taken over by another.** Section 6 has to hold.
- **An old page and a new program** can meet. Page and things carry the same stamp, and a page with another one loads itself again, once. [T] What was typed or opened in it while there was no line is lost then. [C]
- **Without script, a page can be read, and not used.**

**Not tried:** any of it with real elements, a real network, real fields or a phone; Safari; the reader and writer made from types; `kept` and the song view with the compiler, as they need modules that stay on the computer.
