-- XML (1.0, with Namespaces) from strangers, and to them. What a document type could add, such as entities of its own, is refused,
-- as it can grow without a limit or lead to other files.
--
--   xml.read(text) -> an Element, or nil and why not
--   xml.write(element) -> text. Namespaces get prefixes of its own
--   xml.child(element, name, space) -> its first element of that name, or nil; space: nil for any
--   xml.children(element, name, space) -> all of them; name: nil for any
--   xml.text(element) -> all text in it, at any depth
--   Element: { name, space, attributes, nodes }: name without its prefix; space: its namespace, or ""; attributes: by name, one with
--     a namespace as "{namespace}name"; nodes: a list of Nodes, { is = "text", text } and { is = "element", element }
local json = require("web.json")
local utf8 = require("unicode.utf8")

local M = {}

--: Text = { is = "text", text = String }
--: Inner = { is = "element", element = Element }
--: Node = OneOf(Text, Inner)
--: Element = { name = String, space = String, attributes = Map(String, String), nodes = List(Node) }
--: Spaces = Map(String, String)

local DEEPEST = 256
local XML_SPACE = "http://www.w3.org/XML/1998/namespace"
local ENTITIES = { lt = "<", gt = ">", amp = "&", quot = '"', apos = "'" }
--: is(ENTITIES, Map(String, String))

function M.element(name, space)
	--: is(name, String)
	--: is(space, String)
	return { name = name, space = space, attributes = {}, nodes = {} }
end
--: is_function(M.element, { String, String }, { Element })

local WINDOWS = { [0x80] = 0x20AC, [0x82] = 0x201A, [0x84] = 0x201E, [0x85] = 0x2026, [0x91] = 0x2018, [0x92] = 0x2019, [0x93] = 0x201C, [0x94] = 0x201D, [0x95] = 0x2022, [0x96] = 0x2013, [0x97] = 0x2014, [0x99] = 0x2122 }
--: is(WINDOWS, Map(Number, Number))

local function plain(text)
	--: is(text, String)
	if not text:find("&", 1, true) then return text end
	return (text:gsub("&([^;]*);?", function(name)
		--: is(name, String)
		local digits = name:match("^#x(%x+)$")
		local code = digits and tonumber(digits, 16) or tonumber(name:match("^#(%d+)$") or "")
		if code then return code > 0 and code < 0x110000 and (code < 0xD800 or code > 0xDFFF) and utf8.char(code) or error("not a character: &" .. name .. ";", 0) end
		return ENTITIES[name] or error("an unknown entity: &" .. name:sub(1, 20) .. ";", 0)
	end))
end
--: is_function(plain, { String }, { String })

local function space_of(spaces, name, is_element)
	--: is(spaces, Spaces)
	--: is(name, String)
	--: is(is_element, Boolean)
	local prefix, own = name:match("^([^:]+):([^:]+)$")
	if not prefix or not own then return name, is_element and spaces[""] or "" end
	if prefix == "xml" then return own, XML_SPACE end
	return own, spaces[prefix] or error("an unknown prefix: " .. prefix, 0)
end
--: is_function(space_of, { Spaces, String, Boolean }, { String, String })

