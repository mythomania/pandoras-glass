-- Whether something says what each parameter is. One that the function only knows by its fields or methods has to be
-- stated: any table with such a field would do, whatever it is meant to be, and a typo would go unnoticed. The same goes
-- for what is in a parameter, as in a list that is gone through, and for what comes out of one that is called.
--
-- The rule is that of rustc and others, which need a type for every parameter; here only for those with fields.
--
-- parameters(types) -> { is_given, check }
--   is_given(type, enclosing): whether the statement around a function literal gives this parameter its type: it hands over
--     something known, or something out of a parameter of a function around it, which is asked about itself.
--     enclosing: the types of those
--   check(list, file, types_around, report): reports each that has to be stated. list: { type, name, node, func,
--     is_known? }[], where func is the Function, and name "..." stands for all further ones.
--     types_around(param) -> { name, type }[]: the types in scope there
local in_order = require("in_order")
local messages = require("messages")
local similar = require("errors").similar

local function is_number(key)
	return type(key) == "number"
end

return function(types)
	-- What is known of a type from how it is used: { is_known?, fields = { key, site }[], parts = { type, form }[] }.
	-- form: how to write the type of the whole with that of the part, words: how messages call it, or nil if it is the whole
	local function look(type, seen)
		local result = { fields = {}, parts = {} }
		local function part(of, form, words)
			if of then
				result.parts[#result.parts + 1] = { type = of, form = form, words = words }
			end
		end
		local function visit(demand, site)
			local kind = demand.kind
			if kind == "prim" or kind == "literal" or kind == "table" and (demand.declared or demand.open) then
				result.is_known = true
			elseif kind == "union" then
				local is_known = true
				for _, member in ipairs(demand.members) do
					is_known = is_known and (member.kind ~= "table" or member.declared or member.open)
						and member.kind ~= "var" and member.kind ~= "function"
				end
				if is_known then
					result.is_known = true
				else
					for _, member in ipairs(demand.members) do
						if member.kind == "var" then
							types.demands(member, visit, seen)
						elseif member.kind == "function" or member.kind == "table" then
							visit(member, site)
						end
					end
				end
			elseif kind == "table" then
				for key in in_order(demand.fields) do
					result.fields[#result.fields + 1] = { key = key, site = site }
				end
				if demand.index then
					local key, value = demand.index.key, demand.index.value
					local is_list = key.get == types.NUMBER or types.is_number(key.set or key.get)
					part(value.get, is_list and "List(%s)" or "Map(String, %s)", messages.items_of)
					part(key.get, "Map(%s, String)", messages.keys_of)
				end
			elseif kind == "function" then
				for _, one in ipairs(demand.results) do
					part(one, "Function({ ... }, { %s })", messages.result_of)
				end
			elseif kind == "split" then
				-- `type(x) == "string"` says what it is there.
				if demand.test.kind ~= "type" or demand.test.name == "table" or demand.test.name == "function" then
					part(demand.yes, "%s")
				end
				part(demand.no, "%s")
			end
		end
		types.demands(type, visit, seen)
		return result
	end

	local function is_given(type, enclosing)
		for _, lower in ipairs(type.lower) do
			if lower.kind ~= "var" and lower.kind ~= "nil" then
				return true
			end
		end
		local seen = {}
		local function follow(one)
			local found = look(one, seen)
			for _, inner in ipairs(not found.is_known and found.parts or {}) do
				follow(inner.type)
			end
		end
		for _, outer in ipairs(enclosing) do
			if outer ~= type then
				follow(outer)
			end
		end
		return seen[type] == true
	end

	-- Whether values of this type have such a field or method.
	local has
	function has(type, key)
		if type.kind == "union" then
			for _, member in ipairs(type.members) do
				if member.kind ~= "table" or not has(member, key) then
					return false
				end
			end
			return true
		end
		return type.fields[key] ~= nil or type.class ~= nil and type.class.fields[key] ~= nil
	end

	-- What could be written: a list. And the first of the keys that no type has, with the one that it may be a typo of.
	local function options(param, around, keys, form)
		local fitting = {}
		for _, one in ipairs(around) do
			local fits = true
			for _, key in ipairs(keys) do
				fits = fits and has(one.type, key)
				-- Who asks for a tag has more than one case.
				fits = fits and (one.type.kind == "union" or not one.type.fields[key] or not one.type.fields[key].tag)
			end
			if fits and param.name ~= "..." then
				fitting[#fitting + 1] = "is(" .. param.name .. ", " .. form:format(one.name) .. ")"
			end
		end
		table.sort(fitting)
		if #fitting > 0 then
			return #fitting <= 4 and fitting or {}
		end
		for _, key in ipairs(keys) do
			local names, is_found = {}, false
			for _, one in ipairs(around) do
				is_found = is_found or has(one.type, key)
				for name in in_order(one.type.kind == "table" and one.type.fields or {}) do
					names[#names + 1] = name
				end
			end
			if not is_found then
				return {}, key, similar(key, names)
			end
		end
		return {}
	end

	-- An annotation that would do, for a parameter that has fields with these keys.
	local function example(param, form, keys, around)
		local type, declaration = "List(String)", ""
		if not is_number(keys[1]) then
			type = (form ~= "%s" or param.name == "...") and "Item" or param.name:gsub("^%l", string.upper)
			for _, one in ipairs(around) do
				type = one.name == type and type .. "Type" or type
			end
			local fields = {}
			for index = 1, math.min(#keys, 3) do
				fields[index] = tostring(keys[index]) .. " = ..."
			end
			declaration = type .. " = { " .. table.concat(fields, ", ") .. " }; "
		end
		type = form:format(type)
		return declaration .. (param.name == "..." and "is_function(f, { Rest(" .. type .. ") }, { ... })"
			or "is(" .. param.name .. ", " .. type .. ")")
	end

	local function check(list, file, types_around, report)
		local blamed = {}

		-- Only what the function itself does counts. What it hands on is asked about where that is used.
		local function check_one(param, type, form, words, seen)
			local found = look(type, seen)
			if found.is_known then
				return
			end
			local keys, places, has_key = {}, {}, {}
			for _, field in ipairs(found.fields) do
				local site = field.site
				local node = site and (site.target_node or site.whole or site.node)
				local is_inside = node and site.file == file and node.from >= param.func.from and node.to <= param.func.to
				if node and not blamed[site] and is_inside then
					blamed[site] = true
					if not has_key[field.key] then
						has_key[field.key] = true
						keys[#keys + 1] = field.key
						places[field.key] = { file = site.file, from = node.from, to = node.to }
					end
				end
			end
			if #keys > 0 then
				table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
				local fitting, unknown, meant = options(param, types_around(param), keys, form)
				local written = example(param, form, keys, types_around(param))
				local message, help = messages.annotation_needed(words(param.name), fitting, written)
				local place = unknown and places[unknown]
				if place then
					place.text = is_number(unknown) and messages.label.used_as("List")
						or messages.label.unknown_field(unknown)
				end
				report({ file = file, from = param.node.from, to = param.name == "..." and param.node.from or param.node.to,
					message = message, help = meant and messages.did_you_mean(meant) or help, places = { place } })
				return
			end
			for _, part in ipairs(found.parts) do
				check_one(param, part.type, form:format(part.form), part.words or words, seen)
			end
		end

		for _, param in ipairs(list) do
			if not param.is_known then
				check_one(param, param.type, "%s", messages.parameter, {})
			end
		end
	end

	return { is_given = is_given, check = check }
end
