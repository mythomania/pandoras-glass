-- Reads and changes XMP (ISO 16684-1), which is RDF in XML.
local byte_functions = require("image.metadata.bytes")
local metadata_entries = require("image.metadata.entries")
local exif_tags = require("image.metadata.exif_tags")
local tag_labels = require("image.metadata.tag_labels")
local xml = require("net.xml")

local M = {}

local RDF = "http://www.w3.org/1999/02/22-rdf-syntax-ns#"
local PREFIXES = { ["http://purl.org/dc/elements/1.1/"] = "dc", ["http://ns.adobe.com/xap/1.0/"] = "xmp", ["http://ns.adobe.com/xap/1.0/rights/"] = "xmpRights", ["http://ns.adobe.com/xap/1.0/mm/"] = "xmpMM", ["http://ns.adobe.com/photoshop/1.0/"] = "photoshop",
	["http://ns.adobe.com/exif/1.0/"] = "exif", ["http://ns.adobe.com/exif/1.0/aux/"] = "aux", ["http://cipa.jp/exif/1.0/"] = "exifEX", ["http://ns.adobe.com/tiff/1.0/"] = "tiff", ["http://ns.adobe.com/camera-raw-settings/1.0/"] = "crs", ["http://ns.adobe.com/lightroom/1.0/"] = "lr",
	["http://iptc.org/std/Iptc4xmpCore/1.0/xmlns/"] = "Iptc4xmpCore", ["http://iptc.org/std/Iptc4xmpExt/2008-02-29/"] = "Iptc4xmpExt" } --: is(PREFIXES, Map(String, String))
-- Properties whose content is a whole image, or something else that isn't readable.
local MAX_SHOWN_LENGTH, MAX_DEPTH = 100000, 12

--: XmpProperty = { namespace_prefix = String, name = String, shown_entry = metadata_entries.MetadataEntry, text = String }
--: XmpMetadata = { xmp_properties = List(XmpProperty) }

