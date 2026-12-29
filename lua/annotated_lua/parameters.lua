-- Whether something says what each parameter is. One that the function only knows by its fields or methods has to be
-- stated: any table with such a field would do, whatever it is meant to be, and a typo would go unnoticed. The same goes
-- for what is in a parameter, as in a list that is gone through, and for what comes out of one that is called.
--
-- The rule is that of rustc and others, which need a type for every parameter; here only for those with fields.
--
-- parameters(types) -> { is_given, find, message }
--   is_given(type): whether the statement around a function literal hands something known to this parameter
--   find({ type, name, node, func }, file) -> what message() takes if it has to be stated, or nil. func: the Function. The
--     name "..." stands for all further ones
--   message(problem, around) -> the error. around: { name, type }[], the types in scope there
local in_order = require("annotated_lua.in_order")
local messages = require("annotated_lua.messages")
local similar = require("annotated_lua.errors").similar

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
			if kind == "prim" or kind == "literal" or kind == "table" and (demand.declared or (demand.view_of or demand).open)
				or kind == "union" and demand.name then
				result.is_known = true
			elseif kind == "union" then
				local is_known = true
				for _, member in ipairs(demand.members) do
					if member.kind == "var" then
						types.demands(member, visit, seen)
					elseif member.kind == "function" or member.kind == "table" then
						visit(member, site)
					end
					is_known = is_known and member.kind ~= "var" and member.kind ~= "function" and member.kind ~= "table"
				end
				result.is_known = result.is_known or is_known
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

	local function is_given(type)
		for _, lower in ipairs(type.lower) do
			if lower.kind ~= "var" and lower.kind ~= "nil" then
				return true
			end
		end
		return false
	end

	-- Whether values of this type have all of these fields or methods, except one.
	local function has(type, keys, except)
		for _, member in ipairs(type.kind == "union" and type.members or { type }) do
			for _, key in ipairs(keys) do
				if key ~= except and not (member.kind == "table"
					and (member.fields[key] or member.class and member.class.fields[key])) then
					return false
				end
			end
		end
		return true
	end

	-- What to write for a parameter that has fields with these keys: a list of the types that would do, or else an example.
	-- And the first key that no type has, with the one that it may be a typo of.
	local function advice(param, around, keys, form)
		local fitting, by_name = {}, {}
		for _, one in ipairs(around) do
			by_name[one.name] = true
			local is_case = false
			for _, key in ipairs(keys) do
				-- Who asks for a tag has more than one case.
				is_case = is_case or one.type.kind == "table" and one.type.fields[key] and one.type.fields[key].tag
			end
			if has(one.type, keys) and not is_case and param.name ~= "..." then
				fitting[#fitting + 1] = "is(" .. param.name .. ", " .. form:format(one.name) .. ")"
			end
		end
		table.sort(fitting)
		if #fitting > 0 and #fitting <= 4 then
			return fitting
		end
		local unknown, meant
		for _, key in ipairs(#fitting == 0 and keys or {}) do
			local is_found, names = false, {}
			for _, one in ipairs(around) do
				is_found = is_found or has(one.type, { key })
				-- A typo is likely if it is all that keeps a type of the program from fitting.
				for _, member in ipairs(one.type.file and has(one.type, keys, key) and (one.type.members or { one.type }) or {}) do
					for name in in_order(member.fields or {}) do
						names[#names + 1] = name
					end
				end
			end
			if not is_found then
				unknown, meant = key, similar(key, names)
				break
			end
		end
		return {}, messages.example(param.name, form, keys, by_name), unknown, meant
	end

	local function find(param, file)
		-- Only what the function itself does counts. What it hands on is asked about where that is used.
		local function find_in(type, form, words, seen)
			local found = look(type, seen)
			if found.is_known then
				return nil
			end
			local keys, places = {}, {}
			for _, field in ipairs(found.fields) do
				local site = field.site
				local node = site and (site.target_node or site.whole or site.node)
				if node and not places[field.key] and site.file == file and node.from >= param.func.from
					and node.to <= param.func.to then
					keys[#keys + 1] = field.key
					places[field.key] = { file = file, from = node.from, to = node.to, text = messages.label.unknown_field(field.key) }
				end
			end
			if #keys > 0 then
				table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
				return { param = param, file = file, keys = keys, places = places, form = form, words = words }
			end
			for _, part in ipairs(found.parts) do
				local problem = find_in(part.type, form:format(part.form), part.words or words, seen)
				if problem then
					return problem
				end
			end
		end
		return find_in(param.type, "%s", messages.parameter, {})
	end

	local function message(problem, around)
		local param = problem.param
		local fitting, example, unknown, meant = advice(param, around, problem.keys, problem.form)
		local text, help = messages.annotation_needed(problem.words(param.name), fitting, example)
		return { file = problem.file, from = param.node.from, to = param.name == "..." and param.node.from or param.node.to,
			message = text, help = meant and messages.did_you_mean(meant) or help, places = { problem.places[unknown] } }
	end

	return { is_given = is_given, find = find, message = message }
end
