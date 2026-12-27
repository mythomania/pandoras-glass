-- What the metadata of a file means, for people. `readers` is a list to which others can be added: each gets all that was found, and adds a section.
--
--   interpret(all) -> Meaning. all: All, what was found
--     sections: what is shown (metadata.entries), without what could only be shown as empty
--     contents: what people would call it: "location", "camera", "prompt" and so on, for saying what was removed. Empty: there is no metadata, or only what says how the pixels are to be understood
--     properties: what files can be found by (finding.property): "prompt", "model", "camera", "lens", "description" (also the title), "keywords", "author", "software", and "taken_at"
--       A camera's clock usually has no time zone, so "taken_at" is a Clock (times.days), not a time. Negative prompts aren't included, as a search for a word in them would mostly find images without it
--   MOST_COMMON: the sections that are to be open at first
local bytes = require("picture.metadata.bytes")
local entries = require("picture.metadata.entries")
local exif_tags = require("picture.metadata.exif_tags")
local founds = require("picture.metadata.found")
local generators = require("picture.metadata.generators")
local hash = require("web.hash")
local icc = require("picture.metadata.icc")
local in_tiff = require("picture.metadata.in_tiff")
local iptc = require("picture.metadata.iptc")
local property = require("finding.property")
local stealth = require("picture.metadata.stealth")
local tiffs = require("picture.metadata.tiff")
local xmps = require("picture.metadata.xmp")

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
	for _, one in ipairs(all.contents) do if one == what then return end end
	all.contents[#all.contents + 1] = what
end
--: is_function(says, { All, String }, {})

local function section(all, name, list)
	--: is(all, All); is(name, String); is(list, List(Entry))
	if #list > 0 then all.sections[#all.sections + 1] = entries.group(name, list) end
end
--: is_function(section, { All, String, List(Entry) }, {})

-- Bytes. An index stores this for each image.
local MOST_TO_FIND = 100000

local function find_by(all, name, text)
	--: is(all, All); is(name, String); is(text, Optional(String))
	if not text or text == "" then return end
	-- Not in the middle of a character.
	if #text > MOST_TO_FIND then text = text:sub(1, MOST_TO_FIND):gsub("[\192-\255]?[\128-\191]*$", "") end
	all.properties[#all.properties + 1] = { is = "text", name = name, text = text }
end
--: is_function(find_by, { All, String, Optional(String) }, {})
local function find_by_prompt(all, list)
	--: is(all, All); is(list, List(Entry))
	find_by(all, "prompt", entries.text_of(list, "Prompt"))
	for _, one in ipairs(list) do
		local inside = one.entries or {} --: is(inside, List(Entry))
		if one.name:find("^Character %d") then find_by(all, "prompt", entries.text_of(inside, "Prompt")) end
		if one.name == "Settings" then find_by(all, "model", entries.text_of(inside, "Model")) end
	end
end
--: is_function(find_by_prompt, { All, List(Entry) }, {})

local function kilobytes(size)
	--: is(size, Number)
	if size < 1000 then return size .. (size == 1 and " byte" or " bytes") end
	return size < 1e6 and ("%.1f kB"):format(size / 1e3) or ("%.1f MB"):format(size / 1e6)
end
--: is_function(kilobytes, { Number }, { String })

local function has_prompt(list)
	--: is(list, List(Entry))
	for _, one in ipairs(list) do if one.name == "Prompt" then return true end end
	return false
end
--: is_function(has_prompt, { List(Entry) }, { Boolean })

local function read_generated(all)
	--: is(all, All)
	local fields = {} --: is(fields, Map(String, String))
	for name, text in pairs(all.fields) do fields[name] = text end
	local comment_tag = nil --: is(comment_tag, Optional(tiffs.Tag))
	for _, tiff in ipairs(all.tiffs) do
		local tag = tiffs.find(tiff, "Exif", 37510)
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
--: is_function(read_generated, { All }, {})

local function read_hidden(all)
	--: is(all, All)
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
	else entries.add(out, "Text", hidden.text) end
	section(all, "Hidden in the pixels", out)
	find_by_prompt(all, out)
	says(all, "metadata hidden in the pixels")
end
--: is_function(read_hidden, { All }, {})

local function read_card(all)
	--: is(all, All)
	local content = all.fields.ccv3 or all.fields.chara
	if not content then return end
	local out = generators.card(hash.from_base64(content))
	all.taken.ccv3, all.taken.chara = true, true
	section(all, "Character card", out)
	says(all, "character card")
	-- What everything.recognized finds the format by, where the beginning of the file doesn't show it.
	find_by(all, "contains", "character_card")
end
--: is_function(read_card, { All }, {})

-- Summary: EXIF comes first, as cameras write it, then XMP, then IPTC.

local function exif_value(all, list, number)
	--: is(all, All); is(list, String); is(number, Number)
	for _, tiff in ipairs(all.tiffs) do
		local tag = tiffs.find(tiff, list, number)
		local value = tag and not all.taken_tags[tag] and exif_tags.value(tiff, list, tag)
		if value and value ~= "" then return value end
	end
	return nil
end
--: is_function(exif_value, { All, String, Number }, { Optional(String) })
local function xmp_value(all, name)
	--: is(all, All); is(name, String)
	for _, one in ipairs(all.xmps) do
		local value = xmps.find(one, name)
		if value then return value end
	end
	return nil
end
--: is_function(xmp_value, { All, String }, { Optional(String) })
local function iptc_value(all, number)
	--: is(all, All); is(number, Number)
	for _, one in ipairs(all.iptcs) do
		local list = one[number]
		if list then return table.concat(list, ", ") end
	end
	return nil
end
--: is_function(iptc_value, { All, Number }, { Optional(String) })

local function degrees(value, positive, negative)
	--: is(value, Number); is(positive, String); is(negative, String)
	return (("%.6f"):format(math.abs(value)):gsub("0+$", ""):gsub("%.$", "")) .. "° " .. (value < 0 and negative or positive)
end
--: is_function(degrees, { Number, String, String }, { String })

local function coordinate(all, ref, number, name)
	--: is(all, All); is(ref, Number); is(number, Number); is(name, String)
	for _, tiff in ipairs(all.tiffs) do
		local tag, side = tiffs.find(tiff, "GPS", number), tiffs.find(tiff, "GPS", ref)
		local v = tag and tiffs.numbers(tiff, tag) or {} --: is(v, List(Number))
		local letter = side and tiffs.text(tiff, side):sub(1, 1):upper() or ""
		if #v == 3 then return ((v[1] or 0) + (v[2] or 0) / 60 + (v[3] or 0) / 3600) * ((letter == "S" or letter == "W") and -1 or 1) end
	end
	-- "48,51.504N" or "48,51,30N"
	local d, m, s, letter = (xmp_value(all, name) or ""):match("^(%d+),([%d%.]+),?([%d%.]*)([NSEW])$")
	if not d then return nil end
	return ((tonumber(d) or 0) + (tonumber(m) or 0) / 60 + (tonumber(s) or 0) / 3600) * ((letter == "S" or letter == "W") and -1 or 1)
end
--: is_function(coordinate, { All, Number, Number, String }, { Optional(Number) })

local function join(list, between)
	--: is(list, List(Optional(String))); is(between, String)
	local out = {} --: is(out, List(String))
	for i = 1, 8 do
		local one = list[i]
		if one and one ~= "" then out[#out + 1] = one end
	end
	return table.concat(out, between)
end
--: is_function(join, { List(Optional(String)), String }, { String })

local function read_summary(all)
	--: is(all, All)
	local out = {} --: is(out, List(Entry))
	local function add(name, what, value)
		--: is(name, String); is(what, String); is(value, Optional(String))
		if not value or not value:find("%S") then return end
		entries.add(out, name, value)
		says(all, what)
	end
	--: is_function(add, { String, String, Optional(String) }, {})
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
	for _, pair in ipairs({ { "description", "Title" }, { "description", "Description" }, { "keywords", "Keywords" }, { "camera", "Camera" }, { "lens", "Lens" }, { "author", "Author" }, { "software", "Software" } }) do find_by(all, pair[1] or "", entries.text_of(out, pair[2] or "")) end
	local clock = exif_tags.clock(xmp_value(all, "exif:DateTimeOriginal") or xmp_value(all, "photoshop:DateCreated") or "")
	for _, tiff in ipairs(all.tiffs) do
		local tag = tiffs.find(tiff, "Exif", 36867)
		clock = tag and exif_tags.clock(tiffs.text(tiff, tag)) or clock
	end
	if clock then all.properties[#all.properties + 1] = { is = "time", name = "taken_at", unix_seconds = clock } end
end
--: is_function(read_summary, { All }, {})

-- Tags that lead to other lists, and those that have a section of their own.
local ELSEWHERE = { [34665] = true, [34853] = true, [40965] = true, [330] = true, [700] = true, [33723] = true, [34377] = true, [34675] = true } --: is(ELSEWHERE, Set(Number))
local HEAD_TAGS = { [271] = "camera", [272] = "camera", [37500] = "camera", [42033] = "camera", [42032] = "camera", [36867] = "date taken", [306] = "date changed" } --: is(HEAD_TAGS, Map(Number, String))

local function read_exif(all)
	--: is(all, All)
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
--: is_function(read_exif, { All }, {})

local function read_rest(all)
	--: is(all, All)
	for _, one in ipairs(all.xmps) do section(all, "XMP", xmps.entries(one)) end
	for _, one in ipairs(all.iptcs) do section(all, "IPTC", iptc.entries(one)) end
	local texts, others = {}, {} --: is(texts, List(Entry)); is(others, List(Entry))
	for _, one in ipairs(all.found.blocks) do
		if one.kind == "xmp" then says(all, "XMP")
		elseif one.kind == "iptc" then says(all, "IPTC")
		elseif one.kind == "icc" then section(all, "Color profile", { entries.text("Name", icc.name(one.bytes) or "Unknown"), entries.text("Size", kilobytes(one.size)) })
		elseif one.kind == "other" then
			others[#others + 1] = entries.text(one.name, kilobytes(one.size))
			says(all, one.name:find("^Thumbnail") and "thumbnail" or one.name:find("C2PA", 1, true) and "Content Credentials" or one.name:find("^Data after") and "data after the image" or "other data")
		elseif one.kind == "text" and not all.taken[one.name] then
			texts[#texts + 1] = entries.value(one.name, one.bytes)
			says(all, one.name == "Comment" and "comment" or "text")
		end
	end
	section(all, "Text", texts)
	section(all, "Other data", others)
end
--: is_function(read_rest, { All }, {})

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
	local all = { found = found, hidden = hidden, size = size, tiffs = {}, xmps = {}, iptcs = {}, fields = {}, taken = {}, taken_tags = {}, contents = {}, sections = {}, properties = {} } --: is(all, All)
	for _, one in ipairs(found.blocks) do
		if one.kind == "text" then all.fields[one.name] = all.fields[one.name] or one.bytes
		elseif one.kind == "exif" then
			founds.attempt_part(found, one.name, function()
				local tiff = tiffs.open(one.bytes, found.format == "TIFF")
				all.tiffs[#all.tiffs + 1] = tiff
				for _, why in ipairs(tiff.problems) do founds.fail(found, one.name, why) end
			end)
		elseif one.kind == "xmp" then founds.attempt_part(found, one.name, function() all.xmps[#all.xmps + 1] = xmps.read(one.bytes) end)
		elseif one.kind == "iptc" then founds.attempt_part(found, one.name, function() all.iptcs[#all.iptcs + 1] = iptc.read(one.bytes) end) end
	end
	for _, reader in ipairs(readers) do founds.attempt_part(found, reader.name, function() reader.read(all) end) end
	local problems, file = {}, {} --: is(problems, List(Entry)); is(file, List(Entry))
	for i, one in ipairs(found.problems) do problems[i] = entries.text(one.what, one.why) end
	section(all, "Not read", problems)
	entries.add(file, "Format", found.format)
	local width, height = found.width, found.height
	if width and height then
		entries.add(file, "Dimensions", width .. " × " .. height)
		all.properties[#all.properties + 1] = { is = "number", name = "width_px", number = width }
		all.properties[#all.properties + 1] = { is = "number", name = "height_px", number = height }
	end
	if found.bits then entries.add(file, "Bits per color", tostring(found.bits)) end
	entries.add(file, "Size", kilobytes(size))
	section(all, "File", file)
	return { sections = all.sections, contents = all.contents, properties = all.properties }
end
--: is_function(M.interpret, { founds.Found, Optional(stealth.Hidden), Number }, { Meaning })

return M
