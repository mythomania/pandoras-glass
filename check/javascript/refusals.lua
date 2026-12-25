-- What code that runs in a page can't do, and what to write instead. Each gives a message and a help.
-- The words are for somebody who writes Lua and doesn't know the compiler.
local refusals = {}

local ON_COMPUTER = "or do it on the computer, not in the page"

function refusals.text_length()
	return "the length of a text differs between Lua and JavaScript",
		"compare with \"\" to see whether it is empty, " .. ON_COMPUTER
end
local TEXT = {
	sub = "texts.starts(text, beginning) tells how it begins",
	lower = "texts.fold(text) does it for A to Z, on both sides",
	upper = "texts.fold(text) gives small letters, on both sides",
	rep = "texts.repeats(text, part) tells whether it is part again and again; a number written there works too",
}
function refusals.text_function(name)
	return "string." .. name .. " counts bytes, and JavaScript doesn't", (TEXT[name] and TEXT[name] or "use unicode/texts") .. ", "
		.. ON_COMPUTER
end
function refusals.text_position()
	return "a position in a text differs between Lua and JavaScript",
		"use only whether it is found, as in: if text:find(pattern) then"
end
function refusals.pattern(why)
	return "JavaScript has no pattern with " .. why, "write another pattern, " .. ON_COMPUTER
end
function refusals.computed_pattern()
	return "a pattern has to be written in the call", "for a text to look for: text:find(part, 1, true)"
end
function refusals.captures()
	return "the pattern has fewer '(...)' than this loop takes", "write '(...)' around each part that is wanted"
end
function refusals.replacement()
	return "'gsub' with this replacement", "write the replacement as a text in the call"
end
function refusals.count_of_gsub()
	return "'gsub' gives a second value here", "put parentheses around it: (text:gsub(pattern, replacement))"
end
function refusals.format(what)
	return "the format '" .. what .. "'", "%d, %02d and %s work"
end
function refusals.format_number()
	return "'%s' with a number, which Lua and JavaScript write differently", "use %d for a whole number"
end
function refusals.number_in_text()
	return "Lua and JavaScript write this number differently if it isn't whole", "for a whole number: (\"%d\"):format(n)"
end
function refusals.to_text()
	return "'tostring' of something that can be more than a text, a whole number or a boolean",
		"for a whole number: (\"%d\"):format(n)"
end

function refusals.unknown_order()
	return "it isn't known whether these are numbers or texts", "write their type: --: is(name, String)"
end
function refusals.read_late(name)
	return "what is called after '" .. name .. "' changes it, and Lua doesn't say which value counts",
		"put the call or '" .. name .. "' into a local first"
end
function refusals.changed_length(name)
	return "what is called here may change how long '" .. name .. "' is, and give nil", "put it into a local first: local item = f()"
end
function refusals.added_in_loop(name)
	return "what is added to '" .. name .. "' while 'pairs' goes through it may come up in the loop or not",
		"collect it in another table, and add it after the loop"
end
function refusals.unknown_results()
	return "it isn't known how many values this function gives", "write its type: --: is(name, Function({}, { String }))"
end
function refusals.unknown_table()
	return "it isn't known what kind of table this is", "write its type: --: is(name, List(String))"
end
function refusals.keyed_list()
	return "a table with keys where a list is meant", "for a table with keys write its type: --: is(name, Map(Number, String))"
end
function refusals.without_key()
	return "an item without a key where a table with keys is meant", "write its key: { [1] = value }"
end
function refusals.two_tables()
	return "a table that is a list and has names, too", "make it two tables"
end
function refusals.twice(op)
	return "this value is needed twice in JavaScript, to test it and to give it", "put it in a local before this line, and write '" .. op
		.. "' with that"
end
function refusals.item_twice()
	return "this item was tested or set further up, and is read again",
		"put the value in a local before that, and test and use the local: local item = list[i]"
end

function refusals.gap()
	return "nil in the middle of a list", "table.remove(list, i) takes an item out"
end
function refusals.maybe_apart()
	return "this may be past the end of the list, and leave a gap",
		"add at the end: list[#list + 1] = value; or, if it has gaps: --: is(name, Map(Number, String))"
