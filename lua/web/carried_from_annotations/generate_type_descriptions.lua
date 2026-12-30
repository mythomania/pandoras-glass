-- Makes the types of an interface as data (lua/web/type_descriptions.lua) from its annotations.
--
--   types.write(watched, parse, name, read) -> the text of the module; as with lua/web/carried_from_annotations/generate_codec.lua, which refuses what can't be carried
local M = {}

local GIVEN = { String = '{ discriminator = "text", sensitivity = "nothing private" }', Number = '{ discriminator = "number" }', Boolean = '{ discriminator = "yes or no" }' }
local OF_RESULTS = { NoValue = '{ discriminator = "nothing" }', Login = '{ discriminator = "login" }', DataLoss = '{ discriminator = "loss" }', Content = '{ discriminator = "text", sensitivity = "content" }', Password = '{ discriminator = "text", sensitivity = "a password" }' }
local AROUND = { List = '{ discriminator = "list", element_type = %s }', Optional = '{ discriminator = "optional", value_type = %s }', ["results.WithDataLosses"] = '{ discriminator = "with losses", value_type = %s }' }

function M.write(watched, parse, name, read)
	local own = watched.analyze(parse, name, read)
	local types, out, needed = own.types, {}, {}
	local function put(text, ...) out[#out + 1] = select("#", ...) > 0 and text:format(...) or text end
	local function kind(node)
		if node.type == "String" then return ('{ discriminator = "just", text = %q }'):format(node.value) end
		local special = own.of_results(node)
		if special and OF_RESULTS[special] then return OF_RESULTS[special] end
		node = own.named(node)
		local other, other_name = own.other_of(node)
		if other then
			needed[other.declared.short] = other.declared.name
			return ('{ discriminator = "type", name = "%s.%s" }'):format(other.declared.name, other_name)
		end
		if node.type == "Name" then
			if types[node.name] then return ('{ discriminator = "type", name = "%s.%s" }'):format(name, node.name) end
			if GIVEN[node.name] then return GIVEN[node.name] end
		elseif node.type == "Call" then
			local called, args = own.call_of(node)
			if AROUND[called] then return AROUND[called]:format(kind(args[1])) end
		end
		own.fail(node, "this type")
	end
	local function record(own_name, node)
		put('\t["%s.%s"] = { discriminator = "record",', name, own_name)
		local fields, functions, key = {}, {}, nil
		for _, item in ipairs(node.items) do
			local field, value = item.key.value, item.value
			local called, is_optional = own.function_of(value)
			if called then
				local call, marks = own.by_field[own_name][field], called.marks or {}
				if call.way ~= "compared" then
					local gives = kind(call.gives)
					if call.way == "listed" then gives = ('{ discriminator = "part", element_type = %s }'):format(gives) end
					functions[#functions + 1] = ('\t\t\t{ name = "%s", side_effects = "%s", destroys = %s, response_type = "%s", parameter_type = %s, result_type = %s, is_optional = %s },'):format(field,
						marks.ReadOnly and "reads" or marks.Idempotent and "can repeat" or "changes", tostring(marks.Destructive == true), call.way, call.given and kind(call.given) or "nil", gives, tostring(is_optional))
				end
			else
				local around, inner = own.call_of(value)
				local marks = value.marks or around == "Optional" and inner[1].marks
				if marks and marks.Key then key = field end
				fields[#fields + 1] = ('\t\t\t{ name = "%s", data_type = %s },'):format(field, kind(value))
			end
		end
		for _, one in ipairs({ { "fields", fields }, { "functions", functions } }) do
			if #one[2] == 0 then put("\t\t%s = {},", one[1]) else
				put("\t\t%s = {", one[1])
				for _, line in ipairs(one[2]) do put("%s", line) end
				put("\t\t},")
			end
		end
		local counts_as = {}
		for i, one in ipairs(own.declared.extended[own_name] or {}) do counts_as[i] = ('"%s.%s"'):format(name, one) end
		put('\t\tkey = %s, counts_as = { %s } },', key and ("%q"):format(key) or "nil", table.concat(counts_as, ", "))
	end
	for _, own_name in ipairs(own.declared.order) do
		local node = types[own_name]
		if node.type == "Table" then record(own_name, node) else
			local called, args = own.call_of(node)
			if called ~= "OneOf" then own.fail(node, "this type") end
			local all, field = {}, nil
			for i, one in ipairs(args) do
				if one.type == "String" then all[i] = ("%q"):format(one.value) else
					all[i] = ('"%s.%s"'):format(name, one.name)
					for _, item in ipairs(types[one.name].items) do if item.value.type == "String" then field = field or item.key.value end end
				end
			end
			if field then put('\t["%s.%s"] = { discriminator = "cases", field = "%s", case_names = { %s } },', name, own_name, field, table.concat(all, ", "))
			else put('\t["%s.%s"] = { discriminator = "choice", allowed_values = { %s } },', name, own_name, table.concat(all, ", ")) end
		end
	end
	local others, requires = {}, {}
	for _, other in pairs(needed) do others[#others + 1] = other end
	table.sort(others)
	for i, other in ipairs(others) do
		local short = other:match("[^.]*$") .. "_types"
		others[i], requires[i] = short, ('local %s = require("%s_types")\n'):format(short, other)
	end
	return ("-- From lua/%s.lua. Made by lua/web/carried_from_annotations/write_codecs.lua: don't change it here.\n"):format((name:gsub("%.", "/"))) .. 'local described = require("web.type_descriptions")\n' .. table.concat(requires) .. '\nlocal own = {\n' .. table.concat(out, "\n")
		.. "\n} --: is(own, described.Types)\n\n" .. ("return described.merge(own, { %s })\n"):format(table.concat(others, ", "))
end

return M
