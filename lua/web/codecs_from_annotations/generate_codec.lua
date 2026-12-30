-- Makes what carries an interface to a page (lua/web/codec.lua) from its annotations, for the checker to check like all other code.
--
--   module.write(watched, parse, name, read) -> the text of the module. watched: lua/watching_from_annotations/generate_wrapper.lua, which knows what is in an interface; the rest as it takes it.
--     In it is, for each type of the interface, File(endpoint) -> a Carried(file.File). An error if the interface has something that can't be codec
--     hash(text) -> 8 characters: what is written says by one what the annotations of the interface and of all that it uses were
--
-- A type is written as a thing with an address if it has functions, or if a `find_one(key)` of its interface tells it: the way "…/list/KEY" then leads to it, whether
-- or not anything can be done with it. Everything else is a value and is copied.
--
-- What is asked for from afar can't be there at once. So a function that gives something at once is only possible if it compares (results.Key says how).
local M = {}

-- Another one whenever something is written as JSON in another way, as pages keep what they got.
local FORMAT_VERSION = "3"

local PRIMITIVE_CODECS = { String = "codec.text", Number = "codec.number", Boolean = "codec.boolean" }
local RESULTS_CODECS = { NoValue = "codec.no_value", Credentials = "codec.login", DataLoss = "codec.data_loss", Content = "codec.content", Password = "codec.password" }
local GENERIC_CODEC_FORMATS = { List = "codec.list(%s, endpoint)", Optional = "codec.optional(%s)", ["results.WithDataLosses"] = "codec.with_data_losses(%s, endpoint)" }

