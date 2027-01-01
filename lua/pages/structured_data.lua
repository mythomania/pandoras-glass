-- Extracts the data for programs from a page: JSON-LD (https://www.w3.org/TR/json-ld11/), microdata
-- (https://html.spec.whatwg.org/multipage/microdata.html) and Open Graph (https://ogp.me).
local json = require("web.json")
local html = require("pages.html")
local schema = require("net.json_schema")
local xml = require("net.xml")

local M = {}

--: StructuredDataText = { discriminator = "text", name = String, text = String }
--: NestedStructuredData = { discriminator = "item", name = String, nested_item = StructuredDataItem }
--: StructuredDataProperty = OneOf(StructuredDataText, NestedStructuredData)
-- item_types: for example { "Event" }. "https://schema.org/" is removed. The item with a page's Open Graph data has a type such as
-- "og:website".
--: StructuredDataItem = { item_types = List(String), properties = List(StructuredDataProperty) }

local MAX_NESTING_DEPTH = 20

local function short_type_from_url(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("^https?://schema%.org/", ""):gsub("^schema:", ""))
end

local function item_from_json_ld(value, depth)
	--: is(value, schema.Fields)
	--: is(depth, Number)
	--: returns(StructuredDataItem)
	local item = { item_types = {}, properties = {} } --: is(item, StructuredDataItem)
	for _, type_name in ipairs(schema.items_from_json(value["@type"]) or { value["@type"] or false }) do if type(type_name) == "string" then item.item_types[#item.item_types + 1] = short_type_from_url(type_name) end end
	for _, name in ipairs(schema.list_sorted_names(value)) do
		if name:sub(1, 1) == "@" and name ~= "@id" then continue end
		for _, property_value in ipairs(schema.items_from_json(value[name]) or { value[name] or false }) do
			local nested_fields = schema.fields_from_json(property_value)
			if nested_fields and nested_fields["@value"] ~= nil then
				local literal_value = nested_fields["@value"]
				if type(literal_value) == "string" then item.properties[#item.properties + 1] = { discriminator = "text", name = name, text = literal_value } end
			elseif nested_fields then if depth < MAX_NESTING_DEPTH then item.properties[#item.properties + 1] = { discriminator = "item", name = name, nested_item = item_from_json_ld(nested_fields, depth + 1) } end
			elseif type(property_value) == "string" then item.properties[#item.properties + 1] = { discriminator = "text", name = name, text = property_value }
			elseif type(property_value) == "number" then item.properties[#item.properties + 1] = { discriminator = "text", name = name, text = property_value % 1 == 0 and ("%.0f"):format(property_value) or tostring(property_value) }
			elseif type(property_value) == "boolean" and value[name] ~= nil then item.properties[#item.properties + 1] = { discriminator = "text", name = name, text = tostring(property_value) } end
		end
	end
	return item
end

-- The attribute that contains the value, by the name of the element (HTML standard, 5.2.4).
local VALUE_ATTRIBUTES = { meta = "content", audio = "src", embed = "src", iframe = "src", img = "src", source = "src", track = "src", video = "src", a = "href", area = "href", link = "href", object = "data", data = "value", meter = "value", time = "datetime" }
--: is(VALUE_ATTRIBUTES, Map(String, String))
local function item_from_microdata(element, depth)
	--: is(element, xml.XmlElement)
	--: is(depth, Number)
	--: returns(StructuredDataItem)
	local item = { item_types = {}, properties = {} } --: is(item, StructuredDataItem)
	for type_url in (element.attributes.itemtype or ""):gmatch("%S+") do item.item_types[#item.item_types + 1] = short_type_from_url(type_url) end
	html.visit_descendant_elements(element, function(descendant)
		local property_names, is_item = descendant.attributes.itemprop, descendant.attributes.itemscope ~= nil
		if property_names then
			local nested_item = is_item and depth < MAX_NESTING_DEPTH and item_from_microdata(descendant, depth + 1) or nil
			-- By the standard, `content` only applies to some elements, but pages use it on all of them.
			local text = descendant.attributes.content or descendant.attributes[VALUE_ATTRIBUTES[descendant.name] or ""] or html.get_visible_text(descendant)
			for name in property_names:gmatch("%S+") do item.properties[#item.properties + 1] = nested_item and { discriminator = "item", name = name, nested_item = nested_item } or { discriminator = "text", name = name, text = text } end
		end
		return is_item
	end)
	return item
end

-- root: from a parser of pages.html.create_xml_tree_parser.
function M.extract_items(root)
	--: is(root, xml.XmlElement)
	--: returns(List(StructuredDataItem))
	local items, open_graph_item = {}, { item_types = {}, properties = {} }
	--: is(items, List(StructuredDataItem)); is(open_graph_item, StructuredDataItem)
	local function add_json_ld(value)
		--: is(value, json.Json)
		--: returns()
		for _, json_item in ipairs(schema.items_from_json(value) or { value }) do
			local fields = schema.fields_from_json(json_item)
			local nested_graph = fields and fields["@graph"]
			if nested_graph ~= nil then add_json_ld(nested_graph) elseif fields then items[#items + 1] = item_from_json_ld(fields, 1) end
		end
	end
	html.visit_descendant_elements(root, function(element)
		local attributes = element.attributes
		local name, content = attributes.property, attributes.content
		if element.name == "script" and (attributes.type or ""):lower():find("^application/ld%+json") then
			local first_node = element.nodes[1]
			local value = first_node and first_node.discriminator == "text" and json.parse(first_node.text)
			if value then add_json_ld(value) end
		elseif element.name == "meta" and name and content and name:find("^%a+:") then
			if name == "og:type" then open_graph_item.item_types = { "og:" .. content } end
			open_graph_item.properties[#open_graph_item.properties + 1] = { discriminator = "text", name = name, text = content }
		elseif attributes.itemscope and not attributes.itemprop then items[#items + 1] = item_from_microdata(element, 1) end
		return false
	end)
	if #open_graph_item.properties > 0 then items[#items + 1] = open_graph_item end
	return items
end

-- Returns the text of the first property with this name that has one.
function M.find_property_text(item, name)
	--: is(item, StructuredDataItem)
	--: is(name, String)
	--: returns(Optional(String))
	for _, property in ipairs(item.properties) do if property.discriminator == "text" and property.name == name then return property.text end end
	return nil
end
-- Returns the value of the first property with this name that is an item.
function M.find_nested_item(item, name)
	--: is(item, StructuredDataItem)
	--: is(name, String)
	--: returns(Optional(StructuredDataItem))
	for _, property in ipairs(item.properties) do if property.discriminator == "item" and property.name == name then return property.nested_item end end
	return nil
end

return M
