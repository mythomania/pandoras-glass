-- The core of docs/types.md, section 2: its programs, and the check of them. It knows nothing of Lua or of how a
-- program was made: whatever translate.lua claims about a value is checked again here.
--
--   check(file, others) -> errors, a list of { message, at? }; provided. at: that of the term
--     others: { [name] = provided } of the files that it runs. provided: what it gives to those that run it
--
-- Types, compared with same(a, b):
--   { kind = "Number" | "String" | "Boolean" | "Id" }     Id: what tells a record from another with the same contents
--   { kind = "Optional", of }   { kind = "Map", key, value }   { kind = "Function", params = type[], results = type[] }
--       A Function can have `slots`, which are for translate.lua and mean nothing here
--   { kind = "Ref", of }        the place of a local. No other type contains one
--   { kind = "Parameter", name, needs? }        a type parameter: equal only to itself
--       needs: "any": it stands for any number of types, and is only the last of a list of params, results or atoms;
--       "caretaker" or "membrane": it stands for a type that `Wrap` takes in that way
--   { kind = "Named", name, keys = key[], parts = { [key] = part } }       a declared type: equal only to itself
--     part: { how = "field", type }     a ref of that type
--           { how = "tag", value }      always this string
--           { how = "method", type }    a function that already has its instance; type is without it
--           { how = "entry", type }     a value that can't change
--       stands_for: another one, for the `self` in a Wrap. It has the same parts, is in scope like a Parameter, and
--       nothing makes a value of it.
--   { kind = "OneOf", cases = Named[] }         equal if the cases are the same, in any order
--
-- A program is several files, one of which is run. A file is { body = term, results? = type[] }: the body of a function
-- without parameters. One without results ends with End, and then what is bound there goes on for those that ran it.
-- A variable is { name, type, type_params? }, equal only to itself. type_params: Parameters it is generic in.
-- An atom is a variable, or { constant = number | string | boolean }, or { none = type }: `None` of that Optional.
--
-- Terms. Each may have `at`, for messages. Those with a `body` go on with it.
--   Let { var, value, body }
--   Call { vars, callee, type_args?, args = atom[], body }       "may_fail", the call, and `Failed` handed on
--     callee: { atom } | { library = name } | { method = key, of = atom }
--   Functions { list = { var, value = Function }[], body }       they can use each other
--   Set { ref = atom, value = atom, body }                       Write { record = atom, key, value = atom, body }
--   Join { label, params = variable[], body, rest }              goes on with `rest`; `body` is where jumps to it go.
--     Both can jump to it. It is a recursive function that is only called last, so it isn't a value.
--   Jump { label, args = atom[] }
--   Case { value = atom, none = term, var, some = term }
--   Switch { value = atom, cases = { type = Named, var, body = term }[] }
--   If { test = atom, yes = term, no = term }
--   Return { values = atom[] }     Fail { message = atom }
--   File { file = name, body }     runs another file, unless it has run before. What that has bound at its end is bound
--   End {}                         the end of a file
-- Values of a Let:
--   { kind = "Some", value }                            { kind = "Function", params = variable[], results = type[], body }
--   { kind = "Ref", value }     { kind = "Get", ref }   { kind = "Read", record, key }
--   { kind = "New", type = Named, fields = { [key] = atom }, methods? = { [key] = atom } }
--       a new record. methods: functions that take the instance first: `fix make` of section 3
--   { kind = "Id" }             { kind = "Entries", type = Named, id = atom, entries = { [key] = atom } }
--   { kind = "View", type = Named, value }              the tuple of some of the parts of value, which stay shared
--   { kind = "Inject", type = OneOf, value }            value: a case of it, or a OneOf of some of its cases
--   { kind = "Library", name }                          a constant as a value
--   { kind = "Instance", value = variable, type_args }  a generic function for these types
--   { kind = "Atom", value }
--   { kind = "Wrap", way = "caretaker" | "membrane", value, around = variable, special = { [key] = variable } }
--       a value of the same type, whose functions call `around`, or the one in special, with those of `value`

local wrapping = require("wrapping")

local core = {}

local ipairs, pairs, tostring, type = ipairs, pairs, tostring, type

---------------------------------------------------------------------------------------------------------------------
-- Types

core.number, core.string, core.boolean = { kind = "Number" }, { kind = "String" }, { kind = "Boolean" }
core.id = { kind = "Id" }

function core.optional(of)
	return { kind = "Optional", of = of }
end
function core.map(key, value)
	return { kind = "Map", key = key, value = value }
end
function core.func(params, results)
	return { kind = "Function", params = params, results = results }
end
function core.ref(of)
	return { kind = "Ref", of = of }
end
function core.parameter(name)
	return { kind = "Parameter", name = name }
