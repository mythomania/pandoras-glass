-- Converts between JSON values and XML elements according to their types (net.service_types). The xml_mapping of a field determines its
-- name in XML; without one, it is the name of the field.
local json = require("web.json")
local schema = require("net.json_schema")
local types = require("net.service_types")
local xml = require("net.xml")

local M = {}

--: local Json = json.Json
--: local Type = types.DataType
--: local Element = xml.XmlElement
local NO_NAMED_TYPES = {}
--: is(NO_NAMED_TYPES, types.NamedTypes)

local function text_from_value(value)
	--: is(value, Json)
	--: returns(String)
	if type(value) == "string" then return value end
	if type(value) == "number" then return json.serialize_number(value) end
	if type(value) == "boolean" then return value and "true" or "false" end
	return value.discriminator == "null" and "" or json.serialize(value)
end
M.text_from_value = text_from_value

-- Returns the only alternative that isn't null, because XML has no null, or the type itself.
local function get_non_null_type(data_type, names)
	--: is(data_type, Type)
	--: is(names, types.NamedTypes)
	--: returns(Type)
	local data_type = types.flatten_type(data_type, names)
	local any_of = types.as_any_of(data_type)
	if any_of then
		local non_null_types = {}
		--: is(non_null_types, List(Type))
		for _, alternative in ipairs(any_of.member_types) do
			local is_null = alternative.discriminator == "null"
			if not is_null then non_null_types[#non_null_types + 1] = alternative end
		end
		local first = non_null_types[1]
		if #non_null_types == 1 and first then return types.flatten_type(first, names) end
	end
	return data_type
end

local function get_xml_name(field)
	--: is(field, types.Field)
	--: returns(String)
	local xml_mapping = field.xml_mapping
	return xml_mapping and xml_mapping.name or field.name
end

-- name, namespace: Those of the returned element.
function M.element_from_value(value, data_type, named_types, name, namespace)
	--: is(value, Json)
	--: is(data_type, Type)
	--: is(named_types, types.NamedTypes)
	--: is(name, String)
	--: is(namespace, String)
	--: returns(Element)
	local element = xml.create_element(name, namespace)
	local data_type = get_non_null_type(data_type, named_types)
	if type(value) ~= "table" or value.discriminator == "null" then
		local text = text_from_value(value)
		if text ~= "" then xml.append_text(element, text) end
		return element
	end
	if value.discriminator == "list" then
		local element_type = data_type.discriminator == "list" and data_type.element_type or types.create_any_type("")
		for _, item in ipairs(value.items) do xml.append_element(element, M.element_from_value(item, element_type, named_types, "member", namespace)) end
		return element
	end
	local fields, is_known = value.fields, {}
	--: is(is_known, Set(String))
	local record = types.as_record(data_type)
	if record then
		for _, field in ipairs(record.fields) do
			is_known[field.name] = true
			local item, xml_mapping = fields[field.name], field.xml_mapping
			local xml_name, field_namespace = get_xml_name(field), xml_mapping and xml_mapping.xml_namespace or namespace
			if item ~= nil then
				if xml_mapping and xml_mapping.is_attribute then element.attributes[xml_mapping.xml_namespace and "{" .. xml_mapping.xml_namespace .. "}" .. xml_name or xml_name] = text_from_value(item)
				elseif type(item) == "table" and item.discriminator == "list" then
					local field_type = get_non_null_type(field.data_type, named_types)
					local element_type = field_type.discriminator == "list" and field_type.element_type or types.create_any_type("")
					local container = element
					if not xml_mapping or not xml_mapping.is_flattened then
						container = xml.create_element(xml_name, field_namespace)
						xml.append_element(element, container)
					end
					for _, list_item in ipairs(item.items) do
						xml.append_element(container, M.element_from_value(list_item, element_type, named_types, xml_mapping and xml_mapping.is_flattened and xml_name or xml_mapping and xml_mapping.item_name or "member", field_namespace))
					end
				elseif xml_name == "" then xml.append_text(element, text_from_value(item))
				else xml.append_element(element, M.element_from_value(item, field.data_type, named_types, xml_name, field_namespace)) end
			end
		end
	end
	for key, item in pairs(fields) do
		if not is_known[key] then
			if key == "" then xml.append_text(element, text_from_value(item))
			elseif key:sub(1, 1) == "@" then element.attributes[key:sub(2)] = text_from_value(item)
			else xml.append_element(element, M.element_from_value(item, types.create_any_type(""), named_types, key, namespace)) end
		end
	end
	return element
end

-- Returns a text if the element contains only text. Otherwise returns a record with the attributes as "@name" and the child elements by
-- name; several of the same name become a list. The text is in "" if there are no child elements, otherwise it is dropped.
function M.value_from_untyped_element(element)
	--: is(element, Element)
	--: returns(Json)
	-- lists_by_name: The lists of child elements that occur several times.
	local fields, lists_by_name, has_only_text = {}, {}, true
	--: is(fields, Map(String, Json)); is(lists_by_name, Map(String, List(Json)))
	for key, value in pairs(element.attributes) do fields["@" .. key] = value has_only_text = false end
	local children = xml.get_child_elements(element)
	for _, child in ipairs(children) do
		has_only_text = false
		local value, earlier_value, values = M.value_from_untyped_element(child), fields[child.name], lists_by_name[child.name]
		if earlier_value == nil then fields[child.name] = value
		elseif values then values[#values + 1] = value
		else
			local both = { earlier_value, value } --: is(both, List(Json))
			lists_by_name[child.name], fields[child.name] = both, { discriminator = "list", items = both }
		end
	end
	if has_only_text then return xml.get_text_content(element) end
	if #children == 0 then
		local text = xml.get_text_content(element)
		if text ~= "" then fields[""] = text end
	end
	return { discriminator = "object", fields = fields }
end

local function value_from_text(text, data_type)
	--: is(text, String)
	--: is(data_type, Type)
	--: returns(Json)
	if data_type.discriminator == "number" then return tonumber(text) or text end
	local is_boolean = data_type.discriminator == "boolean"
	if is_boolean and (text == "true" or text == "1") then return true end
	if is_boolean and (text == "false" or text == "0") then return false end
	return text
end
M.value_from_text = value_from_text

-- Values that don't match the type stay as they are, such as a text where the type requires a number.
function M.value_from_element(element, data_type, names)
	--: is(element, Element)
	--: is(data_type, Type)
	--: is(names, types.NamedTypes)
	--: returns(Json)
	local data_type = get_non_null_type(data_type, names)
	if data_type.discriminator == "list" then
		local items = {}
		--: is(items, List(Json))
		for _, child in ipairs(xml.get_child_elements(element)) do items[#items + 1] = M.value_from_element(child, data_type.element_type, names) end
		return { discriminator = "list", items = items }
	end
	if data_type.discriminator ~= "record" then
		if data_type.discriminator == "any" then return M.value_from_untyped_element(element) end
		return value_from_text(xml.get_text_content(element), data_type)
	end
	local fields, is_read = {}, {}
	--: is(fields, Map(String, Json)); is(is_read, Set(String))
	for _, field in ipairs(data_type.fields) do
		local xml_mapping, xml_name = field.xml_mapping, get_xml_name(field)
		local field_type = get_non_null_type(field.data_type, names)
		local list_type = types.as_list(field_type)
		if xml_mapping and xml_mapping.is_attribute then
			local text = element.attributes[xml_mapping.xml_namespace and "{" .. xml_mapping.xml_namespace .. "}" .. xml_name or xml_name]
			if text then fields[field.name] = value_from_text(text, field_type) end
		elseif xml_name == "" then fields[field.name] = value_from_text(xml.get_text_content(element), field_type)
		else
			local children = xml.get_child_elements(element, xml_name)
			is_read[xml_name] = true
			if list_type then
				local items = {}
				--: is(items, List(Json))
				if xml_mapping and xml_mapping.is_flattened then
					for _, child in ipairs(children) do items[#items + 1] = M.value_from_element(child, list_type.element_type, names) end
				else
					for _, container in ipairs(children) do
						for _, child in ipairs(xml.get_child_elements(container)) do items[#items + 1] = M.value_from_element(child, list_type.element_type, names) end
					end
				end
				if #children > 0 then fields[field.name] = { discriminator = "list", items = items } end
			elseif children[1] then fields[field.name] = M.value_from_element(children[1], field.data_type, names) end
		end
	end
	-- Elements that the type doesn't describe are kept.
	local unread_element = xml.create_element(element.name, element.xml_namespace)
	for _, child in ipairs(xml.get_child_elements(element)) do
		if not is_read[child.name] then xml.append_element(unread_element, child) end
	end
	local unread_value = M.value_from_untyped_element(unread_element)
	for key, value in pairs(schema.fields_from_json(unread_value) or fields) do
		if fields[key] == nil then fields[key] = value end
	end
	return { discriminator = "object", fields = fields }
end

return M
