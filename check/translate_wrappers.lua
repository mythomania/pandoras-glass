-- The part of translate.lua for `caretaker`, `membrane`, `finally` and `texts`: section 3 of docs/types.md, "Wrappers".
-- Adds them to tools.special, and returns { check_needs, compared }, which only do something in the last pass.
--
-- What a generic function does with the values of a type parameter is found then, too. It is known before it is asked for,
-- as a definition is gone through before those that use it. A Parameter has:
--   needs: see core.lua. is_compared: whether they are compared, or are keys
--   places: { wrapped, compared }, where: a place, or the Parameter of another function that does it
local any_number = require("any_number")
local core = require("core")
local wording = require("wording")
local locals = require("locals")
local wrapping = require("wrapping")

local constant_key = locals.constant_key
local ipairs, table, tostring, unpack = ipairs, table, tostring, unpack
local func_type, optional, same = core.func, core.optional, core.same
local STRING, BOOLEAN = core.string, core.boolean
local counted, with_article = wording.counted, wording.type

return function(tools)
	local now, special, is_learning = tools.now, tools.special, tools.is_learning
	local report, report_missing, code = tools.report, tools.report_missing, tools.code
	local value, arguments, convert, call = tools.value, tools.arguments, tools.convert, tools.call
	local let, emit, new_var, settle = tools.let, tools.emit, tools.new_var, tools.settle
	local function_value, signature, as_results = tools.function_value, tools.signature, tools.as_results
	local unknown_results, has_unknown = tools.unknown_results, tools.has_unknown
	local binding_of, read_binding = tools.binding_of, tools.read_binding
	local UNKNOWN, ANY = tools.UNKNOWN, tools.ANY

	-- Whether a wrapper can be made here: not in the table of a caretaker. By hand, what is handed on another way, or what
	-- goes back in, is forgotten easily.
	local function refuse_half(node, name)
		local is_half = now().in_table and not is_learning()
		if is_half then
			report(node, "'" .. name .. "' in the table of a caretaker makes half a membrane", {
				text = "use 'membrane' for the whole object: it wraps all that goes through, in both directions" })
		end
		return not is_half
	end

	-- Reports why a type can't be wrapped. problem, owner, key, about: what wrapping.problem says. name: what takes it
	local function report_no_wrap(node, found, name, problem, owner, key, about, places)
		if about and has_unknown(about) then
			return
		end
		local start, text, message = "'" .. name .. "' ", nil, nil
		local at = owner and owner.parts[key].at
		if problem == "type" or problem == "none" then
			message = start .. "takes an object, something with functions, but " .. code(node) .. " is " .. with_article(found)
				.. (problem == "none" and ", which has none, or none that is always there" or "")
		else
			message = start .. "can't take " .. with_article(found) .. ", because of '" .. key .. "' of " .. owner.name .. ": in "
				.. with_article(about) .. " there can be objects that would work without the membrane"
			local is_list = owner.parts[key].how == "method" and about.kind == "Map" and about.value.kind ~= "Function"
			text = is_list and "'Given(" .. core.show(about) .. ")' in '" .. key .. "' says that it is made for who gets it"
				or "hand it on as a type that doesn't have '" .. key .. "', with an 'extends'"
		end
		if at then
			places = { at, unpack(places or {}) }
		end
		report(node, message, { text = text, places = places })
	end

	local function place_of(node, text)
		return { file = now().file.path, from = node.from, to = node.to, text = text, code = code(node) }
	end

	local function set_place(param, which, at)
		param.places = param.places or {}
		param.places[which] = at
	end

	-- Notes that values of a type are compared by `==`, or are keys of the Map that `node` reads or writes. at?: the
	-- Parameter of the generic function that does it
	local function compared(found, node, at)
		if is_learning() then
			return
		end
		found = found.kind == "Optional" and found.of or found
		for _, one in ipairs(found.kind == "OneOf" and found.cases or { found }) do
			if one.kind == "Named" then
				now().file.objects.compared(one, at or place_of(node))
			elseif one.kind == "Parameter" and not one.is_compared then
				one.is_compared = true
				set_place(one, "compared", at or place_of(node))
			end
		end
	end

	-- Notes that values of a type are wrapped, or reports why they can't be. at?: as for `compared`. Returns whether all
	-- is well.
	local function wrapped(found, way, node, name, at)
		if found.kind == "Parameter" and not any_number.is(found) then
			if not is_learning() and found.needs ~= "membrane" then
				found.needs = way
				set_place(found, "wrapped", at or place_of(node, "wrapped here"))
			end
			return true
		end
		local objects = {}
		local problem, about, owner, key = wrapping.problem(found, way, objects)
		if problem then
			local from = at
			while from and from.kind == "Parameter" do
				from = from.places.wrapped
			end
			report_no_wrap(node, found, name, problem, owner, key, about, { from })
		elseif not is_learning() then
			for _, object in ipairs(objects) do
				now().file.objects.wrapped(object, place_of(node))
			end
		end
		return not problem
	end

	-- For a use of a generic function: does the same for what it does with the types that it gets.
	-- node_of(param) -> the argument that said what it is, or nothing
	local function check_needs(type_params, type_args, node, name, node_of)
		for index, param in ipairs(not is_learning() and type_params or {}) do
			local given = type_args[index]
			if given ~= UNKNOWN and given ~= ANY then
				if (param.needs == "caretaker" or param.needs == "membrane") and refuse_half(node, name) then
					wrapped(given, param.needs, node_of(param) or node, name, param)
				end
				if param.is_compared then
					compared(given, node, param)
				end
			end
		end
	end

	function special.texts(nodes, given, node)
		local rest = core.library.texts.params[1]
		given = arguments(nodes, given, function(index)
			return index == 1 and rest or nil
		end)
		if #given ~= 1 or not any_number.is(given[1].type) then
			if #given ~= 1 or given[1].type ~= UNKNOWN then
				report(node, "'texts' takes a whole '...', or all that 'call' gives")
			end
			return unknown_results(node)
		end
		return as_results(call({ library = "texts" }, { given[1].atom }, core.library.texts.results, { given[1].type }, node),
			node)
	end

	-- What `caretaker` and `membrane` call around each function of an object. Returns the variable of a function that is
	-- generic in what those take and give, or nothing.
	local function around_of(node, way)
		local is_deep = way == "membrane"
		if node.type ~= "Function" or #node.params ~= (is_deep and 3 or 2) or not node.vararg then
			report(node, "'" .. way .. "' takes a function that is written here, as 'function(" .. (is_deep and "is_inward, " or "")
				.. "name, call, ...)'")
			if node.type == "Function" then
				function_value(node, { params = { UNKNOWN, UNKNOWN, UNKNOWN, UNKNOWN }, results = { UNKNOWN } })
			end
			return nil
		end
		local takes, gives = any_number.of(now().file.any_number, node)
		local inner = func_type({ STRING, func_type({ takes }, { gives }), takes }, { gives })
		if is_deep then
			table.insert(inner.params, 1, BOOLEAN)
		end
		local var = new_var(way, inner)
		var.type_params = { takes, gives }
		local item = { var = var }
		emit({ kind = "Functions", list = { item } })
		item.value = function_value(node, { params = inner.params, results = inner.results, has_written_results = true,
			takes_rest = true, is_around = true })
		return var
	end


	-- Translates the function that stands for `key` of `named`. Returns its variable, or nothing after an error.
	local function stands_for(named, key, called, node)
		local is_method = named.parts[key].how == "method"
		local self = is_method and wrapping.self_type(now().file.self_types, node, named)
		local given = is_method and func_type({ self, unpack(called.params) }, called.results) or called
		local wanted = func_type({ given, unpack(given.params) }, called.results)
		if #node.params ~= #wanted.params then
			report(node, "what stands for '" .. key .. "' takes 'call'" .. (is_method and ", 'self'" or "") .. " and "
				.. counted(#called.params, "argument") .. ", but this function takes " .. counted(#node.params, "parameter"), {
				places = { named.parts[key].at } })
			return nil
		end
		local var = new_var(key, wanted)
		var.type_params = self and { self } or nil
		local item = { var = var }
		emit({ kind = "Functions", list = { item } })
		local found
		local was_in_table = now().in_table
		now().in_table = true
		item.value, found = function_value(node, signature(node, nil, wanted))
		now().in_table = was_in_table
		if found == UNKNOWN or has_unknown(found) or has_unknown(wanted) then
			return nil
		elseif not same(found, wanted) and not settle(found, wanted, node) then
			local text = "gives " .. (#found.results == 1 and with_article(found.results[1])
				or counted(#found.results, "result"))
			if same(func_type(found.params, {}), func_type(wanted.params, {})) then
				report(node, "'" .. key .. "' of " .. named.name .. " gives " .. (#called.results == 1
					and with_article(called.results[1]) or counted(#called.results, "result")) .. ", but what stands for it " .. text, {
					places = { named.parts[key].at } })
			else
				report(node, "what stands for '" .. key .. "' of " .. named.name .. " has to be " .. with_article(wanted) .. ", but is "
					.. with_article(found), { places = { named.parts[key].at } })
			end
			return nil
		end
		return var
	end

	-- `finally(after, what, call, ...)`
	function special.finally(nodes, _, node)
		local call_node, rest = nodes[3], now().frame.rest
		local binding = call_node and call_node.type == "Name" and binding_of(call_node)
		local after, after_type, what, what_type
		if nodes[1] then after, after_type = value(nodes[1]) end
		if nodes[2] then what, what_type = value(nodes[2]) end
		local called = binding and binding.type
		if #nodes ~= 4 or nodes[4].type ~= "Vararg" or not rest or not called or called.kind ~= "Function"
			or called.params[1] ~= rest.type then
			report(node, "'finally' takes a function, a value for it, 'call' and '...', as in 'finally(after, name, call, ...)'")
			return unknown_results(node)
		elseif after_type == UNKNOWN or what_type == UNKNOWN then
			return unknown_results(node)
		end
		local given = after_type.kind == "Function" and after_type.params[1]
		local wanted = given and func_type({ given, optional(STRING) }, {})
		if not wanted or given.kind == "Optional" or not same(after_type, wanted) then
			if not (wanted and settle(after_type, wanted, nodes[1])) then
				report(nodes[1], "'finally' calls this with its second argument and an Optional(String), but "
					.. code(nodes[1]) .. " is " .. with_article(after_type))
			end
			return unknown_results(node)
		end
		what = convert(what, what_type, given, nodes[2], nil, "argument", 1, node)
		local atom = read_binding(binding)
		return as_results(call({ library = "finally" }, { after, what, atom, rest }, called.results,
			{ given, rest.type, called.results[1] }, node), node)
	end

	for _, way in ipairs({ "caretaker", "membrane" }) do
		special[way] = function(nodes, _, node)
			if #nodes < 2 or #nodes > (way == "membrane" and 2 or 3) then
				report(node, "'" .. way .. "' takes an object"
					.. (way == "membrane" and " and a function" or ", a function, and maybe a table")
					.. ", but gets " .. counted(#nodes, "argument"), way == "membrane" and #nodes == 3 and { text =
					"a function for single methods would need one for each object that goes through: 'around' gets the name" } or nil)
				return unknown_results(node)
			elseif not refuse_half(node, way) then
				return unknown_results(node)
			end
			local atom, found = value(nodes[1])
			local special_node, made = nodes[3], {}
			local is_good = found ~= UNKNOWN
			if found.kind == "Optional" then
				report_missing(nodes[1])
				is_good = false
			end
			if special_node and special_node.type ~= "Table" then
				report(special_node, "the third argument of '" .. way .. "' has to be a table that is written here")
				is_good = false
			elseif is_good and special_node and found.kind ~= "Named" then
				report(special_node, "nothing is known about the functions of " .. code(nodes[1]) .. " here, so none can be replaced")
				is_good = false
			end
			for _, item in ipairs(special_node and special_node.type == "Table" and special_node.items or {}) do
				local key = item.key and constant_key(item.key)
				local called = is_good and key and wrapping.function_at(found, key)
				if is_good and not called then
					report(item, found.name .. " has no function '" .. (key and tostring(key) or "?") .. "'")
				elseif item.value.type ~= "Function" then
					report(item.value, "a function is wanted that is written here, as 'function(call, ...)'")
				elseif called then
					made[key] = stands_for(found, key, called, item.value)
				end
			end
			is_good = is_good and wrapped(found, way, nodes[1], way)
			local around = around_of(nodes[2], way)
			if not is_good or not around then
				return unknown_results(node)
			end
			return { { atom = let({ kind = "Wrap", way = way, value = atom, around = around, special = made }, found, "wrapped"),
				type = found, node = node } }
		end
	end

	return { check_needs = check_needs, compared = compared }
end
