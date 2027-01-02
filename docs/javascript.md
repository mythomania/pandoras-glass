# Compiling Lua to JavaScript

`lua/annotated_lua/javascript/` compiles the UI's Lua modules to JavaScript, so that a web page can run the same UI code as a window. The page then responds to clicks and keys without waiting for the network, and only data is transferred.
The type checker provides the types that make this possible.

- `bin/pdog start=annotated_lua.run page.lua DIR [handed=FILE:TYPE] [one=FILE.js] [FILE.lua]...` compiles the modules that a page uses. `one=` bundles everything into one file.
- `lua/annotated_lua/to_js.lua` is the command-line compiler, `lua/annotated_lua/javascript/compile.lua` the module.
- `lua/annotated_lua/all.lua` compiles the modules that `page/` imports and all `*_codec.lua` modules, so a construct that the compiler refuses is an error there, too.
- What was compiled is kept (`lua/annotated_lua/cache.lua`): the JavaScript of a module depends on its source and on the sources of everything that it requires, directly or not. An unchanged tree takes under 1 s, a changed module 3 to 4 s, and one that almost everything uses, such as `lua/results.lua`, about 10 s, like a full build.
- `page/` contains the hand-written JavaScript. A file there replaces the Lua module with the same path, such as `page/unicode/text_operations.js`. The others are about the DOM, which browsers handle themselves: text fields, scrolling, dialogs.
- `lua/web/browser.lua` has the types of what a browser provides, for Lua that only runs in a page, such as `lua/browser_client/program.lua`. `page/pdog/start.js` passes `window` to that.

## Output

One Lua file becomes one ES module with a source map, readable, with comments kept and types as JSDoc. The output of a file doesn't depend on which other files are compiled with it.

| Lua | JavaScript |
|---|---|
| module table, `require` | `export`, `import * as` |
| `C.__index = C`, `setmetatable({…}, C)` | `class`; the function that creates the object is the constructor; a local function that takes `self` is a `#private` method |
| interface declared as code, `local Clock = {} --: is_interface(Clock)` | `@typedef`; the table and its members aren't there |
| member of such an interface as a value, `clocks.Clock.get_time` | `Symbol.for("clock.Clock.get_time")`, type `symbol` |
| record | object with the same field names |
| `List(T)` | array, indexes shifted to start at 0. Indexes passed to functions still start at 1 |
| `Map(K, V)`, `Set(K)` | `Map`, `Set` |
| `Optional(T)`, tagged `OneOf` | `T \| undefined`, tagged union |
| several results | array, destructured by the caller |
| `a and b or c`, `a or b`, `x and x.f` | `?:`, `??` or `\|\|` depending on the type, `?.` |
| conditions on numbers and texts | `!== undefined`, because 0 and `""` are false in JavaScript |
| `%`, number to text | `mod`, `text` from `page/lua.js` where the native operators could differ |
| patterns | regular expressions; the pattern must be a literal |

A member of an interface only has to be a value of its own, for tables with metadata by member (types.md, "Interfaces"). `Symbol.for` gives the same symbol for the same key in every module, so no module has to export it: a page gets nothing of a declaration that it doesn't use, and one that uses a member gets that key. A member that is declared as that of another interface, `B.f = A.f`, has the key of that one. The interface itself can't be used as a value, and `type()` of a member is refused.

A table with metadata is an ordinary table: a module that the page has code for has it, whether or not anything there reads it.

Objects of the browser have the names that they have in JavaScript, and null becomes nil (`lua/annotated_lua/javascript/browser.lua`):

