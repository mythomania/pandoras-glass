-- Writes a Lua module for a service (net.service), so that the type checker knows the arguments and results of its operations.
-- lua/net/from_specifications/generate_module.lua runs it once, and the module becomes part of the repository.
--
-- The module has a function OPERATION(connection, arguments, callback, handlers) for each operation. arguments and the result are plain Lua
-- records: Lists are tables with their items, and optional fields can be missing. callback(result, outcome): result is nil if the operation
-- failed or if the response doesn't match the description; outcome (net.service) has the original response. handlers can be nil.
--
-- Where the description leaves the type open, values stay JSON values of web.json. The choices of a text are only declared in the types of
-- arguments. Everywhere else they stay a String, because a newer service can return new ones.
local services = require("net.service")
local types = require("net.service_types")

local M = {}

--: local Type = types.DataType
-- type_text: The type as an annotation has it. name_suffix: The end of the names of the functions that convert it, such as "text" in
-- text_from_json and json_from_text.
--: GeneratedType = { type_annotation = String, name_suffix = String }

-- LuaJIT allows at most 200 local variables per function (lj_def.h). Types with more fields aren't usable by hand anyway.
local MAX_RECORD_FIELDS = 180
local MAX_TEXT_CHOICES = 60
local LUA_KEYWORDS = {}
--: is(LUA_KEYWORDS, Set(String))
for keyword in ("and break continue do else elseif end false for function goto if in local nil not or repeat return then true until while"):gmatch("%a+") do LUA_KEYWORDS[keyword] = true end
-- Names that annotations and the module itself use. A generated type with one of them would hide it.
local RESERVED_TYPE_NAMES = { Function = true, Optional = true, String = true, Natural = true, List = true, Number = true, Boolean = true, Map = true, Set = true, OneOf = true, Method = true, Distinct = true, Rest = true, Json = true, M = true }
--: is(RESERVED_TYPE_NAMES, Set(String))

local function identifier_from_name(name)
	--: is(name, String)
	--: returns(String)
	local identifier = name:gsub("[^%w_]+", "_"):gsub("^_+", ""):gsub("_+$", "")
	if identifier == "" or identifier:find("^%d") or LUA_KEYWORDS[identifier] then identifier = "_" .. identifier end
	return identifier
end
local function table_key_from_name(name)
	--: is(name, String)
	--: returns(String, String)
	if name:find("^[%a_][%w_]*$") and not LUA_KEYWORDS[name] then return name, "." .. name end
	local bracketed_key = "[" .. ("%q"):format(name):gsub("\\\n", "\\n"):gsub("[%z\1-\31\127]", "?") .. "]"
	return bracketed_key, bracketed_key
end

