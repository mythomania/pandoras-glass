-- XMP (ISO 16684-1): RDF in XML.
--
--   read(packet) -> Xmp. Raises an error if it isn't valid XML
--   find(xmp, "dc:title") -> the text of a property by its usual prefix, or nil. Items of a list are joined by commas
--   entries(xmp) -> all properties (metadata.entries)
--   after_change(packet, w, h) -> the packet for an image that was cropped to w x h, with its orientation applied: without what isn't true any more
local bytes = require("picture.metadata.bytes")
local entries = require("picture.metadata.entries")
local exif_tags = require("picture.metadata.exif_tags")
local words = require("picture.metadata.words")
local xml = require("net.xml")

local M = {}

local RDF = "http://www.w3.org/1999/02/22-rdf-syntax-ns#"
local PREFIXES = { ["http://purl.org/dc/elements/1.1/"] = "dc", ["http://ns.adobe.com/xap/1.0/"] = "xmp", ["http://ns.adobe.com/xap/1.0/rights/"] = "xmpRights", ["http://ns.adobe.com/xap/1.0/mm/"] = "xmpMM", ["http://ns.adobe.com/photoshop/1.0/"] = "photoshop",
	["http://ns.adobe.com/exif/1.0/"] = "exif", ["http://ns.adobe.com/exif/1.0/aux/"] = "aux", ["http://cipa.jp/exif/1.0/"] = "exifEX", ["http://ns.adobe.com/tiff/1.0/"] = "tiff", ["http://ns.adobe.com/camera-raw-settings/1.0/"] = "crs", ["http://ns.adobe.com/lightroom/1.0/"] = "lr",
	["http://iptc.org/std/Iptc4xmpCore/1.0/xmlns/"] = "Iptc4xmpCore", ["http://iptc.org/std/Iptc4xmpExt/2008-02-29/"] = "Iptc4xmpExt" } --: is(PREFIXES, Map(String, String))
-- Properties whose content is a whole image or something else that nobody reads.
local LONG, DEEPEST = 100000, 12

--: Property = { prefix = String, name = String, entry = entries.Entry, text = String }
--: Xmp = { properties = List(Property) }

