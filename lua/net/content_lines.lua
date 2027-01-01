-- Reads and writes calendars (iCalendar, RFC 5545) and contacts (vCard, RFC 6350), which consist of content lines
-- "NAME;PARAMETER=...:value". The grammars in the RFCs, extracted to data/net/icalendar.abnf and data/net/vcard.abnf, define the
-- properties, their values, how often each can occur, and in which component.
--
-- A component is a record. Its properties are fields { value, parameters }, or lists of them if the property can be repeated. The
-- components in it are lists. A value is a text without escapes, a number, or the original text, such as "20260102T100000". Values
-- separated by commas are a list, and those separated by semicolons a list of their parts in the order of the RFC. A recurrence rule is a
-- record.
--
-- Properties that aren't in the grammar are kept, as lists.
local abnf = require("net.abnf")
local json = require("web.json")
local schema = require("net.json_schema")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: local Type = types.DataType
--: ValueEncoding = OneOf("text", "number", "raw", "pairs")
-- is_structured: The value has parts separated by ";". has_list: Items are separated by ",".
--: PropertyFormat = { encoding = ValueEncoding, is_structured = Boolean, has_list = Boolean }
--: Cardinality = { is_required = Boolean, is_many = Boolean }
--: ComponentFormat = { properties = Map(String, Cardinality), inner_components = Map(String, Boolean) }
-- named_types: The types of the components (net.service_types), by component name.
--: ContentLineFormat = { outermost_component = String, properties = Map(String, PropertyFormat), components = Map(String, ComponentFormat), named_types = types.NamedTypes }

local NO_FIELDS = {}
--: is(NO_FIELDS, Fields)
local UNKNOWN_PROPERTY = { encoding = "raw", is_structured = false, has_list = false }
--: is(UNKNOWN_PROPERTY, PropertyFormat)
-- The encoding of the rules at which the search in the grammar ends.
local ENCODING_BY_RULE = { text = "text", component = "text", integer = "number", float = "number", ["date-time"] = "raw", date = "raw", time = "raw", uri = "raw", ["cal-address"] = "raw", ["dur-value"] = "raw",
	["utc-offset"] = "raw", timestamp = "raw", ["date-and-or-time"] = "raw", period = "raw", boolean = "raw", binary = "raw", ["language-tag"] = "raw", recur = "pairs", ["iana-token"] = "raw", ["x-name"] = "raw", language = "raw" }
--: is(ENCODING_BY_RULE, Map(String, ValueEncoding))
-- Longer lines are folded (RFC 5545, section 3.1; RFC 6350, section 3.2).
local MAX_LINE_BYTES = 75

local function type_from_property(property)
	--: is(property, PropertyFormat)
	--: returns(Type)
	local value_type = property.encoding == "number" and { discriminator = "number", is_integer = false } or property.encoding == "pairs" and { discriminator = "record", fields = {}, additional_fields_type = { discriminator = "text" } } or { discriminator = "text" }
	--: is(value_type, Type)
	if property.has_list then value_type = { discriminator = "list", element_type = value_type } end
	if property.is_structured then return { discriminator = "list", element_type = value_type } end
	return value_type
end