function M.format_module(service, operation_names, origin)
	--: is(service, services.Service)
	--: is(operation_names, Optional(List(String)))
	--: is(origin, String)
	--: returns(String)
	local named_types = service.named_types
	local type_declarations, conversion_functions, operation_functions = {}, {}, {}
	--: is(type_declarations, List(String)); is(conversion_functions, List(String)); is(operation_functions, List(String))
	local used_type_names, type_by_name, type_by_text = {}, {}, {}
	--: is(used_type_names, Set(String)); is(type_by_name, Map(String, GeneratedType)); is(type_by_text, Map(String, GeneratedType))
	for type_name in pairs(RESERVED_TYPE_NAMES) do used_type_names[type_name:lower()] = true end
	local function create_unique_name(name)
		--: is(name, String)
		--: returns(String)
		local capitalized_name, count = identifier_from_name(name), 1
		capitalized_name = capitalized_name:sub(1, 1):upper() .. capitalized_name:sub(2)
		if capitalized_name:sub(1, 1) == "_" then capitalized_name = "T" .. capitalized_name end
		local unique_name = capitalized_name
		while used_type_names[unique_name:lower()] do
			count = count + 1
			unique_name = capitalized_name .. "_" .. count
		end
		used_type_names[unique_name:lower()] = true
		return unique_name
	end
	local TEXT, NUMBER, BOOLEAN, ANY = { type_annotation = "String", name_suffix = "text" }, { type_annotation = "Number", name_suffix = "number" }, { type_annotation = "Boolean", name_suffix = "boolean" }, { type_annotation = "Json", name_suffix = "any" }
	--: is(TEXT, GeneratedType); is(NUMBER, GeneratedType); is(BOOLEAN, GeneratedType); is(ANY, GeneratedType)

	local generate_type
	local function add_conversion_functions(name_suffix, type_text, encoder_body, decoder_body)
		--: is(name_suffix, String)
		--: is(type_text, String)
		--: is(encoder_body, String)
		--: is(decoder_body, String)
		--: returns()
		conversion_functions[#conversion_functions + 1] = ("function M.json_from_%s(value)\n\t--: is(value, %s)\n\t--: returns(Json)\n%send\nfunction M.%s_from_json(value)\n\t--: is(value, Optional(Json))\n\t--: returns(Optional(%s))\n%send\n")
			:format(name_suffix, type_text, encoder_body, name_suffix, type_text, decoder_body)
	end
	-- Returns the only alternative that isn't null, or nil if there are several. Also returns whether null is among them.
	local function find_non_null_type(any_of)
		--: is(any_of, types.AnyOfDataType)
		--: returns(Optional(Type), Boolean)
		local non_null_types, has_null = {}, false
		--: is(non_null_types, List(Type))
		for _, member_type in ipairs(any_of.member_types) do
			local is_null = types.flatten_type(member_type, named_types).discriminator == "null"
			if is_null then has_null = true else non_null_types[#non_null_types + 1] = member_type end
		end
		return #non_null_types == 1 and non_null_types[1] or nil, has_null
	end
	-- Whether the value can be null. In the module that is nil.
	local function can_be_null(data_type)
		--: is(data_type, Type)
		--: returns(Boolean)
		local any_of = types.as_any_of(types.flatten_type(data_type, named_types))
		if not any_of then return false end
		local non_null_type, has_null = find_non_null_type(any_of)
		return non_null_type ~= nil and has_null
	end

	local function add_record(name, record_type)
		--: is(name, String)
		--: is(record_type, types.RecordDataType)
		--: returns()
		local field_declarations, encoder_lines, decoder_lines, result_fields = {}, { "\tlocal fields = {}\n\t--: is(fields, schema.Fields)\n" }, { "\tlocal fields = schema.fields_from_json(value)\n\tif not fields then return nil end\n" }, {}
		--: is(field_declarations, List(String)); is(encoder_lines, List(String)); is(decoder_lines, List(String)); is(result_fields, List(String))
		for i, field in ipairs(record_type.fields) do
			local field_type, table_key, accessor = generate_type(field.data_type, name .. "_" .. field.name), table_key_from_name(field.name)
			local is_required = field.is_required and not can_be_null(field.data_type) and not field.is_response_only
			field_declarations[#field_declarations + 1] = table_key .. " = " .. (is_required and field_type.type_annotation or "Optional(" .. field_type.type_annotation .. ")")
			if is_required then encoder_lines[#encoder_lines + 1] = ("\tfields%s = M.json_from_%s(value%s)\n"):format(accessor, field_type.name_suffix, accessor)
			else encoder_lines[#encoder_lines + 1] = ("\tlocal value_%d = value%s\n\tif value_%d ~= nil then fields%s = M.json_from_%s(value_%d) end\n"):format(i, accessor, i, accessor, field_type.name_suffix, i) end
			decoder_lines[#decoder_lines + 1] = ("\tlocal value_%d = M.%s_from_json(fields%s)\n"):format(i, field_type.name_suffix, accessor)
			decoder_lines[#decoder_lines + 1] = is_required and ("\tif value_%d == nil then return nil end\n"):format(i) or ("\tif value_%d == nil and M.is_not_null(fields%s) then return nil end\n"):format(i, accessor)
			result_fields[#result_fields + 1] = ("%s = value_%d"):format(table_key, i)
		end
		encoder_lines[#encoder_lines + 1] = "\treturn { discriminator = \"object\", fields = fields }\n"
		decoder_lines[#decoder_lines + 1] = "\treturn { " .. table.concat(result_fields, ", ") .. " }\n"
		type_declarations[#type_declarations + 1] = "--: " .. name .. " = { " .. table.concat(field_declarations, ", ") .. " }"
		add_conversion_functions(name, name, table.concat(encoder_lines), table.concat(decoder_lines))
	end

	local function generate_list_type(item_type)
		--: is(item_type, GeneratedType)
		--: returns(GeneratedType)
		local type_text = "List(" .. item_type.type_annotation .. ")"
		local existing_type = type_by_text[type_text]
		if existing_type then return existing_type end
		local list_type = { type_annotation = type_text, name_suffix = create_unique_name("list_of_" .. item_type.name_suffix) }
		--: is(list_type, GeneratedType)
		type_by_text[type_text] = list_type
		add_conversion_functions(list_type.name_suffix, type_text, ("\tlocal items = {}\n\t--: is(items, List(Json))\n\tfor i, item in ipairs(value) do items[i] = M.json_from_%s(item) end\n\treturn { discriminator = \"list\", items = items }\n"):format(item_type.name_suffix),
			("\tlocal items, list = schema.items_from_json(value), {}\n\t--: is(list, %s)\n\tif not items then return nil end\n\tfor i, item in ipairs(items) do\n\t\tlocal item_value = M.%s_from_json(item)\n\t\tif item_value == nil then return nil end\n\t\tlist[i] = item_value\n\tend\n\treturn list\n"):format(type_text, item_type.name_suffix))
		return list_type
	end
	local function generate_map_type(value_type)
		--: is(value_type, GeneratedType)
		--: returns(GeneratedType)
		local type_text = "Map(String, " .. value_type.type_annotation .. ")"
		local existing_type = type_by_text[type_text]
		if existing_type then return existing_type end
		local map_type = { type_annotation = type_text, name_suffix = create_unique_name("map_of_" .. value_type.name_suffix) }
		--: is(map_type, GeneratedType)
		type_by_text[type_text] = map_type
		add_conversion_functions(map_type.name_suffix, type_text, ("\tlocal fields = {}\n\t--: is(fields, schema.Fields)\n\tfor name, field_value in pairs(value) do fields[name] = M.json_from_%s(field_value) end\n\treturn { discriminator = \"object\", fields = fields }\n"):format(value_type.name_suffix),
			("\tlocal fields, map = schema.fields_from_json(value), {}\n\t--: is(map, %s)\n\tif not fields then return nil end\n\tfor name, field in pairs(fields) do\n\t\tlocal field_value = M.%s_from_json(field)\n\t\tif field_value == nil then return nil end\n\t\tmap[name] = field_value\n\tend\n\treturn map\n"):format(type_text, value_type.name_suffix))
		return map_type
	end

	-- name_hint: The name for the type if the description has none.
	function generate_type(data_type, name_hint)
		--: is(data_type, Type)
		--: is(name_hint, String)
		--: returns(GeneratedType)
		local declared_name = data_type.discriminator == "named" and data_type.name or nil
		local existing_type = declared_name and type_by_name[declared_name]
		if existing_type then return existing_type end
		local flat_type = types.flatten_type(data_type, named_types)
		local generated_type = ANY
		if flat_type.discriminator == "text" or flat_type.discriminator == "bytes" then generated_type = TEXT
		elseif flat_type.discriminator == "number" then generated_type = NUMBER
		elseif flat_type.discriminator == "boolean" then generated_type = BOOLEAN
		elseif flat_type.discriminator == "list" then
			-- A list type that contains itself has no finite notation.
			if declared_name then type_by_name[declared_name] = ANY end
			generated_type = generate_list_type(generate_type(flat_type.element_type, name_hint .. "_item"))
		elseif flat_type.discriminator == "any_of" then
			local non_null_type = find_non_null_type(flat_type)
			if declared_name then type_by_name[declared_name] = ANY end
			if non_null_type then generated_type = generate_type(non_null_type, name_hint) end
		elseif flat_type.discriminator == "record" then
			local additional_fields_type = flat_type.additional_fields_type
			if #flat_type.fields > 0 and #flat_type.fields <= MAX_RECORD_FIELDS then
				local record_name = create_unique_name(declared_name or name_hint)
				local record_type = { type_annotation = record_name, name_suffix = record_name }
				--: is(record_type, GeneratedType)
				generated_type = record_type
				if declared_name then type_by_name[declared_name] = record_type end
				add_record(record_name, flat_type)
			elseif #flat_type.fields == 0 and additional_fields_type then
				if declared_name then type_by_name[declared_name] = ANY end
				generated_type = generate_map_type(generate_type(additional_fields_type, name_hint .. "_value"))
			else generated_type = ANY end
		else generated_type = ANY end
		if declared_name then type_by_name[declared_name] = generated_type end
		return generated_type
	end

	local is_selected = {}
	--: is(is_selected, Set(String))
	for _, name in ipairs(operation_names or {}) do is_selected[name] = true end
	local used_function_names = { is_not_null = true }
	--: is(used_function_names, Set(String))
	for _, operation in ipairs(service.operations) do
		if not operation_names or is_selected[operation.name] then
			local function_name = identifier_from_name(operation.name)
			while used_function_names[function_name] or function_name:find("_from_json$") or function_name:find("^json_from_") do function_name = function_name .. "_" end
			used_function_names[function_name] = true
			local arguments_type_name = create_unique_name(function_name .. "_arguments")
			local argument_declarations, encoder_lines = {}, {}
			--: is(argument_declarations, List(String)); is(encoder_lines, List(String))
			local fields = operation.argument_data_type.fields
			for i, field in ipairs(#fields <= MAX_RECORD_FIELDS and fields or {}) do
				local field_type, table_key, accessor = generate_type(field.data_type, function_name .. "_" .. field.name), table_key_from_name(field.name)
				local type_text, flat_type = field_type.type_annotation, types.flatten_type(field.data_type, named_types)
				local any_of = types.as_any_of(flat_type)
				if any_of then
					local non_null_type = find_non_null_type(any_of)
					if non_null_type then flat_type = types.flatten_type(non_null_type, named_types) end
				end
				if flat_type.discriminator == "text" and field_type == TEXT then
					local choices = flat_type.choices
					if choices and #choices > 1 and #choices <= MAX_TEXT_CHOICES then
						local quoted_choices, seen_choices = {}, {}
						--: is(quoted_choices, List(String)); is(seen_choices, Set(String))
						for _, choice in ipairs(choices) do
							if not seen_choices[choice] and not choice:find("[%c\"\\]") then quoted_choices[#quoted_choices + 1] = '"' .. choice .. '"' end
							seen_choices[choice] = true
						end
						if #quoted_choices > 1 then type_text = "OneOf(" .. table.concat(quoted_choices, ", ") .. ")" end
					end
				else type_text = field_type.type_annotation end
				local is_required = field.is_required and not can_be_null(field.data_type)
				argument_declarations[i] = table_key .. " = " .. (is_required and type_text or "Optional(" .. type_text .. ")")
				encoder_lines[i] = is_required and ("\targument_fields%s = M.json_from_%s(arguments%s)\n"):format(accessor, field_type.name_suffix, accessor) or ("\tlocal value_%d = arguments%s\n\tif value_%d ~= nil then argument_fields%s = M.json_from_%s(value_%d) end\n"):format(i, accessor, i, accessor, field_type.name_suffix, i)
			end
			type_declarations[#type_declarations + 1] = "--: " .. arguments_type_name .. " = { " .. table.concat(argument_declarations, ", ") .. " }"
			local result_type = generate_type(operation.result_data_type, function_name .. "_result")
			local summary = operation.documentation:match("^%s*([^\n]*)") or ""
			operation_functions[#operation_functions + 1] = (summary ~= "" and "-- " .. summary:sub(1, 200):gsub("%s+$", "") .. "\n" or "") .. ("function M.%s(connection, arguments, callback, handlers)\n\t--: is(connection, services.Connection)\n\t--: is(arguments, %s)\n\t--: is(callback, Function({ Optional(%s), services.CallOutcome }, {}))\n\t--: is(handlers, Optional(services.ProgressHandlers))\n\t--: returns(results.Operation)\n\tlocal argument_fields = {}\n\t--: is(argument_fields, services.Arguments)\n%s\treturn connection.call(%s, argument_fields, { on_partial_result = handlers and handlers.on_partial_result, on_progress = handlers and handlers.on_progress, on_ended = function(outcome)\n\t\tif outcome.discriminator == \"answer\" then callback(M.%s_from_json(outcome.value), outcome) else callback(nil, outcome) end\n\tend })\nend\n")
				:format(function_name, arguments_type_name, result_type.type_annotation, table.concat(encoder_lines), ("%q"):format(operation.name), result_type.name_suffix)
		end
	end
	return "-- " .. origin .. " Made by lua/net/from_specifications/generate_module.lua: don't change it here.\n" .. [[
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")

local M = {}

--: local Json = json.Json
]] .. table.concat(type_declarations, "\n") .. [[


function M.is_not_null(value)
	--: is(value, Optional(Json))
	--: returns(Boolean)
	return value ~= nil and not (type(value) == "table" and value.discriminator == "null")
end
function M.json_from_any(value)
	--: is(value, Json)
	--: returns(Json)
	return value
end
function M.any_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Json))
	return value
end
function M.json_from_text(value)
	--: is(value, String)
	--: returns(Json)
	return value
end
M.text_from_json = schema.text_from_json
function M.json_from_number(value)
	--: is(value, Number)
	--: returns(Json)
	return value
end
M.number_from_json = schema.number_from_json
function M.json_from_boolean(value)
	--: is(value, Boolean)
	--: returns(Json)
	return value
end
function M.boolean_from_json(value)
	--: is(value, Optional(Json))
	--: returns(Optional(Boolean))
	if type(value) == "boolean" then return value end
	return nil
end

]] .. table.concat(conversion_functions, "\n") .. "\n" .. table.concat(operation_functions, "\n") .. "\nreturn M\n"
end

return M