| Lua | JavaScript |
|---|---|
| `browser.Blob.new(parts, options)` | `new browser.Blob(parts, options)` |
| `browser.Element.of(e.target)` | `e.target` if it's `instanceof Element`, or else `undefined` |
| `document.listen.click(hear, options)`, `unlisten` | `document.addEventListener("click", hear, options)`, `removeEventListener`; each event has its own type |
| `bytes.put(i, v)`, `bytes.at(i)` for a typed array | `bytes[i] = v`, `bytes.at(i)`; indices count from 0, as in the browser |
| `promise["then"](done, failed)` | `promise.then(done, failed)`; there is no `await` |
| `storage.getItem(name)` | `storage.getItem(name) ?? undefined` |
| `local now = performance.now` | refused: a function of the browser needs its object |

### For other programs

What JavaScript itself provides has its types in the files of `lua/annotated_lua/javascript/provided.lua`: `lua/web/browser.lua` for browsers, `lua/vscode_extension/` for VS Code and Node. `thing.on.data(hear)` is Node's `thing.on("data", hear)`.
null becomes nil in what a field or a call gives, but not in what a callback gets.

A program that loads our code calls a function of it, such as `activate`. `lua/annotated_lua/to_js.lua entry=FILE:FUNCTION` makes `entry.js` for that (`lua/annotated_lua/javascript/entry.lua`): it imports the modules that the types of the function's first
parameter belong to, hands them over, and exports the function with the other parameters. So the Lua gets only what it is handed there, too. `bin/pdog start=annotated_lua.run extension.lua FILE` makes the extension for VS Code this way (types.md, "In an editor").

### Limits

**Unsupported constructs are compile errors** with a suggested alternative (`refusals.lua`): other metatables, `pcall`, varargs, coroutines, `goto`, custom iterators, `bit`, `%b` and `%f` patterns, most `string.format` directives, gaps in lists, and mutual recursion.

**The compiler never assumes that something can't happen.** The checker's inferred types only include what it saw, which may be incomplete. `proof.lua` therefore relies only on declared types and on all assignments, calls and returns that lead to a value.
If that isn't enough, the compiler emits code that is correct for every value, or refuses with a request to declare the type. Every decision about how a value is represented must ask the same proof: when one place decided and another assumed, the result was silently wrong.

### Text

Lua strings are bytes, JavaScript strings are UTF-16, so lengths and positions differ, and no type shows it. Code that runs in the page therefore can't use positions or lengths: `#text`, `:sub`, `:byte`, `:lower`, `<` and the position returned by `:find` are refused.
Use `unicode/text_operations` instead (`starts_with`, `lowercase_ascii`, `is_repetition_of`, `first_code_points`, `utf8_byte_count`). `table.sort` on texts uses `compare`, which sorts by code point like Lua.

### Differences that aren't detected

- The last digit of `math.sin` and `^`, and of very large or small numbers converted to text.
- `%d` with non-finite numbers or above 2^53; `math.max` and `math.min` with NaN or -0.
- Adding to a map in a function called while iterating over it.
- Assigning past the end of a list, if the checker can't see it.
- Mutual recursion through fields or parameters, which can overflow the stack.

## The page

The page first arrives as HTML that the program rendered with `ui.markup`. The script then takes over the existing elements (hydration). Both use the same compiled `ui.markup`, so they can't disagree, and typed text, focus and scroll position are kept.

This part is in `lua/in_page`: `dom_renderer.lua` passes on events, `dom_update.lua` updates the DOM to match `ui.markup`, `table_rows.lua` handles large tables, `planes.lua` planes, `menus.lua` menus. `fragment_visibility.lua` works around a Firefox bug where the page isn't redrawn after a list gets shorter, and `viewport.lua` keeps the scroll position when the header changes height. `page/native.js` has what Lua has no words for: positions in UTF-16, and functions that only some browsers have. Colored, numbered and completed text in fields, and the plates of their tokens (`colored.js`, `edited.js`, `helped.js`, `tokened.js`), is JavaScript, as it's all about such positions.

In the page run the views, looks, selection, lists and menus. Data, files, history and sorting stay with the program. The song example is 188 KB with comments, 51 KB compressed.

## JavaScript written by hand