local function read_value(element, name, depth)
	--: is(element, xml.XmlElement); is(name, String); is(depth, Number)
	--: returns(metadata_entries.MetadataEntry, String)
	if depth > MAX_DEPTH then return metadata_entries.create_text_entry(name, "…"), "" end
	for _, list_type in ipairs({ "Alt", "Bag", "Seq" }) do
		local list = xml.find_child_element(element, list_type, RDF)
		if list then
			local texts, item_entries, has_only_texts = {}, {}, true --: is(texts, List(String)); is(item_entries, List(metadata_entries.MetadataEntry))
			for i, item in ipairs(xml.get_child_elements(list, "li", RDF)) do
				local entry, text = read_value(item, tostring(i), depth + 1)
				if entry.child_entries then has_only_texts = false end
				item_entries[i], texts[i] = entry, text
			end
			local text = table.concat(texts, list_type == "Alt" and "\n" or ", ")
			return has_only_texts and metadata_entries.create_text_entry(name, text) or metadata_entries.create_group_entry(name, item_entries), text
		end
	end
	-- A structure. Its fields are elements or attributes, either directly in it or in an rdf:Description.
	local structure, fields = xml.find_child_element(element, "Description", RDF) or element, {} --: is(fields, List(metadata_entries.MetadataEntry))
	local names = {} --: is(names, List(String))
	for qualified_name in pairs(structure.attributes) do names[#names + 1] = qualified_name end
	table.sort(names)
	for _, qualified_name in ipairs(names) do
		local namespace, local_name = qualified_name:match("^{(.*)}(.*)$")
		if namespace and local_name and namespace ~= RDF and not namespace:find("XML/1998", 1, true) then metadata_entries.add_text(fields, tag_labels.label_from_tag_name(local_name), structure.attributes[qualified_name]) end
	end
	for _, field in ipairs(xml.get_child_elements(structure, nil, nil)) do fields[#fields + 1] = (read_value(field, tag_labels.label_from_tag_name(field.name), depth + 1)) end
	if #fields > 0 then return metadata_entries.create_group_entry(name, fields), "" end
	local text = element.attributes["{" .. RDF .. "}resource"] or xml.get_text_content(element):gsub("^%s+", ""):gsub("%s+$", "")
	if #text > MAX_SHOWN_LENGTH then return metadata_entries.create_text_entry(name, #text .. " characters"), "" end
	return metadata_entries.create_text_entry(name, (text:find("^%d%d%d%d%-%d%d%-%d%d") and exif_tags.format_exif_date(text) or text)), text
end

local function parse_packet(packet)
	--: is(packet, String)
	--: returns(xml.XmlElement)
	if packet:sub(1, 2) == "\254\255" or packet:sub(1, 2) == "\255\254" then packet = byte_functions.utf8_from_utf16(packet, false) end
	-- The packet can be padded, even with zero bytes.
	packet = packet:gsub("%z+$", "")
	local root, error_message = xml.parse(packet)
	if not root then error("it isn't valid XML (" .. (error_message or "") .. ")", 0) end
	return root
end

-- parse_xmp(packet): Parses an XMP packet. Raises an error if it isn't valid XML.
function M.parse_xmp(packet)
	--: is(packet, String)
	--: returns(XmpMetadata)
	local root = parse_packet(packet)
	local rdf = root.name == "RDF" and root or xml.find_child_element(root, "RDF", RDF)
	local xmp = { xmp_properties = {} } --: is(xmp, XmpMetadata)
	for _, description in ipairs(rdf and xml.get_child_elements(rdf, "Description", RDF) or {}) do
		local names = {} --: is(names, List(String))
		for qualified_name in pairs(description.attributes) do names[#names + 1] = qualified_name end
		table.sort(names)
		for _, qualified_name in ipairs(names) do
			local namespace, name = qualified_name:match("^{(.*)}(.*)$")
			local text = description.attributes[qualified_name] or ""
			if namespace and name and namespace ~= RDF and not namespace:find("XML/1998", 1, true) then
				xmp.xmp_properties[#xmp.xmp_properties + 1] = { namespace_prefix = PREFIXES[namespace] or "", name = name, text = text, shown_entry = metadata_entries.create_text_entry(tag_labels.label_from_tag_name(name), #text > MAX_SHOWN_LENGTH and #text .. " characters" or text:find("^%d%d%d%d%-%d%d%-%d%d") and exif_tags.format_exif_date(text) or text) }
			end
		end
		for _, element in ipairs(xml.get_child_elements(description, nil, nil)) do
			local entry, text = read_value(element, tag_labels.label_from_tag_name(element.name), 1)
			xmp.xmp_properties[#xmp.xmp_properties + 1] = { namespace_prefix = PREFIXES[element.xml_namespace] or "", name = element.name, text = text, shown_entry = entry }
		end
	end
	return xmp
end

-- find_property_text(xmp, prefixed_name): Returns the text of a property such as "dc:title", or nil. Joins the items of a list with commas.
function M.find_property_text(xmp, prefixed_name)
	--: is(xmp, XmpMetadata); is(prefixed_name, String)
	--: returns(Optional(String))
	for _, property in ipairs(xmp.xmp_properties) do if property.namespace_prefix .. ":" .. property.name == prefixed_name and property.text ~= "" then return property.text end end
	return nil
end

-- list_entries(xmp): Returns all properties.
function M.list_entries(xmp)
	--: is(xmp, XmpMetadata)
	--: returns(List(metadata_entries.MetadataEntry))
	local entries = {} --: is(entries, List(metadata_entries.MetadataEntry))
	for i, property in ipairs(xmp.xmp_properties) do entries[i] = property.shown_entry end
	return entries
end

-- Namespaces and properties that contain images, describe images appended to the file, or are outdated after cropping. The values are what
-- the user is told about their removal, or "" for nothing.
local PICTURE_NAMESPACES = { ["http://ns.adobe.com/xap/1.0/g/img/"] = "thumbnail", ["http://ns.google.com/photos/1.0/image/"] = "other images", ["http://ns.google.com/photos/1.0/depthmap/"] = "depth map", ["http://ns.google.com/photos/dd/1.0/device/"] = "depth map", ["http://ns.google.com/photos/1.0/camera/"] = "motion photo",
	["http://ns.google.com/photos/1.0/container/"] = "other images", ["http://ns.google.com/photos/1.0/container/item/"] = "other images", ["http://ns.adobe.com/hdr-gain-map/1.0/"] = "gain map", ["http://ns.apple.com/HDRGainMap/1.0/"] = "gain map", ["http://ns.apple.com/depthData/1.0/"] = "depth map", ["http://ns.apple.com/pixeldatainfo/1.0/"] = "depth map",
	["http://ns.adobe.com/xmp/note/"] = "" } --: is(PICTURE_NAMESPACES, Map(String, String))
local STALE_PROPERTIES = { Thumbnails = "thumbnail", Regions = "", RegionInfo = "", SubjectArea = "", SubjectLocation = "", DocumentAncestors = "" } --: is(STALE_PROPERTIES, Map(String, String))
local DIMENSION_PROPERTIES = { ImageWidth = "w", PixelXDimension = "w", ExifImageWidth = "w", ImageLength = "h", PixelYDimension = "h", ExifImageHeight = "h" } --: is(DIMENSION_PROPERTIES, Map(String, String))
-- Larger properties in unknown namespaces are removed.
local MAX_UNCHECKED_BYTES = 1000

-- crop_xmp(packet, w, h, report_removed): Returns the packet for an image that was cropped to w x h and whose orientation is already
-- applied, or nil if it would be empty. Removes outdated properties, and those that may contain an image or are large and unknown. Calls
-- report_removed for the latter.
function M.crop_xmp(packet, w, h, report_removed)
	--: is(packet, String); is(w, Number); is(h, Number); is(report_removed, Function({ String }, {}))
	--: returns(Optional(String))
	local root = parse_packet(packet)
	-- Returns what the user is told if the property has to be removed ("" for nothing), or nil if it can stay.
	local function get_removal_reason(name, namespace, text)
		--: is(name, String); is(namespace, String); is(text, String)
		--: returns(Optional(String))
		local removal_reason = PICTURE_NAMESPACES[namespace] or STALE_PROPERTIES[name]
		if removal_reason then return removal_reason end
		if #text > MAX_UNCHECKED_BYTES and (not PREFIXES[namespace] or byte_functions.has_encoded_data(text)) then return "unknown data" end
		return nil
	end
	local function get_element_removal_reason(element)
		--: is(element, xml.XmlElement)
		--: returns(Optional(String))
		local first_reason = PICTURE_NAMESPACES[element.xml_namespace] or STALE_PROPERTIES[element.name] --: is(first_reason, Optional(String))
		for qualified_name, text in pairs(element.attributes) do
			local namespace, name = qualified_name:match("^{(.*)}(.*)$")
			first_reason = first_reason or get_removal_reason(name or qualified_name, namespace or element.xml_namespace, text)
		end
		local texts = {} --: is(texts, List(String))
		for _, node in ipairs(element.nodes) do if node.discriminator == "text" then texts[#texts + 1] = node.text else first_reason = first_reason or get_element_removal_reason(node.element) end end
		local text = table.concat(texts)
		-- List items are always in the RDF namespace, whatever property they belong to.
		return first_reason or (element.xml_namespace == RDF and byte_functions.has_encoded_data(text) and "unknown data" or element.xml_namespace ~= RDF and get_removal_reason(element.name, element.xml_namespace, text)) or nil
	end
	local function get_updated_value(name, old_value)
		--: is(name, String); is(old_value, String)
		--: returns(String)
		return name == "Orientation" and "1" or DIMENSION_PROPERTIES[name] == "w" and tostring(w) or DIMENSION_PROPERTIES[name] == "h" and tostring(h) or old_value
	end
	local rdf = root.name == "RDF" and root or xml.find_child_element(root, "RDF", RDF)
	local new_rdf = xml.create_element("RDF", RDF)
	local is_empty = true
	for _, description in ipairs(rdf and xml.get_child_elements(rdf, "Description", RDF) or {}) do
		local new_description = xml.create_element("Description", RDF)
		for qualified_name, text in pairs(description.attributes) do
			local namespace, name = qualified_name:match("^{(.*)}(.*)$")
			local removal_reason = namespace and name and get_removal_reason(name, namespace, text)
			if removal_reason then
				if removal_reason ~= "" then report_removed(removal_reason) end
			else
				new_description.attributes[qualified_name] = get_updated_value(name or qualified_name, text)
				is_empty = is_empty and namespace == RDF
			end
		end
		for _, property_element in ipairs(xml.get_child_elements(description, nil, nil)) do
			local removal_reason = get_element_removal_reason(property_element)
			if removal_reason then
				if removal_reason ~= "" then report_removed(removal_reason) end
			else
				local text = xml.get_text_content(property_element)
				local new_text = get_updated_value(property_element.name, text)
				if new_text ~= text then
					local new_property_element = xml.create_element(property_element.name, property_element.xml_namespace)
					xml.append_text(new_property_element, new_text)
					property_element = new_property_element
				end
				xml.append_element(new_description, property_element)
				is_empty = false
			end
		end
		xml.append_element(new_rdf, new_description)
	end
	if is_empty then return nil end
	local meta = xml.create_element("xmpmeta", "adobe:ns:meta/")
	xml.append_element(meta, new_rdf)
	return '<?xpacket begin="\239\187\191" id="W5M0MpCehiHzreSzNTczkc9d"?>' .. xml.serialize(meta):gsub("^<%?xml.-%?>", "") .. '<?xpacket end="w"?>'
end

return M
