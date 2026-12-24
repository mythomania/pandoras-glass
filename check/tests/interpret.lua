-- An interpreter for the programs of core.lua, as close to their rules as possible and not fast.
--
-- interpret(program, steps) -> outcome:
--   { results = value[] } or { failed = text }
--   wrong: what the program did that a checked one can't do. Then the core, or its check, is mistaken
--   endless: it took more than `steps` terms, where a long Map or String counts as several, or all memory
--   undetermined: it did something that Lua leaves open, such as taking the length of a list with gaps
-- Values: numbers, strings, booleans; interpret.NONE and { some = value }; { id, named, parts } for a record, with
-- { value = ... } for each field; { map = { key, value? }[] }, without a value for what was removed;
-- { case = Named, record }; { func, env } and { library = name, count }
local core = require("core")
local library = require("tests.library")
local boundary = require("tests.boundary")

local NONE = {}
local host = library()

local function find(name)
	local group, field = name:gsub("/.*", ""):match("^(%w+)%.(%w+)$")
	return group and host[group] and host[group][field] or host[name]
end

local function interpret(program, steps)
	local outcome = {}

	local function wrong(message)
		error({ wrong = message }, 0)
	end

	-- Environments are lists, so that a function keeps the variables it was made with.
	local function bind(env, var, value)
		if value == nil then
			wrong("no value for " .. tostring(var.name))
		end
		return { var = var, value = value, outer = env }
	end
	-- What files that have run had bound at their ends, and which these are.
	local from_files, has_run = {}, {}

	local function lookup(env, var)
		while env do
			if env.var == var then
				return env.value
			end
			env = env.outer
		end
		if from_files[var] ~= nil then
			return from_files[var]
		end
		wrong("the variable '" .. tostring(var.name) .. "' has no value")
	end

	local function atom_value(atom, env)
		if atom.constant ~= nil then
			return atom.constant
		elseif atom.none then
			return NONE
		end
		return lookup(env, atom)
	end

	local function equal(a, b)
		if type(a) == "table" and type(b) == "table" then
			if a.case then
				return equal(a.record, b.record)
			end
			return a == b or a.id ~= nil and a.id == b.id
		end
		return a == b
	end

	-- Maps --------------------------------------------------------------------------------------------------------

	local function entry_of(map, key)
		steps = steps - #map.map / 50
		for index, entry in ipairs(map.map) do
			if equal(entry.key, key) then
				return entry, index
			end
		end
		return nil
	end

	local function set(map, key, value)
		local entry = entry_of(map, key)
		if entry then
			entry.value = value
		elseif value ~= nil then
			map.map[#map.map + 1] = { key = key == 0 and 0 or key, value = value }
		end
	end

	-- The entries whose keys are positive whole numbers: how many, and the greatest key.
	local function extent(map)
		local count, greatest = 0, 0
		for _, entry in ipairs(map.map) do
			if entry.value ~= nil and type(entry.key) == "number" and entry.key >= 1 and entry.key % 1 == 0 then
				count, greatest = count + 1, math.max(greatest, entry.key)
			end
		end
		return count, greatest
	end

	local function length(map)
		local count, greatest = extent(map)
		if count ~= greatest then
			outcome.undetermined = true
		end
		local border = 0
		while entry_of(map, border + 1) and entry_of(map, border + 1).value ~= nil do
			border = border + 1
		end
		return border
	end

	-- Calls visit with a Lua table of the same contents, and takes over what it did to it.
	local function with_table(maps, visit)
		local tables = {}
		for index, map in ipairs(maps) do
			length(map)
			local copied = {}
			for _, entry in ipairs(map.map) do
				copied[entry.key] = entry.value
			end
			tables[index] = maps[2] == maps[1] and tables[1] or copied
		end
		local results = { pcall(visit, unpack(tables)) }
		for index, map in ipairs(maps) do
			for _, entry in ipairs(map.map) do
				entry.value = tables[index][entry.key]
			end
			local added = {}
			for key in pairs(tables[index]) do
				if not entry_of(map, key) then
					added[#added + 1] = key
				end
			end
			table.sort(added)
			for _, key in ipairs(added) do
				set(map, key, tables[index][key])
			end
		end
		return results
	end

	-- Calls -------------------------------------------------------------------------------------------------------

	-- Results of a call: a list of values; or nothing and the text of the error.
	local apply, view, wrapper

	local function to_lua(value)
		if value == NONE then
			return nil
		elseif type(value) == "table" and value.some ~= nil then
			return value.some
		end
		return value
	end

	-- What a function of Lua gave, as values of these types.
	local function from_lua(results, types)
		local values = {}
		for index, wanted in ipairs(types) do
			local value = results[index]
			if wanted.kind == "Optional" then
				values[index] = value == nil and NONE or { some = value }
			else
				values[index] = value
			end
		end
		return values
	end

	-- A function of the core as one of Lua. An error in it goes through as { failed = text }.
	local function as_lua(func, convert)
		return function(...)
			local args = {}
			for index = 1, #(func.params or func.func.params) do
				local arg = select(index, ...)
				args[index] = convert(arg, index)
			end
			local results, failed = apply(func, args, 0)
			if not results then
				error({ failed = failed }, 0)
			end
			return to_lua(results[1])
		end
	end

	local function error_text(problem)
		if type(problem) == "table" then
			if problem.failed then
				return problem.failed
			end
			error(problem, 0)
		end
		return problem
	end

	local operators = {
		["+"] = function(a, b) return a + b end, ["-"] = function(a, b) return a - b end,
		["*"] = function(a, b) return a * b end, ["/"] = function(a, b) return a / b end,
		["%"] = function(a, b) return a % b end, ["^"] = function(a, b) return a ^ b end,
		["&"] = bit.band, ["|"] = bit.bor, ["~"] = bit.bxor, ["<<"] = bit.lshift, [">>"] = bit.rshift, ["~>>"] = bit.arshift,
		negate = function(a) return -a end, complement = bit.bnot,
		["<"] = function(a, b) return a < b end, ["<="] = function(a, b) return a <= b end,
		[">"] = function(a, b) return a > b end, [">="] = function(a, b) return a >= b end,
		["s.."] = function(a, b) return a .. b end, number_to_string = tostring, equal = equal,
		truthy = function(a) return a ~= false end,
		for_goes_on = function(from, limit, step)
			for _ = from, limit, step do
				return true
			end
			return false
		end,
	}
	for _, name in ipairs({ "<", "<=", ">", ">=" }) do
		operators["s" .. name] = operators[name]
	end

	local constants = {
		["map.new"] = function()
			return { { map = {} } }
		end,
		["map.get"] = function(args)
			local entry = entry_of(args[1], args[2])
			return { entry and entry.value ~= nil and { some = entry.value } or NONE }
		end,
		["map.set"] = function(args)
			if args[2] ~= args[2] then
				return nil, "table index is NaN"
			end
			set(args[1], args[2], args[3])
			return {}
		end,
		["map.remove"] = function(args)
			if args[2] ~= args[2] then
				return nil, "table index is NaN"
			end
			set(args[1], args[2], nil)
			return {}
		end,
		["map.length"] = function(args)
			return { length(args[1]) }
		end,
		next = function(args)
			local map, index = args[1].map, 0
			if args[2] ~= NONE then
				local _
				_, index = entry_of(args[1], args[2].some)
				if not index then
					return nil, "invalid key to 'next'"
				end
			end
			for position = index + 1, #map do
				if map[position].value ~= nil then
					return { { some = map[position].key }, { some = map[position].value } }
				end
			end
			return { NONE, NONE }
		end,
		assert = function(args)
			local value = args[1]
			if value == NONE or value.some == false then
				return nil, "assertion failed!"
			end
			return { value.some }
		end,
		["assert/2"] = function(args)
			local value = args[1]
			if value == NONE or value.some == false then
				return nil, args[2] == NONE and "assertion failed!" or args[2].some
			end
			return { value.some, args[2] }
		end,
		attempt = function(args)
			local results, failed = apply(args[1], {}, 1)
			if results then
				return { { some = results[1] }, NONE }
			end
			return { NONE, { some = failed } }
		end,
		tostring = function(args)
			local value = to_lua(args[1])
			if type(value) == "table" and (value.func or value.library or value.native) then
				return { (tostring(value):gsub("^table", "function")) }
			end
			return { tostring(value) }
		end,
		type = function(args)
			local value = to_lua(args[1])
			if type(value) == "table" and (value.func or value.library or value.native) then
				return { "function" }
			end
			return { type(value) }
		end,
		["string.gmatch"] = function(args, count)
			local ran, iterator = pcall(host.string.gmatch, args[1], args[2])
			if not ran then
				return nil, iterator
			end
			return { { iterator = iterator, count = count } }
		end,
		["string.gsub/Map"] = function(args)
			local results = with_table({ args[3] }, function(map)
				return host.string.gsub(args[1], args[2], map, to_lua(args[4]))
			end)
			if not results[1] then
				return nil, results[2]
			end
			return { results[2], results[3] }
		end,
		["string.gsub/Function"] = function(args)
			local called = as_lua(args[3], function(capture, index)
				if index == 1 then
					return capture
				end
				return capture == nil and NONE or { some = capture }
			end)
			local ran, text, count = pcall(host.string.gsub, args[1], args[2], called, to_lua(args[4]))
			if not ran then
				return nil, error_text(text)
			end
			return { text, count }
		end,
		["table.sort/2"] = function(args)
			local results = with_table({ args[1] }, function(list)
				host.table.sort(list, as_lua(args[2], function(item)
					return item
				end))
			end)
			if not results[1] then
				return nil, error_text(results[2])
			end
			return {}
		end,
		["table.move"] = function(args)
			local to = args[5] == NONE and args[1] or args[5].some
			local results = with_table({ args[1], to }, function(from, target)
				host.table.move(from, args[2], args[3], args[4], target)
			end)
			if not results[1] then
				return nil, results[2]
			end
			return { to }
		end,
	}
	constants.weak_map = constants["map.new"]
	function constants.texts(args)
		local texts = {}
		for index, value in ipairs(args[1].list) do
			value = to_lua(value)
			local text = tostring(value)
			if type(value) == "table" then
				text = (value.func or value.library or value.native or value.iterator) and "function" or "table"
			end
			texts[index] = { key = index, value = text }
		end
		while #texts > 0 and texts[#texts].value == "nil" do
			texts[#texts] = nil
		end
		return { { map = texts } }
	end
	function constants.finally(args)
		local results, failed = apply(args[3], { args[4] }, 1)
		local ran, why = apply(args[1], { args[2], results and NONE or { some = failed } }, 0)
		if not ran then
			return nil, why
		end
		return results, failed
	end
	for _, name in ipairs({ "table.concat", "table.insert", "table.insert/3", "table.remove", "table.sort" }) do
		constants[name] = function(args)
			local results = with_table({ args[1] }, function(list)
				local others = {}
				for index = 2, #args do
					others[index - 1] = to_lua(args[index])
				end
				return find(name)(list, unpack(others, 1, #args - 1))
			end)
			if not results[1] then
				return nil, results[2]
			end
			return from_lua({ unpack(results, 2, 10) }, core.library[name].results)
		end
	end

	local function call_library(name, args, count, iterator_count)
		if operators[name] then
			return { operators[name](unpack(args)) }
		elseif constants[name] then
			return constants[name](args, iterator_count)
		end
		local given, constant = {}, core.library[name]
		for index = 1, #args do
			given[index] = to_lua(args[index])
		end
		local results = { pcall(find(name), unpack(given, 1, #args)) }
		if not results[1] then
			return nil, results[2]
		end
		local types = {}
		for index = 1, count do
			types[index] = constant.results[index] or constant.unlimited
		end
		return from_lua({ unpack(results, 2, count + 1) }, types)
	end

	local execute

	function apply(func, args, count)
		if type(func) ~= "table" then
			wrong("a call of a " .. type(func))
		elseif func.iterator then
			local ran, results = pcall(function()
				return { func.iterator() }
			end)
			if not ran then
				return nil, results
			end
			local values = {}
			for index = 1, func.count do
				values[index] = results[index] == nil and NONE or { some = results[index] }
			end
			return values
		elseif func.native then
			return func.native(args)
		elseif func.library then
			return call_library(func.library, args, #core.library[func.library].results)
		elseif not func.func then
			wrong("a call of a record")
		elseif #func.func.params ~= #args then
			wrong("a call with " .. #args .. " arguments")
		end
		local env = func.env
		for index, param in ipairs(func.func.params) do
			env = bind(env, param, args[index])
		end
		return execute(func.func.body, env)
	end

	-- Values and terms --------------------------------------------------------------------------------------------

	local function part_of(record, key)
		if type(record) ~= "table" or not record.parts or record.parts[key] == nil then
			wrong("no part '" .. tostring(key) .. "'")
		end
		return record.parts[key]
	end

	-- The parts of a record under another type of it.
	function view(from, named)
		if from.named == named or named.kind ~= "Named" then
			return from
		end
		local record = { id = from.id, named = named, parts = {}, whole = from.whole or from }
		for key, part in pairs(named.parts) do
			local own = part_of(from, key)
			if part.how == "method" and not own.method then
				own = { method = wrapper.read(own), self = from }
			end
			record.parts[key] = own
		end
		return record
	end
	wrapper = boundary({ NONE = NONE, view = view, wrong = wrong, apply = function(func, args, count)
		return apply(func, args, count)
	end })

	local evaluators = {
		Wrap = function(value, env)
			local special = {}
			for key, own in pairs(value.special) do
				special[key] = lookup(env, own)
			end
			return wrapper.wrap(atom_value(value.value, env), value.way, lookup(env, value.around), special)
		end,
		Atom = function(value, env)
			return atom_value(value.value, env)
		end,
		Some = function(value, env)
			return { some = atom_value(value.value, env) }
		end,
		Function = function(value, env)
			return { func = value, env = env }
		end,
		Ref = function(value, env)
			return { value = atom_value(value.value, env) }
		end,
		Get = function(value, env)
			return atom_value(value.ref, env).value
		end,
		Read = function(value, env)
			return wrapper.read(part_of(atom_value(value.record, env), value.key))
		end,
		Id = function()
			return {}
		end,
		New = function(value, env)
			local record = { id = {}, named = value.type, parts = {}, has_metatable = value.methods ~= nil }
			for key, part in pairs(value.type.parts) do
				if part.how == "tag" then
					record.parts[key] = { tag = part.value }
				elseif part.how == "field" then
					record.parts[key] = { value = atom_value(value.fields[key], env) }
				else
					record.parts[key] = { method = atom_value(value.methods[key], env), self = record }
				end
			end
			return record
		end,
		Entries = function(value, env)
			local record = { id = atom_value(value.id, env), named = value.type, parts = {} }
			for key in pairs(value.type.parts) do
				record.parts[key] = { value = atom_value(value.entries[key], env) }
			end
			return record
		end,
		View = function(value, env)
			return view(atom_value(value.value, env), value.type)
		end,
		Inject = function(value, env)
			local from = atom_value(value.value, env)
			return from.case and from or { case = from.named, record = from }
		end,
		Library = function(value)
			return { library = value.name }
		end,
		Instance = function(value, env)
			return lookup(env, value.value)
		end,
	}

	local function call_results(term, env)
		local args, callee = {}, term.callee
		for index, atom in ipairs(term.args) do
			args[index] = atom_value(atom, env)
		end
		if callee.library then
			-- Which key comes first is open. What `pairs` runs is up to the program: it hands a variable to `next`.
			if callee.library == "next" and term.args[2].none then
				local count = 0
				for _, entry in ipairs(args[1].map) do
					count = count + (entry.value ~= nil and 1 or 0)
				end
				outcome.undetermined = outcome.undetermined or count > 1
			end
			local iterated = term.vars[1] and term.vars[1].type
			return call_library(callee.library, args, #term.vars, iterated and iterated.results and #iterated.results)
		elseif callee.method then
			local part = part_of(atom_value(callee.of, env), callee.method)
			return apply(part.method, { part.self, unpack(args, 1, #args) }, #term.vars)
		end
		return apply(atom_value(callee.atom, env), args, #term.vars)
	end

	-- Returns the results, or nothing and the text of the error.
	function execute(term, env)
		while true do
			steps = steps - 1
			if steps < 0 then
				error({ endless = true }, 0)
			end
			local kind = term.kind
			if kind == "Let" then
				local value, failed = evaluators[term.value.kind](term.value, env)
				if value == nil and failed then
					return nil, failed
				end
				env = bind(env, term.var, value)
				term = term.body
			elseif kind == "Call" then
				local results, failed = call_results(term, env)
				if not results then
					return nil, failed
				end
				for index, var in ipairs(term.vars) do
					steps = steps - (type(results[index]) == "string" and #results[index] / 100 or 0)
					env = bind(env, var, results[index])
				end
				term = term.body
			elseif kind == "Functions" then
				local functions = {}
				for index, item in ipairs(term.list) do
					functions[index] = { func = item.value }
					env = bind(env, item.var, functions[index])
				end
				for _, func in ipairs(functions) do
					func.env = env
				end
				term = term.body
			elseif kind == "Set" then
				atom_value(term.ref, env).value = atom_value(term.value, env)
				term = term.body
			elseif kind == "Write" then
				local part = part_of(atom_value(term.record, env), term.key)
				if part.value == nil and not part.set then
					wrong("an assignment to a part that is no field")
				elseif part.set then
					local failed = part.set(atom_value(term.value, env))
					if failed then
						return nil, failed
					end
				else
					part.value = atom_value(term.value, env)
				end
				term = term.body
			elseif kind == "Join" then
				local target = { term = term }
				env = bind(env, term.label, target)
				target.env = env
				term = term.rest
			elseif kind == "Jump" then
				local target, args = lookup(env, term.label), {}
				for index, atom in ipairs(term.args) do
					args[index] = atom_value(atom, env)
				end
				env = target.env
				for index, param in ipairs(target.term.params) do
					env = bind(env, param, args[index])
				end
				term = target.term.body
			elseif kind == "Case" then
				local value = atom_value(term.value, env)
				if value == NONE then
					term = term.none
				elseif type(value) ~= "table" or value.some == nil then
					wrong("a case of something that is no Optional")
				else
					env = bind(env, term.var, value.some)
					term = term.some
				end
			elseif kind == "Switch" then
				local value, found = atom_value(term.value, env), nil
				for _, case in ipairs(term.cases) do
					if case.type == value.case then
						found = case
					end
				end
				if not found then
					wrong("a value that is none of the cases")
				end
				env = bind(env, found.var, value.record)
				term = found.body
			elseif kind == "If" then
				local value = atom_value(term.test, env)
				if type(value) ~= "boolean" then
					wrong("a test that is no Boolean")
				end
				term = value and term.yes or term.no
			elseif kind == "Return" then
				local results = {}
				for index, atom in ipairs(term.values) do
					results[index] = atom_value(atom, env)
				end
				return results
			elseif kind == "File" then
				if not has_run[term.file] then
					has_run[term.file] = true
					local ended, failed = execute(program.files[term.file].body, nil)
					if not ended then
						return nil, failed
					end
				end
				term = term.body
			elseif kind == "End" then
				while env do
					from_files[env.var], env = env.value, env.outer
				end
				return {}
			elseif kind == "Fail" then
				return nil, atom_value(term.message, env)
			else
				wrong("no such term: " .. tostring(kind))
			end
		end
	end

	local ran, results, failed = pcall(execute, program.files[program.main].body, nil)
	if not ran then
		if type(results) == "table" then
			outcome.wrong, outcome.endless = results.wrong, results.endless
		else
			outcome.endless = tostring(results):find("not enough memory", 1, true) ~= nil
			outcome.wrong = not outcome.endless and tostring(results) or nil
		end
	elseif results then
		outcome.results, outcome.read = results, wrapper.read
	else
		outcome.failed = failed
	end
	return outcome
end

return { run = interpret, NONE = NONE }
