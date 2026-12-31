-- Turns the metadata of a file into sections for people and into properties for search. Each entry of METADATA_SECTION_READERS adds a
-- section.
local byte_functions = require("image.metadata.bytes")
local metadata_entries = require("image.metadata.entries")
local exif_tags = require("image.metadata.exif_tags")
local metadata_blocks = require("image.metadata.metadata_blocks")
local ai_generator_metadata = require("image.metadata.ai_generator_metadata")
local hash = require("web.hash")
local icc = require("image.metadata.icc")
local in_tiff = require("image.metadata.in_tiff")
local iptc = require("image.metadata.iptc")
local property = require("search.property")
local stealth_pnginfo = require("image.metadata.stealth_pnginfo")
local tiff_structure = require("image.metadata.tiff")
local xmp_metadata = require("image.metadata.xmp")

local M = {}

--: local Entry = metadata_entries.MetadataEntry
-- text_fields: Texts by keyword. If a keyword occurs several times, the first one counts.
--: MetadataInterpretation = { found_metadata = metadata_blocks.FoundMetadata, pixel_metadata = Optional(stealth_pnginfo.PixelMetadata), file_size = Number, tiff_blocks = List(tiff_structure.Tiff), xmp_blocks = List(xmp_metadata.XmpMetadata), iptc_blocks = List(iptc.IptcFields), text_fields = Map(String, String), shown_names = Set(String), shown_tags = Set(tiff_structure.TiffTag), content_labels = List(ContentLabel), sections = List(Entry), properties = List(property.Property) }
--: ContentLabel = OneOf("location", "camera", "prompt", "character card", "image generation settings", "metadata hidden in the pixels", "date taken", "date changed", "author", "title", "description", "keywords", "copyright", "software", "thumbnail", "comment", "text", "Content Credentials", "data after the image", "XMP", "IPTC", "other EXIF data", "other data")
-- content_labels: What people call the content, such as "location", "camera" or "prompt", for messages about removed metadata. Empty if
-- there is no metadata, or only some that defines what the pixels mean.
-- properties: By which files can be found (search.property): "prompt", "model", "camera", "lens", "description" (also contains the title),
-- "keywords", "author", "software" and "taken_at". "taken_at" is a Clock (times.days) instead of a time, because cameras usually don't
-- store a time zone. Negative prompts aren't included, because a search for a word in them would mostly find images without it.
--: InterpretedMetadata = { sections = List(Entry), content_labels = List(ContentLabel), properties = List(property.Property) }
--: MetadataSectionReader = { section_name = String, add_section = Function({ MetadataInterpretation }, {}) }

M.INITIALLY_OPEN_SECTIONS = { "Image generation", "Hidden in the pixels", "Character card", "Summary" } --: is(M.INITIALLY_OPEN_SECTIONS, List(String))

