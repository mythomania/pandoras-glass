-- Parses the markup of an SVG file into a tree (pages.dom_tree). If the file is damaged, the elements before the damage are kept, as in
-- browsers.
local tree = require("pages.dom_tree")
local tags = require("documents.source_mapped_xml")
local encodings = require("unicode.encodings")

local M = {}

--: local Element = tree.Element

-- Limits against malicious files, such as ones whose entities consist of many other entities.
local MAX_ELEMENTS, MAX_DEPTH, MAX_ENTITY_BYTES = 300000, 250, 2 ^ 20

local function parse_entity_declarations(internal_subset)
	--: is(internal_subset, String)
	--: returns(Map(String, String))
	local entities, byte_count = {}, 0 --: is(entities, Map(String, String))
	for name, quote, value_position in internal_subset:gmatch("<!ENTITY%s+([%w_:.-]+)%s+([\"'])()") do
		local start_position = tonumber(value_position) or 1
		local end_position = internal_subset:find(quote, start_position, true)
		if end_position and not entities[name] then
			-- Entities in the value are expanded immediately, so only those that are declared earlier count.
			local entity_value = internal_subset:sub(start_position, end_position - 1):gsub("&([%w_:.-]+);", function(other_name) return entities[other_name] end)
			byte_count = byte_count + #entity_value
			if byte_count > MAX_ENTITY_BYTES then error("it has too many entities", 0) end
			entities[name] = entity_value
		end
	end
	return entities
end

-- Detects the encoding from a byte order mark or the XML declaration. Without either, the text is UTF-8.
local function convert_to_utf8(text)
	--: is(text, String)
	--: returns(String)
	if text:sub(1, 3) == "\239\187\191" then return text:sub(4) end
	if text:sub(1, 2) == "\255\254" then return (encodings.decode_reversibly(text:sub(3), "utf-16le")) end
	if text:sub(1, 2) == "\254\255" then return (encodings.decode_reversibly(text:sub(3), "utf-16be")) end
	local encoding_name = text:match("^<%?xml[^>]-encoding%s*=%s*[\"']([%w_.:-]+)[\"']")
	local lowercase_name = encoding_name and encoding_name:lower()
	if lowercase_name == "iso-8859-1" or lowercase_name == "windows-1252" then return (encodings.decode_reversibly(text, "windows-1252")) end
	return text
end

