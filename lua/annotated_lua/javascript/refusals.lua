-- The compile errors for Lua constructs that can't run in a page. Each function returns a message and a help text.
-- They are for readers who know Lua but not the compiler.
local refusals = {}

local ON_COMPUTER = "or move this code to the computer side"

function refusals.text_length()
	return "string lengths differ between Lua and JavaScript",
		"to test for an empty string, compare with \"\", " .. ON_COMPUTER
end
--: is_function(refusals.text_length, {}, { String, String })
local TEXT = {
	sub = "to test how a string starts, use texts.starts(text, beginning)",
	lower = "to ignore the case of A to Z, use texts.fold(text) on both sides",
	upper = "to ignore the case of A to Z, use texts.fold(text) on both sides; it returns lowercase",
	rep = "to test whether a string is a repeated part, use texts.repeats(text, part); a constant count also works",
}
function refusals.text_function(name)
	return "string." .. name .. " counts bytes, but JavaScript strings don't", (TEXT[name] and TEXT[name] or "use unicode/texts") .. ", "
		.. ON_COMPUTER
end
function refusals.text_position()
	return "string positions differ between Lua and JavaScript",
		"use only whether there is a match: if text:find(pattern) then"
end
--: is_function(refusals.text_position, {}, { String, String })
function refusals.pattern(why)
	return "unsupported in patterns: " .. why, "use a different pattern, " .. ON_COMPUTER
end
function refusals.computed_pattern()
	return "the pattern must be a string literal in the call", "to search for plain text, use text:find(part, 1, true)"
end
--: is_function(refusals.computed_pattern, {}, { String, String })
function refusals.captures()
	return "the pattern has fewer captures than the loop has variables", "put '(...)' around each part that you need"
end
--: is_function(refusals.captures, {}, { String, String })
function refusals.replacement()
	return "unsupported replacement in 'gsub'", "use a string literal as the replacement"
end
--: is_function(refusals.replacement, {}, { String, String })
function refusals.count_of_gsub()
	return "'gsub' returns a second value here", "add parentheses to keep only the first: (text:gsub(pattern, replacement))"
end
--: is_function(refusals.count_of_gsub, {}, { String, String })
function refusals.format(what)
	return "unsupported format '" .. what .. "'", "use %d, %02d or %s"
end
function refusals.to_text()
	return "this value may be a table or a function, or its type is unknown", "convert it explicitly, or declare its type: --: is(name, String)"
end
--: is_function(refusals.to_text, {}, { String, String })

function refusals.unknown_order()
	return "can't tell whether this compares numbers or strings", "declare their type: --: is(name, String)"
end
--: is_function(refusals.unknown_order, {}, { String, String })
function refusals.read_late(name)
	return "a function called after '" .. name .. "' is read changes it, and Lua doesn't define which value is used",
		"store the result of the call or '" .. name .. "' in a local first"
end
function refusals.changed_length(name)
	return "the function called here may change the length of '" .. name .. "' and return nil", "store the result in a local first: local item = f()"
end
function refusals.added_in_loop(name)
	return "adding to '" .. name .. "' while 'pairs' iterates over it: the loop may or may not visit the new item",
		"collect new items in another table and add them after the loop"
end
function refusals.unknown_results()
	return "the number of values that this function returns is unknown", "declare its type: --: is(name, Function({}, { String }))"
end
--: is_function(refusals.unknown_results, {}, { String, String })
function refusals.unknown_table()
	return "can't tell what kind of table this is", "declare its type: --: is(name, List(String))"
end
--: is_function(refusals.unknown_table, {}, { String, String })
function refusals.keyed_list()
	return "a table with keys is used as a list", "if it should have keys, declare its type: --: is(name, Map(Number, String))"
end
--: is_function(refusals.keyed_list, {}, { String, String })
function refusals.without_key()
	return "an item without a key in a table with keys", "add its key: { [1] = value }"
end
--: is_function(refusals.without_key, {}, { String, String })
function refusals.two_tables()
	return "a table with both list items and named fields", "split it into two tables"
end
--: is_function(refusals.two_tables, {}, { String, String })
function refusals.twice(op)
	return "JavaScript would have to evaluate this expression twice", "store it in a local before this line and use the local with '" .. op
		.. "'"
end
function refusals.item_twice()
	return "this item was already tested or set, and is read again here",
		"store it in a local first, and test and use the local: local item = list[i]"
end
--: is_function(refusals.item_twice, {}, { String, String })

function refusals.gap()
	return "nil inside a list", "to remove an item, use table.remove(list, i)"
end
--: is_function(refusals.gap, {}, { String, String })
function refusals.maybe_apart()
	return "this index may be past the end of the list, which would leave a gap",
		"to append, use list[#list + 1] = value; if gaps are intended, declare the type: --: is(name, Map(Number, String))"
end
--: is_function(refusals.maybe_apart, {}, { String, String })
function refusals.maybe_gap()
	return "this may store nil in a list", "check the value for nil first"
end
--: is_function(refusals.maybe_gap, {}, { String, String })
function refusals.iterator()
	return "only 'ipairs', 'pairs' and 'gmatch' are supported in 'for ... in' loops", "collect the items in a list first"