end
function refusals.maybe_gap()
	return "this may put nil into a list", "test the value first"
end
function refusals.iterator()
	return "a loop over something else than 'ipairs', 'pairs' and 'gmatch'", "collect the items in a list first"
end
function refusals.step()
	return "the step of this loop isn't a number that is written there", "use 'while'"
end

function refusals.class_inside()
	return "a class in a function", "write it at the top of the file"
end
function refusals.class_field(name)
	return "a field of the class itself", "use a local of the file for '" .. name .. "'"
end
function refusals.only_nil(name)
	return "it isn't known what the field '" .. name .. "' can hold besides nil", "write its type: local " .. name
		.. " = nil --: is(" .. name .. ", Optional(Number)), and { " .. name .. " = " .. name .. " }"
end
function refusals.method_value(name)
	return "a method without its object", "write a function around it, with the parameters it has: function() return object:" .. name .. "() end"
end
function refusals.self_set()
	return "'self' is assigned", "use a local with another name"
end
function refusals.constructor_value()
	return "a function that makes objects, as a value", "write a function around it"
end
function refusals.class_function(name)
	return "'" .. name .. "' of the class, read from an object of it", "write the class itself: Class." .. name
end
function refusals.method_call(name)
	return "'" .. name .. "' is called with ':', and isn't surely a function that is written so", "write it as object." .. name .. "(object, ...)"
end
function refusals.module_value()
	return "a module as a value", "use its fields: module.name"
end
function refusals.module_field()
	return "a field of a module that is set anywhere but at the top of its file, once", "use a local of the file"
end
function refusals.begun_filled(name)
	return "a module or class that doesn't begin as {}", "begin with 'local " .. name .. " = {}' and assign each field after it"
end
function refusals.module_result()
	return "a file that returns something else than a table, a class or a function", "end the file with: return M"
end
function refusals.define_here()
	return "a function that is defined as a field here", "write it in the table: { name = function() ... end }"
end
function refusals.require_here()
	return "'require' in the middle of the code", "write it at the top: local name = require(\"name\")"
end

function refusals.endless(name)
	return "functions that call each other in a circle, by way of '" .. name .. "'. After some thousand calls JavaScript gives up", "write a loop"
end
function refusals.captured_parameter(name)
	return "this function calls itself as the last thing it does, and a function in it uses '" .. name .. "'", "write a loop"
end

function refusals.stale(name)
	return "TypeScript doesn't see that what is called before it can change '" .. name .. "'",
		"make two statements of it, the second with 'local now = " .. name .. "'"
end
function refusals.error_level()
	return "'error' without 0 puts the line of the Lua file into the message", "write error(message, 0)"
end
function refusals.assert_message()
	return "a message of 'assert' that calls something", "test it with 'if', and call error(message, 0)"
end
local LIBRARY = {
	tonumber = "keep the number itself where the text comes from, " .. ON_COMPUTER,
	type = "compare it directly: type(x) == \"string\"",
	next = "write next(map) == nil",
	unpack = "put it last in a call: f(unpack(list))",
}
function refusals.library(name)
	return "'" .. name .. "' isn't there in a page", LIBRARY[name] or "hand in what does it, as another parameter"
end
function refusals.library_value(name)
	return "'" .. name .. "' as a value", "write a function around it"
end
function refusals.concat()
	return "'table.concat' of something else than texts", "write numbers into the list with (\"%d\"):format(n)"
end

function refusals.syntax(what)
	return what .. " isn't there in code for a page", ({ ["goto"] = "use a loop, or a function with 'return'",
		["'...'"] = "take a list", ["a number with LL, ULL or i"] = "use an ordinary number",
		["'?.'"] = "use 'and'" })[what] or "write it another way"
end
function refusals.bytes()
	return "a text with bytes that are no letters", "write it as \"\\u{...}\", or keep it on the computer"
end
function refusals.inner(what)
	return "the compiler failed here: " .. what, "this is a mistake in the compiler; tell whoever looks after check/javascript"
end

return refusals
