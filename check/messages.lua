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
local function of_type(what, type)
	return what and quoted(what) .. " (" .. type .. ")" or type == "table" and "this table" or type
end
-- type: as text, in a sentence
local function is(type)
	return "is " .. ((type == "table" or type == "Function") and "a " or "") .. type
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

-- Values of the wrong type ------------------------------------------------------------------------------------------

-- Lua: bad argument #1 to 'rep' (string expected, got number)
function messages.argument(position, callee, wanted, got)
	return "bad argument #" .. position .. " to " .. quoted(callee) .. " (" .. wanted .. " expected, got " .. got .. ")"
end
-- What a method is called on
function messages.receiver(callee, what, wanted, got)
	return "cannot call " .. quoted(callee) .. " on " .. of_type(what, got) .. ": it needs " .. wanted
end
function messages.no_argument(position, callee, wanted)
	return "argument #" .. position .. " to " .. quoted(callee) .. " is missing (" .. wanted .. " expected)"
end
-- wanted, got: the types of the items
function messages.argument_contains(position, callee, wanted, got)
	return "argument #" .. position .. " to " .. quoted(callee) .. " contains " .. got .. ", but only " .. wanted
		.. " is allowed"
end
-- For a function, `what` or an argument. wanted, got: the types of its result, or of one of its parameters
local function function_named(position, callee, what)
	return position and "argument #" .. position .. " to " .. quoted(callee) or this(what, "this function")
end
function messages.returns(position, callee, what, wanted, got)
	return function_named(position, callee, what) .. (got == "nil" and " may return nil" or " returns " .. got)
		.. ", but it has to return " .. wanted
end
function messages.takes(position, callee, what, wanted, got)
	return function_named(position, callee, what) .. " takes " .. wanted .. ", but it "
		.. (got == "nil" and "may be called with nil" or "is called with " .. got)
end
-- wanted, got: the types of the keys
function messages.contains_key(position, callee, what, wanted, got)
	return (position and "argument #" .. position .. " to " .. quoted(callee) or this(what, "this table"))
		.. " has a key that is " .. got .. ", but only " .. wanted .. " is allowed"
end
-- The same as no_type, where another file uses the table. file: where it is made
function messages.no_type_there(name, file, wanted)
	return (name and quoted(name) or "this table") .. " has no declared type in " .. file .. ", but is used as " .. wanted .. " here",
		name and "write --: is(" .. name .. ", " .. wanted .. ") there" or nil
end
-- The type of a value of another file isn't known, and this one gives it a value that the other doesn't tell of.
-- name?: of the local or field there; file: the other one; type?: what it can be then
-- got: the type of what this puts into it, or nil if that is only a part of it, such as what a function in it returns
function messages.needs_type_there(name, file, got, type)
	return (name and quoted(name) or "a value") .. " needs a type in " .. file .. ", as "
		.. (got and "this puts " .. got .. " into it" or "its uses there don't tell all of it"),
		type and "write --: is(" .. name .. ", " .. type .. ") there" or nil
end
function messages.contains(what, wanted, got)
	return this(what, "this table") .. " contains " .. got .. ", but only " .. wanted .. " is allowed"
end
-- whole?: the type of all of it, if `what` is something that `is` can name
function messages.contains_untyped(what, wanted, whole)
	return this(what, "this table") .. " contains a table that has no declared type, but only " .. wanted .. " is allowed",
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
		call and "write (" .. call .. ") in parentheses, which gives only the first" or nil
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
-- Go: not enough return values, have (number), want (number, string). position?, callee?: of what argument it is.
-- can_be_nil: what is missing
-- is_path?: it only does where it returns so few. TS 7030: Not all code paths return a value.
function messages.count_returned(position, callee, what, gives, wanted, can_be_nil, is_path)
	return function_named(position, callee, what) .. (is_path and " may return " or " returns ") .. (gives == 0 and "nothing" or count_of(gives, "value")) .. ", but it has to return "
		.. (wanted == 0 and "none" or wanted), can_be_nil and (gives == 0 and "write return nil"
		.. (", nil"):rep(wanted - 1) .. " where it returns nothing, also at its end"
		or "write nil for what is missing, as in: return x, nil") or nil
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
	return type(value) == "string" and '"' .. value .. '"' or tostring(value)
end
function messages.operand(op, what, wanted, got)
	return quoted(op) .. " needs " .. wanted .. ", but " .. this(what) .. " " .. is(got)
end
-- Lua: attempt to compare number with string
function messages.compare(first, second)
	return "cannot compare " .. first .. " with " .. second
end
function messages.call(what, type)
	return "cannot call " .. this(what) .. ": it " .. is(type) .. ", not a function"
end
function messages.no_fields(what, type, key, is_method)
	return this(what) .. " " .. is(type) .. ", which has no " .. (is_method and "method " or "field ") .. quoted(key)
end
-- whole: the Index
function messages.no_items(what, type, whole)
	return "cannot use " .. this(whole) .. ": " .. this(what, "what it is read from") .. " " .. is(type) .. ", not a list or map"
end
function messages.unknown_key(what, type, whole)
	return "the key in " .. this(whole, "[...]") .. " has to be the name of a field of " .. type,
		"write the name, as in " .. (what or "x") .. ".name, or give " .. this(what) .. " a type such as Map(String, Number)"
end

-- Go: cannot use x (variable of type T) as U value in assignment
-- place?: "assignment to 'x'"
function messages.cannot_use(what, type, wanted, place)
	return "cannot use " .. (what == type and quoted(what) or of_type(what, type)) .. " as " .. wanted
		.. (place and " in " .. place or "")
