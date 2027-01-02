-- All that the checker says. Each function gives the first line, which has to tell somebody who doesn't know the checker
-- what is wrong with what, and the help: what to write instead, where that is known. `label` has what stands next to other
-- lines of the source. Types come as text: "Song", "Optional(Number)".
--
-- After each is where the wording is from: Lua (what LuaJIT says when the program runs), TS (TypeScript, with the number
-- of the message), rustc, Swift, Go. The others are our own, as those have no such mistake or don't say how to fix it.
local messages = {}

local function count_of(count, word)
	return count .. " " .. word .. (count == 1 and "" or "s")
end

messages.label = {
	defined = "defined here", -- Swift, TS: "'x' is declared here"
	assigned = "assigned here",
	used = "used here",
	is_nil = "nil comes from here",
	no_type = "has no type here",
	gives_nothing = "returns no value here",
	changed = "this may set it to nil",
	loop = "tested before this loop",
	put = "put there here",
	library = "called after the test",
	gives = function(count) return "returns " .. count_of(count, "value") end,
	captured = "'()' in a pattern gives a Number, all else a String",
	used_as = function(type) return "used as " .. type .. " here" end,
	is_type = function(type) return type .. " comes from here" end,
	unknown_field = function(key)
		return type(key) == "number" and "used as List here" or "no type has a field '" .. key .. "'"
	end,
}

local function quoted(name)
	return "'" .. name .. "'"
end
-- what: a piece of the program, or nil if it is too long to repeat
local function this(what, otherwise)
	return what and quoted(what) or otherwise or "this"
end
-- A value: a name or an expression, but a text or a number as it is.
local function value(what)
	return what and ((what:find("^[\"']") or tonumber(what)) and what or quoted(what)) or "this"
end

