# Compiling Lua to JavaScript

`lua/annotated_lua/javascript/` compiles the Lua of a web page to JavaScript, so the page runs the same UI code as a window. It responds to input without waiting for the network, and only data is transferred. The type checker supplies the types that this needs.

- `bin/pdog start=annotated_lua.run page.lua DIR [handed=FILE:TYPE] [one=FILE.js] [FILE.lua]...` compiles the modules that a page uses. `lua/annotated_lua/to_js.lua` is the command-line compiler, `lua/annotated_lua/javascript/compile.lua` the module.
- `lua/annotated_lua/all.lua` compiles, without writing output, what the hand-written JavaScript in `page/` imports, the `*_codec.lua` modules and the VS Code extension. So an unsupported construct in them is an error there too.
- `lua/browser_client/` is the part of the page that only runs in a browser. `page/` is the hand-written JavaScript: `page/native.js` has what Lua can't express, such as positions in UTF-16 and functions that only some browsers have.
- `lua/browser_client/dom_update.lua` takes over elements that arrived as HTML from `ui.page`. The app's own page arrives with only a loading message.

## Output

One Lua file becomes one ES module with a source map: readable, with comments kept and types as JSDoc. The output for a file doesn't depend on which other files are compiled with it.

| Lua | JavaScript |
|---|---|
| module table, `require` | `export`, `import * as` |
| `C.__index = C`, `setmetatable({…}, C)` | `class`; the function that creates the object is the constructor; a local function that takes `self` is a `#private` method |
| interface declared as code, `local Clock = {} --: is_interface(Clock)` | `@typedef`; the table and its members aren't there |
| member of such an interface as a value, `clocks.Clock.get_time` | `Symbol.for("clock.Clock.get_time")`, type `symbol` |
| record | object with the same field names |
| `List(T)` | array with indexes from 0. Indexes passed to functions still start at 1 |
| `Map(K, V)`, `Set(K)` | `Map`, `Set` |
| `Optional(T)`, tagged `OneOf` | `T \| undefined`, tagged union |
| several results | array, destructured by the caller |
| `a and b or c`, `a or b`, `x and x.f` | `?:`, `??` or `\|\|` depending on the type, `?.` |
| conditions on numbers and strings | `!== undefined`, because 0 and `""` are false in JavaScript |
| `%`, number to string | `mod` and `text` from `page/lua.js` where the native operators could differ |
| patterns | regular expressions; the pattern must be a literal |

A member of an interface only has to be a value of its own, for tables with metadata by member (types.md, "Interfaces"). `Symbol.for` gives the same symbol for the same key in every module, so no module has to export it: a page gets nothing of a declaration that it doesn't use, and one that uses a member gets that key. A member that is declared as that of another interface, `B.f = A.f`, has the key of that one. The interface itself can't be used as a value, and `type()` of a member is refused.

A table with metadata is an ordinary table: a module that the page has code for has it, whether or not anything there reads it.

Browser objects keep their JavaScript names. `lua/web/browser.lua` declares their types and says how uses such as `Class.new(...)` and `node.listen.click(...)` are compiled. `null` becomes `nil` in a field that is read and in the result of a call, but not in the arguments of a callback.

### Node and VS Code

`lua/annotated_lua/javascript/provided.lua` lists the files that declare what a JavaScript environment provides: the browser, Node and VS Code.

A program that loads our code calls a function in it, such as `activate`. `to_js.lua entry=FILE:FUNCTION` generates `entry.js` for that (`javascript/entry.lua`): it imports the modules that the types of the function's first parameter belong to, passes them in, and exports the function with the other parameters. So the Lua gets only what it is handed. `bin/pdog start=annotated_lua.run extension.lua FILE` builds the VS Code extension this way (types.md, "In an editor").

### Limits

An unsupported construct is a compile error that suggests an alternative (`javascript/refusals.lua`).

**The compiler must not assume that something can't happen.** The checker's inferred types only include what it saw, which may be incomplete. `javascript/proof.lua` therefore relies only on declared types and on all the assignments, calls and returns that lead to a value. If that isn't enough, the compiler emits code that is correct for every value, or refuses and asks for a type. Every decision about how a value is represented must ask this one proof: when one place decided and another assumed, the output was silently wrong.

### Strings

Lua strings are bytes and JavaScript strings are UTF-16, so lengths and positions differ, and no type shows it. Code that runs in a page therefore can't use them. Use `lua/unicode/text_operations.lua`.

### Differences that aren't detected

- The last digit of `math.sin` and `^`, and of very large or small numbers converted to strings.
- `%d` with non-finite numbers or above 2^53; `math.max` and `math.min` with NaN or -0.
- Adding to a map in a function that is called while iterating over it.
- Assigning past the end of a list, if the checker can't see it.
- Mutual recursion through fields or parameters, which can overflow the stack.

