-- Generates the descriptions (lua/web/type_descriptions.lua) of the types of a module, which analyze_declared_types.lua reads.
local analyze_declared_types = require("web.codecs_from_annotations.analyze_declared_types")

local M = {}

local PRIMITIVE_DESCRIPTIONS = { String = '{ discriminator = "text", sensitivity = "nothing private" }', Number = '{ discriminator = "number" }', Boolean = '{ discriminator = "yes or no" }' }
local RESULTS_DESCRIPTIONS = { NoValue = '{ discriminator = "nothing" }', Credentials = '{ discriminator = "login" }', DataLoss = '{ discriminator = "loss" }', Content = '{ discriminator = "text", sensitivity = "content" }', Confidential = '{ discriminator = "text", sensitivity = "a password" }' }
local GENERIC_DESCRIPTION_FORMATS = { List = '{ discriminator = "list", element_type = %s }', Optional = '{ discriminator = "optional", value_type = %s }', ["results.WithDataLosses"] = '{ discriminator = "with losses", value_type = %s }' }

-- Returns the source of the module. For the parameters, see M.write in generate_codec.lua, which also reports types that can't be encoded.
function M.write(parse, module_name, read_module)
	local interface = analyze_declared_types.analyze_module_types(parse, module_name, read_module)
	local types, lines, module_names_by_alias = interface.types, {}, {}
	local function add_line(line_format, ...) lines[#lines + 1] = select("#", ...) > 0 and line_format:format(...) or line_format end
	local function type_expression(node)
		if node.type == "String" then return ('{ discriminator = "just", text = %q }'):format(node.value) end
		local results_type_name = interface.of_results(node)
		if results_type_name and RESULTS_DESCRIPTIONS[results_type_name] then return RESULTS_DESCRIPTIONS[results_type_name] end
		node = interface.named(node)
		local other_interface, other_type_name = interface.other_of(node)
		if other_interface then
			module_names_by_alias[other_interface.declared.short] = other_interface.declared.name
			return ('{ discriminator = "type", name = "%s.%s" }'):format(other_interface.declared.name, other_type_name)
		end
		if node.type == "Name" then
			if types[node.name] then return ('{ discriminator = "type", name = "%s.%s" }'):format(module_name, node.name) end
			if PRIMITIVE_DESCRIPTIONS[node.name] then return PRIMITIVE_DESCRIPTIONS[node.name] end
		elseif node.type == "Call" then
			local callee_name, arguments = interface.call_of(node)
			if GENERIC_DESCRIPTION_FORMATS[callee_name] then return GENERIC_DESCRIPTION_FORMATS[callee_name]:format(type_expression(arguments[1])) end
		end
		interface.fail(node, "this type")
	end
	local function add_record(type_name, node)
		add_line('\t["%s.%s"] = { discriminator = "record",', module_name, type_name)
		local field_lines, function_lines, key_field_name = {}, {}, nil
		for _, item in ipairs(node.items) do
			local field_name, field_type = item.key.value, item.value
			local function_type, is_optional = interface.function_of(field_type)
			if function_type then
				local method, marks = interface.by_field[type_name][field_name], function_type.marks or {}
				if method.way ~= "compared" then
					local result_expression = type_expression(method.gives)
					if method.way == "listed" then result_expression = ('{ discriminator = "part", element_type = %s }'):format(result_expression) end
					function_lines[#function_lines + 1] = ('\t\t\t{ name = "%s", side_effects = "%s", can_destroy_data = %s, response_type = "%s", parameter_type = %s, result_type = %s, is_optional = %s },'):format(field_name,
						marks.ReadOnly and "reads" or marks.Idempotent and "can repeat" or "changes", tostring(marks.Destructive == true), method.way, method.given and type_expression(method.given) or "nil", result_expression, tostring(is_optional))
				end
			else
				local callee_name, arguments = interface.call_of(field_type)
				local marks = field_type.marks or callee_name == "Optional" and arguments[1].marks
				if marks and marks.Key then key_field_name = field_name end
				field_lines[#field_lines + 1] = ('\t\t\t{ name = "%s", data_type = %s },'):format(field_name, type_expression(field_type))
			end
		end
		for _, group in ipairs({ { "fields", field_lines }, { "functions", function_lines } }) do
			if #group[2] == 0 then add_line("\t\t%s = {},", group[1]) else
				add_line("\t\t%s = {", group[1])
				for _, line in ipairs(group[2]) do add_line("%s", line) end
				add_line("\t\t},")
			end
		end
		local extended_type_names = {}
		for index, extended_type_name in ipairs(interface.declared.extended[type_name] or {}) do extended_type_names[index] = ('"%s.%s"'):format(module_name, extended_type_name) end
		add_line('\t\tkey_field_name = %s, extended_type_names = { %s } },', key_field_name and ("%q"):format(key_field_name) or "nil", table.concat(extended_type_names, ", "))
	end
	for _, type_name in ipairs(interface.declared.order) do
		local node = types[type_name]
		if node.type == "Table" then add_record(type_name, node) else
			local callee_name, arguments = interface.call_of(node)
			if callee_name ~= "OneOf" then interface.fail(node, "this type") end
			local case_names, discriminator_field = {}, nil
			for index, union_member in ipairs(arguments) do
				if union_member.type == "String" then case_names[index] = ("%q"):format(union_member.value) else
					case_names[index] = ('"%s.%s"'):format(module_name, union_member.name)
					for _, item in ipairs(types[union_member.name].items) do if item.value.type == "String" then discriminator_field = discriminator_field or item.key.value end end
				end
			end
			if discriminator_field then add_line('\t["%s.%s"] = { discriminator = "cases", discriminator_field = "%s", case_names = { %s } },', module_name, type_name, discriminator_field, table.concat(case_names, ", "))
			else add_line('\t["%s.%s"] = { discriminator = "choice", allowed_values = { %s } },', module_name, type_name, table.concat(case_names, ", ")) end
		end
	end
	local type_module_aliases, require_lines = {}, {}
	for _, other_module_name in pairs(module_names_by_alias) do type_module_aliases[#type_module_aliases + 1] = other_module_name end
	table.sort(type_module_aliases)
	for index, other_module_name in ipairs(type_module_aliases) do
		local module_alias = other_module_name:match("[^.]*$") .. "_types"
		type_module_aliases[index], require_lines[index] = module_alias, ('local %s = require("%s_types")\n'):format(module_alias, other_module_name)
	end
	return ("-- From lua/%s.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.\n"):format((module_name:gsub("%.", "/"))) .. 'local type_descriptions = require("web.type_descriptions")\n' .. table.concat(require_lines) .. '\nlocal own_types = {\n' .. table.concat(lines, "\n")
		.. "\n} --: is(own_types, type_descriptions.TypeDescriptions)\n\n" .. ("return type_descriptions.merge(own_types, { %s })\n"):format(table.concat(type_module_aliases, ", "))
end

return M