A file under `page/` with the path of a Lua module replaces that module in a page. The type checker checks whoever requires the module against the Lua file, and the compiler compiles them by it (`plan.lua`); the page then runs the other file. `lua/annotated_lua/javascript/stands_in.lua` holds the second to the first, whenever a page is made: in `lua/annotated_lua/all.lua` and in every build, with the repository's LuaJIT alone. A mismatch is an error like one of the compiler, at its place in the JavaScript, with the places in the Lua that use what is missing.

The rule: what a use can reach has to be there.

| Of the Lua module | The JavaScript has to have | Why so much |
|---|---|---|
| a field that compiled code reads, such as `fields.version` | an export of that name | nothing else can reach one: a module is no value (`refusals.lua`) |
| a class, such as `fields.Field` | the class with every field and method of the Lua class | an object can get anywhere, also through a declared type that has only some of its fields |
| a field of such a class whose type is a class that the page has no code for, such as `field.on`, a `text.edit` | an object that is written there, or one of a class of the same file, with every member that compiled code uses of that class | see below |
| a field that is never nil | a value: not `undefined`, and not declared without one | |
| a type that compiled code names, such as `json.Null` | a `@typedef` or a class of that name | only TypeScript reads these |

Where both have a function, it names as many parameters, also the constructor of a class and the function that makes its objects in Lua: more arguments than that are dropped without a word, and fewer are parameters that no checked caller gives. A parameter that isn't used is written with `_` before its name.

`lua/annotated_lua/javascript/by_hand.lua` reads the JavaScript without running it: the exports of the file, the parameters of functions, the methods and fields of classes (also those that a method sets with `this.name =`), the members of an object that is written out, and the `@typedef`s. It never guesses: where it can't read something, that's an error that says so.

**What isn't compared**, as the text of the JavaScript doesn't say it and only a type checker for JavaScript could: what a function does with its parameters and what it returns, and the type of any value. TypeScript does that for the page as a whole, when somebody runs it (below); the JSDoc types in `page/` are for it.

**What is weaker than it should be.** Where the Lua has an object of a class that the page has no code for, the JavaScript would have to have all of that class, by the rule: for `field.on` that is all of `text.edit`, which works in bytes and so can't be compiled, and of which a page needs a twelfth. So it's held to what compiled code uses of that class by name (`asked.lua`): `field.on.caret`. A use through a declared type that such an object is given as, and that isn't its class, isn't seen. `docs/questions.md`, "JavaScript written by hand", has what would end this.

**Classes that nothing stands for.** Compiled code also uses members of classes that the page has no code for and that no replaced module gives out: `draw.display_list`'s DisplayList (`round_rect`, `stroke`, `shape`, `filtered_group`) and `ui.attached_popup`'s AttachedPopup (`close`, `popup`, `window`). `page/drawings/svg_display_list.js` stands for the first without having its path (it has all of these but `filtered_group`), and nothing says so where this could read it. They aren't checked.

## The line

The line connects the page to the program's data over a WebSocket. It was built for the song example and only carries records of functions. Its replacement for the real interfaces is `web.codec` and `lua/browser_client/resource_requests.lua`, described in interfaces.md, "From elsewhere". `lua/web/shared_object_server.lua` and `page/line.js` are the two sides.

In a window, the UI calls the data objects directly. In a page, it calls proxies of the same type, which `bin/pdog start=annotated_lua.run page.lua … handed=FILE:TYPE` generates, together with the checked Lua module for the other side. The type determines the kind of each function:

| Kind | Signature | In the page |
|---|---|---|
| read | returns one value, with `{ discriminator = "waiting" }` as a possible case | returns what is there, or `waiting`; the view is updated when the value arrives or changes |
| ask | last parameter is a callback with one value | answered later; meanwhile further input waits, so the order of keys stays right |
| change | returns nothing; optional last parameter is a callback with `done`, `refused` (with `why`) or `unknown` | sent; the callback is called exactly once |