end
--: is_function(refusals.iterator, {}, { String, String })
function refusals.step()
	return "the step of a 'for' loop must be a number literal", "use 'while'"
end
--: is_function(refusals.step, {}, { String, String })

function refusals.class_inside()
	return "a class defined inside a function", "define it at the top level of the file"
end
--: is_function(refusals.class_inside, {}, { String, String })
function refusals.class_field(name)
	return "a field on the class itself", "use a local variable of the file for '" .. name .. "'"
end
function refusals.only_nil(name)
	return "the type of the field '" .. name .. "' is unknown, because it's only set to nil", "declare its type: local " .. name
		.. " = nil --: is(" .. name .. ", Optional(Number)), and { " .. name .. " = " .. name .. " }"
end
function refusals.method_value(name)
	return "a method used as a value without its object", "wrap it in a function with the same parameters: function() return object:" .. name .. "() end"
end
function refusals.browser_function(name)
	return "a function of the browser used as a value without its object", "wrap it in a function: function(...) return object." .. name .. "(...) end"
end
function refusals.self_set()
	return "assignment to 'self'", "use a local with another name"
end
--: is_function(refusals.self_set, {}, { String, String })
function refusals.constructor_value()
	return "a constructor used as a value", "wrap it in a function"
end
--: is_function(refusals.constructor_value, {}, { String, String })
function refusals.class_function(name)
	return "'" .. name .. "' belongs to the class, but is read from an instance", "read it from the class: Class." .. name
end
function refusals.method_call(name)
	return "'" .. name .. "' is called with ':', but may not be a method", "pass the object explicitly: object." .. name .. "(object, ...)"
end
function refusals.module_value()
	return "a module used as a value", "use its fields: module.name"
end
--: is_function(refusals.module_value, {}, { String, String })
function refusals.module_field()
	return "a module field may only be set once, at the top level of its file", "use a local variable of the file"
end
--: is_function(refusals.module_field, {}, { String, String })
function refusals.begun_filled(name)
	return "a module or class must start as an empty table", "start with 'local " .. name .. " = {}' and assign each field after it"
end
function refusals.module_result()
	return "a file must return a table, a class or a function", "end the file with: return M"
end
--: is_function(refusals.module_result, {}, { String, String })
function refusals.module_function()
	return "a file that returns a function by its name", "return the function itself: return function(...) ... end"
end
--: is_function(refusals.module_function, {}, { String, String })
function refusals.part_of_list()
	return "'table.concat' of only a part of a list", "make a list that has only that part"
end
--: is_function(refusals.part_of_list, {}, { String, String })
function refusals.define_here()
	return "a function can't be defined as a field here", "define it in the table constructor: { name = function() ... end }"
end
--: is_function(refusals.define_here, {}, { String, String })
function refusals.require_here()
	return "'require' must be at the top of the file", "move it there: local name = require(\"name\")"
end
--: is_function(refusals.require_here, {}, { String, String })

function refusals.endless(name)
	return "mutually recursive tail calls through '" .. name .. "' would overflow the JavaScript stack after some thousand calls", "use a loop"
end
function refusals.captured_parameter(name)
	return "this function has a tail call to itself, and an inner function captures its parameter '" .. name .. "'", "use a loop"
end

function refusals.stale(name)
	return "TypeScript doesn't recognize that an earlier call can change '" .. name .. "'",
		"split this into two statements, and start the second with 'local now = " .. name .. "'"
end
function refusals.error_level()
	return "'error' without level 0 adds the Lua file and line to the message", "use error(message, 0)"
end
--: is_function(refusals.error_level, {}, { String, String })
function refusals.assert_message()
	return "the message of 'assert' contains a function call", "test with 'if' and call error(message, 0)"
end
--: is_function(refusals.assert_message, {}, { String, String })
local LIBRARY = {
	tonumber = "keep the number where the string is created, " .. ON_COMPUTER,
	type = "compare the result directly: type(x) == \"string\"",
	next = "only next(map) == nil is supported",
	unpack = "use it only as the last argument of a call: f(unpack(list))",
}
function refusals.library(name)
	return "'" .. name .. "' isn't available in a page", LIBRARY[name] or "pass in a function that does this as a parameter"
end
function refusals.library_value(name)
	return "the library function '" .. name .. "' used as a value", "wrap it in a function"
end

function refusals.syntax(what)
	return what .. " isn't supported in a page", ({ ["goto"] = "use a loop, or a function with 'return'",
		["'...'"] = "take a list as a parameter", ["a number with LL, ULL or i"] = "use an ordinary number",
		["'?.'"] = "use 'and'" })[what] or "rewrite it without this"
end
function refusals.bytes()
	return "a string that isn't valid UTF-8", "write characters as \"\\u{...}\", or keep the string on the computer side"
end
--: is_function(refusals.bytes, {}, { String, String })
function refusals.inner(what)
	return "internal compiler error: " .. what, "this is a bug in lua/annotated_lua/javascript; please report it"
end

return refusals
