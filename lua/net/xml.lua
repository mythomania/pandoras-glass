-- Reads and writes XML 1.0 with namespaces. Documents can come from untrusted sources: Document types with declarations are rejected,
-- because their entities can expand without limit or refer to other files.
local json = require("web.json")
local utf8 = require("unicode.utf8")

local M = {}

--: XmlTextNode = { discriminator = "text", text = String }
--: XmlElementNode = { discriminator = "element", element = XmlElement }
--: XmlNode = OneOf(XmlTextNode, XmlElementNode)
-- name: Without prefix. xml_namespace: The namespace, or "". attributes: By name, or by "{namespace}name" if the attribute has a namespace.
--: XmlElement = { name = String, xml_namespace = String, attributes = Map(String, String), nodes = List(XmlNode) }
--: NamespaceByPrefix = Map(String, String)

local MAX_DEPTH = 256
local XML_NAMESPACE = "http://www.w3.org/XML/1998/namespace"
local CHARACTER_BY_ENTITY = { lt = "<", gt = ">", amp = "&", quot = '"', apos = "'" }
--: is(CHARACTER_BY_ENTITY, Map(String, String))

function M.create_element(name, namespace)
	--: is(name, String)
	--: is(namespace, String)
	--: returns(XmlElement)
	return { name = name, xml_namespace = namespace, attributes = {}, nodes = {} }
end

local WINDOWS_1252_CODE_POINTS = { [0x80] = 0x20AC, [0x82] = 0x201A, [0x84] = 0x201E, [0x85] = 0x2026, [0x91] = 0x2018, [0x92] = 0x2019, [0x93] = 0x201C, [0x94] = 0x201D, [0x95] = 0x2022, [0x96] = 0x2013, [0x97] = 0x2014, [0x99] = 0x2122 }
--: is(WINDOWS_1252_CODE_POINTS, Map(Number, Number))

local function decode_references(text)
	--: is(text, String)
	--: returns(String)
	if not text:find("&", 1, true) then return text end
	return (text:gsub("&([^;]*);?", function(name)
		--: is(name, String)
		local hexadecimal_digits = name:match("^#x(%x+)$")
		local code_point = hexadecimal_digits and tonumber(hexadecimal_digits, 16) or tonumber(name:match("^#(%d+)$") or "")
		if code_point then return code_point > 0 and code_point < 0x110000 and (code_point < 0xD800 or code_point > 0xDFFF) and utf8.encode_code_point(code_point) or error("not a character: &" .. name .. ";", 0) end
		return CHARACTER_BY_ENTITY[name] or error("an unknown entity: &" .. name:sub(1, 20) .. ";", 0)
	end))
end

local function resolve_name(namespaces, name, is_element)
	--: is(namespaces, NamespaceByPrefix)
	--: is(name, String)
	--: is(is_element, Boolean)
	--: returns(String, String)
	local prefix, local_name = name:match("^([^:]+):([^:]+)$")
	if not prefix or not local_name then return name, is_element and namespaces[""] or "" end
	if prefix == "xml" then return local_name, XML_NAMESPACE end
	return local_name, namespaces[prefix] or error("an unknown prefix: " .. prefix, 0)
end