- Anything else is refused at build time. So a view can't forget the `waiting` case, even though it never occurs in a window.
- In a window a change ends before the call returns, in a page afterwards. Don't rely on the order.
- Long operations should end the change when they have started, and report progress through a read. A change that never ends is reported as `refused` after 60 s.
- A result may only depend on the arguments and the data, not on earlier calls. Pass a search text as an argument.
- Anything that depends on time must call `wrote` when it changes.
- Without a connection, existing values can still be read, and changes are refused immediately.

### Messages

Each WebSocket text frame is a JSON list of entries that are applied together. `[]` is a keep-alive.

| From the page | |
|---|---|
| `["hello", stamp, page, known, sent]` | first entry. `stamp`: version of the page's program. `page`: random 128-bit ID of this page load. `known`: last change whose result has arrived. `sent`: last change sent |
| `["read", r, thing, name, arguments]` | subscribe; `r` counts from 1 per connection |
| `["drop", [r, …]]` | unsubscribe |
| `["ask", q, thing, name, arguments]` | `q` counts from 1 per connection |
| `["change", n, thing, name, arguments]` | `n` counts from 1 per `page`, across connections |
| `["known", n]` | all results up to `n` have arrived |

| From the program | |
|---|---|
| `["hello", last]` | last change processed for this page, or `null` if unknown |
| `["value", r, value]` | the first value, and each new one |
| `["answer", q, value]` | |
| `["done", n]`, `["refused", n, reason]`, `["unknown", n]` | exactly one per change. `unknown`: it may or may not have been made. Never sent before the values it changed |
| `["failed", "read" or "ask", number]` | the function raised an error; details are only in the program's log, because they can contain paths |

**Values** are encoded by type: a missing field is left out, `List` and `Set` are lists, `Map` is a list of pairs, and a `OneOf` must be distinguishable by kind or by a tag. Text must be valid UTF-8 and numbers finite. Functions and class instances can't be sent. Only declared fields are sent.

**Reconnecting.** The page connects again at once if the connection had lasted 10 s, otherwise after 1, 2, 4, … up to 30 s. It subscribes again and resends the changes after `last` with their old numbers, so nothing is done twice. If `last` is `null`, it's unknown whether they were done: the page doesn't resend them, reports `unknown`, and
starts with a new `page`. A program that passes `records` stores the numbers, so this also works after a restart.

**Limits:** 4096 reads, 64 unfinished changes and 32 unanswered questions per page; 16 pages per device; 4 MB per message; JSON nesting of 32. When more than 64 KB are waiting to be sent, only the newest value of each read is kept. A keep-alive is sent after 15 s of silence; the program closes the connection after 45 s of silence, the page after 35 s.

**Close codes:** 4000 invalid message, 4001 device not authorized, 4002 the same page has connected again, 4003 the page is outdated and reloads once, 1001 the program is exiting.

### Security

- Whoever holds the device controls the page's code. It can call every function of every object it was given, at any time and with any arguments, even if no button does. **To grant less, pass an object with fewer functions.**
- Each device gets its own objects from `things(device)`, so functions don't take a device as a parameter.
- Every message is checked against the declared types, and the first error closes the connection. What the values mean, such as whether a song exists, is up to the object.
- Authorization is checked for every entry, so removing a device takes effect immediately, even within a message.

## Tests

`lua/annotated_lua/javascript/tests/` is the compiler's guard against regressions. `bin/pdog start=annotated_lua.run javascript/tests/all.lua` runs it, by hand after a change to the compiler. `lua/annotated_lua/all.lua` and `lua/annotated_lua/page.lua` don't run it and need neither Node nor TypeScript: a build doesn't depend on it. It skips tools that aren't installed and says which. It finds them in the environment: `node` and `tsc` on `PATH`, the browsers in `CHROMIUM` and `FIREFOX` or else on `PATH`. `flake.nix` declares them (Node 24, TypeScript 7, Chromium, Firefox) and `flake.lock` pins them: `nix develop --command bin/pdog start=annotated_lua.run javascript/tests/all.lua` runs it with them, and `.envrc` loads the same shell for whoever has nix-direnv. It runs the same programs in LuaJIT, Node and browsers and compares the output. `pairs` runs in random order, to find code that depends on it.