local function read(text)
	--: is(text, String)
	text = text:gsub("^\239\187\191", ""):gsub("\r\n?", "\n")
	if not json.is_utf8(text) then
		if not text:sub(1, 200):lower():find("encoding=[\"']iso%-8859%-1") and not text:sub(1, 200):lower():find("encoding=[\"']windows%-1252") then error("not UTF-8", 0) end
		-- Each byte is the character of that number, and from 128 to 159, where that has nothing to be seen, what Windows has there.
		text = text:gsub("[\128-\255]", function(one)
			--: is(one, String)
			local code = one:byte() or 0
			return utf8.char(WINDOWS[code] or code)
		end)
	end
	local top = M.element("", "")
	local open, all_spaces, names = { top }, { {} }, {}
	--: is(open, List(Element)); is(all_spaces, List(Spaces)); is(names, List(String))
	local at = 1
	while true do
		local parent, spaces = open[#open] or top, all_spaces[#all_spaces] or {}
		local start = text:find("<", at, true)
		local between = text:sub(at, (start or #text + 1) - 1)
		if #open > 1 then
			if between ~= "" then M.say(parent, plain(between)) end
		elseif between:find("%S") then error("text outside of the element", 0) end
		if not start then break end
		local follows = text:sub(start + 1, start + 1)
		if follows == "?" then
			local _, stop = text:find("?>", start, true)
			at = (stop or error("no end of <?", 0)) + 1
		elseif follows == "!" then
			if text:sub(start, start + 3) == "<!--" then
				local _, stop = text:find("-->", start + 4, true)
				at = (stop or error("a comment without an end", 0)) + 1
			elseif text:sub(start, start + 8) == "<![CDATA[" then
				local stop, after = text:find("]]>", start + 9, true)
				if not stop or not after then error("CDATA without an end", 0) end
				M.say(parent, text:sub(start + 9, stop - 1))
				at = after + 1
			elseif text:find("^<!DOCTYPE", start) then
				local stop = text:find("[%[>]", start)
				if not stop or text:sub(stop, stop) == "[" then error("a document type with declarations", 0) end
				at = stop + 1
			else error("not XML: " .. text:sub(start, start + 20), 0) end
		elseif follows == "/" then
			local name, after = text:match("^</([^%s>]+)%s*>()", start)
			if not name or not after or name ~= names[#names] then error("an end without its beginning: " .. text:sub(start, start + 30), 0) end
			table.remove(open)
			table.remove(all_spaces)
			table.remove(names)
			at = after
		else
			local name, after = text:match("^<([^%s/><&]+)()", start)
			if not name or not after then error("not an element: " .. text:sub(start, start + 20), 0) end
			if #open > DEEPEST then error("too deep", 0) end
			if #open == 1 and #top.nodes > 0 then error("more than one element", 0) end
			local given, order, own_spaces = {}, {}, spaces
			--: is(given, Map(String, String)); is(order, List(String))
			while true do
				local key, quote, from = text:match("^%s+([^%s=/><]+)%s*=%s*([\"'])()", after)
				if not key or not quote or not from then break end
				local stop = text:find(quote, from, true) or error("an attribute without an end", 0)
				if given[key] then error("an attribute twice: " .. key, 0) end
				local value = plain((text:sub(from, stop - 1):gsub("[\t\n]", " ")))
				given[key] = value
				local prefix = key == "xmlns" and "" or key:match("^xmlns:(.+)$")
				if prefix then
					if own_spaces == spaces then
						own_spaces = {}
						for known, space in pairs(spaces) do own_spaces[known] = space end
					end
					own_spaces[prefix] = value
				else order[#order + 1] = key end
				after = stop + 1
			end
			local closing, next_at = text:match("^%s*(/?)>()", after)
			if not closing or not next_at then error("an element without an end: " .. name, 0) end
			local own_name, space = space_of(own_spaces, name, true)
			local element = M.element(own_name, space)
			for _, key in ipairs(order) do
				local short, inner = space_of(own_spaces, key, false)
				element.attributes[inner == "" and short or "{" .. inner .. "}" .. short] = given[key]
			end
			M.add(parent, element)
			if closing == "" then
				open[#open + 1], all_spaces[#all_spaces + 1], names[#names + 1] = element, own_spaces, name
			end
			at = next_at
		end
	end
	if #open > 1 then error("no end of " .. (names[#names] or ""), 0) end
	local node = top.nodes[1]
	if not node or node.is ~= "element" then error("no element", 0) end
	return node.element
end
--: is_function(read, { String }, { Element })

function M.read(text)
	--: is(text, String)
	return attempt(function() return read(text) end)
end
--: is_function(M.read, { String }, { Optional(Element), Optional(String) })

local ESCAPES = { ["<"] = "&lt;", [">"] = "&gt;", ["&"] = "&amp;", ['"'] = "&quot;", ["\r"] = "&#13;", ["\n"] = "&#10;", ["\t"] = "&#9;" }
--: is(ESCAPES, Map(String, String))

function M.write(element)
	--: is(element, Element)
	local prefixes, spaces = {}, {}
	--: is(prefixes, Map(String, String)); is(spaces, List(String))
	local function prefix(space)
		--: is(space, String)
		if space == "" then return "" end
		if space == XML_SPACE then return "xml:" end
		local known = prefixes[space]
		if not known then
			spaces[#spaces + 1] = space
			known = "n" .. #spaces .. ":"
			prefixes[space] = known
		end
		return known
	end
	--: is_function(prefix, { String }, { String })
	local parts = {}
	--: is(parts, List(String))
	-- Elements have no prefixes, but say where the namespace changes: some servers give back what was in an element without what was around it.
	-- outer: the namespace around it, or nil at the top.
	local function one(own, outer)
		--: is(own, Element)
		--: is(outer, Optional(String))
		local is_top, name = outer == nil, own.name
		parts[#parts + 1] = "<" .. name
		if own.space ~= (outer or "") then parts[#parts + 1] = ' xmlns="' .. own.space:gsub('[<>&"\r\n\t]', ESCAPES) .. '"' end
		-- Filled in once all namespaces are known.
		local place = #parts + 1
		if is_top then parts[place] = "" end
		local keys = {}
		--: is(keys, List(String))
		for key in pairs(own.attributes) do keys[#keys + 1] = key end
		table.sort(keys)
		for _, key in ipairs(keys) do
			local space, short = key:match("^{(.*)}(.*)$")
			parts[#parts + 1] = " " .. (space and short and prefix(space) .. short or key) .. '="' .. (own.attributes[key] or ""):gsub('[<>&"\r\n\t]', ESCAPES) .. '"'
		end
		if #own.nodes == 0 then parts[#parts + 1] = "/>"
		else
			parts[#parts + 1] = ">"
			for _, node in ipairs(own.nodes) do
				if node.is == "text" then parts[#parts + 1] = node.text:gsub("[<>&\r]", ESCAPES) else one(node.element, own.space) end
			end
			parts[#parts + 1] = "</" .. name .. ">"
		end
		if is_top then
			local said = {}
			--: is(said, List(String))
			for i, space in ipairs(spaces) do said[#said + 1] = " xmlns:n" .. i .. '="' .. space:gsub('[<>&"\r\n\t]', ESCAPES) .. '"' end
			parts[place] = table.concat(said)
		end
	end
	--: is_function(one, { Element, Optional(String) }, {})
	one(element, nil)
	return '<?xml version="1.0" encoding="utf-8"?>' .. table.concat(parts)
end
--: is_function(M.write, { Element }, { String })

function M.children(element, name, space)
	--: is(element, Element)
	--: is(name, Optional(String))
	--: is(space, Optional(String))
	local found = {}
	--: is(found, List(Element))
	for _, node in ipairs(element.nodes) do
		if node.is == "element" then
			local own = node.element
			if (not name or own.name == name) and (not space or own.space == space) then found[#found + 1] = own end
		else
			-- Text between elements is only for the eye.
			continue
		end
	end
	return found
end
--: is_function(M.children, { Element, Optional(String), Optional(String) }, { List(Element) })

function M.child(element, name, space) return M.children(element, name, space)[1] end
--: is_function(M.child, { Element, String, Optional(String) }, { Optional(Element) })

function M.text(element)
	--: is(element, Element)
	local parts = {}
	--: is(parts, List(String))
	for _, node in ipairs(element.nodes) do parts[#parts + 1] = node.is == "text" and node.text or node.is == "element" and M.text(node.element) or "" end
	return table.concat(parts)
end
--: is_function(M.text, { Element }, { String })

function M.add(element, inner)
	--: is(element, Element)
	--: is(inner, Element)
	local node = { is = "element", element = inner }
	--: is(node, Node)
	element.nodes[#element.nodes + 1] = node
end
function M.say(element, text)
	--: is(element, Element)
	--: is(text, String)
	local node = { is = "text", text = text }
	--: is(node, Node)
	element.nodes[#element.nodes + 1] = node
end

return M
