-- What the metadata of a file means, for people. `readers` is a list to which others can be added: each gets all that was found, and adds a section.
--
--   interpret(all) -> Meaning. all: All, what was found
--     sections: what is shown (metadata.entries), without what could only be shown as empty
--     contents: what people would call it: "location", "camera", "prompt" and so on, for saying what was removed. Empty: there is no metadata, or only what says how the pixels are to be understood
--     properties: what files can be found by (search.property): "prompt", "model", "camera", "lens", "description" (also the title), "keywords", "author", "software", and "taken_at"
--       A camera's clock usually has no time zone, so "taken_at" is a Clock (times.days), not a time. Negative prompts aren't included, as a search for a word in them would mostly find images without it
--   MOST_COMMON: the sections that are to be open at first
local bytes = require("image.metadata.bytes")
local entries = require("image.metadata.entries")
local exif_tags = require("image.metadata.exif_tags")
local founds = require("image.metadata.metadata_blocks")
local generators = require("image.metadata.ai_generator_metadata")
local hash = require("web.hash")
local icc = require("image.metadata.icc")
local in_tiff = require("image.metadata.in_tiff")
local iptc = require("image.metadata.iptc")
local property = require("search.property")
local stealth = require("image.metadata.stealth_pnginfo")
local tiffs = require("image.metadata.tiff")
local xmps = require("image.metadata.xmp")

local M = {}

--: local Entry = entries.Entry
--: Named = { name = String, text = String }
-- fields: texts with their keywords. A name that is there twice: the first one
--: All = { found = founds.Found, hidden = Optional(stealth.Hidden), size = Number, tiffs = List(tiffs.Tiff), xmps = List(xmps.Xmp), iptcs = List(iptc.Fields), fields = Map(String, String), taken = Set(String), taken_tags = Set(tiffs.Tag), contents = List(String), sections = List(Entry), properties = List(property.Property) }
--: Meaning = { sections = List(Entry), contents = List(String), properties = List(property.Property) }
--: Reader = { name = String, read = Function({ All }, {}) }

M.MOST_COMMON = { "Image generation", "Hidden in the pixels", "Character card", "Summary" } --: is(M.MOST_COMMON, List(String))