- `forms.lua` combines every kind of value with every way it can reach every use. This finds errors that random functions don't.
- `random.lua` writes random typed modules, made so that the two languages would differ if the compiler were careless; what they say has to be the same in LuaJIT and Node.
- `page/` there has five programs that drive the UI's modules with random steps and say what happened. They have to say the same in LuaJIT, Node, Chromium and Firefox, compiled one file for each module and all in one file. `apart` keeps the browsers from the folders, the screen and the network of whoever runs it.
- TypeScript (`tsc` with `tsconfig.json` there: strict, and more) checks the page as `lua/annotated_lua/page.lua` makes it, and the random modules. An error there is a compiler bug or a missing type declaration. Without `tsc` this part is skipped. **It fails today** (below).
- Each refusal has an example that triggers it, and one that follows its advice and must compile.
- `maps.mjs` follows each place of a source map and expects the name there in the Lua, unless the compiler made the name.
- `mistakes.mjs` plants errors in the compiler to see whether the tests notice. `unnoticed.txt` lists those that weren't and for which no program with a different result is known.

It was removed with the other tests on December 28, 2026 and restored the same day from 04d9584b. Changed in it: the five programs lie in its folder now (they were `tests/page/`), `tests/apart` is `lua/pdog_tests/apart.lua`, and `lua/pdog_tests/by_hand/line_test.lua` runs the two programs that test the line (`data/tests/page/line_cases.mjs`, `line_random.mjs`): `nix develop --command bin/luajit lua/pdog_tests/all.lua line`. Nothing runs TypeScript over a page that has a `handed.js`.

What it said as it stood, on the tree of that day (the compiler was the same as at 04d9584b and the page's sources but for a few lines, so it will have said this before it was removed, too; that wasn't run):

- Three refusals had no example: `browser_function`, `module_function`, `part_of_list`. `written.lua` has one for each now, with what its help leads to.
- `maps.mjs` named 115 of 62,222 names as leading to the wrong place. They were of five kinds, each a name that the Lua doesn't have at that place: the helper `instance` of `page/lua.js` (57), `value` that the compiler makes for a value that is used twice (45), the helper `text` where it is called `text2` (10), a local that the file also gives out under another name (2), and a variable called `now`, which it took for one of the compiler's (1). Some places of each kind were read, and the map was right there. `maps.mjs` knows these kinds now.
- Everything else passed.

With that, the whole of it passes: 614 and 67 checks of messages, 30 of `one.lua`, 2,170 pieces of `forms.lua` compared (2,488 more are refused, which its lists allow), 40 random modules, 244,302 lines of the five programs the same in LuaJIT and Node, and the same in Chromium 158 and Firefox 160, 115,138 places of the maps. It takes about a minute on four cores.

A sample of six planted mistakes (`mistakes.mjs 1 6`, four minutes with two copies at a time) then named three that nothing notices and that `unnoticed.txt` doesn't have: two in `handed.lua` (lines 50 and 705: with the second, a reading that takes nothing no longer counts what it is given), whose readings only the tests of the line run (`lua/pdog_tests/by_hand/line_test.lua`, not tried with these mistakes), and one in `compile.lua` (line 35), for a required file that can't be parsed. They aren't in `unnoticed.txt`, as they aren't without effect: no test in `lua/annotated_lua/javascript/tests/` covers them.

**TypeScript fails.** The runs above had no `tsc`. It ran on December 28, 2026 (TypeScript 7.0.2, without browsers): 573 errors in the page as `lua/annotated_lua/page.lua` makes it, and errors in all 40 random modules (about 2,400), so "the whole of it passes" holds only for the parts without TypeScript. Nothing was changed for it yet.