-- abnf_text: The content of data/net/icalendar.abnf or data/net/vcard.abnf.
function M.format_from_grammar(text)
	--: is(text, String)
	--: returns(ContentLineFormat)
	local grammar = abnf.parse_grammar(text)
	local rules = grammar.rules
	-- The comments of the grammar say whether a property is required and how often it can occur. abnf drops comments, so the source lines
	-- are searched for them.
	local source_lines_by_rule, name = {}, ""
	--: is(source_lines_by_rule, Map(String, List(String)))
	local cardinality = {}
	--: is(cardinality, Map(String, String))
	for line in text:gmatch("[^\n]+") do
		--: is(line, String)
		local property, cardinality_text = line:match("^; cardinality (%S+) (%S+)$")
		if property and cardinality_text then cardinality[property] = cardinality_text end
		local rule_name, definition = line:match("^([%a][%w-]*)%s*=/?(.*)$")
		if rule_name then
			name = rule_name:lower()
			source_lines_by_rule[name] = { definition or "" }
		else
			local source_lines = source_lines_by_rule[name]
			if source_lines then source_lines[#source_lines + 1] = line end
		end
	end

	local function inspect_node(node, property, depth)
		--: is(node, abnf.Node)
		--: is(property, PropertyFormat)
		--: is(depth, Number)
		--: returns()
		if node.discriminator == "text" then
			if node.text == ";" then property.is_structured = true elseif node.text == "," then property.has_list = true end
		elseif node.discriminator == "row" or node.discriminator == "one of" then for _, inner_node in ipairs(node.nodes) do inspect_node(inner_node, property, depth) end
		elseif node.discriminator == "again" then inspect_node(node.node, property, depth)
		elseif node.discriminator == "rule" then
			local encoding, definition = ENCODING_BY_RULE[node.name], rules[node.name]
			if encoding then
				-- If one alternative is a text, the whole value is read as one, because the other alternatives contain nothing that needs
				-- escapes.
				if property.encoding == "raw" or encoding == "text" then property.encoding = encoding end
			elseif definition and depth < 6 then inspect_node(definition, property, depth + 1) end
		else return end
	end
	local function property_from_node(node)
		--: is(node, abnf.Node)
		--: returns(PropertyFormat)
		local property = { encoding = "raw", is_structured = false, has_list = false }
		--: is(property, PropertyFormat)
		inspect_node(node, property, 0)
		return property
	end
	local function get_literal_text(node)
		--: is(node, Optional(abnf.Node))
		--: returns(Optional(String))
		if node and node.discriminator == "text" then return node.text else return nil end
	end
	-- The name in "BEGIN" ":" "VEVENT".
	local function get_component_name(rule)
		--: is(rule, String)
		--: returns(Optional(String))
		local node = rules[rule]
		if node and node.discriminator == "row" and get_literal_text(node.nodes[1]) == "BEGIN" then return get_literal_text(node.nodes[3]) else return nil end
	end
	local get_property_name
	function get_property_name(node)
		--: is(node, Optional(abnf.Node))
		--: returns(Optional(String), Optional(List(abnf.Node)))
		if not node then return nil end
		if node.discriminator == "one of" then return get_property_name(node.nodes[1]) elseif node.discriminator == "row" then
			local text = get_literal_text(node.nodes[1])
			if text and text:find("^%u[%u-]+$") then return text, node.nodes end
			return nil
		else return nil end
	end

	local properties, components, property_by_rule = {}, {}, {}
	--: is(properties, Map(String, PropertyFormat)); is(components, Map(String, ComponentFormat)); is(property_by_rule, Map(String, String))
	local outermost_component = "VCALENDAR"
	if next(cardinality) then
		-- The grammar of vCard has rules such as "FN-value = text", and only one component.
		outermost_component = "VCARD"
		local component = { properties = {}, inner_components = {} }
		--: is(component, ComponentFormat)
		for property_name, cardinality_text in pairs(cardinality) do
			local node = rules[property_name:lower() .. "-value"]
			if property_name ~= "BEGIN" and property_name ~= "END" then
				properties[property_name] = node and property_from_node(node) or UNKNOWN_PROPERTY
				component.properties[property_name] = { is_required = cardinality_text:sub(1, 1) == "1", is_many = cardinality_text:sub(-1) == "*" }
			end
		end
		components[outermost_component] = component
	else
		for _, rule in ipairs(grammar.rule_names) do
			local property_name, nodes = get_property_name(rules[rule])
			if property_name and nodes and property_name ~= "BEGIN" and rule:sub(-5) ~= "param" then
				-- A property has ":" where a parameter has "=".
				local colon_index = nil
				--: is(colon_index, Optional(Number))
				local is_property = false
				for i, node in ipairs(nodes) do
					if get_literal_text(node) == ":" then colon_index, is_property = i, true
					elseif node.discriminator == "rule" then is_property = is_property or node.name:find("param$") ~= nil
					else is_property = is_property end
				end
				if property_name == "TRIGGER" then is_property = true end
				if is_property then
					local value_nodes = {}
					--: is(value_nodes, List(abnf.Node))
					for i = (colon_index or #nodes) + 1, #nodes do
						local node = nodes[i]
						if node then value_nodes[#value_nodes + 1] = node end
					end
					properties[property_name] = colon_index and property_from_node({ discriminator = "row", nodes = value_nodes }) or UNKNOWN_PROPERTY
					property_by_rule[rule] = property_name
				end
			end
		end
		local function read_cardinalities(rule, component)
			--: is(rule, String)
			--: is(component, ComponentFormat)
			--: returns()
			local comments, is_comment_used = "", false
			-- For a choice between groups, such as "(audioprop / dispprop / emailprop)", only what all groups require is required.
			local referenced_groups = {}
			--: is(referenced_groups, List(ComponentFormat))
			for _, line in ipairs(source_lines_by_rule[rule] or {}) do
				local comment = line:match("^%s*;(.*)$")
				if comment then
					if is_comment_used then comments, is_comment_used = "", false end
					comments = comments .. " " .. comment
				else
					for referenced_rule in line:gsub('"[^"]*"', ""):gmatch("[%a][%w-]*") do
						--: is(referenced_rule, String)
						local key = referenced_rule:lower()
						local property, inner = property_by_rule[key], get_component_name(key)
						if property then
							is_comment_used = true
							component.properties[property] = { is_required = comments:find("REQUIRED", 1, true) ~= nil and not comments:find("OPTIONAL", 1, true) and not comments:find(" if ", 1, true),
								is_many = comments:find("MAY occur more", 1, true) ~= nil and not comments:find("NOT occur more", 1, true) }
						elseif inner then component.inner_components[inner] = true
						elseif key ~= rule and rules[key] and (key == "component" or not ENCODING_BY_RULE[key]) and key ~= "crlf" and key ~= "x-prop" and key ~= "iana-prop" then
							local group = { properties = {}, inner_components = {} }
							--: is(group, ComponentFormat)
							read_cardinalities(key, group)
							referenced_groups[#referenced_groups + 1] = group
						end
					end
				end
			end
			local is_choice = #referenced_groups > 1 and rule ~= "icalobject" and rule ~= "icalbody"
			for _, group in ipairs(referenced_groups) do
				for component_name in pairs(group.inner_components) do component.inner_components[component_name] = true end
				for property, often in pairs(group.properties) do
					local is_required, is_many = often.is_required, often.is_many
					if is_choice then
						for _, other in ipairs(referenced_groups) do
							local other_cardinality = other.properties[property]
							is_required, is_many = is_required and other_cardinality ~= nil and other_cardinality.is_required, is_many or other_cardinality ~= nil and other_cardinality.is_many
						end
					end
					component.properties[property] = { is_required = is_required, is_many = is_many }
				end
			end
		end
		for _, rule in ipairs(grammar.rule_names) do
			local component_name = get_component_name(rule)
			if component_name then
				local component = { properties = {}, inner_components = {} }
				--: is(component, ComponentFormat)
				read_cardinalities(rule, component)
				components[component_name] = component
			end
		end
	end

	local named_types = {}
	--: is(named_types, types.NamedTypes)
	local PARAMETERS_TYPE = { discriminator = "record", fields = {}, additional_fields_type = { discriminator = "any_of", member_types = { { discriminator = "text" }, { discriminator = "list", element_type = { discriminator = "text" } } } } }
	--: is(PARAMETERS_TYPE, Type)
	named_types.parameters = PARAMETERS_TYPE
	for component_name, component in pairs(components) do
		local fields = {}
		--: is(fields, List(types.Field))
		for property, occurrence in pairs(component.properties) do
			local property_type = { discriminator = "record", fields = { { name = "value", data_type = type_from_property(properties[property] or UNKNOWN_PROPERTY), is_required = true }, { name = "parameters", data_type = { discriminator = "named", name = "parameters" }, is_required = false } }, additional_fields_type = nil }
			--: is(property_type, Type)
			local property_list_type = { discriminator = "list", element_type = property_type }
			--: is(property_list_type, Type)
			fields[#fields + 1] = { name = property, data_type = occurrence.is_many and property_list_type or property_type, is_required = occurrence.is_required }
		end
		for inner_component_name in pairs(component.inner_components) do
			local component_type = { discriminator = "named", name = inner_component_name }
			--: is(component_type, Type)
			fields[#fields + 1] = { name = inner_component_name, data_type = { discriminator = "list", element_type = component_type }, is_required = false }
		end
		table.sort(fields, function(a, b) return a.name < b.name end)
		named_types[component_name] = { discriminator = "record", fields = fields, additional_fields_type = types.create_any_type("properties that no RFC has") }
	end
	return { outermost_component = outermost_component, properties = properties, components = components, named_types = named_types }
end

-- Splits the text at each separator that has no backslash before it.
local function split_unescaped(text, separator)
	--: is(text, String)
	--: is(separator, String)
	--: returns(List(String))
	local parts, part_start, search_position = {}, 1, 1
	--: is(parts, List(String))
	while true do
		local position = text:find("[\\" .. separator .. "]", search_position)
		if not position then break end
		if text:sub(position, position) == "\\" then search_position = position + 2
		else
			parts[#parts + 1] = text:sub(part_start, position - 1)
			part_start, search_position = position + 1, position + 1
		end
	end
	parts[#parts + 1] = text:sub(part_start)
	return parts
end
local CHARACTER_BY_ESCAPE = { n = "\n", N = "\n" }
--: is(CHARACTER_BY_ESCAPE, Map(String, String))

local function value_from_text(property, text)
	--: is(property, PropertyFormat)
	--: is(text, String)
	--: returns(Json)
	local function read_single_value(item_text)
		--: is(item_text, String)
		--: returns(Json)
		if property.encoding == "number" then return tonumber(item_text) or item_text end
		if property.encoding == "text" then return (item_text:gsub("\\(.)", function(escaped)
			--: is(escaped, String)
			return CHARACTER_BY_ESCAPE[escaped] or escaped
		end)) end
		return item_text
	end
	local function read_list(list_text)
		--: is(list_text, String)
		--: returns(Json)
		if not property.has_list then return read_single_value(list_text) end
		local items = {}
		--: is(items, List(Json))
		for _, item_text in ipairs(split_unescaped(list_text, ",")) do items[#items + 1] = read_single_value(item_text) end
		return { discriminator = "list", items = items }
	end
	if property.encoding == "pairs" then
		local fields = {}
		--: is(fields, Fields)
		for key, field_text in text:gmatch("([%w-]+)=([^;]*)") do fields[key:upper()] = field_text end
		return { discriminator = "object", fields = fields }
	end
	if not property.is_structured then return read_list(text) end
	local items = {}
	--: is(items, List(Json))
	for _, part_text in ipairs(split_unescaped(text, ";")) do items[#items + 1] = read_list(part_text) end
	return { discriminator = "list", items = items }
end

-- Returns the outermost components, the deviations from the grammar, and the name of each component. The names matter because some programs
-- pass on a "VEVENT" without a calendar around it.
function M.parse_components(format, text)
	--: is(format, ContentLineFormat)
	--: is(text, String)
	--: returns(List(Json), List(String), List(String))
	local deviations, component_values, component_names = {}, {}, {}
	--: is(deviations, List(String)); is(component_values, List(Json)); is(component_names, List(String))
	-- items_by_field: The items of the fields that can occur several times.
	--: OpenComponent = { name = String, fields = Fields, repeated_items_by_field = Map(String, List(Json)) }
	local open_components = {}
	--: is(open_components, List(OpenComponent))
	local line_number = 0
	local function add_deviation(description)
		--: is(description, String)
		--: returns()
		deviations[#deviations + 1] = "line " .. line_number .. ": " .. description
	end
	local function add_field(component, name, value, is_many)
		--: is(component, OpenComponent)
		--: is(name, String)
		--: is(value, Json)
		--: is(is_many, Boolean)
		--: returns()
		local items = component.repeated_items_by_field[name]
		if is_many and items then items[#items + 1] = value
		elseif is_many then
			local new_items = { value } --: is(new_items, List(Json))
			component.repeated_items_by_field[name], component.fields[name] = new_items, { discriminator = "list", items = new_items }
		else
			if component.fields[name] ~= nil then add_deviation(name .. " again in " .. component.name) end
			component.repeated_items_by_field[name], component.fields[name] = nil, value
		end
	end
	for line in (text:gsub("\r?\n[ \t]", "") .. "\n"):gmatch("([^\n]*)\n") do
		--: is(line, String)
		line_number = line_number + 1
		line = line:gsub("\r$", "")
		if line == "" then continue end
		-- Properties that belong together have the same group, such as "item1.EMAIL".
		local group, name, position = line:match("^([%w-]+)%.([%w-]+)()")
		if not group then name, position = line:match("^([%w-]+)()") end
		if not name or not position then add_deviation("no property") continue end
		name = name:upper()
		local parameters, has_parameters = {}, false
		--: is(parameters, Fields)
		if group then parameters.group, has_parameters = group, true end
		while line:sub(position, position) == ";" do
			local key, next_position = line:match("^;([%w-]+)=?()", position)
			if not key or not next_position then break end
			local values = {}
			--: is(values, List(Json))
			position = next_position
			repeat
				local parameter_value, value_end = line:match('^"([^"]*)"()', position)
				if not parameter_value then parameter_value, value_end = line:match('^([^",;:]*)()', position) end
				values[#values + 1] = parameter_value or ""
				position = value_end or position
				local is_more = line:sub(position, position) == ","
				if is_more then position = position + 1 end
			until not is_more
			has_parameters = true
			-- "TYPE=home;TYPE=fax" means the same as "TYPE=home,fax" (RFC 2426, section 4).
			local earlier_value = parameters[key:upper()]
			if earlier_value ~= nil then
				local all_values = {}
				--: is(all_values, List(Json))
				for _, earlier_item in ipairs(schema.items_from_json(earlier_value) or { earlier_value }) do all_values[#all_values + 1] = earlier_item end
				for _, new_value in ipairs(values) do all_values[#all_values + 1] = new_value end
				values = all_values
			end
			local first = values[1]
			if #values == 1 and first ~= nil then parameters[key:upper()] = first else parameters[key:upper()] = { discriminator = "list", items = values } end
		end
		if line:sub(position, position) ~= ":" then add_deviation("no value for " .. name) continue end
		local content = line:sub(position + 1)
		local open_component = open_components[#open_components]
		if name == "BEGIN" then
			open_components[#open_components + 1] = { name = content:upper(), fields = {}, repeated_items_by_field = {} }
		elseif name == "END" then
			if not open_component or open_component.name ~= content:upper() then add_deviation("END:" .. content .. " without its BEGIN") continue end
			table.remove(open_components)
			local component_value, enclosing_component = { discriminator = "object", fields = open_component.fields }, open_components[#open_components]
			--: is(component_value, Json)
			if enclosing_component then add_field(enclosing_component, open_component.name, component_value, true) else component_values[#component_values + 1], component_names[#component_names + 1] = component_value, open_component.name end
		elseif not open_component then add_deviation(name .. " outside of everything")
		else
			local property, component = format.properties[name], format.components[open_component.name]
			local cardinality = component and component.properties[name]
			-- Only the property determines the encoding. A parameter such as VALUE=DATE doesn't change it.
			local known_property = property or UNKNOWN_PROPERTY
			local property_fields = { value = value_from_text(known_property, content) }
			--: is(property_fields, Fields)
			if has_parameters then property_fields.parameters = { discriminator = "object", fields = parameters } end
			add_field(open_component, name, { discriminator = "object", fields = property_fields }, not cardinality or cardinality.is_many)
		end
	end
	for _, unclosed in ipairs(open_components) do add_deviation(unclosed.name .. " doesn't end") end
	return component_values, deviations, component_names
end

-- name: The component that the value is, or nil for the outermost one of the format.
function M.format_component(format, value, name)
	--: is(format, ContentLineFormat)
	--: is(value, Json)
	--: is(name, Optional(String))
	--: returns(String)
	local output_lines = {}
	--: is(output_lines, List(String))
	local function add_folded(line)
		--: is(line, String)
		--: returns()
		-- RFC 6350 forbids folding in the middle of a character.
		local position, max_bytes = 1, MAX_LINE_BYTES
		while #line - position + 1 > max_bytes do
			local line_end = position + max_bytes
			while line_end > position + 1 and (line:byte(line_end) or 0) >= 0x80 and (line:byte(line_end) or 0) < 0xC0 do line_end = line_end - 1 end
			output_lines[#output_lines + 1] = (position > 1 and " " or "") .. line:sub(position, line_end - 1)
			position, max_bytes = line_end, MAX_LINE_BYTES - 1
		end
		output_lines[#output_lines + 1] = (position > 1 and " " or "") .. line:sub(position)
	end
	local function text_from_value(property, json_value)
		--: is(property, PropertyFormat)
		--: is(json_value, Json)
		--: returns(String)
		local function format_single_value(item)
			--: is(item, Json)
			--: returns(String)
			local text = type(item) == "number" and json.serialize_number(item) or type(item) == "string" and item or type(item) == "boolean" and tostring(item):upper() or ""
			if property.encoding == "text" then return (text:gsub("[\\,;]", "\\%0"):gsub("\r?\n", "\\n")) end
			return (text:gsub("[\r\n]", ""))
		end
		local function format_list(list_value)
			--: is(list_value, Json)
			--: returns(String)
			local items, parts = schema.items_from_json(list_value), {}
			--: is(parts, List(String))
			if not items then return format_single_value(list_value) end
			for i, item in ipairs(items) do parts[i] = format_single_value(item) end
			return table.concat(parts, ",")
		end
		local fields, items, parts = schema.fields_from_json(json_value), schema.items_from_json(json_value), {}
		--: is(parts, List(String))
		if fields then
			-- FREQ must come first (RFC 5545, section 3.3.10).
			if fields.FREQ ~= nil then parts[1] = "FREQ=" .. format_single_value(fields.FREQ or "") end
			for _, key in ipairs(schema.list_sorted_names(fields)) do if key ~= "FREQ" then parts[#parts + 1] = key .. "=" .. format_list(fields[key] or "") end end
			return table.concat(parts, ";")
		end
		if not items or not property.is_structured then return format_list(json_value) end
		for i, item in ipairs(items) do parts[i] = format_list(item) end
		return table.concat(parts, ";")
	end
	local function write_component(name, component_fields)
		--: is(name, String)
		--: is(component_fields, Fields)
		--: returns()
		add_folded("BEGIN:" .. name)
		local keys, inner_component_names = {}, {}
		--: is(keys, List(String)); is(inner_component_names, List(String))
		-- In a vCard, VERSION must follow BEGIN. Inner components come after the properties.
		if component_fields.VERSION ~= nil then keys[1] = "VERSION" end
		for _, key in ipairs(schema.list_sorted_names(component_fields)) do
			local first_item = (schema.items_from_json(component_fields[key]) or {})[1]
			local is_inner = format.components[key] ~= nil or first_item ~= nil and (schema.fields_from_json(first_item) or NO_FIELDS).value == nil
			if key ~= "VERSION" then if is_inner then inner_component_names[#inner_component_names + 1] = key else keys[#keys + 1] = key end end
		end
		for _, key in ipairs(keys) do
			local property, property_value = format.properties[key] or UNKNOWN_PROPERTY, component_fields[key]
			for _, occurrence in ipairs(schema.items_from_json(property_value) or { property_value or false }) do
				local fields = schema.fields_from_json(occurrence) or NO_FIELDS
				local parameters, line = schema.fields_from_json(fields.parameters) or NO_FIELDS, key
				local group = parameters.group
				if type(group) == "string" then line = group .. "." .. key end
				for _, parameter_name in ipairs(schema.list_sorted_names(parameters)) do
					if parameter_name ~= "group" then
						local values = {}
						--: is(values, List(String))
						for _, parameter_value in ipairs(schema.items_from_json(parameters[parameter_name]) or { parameters[parameter_name] or "" }) do
							local text = type(parameter_value) == "string" and parameter_value:gsub('["\r\n]', "") or ""
							values[#values + 1] = text:find("[,;:]") and '"' .. text .. '"' or text
						end
						line = line .. ";" .. parameter_name .. "=" .. table.concat(values, ",")
					end
				end
				add_folded(line .. ":" .. text_from_value(property, fields.value or ""))
			end
		end
		for _, key in ipairs(inner_component_names) do for _, inner_component in ipairs(schema.items_from_json(component_fields[key]) or {}) do write_component(key, schema.fields_from_json(inner_component) or NO_FIELDS) end end
		add_folded("END:" .. name)
	end
	write_component(name or format.outermost_component, schema.fields_from_json(value) or NO_FIELDS)
	return table.concat(output_lines, "\r\n") .. "\r\n"
end

return M
