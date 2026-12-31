-- The elements of an SVG file as a tree (pages.dom_tree), as pages.selectors takes them. Names are without a prefix, of attributes, too: "xlink:href" is "href".
--
--   markup.read(text) -> the <svg>, or nil; why it can't be read, or nil; and whether it's incomplete
--
-- A file that is broken after some point is what it was up to there, as browsers show it.
local tree = require("pages.dom_tree")
local tags = require("documents.source_mapped_xml")
local encodings = require("unicode.encodings")

local M = {}

--: local Element = tree.Element

-- What a file that means harm could make endless. Entities can be made of entities, each of which is ten times the one before.
local MOST_ELEMENTS, DEEPEST, MOST_ENTITIES_BYTES = 300000, 250, 2 ^ 20

-- The entities that the document type declares, by their names.
local function entities_of(declared)
	--: is(declared, String)
	--: returns(Map(String, String))
	local entities, bytes = {}, 0 --: is(entities, Map(String, String))
	for name, quote, rest in declared:gmatch("<!ENTITY%s+([%w_:.-]+)%s+([\"'])()") do
		local from = tonumber(rest) or 1
		local ends = declared:find(quote, from, true)
		if ends and not entities[name] then
			-- What it's made of was declared before it.
			local said = declared:sub(from, ends - 1):gsub("&([%w_:.-]+);", function(other) return entities[other] end)
			bytes = bytes + #said
			if bytes > MOST_ENTITIES_BYTES then error("it has too many entities", 0) end
			entities[name] = said
		end
	end
	return entities
end

-- Everything but UTF-8 says what it is at its beginning.
local function in_utf8(text)
	--: is(text, String)
	--: returns(String)
	if text:sub(1, 3) == "\239\187\191" then return text:sub(4) end
	if text:sub(1, 2) == "\255\254" then return (encodings.decode_reversibly(text:sub(3), "utf-16le")) end
	if text:sub(1, 2) == "\254\255" then return (encodings.decode_reversibly(text:sub(3), "utf-16be")) end
	local named = text:match("^<%?xml[^>]-encoding%s*=%s*[\"']([%w_.:-]+)[\"']")
	local small = named and named:lower()
	if small == "iso-8859-1" or small == "windows-1252" then return (encodings.decode_reversibly(text, "windows-1252")) end
	return text
end

function M.read(given)
	--: is(given, String)
	--: returns(Optional(Element), Optional(String), Boolean)
	local text = in_utf8(given)
	local entities, used = {}, 0 --: is(entities, Map(String, String))
	local function said(value)
		--: is(value, String)
		--: returns(String)
		if not value:find("&", 1, true) then return value end
		if next(entities) then
			value = value:gsub("&([%a_:][%w_:.-]*);", function(name)
				local own = entities[name]
				used = used + (own and #own or 0)
				if used > 16 * MOST_ENTITIES_BYTES then error("it has too many entities", 0) end
				return own
			end)
		end
		return tags.decode_entities(value, false)
	end
	local top = tree.create_element("", {}, 0, "svg")
	local open, at, count = { top }, 1, 0 --: is(open, List(Element))
	local function say(value)
		--: is(value, String)
		--: returns()
		if value ~= "" and #open > 1 then tree.append_child(open[#open] or top, tree.create_text(value)) end
	end
	while true do
		local start = text:find("<", at, true)
		if not start then break end
		if start > at then say(said(text:sub(at, start - 1))) end
		local sign = text:sub(start + 1, start + 1)
		if text:sub(start, start + 3) == "<!--" then
			local _, ends = text:find("-->", start + 4, true)
			if not ends then break end
			at = ends + 1
		elseif text:sub(start, start + 8) == "<![CDATA[" then
			local ends = text:find("]]>", start + 9, true)
			if not ends then break end
			say(text:sub(start + 9, ends - 1))
			at = ends + 3
		elseif sign == "?" then
			local _, ends = text:find("?>", start, true)
			if not ends then break end
			at = ends + 1
		elseif sign == "!" then
			local bracket = text:match("^<!DOCTYPE[^>%[]*%[()", start)
			local ends = text:find(">", start, true)
			if bracket then
				local from = tonumber(bracket) or start
				local stop, after = text:match("()%]%s*>()", from)
				if not stop or not after then break end
				entities, ends = entities_of(text:sub(from, (tonumber(stop) or from) - 1)), (tonumber(after) or 1) - 1
			end
			if not ends then break end
			at = ends + 1
		elseif sign == "/" then
			local ends = text:find(">", start, true)
			if not ends then break end
			if #open > 1 then open[#open] = nil end
			at = ends + 1
		else
			local name, after = text:match("^([%a_:][^%s/>]*)()", start + 1)
			local place = tonumber(after)
			if not name or not place then break end
			local attributes, is_whole = {}, false --: is(attributes, Map(String, String))
			while true do
				place = tonumber((text:match("^%s*()", place))) or place
				local key, quote, from = text:match("^([^%s=/>]+)%s*=%s*([\"'])()", place)
				local begins = tonumber(from)
				if not key or not quote or not begins then break end
				local ends = text:find(quote, begins, true)
				if not ends then break end
				local prefix, own = key:match("^([^:]*):(.+)$")
				-- "xml:space" and "xmlns:a" aren't what "space" and "a" would be.
				if prefix == "xlink" and own and attributes[own] == nil then attributes[own] = said(text:sub(begins, ends - 1))
				elseif not prefix or prefix == "xml" then attributes[key] = said(text:sub(begins, ends - 1)) end
				place = ends + 1
			end
			local closes = text:sub(place, place)
			local is_single = closes == "/"
			if is_single then closes, place = text:sub(place + 1, place + 1), place + 1 end
			is_whole = closes == ">"
			if not is_whole then break end
			count = count + 1
			if count > MOST_ELEMENTS then error("it has more than " .. MOST_ELEMENTS .. " elements", 0) end
			local prefix, own = name:match("^([^:]*):(.+)$")
			-- Of other languages than SVG, such as Inkscape's. The words in them aren't shown either.
			local is_other = prefix ~= nil and prefix ~= "svg" and prefix ~= "xhtml" and prefix ~= "html" and prefix ~= "h"
			local new = tree.create_element(is_other and name or own or name, attributes, start - 1, "svg")
			tree.append_child(open[#open] or top, new)
			if not is_single then
				open[#open + 1] = new
				if #open > DEEPEST then error("its elements are too deep in one another", 0) end
			end
			at = place + 1
		end
	end
	local is_incomplete = #open > 1 or text:find("<", at, true) ~= nil
	for _, node in ipairs(top.child_nodes) do if node.discriminator == "element" and node.name == "svg" then return node, nil, is_incomplete end end
	return nil, "there is no <svg> in it", is_incomplete
end

return M