end
function core.named(name)
	return { kind = "Named", name = name, keys = {}, parts = {} }
end
function core.one_of(cases)
	return { kind = "OneOf", cases = cases }
end
-- Whether a part is a string literal in every case, and a different one in each.
function core.is_tag(one_of, key)
	local seen = {}
	for _, case in ipairs(one_of.cases) do
		local part = case.parts[key]
		if not part or part.how ~= "tag" or seen[part.value] then
			return false
		end
		seen[part.value] = true
	end
	return true
end
function core.set_part(named, key, part)
	if not named.parts[key] then
		named.keys[#named.keys + 1] = key
	end
	named.parts[key] = part
end

local same

local function same_lists(a, b)
	if #a ~= #b then
		return false
	end
	for index = 1, #a do
		if not same(a[index], b[index]) then
			return false
		end
	end
	return true
end

function core.has_case(one_of, named)
	for _, case in ipairs(one_of.cases) do
		if case == named then
			return true
		end
	end
	return false
end

function same(a, b)
	if a == b then
		return true
	elseif a.kind ~= b.kind or a.kind == "Named" or a.kind == "Parameter" then
		return false
	elseif a.kind == "Optional" or a.kind == "Ref" then
		return same(a.of, b.of)
	elseif a.kind == "Map" then
		return same(a.key, b.key) and same(a.value, b.value)
	elseif a.kind == "Function" then
		return same_lists(a.params, b.params) and same_lists(a.results, b.results)
	elseif a.kind == "OneOf" then
		for _, case in ipairs(a.cases) do
			if not core.has_case(b, case) then
				return false
			end
		end
		return #a.cases == #b.cases
	end
	return true
end
core.same = same

function core.show(shown)
	local kind = shown.kind
	local function list(types)
		local texts = {}
		for index, item in ipairs(types) do
			texts[index] = core.show(item)
		end
		return #texts == 0 and "{}" or "{ " .. table.concat(texts, ", ") .. " }"
	end
	if kind == "Named" or kind == "Parameter" then
		return shown.name
	elseif kind == "Optional" or kind == "Ref" then
		return kind .. "(" .. core.show(shown.of) .. ")"
	elseif kind == "Map" then
		return "Map(" .. core.show(shown.key) .. ", " .. core.show(shown.value) .. ")"
	elseif kind == "Function" then
		return "Function(" .. list(shown.params) .. ", " .. list(shown.results) .. ")"
	elseif kind == "OneOf" then
		return "OneOf(" .. list(shown.cases):sub(3, -3) .. ")"
	end
	return kind
end

-- `within` with the types that `bound` gives to Parameters.
local function substitute(within, bound)
	local function each(types)
		local result = {}
		for index, item in ipairs(types) do
			result[index] = substitute(item, bound)
		end
		return result
	end
	local kind = within.kind
	if kind == "Parameter" then
		return bound[within] or within
	elseif kind == "Optional" then
		return core.optional(substitute(within.of, bound))
	elseif kind == "Map" then
		return core.map(substitute(within.key, bound), substitute(within.value, bound))
	elseif kind == "Function" then
		local made = core.func(each(within.params), each(within.results))
		made.slots = within.slots
		return made
	end
	return within
end
core.substitute = substitute

---------------------------------------------------------------------------------------------------------------------
-- Constants

-- library[name] = { type_params?, only?, params, rest?, needed?, results, unlimited?, callback? }. params and results
-- as in a Function.
--   only = { [Parameter] = type[] }: the types that it can stand for, when they aren't all
--   rest: the type of any number of further arguments, or "any" if they can have any types
--   unlimited: the type of further results, as many as are asked for. `results` then holds those that come first
--   callback: the number of a parameter whose function takes a String, any number of Optional(String), and gives a
--     String or an Optional(String)
local library = {}
core.library = library
do
	local number, string, boolean = core.number, core.string, core.boolean
	local optional, map, func = core.optional, core.map, core.func
	local a, k, v = core.parameter("a"), core.parameter("K"), core.parameter("V")
	local texts = { [a] = { number, string } }
	local optional_string, optional_number = optional(string), optional(number)

	local function add(names, params, results, more)
		for name in names:gmatch("%S+") do
			local constant = { params = params, results = results }
			for field, value in pairs(more or {}) do
				constant[field] = value
			end
			library[name] = constant
		end
	end

	-- Operators. Those on numbers have their name; those on strings start with "s".
	add("+ - * / % ^ & | ~ << >> ~>>", { number, number }, { number })
	add("negate complement", { number }, { number })
	add("< <= > >=", { number, number }, { boolean })
	add("s< s<= s> s>=", { string, string }, { boolean })
	add("s..", { string, string }, { string })
	add("number_to_string", { number }, { string })
	add("equal", { a, a }, { boolean }, { type_params = { a } })
	add("truthy", { a }, { boolean }, { type_params = { a } })
	-- Whether a `for` that has come to the first number, with that limit and step, does a round.
	add("for_goes_on", { number, number, number }, { boolean })

	add("map.new", {}, { map(k, v) }, { type_params = { k, v } })
	add("map.get", { map(k, v), k }, { optional(v) }, { type_params = { k, v } })
	add("map.set", { map(k, v), k, v }, {}, { type_params = { k, v } })
	add("map.remove", { map(k, v), k }, {}, { type_params = { k, v } })
	add("map.length", { map(number, v) }, { number }, { type_params = { v } })
	add("weak_map", {}, { map(k, v) }, { type_params = { k, v } })
	add("next", { map(k, v), optional(k) }, { optional(k), optional(v) }, { type_params = { k, v } })

	add("assert", { optional(a) }, { a }, { type_params = { a } })
	add("assert/2", { optional(a), optional_string }, { a, optional_string }, { type_params = { a } })
	add("attempt", { func({}, { a }) }, { optional(a), optional_string }, { type_params = { a } })
	add("tostring type", { optional(a) }, { string }, { type_params = { a } })
	local any, given = core.parameter("..."), core.parameter("what 'call' gives")
	any.needs, given.needs = "any", "any"
	add("texts", { any }, { map(number, string) }, { type_params = { any } })
	add("finally", { func({ a, optional_string }, {}), a, func({ any }, { given }), any }, { given },
		{ type_params = { a, any, given } })
	add("tonumber", { string, optional_number }, { optional_number })

	add("bit.band bit.bor bit.bxor math.max math.min", { number }, { number }, { rest = number })
	add("bit.arshift bit.lshift bit.rol bit.ror bit.rshift", { number, number }, { number })
	add("bit.bnot bit.bswap bit.tobit", { number }, { number })
	add("bit.tohex", { number }, { string })
	add("bit.tohex/2", { number, number }, { string })
	add([[math.abs math.acos math.asin math.atan math.ceil math.cos math.cosh math.deg math.exp math.floor math.log10
		math.rad math.sin math.sinh math.sqrt math.tan math.tanh math.log]], { number }, { number })
	add("math.log/2 math.atan2 math.fmod math.ldexp math.pow", { number, number }, { number })
	add("math.frexp math.modf", { number }, { number, number })

	add("string.byte", { string, optional_number }, { optional_number })
	add("string.byte/3", { string, optional_number, optional_number }, {}, { unlimited = optional_number })
	add("string.char", {}, { string }, { rest = number })
	add("string.find", { string, string, optional_number, optional(boolean) }, { optional_number, optional_number },
		{ unlimited = optional_string })
	add("string.match", { string, string, optional_number }, {}, { unlimited = optional_string })
	-- The iterator gives as many results as are asked for: its type is that of the variable it is put in.
	add("string.gmatch", { string, string }, {}, { iterator = optional_string })
	add("string.gsub/String", { string, string, string, optional_number }, { string, number })
	add("string.gsub/Map", { string, string, map(string, string), optional_number }, { string, number })
	add("string.gsub/Function", { string, string, "callback", optional_number }, { string, number }, { callback = 3 })
	add("string.format", { string }, { string }, { rest = "any" })
	add("string.len", { string }, { number })
	add("string.lower string.reverse string.upper", { string }, { string })
	add("string.rep", { string, number, optional_string }, { string })
	add("string.sub", { string, number, optional_number }, { string })

	local list = map(number, a)
	add("table.concat", { list, optional_string, optional_number, optional_number }, { string },
		{ type_params = { a }, only = texts })
	add("table.insert", { list, a }, {}, { type_params = { a } })
	add("table.insert/3", { list, number, a }, {}, { type_params = { a } })
	add("table.move", { list, number, number, number, optional(list) }, { list }, { type_params = { a } })
	add("table.remove", { list, optional_number }, { optional(a) }, { type_params = { a } })
	add("table.sort", { list }, {}, { type_params = { a }, only = texts })
	add("table.sort/2", { list, func({ a, a }, { boolean }) }, {}, { type_params = { a } })
end

---------------------------------------------------------------------------------------------------------------------
-- The check

function core.check(file, others)
	local errors = {}
	-- What is in scope: variables, Parameters, and labels.
	local scope = {}
	-- What is bound by files that were run: { [variables of one file, a set] = how often it is in scope }, and in which
	-- of these sets a variable is. provided: { own = set, others = set[] }
	local from_files, set_of, provided = {}, {}, { own = {}, others = {} }

	local function in_scope(var)
		if scope[var] then
			return true
		elseif not set_of[var] then
			for variables, count in pairs(from_files) do
				if count > 0 and variables[var] then
					set_of[var] = variables
				end
			end
		end
		return set_of[var] ~= nil and from_files[set_of[var]] > 0
	end

	local function count_files(given, by)
		from_files[given.own] = (from_files[given.own] or 0) + by
		for _, variables in ipairs(given.others) do
			from_files[variables] = (from_files[variables] or 0) + by
		end
	end
	-- In the functions of a group, a generic one of them is used only with its own Parameters.
	local own_group = {}
	local at

	local function wrong(message)
		errors[#errors + 1] = { message = message, at = at }
	end

	-- Types that make sense ---------------------------------------------------------------------------------------

	local checked = {}
	local check_type

	-- A list of types, the last of which can stand for any number.
	local function check_list(list, closed)
		for index = 1, #list do
			check_type(list[index], closed, index == #list)
		end
	end

	local function check_plain(shown, closed, what)
		if check_type(shown, closed) and shown.kind == "Optional" then
			wrong(what .. " can't be an Optional: " .. core.show(shown))
		end
	end

	local function has_tag(one_of)
		for _, key in ipairs(one_of.cases[1].keys) do
			if core.is_tag(one_of, key) then
				return true
			end
		end
		return false
	end

	-- closed: inside a declared type, where no Parameter can be. Returns whether it is a type at all.
	-- is_last: of a list, where a Parameter for any number of types can be.
	function check_type(shown, closed, is_last)
		local kind = type(shown) == "table" and shown.kind
		if kind == "Number" or kind == "String" or kind == "Boolean" then
			return true
		elseif kind == "Optional" then
			check_plain(shown.of, closed, "what is in an Optional")
		elseif kind == "Map" then
			check_plain(shown.key, closed, "a key")
			check_plain(shown.value, closed, "a value of a Map")
		elseif kind == "Function" then
			check_list(shown.params, closed)
			check_list(shown.results, closed)
		elseif kind == "Parameter" then
			if closed then
				wrong("a declared type mentions the type parameter " .. shown.name)
			elseif shown.needs == "any" and not is_last then
				wrong("'" .. shown.name .. "' stands for any number of types, and isn't the last of a list")
			elseif not scope[shown] then
				wrong("the type parameter " .. shown.name .. " isn't in scope")
			end
		elseif kind == "Named" and shown.stands_for then
			if closed or not scope[shown] then
				wrong("this 'self' can only be kept or handed on as a " .. shown.name .. ", as in --: is(x, " .. shown.name .. ")")
			end
		elseif kind == "Named" then
			if not checked[shown] then
				checked[shown] = true
				if #shown.keys == 0 and next(shown.parts) then
					wrong("the parts of " .. shown.name .. " have no order")
				end
				for _, key in ipairs(shown.keys) do
					local part = shown.parts[key]
					if part.how == "tag" then
						if type(part.value) ~= "string" then
							wrong("a tag that is no string")
						end
					elseif check_type(part.type, true) and part.how == "method" and part.type.kind ~= "Function" then
						wrong("a method that is no function")
					elseif part.how ~= "field" and part.how ~= "method" and part.how ~= "entry" then
						wrong("no such part: " .. tostring(part.how))
					end
				end
			end
		elseif kind == "OneOf" then
			local seen = {}
			for _, case in ipairs(shown.cases) do
				if case.kind ~= "Named" or seen[case] then
					wrong("the cases of a OneOf have to be different declared types")
					return false
				end
				seen[case] = true
				check_type(case, closed)
			end
			if #shown.cases < 2 or not has_tag(shown) then
				wrong(core.show(shown) .. " has no tag")
			end
		else
			wrong("no type here: " .. (kind or type(shown)))
			return false
		end
		return true
	end

	-- Atoms -------------------------------------------------------------------------------------------------------

	local nothing = { kind = "Nothing" }

	-- The type of an atom, that of a generic variable without its type_params. `nothing` after an error.
	local function type_of(atom)
		if type(atom) ~= "table" then
			wrong("no atom here")
			return nothing
		elseif atom.constant ~= nil then
			local kind = type(atom.constant)
			if kind ~= "number" and kind ~= "string" and kind ~= "boolean" then
				wrong("a constant that is a " .. kind)
				return nothing
			end
			return core[kind]
		elseif atom.none then
			if atom.none.kind ~= "Optional" then
				wrong("None of " .. core.show(atom.none))
			end
			check_type(atom.none)
			return atom.none
		elseif not in_scope(atom) then
			wrong("the variable '" .. tostring(atom.name) .. "' isn't in scope")
			return nothing
		end
		return atom.type
	end

	local function plain_type_of(atom)
		local found = type_of(atom)
		if found ~= nothing and atom.type_params then
			wrong("'" .. atom.name .. "' is generic, and used without types")
			return nothing
		end
		return found
	end

	local function expect(atom, wanted, what)
		local found = plain_type_of(atom)
		if found ~= nothing and not same(found, wanted) then
			wrong(what .. ": expected " .. core.show(wanted) .. ", got " .. core.show(found))
		end
	end

	local function expect_all(atoms, wanted, what)
		if #atoms ~= #wanted then
			wrong(what .. ": expected " .. #wanted .. " values, got " .. #atoms)
			return
		end
		for index = 1, #atoms do
			expect(atoms[index], wanted[index], what .. " " .. index)
		end
	end

	-- Whether an atom has a type of that kind, and the type.
	local function expect_kind(atom, kind)
		local found = plain_type_of(atom)
		if found == nothing then
			return nil
		elseif found.kind ~= kind then
			wrong("expected a " .. kind .. ", got " .. core.show(found))
			return nil
		end
		return found
	end

	local function part_of(named, key, how)
		local part = named.parts[key]
		if not part or part.how ~= how and how then
			wrong(named.name .. " has no " .. (how or "part") .. " '" .. tostring(key) .. "'")
			return nil
		end
		return part
	end

	local function bind(var, is_last)
		if scope[var] then
			wrong("the variable '" .. var.name .. "' is bound twice")
		end
		scope[var] = true
		check_type(var.type.kind == "Ref" and var.type.of or var.type, false, is_last and var.type.kind ~= "Ref")
	end

	-- What the type parameters of a constant or a generic function stand for.
	local function instantiate(type_params, type_args, only)
		local bound = {}
		type_params, type_args = type_params or {}, type_args or {}
		if #type_params ~= #type_args then
			wrong("expected " .. #type_params .. " types, got " .. #type_args)
			return nil
		end
		for index, parameter in ipairs(type_params) do
			local given = type_args[index]
			if parameter.needs == "any" then
				-- In a program it only ever stands for another one. In the rules it stands for any list of types.
				if given.kind ~= "Parameter" or given.needs ~= "any" then
					wrong("'" .. parameter.name .. "' stands for any number of types, not for " .. core.show(given))
				end
				check_type(given, false, true)
			else
				check_plain(given, false, "what a type parameter stands for")
				if parameter.needs and wrapping.problem(given, parameter.needs) then
					wrong(core.show(given) .. " can't be wrapped, as " .. parameter.name .. " has to be")
				end
			end
			bound[parameter] = given
			if only and only[parameter] then
				local allowed = false
				for _, possible in ipairs(only[parameter]) do
					allowed = allowed or same(possible, given)
				end
				if not allowed then
					wrong("a type parameter can't stand for " .. core.show(given) .. " here")
				end
			end
		end
		return bound
	end

	local function instance_type(var, type_args)
		if own_group[var] then
			for index, parameter in ipairs(var.type_params or {}) do
				if (type_args or {})[index] ~= parameter then
					wrong("'" .. var.name .. "' is used for other types within its own group")
				end
			end
		end
		local bound = instantiate(var.type_params, type_args)
		return bound and substitute(var.type, bound)
	end

	-- Values ------------------------------------------------------------------------------------------------------

	local term

	-- results: what a Return in it gives
	local function in_function(params, results, body)
		for index, param in ipairs(params) do
			bind(param, index == #params)
		end
		term(body, results)
		for _, param in ipairs(params) do
			scope[param] = nil
		end
	end

	-- A function doesn't jump out of itself, and labels aren't values.
	local labels = {}
	local function function_type(value)
		local params, outer = {}, labels
		for index, param in ipairs(value.params) do
			params[index] = param.type
		end
		check_list(value.results)
		labels = {}
		in_function(value.params, value.results, value.body)
		labels = outer
		return core.func(params, value.results)
	end

	-- What a View may show as `wanted`, a part of the type it is made of.
	local function shows(from, key, wanted)
		local part = from.parts[key]
		if not part then
			return false
		elseif wanted.how == "tag" then
			return part.how == "tag" and part.value == wanted.value
		elseif wanted.how == "method" and part.how == "entry" then
			local whole = part.type
			if whole.kind ~= "Function" or #whole.params == 0 or not same(whole.params[1], from) then
				return false
			end
			local rest = {}
			for index = 2, #whole.params do
				rest[index - 1] = whole.params[index]
			end
			return same(core.func(rest, whole.results), wanted.type)
		end
		return part.how == wanted.how and same(part.type, wanted.type)
	end

	-- Each returns the type of the value, or nothing after an error.
	local value_types = {
		Atom = function(value)
			return plain_type_of(value.value)
		end,
		Some = function(value)
			local of = plain_type_of(value.value)
			return of ~= nothing and core.optional(of)
		end,
		Function = function_type,
		Ref = function(value)
			local of = plain_type_of(value.value)
			return of ~= nothing and core.ref(of)
		end,
		Get = function(value)
			local found = expect_kind(value.ref, "Ref")
			return found and found.of
		end,
		Read = function(value)
			local found = expect_kind(value.record, "Named")
			local part = found and part_of(found, value.key)
			if part and part.how == "method" then
				wrong("a method isn't a value")
				return nil
			end
			return part and (part.how == "tag" and core.string or part.type)
		end,
		Id = function()
			return core.id
		end,
		New = function(value)
			local made = value.type
			check_type(made)
			if made.stands_for then
				wrong("a new 'self'")
			end
			for key in pairs(value.fields) do
				part_of(made, key, "field")
			end
			for key in pairs(value.methods or {}) do
				part_of(made, key, "method")
			end
			for _, key in ipairs(made.keys) do
				local part = made.parts[key]
				if part.how == "field" then
					if value.fields[key] then
						expect(value.fields[key], part.type, "field '" .. key .. "'")
					else
						wrong("field '" .. key .. "' of " .. made.name .. " is missing")
					end
				elseif part.how == "method" then
					local method = value.methods and value.methods[key]
					if method then
						local params = { made }
						for index, param in ipairs(part.type.params) do
							params[index + 1] = param
						end
						expect(method, core.func(params, part.type.results), "method '" .. key .. "'")
					else
						wrong("method '" .. key .. "' of " .. made.name .. " is missing")
					end
				elseif part.how == "entry" then
					wrong(made.name .. " is a definition table, not a record")
				end
			end
			return made
		end,
		Entries = function(value)
			local made = value.type
			check_type(made)
			if type_of(value.id) ~= core.id then
				wrong("the id of a definition table is none")
			end
			for key in pairs(value.entries) do
				part_of(made, key, "entry")
			end
			for _, key in ipairs(made.keys) do
				if made.parts[key].how ~= "entry" or not value.entries[key] then
					wrong("entry '" .. key .. "' of " .. made.name .. " is missing")
				else
					expect(value.entries[key], made.parts[key].type, "entry '" .. key .. "'")
				end
			end
			return made
		end,
		View = function(value)
			local from = expect_kind(value.value, "Named")
			check_type(value.type)
			if value.type.stands_for then
				wrong("something else as 'self'")
			end
			for _, key in ipairs(from and value.type.keys or {}) do
				if not shows(from, key, value.type.parts[key]) then
					wrong(from.name .. " has no such '" .. key .. "' as " .. value.type.name)
				end
			end
			return value.type
		end,
		Inject = function(value)
			local from = plain_type_of(value.value)
			check_type(value.type)
			if value.type.kind ~= "OneOf" then
				wrong("Inject into " .. core.show(value.type))
				return nil
			elseif from ~= nothing then
				for _, case in ipairs(from.kind == "OneOf" and from.cases or { from }) do
					if not core.has_case(value.type, case) then
						wrong(core.show(case) .. " is no case of " .. core.show(value.type))
					end
				end
			end
			return value.type
		end,
		Wrap = function(value)
			local made, around = plain_type_of(value.value), value.around
			if made == nothing or type_of(around) == nothing then
				return nil
			end
			local is_deep = value.way == "membrane"
			local problem = not is_deep and value.way ~= "caretaker" and "way" or is_deep and next(value.special) and "special"
				or wrapping.problem(made, value.way)
			if problem then
				wrong(core.show(made) .. " can't be wrapped: " .. problem)
				return nil
			end
			-- around: for all P, R: String, (P -> R), P -> R; that of a membrane gets a Boolean before
			local both = around.type_params or {}
			local takes, gives = both[1], both[2]
			if #both ~= 2 or takes == gives or takes.needs ~= "any" or gives.needs ~= "any" or own_group[around]
				or not same(around.type, core.func(is_deep and { core.boolean, core.string, core.func({ takes }, { gives }), takes }
					or { core.string, core.func({ takes }, { gives }), takes }, { gives })) then
				wrong("what is called around the functions of " .. core.show(made) .. " isn't one for all of them")
			end
			for key, own in pairs(value.special) do
				local called, own_type = made.kind == "Named" and wrapping.function_at(made, key), type_of(own)
				if not called then
					wrong(core.show(made) .. " has no function '" .. tostring(key) .. "'")
				elseif own_type ~= nothing then
					-- For a method, for all S that have the parts of the object: (S, A -> R), S, A -> R
					local is_method = made.parts[key].how == "method"
					local self = is_method and own.type_params and own.type_params[1]
					local given = self and core.func({ self, unpack(called.params) }, called.results) or called
					if #(own.type_params or {}) ~= (is_method and 1 or 0) or own_group[own]
						or self and (self.stands_for ~= made or self.parts ~= made.parts)
						or not same(own_type, core.func({ given, unpack(given.params) }, called.results)) then
						wrong("what stands for '" .. tostring(key) .. "' has another type")
					end
				end
			end
			return made
		end,
		Library = function(value)
			local constant = library[value.name]
			if not constant or constant.rest or constant.unlimited or constant.iterator or constant.callback then
				wrong("'" .. tostring(value.name) .. "' isn't a value")
				return nil
			end
			local bound = instantiate(constant.type_params, value.type_args, constant.only)
			return bound and substitute(core.func(constant.params, constant.results), bound)
		end,
		Instance = function(value)
			if type_of(value.value) == nothing then
				return nil
			end
			return instance_type(value.value, value.type_args)
		end,
	}

	-- Terms -------------------------------------------------------------------------------------------------------

	local function check_callback(atom)
		local found = expect_kind(atom, "Function")
		if not found then
			return
		end
		local fits = #found.params > 0 and same(found.params[1], core.string) and #found.results == 1
			and (same(found.results[1], core.string) or same(found.results[1], core.optional(core.string)))
		for index = 2, #found.params do
			fits = fits and same(found.params[index], core.optional(core.string))
		end
		if not fits then
			wrong(core.show(found) .. " can't make a replacement")
		end
	end

	-- The types of the results of calling a constant.
	local function library_results(node)
		local constant = library[node.callee.library]
		if not constant then
			wrong("no constant '" .. tostring(node.callee.library) .. "'")
			return nil
		end
		local bound = instantiate(constant.type_params, node.type_args, constant.only)
		if not bound then
			return nil
		end
		local count = #constant.params
		if #node.args < count or #node.args > count and not constant.rest then
			wrong(node.callee.library .. ": expected " .. count .. " arguments, got " .. #node.args)
			return nil
		end
		for index, arg in ipairs(node.args) do
			if index == constant.callback then
				check_callback(arg)
			elseif index <= count then
				expect(arg, substitute(constant.params[index], bound), node.callee.library .. ", argument " .. index)
			elseif constant.rest == "any" then
				plain_type_of(arg)
			else
				expect(arg, constant.rest, node.callee.library .. ", argument " .. index)
			end
		end
		local results = {}
		for index, result in ipairs(constant.results) do
			results[index] = substitute(result, bound)
		end
		if constant.unlimited then
			for index = 1, #node.vars do
				results[index] = results[index] or constant.unlimited
			end
			for index = #results, #node.vars + 1, -1 do
				results[index] = nil
			end
		elseif constant.iterator then
			local captures = {}
			local wanted = node.vars[1] and node.vars[1].type
			for index = 1, wanted and wanted.kind == "Function" and #wanted.results or 1 do
				captures[index] = constant.iterator
			end
			results[1] = core.func({}, captures)
		end
		return results
	end

	local function call_results(node)
		local callee = node.callee
		if callee.library then
			return library_results(node)
		end
		local called
		if callee.method then
			local object = expect_kind(callee.of, "Named")
			local part = object and part_of(object, callee.method, "method")
			called = part and part.type
		else
			local found = type_of(callee.atom)
			called = found ~= nothing and instance_type(callee.atom, node.type_args) or nil
		end
		if not called then
			return nil
		elseif called.kind ~= "Function" then
			wrong("a call of " .. core.show(called))
			return nil
		end
		expect_all(node.args, called.params, "argument")
		return called.results
	end

	-- Terms that go on with one other return it, so that a long program isn't a deep one.
	local terms
	terms = {
		Let = function(node, results, bound)
			local found = (value_types[node.value.kind] or function()
				wrong("no such value: " .. tostring(node.value.kind))
			end)(node.value)
			if found and found ~= nothing and not same(found, node.var.type) then
				wrong("'" .. node.var.name .. "' has the type " .. core.show(node.var.type) .. ", its value " .. core.show(found))
			end
			if node.var.type_params then
				wrong("only a group of functions can be generic")
			end
			if node.var.type.kind ~= "Id" then
				bind(node.var)
			else
				scope[node.var] = true
			end
			bound[#bound + 1] = node.var
			return node.body
		end,
		Call = function(node, results, bound)
			local found = call_results(node)
			if found and #found ~= #node.vars then
				wrong("the call gives " .. #found .. " results, not " .. #node.vars)
			end
			for index, var in ipairs(node.vars) do
				if found and found[index] and not same(found[index], var.type) then
					wrong("'" .. var.name .. "' has the type " .. core.show(var.type) .. ", the result " .. core.show(found[index]))
				end
				bind(var, index == #node.vars)
				bound[#bound + 1] = var
			end
			return node.body
		end,
		Functions = function(node, results, bound)
			for _, item in ipairs(node.list) do
				local var = item.var
				for _, parameter in ipairs(var.type_params or {}) do
					scope[parameter] = true
				end
				bind(var)
				for _, parameter in ipairs(var.type_params or {}) do
					scope[parameter] = nil
				end
				own_group[var] = true
				bound[#bound + 1] = var
			end
			for _, item in ipairs(node.list) do
				local var = item.var
				-- A group is generic as a whole, so all its Parameters are in scope in each of its functions.
				for _, other in ipairs(node.list) do
					for _, parameter in ipairs(other.var.type_params or {}) do
						scope[parameter] = true
					end
				end
				if item.value.kind ~= "Function" then
					wrong("a group of functions with something else")
				else
					local found = function_type(item.value)
					if not same(found, var.type) then
						wrong("'" .. var.name .. "' has the type " .. core.show(var.type) .. ", its value " .. core.show(found))
					end
				end
				for _, other in ipairs(node.list) do
					for _, parameter in ipairs(other.var.type_params or {}) do
						scope[parameter] = nil
					end
				end
			end
			for _, item in ipairs(node.list) do
				own_group[item.var] = nil
			end
			return node.body
		end,
		Set = function(node)
			local found = expect_kind(node.ref, "Ref")
			if found then
				expect(node.value, found.of, "assignment")
			end
			return node.body
		end,
		Write = function(node)
			local found = expect_kind(node.record, "Named")
			local part = found and part_of(found, node.key, "field")
			if part then
				expect(node.value, part.type, "field '" .. node.key .. "'")
			end
			return node.body
		end,
		Join = function(node, results)
			labels[node.label] = node.params
			in_function(node.params, results, node.body)
			term(node.rest, results)
			labels[node.label] = nil
		end,
		Jump = function(node)
			local params = labels[node.label]
			if not params then
				wrong("a jump to a label that isn't in scope")
				return nil
			end
			local wanted = {}
			for index, param in ipairs(params) do
				wanted[index] = param.type
			end
			expect_all(node.args, wanted, "jump")
		end,
		Case = function(node, results)
			local found = expect_kind(node.value, "Optional")
			if found and not same(found.of, node.var.type) then
				wrong("'" .. node.var.name .. "' has the type " .. core.show(node.var.type) .. ", but in " .. core.show(found))
			end
			term(node.none, results)
			in_function({ node.var }, results, node.some)
		end,
		Switch = function(node, results)
			local found = expect_kind(node.value, "OneOf")
			local seen = {}
			for _, case in ipairs(node.cases) do
				if seen[case.type] or found and not core.has_case(found, case.type) or case.var.type ~= case.type then
					wrong("a wrong case: " .. core.show(case.type))
				end
				seen[case.type] = true
				in_function({ case.var }, results, case.body)
			end
			for _, case in ipairs(found and found.cases or {}) do
				if not seen[case] then
					wrong("the case " .. case.name .. " is missing")
				end
			end
		end,
		If = function(node, results)
			expect(node.test, core.boolean, "test")
			term(node.yes, results)
			term(node.no, results)
		end,
		Return = function(node, results)
			if not results then
				wrong("a file without results that returns")
				return
			end
			expect_all(node.values, results, "result")
		end,
		Fail = function(node)
			expect(node.message, core.string, "error")
		end,
		File = function(node, _, bound)
			local given = others[node.file]
			if not given then
				wrong("no such file: " .. tostring(node.file))
				return node.body
			end
			count_files(given, 1)
			bound.files = bound.files or {}
			table.insert(bound.files, given)
			return node.body
		end,
		End = function(_, results)
			if results then
				wrong("a file with results that just ends")
				return
			end
			for var in pairs(scope) do
				provided.own[var] = true
			end
			for variables, count in pairs(from_files) do
				provided.others[#provided.others + 1] = count > 0 and variables or nil
			end
		end,
	}

	function term(node, results)
		local bound = {}
		while true do
			if not node or not terms[node.kind] then
				wrong("no term here: " .. tostring(node and node.kind))
				break
			end
			at = node.at or at
			local rest = terms[node.kind](node, results, bound)
			if not node.body or node.kind == "Join" then
				break
			end
			node = rest
		end
		for _, var in ipairs(bound) do
			scope[var] = nil
		end
		for _, given in ipairs(bound.files or {}) do
			count_files(given, -1)
		end
	end

	for _, result in ipairs(file.results or {}) do
		check_type(result)
	end
	term(file.body, file.results)
	return errors, provided
end

return core