-- Returns the <svg> element, or nil and the reason why there is none, and as the third result whether the file is incomplete. Raises an
-- error if the file is over a limit.
-- Names have no prefix ("svg:rect" is "rect", "xlink:href" is "href"), except those of elements from unknown namespaces, such as
-- Inkscape's.
function M.parse_svg(svg_bytes)
	--: is(svg_bytes, String)
	--: returns(Optional(Element), Optional(String), Boolean)
	local text = convert_to_utf8(svg_bytes)
	local entities, expanded_byte_count = {}, 0 --: is(entities, Map(String, String))
	local function expand_entities(value)
		--: is(value, String)
		--: returns(String)
		if not value:find("&", 1, true) then return value end
		if next(entities) then
			value = value:gsub("&([%a_:][%w_:.-]*);", function(name)
				local entity_value = entities[name]
				expanded_byte_count = expanded_byte_count + (entity_value and #entity_value or 0)
				if expanded_byte_count > 16 * MAX_ENTITY_BYTES then error("it has too many entities", 0) end
				return entity_value
			end)
		end
		return tags.decode_character_references(value, false)
	end
	local container = tree.create_element("", {}, 0, "svg")
	local open_elements, position, element_count = { container }, 1, 0 --: is(open_elements, List(Element))
	local function append_text(value)
		--: is(value, String)
		--: returns()
		if value ~= "" and #open_elements > 1 then tree.append_child(open_elements[#open_elements] or container, tree.create_text(value)) end
	end
	while true do
		local tag_position = text:find("<", position, true)
		if not tag_position then break end
		if tag_position > position then append_text(expand_entities(text:sub(position, tag_position - 1))) end
		local second_character = text:sub(tag_position + 1, tag_position + 1)
		if text:sub(tag_position, tag_position + 3) == "<!--" then
			local _, end_position = text:find("-->", tag_position + 4, true)
			if not end_position then break end
			position = end_position + 1
		elseif text:sub(tag_position, tag_position + 8) == "<![CDATA[" then
			local end_position = text:find("]]>", tag_position + 9, true)
			if not end_position then break end
			append_text(text:sub(tag_position + 9, end_position - 1))
			position = end_position + 3
		elseif second_character == "?" then
			local _, end_position = text:find("?>", tag_position, true)
			if not end_position then break end
			position = end_position + 1
		elseif second_character == "!" then
			local subset_position = text:match("^<!DOCTYPE[^>%[]*%[()", tag_position)
			local end_position = text:find(">", tag_position, true)
			if subset_position then
				local subset_start = tonumber(subset_position) or tag_position
				local subset_end, after_doctype = text:match("()%]%s*>()", subset_start)
				if not subset_end or not after_doctype then break end
				entities, end_position = parse_entity_declarations(text:sub(subset_start, (tonumber(subset_end) or subset_start) - 1)), (tonumber(after_doctype) or 1) - 1
			end
			if not end_position then break end
			position = end_position + 1
		elseif second_character == "/" then
			local end_position = text:find(">", tag_position, true)
			if not end_position then break end
			if #open_elements > 1 then open_elements[#open_elements] = nil end
			position = end_position + 1
		else
			local name, after_name = text:match("^([%a_:][^%s/>]*)()", tag_position + 1)
			local tag_end = tonumber(after_name)
			if not name or not tag_end then break end
			local attributes, is_complete = {}, false --: is(attributes, Map(String, String))
			while true do
				tag_end = tonumber((text:match("^%s*()", tag_end))) or tag_end
				local key, quote, after_quote = text:match("^([^%s=/>]+)%s*=%s*([\"'])()", tag_end)
				local value_start = tonumber(after_quote)
				if not key or not quote or not value_start then break end
				local value_end = text:find(quote, value_start, true)
				if not value_end then break end
				local prefix, local_name = key:match("^([^:]*):(.+)$")
				-- "xml:space" keeps its prefix, and other prefixed attributes, such as "xmlns:a", are dropped.
				if prefix == "xlink" and local_name and attributes[local_name] == nil then attributes[local_name] = expand_entities(text:sub(value_start, value_end - 1))
				elseif not prefix or prefix == "xml" then attributes[key] = expand_entities(text:sub(value_start, value_end - 1)) end
				tag_end = value_end + 1
			end
			local closing_character = text:sub(tag_end, tag_end)
			local is_self_closing = closing_character == "/"
			if is_self_closing then closing_character, tag_end = text:sub(tag_end + 1, tag_end + 1), tag_end + 1 end
			is_complete = closing_character == ">"
			if not is_complete then break end
			element_count = element_count + 1
			if element_count > MAX_ELEMENTS then error("it has more than " .. MAX_ELEMENTS .. " elements", 0) end
			local prefix, local_name = name:match("^([^:]*):(.+)$")
			-- The prefix stays, so that neither the element nor the text in it is rendered.
			local has_foreign_prefix = prefix ~= nil and prefix ~= "svg" and prefix ~= "xhtml" and prefix ~= "html" and prefix ~= "h"
			local new_element = tree.create_element(has_foreign_prefix and name or local_name or name, attributes, tag_position - 1, "svg")
			tree.append_child(open_elements[#open_elements] or container, new_element)
			if not is_self_closing then
				open_elements[#open_elements + 1] = new_element
				if #open_elements > MAX_DEPTH then error("its elements are too deep in one another", 0) end
			end
			position = tag_end + 1
		end
	end
	local is_incomplete = #open_elements > 1 or text:find("<", position, true) ~= nil
	for _, node in ipairs(container.child_nodes) do if node.discriminator == "element" and node.name == "svg" then return node, nil, is_incomplete end end
	return nil, "there is no <svg> in it", is_incomplete
end

return M