end
messages.place = {
	set = function(target) return "assignment to " .. quoted(target) end,
	field = function(key, type) return "field " .. quoted(key) .. " of " .. type end,
}
-- For what a pattern finds that isn't written there. test?: the name of the wanted type for `type`
function messages.captured(what, wanted, test)
	return "cannot use " .. this(what) .. " as " .. wanted .. ": it can be String or Number, depending on the pattern",
		test and "test it first, as in: if type(" .. (what or "value") .. ") == \"" .. test .. "\" then" or nil
end
function messages.wrong_key(what, type, wanted, map)
	return "cannot use " .. of_type(what, type) .. " as a key of " .. this(map, "this table") .. ", which takes " .. wanted
end
-- For a table without a type, where it is made. name?: of the local that has it, func?: of the function that returns it
function messages.no_type(name, func, wanted)
	return this(name, "this table") .. " is used as " .. wanted .. ", but has no declared type",
		name and "write --: is(" .. name .. ", " .. wanted .. ") directly below this"
		or func and "write --: is_function(" .. func .. ", { ... }, { " .. wanted .. " }) directly below the function"
		or "put it in a local, and write --: is(<local>, " .. wanted .. ") directly below that"
end
-- For a table that could be a case of a OneOf. key, value: of the field that would say which, for one of them
function messages.no_case(what, wanted, key, value)
	return "cannot use " .. this(what, "this table") .. " as " .. wanted .. ": its field " .. quoted(key) .. " doesn't say which",
		"write it in the table, as in " .. entry(key, "\"" .. value .. "\"")
end
function messages.class_as_instance(class, wanted)
	return class .. " is the class itself, but an instance is needed (" .. wanted .. " expected)",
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
function messages.argument_nil(position, callee, wanted, what)
	return "bad argument #" .. position .. " to " .. quoted(callee) .. " (" .. wanted .. " expected, but " .. this(what)
		.. " is possibly nil)"
end
function messages.as_nil(what, wanted)
	return "cannot use " .. this(what) .. " as " .. wanted .. ": it is possibly nil"
end
function messages.key_nil(what)
	return (what and "the key " .. quoted(what) or "this key") .. " is possibly nil"
end
function messages.field_nil(key, type, wanted)
	return "field " .. quoted(key) .. " of " .. type .. " is possibly nil (" .. wanted .. " expected)"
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
	return "field " .. quoted(key) .. " of " .. type .. " is " .. (got == "nil" and "possibly nil" or got) .. ", but " .. extended
		.. " has " .. wanted .. " there"
end
-- rustc E0063: missing field `x` in initializer of `T`
function messages.missing_field(key, type)
	return "missing field " .. quoted(key) .. " in " .. type
end
function messages.needs_class(type, method)
	return "cannot use this table as " .. type .. ": only a class can have the method " .. quoted(method),
		"make it with setmetatable({ ... }, C), where C has function C:" .. method .. "()"
end
-- TS 2540: Cannot assign to 'x' because it is a read-only property.
function messages.read_only(what)
	return "cannot assign to " .. this(what, "this table") .. " because it is read-only"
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

-- TS 2454, 2565: Variable 'x' is used before being assigned.
function messages.unassigned(name, is_local)
	return quoted(name) .. " is used before being assigned",
		is_local and "if it can be nil, write local " .. name .. " = nil" or nil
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

-- Cases ---------------------------------------------------------------------------------------------------------------

-- TS 2367: This comparison appears to be unintentional because the types 'A' and 'B' have no overlap.
-- type?: what `what` is
function messages.always_true(what, type)
	return "this is always true, as " .. quoted(what) .. " is " .. (type and "always " .. type or "never anything else")
end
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
	return declaration .. (name == "..." and "is_function(f, { Rest(" .. written .. ") }, { ... })"
		or "is(" .. name .. ", " .. written .. ")")
end
-- what: "parameter 'song'". options?: what could be written; form: an example otherwise
function messages.annotation_needed(what, options, form)
	return what .. " needs a type",
		options and #options == 1 and "write --: " .. options[1]
		or options and #options > 1 and "write one of --: " .. table.concat(options, ", ")
		or "write what it is after the parameters, as in --: " .. form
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
function messages.extend(lower, upper)
	return "if the one may be used as the other, write --: extends(" .. lower .. ", " .. upper .. ")"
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
	return quoted(name) .. " can only be declared as a table or OneOf, as in " .. name .. " = { x = Number }"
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
local USES = { is = "is(song, Song)", is_function = "is_function(f, { String }, { Number })",
	extends = "extends(Dog, Animal)" }
function messages.wrong_annotation(name)
	return name and USES[name] and quoted(name) .. " is written as in " .. USES[name]
		or "an annotation can be " .. table.concat({ "Song = { name = String }", USES.is, USES.is_function }, ", ")
		.. " or " .. USES.extends
end
function messages.is_target()
	return "'is' needs a local or a field, as in " .. USES.is
end
function messages.extends_target()
	return "'extends' needs a declared type or a class, and then a declared type, as in " .. USES.extends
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
	return this(what) .. " can be of any type here, so it cannot be used as " .. wanted, "write " .. wanted .. " instead of " .. name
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
	return "the types in this statement are too large", "write the type of a function in it with is_function"
end
-- files: those that require each other, the first one again at the end
function messages.require_cycle(files)
	return (#files == 2 and "this file requires itself: " or "these files require each other: ") .. table.concat(files, " -> "),
		#files > 2 and "move what both need to a file that requires neither" or nil
end

return messages