local function add_content_label(interpretation, content_label)
	--: is(interpretation, MetadataInterpretation); is(content_label, ContentLabel)
	--: returns()
	for _, content in ipairs(interpretation.content_labels) do if content == content_label then return end end
	interpretation.content_labels[#interpretation.content_labels + 1] = content_label
end

local function add_section(interpretation, name, entries)
	--: is(interpretation, MetadataInterpretation); is(name, String); is(entries, List(Entry))
	--: returns()
	if #entries > 0 then interpretation.sections[#interpretation.sections + 1] = metadata_entries.create_group_entry(name, entries) end
end

-- An index stores this many bytes for each image.
local MAX_SEARCH_TEXT_BYTES = 100000

local function add_search_text(interpretation, name, text)
	--: is(interpretation, MetadataInterpretation); is(name, String); is(text, Optional(String))
	--: returns()
	if not text or text == "" then return end
	-- Don't end in the middle of a character.
	if #text > MAX_SEARCH_TEXT_BYTES then text = text:sub(1, MAX_SEARCH_TEXT_BYTES):gsub("[\192-\255]?[\128-\191]*$", "") end
	interpretation.properties[#interpretation.properties + 1] = { discriminator = "text", name = name, text = text }
end
local function add_generator_search_texts(interpretation, generator_metadata)
	--: is(interpretation, MetadataInterpretation); is(generator_metadata, ai_generator_metadata.GeneratorMetadata)
	--: returns()
	for _, prompt in ipairs(generator_metadata.prompts) do add_search_text(interpretation, "prompt", prompt) end
	add_search_text(interpretation, "model", generator_metadata.model_name)
end

local function format_byte_count(byte_count)
	--: is(byte_count, Number)
	--: returns(String)
	if byte_count < 1000 then return byte_count .. (byte_count == 1 and " byte" or " bytes") end
	return byte_count < 1e6 and ("%.1f kB"):format(byte_count / 1e3) or ("%.1f MB"):format(byte_count / 1e6)
end

local function add_generator_section(interpretation)
	--: is(interpretation, MetadataInterpretation)
	--: returns()
	local fields = {} --: is(fields, Map(String, String))
	for name, text in pairs(interpretation.text_fields) do fields[name] = text end
	local comment_tag = nil --: is(comment_tag, Optional(tiff_structure.TiffTag))
	for _, tiff in ipairs(interpretation.tiff_blocks) do
		local tag = tiff_structure.find_tag(tiff, "Exif", 37510)
		local comment = tag and exif_tags.format_tag_value(tiff, "Exif", tag)
		if comment and not fields.parameters and comment:find("Steps: %d") then fields.parameters, comment_tag = comment, tag end
		-- ComfyUI writes texts into arbitrary tags of the first directory, with their names in front.
		for _, directory in ipairs(tiff.directories) do
			for _, image_tag in ipairs(directory.name == "Image" and directory.tags or {}) do
				local name, text = nil, nil --: is(name, Optional(String)); is(text, Optional(String))
				if image_tag.field_type == 2 then name, text = tiff_structure.read_text(tiff, image_tag):match("^(%l+):%s*({.*)$") end
				if name and text and (name == "prompt" or name == "workflow") then
					fields[name] = fields[name] or byte_functions.utf8_from_utf8_or_latin1(text)
					interpretation.shown_tags[image_tag] = true
				end
			end
		end
	end
	local generator_metadata = ai_generator_metadata.read_generator_metadata(fields, interpretation.shown_names)
	if not generator_metadata then return end
	if comment_tag then interpretation.shown_tags[comment_tag] = true end
	add_section(interpretation, "Image generation", generator_metadata.entries)
	add_generator_search_texts(interpretation, generator_metadata)
	add_content_label(interpretation, #generator_metadata.prompts > 0 and "prompt" or "image generation settings")
end

local function add_pixel_metadata_section(interpretation)
	--: is(interpretation, MetadataInterpretation)
	--: returns()
	local pixel_metadata = interpretation.pixel_metadata
	if not pixel_metadata then return end
	local fields = ai_generator_metadata.fields_from_text(pixel_metadata.text)
	local shown_names = {} --: is(shown_names, Set(String))
	local generator_metadata = fields and ai_generator_metadata.read_generator_metadata(fields, shown_names) or nil
	local entries = generator_metadata and generator_metadata.entries or {} --: is(entries, List(Entry))
	if fields then
		local names = {} --: is(names, List(String))
		for name in pairs(fields) do if not shown_names[name] then names[#names + 1] = name end end
		table.sort(names)
		for _, name in ipairs(names) do entries[#entries + 1] = metadata_entries.create_entry_from_text(name, fields[name] or "") end
	else metadata_entries.add_text(entries, "Text", pixel_metadata.text) end
	add_section(interpretation, "Hidden in the pixels", entries)
	if generator_metadata then add_generator_search_texts(interpretation, generator_metadata) end
	add_content_label(interpretation, "metadata hidden in the pixels")
end

local function add_character_card_section(interpretation)
	--: is(interpretation, MetadataInterpretation)
	--: returns()
	local content = interpretation.text_fields.ccv3 or interpretation.text_fields.chara
	if not content then return end
	local entries = ai_generator_metadata.entries_from_character_card(hash.bytes_from_base64(content))
	interpretation.shown_names.ccv3, interpretation.shown_names.chara = true, true
	add_section(interpretation, "Character card", entries)
	add_content_label(interpretation, "character card")
	-- pdog.content_detection detects the format by this if the start of the file isn't sufficient.
	add_search_text(interpretation, "contains", "character_card")
end

-- Summary: EXIF comes first, as cameras write it, then XMP, then IPTC.

local function find_exif_value(interpretation, directory_name, tag_number)
	--: is(interpretation, MetadataInterpretation); is(directory_name, String); is(tag_number, Number)
	--: returns(Optional(String))
	for _, tiff in ipairs(interpretation.tiff_blocks) do
		local tag = tiff_structure.find_tag(tiff, directory_name, tag_number)
		local value = tag and not interpretation.shown_tags[tag] and exif_tags.format_tag_value(tiff, directory_name, tag)
		if value and value ~= "" then return value end
	end
	return nil
end
local function find_xmp_value(interpretation, name)
	--: is(interpretation, MetadataInterpretation); is(name, String)
	--: returns(Optional(String))
	for _, xmp in ipairs(interpretation.xmp_blocks) do
		local value = xmp_metadata.find_property_text(xmp, name)
		if value then return value end
	end
	return nil
end
local function find_iptc_value(interpretation, field_number)
	--: is(interpretation, MetadataInterpretation); is(field_number, Number)
	--: returns(Optional(String))
	for _, iptc_fields in ipairs(interpretation.iptc_blocks) do
		local texts = iptc_fields[field_number]
		if texts then return table.concat(texts, ", ") end
	end
	return nil
end

local function format_coordinate(value, positive_letter, negative_letter)
	--: is(value, Number); is(positive_letter, String); is(negative_letter, String)
	--: returns(String)
	return (("%.6f"):format(math.abs(value)):gsub("0+$", ""):gsub("%.$", "")) .. "° " .. (value < 0 and negative_letter or positive_letter)
end

local function find_coordinate(interpretation, direction_tag, coordinate_tag, name)
	--: is(interpretation, MetadataInterpretation); is(direction_tag, Number); is(coordinate_tag, Number); is(name, String)
	--: returns(Optional(Number))
	for _, tiff in ipairs(interpretation.tiff_blocks) do
		local tag, direction = tiff_structure.find_tag(tiff, "GPS", coordinate_tag), tiff_structure.find_tag(tiff, "GPS", direction_tag)
		local values = tag and tiff_structure.read_numbers(tiff, tag) or {} --: is(values, List(Number))
		local letter = direction and tiff_structure.read_text(tiff, direction):sub(1, 1):upper() or ""
		if #values == 3 then return ((values[1] or 0) + (values[2] or 0) / 60 + (values[3] or 0) / 3600) * ((letter == "S" or letter == "W") and -1 or 1) end
	end
	-- "48,51.504N" or "48,51,30N"
	local degrees, minutes, seconds, letter = (find_xmp_value(interpretation, name) or ""):match("^(%d+),([%d%.]+),?([%d%.]*)([NSEW])$")
	if not degrees then return nil end
	return ((tonumber(degrees) or 0) + (tonumber(minutes) or 0) / 60 + (tonumber(seconds) or 0) / 3600) * ((letter == "S" or letter == "W") and -1 or 1)
end

local function join_present_texts(texts, separator)
	--: is(texts, List(Optional(String))); is(separator, String)
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	for i = 1, 8 do
		local text = texts[i]
		if text and text ~= "" then parts[#parts + 1] = text end
	end
	return table.concat(parts, separator)
end

local function add_summary_section(interpretation)
	--: is(interpretation, MetadataInterpretation)
	--: returns()
	local entries = {} --: is(entries, List(Entry))
	local function add(name, content_label, value)
		--: is(name, String); is(content_label, ContentLabel); is(value, Optional(String))
		--: returns()
		if not value or not value:find("%S") then return end
		metadata_entries.add_text(entries, name, value)
		add_content_label(interpretation, content_label)
	end
	add("Title", "title", find_xmp_value(interpretation, "dc:title") or find_iptc_value(interpretation, 5) or find_exif_value(interpretation, "Image", 40091))
	add("Description", "description", find_exif_value(interpretation, "Image", 270) or find_xmp_value(interpretation, "dc:description") or find_iptc_value(interpretation, 120))
	add("Keywords", "keywords", find_xmp_value(interpretation, "dc:subject") or find_iptc_value(interpretation, 25) or find_exif_value(interpretation, "Image", 40094))
	local date_taken = find_exif_value(interpretation, "Exif", 36867) or find_xmp_value(interpretation, "exif:DateTimeOriginal") or find_xmp_value(interpretation, "photoshop:DateCreated")
	local zone = find_exif_value(interpretation, "Exif", 36881)
	add("Date taken", "date taken", date_taken and exif_tags.format_exif_date(date_taken) .. (zone and " " .. zone or ""))
	local latitude, longitude = find_coordinate(interpretation, 1, 2, "exif:GPSLatitude"), find_coordinate(interpretation, 3, 4, "exif:GPSLongitude")
	if latitude and longitude then
		local altitude, altitude_reference = find_exif_value(interpretation, "GPS", 6), find_exif_value(interpretation, "GPS", 5)
		add("Location", "location", format_coordinate(latitude, "N", "S") .. ", " .. format_coordinate(longitude, "E", "W") .. (altitude and ", " .. (altitude_reference and altitude_reference:find("^Below") and "−" or "") .. altitude or ""))
	end
	add("Place", "location", join_present_texts({ find_xmp_value(interpretation, "Iptc4xmpCore:Location") or find_iptc_value(interpretation, 92), find_xmp_value(interpretation, "photoshop:City") or find_iptc_value(interpretation, 90), find_xmp_value(interpretation, "photoshop:State") or find_iptc_value(interpretation, 95), find_xmp_value(interpretation, "photoshop:Country") or find_iptc_value(interpretation, 101) }, ", "))
	local maker, model = find_exif_value(interpretation, "Image", 271) or find_xmp_value(interpretation, "tiff:Make"), find_exif_value(interpretation, "Image", 272) or find_xmp_value(interpretation, "tiff:Model")
	-- "Canon" and "Canon EOS R5"
	if maker and model and model:lower():find((maker:match("^%S+") or maker):lower(), 1, true) == 1 then maker = nil end
	add("Camera", "camera", join_present_texts({ maker, model }, " "))
	add("Lens", "camera", find_exif_value(interpretation, "Exif", 42036) or find_xmp_value(interpretation, "aux:Lens"))
	local iso = find_exif_value(interpretation, "Exif", 34855)
	add("Exposure", "camera", join_present_texts({ find_exif_value(interpretation, "Exif", 33434), find_exif_value(interpretation, "Exif", 33437), iso and "ISO " .. iso, find_exif_value(interpretation, "Exif", 37386) }, ", "))
	add("Author", "author", find_exif_value(interpretation, "Image", 315) or find_xmp_value(interpretation, "dc:creator") or find_iptc_value(interpretation, 80))
	add("Copyright", "copyright", find_exif_value(interpretation, "Image", 33432) or find_xmp_value(interpretation, "dc:rights") or find_iptc_value(interpretation, 116))
	add("Software", "software", find_exif_value(interpretation, "Image", 305) or find_xmp_value(interpretation, "xmp:CreatorTool"))
	add_section(interpretation, "Summary", entries)
	for _, pair in ipairs({ { "description", "Title" }, { "description", "Description" }, { "keywords", "Keywords" }, { "camera", "Camera" }, { "lens", "Lens" }, { "author", "Author" }, { "software", "Software" } }) do add_search_text(interpretation, pair[1] or "", metadata_entries.find_text(entries, pair[2] or "")) end
	local clock = exif_tags.clock_from_exif_date(find_xmp_value(interpretation, "exif:DateTimeOriginal") or find_xmp_value(interpretation, "photoshop:DateCreated") or "")
	for _, tiff in ipairs(interpretation.tiff_blocks) do
		local tag = tiff_structure.find_tag(tiff, "Exif", 36867)
		clock = tag and exif_tags.clock_from_exif_date(tiff_structure.read_text(tiff, tag)) or clock
	end
	if clock then interpretation.properties[#interpretation.properties + 1] = { discriminator = "time", name = "taken_at", unix_seconds = clock } end
end

-- Tags that point to other directories, and those that have a section of their own.
local SEPARATELY_SHOWN_TAGS = { [34665] = true, [34853] = true, [40965] = true, [330] = true, [700] = true, [33723] = true, [34377] = true, [34675] = true } --: is(SEPARATELY_SHOWN_TAGS, Set(Number))
local CONTENT_LABELS_BY_TAG = { [271] = "camera", [272] = "camera", [37500] = "camera", [42033] = "camera", [42032] = "camera", [36867] = "date taken", [306] = "date changed" } --: is(CONTENT_LABELS_BY_TAG, Map(Number, ContentLabel))

local function add_exif_section(interpretation)
	--: is(interpretation, MetadataInterpretation)
	--: returns()
	local is_tiff_file = interpretation.found_metadata.format_name == "TIFF"
	for _, tiff in ipairs(interpretation.tiff_blocks) do
		local directory_entries = {} --: is(directory_entries, List(Entry))
		for _, directory in ipairs(tiff.directories) do
			local tag_entries = {} --: is(tag_entries, List(Entry))
			for _, tag in ipairs(directory.tags) do
				local tag_number = tag.tag_number
				local tag_label = CONTENT_LABELS_BY_TAG[tag_number]
				if is_tiff_file and in_tiff.IMAGE_TAGS[tag_number] or not is_tiff_file and tag_number == tiff_structure.ORIENTATION_TAG and directory.name == "Image" then
					-- It only defines what the pixels mean.
				elseif tag_label and not interpretation.shown_tags[tag] then add_content_label(interpretation, tag_label)
				elseif directory.name == "GPS" then add_content_label(interpretation, "location")
				elseif directory.name == "Thumbnail" then add_content_label(interpretation, "thumbnail")
				elseif not interpretation.shown_tags[tag] and not SEPARATELY_SHOWN_TAGS[tag_number] then add_content_label(interpretation, "other EXIF data") end
				if SEPARATELY_SHOWN_TAGS[tag_number] or interpretation.shown_tags[tag] then continue end
				local value = nil --: is(value, Optional(String))
				metadata_blocks.attempt_part(interpretation.found_metadata, "Tag " .. tag_number .. " (" .. directory.name .. ")", function() value = exif_tags.format_tag_value(tiff, directory.name, tag) end)
				tag_entries[#tag_entries + 1] = metadata_entries.create_text_entry(exif_tags.get_tag_label(directory.name, tag_number), value or format_byte_count(tag.byte_count))
			end
			if #tag_entries > 0 then directory_entries[#directory_entries + 1] = metadata_entries.create_group_entry(directory.name, tag_entries) end
		end
		add_section(interpretation, is_tiff_file and "TIFF tags" or "EXIF", directory_entries)
	end
end

local CONTENT_LABELS_BY_BLOCK_TYPE = { thumbnail = "thumbnail", content_credentials = "Content Credentials", trailing_data = "data after the image" } --: is(CONTENT_LABELS_BY_BLOCK_TYPE, Map(String, ContentLabel))

local function add_other_sections(interpretation)
	--: is(interpretation, MetadataInterpretation)
	--: returns()
	for _, xmp in ipairs(interpretation.xmp_blocks) do add_section(interpretation, "XMP", xmp_metadata.list_entries(xmp)) end
	for _, iptc_fields in ipairs(interpretation.iptc_blocks) do add_section(interpretation, "IPTC", iptc.list_entries(iptc_fields)) end
	local texts, other_entries = {}, {} --: is(texts, List(Entry)); is(other_entries, List(Entry))
	for _, block in ipairs(interpretation.found_metadata.blocks) do
		if block.block_type == "xmp" or block.block_type == "extended_xmp" then add_content_label(interpretation, "XMP")
		elseif block.block_type == "iptc" then add_content_label(interpretation, "IPTC")
		elseif block.block_type == "icc" then add_section(interpretation, "Color profile", { metadata_entries.create_text_entry("Name", icc.find_profile_name(block.bytes) or "Unknown"), metadata_entries.create_text_entry("Size", format_byte_count(block.byte_count)) })
		elseif block.block_type == "text" then
			if interpretation.shown_names[block.name] then continue end
			texts[#texts + 1] = metadata_entries.create_entry_from_text(block.name, block.bytes)
			add_content_label(interpretation, block.name == "Comment" and "comment" or "text")
		elseif block.block_type ~= "exif" then
			other_entries[#other_entries + 1] = metadata_entries.create_text_entry(block.name, format_byte_count(block.byte_count))
			add_content_label(interpretation, CONTENT_LABELS_BY_BLOCK_TYPE[block.block_type] or "other data")
		end
	end
	add_section(interpretation, "Text", texts)
	add_section(interpretation, "Other data", other_entries)
end

-- In the order in which the sections are shown. A later section only shows texts that no earlier one has shown.
local section_readers = {
	{ section_name = "Image generation", add_section = add_generator_section },
	{ section_name = "Hidden metadata", add_section = add_pixel_metadata_section },
	{ section_name = "Character card", add_section = add_character_card_section },
	{ section_name = "Summary", add_section = add_summary_section },
	{ section_name = "EXIF", add_section = add_exif_section },
	{ section_name = "Other metadata", add_section = add_other_sections },
} --: is(section_readers, List(MetadataSectionReader))

function M.interpret(found_metadata, pixel_metadata, file_size)
	--: is(found_metadata, metadata_blocks.FoundMetadata); is(pixel_metadata, Optional(stealth_pnginfo.PixelMetadata)); is(file_size, Number)
	--: returns(InterpretedMetadata)
	local interpretation = { found_metadata = found_metadata, pixel_metadata = pixel_metadata, file_size = file_size, tiff_blocks = {}, xmp_blocks = {}, iptc_blocks = {}, text_fields = {}, shown_names = {}, shown_tags = {}, content_labels = {}, sections = {}, properties = {} } --: is(interpretation, MetadataInterpretation)
	for _, block in ipairs(found_metadata.blocks) do
		if block.block_type == "text" then interpretation.text_fields[block.name] = interpretation.text_fields[block.name] or block.bytes
		elseif block.block_type == "exif" then
			metadata_blocks.attempt_part(found_metadata, block.name, function()
				local tiff = tiff_structure.parse_tiff(block.bytes, found_metadata.format_name == "TIFF")
				interpretation.tiff_blocks[#interpretation.tiff_blocks + 1] = tiff
				for _, problem in ipairs(tiff.structure_errors) do metadata_blocks.add_problem(found_metadata, block.name, problem) end
			end)
		elseif block.block_type == "xmp" or block.block_type == "extended_xmp" then metadata_blocks.attempt_part(found_metadata, block.name, function() interpretation.xmp_blocks[#interpretation.xmp_blocks + 1] = xmp_metadata.parse_xmp(block.bytes) end)
		elseif block.block_type == "iptc" then metadata_blocks.attempt_part(found_metadata, block.name, function() interpretation.iptc_blocks[#interpretation.iptc_blocks + 1] = iptc.parse_iptc(block.bytes) end) end
	end
	for _, reader in ipairs(section_readers) do metadata_blocks.attempt_part(found_metadata, reader.section_name, function() reader.add_section(interpretation) end) end
	local problem_entries, file_entries = {}, {} --: is(problem_entries, List(Entry)); is(file_entries, List(Entry))
	for i, problem in ipairs(found_metadata.problems) do problem_entries[i] = metadata_entries.create_text_entry(problem.part_name, problem.error_message) end
	add_section(interpretation, "Not read", problem_entries)
	metadata_entries.add_text(file_entries, "Format", found_metadata.format_name)
	local width, height = found_metadata.width, found_metadata.height
	if width and height then
		metadata_entries.add_text(file_entries, "Dimensions", width .. " × " .. height)
		interpretation.properties[#interpretation.properties + 1] = { discriminator = "number", name = "width_px", number = width }
		interpretation.properties[#interpretation.properties + 1] = { discriminator = "number", name = "height_px", number = height }
	end
	if found_metadata.bits_per_channel then metadata_entries.add_text(file_entries, "Bits per color", tostring(found_metadata.bits_per_channel)) end
	metadata_entries.add_text(file_entries, "Size", format_byte_count(file_size))
	add_section(interpretation, "File", file_entries)
	return { sections = interpretation.sections, content_labels = interpretation.content_labels, properties = interpretation.properties }
end

return M
