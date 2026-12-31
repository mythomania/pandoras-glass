-- Reads DTDs into types (net.service_types) with the XML names that net.xml_values needs. It is meant for the DTDs in RFCs, which use
-- namespaces.
--
-- An empty element is a record without fields. A choice between elements is a record in which each of them is optional. If an element has
-- both text and attributes, the text is in the field "".
local types = require("net.service_types")

local M = {}

--: local Type = types.DataType
--: DtdProperty = { xml_namespace = String, name = String }
-- read_declarations(text, default_namespace): Can be called for several documents, which can refer to each other. A later declaration
-- replaces an earlier one. In a declaration, "DAV:prop" is "prop" in the namespace "DAV:".
-- finish(): Completes named_types. Call it after the last document.
-- named_types: By create_type_name(namespace, local_name). properties: The elements marked with the comment "<!-- property -->".
--: DtdReader = { read_declarations = Function({ String, String }, {}), finish = Function({}, {}), named_types = types.NamedTypes, properties = List(DtdProperty) }

function M.create_type_name(namespace, name)
	--: is(namespace, String)
	--: is(name, String)
	--: returns(String)
	return namespace .. " " .. name
end

function M.create_reader()
	--: returns(DtdReader)
	local named_types, properties = {}, {}
	--: is(named_types, types.NamedTypes); is(properties, List(DtdProperty))
	local attributes_by_type, is_property = {}, {}
	--: is(attributes_by_type, Map(String, List(types.Field))); is(is_property, Set(String))
	--: ElementDeclaration = { xml_namespace = String, name = String, content_model = String }
	local element_by_type, type_names = {}, {}
	--: is(element_by_type, Map(String, ElementDeclaration)); is(type_names, List(String))

	local function split_qualified_name(name, default_namespace)
		--: is(name, String)
		--: is(default_namespace, String)
		--: returns(String, String)
		local namespace, local_name = name:match("^(.*:)([^:]*)$")
		if not namespace or not local_name then return default_namespace, name end
		-- In "urn:ietf:params:xml:ns:caldav:calendar", the last colon only separates the name. The namespace "DAV:" itself ends with a
		-- colon.
		return namespace == "DAV:" and namespace or namespace:sub(1, -2), local_name
	end

	local function read_declarations(text, default_namespace)
		--: is(text, String)
		--: is(default_namespace, String)
		--: returns()

		for declaration_type, qualified_name, definition, comment in text:gmatch("<!(%u+)%s+(%S+)%s+([^>]*)>([^\n]*)") do
			--: is(declaration_type, String); is(qualified_name, String); is(definition, String); is(comment, String)
			local namespace, name = split_qualified_name(qualified_name, default_namespace)
			local type_name = M.create_type_name(namespace, name)
			if declaration_type == "ELEMENT" then
				if not element_by_type[type_name] then type_names[#type_names + 1] = type_name end
				element_by_type[type_name] = { xml_namespace = namespace, name = name, content_model = definition }
				if comment:find("property", 1, true) and not is_property[type_name] then
					is_property[type_name] = true
					properties[#properties + 1] = { xml_namespace = namespace, name = name }
				end
			elseif declaration_type == "ATTLIST" then
				local attribute_fields, position = {}, 1
				--: is(attribute_fields, List(types.Field))
				while true do
					local attribute_name, attribute_type, end_position = definition:match("^%s*([%w:-]+)%s+(%b())%s*()", position)
					if not attribute_name then attribute_name, attribute_type, end_position = definition:match("^%s*([%w:-]+)%s+(%u+)%s*()", position) end
					if not attribute_name or not attribute_type or not end_position then break end
					local choices = nil
					--: is(choices, Optional(List(String)))
					if attribute_type:sub(1, 1) == "(" then
						local values = {}
						--: is(values, List(String))
						for value in attribute_type:gmatch("[%w-]+") do values[#values + 1] = value end
						choices = values
					end
					local default_value, next_position = definition:match('^"([^"]*)"()', end_position)
					if not next_position then next_position = definition:match("^#%u+()", end_position) end
					attribute_fields[#attribute_fields + 1] = { name = attribute_name, data_type = { discriminator = "text", choices = choices }, is_required = definition:find("^#REQUIRED", end_position) ~= nil, default_value = default_value,
						xml_mapping = { name = attribute_name, is_attribute = true, is_flattened = false } }
					position = next_position or end_position
				end
				attributes_by_type[type_name] = attribute_fields
			end
		end
	end

	local function read_content_model(element)
		--: is(element, ElementDeclaration)
		--: returns(List(types.Field), Boolean, Boolean)
		local fields, by_name = {}, {}
		--: is(fields, List(types.Field)); is(by_name, Map(String, Number))
		local text, position, has_text = element.content_model, 1, false
		local function add_child(name, is_required, is_many)
			--: is(name, String)
			--: is(is_required, Boolean)
			--: is(is_many, Boolean)
			--: returns()
			local namespace, local_name = split_qualified_name(name, element.xml_namespace)
			local field_index = by_name[local_name]
			local earlier_field = field_index and fields[field_index]
			local child_type = { discriminator = "named", name = M.create_type_name(namespace, local_name) }
			--: is(child_type, Type)
			if earlier_field and field_index then is_required, is_many = is_required and earlier_field.is_required, true end
			local child_list_type = { discriminator = "list", element_type = child_type }
			--: is(child_list_type, Type)
			local field = { name = local_name, data_type = is_many and child_list_type or child_type, is_required = is_required, xml_mapping = { name = local_name, xml_namespace = namespace, is_attribute = false, is_flattened = is_many } }
			--: is(field, types.Field)
			if field_index then fields[field_index] = field else
				fields[#fields + 1] = field
				by_name[local_name] = #fields
			end
		end
		local function read_group(is_required, is_many)
			--: is(is_required, Boolean)
			--: is(is_many, Boolean)
			--: returns()
			-- The separator and the occurrence mark of a group are only known after its members, so the end of the group is searched first.
			local depth, i, is_choice = 0, position, false
			while i <= #text do
				local character = text:sub(i, i)
				if character == "(" then depth = depth + 1 elseif character == ")" then
					if depth == 0 then break end
					depth = depth - 1
				elseif character == "|" and depth == 0 then is_choice = true end
				i = i + 1
			end
			local occurrence_mark = text:sub(i + 1, i + 1)
			local is_member_required, is_member_repeated = is_required and not is_choice and occurrence_mark ~= "?" and occurrence_mark ~= "*", is_many or occurrence_mark == "*" or occurrence_mark == "+"
			while position < i do
				local character = text:sub(position, position)
				if character == "(" then
					position = position + 1
					read_group(is_member_required, is_member_repeated)
				else
					local name, child_occurrence_mark, member_end = text:match("^([%w:-]+)([?*+]?)()", position)
					if name and member_end then
						add_child(name, is_member_required and child_occurrence_mark ~= "?" and child_occurrence_mark ~= "*", is_member_repeated or child_occurrence_mark == "*" or child_occurrence_mark == "+")
						position = member_end
					else
						local end_position = text:match("^#PCDATA()", position)
						if end_position then has_text = true end
						position = end_position or position + 1
					end
				end
			end
			position = i + 1
			if text:find("^[?*+]", position) then position = position + 1 end
		end
		if text:find("^%s*%(") then
			position = (text:find("(", 1, true) or 0) + 1
			read_group(true, false)
		end
		return fields, has_text or text:find("^#?P?CDATA") ~= nil, text:find("^%s*ANY") ~= nil
	end

	return { read_declarations = read_declarations, named_types = named_types, properties = properties, finish = function()
		for _, type_name in ipairs(type_names) do
			local element = element_by_type[type_name]
			if element then
				local fields, has_text, is_any = read_content_model(element)
				for _, attribute in ipairs(attributes_by_type[type_name] or {}) do fields[#fields + 1] = attribute end
				local has_no_fields = #fields == 0
				if has_text and has_no_fields then named_types[type_name] = { discriminator = "text" }
				else
					if has_text then fields[#fields + 1] = { name = "", data_type = { discriminator = "text" }, is_required = false, xml_mapping = { name = "", is_attribute = false, is_flattened = false } } end
					named_types[type_name] = { discriminator = "record", fields = fields, additional_fields_type = (is_any or not has_text) and types.create_any_type("others can have more in it") or nil }
				end
			end
		end
	end }
end

return M