local function says(all, what)
	--: is(all, All); is(what, String)
	--: returns()
	for _, content in ipairs(all.contents) do if content == what then return end end
	all.contents[#all.contents + 1] = what
end

local function section(all, name, list)
	--: is(all, All); is(name, String); is(list, List(Entry))
	--: returns()
	if #list > 0 then all.sections[#all.sections + 1] = entries.group(name, list) end
end

-- Bytes. An index stores this for each image.
local MOST_TO_FIND = 100000

local function find_by(all, name, text)
	--: is(all, All); is(name, String); is(text, Optional(String))
	--: returns()
	if not text or text == "" then return end
	-- Not in the middle of a character.
	if #text > MOST_TO_FIND then text = text:sub(1, MOST_TO_FIND):gsub("[\192-\255]?[\128-\191]*$", "") end
	all.properties[#all.properties + 1] = { discriminator = "text", name = name, text = text }
end
local function find_by_prompt(all, list)
	--: is(all, All); is(list, List(Entry))
	--: returns()
	find_by(all, "prompt", entries.find_text(list, "Prompt"))
	for _, entry in ipairs(list) do
		local inside = entry.entries or {} --: is(inside, List(Entry))
		if entry.name:find("^Character %d") then find_by(all, "prompt", entries.find_text(inside, "Prompt")) end
		if entry.name == "Settings" then find_by(all, "model", entries.find_text(inside, "Model")) end
	end
end

local function kilobytes(size)
	--: is(size, Number)
	--: returns(String)
	if size < 1000 then return size .. (size == 1 and " byte" or " bytes") end
	return size < 1e6 and ("%.1f kB"):format(size / 1e3) or ("%.1f MB"):format(size / 1e6)
end

local function has_prompt(list)
	--: is(list, List(Entry))
	--: returns(Boolean)
	for _, entry in ipairs(list) do if entry.name == "Prompt" then return true end end
	return false
end

local function read_generated(all)
	--: is(all, All)
	--: returns()
	local fields = {} --: is(fields, Map(String, String))
	for name, text in pairs(all.fields) do fields[name] = text end
	local comment_tag = nil --: is(comment_tag, Optional(tiffs.Tag))
	for _, tiff in ipairs(all.tiffs) do
		local tag = tiffs.find_tag(tiff, "Exif", 37510)
		local comment = tag and exif_tags.value(tiff, "Exif", tag)
		if comment and not fields.parameters and comment:find("Steps: %d") then fields.parameters, comment_tag = comment, tag end
		-- ComfyUI writes texts into any tags of the first list, with their names before them.
		for _, list in ipairs(tiff.lists) do
			for _, one in ipairs(list.name == "Image" and list.tags or {}) do
				local name, text = nil, nil --: is(name, Optional(String)); is(text, Optional(String))
				if one.kind == 2 then name, text = tiffs.text(tiff, one):match("^(%l+):%s*({.*)$") end
				if name and text and (name == "prompt" or name == "workflow") then
					fields[name] = fields[name] or bytes.text(text)
					all.taken_tags[one] = true
				end
			end
		end
	end
	local out = generators.read(fields, all.taken)
	if not out then return end
	if comment_tag then all.taken_tags[comment_tag] = true end
	section(all, "Image generation", out)
	find_by_prompt(all, out)
	says(all, has_prompt(out) and "prompt" or "image generation settings")
end

local function read_hidden(all)
	--: is(all, All)
	--: returns()
	local hidden = all.hidden
	if not hidden then return end
	local fields = generators.fields_in(hidden.text)
	local taken = {} --: is(taken, Set(String))
	local out = fields and generators.read(fields, taken) or {} --: is(out, List(Entry))
	if fields then
		local names = {} --: is(names, List(String))
		for name in pairs(fields) do if not taken[name] then names[#names + 1] = name end end
		table.sort(names)
		for _, name in ipairs(names) do out[#out + 1] = entries.value(name, fields[name] or "") end
	else entries.add_text(out, "Text", hidden.text) end
	section(all, "Hidden in the pixels", out)
	find_by_prompt(all, out)
	says(all, "metadata hidden in the pixels")
end

local function read_card(all)
	--: is(all, All)
	--: returns()
	local content = all.fields.ccv3 or all.fields.chara
	if not content then return end
	local out = generators.card(hash.bytes_from_base64(content))
	all.taken.ccv3, all.taken.chara = true, true
	section(all, "Character card", out)
	says(all, "character card")
	-- What pdog.content_detection finds the format by, where the beginning of the file doesn't show it.
	find_by(all, "contains", "character_card")
end

-- Summary: EXIF comes first, as cameras write it, then XMP, then IPTC.

local function exif_value(all, list, number)
	--: is(all, All); is(list, String); is(number, Number)
	--: returns(Optional(String))
	for _, tiff in ipairs(all.tiffs) do
		local tag = tiffs.find_tag(tiff, list, number)
		local value = tag and not all.taken_tags[tag] and exif_tags.value(tiff, list, tag)
		if value and value ~= "" then return value end
	end
	return nil
end
local function xmp_value(all, name)
	--: is(all, All); is(name, String)
	--: returns(Optional(String))
	for _, one in ipairs(all.xmps) do
		local value = xmps.find_property_text(one, name)
		if value then return value end
	end
	return nil
end
local function iptc_value(all, number)
	--: is(all, All); is(number, Number)
	--: returns(Optional(String))
	for _, one in ipairs(all.iptcs) do
		local list = one[number]
		if list then return table.concat(list, ", ") end
	end
	return nil
end

local function degrees(value, positive, negative)
	--: is(value, Number); is(positive, String); is(negative, String)
	--: returns(String)
	return (("%.6f"):format(math.abs(value)):gsub("0+$", ""):gsub("%.$", "")) .. "° " .. (value < 0 and negative or positive)
end

local function coordinate(all, ref, number, name)
	--: is(all, All); is(ref, Number); is(number, Number); is(name, String)
	--: returns(Optional(Number))
	for _, tiff in ipairs(all.tiffs) do
		local tag, side = tiffs.find_tag(tiff, "GPS", number), tiffs.find_tag(tiff, "GPS", ref)
		local v = tag and tiffs.numbers(tiff, tag) or {} --: is(v, List(Number))
		local letter = side and tiffs.text(tiff, side):sub(1, 1):upper() or ""
		if #v == 3 then return ((v[1] or 0) + (v[2] or 0) / 60 + (v[3] or 0) / 3600) * ((letter == "S" or letter == "W") and -1 or 1) end
	end
	-- "48,51.504N" or "48,51,30N"
	local d, m, s, letter = (xmp_value(all, name) or ""):match("^(%d+),([%d%.]+),?([%d%.]*)([NSEW])$")
	if not d then return nil end
	return ((tonumber(d) or 0) + (tonumber(m) or 0) / 60 + (tonumber(s) or 0) / 3600) * ((letter == "S" or letter == "W") and -1 or 1)
end

local function join(list, between)
	--: is(list, List(Optional(String))); is(between, String)
	--: returns(String)
	local parts = {} --: is(parts, List(String))
	for i = 1, 8 do
		local one = list[i]
		if one and one ~= "" then parts[#parts + 1] = one end
	end
	return table.concat(parts, between)
end

local function read_summary(all)
	--: is(all, All)
	--: returns()
	local out = {} --: is(out, List(Entry))
	local function add(name, what, value)
		--: is(name, String); is(what, String); is(value, Optional(String))
		--: returns()
		if not value or not value:find("%S") then return end
		entries.add_text(out, name, value)
		says(all, what)
	end
	add("Title", "title", xmp_value(all, "dc:title") or iptc_value(all, 5) or exif_value(all, "Image", 40091))
	add("Description", "description", exif_value(all, "Image", 270) or xmp_value(all, "dc:description") or iptc_value(all, 120))
	add("Keywords", "keywords", xmp_value(all, "dc:subject") or iptc_value(all, 25) or exif_value(all, "Image", 40094))
	local taken = exif_value(all, "Exif", 36867) or xmp_value(all, "exif:DateTimeOriginal") or xmp_value(all, "photoshop:DateCreated")
	local zone = exif_value(all, "Exif", 36881)
	add("Date taken", "date taken", taken and exif_tags.date(taken) .. (zone and " " .. zone or ""))
	local latitude, longitude = coordinate(all, 1, 2, "exif:GPSLatitude"), coordinate(all, 3, 4, "exif:GPSLongitude")
	if latitude and longitude then
		local altitude, below = exif_value(all, "GPS", 6), exif_value(all, "GPS", 5)
		add("Location", "location", degrees(latitude, "N", "S") .. ", " .. degrees(longitude, "E", "W") .. (altitude and ", " .. (below and below:find("^Below") and "−" or "") .. altitude or ""))
	end
	add("Place", "location", join({ xmp_value(all, "Iptc4xmpCore:Location") or iptc_value(all, 92), xmp_value(all, "photoshop:City") or iptc_value(all, 90), xmp_value(all, "photoshop:State") or iptc_value(all, 95), xmp_value(all, "photoshop:Country") or iptc_value(all, 101) }, ", "))
	local maker, model = exif_value(all, "Image", 271) or xmp_value(all, "tiff:Make"), exif_value(all, "Image", 272) or xmp_value(all, "tiff:Model")
	-- "Canon" and "Canon EOS R5"
	if maker and model and model:lower():find((maker:match("^%S+") or maker):lower(), 1, true) == 1 then maker = nil end
	add("Camera", "camera", join({ maker, model }, " "))
	add("Lens", "camera", exif_value(all, "Exif", 42036) or xmp_value(all, "aux:Lens"))
	local iso = exif_value(all, "Exif", 34855)
	add("Exposure", "camera", join({ exif_value(all, "Exif", 33434), exif_value(all, "Exif", 33437), iso and "ISO " .. iso, exif_value(all, "Exif", 37386) }, ", "))
	add("Author", "author", exif_value(all, "Image", 315) or xmp_value(all, "dc:creator") or iptc_value(all, 80))
	add("Copyright", "copyright", exif_value(all, "Image", 33432) or xmp_value(all, "dc:rights") or iptc_value(all, 116))
	add("Software", "software", exif_value(all, "Image", 305) or xmp_value(all, "xmp:CreatorTool"))
	section(all, "Summary", out)
	for _, pair in ipairs({ { "description", "Title" }, { "description", "Description" }, { "keywords", "Keywords" }, { "camera", "Camera" }, { "lens", "Lens" }, { "author", "Author" }, { "software", "Software" } }) do find_by(all, pair[1] or "", entries.find_text(out, pair[2] or "")) end
	local clock = exif_tags.clock(xmp_value(all, "exif:DateTimeOriginal") or xmp_value(all, "photoshop:DateCreated") or "")
	for _, tiff in ipairs(all.tiffs) do
		local tag = tiffs.find_tag(tiff, "Exif", 36867)
		clock = tag and exif_tags.clock(tiffs.text(tiff, tag)) or clock
	end
	if clock then all.properties[#all.properties + 1] = { discriminator = "time", name = "taken_at", unix_seconds = clock } end
end

-- Tags that lead to other lists, and those that have a section of their own.
local ELSEWHERE = { [34665] = true, [34853] = true, [40965] = true, [330] = true, [700] = true, [33723] = true, [34377] = true, [34675] = true } --: is(ELSEWHERE, Set(Number))
local HEAD_TAGS = { [271] = "camera", [272] = "camera", [37500] = "camera", [42033] = "camera", [42032] = "camera", [36867] = "date taken", [306] = "date changed" } --: is(HEAD_TAGS, Map(Number, String))

local function read_exif(all)
	--: is(all, All)
	--: returns()
	local is_file = all.found.format == "TIFF"
	for _, tiff in ipairs(all.tiffs) do
		local out = {} --: is(out, List(Entry))
		for _, list in ipairs(tiff.lists) do
			local inside = {} --: is(inside, List(Entry))
			for _, tag in ipairs(list.tags) do
				local number = tag.number
				if is_file and in_tiff.NEEDED[number] or not is_file and number == tiffs.ORIENTATION and list.name == "Image" then
					-- It only says how the pixels are to be understood.
				elseif HEAD_TAGS[number] and not all.taken_tags[tag] then says(all, HEAD_TAGS[number] or "")
				elseif list.name == "GPS" then says(all, "location")
				elseif list.name == "Thumbnail" then says(all, "thumbnail")
				elseif not all.taken_tags[tag] and not ELSEWHERE[number] then says(all, "other EXIF data") end
				if ELSEWHERE[number] or all.taken_tags[tag] then continue end
				local value = nil --: is(value, Optional(String))
				founds.attempt_part(all.found, "Tag " .. number .. " (" .. list.name .. ")", function() value = exif_tags.value(tiff, list.name, tag) end)
				inside[#inside + 1] = entries.text(exif_tags.label(list.name, number), value or kilobytes(tag.size))
			end
			if #inside > 0 then out[#out + 1] = entries.group(list.name, inside) end
		end
		section(all, is_file and "TIFF tags" or "EXIF", out)
	end
end

local function read_rest(all)
	--: is(all, All)
	--: returns()
	for _, one in ipairs(all.xmps) do section(all, "XMP", xmps.entries(one)) end
	for _, one in ipairs(all.iptcs) do section(all, "IPTC", iptc.entries(one)) end
	local texts, others = {}, {} --: is(texts, List(Entry)); is(others, List(Entry))
	for _, block in ipairs(all.found.blocks) do
		if block.kind == "xmp" then says(all, "XMP")
		elseif block.kind == "iptc" then says(all, "IPTC")
		elseif block.kind == "icc" then section(all, "Color profile", { entries.text("Name", icc.name(block.bytes) or "Unknown"), entries.text("Size", kilobytes(block.size)) })
		elseif block.kind == "other" then
			others[#others + 1] = entries.text(block.name, kilobytes(block.size))
			says(all, block.name:find("^Thumbnail") and "thumbnail" or block.name:find("C2PA", 1, true) and "Content Credentials" or block.name:find("^Data after") and "data after the image" or "other data")
		elseif block.kind == "text" and not all.taken[block.name] then
			texts[#texts + 1] = entries.value(block.name, block.bytes)
			says(all, block.name == "Comment" and "comment" or "text")
		end
	end
	section(all, "Text", texts)
	section(all, "Other data", others)
end

-- In the order in which they are shown. A later one only shows texts that no earlier one has taken.
local readers = {
	{ name = "Image generation", read = read_generated },
	{ name = "Hidden metadata", read = read_hidden },
	{ name = "Character card", read = read_card },
	{ name = "Summary", read = read_summary },
	{ name = "EXIF", read = read_exif },
	{ name = "Other metadata", read = read_rest },
} --: is(readers, List(Reader))

function M.interpret(found, hidden, size)
	--: is(found, founds.Found); is(hidden, Optional(stealth.Hidden)); is(size, Number)
	--: returns(Meaning)
	local all = { found = found, hidden = hidden, size = size, tiffs = {}, xmps = {}, iptcs = {}, fields = {}, taken = {}, taken_tags = {}, contents = {}, sections = {}, properties = {} } --: is(all, All)
	for _, block in ipairs(found.blocks) do
		if block.kind == "text" then all.fields[block.name] = all.fields[block.name] or block.bytes
		elseif block.kind == "exif" then
			founds.attempt_part(found, block.name, function()
				local tiff = tiffs.open(block.bytes, found.format == "TIFF")
				all.tiffs[#all.tiffs + 1] = tiff
				for _, problem in ipairs(tiff.problems) do founds.fail(found, block.name, problem) end
			end)
		elseif block.kind == "xmp" then founds.attempt_part(found, block.name, function() all.xmps[#all.xmps + 1] = xmps.read(block.bytes) end)
		elseif block.kind == "iptc" then founds.attempt_part(found, block.name, function() all.iptcs[#all.iptcs + 1] = iptc.read(block.bytes) end) end
	end
	for _, reader in ipairs(readers) do founds.attempt_part(found, reader.name, function() reader.read(all) end) end
	local problems, file = {}, {} --: is(problems, List(Entry)); is(file, List(Entry))
	for i, problem in ipairs(found.problems) do problems[i] = entries.text(problem.what, problem.why) end
	section(all, "Not read", problems)
	entries.add_text(file, "Format", found.format)
	local width, height = found.width, found.height
	if width and height then
		entries.add_text(file, "Dimensions", width .. " × " .. height)
		all.properties[#all.properties + 1] = { discriminator = "number", name = "width_px", number = width }
		all.properties[#all.properties + 1] = { discriminator = "number", name = "height_px", number = height }
	end
	if found.bits then entries.add_text(file, "Bits per color", tostring(found.bits)) end
	entries.add_text(file, "Size", kilobytes(size))
	section(all, "File", file)
	return { sections = all.sections, contents = all.contents, properties = all.properties }
end

return M
