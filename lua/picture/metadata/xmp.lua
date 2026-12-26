-- XMP (ISO 16684-1): RDF in XML.
--
--   read(packet) -> Xmp. Raises an error if it isn't valid XML
--   find(xmp, "dc:title") -> the text of a property by its usual prefix, or nil. Items of a list are joined by commas
--   entries(xmp) -> all properties (metadata.entries)
--   cropped(packet, w, h, leave) -> the packet for an image that was cropped to w x h, whose orientation is already applied, or nil if it would be empty. Outdated properties are removed, and those that may contain a picture or are large and unknown; leave(what) is called for the latter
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

local function open(packet)
	--: is(packet, String)
	if packet:sub(1, 2) == "\254\255" or packet:sub(1, 2) == "\255\254" then packet = bytes.utf16(packet, false) end
	-- The packet can be padded, also with zero bytes.
	packet = packet:gsub("%z+$", "")
	local root, why = xml.read(packet)
	if not root then error("it isn't valid XML (" .. (why or "") .. ")", 0) end
	return root
end
--: is_function(open, { String }, { xml.Element })

function M.read(packet)
	--: is(packet, String)
	local root = open(packet)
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

-- Namespaces and properties that contain images, describe images appended to the file, or are outdated after cropping. Values: what to tell the user, "" for nothing.
local PICTURES = { ["http://ns.adobe.com/xap/1.0/g/img/"] = "thumbnail", ["http://ns.google.com/photos/1.0/image/"] = "other images", ["http://ns.google.com/photos/1.0/depthmap/"] = "depth map", ["http://ns.google.com/photos/dd/1.0/device/"] = "depth map", ["http://ns.google.com/photos/1.0/camera/"] = "motion photo",
	["http://ns.google.com/photos/1.0/container/"] = "other images", ["http://ns.google.com/photos/1.0/container/item/"] = "other images", ["http://ns.adobe.com/hdr-gain-map/1.0/"] = "gain map", ["http://ns.apple.com/HDRGainMap/1.0/"] = "gain map", ["http://ns.apple.com/depthData/1.0/"] = "depth map", ["http://ns.apple.com/pixeldatainfo/1.0/"] = "depth map",
	["http://ns.adobe.com/xmp/note/"] = "" } --: is(PICTURES, Map(String, String))
local STALE = { Thumbnails = "thumbnail", Regions = "", RegionInfo = "", SubjectArea = "", SubjectLocation = "", DocumentAncestors = "" } --: is(STALE, Map(String, String))
local DIMENSIONS = { ImageWidth = "w", PixelXDimension = "w", ExifImageWidth = "w", ImageLength = "h", PixelYDimension = "h", ExifImageHeight = "h" } --: is(DIMENSIONS, Map(String, String))
-- Bytes. Larger properties in unknown namespaces are left out.
local LARGE = 1000

function M.cropped(packet, w, h, leave)
	--: is(packet, String); is(w, Number); is(h, Number); is(leave, Function({ String }, {}))
	local root = open(packet)
	-- What to tell the user if the property has to be removed ("" for nothing), or nil if it can stay.
	local function trouble_with(name, space, text)
		--: is(name, String); is(space, String); is(text, String)
		local why = PICTURES[space] or STALE[name]
		if why then return why end
		if #text > LARGE and (not PREFIXES[space] or bytes.has_data(text)) then return "unknown data" end
		return nil
	end
	--: is_function(trouble_with, { String, String, String }, { Optional(String) })
	local function trouble_in(element)
		--: is(element, xml.Element)
		local first = PICTURES[element.space] or STALE[element.name] --: is(first, Optional(String))
		for full, text in pairs(element.attributes) do
			local space, name = full:match("^{(.*)}(.*)$")
			first = first or trouble_with(name or full, space or element.space, text)
		end
		local own = {} --: is(own, List(String))
		for _, node in ipairs(element.nodes) do if node.is == "text" then own[#own + 1] = node.text else first = first or trouble_in(node.element) end end
		local text = table.concat(own)
		-- List items are in the RDF namespace, whatever property they belong to.
		return first or (element.space == RDF and bytes.has_data(text) and "unknown data" or element.space ~= RDF and trouble_with(element.name, element.space, text)) or nil
	end
	--: is_function(trouble_in, { xml.Element }, { Optional(String) })
	local function value_of_name(name, was)
		--: is(name, String); is(was, String)
		return name == "Orientation" and "1" or DIMENSIONS[name] == "w" and tostring(w) or DIMENSIONS[name] == "h" and tostring(h) or was
	end
	--: is_function(value_of_name, { String, String }, { String })
	local rdf = root.name == "RDF" and root or xml.child(root, "RDF", RDF)
	local new = xml.element("RDF", RDF)
	local is_empty = true
	for _, about in ipairs(rdf and xml.children(rdf, "Description", RDF) or {}) do
		local own = xml.element("Description", RDF)
		for full, text in pairs(about.attributes) do
			local space, name = full:match("^{(.*)}(.*)$")
			local why = space and name and trouble_with(name, space, text)
			if why then
				if why ~= "" then leave(why) end
			else
				own.attributes[full] = value_of_name(name or full, text)
				is_empty = is_empty and space == RDF
			end
		end
		for _, one in ipairs(xml.children(about, nil, nil)) do
			local why = trouble_in(one)
			if why then
				if why ~= "" then leave(why) end
			else
				local text = xml.text(one)
				local changed = value_of_name(one.name, text)
				if changed ~= text then
					local other = xml.element(one.name, one.space)
					xml.say(other, changed)
					one = other
				end
				xml.add(own, one)
				is_empty = false
			end
		end
		xml.add(new, own)
	end
	if is_empty then return nil end
	local meta = xml.element("xmpmeta", "adobe:ns:meta/")
	xml.add(meta, new)
	return '<?xpacket begin="\239\187\191" id="W5M0MpCehiHzreSzNTczkc9d"?>' .. xml.write(meta):gsub("^<%?xml.-%?>", "") .. '<?xpacket end="w"?>'
end
--: is_function(M.cropped, { String, Number, Number, Function({ String }, {}) }, { Optional(String) })

return M