local function parse_document(text)
	--: is(text, String)
	--: returns(XmlElement)
	text = text:gsub("^\239\187\191", ""):gsub("\r\n?", "\n")
	if not json.is_utf8(text) then
		if not text:sub(1, 200):lower():find("encoding=[\"']iso%-8859%-1") and not text:sub(1, 200):lower():find("encoding=[\"']windows%-1252") then error("not UTF-8", 0) end
		-- In ISO-8859-1, each byte is the character with that number. For 128 to 159, which are control characters there, Windows-1252
		-- applies.
		text = text:gsub("[\128-\255]", function(byte_text)
			--: is(byte_text, String)
			local code = byte_text:byte() or 0
			return utf8.encode_code_point(WINDOWS_1252_CODE_POINTS[code] or code)
		end)
	end
	local document = M.create_element("", "")
	local open_elements, namespace_stack, open_names = { document }, { {} }, {}
	--: is(open_elements, List(XmlElement)); is(namespace_stack, List(NamespaceByPrefix)); is(open_names, List(String))
	local position = 1
	while true do
		local parent, namespaces = open_elements[#open_elements] or document, namespace_stack[#namespace_stack] or {}
		local tag_start = text:find("<", position, true)
		local between = text:sub(position, (tag_start or #text + 1) - 1)
		if #open_elements > 1 then
			if between ~= "" then M.append_text(parent, decode_references(between)) end
		elseif between:find("%S") then error("text outside of the element", 0) end
		if not tag_start then break end
		local tag_type = text:sub(tag_start + 1, tag_start + 1)
		if tag_type == "?" then
			local _, end_position = text:find("?>", tag_start, true)
			position = (end_position or error("no end of <?", 0)) + 1
		elseif tag_type == "!" then
			if text:sub(tag_start, tag_start + 3) == "<!--" then
				local _, end_position = text:find("-->", tag_start + 4, true)
				position = (end_position or error("a comment without an end", 0)) + 1
			elseif text:sub(tag_start, tag_start + 8) == "<![CDATA[" then
				local section_end, after = text:find("]]>", tag_start + 9, true)
				if not section_end or not after then error("CDATA without an end", 0) end
				M.append_text(parent, text:sub(tag_start + 9, section_end - 1))
				position = after + 1
			elseif text:find("^<!DOCTYPE", tag_start) then
				local end_position = text:find("[%[>]", tag_start)
				if not end_position or text:sub(end_position, end_position) == "[" then error("a document type with declarations", 0) end
				position = end_position + 1
			else error("not XML: " .. text:sub(tag_start, tag_start + 20), 0) end
		elseif tag_type == "/" then
			local name, after = text:match("^</([^%s>]+)%s*>()", tag_start)
			if not name or not after or name ~= open_names[#open_names] then error("an end without its beginning: " .. text:sub(tag_start, tag_start + 30), 0) end
			table.remove(open_elements)
			table.remove(namespace_stack)
			table.remove(open_names)
			position = after
		else
			local name, next_position = text:match("^<([^%s/><&]+)()", tag_start)
			if not name or not next_position then error("not an element: " .. text:sub(tag_start, tag_start + 20), 0) end
			if #open_elements > MAX_DEPTH then error("too deep", 0) end
			if #open_elements == 1 and #document.nodes > 0 then error("more than one element", 0) end
			local raw_attributes, attribute_names, element_namespaces = {}, {}, namespaces
			--: is(raw_attributes, Map(String, String)); is(attribute_names, List(String))
			while true do
				local key, quote, value_start = text:match("^%s+([^%s=/><]+)%s*=%s*([\"'])()", next_position)
				if not key or not quote or not value_start then break end
				local value_end = text:find(quote, value_start, true) or error("an attribute without an end", 0)
				if raw_attributes[key] then error("an attribute twice: " .. key, 0) end
				local value = decode_references((text:sub(value_start, value_end - 1):gsub("[\t\n]", " ")))
				raw_attributes[key] = value
				local prefix = key == "xmlns" and "" or key:match("^xmlns:(.+)$")
				if prefix then
					if element_namespaces == namespaces then
						element_namespaces = {}
						for known, namespace in pairs(namespaces) do element_namespaces[known] = namespace end
					end
					element_namespaces[prefix] = value
				else attribute_names[#attribute_names + 1] = key end
				next_position = value_end + 1
			end
			local self_closing_mark, next_at = text:match("^%s*(/?)>()", next_position)
			if not self_closing_mark or not next_at then error("an element without an end: " .. name, 0) end
			local own_name, namespace = resolve_name(element_namespaces, name, true)
			local element = M.create_element(own_name, namespace)
			for _, key in ipairs(attribute_names) do
				local local_name, attribute_namespace = resolve_name(element_namespaces, key, false)
				element.attributes[attribute_namespace == "" and local_name or "{" .. attribute_namespace .. "}" .. local_name] = raw_attributes[key]
			end
			M.append_element(parent, element)
			if self_closing_mark == "" then
				open_elements[#open_elements + 1], namespace_stack[#namespace_stack + 1], open_names[#open_names + 1] = element, element_namespaces, name
			end
			position = next_at
		end
	end
	if #open_elements > 1 then error("no end of " .. (open_names[#open_names] or ""), 0) end
	local node = document.nodes[1]
	if not node or node.discriminator ~= "element" then error("no element", 0) end
	return node.element
end

-- Returns nil and an error message if the text isn't well-formed XML.
function M.parse(text)
	--: is(text, String)
	--: returns(Optional(XmlElement), Optional(String))
	local is_valid, value_or_why = pcall(function() return parse_document(text) end)
	if not is_valid then return nil, value_or_why end
	return value_or_why, nil
end

local ESCAPES = { ["<"] = "&lt;", [">"] = "&gt;", ["&"] = "&amp;", ['"'] = "&quot;", ["\r"] = "&#13;", ["\n"] = "&#10;", ["\t"] = "&#9;" }
--: is(ESCAPES, Map(String, String))

-- Chooses the namespace prefixes itself.
function M.serialize(element)
	--: is(element, XmlElement)
	--: returns(String)
	local prefixes, declared_namespaces = {}, {}
	--: is(prefixes, Map(String, String)); is(declared_namespaces, List(String))
	local function get_prefix(namespace)
		--: is(namespace, String)
		--: returns(String)
		if namespace == "" then return "" end
		if namespace == XML_NAMESPACE then return "xml:" end
		local known = prefixes[namespace]
		if not known then
			declared_namespaces[#declared_namespaces + 1] = namespace
			known = "n" .. #declared_namespaces .. ":"
			prefixes[namespace] = known
		end
		return known
	end
	local parts = {}
	--: is(parts, List(String))
	-- Elements declare a changed namespace with xmlns instead of a prefix, because some servers return the content of an element without
	-- the declarations around it.
	-- enclosing_namespace: nil for the root element.
	local function write_element(current_element, enclosing_namespace)
		--: is(current_element, XmlElement)
		--: is(enclosing_namespace, Optional(String))
		--: returns()
		local is_document_element, name = enclosing_namespace == nil, current_element.name
		parts[#parts + 1] = "<" .. name
		if current_element.xml_namespace ~= (enclosing_namespace or "") then parts[#parts + 1] = ' xmlns="' .. current_element.xml_namespace:gsub('[<>&"\r\n\t]', ESCAPES) .. '"' end
		-- Filled in at the end, when all namespaces are known.
		local declarations_index = #parts + 1
		if is_document_element then parts[declarations_index] = "" end
		local keys = {}
		--: is(keys, List(String))
		for key in pairs(current_element.attributes) do keys[#keys + 1] = key end
		table.sort(keys)
		for _, key in ipairs(keys) do
			local namespace, local_name = key:match("^{(.*)}(.*)$")
			parts[#parts + 1] = " " .. (namespace and local_name and get_prefix(namespace) .. local_name or key) .. '="' .. (current_element.attributes[key] or ""):gsub('[<>&"\r\n\t]', ESCAPES) .. '"'
		end
		if #current_element.nodes == 0 then parts[#parts + 1] = "/>"
		else
			parts[#parts + 1] = ">"
			for _, node in ipairs(current_element.nodes) do
				if node.discriminator == "text" then parts[#parts + 1] = node.text:gsub("[<>&\r]", ESCAPES) else write_element(node.element, current_element.xml_namespace) end
			end
			parts[#parts + 1] = "</" .. name .. ">"
		end
		if is_document_element then
			local declarations = {}
			--: is(declarations, List(String))
			for i, namespace in ipairs(declared_namespaces) do declarations[#declarations + 1] = " xmlns:n" .. i .. '="' .. namespace:gsub('[<>&"\r\n\t]', ESCAPES) .. '"' end
			parts[declarations_index] = table.concat(declarations)
		end
	end
	write_element(element, nil)
	return '<?xml version="1.0" encoding="utf-8"?>' .. table.concat(parts)
end

-- Returns the child elements with this name and namespace. nil matches any.
function M.get_child_elements(element, name, namespace)
	--: is(element, XmlElement)
	--: is(name, Optional(String))
	--: is(namespace, Optional(String))
	--: returns(List(XmlElement))
	local children = {}
	--: is(children, List(XmlElement))
	for _, node in ipairs(element.nodes) do
		if node.discriminator == "element" then
			local child = node.element
			if (not name or child.name == name) and (not namespace or child.xml_namespace == namespace) then children[#children + 1] = child end
		else
			-- Text between elements is only formatting.
			continue
		end
	end
	return children
end

-- Returns the first child element with this name, or nil. namespace: nil matches any.
function M.find_child_element(element, name, namespace)
	--: is(element, XmlElement); is(name, String); is(namespace, Optional(String))
	--: returns(Optional(XmlElement))
	return M.get_child_elements(element, name, namespace)[1]
end

-- Returns the text of the element and all elements in it.
function M.get_text_content(element)
	--: is(element, XmlElement)
	--: returns(String)
	local parts = {}
	--: is(parts, List(String))
	for _, node in ipairs(element.nodes) do parts[#parts + 1] = node.discriminator == "text" and node.text or node.discriminator == "element" and M.get_text_content(node.element) or "" end
	return table.concat(parts)
end

function M.append_element(element, child)
	--: is(element, XmlElement)
	--: is(child, XmlElement)
	--: returns()
	local node = { discriminator = "element", element = child }
	--: is(node, XmlNode)
	element.nodes[#element.nodes + 1] = node
end
function M.append_text(element, text)
	--: is(element, XmlElement)
	--: is(text, String)
	--: returns()
	local node = { discriminator = "text", text = text }
	--: is(node, XmlNode)
	element.nodes[#element.nodes + 1] = node
end

return M