-- The parts of "String, List(Number)", those between the outermost commas.
local function parts_of(list)
	local parts, depth, from = {}, 0, 1
	for at, sign in list:gmatch("()([(){},])") do
		if sign == "," and depth == 0 then
			parts[#parts + 1], from = list:sub(from, at - 1), at + 2
		elseif sign ~= "," then
			depth = depth + ((sign == "(" or sign == "{") and 1 or -1)
		end
	end
	parts[#parts + 1] = list:sub(from)
	return parts
end
local LIBRARIES = { string = true, math = true, os = true, bit = true, io = true }
-- type: as text, with its article as it is spoken: "an Animal", "a User", "a Song or nil", "a String or a Number".
local function a(type)
	local optional, cases = type:match("^Optional(%b())$"), type:match("^OneOf(%b())$")
	if optional and optional:find("^%(OneOf%b()%)$") then
		return a(optional:sub(2, -3) .. ", nil)")
	elseif optional then
		return a(optional:sub(2, -2)) .. " or nil"
	elseif cases or type:find(" or ") then
		local list = cases and parts_of(cases:sub(2, -2)) or nil
		if not list then
			list = {}
			for one in (type .. " or "):gmatch("(.-) or ") do
				list[#list + 1] = one
			end
		end
		for index, one in ipairs(list) do
			list[index] = a(one)
		end
		local last = table.remove(list)
		return (#list > 0 and table.concat(list, ", ") .. " or " or "") .. last
	elseif type == "Function" then
		return "a function"
	elseif type == "any function" then
		return type
	elseif LIBRARIES[type] then
		return "the library " .. type
	elseif type == "..." then
		return "something else"
	elseif type == "nil" or type == "true" or type == "false" or type:find("^[\"{]") or type:find("^an? ") then
		return type
	end
	local has_vowel = type:find("^[aeio]%w*%.") or type:find("^[AEIO]") and not type:find("^Eu") and not type:find("^Once") and not type:find("^One%f[%A]")
		or type:find("^U[nmlp]") and not type:find("^Uni") or type:find("^Hour")
	if type:find("^%u%d?$") or type:find("^%u%d?%A") then
		has_vowel = type:find("^[AEFHILMNORSX]")
	end
	return (has_vowel and "an " or "a ") .. type
end

-- What is different about one thing: "takes a String, not a Number". difference: see reasons.lua, with types as text
local function difference_text(difference)
	local part, got, wanted = difference.part, difference.got, difference.wanted
	if part == "other" then
		return "takes or returns something else"
	elseif part == "fixed" then
		return "can't be assigned"
	elseif got == wanted then
		-- Two functions, or two of a kind that isn't written out
		return part .. " another " .. (got == "Function" and "function" or got)
	elseif part == "is" then
		return "is " .. a(got) .. ", not " .. (difference.is_any and "just any function" or a(wanted))
	elseif part == "takes count" then
		return "takes " .. count_of(got, "argument") .. ", not " .. wanted
	elseif part == "returns count" then
		return got == 0 and "returns nothing" or "returns " .. count_of(got, "value") .. ", not " .. wanted
	elseif part == "returns" then
		return "returns " .. a(got) .. ", not " .. a(wanted)
	end
	return "takes " .. a(got) .. (difference.position and " as argument #" .. difference.position or "") .. ", not "
		.. (difference.is_any and "just any function" or a(wanted))
end
-- "'a', 'b' or 'c'", "'a', 'b' and 4 more"
local function list_of(names)
	local list = {}
	for index = 1, #names > 3 and 2 or #names do
		list[index] = quoted(tostring(names[index]))
	end
	if #names > 3 then
		return table.concat(list, ", ") .. " and " .. #names - 2 .. " more"
	end
	local last = table.remove(list)
	return (#list > 0 and table.concat(list, ", ") .. " or " or "") .. last
end
-- What the reason of reasons.lua adds to "'x' is a Sharpener". wanted: the type that it isn't. is_only: that is all that is
-- needed there. is_plain: it has no name, as in "'f' is a function"
local function because(reason, wanted, is_only, is_plain, got)
	if not reason then
		return ""
	elseif reason.is_parent then
		return ", and not every " .. got .. " is " .. a(wanted)
	end
	local which = is_plain and " that " or ", which "
	if reason.missing then
		return which .. "has no " .. list_of(reason.missing)
	elseif reason.key then
		return ", whose " .. quoted(tostring(reason.key)) .. " " .. difference_text(reason.difference)
	elseif reason.difference then
		return which .. difference_text(reason.difference)
	end
	return which .. "isn't declared as " .. (is_only and "one" or a(wanted))
end
-- A field as it is written in a table.
local KEYWORDS = {}
for word in ([[and break do else elseif end false for function goto if in local nil not or repeat return then true until
	while continue]]):gmatch("%a+") do
	KEYWORDS[word] = true
end
local function entry(key, value)
	local is_name = tostring(key):find("^[%a_][%w_]*$") and not KEYWORDS[key]
	return (is_name and key or "[\"" .. key .. "\"]") .. " = " .. value
end
messages.entry = entry

-- Values of the wrong type ------------------------------------------------------------------------------------------

-- For all that is of the wrong type. TS 2345: Argument of type 'A' is not assignable to parameter of type 'B'. Property 'x'
-- is missing in type 'A' but required in type 'B'. Ours names the argument, and doesn't count.
-- who: what needs it, of messages.who. what?: the value. got: "nil" if it can be that
-- reason?, needed?, is_plain?: see `because`; needed: the type in it that the reason is about
function messages.needs(who, wanted, what, got, reason, needed, is_plain)
	local needs = who and who .. " needs " .. a(wanted) or this(nil) .. " has to be " .. a(wanted)
	if got == "nil" then
		return needs .. ", but " .. (what and what ~= "nil" and value(what) .. " is possibly nil" or "this is nil")
	end
	return needs .. ", but " .. (what == got and "this" or value(what)) .. " is " .. a(got)
		.. because(reason, needed, needed == wanted, is_plain, got)
end
-- For `is`: what it says of a value isn't so.
function messages.is_not(what, wanted, got, reason, needed, is_plain)
	return value(what) .. " has to be " .. a(wanted) .. " here, but is "
		.. (got == "nil" and "possibly nil" or a(got) .. because(reason, needed, needed == wanted, is_plain, got))
end
messages.who = {
	callee = quoted, -- of an argument, or of what a method is called on
	operator = quoted,
	target = quoted, -- what is assigned to
	field = function(key, type) return "field " .. quoted(key) .. " of " .. type end,
	key = function(map) return "a key of " .. (map and quoted(map) or "this table") end,
}
function messages.no_argument(position, callee, wanted)
	return quoted(callee) .. " needs " .. a(wanted) .. " as argument #" .. position .. ", which is missing"
end
-- Of a function that is handed to `callee`?, or is needed here. wanted, got: the types of its result, or of one of its
-- parameters. callee?: of messages.who
function messages.returns(callee, what, wanted, got)
	return this(what, "this function") .. (got == "nil" and " may return nil" or " returns " .. a(got))
		.. ", but " .. (callee and callee .. " needs it to return " or "it has to return ") .. a(wanted)
end
function messages.takes(callee, what, wanted, got)
	if callee then
		return this(what, "this function") .. " takes " .. a(wanted) .. ", but " .. callee
			.. (got == "nil" and " may call it with nil" or " calls it with " .. a(got))
	end
	return this(what, "this function") .. " takes " .. a(wanted) .. ", but it has to take " .. (got == "nil" and "nil, too" or a(got))
end
-- callee?: of messages.who, what the table is for. wanted: the type of the table; got: that of a key or an item in it
local function needs_table(callee, wanted)
	return ", but " .. (callee and callee .. " needs " or "it has to be ") .. a(wanted)
end
function messages.contains_key(callee, what, wanted, got)
	return this(what, "this table") .. " has a key that is " .. a(got) .. needs_table(callee, wanted)
end
-- For a function that takes a declared type, where Function(...) is written
function messages.name_it(type)
	return "write " .. type .. " instead of Function(...) in the type that calls it"
end
-- For a function of Lua where a declared type is needed
function messages.library_function(name, count)
	local names = {}
	for index = 1, count do
		names[index] = string.char(96 + index)
	end
	names = table.concat(names, ", ")
	return "write a function that calls it, as in function(" .. names .. ") return " .. name .. "(" .. names .. ") end"
end
-- A function type that extends another
function messages.extended_function(lower, upper, difference)
	return lower .. " " .. difference_text(difference) .. ", so it cannot extend " .. upper
end
-- For what would be one if it was declared: a value whose type has no name
function messages.declare_it(what, type)
	return "if it's meant to be one, give it that type where it is made: --: is(" .. what .. ", " .. type .. ")"
end
-- The same as no_type, where another file uses the table. file: where it is made
function messages.no_type_there(name, file, wanted)
	return (name and quoted(name) or "this table") .. " is used as " .. a(wanted) .. " here, but isn't declared as one in " .. file,
		name and "write --: is(" .. name .. ", " .. wanted .. ") there" or nil
end
-- The type of a value of another file isn't known, and this one gives it a value that the other doesn't tell of.
-- name?: of the local or field there; file: the other one; type?: what it can be then
-- got: the type of what this puts into it, or nil if that is only a part of it, such as what a function in it returns
function messages.needs_type_there(name, file, got, type)
	return (name and quoted(name) or "a value") .. " needs a type in " .. file .. ", as "
		.. (got and "this puts " .. a(got) .. " into it" or "its uses there don't tell all of it"),
		type and "write --: is(" .. name .. ", " .. type .. ") there" or nil
end
function messages.contains(callee, what, wanted, got)
	return this(what, "this table") .. " contains " .. a(got) .. needs_table(callee, wanted)
end
-- whole?: the type of all of it, if `what` is something that `is` can name
function messages.contains_untyped(what, wanted, whole, is_function)
	return this(what, "this table") .. " contains a " .. (is_function and "function" or "table") .. " that isn't declared as " .. a(wanted),
		whole and "write --: is(" .. what .. ", " .. whole .. ") where " .. quoted(what) .. " gets its value" or nil
end
-- is_call: the last argument is a call, which can give no value at all. is_further: it had to give more than one
function messages.value_expected(position, callee, is_call, last, is_further)
	if is_call and is_further then
		return "argument #" .. position .. " to " .. quoted(callee) .. " may be missing"
	elseif is_call then
		return this(last, "this call") .. " may give no value, but " .. quoted(callee) .. " needs one",
			last and "write (" .. last .. ") in parentheses, which gives nil then" or nil
	end
	return "argument #" .. position .. " to " .. quoted(callee) .. " is missing"
end
-- last?: the call that gives them
function messages.too_many_values(callee, last)
	return this(last, "this call") .. " may give more values than " .. quoted(callee) .. " takes",
		last and "write (" .. last .. ") in parentheses, which gives only the first" or nil
end
-- A result that the type of a function doesn't tell of. source?: the call
function messages.unstated(what, source)
	local call = source and source:find("%)$") and source or nil
	return this(call or what, "this call") .. " can give more values than the type of its function says",
		call and "write (" .. call .. ") in parentheses, which gives only the first, or say at the top of the function what it returns, as in --: returns(String)" or nil
end
function messages.too_many_results(what)
	return this(what, "this function") .. " may return more values than its type says"
end
-- method_wants?: of a method, the type of that argument
function messages.unstated_argument(what, is_optional, method_wants)
	return this(what, "this function") .. " takes " .. (is_optional and "an optional" or "an")
			.. " argument that its type here doesn't have",
		method_wants and "add " .. method_wants .. " to the parameters that its type has"
		or what and is_optional and "write a function around it that leaves it out, as in |x| -> " .. what .. "(x)" or nil
end
-- As a value: what calls it doesn't fit it.
function messages.count_passed(what, takes, gets)
	return this(what, "this function") .. " takes " .. count_of(takes, "argument") .. ", but can get " .. gets .. " here"
end
-- Go: not enough return values, have (number), want (number, string)
-- can_be_nil: what is missing
-- is_path?: it only does where it returns so few. TS 7030: Not all code paths return a value.
function messages.count_returned(what, gives, wanted, can_be_nil, is_path)
	return this(what, "this function") .. (is_path and " may return " or " returns ") .. (gives == 0 and "nothing" or count_of(gives, "value")) .. ", but it has to return "
		.. (wanted == 0 and "none" or wanted), can_be_nil and (gives == 0 and "write return nil"
		.. (", nil"):rep(wanted - 1) .. " where it returns nothing, also at its end"
		or "write nil for what is missing, as in: return x, nil") or nil
end
-- For a function with several `returns`. shown: what is returned at each place, as types; gives: how many there are. is_unclear: it could be more than one of the lines.
--   nilable: the name of a local in it that can be nil. line: the `returns` that would say it, if it can be written
function messages.no_line(shown, gives, is_unclear, nilable, line)
	if is_unclear then
		return "it isn't known which 'returns' of the function this is", "say what is returned, as in --: is(value, String)"
	elseif gives == 0 then
		return "this returns nothing, but the function says that it returns " .. count_of(#shown, "value"), "write return nil" .. (", nil"):rep(#shown - 1)
	end
	return "no 'returns' of the function says returns(" .. table.concat(shown, ", ") .. ")", nilable and "return each case by itself, as in: if " .. nilable .. " then return " .. nilable .. ", nil end"
		or line and messages.write_returns(line) or nil
end
function messages.write_returns(line)
	return "write --: " .. line .. " at the top of the function, if it's meant to return that"
end
-- For two lines that no value tells apart
function messages.same_lines(first, second)
	return "nothing tells " .. second .. " from " .. first, "each needs a place where the values differ, such as Nil in one and String in the other; or write one line for both"
end
function messages.other_count(gives, wanted, has_rest)
	return has_rest and "'Rest' can't be in one of several 'returns'"
		or "each 'returns' of a function has as many types, but this has " .. gives .. " and the first " .. wanted,
		not has_rest and gives < wanted and "write Nil for what isn't there" or nil
end
-- For a function where one is asked for that returns in several ways. gives: one of its own, ways: those
function messages.other_lines(what, gives, ways)
	return this(what, "this function") .. " returns " .. gives .. ", but it has to return one of " .. table.concat(ways, ", "),
		"write a 'returns' for each way at the top of the function"
end
-- what?: the source of the value
function messages.returned(what, got)
	return "the function says that it returns nothing, but returns " .. (what and quoted(what) .. ", " or "") .. a(got),
		"say at the top of the function what it returns, on every path, or don't return it"
end
function messages.returns_at_top()
	return "'returns' belongs to the top of the body of a function, above all code"
end
-- lines?: what stands at the top for it, without the "--: ". why?: it can't be moved as it is
function messages.signature_below(name, lines, why)
	local message = "the signature of '" .. name .. "' belongs to the top of its body"
	if not lines then
		return message, "write it there with 'is' and 'returns'; it isn't moved automatically, as " .. why
	end
	return message, "write this there instead; bin/pdog start=annotated_lua.run move_signatures.lua <file> does it\n    --: " .. table.concat(lines, "\n    --: ")
end
function messages.move_signatures(count)
	return count == 1 and "Move the signature to the top of its function" or "Move the " .. count .. " signatures of this file to the top of their functions"
end
function messages.nil_case()
	return "Nil can't be a case of a OneOf", "write Optional(...) around it"
end
-- What is called can be several functions.
function messages.counts_returned(what, gives, other)
	return this(what, "this function") .. " returns " .. math.min(gives, other) .. " or "
		.. count_of(math.max(gives, other), "value") .. ", depending on which function it is"
end
-- TS 2554: Expected 1 arguments, but got 2.
function messages.too_many_arguments(callee, takes, gets)
	return "expected " .. count_of(takes, "argument") .. " to " .. quoted(callee) .. ", but got " .. gets
end

-- value: a string or a boolean, the only one that a type has
function messages.literal(value)
	return type(value) == "string" and '"' .. value .. '"' or value and "True" or "False"
end
-- Lua: attempt to compare number with string
function messages.compare(first, second)
	return "cannot compare " .. a(first) .. " with " .. a(second)
end
function messages.call(what, type)
	return "cannot call " .. this(what) .. ": it is " .. a(type) .. ", not a function"
end
function messages.no_fields(what, type, key, is_method)
	return value(what) .. " is " .. a(type) .. ", which has no " .. (is_method and "method " or "field ") .. quoted(key)
end
-- whole: the Index
function messages.no_items(what, type, whole)
	return "cannot use " .. this(whole) .. ": " .. this(what, "what it is read from") .. " is " .. a(type) .. ", not a list or map"
end
function messages.unknown_key(what, type, whole)
	return "the key in " .. this(whole, "[...]") .. " has to be the name of a field of " .. type,
		"write the name, as in " .. (what or "x") .. ".name, or give " .. this(what) .. " a type such as Map(String, Number)"
end

-- For what a pattern finds that isn't written there. test?: the name of the wanted type for `type`
function messages.captured(what, wanted, test)
	return "cannot use " .. this(what) .. " as " .. a(wanted) .. ": it can be a String or a Number, depending on the pattern",
		test and "test it first, as in: if type(" .. (what or "value") .. ") == \"" .. test .. "\" then" or nil
end
-- For a table without a type, where it is made. name?: of the local that has it, func?: of the function that returns it
function messages.no_type(name, func, wanted)
	return this(name, "this table") .. " is used as " .. a(wanted) .. ", but isn't declared as one",
		name and "write --: is(" .. name .. ", " .. wanted .. ") directly below this"
		or func and "write --: returns(" .. wanted .. ") at the top of " .. this(func) .. ", behind what it says of its parameters"
		or "put it in a local, and write --: is(<local>, " .. wanted .. ") directly below that"
end
-- The same for a function, where it is
function messages.no_function_type(wanted)
	return "this function is used as " .. a(wanted) .. ", but isn't declared as one",
		"write --: is(<its name>, " .. wanted .. ") directly below it"
end
-- For a table that could be a case of a OneOf. key, value: of the field that would say which, for one of them
function messages.no_case(what, wanted, key, value)
	return "cannot use " .. this(what, "this table") .. " as " .. a(wanted) .. ": its field " .. quoted(key) .. " doesn't say which",
		"write it in the table, as in " .. entry(key, "\"" .. value .. "\"")
end
function messages.class_as_instance(class, wanted)
	return class .. " is the class itself, but an instance is needed, as " .. a(wanted),
		"make one with setmetatable({ ... }, " .. class .. ")"
end

-- nil ---------------------------------------------------------------------------------------------------------------

-- Help for a value that can be nil. is_place: it is a local or field, so a test of it holds afterwards. changed?: the name
-- for a local, if it was tested, but may have been set to nil since
function messages.test_first(what, is_place, changed)
	if not what then
		return nil
	elseif changed then
		return "test a local instead, which nothing else can change: local " .. changed .. " = " .. what
	end
	return is_place and "test it first, as in: if " .. what .. " then"
		or "put it in a local and test that, as in: local value = " .. what
end
-- TS 18048: 'x' is possibly 'undefined'.
function messages.possibly_nil(what)
	return this(what, "this value") .. " is possibly nil"
end
-- by: what may have set it to nil, or nil if it is too long to repeat
function messages.nil_again(what, by)
	return this(what, "this value") .. " is possibly nil again"
		.. (by and " after " .. quoted(by) or ", as it may have changed since")
end
function messages.nil_by_loop(what)
	return this(what, "this value") .. " is possibly nil again: a test before a loop doesn't count in it or after it"
end
function messages.nil_by_library(what)
	return this(what, "this value") .. " is possibly nil again, as the checker doesn't follow what a call changes"
end
-- In a function that was made where it wasn't nil, but can run at any time
function messages.nil_later(what)
	return this(what, "this value") .. " is possibly nil again when this function runs"
end
function messages.key_nil(what)
	return (what and "the key " .. quoted(what) or "this key") .. " is possibly nil"
end

-- Fields --------------------------------------------------------------------------------------------------------------

-- rustc E0609, E0560: no field `x` on type `T`; its help, and TS 2551: Did you mean 'y'?
function messages.no_field(key, type, similar, is_method)
	return "no " .. (is_method and "method " or "field ") .. quoted(key) .. " on type " .. type,
		similar and messages.did_you_mean(similar) or nil
end
function messages.did_you_mean(name)
	return "did you mean " .. quoted(name) .. "?"
end
-- is_set: it is assigned there
function messages.no_field_on_table(key, what, is_set)
	what = what and #what <= 30 and what or nil
	return "no field " .. quoted(key) .. " on " .. this(what, "this table"),
		is_set and "write " .. entry(key, "nil") .. " in the table where it is made, and assign it here" or nil
end
-- The same where one type extends another. TS 2741: Property 'x' is missing in type 'A' but required in type 'B'
function messages.missing_extended(key, type, extended, is_method)
	return "missing " .. (is_method and "method " or "field ") .. quoted(key) .. " in " .. type .. ", which extends " .. extended
end
-- TS 2416: Property 'x' in type 'A' is not assignable to the same property in base type 'B'
function messages.wrong_extended(key, type, extended, wanted, got)
	return "field " .. quoted(key) .. " of " .. type .. " is " .. (got == "nil" and "possibly nil" or a(got)) .. ", but " .. extended
		.. " has " .. a(wanted) .. " there"
end
-- rustc E0063: missing field `x` in initializer of `T`
function messages.missing_field(key, type)
	return "missing field " .. quoted(key) .. " in " .. type
end
-- keys: a list of them
function messages.unsaid_fields(keys, type)
	local list = {}
	for index, key in ipairs(keys) do list[index] = quoted(key) end
	return "optional fields of " .. type .. " aren't mentioned: " .. table.concat(list, ", "), "set each, or write " .. keys[1] .. " = nil, with a comment on why it's left out"
end
function messages.whole_target()
	return "'is_whole' needs a local with a table literal, and a declared type with fields", "as in local song = { name = \"One\", year = nil } --: is_whole(song, Song)"
end
function messages.needs_class(type, method)
	return "cannot use this table as " .. a(type) .. ": only a class can have the method " .. quoted(method),
		"make it with setmetatable({ ... }, C), where C has function C:" .. method .. "()"
end
-- TS 2540: Cannot assign to 'x' because it is a read-only property.
function messages.read_only(what)
	return "cannot assign to " .. this(what, "this table") .. " because it is read-only"
end
-- type: what is readonly, as it would be written
function messages.readonly(what, type)
	return this(what) .. " can be changed here, but it's readonly", "write Mutable(" .. type .. ") where its type is stated, if it's meant to be changed"
end
-- value: the only one that the field can have, by which the cases of a OneOf are told apart
function messages.constant(what, value)
	return "cannot assign to " .. this(what) .. ": it is always \"" .. value .. "\" here", "make a new table with the other value"
end
function messages.class_field(what, class, key)
	return "cannot assign to " .. this(what) .. ": " .. quoted(key) .. " belongs to the class " .. class,
		"write " .. class .. "." .. key .. " = ... to change it for all instances, or give the instances another field"
end
-- object?: what the method belongs to
function messages.method_value(key, object)
	object = object or "x"
	return quoted(key) .. " is a method, so it can only be called", "write " .. object .. ":" .. key .. "()"
		.. ", or function() return " .. object .. ":" .. key .. "() end to pass it on"
end
-- rustc E0428: the name `f` is defined multiple times
function messages.defined_twice(name)
	return quoted(name) .. " is defined multiple times"
end
function messages.field_twice(key, class)
	return "the class " .. class .. " and its instances both have a field " .. quoted(key), "give one of them another name"
end
-- map: the name of a table
function messages.not_a_map(what)
	return this(what, "this table") .. " has named functions or a declared type, so it cannot have items with computed keys",
		"put the items in another table"
end
function messages.instance_items(class)
	return "an instance of " .. class .. " can only have fields with names, not items",
		"put the items in a field of it, as in items = { ... }"
end

-- Order ---------------------------------------------------------------------------------------------------------------

-- TS 2565: Property 'x' is used before being assigned.
function messages.unassigned(name)
	return quoted(name) .. " is used before being assigned"
end
-- TS 2448: Block-scoped variable 'f' used before its declaration.
function messages.undefined_yet(name, is_local)
	return quoted(name) .. " is used before its definition",
		is_local and "if it can be nil, write local " .. name .. " = nil" or nil
end
function messages.type_too_far(name)
	return "the type of " .. quoted(name) .. " is too far from the function",
		"write it directly below the end of the function"
end
-- is_sometimes: it is only assigned in some branches
function messages.incomplete(name, key, is_captured, is_sometimes)
	return (is_captured and "a function uses " .. this(name, "this table") or this(name, "this table") .. " is used")
		.. " before its field " .. quoted(key) .. " is assigned",
		is_sometimes and "assign it on every path, or write " .. entry(key, "nil") .. " in the table" or nil
end

-- name: a local. where: "'page.lines'", or "a table". is_earlier: an earlier round of the loop did that. place?: how to reach it there
function messages.changed_after(name, where, is_earlier, place)
	return quoted(name) .. " is changed after " .. (is_earlier and "an earlier round of the loop put it" or "it was put") .. " into " .. where,
		"change it before that" .. (place and ", or change " .. place .. " instead" or "")
end

-- Cases ---------------------------------------------------------------------------------------------------------------

function messages.not_exhaustive(what, type)
	return "this 'if' has no branch for " .. type .. ", which " .. quoted(what) .. " can also be",
		"add a branch for " .. type .. ", or 'else'"
end

-- Types in annotations --------------------------------------------------------------------------------------------------

-- An annotation that would do for a parameter with fields of these keys. form: see parameters.lua. taken: a set of names
function messages.example(name, form, keys, taken)
	local written, declaration = "List(String)", ""
	if type(keys[1]) == "string" then
		written = (form ~= "%s" or name == "...") and "Item" or name:gsub("^%l", string.upper)
		written = taken[written] and written .. "Type" or written
		local fields = {}
		for index = 1, math.min(#keys, 3) do
			fields[index] = entry(keys[index], "...")
		end
		declaration = written .. " = { " .. table.concat(fields, ", ") .. " }; "
	end
	written = form:format(written)
	return declaration .. (name == "..." and "is(..., " .. written .. ")"
		or "is(" .. name .. ", " .. written .. ")")
end
-- what: "parameter 'song'". options?: what could be written; form: an example otherwise
function messages.annotation_needed(what, options, form)
	return what .. " needs a type",
		options and #options == 1 and "write --: " .. options[1]
		or options and #options > 1 and "write one of --: " .. table.concat(options, ", ")
		or "write what it is after the parameters, as in --: " .. form
end
-- name: nil for a function without one. parameters: the names of those without a declared type
function messages.undeclared_function(name, parameters, lacks_results, returns_nothing)
	local lacking, additions = {}, {}
	if #parameters > 0 then
		local names, statements = {}, {}
		for index, parameter in ipairs(parameters) do
			names[index], statements[index] = quoted(parameter), "is(" .. parameter .. ", ...)"
		end
		lacking[1] = (#names == 1 and "parameter " or "parameters ") .. table.concat(names, ", ")
		additions[1] = table.concat(statements, "; ")
	end
	if lacks_results then
		lacking[#lacking + 1], additions[#additions + 1] = "results", returns_nothing and "returns()" or "returns(...)"
	end
	return "other files get " .. (name and quoted(name) or "this function") .. ", but its " .. table.concat(lacking, " and ") .. (#parameters == 1 and not lacks_results and " has" or " have")
		.. " no declared type: add --: " .. table.concat(additions, "; ")
end
function messages.parameter(name)
	return name == "..." and "'...'" or "parameter " .. quoted(name)
end
function messages.items_of(name)
	return "what is in " .. quoted(name)
end
function messages.keys_of(name)
	return "the key of " .. quoted(name)
end
function messages.result_of(name)
	return "the result of " .. quoted(name)
end
function messages.unknown_type(name)
	return "there is no type " .. quoted(name)
end
function messages.value_as_type(what)
	return this(what) .. " is not a type", "write a type, as in String, List(Number) or { name = String }"
end
function messages.circular_type(name)
	return "type " .. quoted(name) .. " is declared as itself",
		"give it fields, as in " .. name .. " = { next = Optional(" .. name .. ") }"
end
-- fits: that is all it takes
function messages.extend(lower, upper, fits, is_function)
	return (fits and lower .. (is_function and " takes and returns what " .. a(upper) .. " has to. If it's"
		or " has everything " .. a(upper) .. " needs. If it's") or "if it's") .. " meant to be one, write --: extends(" .. lower
		.. ", " .. upper .. ")"
end
-- For a type that is written out in another
function messages.unnamed_type(got)
	return "declare that type with a name, which " .. got .. " can extend"
end
function messages.circular_extends(lower, upper)
	return lower .. " cannot extend " .. upper .. ", as " .. upper .. " already extends " .. lower
end
-- For a name that a local has, though annotations have such a type
function messages.hidden_type(name)
	return quoted(name) .. " is a local here, which hides the type " .. quoted(name), "give the local another name"
end
-- example: of an argument list
function messages.type_arguments(name, count, example)
	return quoted(name) .. " needs " .. count_of(count, "type") .. " in parentheses", "write it as in " .. name .. example
end
function messages.type_list()
	return "expected a list of types, as in { String, Number }"
end
-- TS 1014: A rest parameter must be last in a parameter list.
function messages.rest()
	return "'Rest' must be last in a list of types, with one type in parentheses", "write it as in { String, Rest(Number) }"
end
function messages.type_fields()
	return "expected a name for each field, as in { x = Number }"
end
function messages.same_cases(first, second)
	return first .. " and " .. second .. " in OneOf cannot be told apart",
		"give each a field with its own text, as in kind = \"circle\""
end
function messages.any_case(name)
	return quoted(name) .. " can be any type, so OneOf cannot tell it from the others",
		"put it in a table with a field that names it, as in { kind = \"value\", value = " .. name .. " }"
end
-- kind: "Function", or "List or Map"
function messages.same_kind(kind)
	return "OneOf cannot have more than one " .. kind,
		"put each in a table with a field that names it, as in { kind = \"first\", value = ... }"
end
function messages.type_declaration(name)
	return quoted(name) .. " can only be declared as a table, a OneOf, a String, a Number or a Boolean, as in " .. name .. " = { x = Number }",
		"if it's only a short name for a type that has one, write local before it, as in local Song = songs.Song"
end
function messages.extends_plain(lower, lower_plain, upper, upper_plain)
	return quoted(lower) .. " can't extend " .. quoted(upper) .. ": the one is a " .. lower_plain .. ", the other a " .. upper_plain
end
function messages.same_plain(first, second, plain)
	return "OneOf cannot tell " .. first .. " from " .. second .. ": when the program runs, both are a " .. plain,
		"put each in a table with a field that names it, as in { kind = \"first\", value = ... }"
end
function messages.type_function(name)
	return "a type with parameters is a function that only returns a type",
		"write it as in function " .. name .. "(T) return { value = T } end"
end
function messages.parameter_twice(name)
	return "two parameters have the name " .. quoted(name)
end
-- use: itself, as it is written in there
function messages.growing_type(name, use)
	return quoted(name) .. " contains itself with a larger type each time, as " .. use,
		"use it in itself only with its own parameters"
end
local USES = { is = "is(song, Song)", returns = "returns(Song, Nil)", is_function = "is_function(string.rep, { String, Number }, { String })",
	extends = "extends(Dog, Animal)" }
function messages.wrong_annotation(name)
	return name and USES[name] and quoted(name) .. " is written as in " .. USES[name]
		or "an annotation can be " .. table.concat({ "Song = { name = String }", USES.is, USES.returns, USES.is_function }, ", ")
		.. " or " .. USES.extends
end
function messages.interface_target()
	return "'is_interface' needs a local of this file that isn't inside of anything and begins as an empty table, as in local Notifier = {} --: is_interface(Notifier)"
end
function messages.invalid_interface_type_parameter()
	return "a type parameter of an interface is a capital letter that nothing declares, optionally with a digit, as in is_interface(Repository(T))"
end
function messages.interface_type_parameter_also_declared(letter, interface_name)
	return "'" .. letter .. "' is a type parameter of " .. interface_name .. " and also declared in this file: rename one of them"
end
function messages.interface_member_needs_extends(member_name, interface_name, shared_from_interface_name)
	return "'" .. member_name .. "' is a member of " .. shared_from_interface_name .. ", which has type parameters: say what they are, with extends(" .. interface_name .. ", " .. shared_from_interface_name .. "(...))"
end
function messages.interface_field_target()
	return "'is_interface_field' needs a member of an interface that is an empty table, as in Service.name = {} --: is_interface_field(Service.name, String)"
end
function messages.interface_member(name)
	return "'" .. name .. "' can't be a member of an interface",
		"declare it above, outside of any function and once: as a function with a signature and without code, as an empty table with is_interface_field, or as a member of another interface of this file"
end
function messages.interface_function_body(name)
	return "'" .. name .. "' belongs to an interface, so it has a signature in one annotation and no code"
end
function messages.interface_method(name)
	return "'" .. name .. "' belongs to an interface, whose functions are called without the object", "write a '.' instead of the ':'"
end
function messages.data_type_target()
	return "'is_data_type' needs a type that this file declares in an annotation, as in is_data_type(MenuItem)"
end
function messages.undeclared_interface(type_name, creating_file)
	return "'" .. type_name .. "' contains functions, and " .. creating_file .. " creates an object of it: declare it as an interface (docs/types.md, \"Interfaces\"), or if it is data, add --: is_data_type("
		.. type_name .. ")"
end
function messages.loaded_implementation(loaded_file, interface_names)
	return "'" .. loaded_file .. "' implements " .. table.concat(interface_names, ", ") .. ", so only the composition root can load it: take the object as an argument"
end
function messages.is_target()
	return "'is' needs a local or a field, as in " .. USES.is
end
function messages.extends_target()
	return "'extends' needs a declared type or a class, and then a declared type, as in " .. USES.extends
end

function messages.extends_kinds(lower, upper, is_function)
	return lower .. " is a " .. (is_function and "function" or "table") .. " and " .. upper .. " a " .. (is_function and "table" or "function")
		.. ", so the one cannot extend the other"
end

-- T, U and the like, which stand for any type ---------------------------------------------------------------------------

-- Outside of a function that has it
function messages.letter_outside(name)
	return quoted(name) .. " is not declared",
		"a letter stands for any type only in the annotation of a function that is defined once, or inside of that function"
end
function messages.any_field(what, name, key)
	return this(what) .. " can be of any type here, so it has no " .. (key and "field " .. quoted(key) or "items"),
		"write a type with " .. (key and "this field" or "items") .. " instead of " .. name
end
function messages.any_use(what, name, wanted)
	return this(what) .. " can be of any type here, so it cannot be used as " .. a(wanted), "write " .. wanted .. " instead of " .. name
end
function messages.only_known(name)
	return "whoever calls the function decides what " .. name .. " is, so only what it got as " .. name .. " fits"
end
-- It gets where it is still there when the function is called again, with another type
function messages.any_kept(name)
	return "a value of type " .. name .. " cannot be kept outside of the function, where " .. name .. " can be another type",
		"keep it in a table that the function gets or makes"
end
function messages.same_parameters(type)
	return "the types in " .. type .. " have to be the same, as its fields can be assigned"
end
-- For a list or map of a type that extends the wanted one
function messages.same_items(wanted)
	return "it has to be of exactly the same type, as any " .. wanted .. " can be put into it"
end
function messages.extends_letters(lower)
	return "'extends' needs a letter for each type in " .. lower .. ", and each only once",
		"write it for any type, as in extends(Setting(T), Signal(T))"
end
function messages.extends_twice(lower, upper)
	return lower .. " already extends " .. upper .. ", with other types"
end

-- What the checker refuses altogether ---------------------------------------------------------------------------------

-- Go: x (untyped) not supported; use y instead
function messages.unsupported(name, instead)
	return quoted(name) .. " is not supported", instead and "use " .. instead .. " instead" or nil
end
function messages.number(what, suffix)
	return quoted(what) .. " is a " .. (suffix == "i" and "complex number" or "64-bit integer") .. ", which is not supported",
		"write " .. what:gsub("[iIuUlL]+$", "") .. ", a Number"
end
function messages.go_to()
	return messages.unsupported("goto", "'break', 'continue', or a function with 'return'")
end
function messages.metamethod(name)
	if name == "__index" then
		return "'__index' can only be the class itself", "write C.__index = C right after local C = {}"
	end
	return "metamethod " .. quoted(name) .. " is not supported",
		name == "__mode" and "use weak_map(), a table that doesn't keep its entries alive"
		or "write a function with a name of its own, and call it"
end
function messages.setmetatable()
	return "'setmetatable' needs a table literal and a class", "write setmetatable({ ... }, C), with C.__index = C before it"
end
-- Lua: invalid option '%y' to 'format'
function messages.format_option(option)
	return "invalid option " .. quoted(option) .. " to 'format'"
end
-- rustc: reached the type-length limit
function messages.too_large()
	return "the types in this statement are too large", "write the types of a function in it at the top of that, as in --: is(name, String); returns(Song)"
end
-- files: those that require each other, the first one again at the end
function messages.require_cycle(files)
	return (#files == 2 and "this file requires itself: " or "these files require each other: ") .. table.concat(files, " -> "),
		#files > 2 and "move what both need to a file that requires neither" or nil
end

return messages