function M.write(wrapper_generator, parse, module_name, read_module, hash)
	local interface = wrapper_generator.analyze(parse, module_name, read_module)
	local types, module_alias, report_unsupported = interface.types, interface.declared.short, interface.fail
	local module_lines, module_names_by_alias = {}, {}
	local function add_line(line_format, ...) module_lines[#module_lines + 1] = select("#", ...) > 0 and line_format:format(...) or line_format end

	local function codec_expression(node)
		local results_type_name = interface.of_results(node)
		if results_type_name and RESULTS_CODECS[results_type_name] then return RESULTS_CODECS[results_type_name] end
		node = interface.named(node)
		local other_interface, other_type_name = interface.other_of(node)
		if other_interface then
			module_names_by_alias[other_interface.declared.short] = other_interface.declared.name
			return ("%s_codec.%s(endpoint)"):format(other_interface.declared.short, other_type_name)
		end
		if node.type == "Name" then
			if types[node.name] then return ("M.%s(endpoint)"):format(node.name) end
			if PRIMITIVE_CODECS[node.name] then return PRIMITIVE_CODECS[node.name] end
		elseif node.type == "Call" then
			local callee_name, arguments = interface.call_of(node)
			if GENERIC_CODEC_FORMATS[callee_name] then return GENERIC_CODEC_FORMATS[callee_name]:format(codec_expression(arguments[1])) end
		end
		report_unsupported(node, "this type")
	end
	-- The function of the same thing that tells one of those that this one lists, by its key.
	local function item_method_field_code(type_name, method, result_codec)
		local methods_by_name = interface.by_field[type_name]
		local find_one_method = methods_by_name.find_one
		if not find_one_method or find_one_method == method or find_one_method.way ~= "called" or not find_one_method.given or codec_expression(find_one_method.given) ~= "codec.text" then return "" end
		local callee_name, arguments = interface.call_of(find_one_method.gives)
		if callee_name ~= "Optional" then return "" end
		local item_codec = codec_expression(arguments[1])
		local list_codec = GENERIC_CODEC_FORMATS.List:format(item_codec)
		if method.way == "listed" and result_codec == item_codec or result_codec == list_codec or result_codec == GENERIC_CODEC_FORMATS["results.WithDataLosses"]:format(list_codec) then return ' item_method_name = "find_one",' end
		return ""
	end
	local function side_effects_from_marks(marks)
		marks = marks or {}
		return marks.ReadOnly and "reads" or marks.Idempotent and "can repeat" or "changes"
	end
	local function endpoint_parameter_name(body_code) return body_code:find("%f[%w_.]endpoint[,.)]") and "endpoint" or "_" end

	-- What has an address (above).
	local function has_functions(type_name) return interface.is_thing(types[type_name]) end
	local types_found_by_key = {}
	for _, type_name in ipairs(interface.declared.order) do
		local find_one_method = types[type_name].type == "Table" and has_functions(type_name) and interface.by_field[type_name].find_one
		if find_one_method and find_one_method.way == "called" and find_one_method.given and codec_expression(find_one_method.given) == "codec.text" then
			local callee_name, arguments = interface.call_of(find_one_method.gives)
			local item_type = callee_name == "Optional" and interface.named(arguments[1])
			if item_type and item_type.type == "Name" and types[item_type.name] and types[item_type.name].type == "Table" then types_found_by_key[item_type.name] = true end
		end
	end
	local function has_address(type_name) return has_functions(type_name) or types_found_by_key[type_name] == true end
	-- What each part of the module is made of, so that what it needs is known before it's written.
	local function record_codec_body(type_name, node)
		local is_resource, body_lines = has_address(type_name), {}
		local function add_body_line(line_format, ...) body_lines[#body_lines + 1] = select("#", ...) > 0 and line_format:format(...) or line_format end
		local write_expressions, read_fields, method_blocks, literal_expressions, key_field_name = {}, {}, {}, {}, nil
		for _, item in ipairs(node.items) do
			local field_name, field_type = item.key.value, item.value
			local function_type, is_optional = interface.function_of(field_type)
			if function_type then
				local method = interface.by_field[type_name][field_name]
				if method.way == "compared" then read_fields[#read_fields + 1] = ("%s = function(other) return codec.is_same_address(address, %s_addresses.get(other)) end"):format(field_name, method.takes.name)
				elseif method.way == "followed" then
					local result_codec, side_effects, indentation = codec_expression(method.gives), side_effects_from_marks(function_type.marks), is_optional and "\t\t\t" or "\t\t"
					local lines = { ("\t\tlocal %s_function = value.%s"):format(field_name, field_name) }
					if is_optional then lines[2] = ("\t\tif %s_function then"):format(field_name) end
					lines[#lines + 1] = ('%sremote_methods["%s"] = { side_effects = "%s", call = codec.reject_subscription_only_call, subscribe_to_events = function(result_path, callback) return codec.serve_subscription(%s_function, %s, result_path, callback) end }'):format(indentation, field_name, side_effects, field_name, result_codec)
					if is_optional then lines[#lines + 1] = "\t\tend" end
					method_blocks[#method_blocks + 1] = table.concat(lines, "\n")
					local subscribe_code = ('function(listener) return codec.subscribe_to_remote_events(endpoint, address, "%s", %s, listener) end'):format(field_name, result_codec)
					read_fields[#read_fields + 1] = is_optional and ('%s = method_names["%s"] and endpoint.subscribe_to_events and %s or nil'):format(field_name, field_name, subscribe_code) or ("%s = %s"):format(field_name, subscribe_code)
				elseif method.way == "answered" or method.way == "begun" then report_unsupported(field_type, "a function that can't say how it went")
				else
					local result_codec, side_effects = codec_expression(method.gives), side_effects_from_marks(function_type.marks)
					local item_method_code = item_method_field_code(type_name, method, result_codec)
					if method.way == "listed" then result_codec = ("codec.list_page(%s, endpoint)"):format(result_codec) end
					local indentation = is_optional and "\t\t\t" or "\t\t"
					local lines = { ("\t\tlocal %s_function = value.%s"):format(field_name, field_name) }
					if is_optional then lines[2] = ("\t\tif %s_function then"):format(field_name) end
					lines[#lines + 1] = ('%sremote_methods["%s"] = { side_effects = "%s",%s%s%s call = function(%s, result_path, callback)'):format(indentation, field_name, side_effects, item_method_code, function_type.marks and function_type.marks.Destructive and " can_destroy_data = true," or "",
						function_type.marks and function_type.marks.ImmutableResult and " is_immutable = true," or "", method.given and "json_value" or "_")
					if method.given then
						lines[#lines + 1] = ("%s\tlocal argument = %s.read(json_value)"):format(indentation, codec_expression(method.given))
						lines[#lines + 1] = ("%s\treturn codec.serve_call(function(on_result) return %s_function(argument, on_result) end, %s, result_path, callback)"):format(indentation, field_name, result_codec)
					else lines[#lines + 1] = ("%s\treturn codec.serve_call(%s_function, %s, result_path, callback)"):format(indentation, field_name, result_codec) end
					lines[#lines + 1] = indentation .. "end }"
					if is_optional then lines[#lines + 1] = "\t\tend" end
					method_blocks[#method_blocks + 1] = table.concat(lines, "\n")
					local request_code = ('function(%s) return codec.call_remote_method(endpoint, address, "%s", "%s", %s, %s, callback) end'):format(method.given and "argument, callback" or "callback", field_name, side_effects,
						method.given and codec_expression(method.given) .. '.write(argument, "")' or "nil", result_codec)
					read_fields[#read_fields + 1] = is_optional and ('%s = method_names["%s"] and %s or nil'):format(field_name, field_name, request_code) or ("%s = %s"):format(field_name, request_code)
				end
			elseif field_type.type == "String" then
				literal_expressions[#literal_expressions + 1] = ('codec.serialize_field("%s", %q)'):format(field_name, '"' .. field_type.value .. '"')
				write_expressions[#write_expressions + 1] = literal_expressions[#literal_expressions]
				read_fields[#read_fields + 1] = ("%s = %q"):format(field_name, field_type.value)
			else
				local callee_name, arguments = interface.call_of(field_type)
				local marks = field_type.marks or callee_name == "Optional" and arguments[1].marks
				if marks and marks.Key then key_field_name = field_name end
				local field_codec = codec_expression(field_type)
				write_expressions[#write_expressions + 1] = ('codec.serialize_field("%s", %s.write(value.%s, path .. "/%s"))'):format(field_name, field_codec, field_name, field_name)
				read_fields[#read_fields + 1] = ("%s = %s.read(fields.%s)"):format(field_name, field_codec, field_name)
			end
		end
		add_body_line("\tlocal function write(%s, %s)", (#write_expressions > #literal_expressions or is_resource) and "value" or "_", (#write_expressions > #literal_expressions or is_resource) and "path" or "_")
		if #write_expressions > #literal_expressions or is_resource then
			add_body_line("\t\t--: is(value, %s.%s)", module_alias, type_name)
			add_body_line("\t\t--: is(path, String)")
		else add_body_line("\t\t--: is(_, %s.%s); is(_, String)", module_alias, type_name) end
		add_body_line("\t\t--: returns(String)")
		if is_resource then
			add_body_line("\t\tlocal address = %s_addresses.get(value)", type_name)
			add_body_line("\t\tif address then return codec.serialize_reference(address, { %s }) end", table.concat(literal_expressions, ", "))
			add_body_line("\t\tlocal remote_methods = {} --: is(remote_methods, Map(String, codec.RemoteMethod))")
			for _, method_block in ipairs(method_blocks) do add_body_line("%s", method_block) end
			add_body_line("\t\tlocal registered_object = endpoint.register_object(path, \"%s\", codec.join_fields({ %s }), remote_methods)", module_name .. "." .. type_name, table.concat(write_expressions, ", "))
			for _, extended_type_name in ipairs({ type_name, unpack(interface.declared.extended[type_name] or {}) }) do add_body_line("\t\t%s_by_registered_object.set(registered_object, value)", extended_type_name) end
			add_body_line("\t\treturn registered_object.object_json")
		else add_body_line('\t\treturn "{" .. codec.join_fields({ %s }) .. "}"', table.concat(write_expressions, ", ")) end
		add_body_line("\tend")
		add_body_line("\tlocal function read(value)")
		add_body_line("\t\t--: is(value, Optional(json.Json))")
		add_body_line("\t\t--: returns(%s.%s)", module_alias, type_name)
		add_body_line(#read_fields == #literal_expressions and not is_resource and "\t\tjson_validation.expect_fields(value)" or "\t\tlocal fields = json_validation.expect_fields(value)")
		if is_resource then
			add_body_line("\t\tlocal address = json_validation.expect_text(fields.at)")
			add_body_line("\t\tif json_validation.is_null_or_missing(fields.can) then")
			add_body_line("\t\t\tlocal registered_object = endpoint.find_object(address)")
			add_body_line("\t\t\treturn registered_object and %s_by_registered_object.get(registered_object) or json_validation.reject(\"%s\")", type_name, type_name)
			add_body_line("\t\tend")
			if table.concat(read_fields):find('method_names["', 1, true) then add_body_line("\t\tlocal method_names = codec.read_method_names(fields.can)") end
			add_body_line("\t\tlocal remote_object = {")
			for _, read_field in ipairs(read_fields) do add_body_line("\t\t\t%s,", read_field) end
			add_body_line("\t\t} --: is(remote_object, %s.%s)", module_alias, type_name)
			for _, extended_type_name in ipairs({ type_name, unpack(interface.declared.extended[type_name] or {}) }) do add_body_line("\t\t%s_addresses.set(remote_object, address)", extended_type_name) end
			add_body_line("\t\treturn remote_object")
		else add_body_line("\t\treturn { %s }", table.concat(read_fields, ", ")) end
		add_body_line("\tend")
		if key_field_name then
			add_body_line("\tlocal function key_from_value(value)")
			add_body_line("\t\t--: is(value, %s.%s)", module_alias, type_name)
			add_body_line("\t\t--: returns(Optional(String))")
			add_body_line("\t\treturn value.%s", key_field_name)
		else
			add_body_line("\tlocal function key_from_value()")
			add_body_line("\t\t--: returns(Optional(String))")
			add_body_line("\t\treturn nil")
		end
		add_body_line("\tend")
		return table.concat(body_lines, "\n")
	end

	local function union_codec_body(type_name, node)
		local callee_name, arguments = interface.call_of(node)
		if callee_name ~= "OneOf" then report_unsupported(node, "this type") end
		local body_lines, is_string_union = {}, true
		local function add_body_line(line_format, ...) body_lines[#body_lines + 1] = select("#", ...) > 0 and line_format:format(...) or line_format end
		for _, union_member in ipairs(arguments) do is_string_union = is_string_union and union_member.type == "String" end
		local cases = {}
		for index, union_member in ipairs(arguments) do
			if not is_string_union then
				for _, item in ipairs(union_member.type == "Name" and types[union_member.name] and types[union_member.name].items or report_unsupported(union_member, "this type")) do
					if item.value.type == "String" then cases[index] = { name = union_member.name, field = item.key.value, text = item.value.value } break end
				end
				if not cases[index] then report_unsupported(union_member, "this type") end
			end
		end
		local function add_branches(codec_function_name, extra_arguments)
			for index, case in ipairs(cases) do
				if index == #cases then add_body_line("\t\treturn M.%s(endpoint).%s(value%s)", case.name, codec_function_name, extra_arguments)
				else add_body_line("\t\tif value.%s == %q then return M.%s(endpoint).%s(value%s) end", case.field, case.text, case.name, codec_function_name, extra_arguments) end
			end
		end
		add_body_line("\tlocal function write(value%s)", is_string_union and "" or ", path")
		add_body_line("\t\t--: is(value, %s.%s)", module_alias, type_name)
		if not is_string_union then add_body_line("\t\t--: is(path, String)") end
		add_body_line("\t\t--: returns(String)")
		if is_string_union then add_body_line("\t\treturn json.serialize_surrogateescape_text(value)") else add_branches("write", ", path") end
		add_body_line("\tend")
		add_body_line("\tlocal function read(value)")
		add_body_line("\t\t--: is(value, Optional(json.Json))")
		add_body_line("\t\t--: returns(%s.%s)", module_alias, type_name)
		if is_string_union then
			add_body_line("\t\tlocal text = json_validation.expect_text(value)")
			for _, union_member in ipairs(arguments) do add_body_line("\t\tif text == %q then return %q end", union_member.value, union_member.value) end
		else
			add_body_line("\t\tlocal discriminator = json_validation.expect_text(json_validation.expect_fields(value).%s)", cases[1].field)
			for _, case in ipairs(cases) do add_body_line("\t\tif discriminator == %q then return M.%s(endpoint).read(value) end", case.text, case.name) end
		end
		add_body_line("\t\treturn json_validation.reject(\"%s\")", type_name)
		add_body_line("\tend")
		add_body_line("\tlocal function key_from_value(%s)", is_string_union and "_" or "value")
		add_body_line("\t\t--: is(%s, %s.%s)", is_string_union and "_" or "value", module_alias, type_name)
		add_body_line("\t\t--: returns(Optional(String))")
		if is_string_union then add_body_line("\t\treturn nil") else add_branches("key_from_value", "") end
		add_body_line("\tend")
		return table.concat(body_lines, "\n")
	end

	local bodies = {}
	for index, type_name in ipairs(interface.declared.order) do
		local node = types[type_name]
		bodies[index] = node.type == "Table" and record_codec_body(type_name, node) or union_codec_body(type_name, node)
	end
	add_line("-- From lua/%s.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.", (module_name:gsub("%.", "/")))
	add_line('local codec = require("web.codec")')
	add_line("local %s = require(%q)", module_alias, module_name)
	add_line('local json = require("web.json")')
	add_line('local json_validation = require("web.json_validation")')
	local has_resources = false
	for _, type_name in ipairs(interface.declared.order) do has_resources = has_resources or has_address(type_name) end
	if has_resources then add_line('local weak_maps = require("web.weak_map")') end
	local module_aliases = {}
	for other_alias in pairs(module_names_by_alias) do module_aliases[#module_aliases + 1] = other_alias end
	table.sort(module_aliases)
	for _, other_alias in ipairs(module_aliases) do add_line("local %s_codec = require(\"%s_codec\")", other_alias, module_names_by_alias[other_alias]) end
	add_line("")
	local annotations, visited_names = {}, {}
	local function add_annotations(module_declarations)
		if visited_names[module_declarations.name] then return end
		visited_names[module_declarations.name] = true
		for line in module_declarations.source:gmatch("[^\n]+") do if line:find("^%-%-: ") then annotations[#annotations + 1] = line end end
		local used_modules = {}
		for _, used_module in pairs(module_declarations.others) do used_modules[#used_modules + 1] = used_module end
		table.sort(used_modules, function(left, right) return left.name < right.name end)
		for _, used_module in ipairs(used_modules) do add_annotations(used_module) end
	end
	add_annotations(interface.declared)
	add_line("-- Another one if the types are others, so that nothing old is read as something new.")
	add_line("local TYPES_HASH = %q", hash(FORMAT_VERSION .. table.concat(annotations, "\n")))
	add_line("local M = {}")
	add_line("-- What each thing is that was given out, by its Entry; and in the page, where each came from.")
	for _, type_name in ipairs(interface.declared.order) do
		if has_address(type_name) then
			add_line("local %s_by_registered_object = weak_maps.create() --: is(%s_by_registered_object, weak_maps.WeakTable(codec.RegisteredObject, %s.%s))", type_name, type_name, module_alias, type_name)
			add_line("local %s_addresses = weak_maps.create() --: is(%s_addresses, weak_maps.WeakTable(%s.%s, String))", type_name, type_name, module_alias, type_name)
		end
	end
	for index, type_name in ipairs(interface.declared.order) do
		local endpoint_name = endpoint_parameter_name(bodies[index])
		add_line("")
		add_line("function M.%s(%s)", type_name, endpoint_name)
		add_line("\t--: is(%s, codec.Endpoint)", endpoint_name)
		add_line("\t--: returns(codec.JsonCodec(%s.%s))", module_alias, type_name)
		add_line("%s", bodies[index])
		add_line("\treturn { write = write, read = read, key_from_value = key_from_value, types_hash = TYPES_HASH }")
		add_line("end")
	end
	add_line("")
	add_line("return M")
	return table.concat(module_lines, "\n") .. "\n"
end

return M