## JavaScript written by hand

A file in `page/` with the path of a Lua module replaces that module in a page. Code that requires the module is still type-checked and compiled against the Lua file. So the JavaScript has to provide everything that compiled code can reach, with the same number of parameters; write `_` before the name of an unused one. `javascript/stands_in.lua` checks this in every build and in `all.lua`, and `javascript/by_hand.lua` reads the JavaScript for it without running it. Both headers have the details.

Only TypeScript checks what the functions do and the types of values (the JSDoc in `page/` is for it), and no build runs TypeScript.

The check is weaker in two places:

- Where the Lua has an object of a class that the page has no compiled code for, such as the `text.edit` of a field, the JavaScript only needs the members that compiled code uses by name (`javascript/asked.lua`). A use through a declared type that isn't that class isn't seen.
- A JavaScript class that takes the place of a Lua class in a module with another path isn't checked, because nothing says which class it replaces. An example is `page/drawings/svg_display_list.js` for the `DisplayList` of `draw.display_list`.

## WebSocket protocol for calling shared objects

With this protocol a page calls functions of objects on the computer. The code calls it "the line": `lua/web/shared_object_server.lua` and `page/line.js`. **The app doesn't use it.** The app's pages use `web.codec` and `lua/browser_client/resource_requests.lua` (interfaces.md, "From elsewhere"). It is used by builds with `handed=FILE:TYPE` and by tests in `lua/pdog_tests/`.

In such a build the UI calls proxies with the same type as the objects. `handed=` generates them, together with the Lua module for the computer. The type of each function determines what it does in the page:

| Kind | Signature | In the page |
|---|---|---|
| read | returns one value, whose type includes `{ discriminator = "waiting" }` | returns what is there, or `waiting`; the view is updated when the value arrives or changes |
| ask | the last parameter is a callback that takes one value | answered later |
| change | returns nothing; an optional last parameter is a callback that takes `done`, `refused` (with `why`) or `unknown` | sent; the callback is called exactly once |

- Anything else is refused at build time. So a view can't forget the `waiting` case, even though it never occurs in a window.
- A change ends before the call returns in a window, and afterwards in a page. Don't rely on the order.
- A change that takes long should end when the work has started, and report progress through a read. One that runs for 60 s is reported as `unknown`, unless `has_running_changes` says that it is still running.
- A result may depend only on the arguments and the data, not on earlier calls. Pass a search string as an argument.
- A value that depends on time must record a change (`object_store.change_tracking`) when it changes.
- Without a connection, values that are already there can still be read.

Security:

- Whoever holds the device controls the page's code, and can call every function of every object it was given, at any time and with any arguments. To grant less, pass an object with fewer functions.
- `create_shared_objects(device_id)` makes the objects of each device, so functions don't take a device as a parameter.
- Every message is checked against the declared types. What the values mean, such as whether a song exists, is for the object to check.

### WebSocket messages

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
| `["hello", last]` | last change started for this page, or `null` if unknown |
| `["value", r, value]` | the first value, and each new one |
| `["answer", q, value]` | |
| `["done", n]`, `["refused", n, reason]`, `["unknown", n]` | exactly one per change. `unknown`: it may or may not have been made. Never sent before the values that it changed |
| `["failed", "read" or "ask", number]` | the function raised an error. Details are only in the program's log, because they can contain paths |

Values are encoded by type: a missing field is left out, `List` and `Set` are lists, `Map` is a list of pairs, and the cases of a `OneOf` must be distinguishable by kind or by a tag. Strings must be valid UTF-8 and numbers finite. Functions and class instances can't be sent. Only declared fields are sent.

After reconnecting, the page resends the changes after `last` with their old numbers, so none is made twice. With `null` it doesn't resend them and reports `unknown`. With a `page_state_store` this also works after the program restarts.

## Tests

The compiler's tests are run by hand after a change to it, on Linux. Builds and `all.lua` don't need them, Node or TypeScript.

```sh
nix develop --command bin/pdog start=annotated_lua.run javascript/tests/all.lua
nix develop --command bin/luajit lua/pdog_tests/all.lua line   # tests of the WebSocket protocol above
```

The first compares the compiled output in Node, Chromium and Firefox with LuaJIT and runs TypeScript (`data/tests/annotated_lua/javascript/tsconfig.json`) over it. Without a tool it skips that part and says so. `data/tests/annotated_lua/javascript/mistakes.mjs` plants errors in the compiler to see whether the tests notice.

**TypeScript fails.** When last run (December 28, 2026, TypeScript 7.0.2) it found 573 errors in the page and errors in all 40 random modules. Nothing was changed for it then. TypeScript also isn't run over a page that has a `handed.js`.