local function value_of(element, name, depth)
	--: is(element, xml.Element); is(name, String); is(depth, Number)
	if depth > DEEPEST then return entries.text(name, "…"), "" end
	for _, kind in ipairs({ "Alt", "Bag", "Seq" }) do
		local list = xml.child(element, kind, RDF)
		if list then
			local texts, sources, is_flat = {}, {}, true --: is(texts, List(String)); is(sources, List(entries.Entry))
			for i, item in ipairs(xml.children(list, "li", RDF)) do
				local one, text = value_of(item, tostring(i), depth + 1)
				if one.entries then is_flat = false end
				sources[i], texts[i] = one, text
			end
			local text = table.concat(texts, kind == "Alt" and "\n" or ", ")
			return is_flat and entries.text(name, text) or entries.group(name, sources), text
		end
	end
	-- A structure: its fields are elements or attributes, in it or in an rdf:Description.
	local inside, fields = xml.child(element, "Description", RDF) or element, {} --: is(fields, List(entries.Entry))
	local names = {} --: is(names, List(String))
	for full in pairs(inside.attributes) do names[#names + 1] = full end
	table.sort(names)
	for _, full in ipairs(names) do
		local space, own = full:match("^{(.*)}(.*)$")
		if space and own and space ~= RDF and not space:find("XML/1998", 1, true) then entries.add(fields, words.split(own), inside.attributes[full]) end
	end
	for _, one in ipairs(xml.children(inside, nil, nil)) do fields[#fields + 1] = (value_of(one, words.split(one.name), depth + 1)) end
	if #fields > 0 then return entries.group(name, fields), "" end
	local text = element.attributes["{" .. RDF .. "}resource"] or xml.text(element):gsub("^%s+", ""):gsub("%s+$", "")
	if #text > LONG then return entries.text(name, #text .. " characters"), "" end
	return entries.text(name, (text:find("^%d%d%d%d%-%d%d%-%d%d") and exif_tags.date(text) or text)), text
end
--: is_function(value_of, { xml.Element, String, Number }, { entries.Entry, String })

function M.read(packet)
	--: is(packet, String)
	if packet:sub(1, 2) == "\254\255" or packet:sub(1, 2) == "\255\254" then packet = bytes.utf16(packet, false) end
	-- The packet can be padded, also with zero bytes.
	packet = packet:gsub("%z+$", "")
	local root, why = xml.read(packet)
	if not root then error("it isn't valid XML (" .. (why or "") .. ")", 0) end
	local rdf = root.name == "RDF" and root or xml.child(root, "RDF", RDF)
	local xmp = { properties = {} } --: is(xmp, Xmp)
	for _, about in ipairs(rdf and xml.children(rdf, "Description", RDF) or {}) do
		local names = {} --: is(names, List(String))
		for full in pairs(about.attributes) do names[#names + 1] = full end
		table.sort(names)
		for _, full in ipairs(names) do
			local space, name = full:match("^{(.*)}(.*)$")
			local text = about.attributes[full] or ""
			if space and name and space ~= RDF and not space:find("XML/1998", 1, true) then
				xmp.properties[#xmp.properties + 1] = { prefix = PREFIXES[space] or "", name = name, text = text, entry = entries.text(words.split(name), #text > LONG and #text .. " characters" or text:find("^%d%d%d%d%-%d%d%-%d%d") and exif_tags.date(text) or text) }
			end
		end
		for _, one in ipairs(xml.children(about, nil, nil)) do
			local entry, text = value_of(one, words.split(one.name), 1)
			xmp.properties[#xmp.properties + 1] = { prefix = PREFIXES[one.space] or "", name = one.name, text = text, entry = entry }
		end
	end
	return xmp
end
--: is_function(M.read, { String }, { Xmp })

function M.find(xmp, wanted)
	--: is(xmp, Xmp); is(wanted, String)
	for _, one in ipairs(xmp.properties) do if one.prefix .. ":" .. one.name == wanted and one.text ~= "" then return one.text end end
	return nil
end
--: is_function(M.find, { Xmp, String }, { Optional(String) })

function M.entries(xmp)
	--: is(xmp, Xmp)
	local out = {} --: is(out, List(entries.Entry))
	for i, one in ipairs(xmp.properties) do out[i] = one.entry end
	return out
end
--: is_function(M.entries, { Xmp }, { List(entries.Entry) })

function M.after_change(packet, w, h)
	--: is(packet, String); is(w, Number); is(h, Number)
	-- Prefixes could be other ones, but all programs use those that the standard recommends.
	local function set(name, value)
		--: is(name, String); is(value, String)
		packet = packet:gsub("(" .. name .. "%s*=%s*[\"'])[^\"']*", "%1" .. value):gsub("(<" .. name .. "%s*>)[^<]*", "%1" .. value)
	end
	set("tiff:Orientation", "1")
	set("tiff:ImageWidth", tostring(w)) set("tiff:ImageLength", tostring(h))
	set("exif:PixelXDimension", tostring(w)) set("exif:PixelYDimension", tostring(h))
	for _, name in ipairs({ "xmp:Thumbnails", "mwg%-rs:Regions", "MP:RegionInfo", "exif:SubjectArea", "exif:SubjectLocation", "photoshop:DocumentAncestors" }) do packet = packet:gsub("<" .. name .. "[%s>].-</" .. name .. "%s*>", "") end
	return (packet:gsub("%s+xmpNote:HasExtendedXMP%s*=%s*[\"'][^\"']*[\"']", ""))
end
--: is_function(M.after_change, { String, Number, Number }, { String })

return M
