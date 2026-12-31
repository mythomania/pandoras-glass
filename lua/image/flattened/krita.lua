-- What a Krita document (.kra, .krz) says about itself: maindoc.xml has the image and its layers, documentinfo.xml who made it and when.
-- The names are those of Krita's plugins/impex/libkra/kis_kra_tags.h and libs/pigment/KoColorModelStandardIds.cpp.
--
--   krita.read_facts(texts) -> a Facts of image.flattened. texts: the content of each entry that is there, by its path
local entries = require("image.metadata.entries")
local exif_tags = require("image.metadata.exif_tags")
local property = require("search.property")
local xml = require("net.xml")

local M = {}

--: local Entry = entries.MetadataEntry
--: local Element = xml.Element
--: Facts = { width = Optional(Number), height = Optional(Number), sections = List(Entry), properties = List(property.Property), problems = List(String) }

-- More layers than this aren't listed.
M.MOST_LAYERS = 10000

local KINDS = { paintlayer = "Paint layer", grouplayer = "Group layer", adjustmentlayer = "Filter layer", generatorlayer = "Fill layer", clonelayer = "Clone layer", shapelayer = "Vector layer", filelayer = "File layer",
	referenceimages = "Reference images", transparencymask = "Transparency mask", filtermask = "Filter mask", transformmask = "Transform mask", selectionmask = "Selection mask", colorizemask = "Colorize mask" } --: is(KINDS, Map(String, String))
-- The ids of the color spaces begin with their model. Longer ones first, as "GRAYA" begins with "GRAY".
local MODELS = { { "YCBCRA", "YCbCr/Alpha" }, { "YCBCR", "YCbCr/Alpha" }, { "CMYKA", "CMYK/Alpha" }, { "GRAYA", "Grayscale/Alpha" }, { "CMYK", "CMYK/Alpha" }, { "RGBA", "RGB/Alpha" }, { "LABA", "L*a*b*/Alpha" }, { "XYZA", "XYZ/Alpha" }, { "GRAY", "Grayscale" } } --: is(MODELS, List(List(String)))
local DEPTHS = { F16 = "16-bit float", F32 = "32-bit float", F64 = "64-bit float", U16 = "16-bit integer", ["16"] = "16-bit integer", U8 = "8-bit integer", ["8"] = "8-bit integer" } --: is(DEPTHS, Map(String, String))

-- "RGBAF16" -> "RGB/Alpha", "16-bit float". Without a depth in it, an id is of 8 bits, but for "LABA", which is of 16.
function M.name_color_space(id)
	--: is(id, String)
	--: returns(Optional(String), Optional(String))
	local upper = id:upper()
	for _, one in ipairs(MODELS) do
		local begins, model = one[1] or "", one[2] or ""
		if upper:sub(1, #begins) == begins then
			local rest = upper:sub(#begins + 1)
			local depth = rest == "" and (begins == "LABA" and "16-bit integer" or "8-bit integer") or DEPTHS[rest]
			if depth then return model, depth end
		end
	end
	return nil, nil
end

-- "2024-07-04T18:30:05" as other metadata writes a time.
function M.format_time(text)
	--: is(text, String)
	--: returns(String)
	local year, month, day, clock = text:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)[T ](%d%d:%d%d:%d%d)")
	if not year or not month or not day or not clock then return text end
	return exif_tags.format_exif_date(year .. ":" .. month .. ":" .. day .. " " .. clock)
end

local function format_duration(seconds)
	--: is(seconds, Number)
	--: returns(String)
	local hours, minutes = math.floor(seconds / 3600), math.floor(seconds % 3600 / 60)
	if hours > 0 then return hours .. " h " .. minutes .. " min" end
	if minutes > 0 then return minutes .. " min" end
	return math.floor(seconds) .. " s"
end

-- "Paint layer · visible · 100% · normal". opacity: 0 to 1, or nil if the file doesn't say it.
function M.describe(kind, is_visible, opacity, blend)
	--: is(kind, String); is(is_visible, Boolean); is(opacity, Optional(Number)); is(blend, Optional(String))
	--: returns(String)
	local parts = { kind, is_visible and "visible" or "hidden" } --: is(parts, List(String))
	if opacity then parts[#parts + 1] = math.floor(math.max(0, math.min(1, opacity)) * 100 + 0.5) .. "%" end
	if blend and blend ~= "" then parts[#parts + 1] = blend end
	return table.concat(parts, " · ")
end

--: Count = { left = Number, more = Number }

-- The layers in `element`, and under each its masks and the layers in it, as they are in the file: the first one is on top.
local function list_layers(element, count)
	--: is(element, Element); is(count, Count)
	--: returns(List(Entry))
	local out = {} --: is(out, List(Entry))
	for _, holder in ipairs({ "layers", "masks" }) do
		local list = xml.child(element, holder, nil)
		for _, one in ipairs(list and xml.children(list, nil, nil) or {}) do
			if count.left <= 0 then
				count.more = count.more + 1
				continue
			end
			count.left = count.left - 1
			local own = one.attributes
			local name, kind = own.name or "", own.nodetype or ""
			local opacity = tonumber(own.opacity or "")
			local blend = own.passthrough == "1" and "pass through" or own.compositeop
			-- A mask has no blend mode and no opacity of its own.
			local line = M.describe(KINDS[kind] or kind, own.visible ~= "0", holder == "layers" and opacity and opacity / 255 or nil, holder == "layers" and blend or nil)
			local inside = list_layers(one, count)
			if name == "" then name = "(unnamed)" end
			if #inside == 0 then
				out[#out + 1] = entries.create_text_entry(name, line)
			else
				table.insert(inside, 1, entries.create_text_entry(KINDS[kind] or kind, line:match(" · (.*)$") or ""))
				out[#out + 1] = entries.create_group_entry(name, inside)
			end
		end
	end
	return out
end

-- The text of each element in `element` that has some, by its name.
local function collect_texts(element)
	--: is(element, Optional(Element))
	--: returns(Map(String, String))
	local out = {} --: is(out, Map(String, String))
	for _, one in ipairs(element and xml.children(element, nil, nil) or {}) do
		local said = xml.text(one):gsub("^%s+", ""):gsub("%s+$", "")
		if said ~= "" and not out[one.name] then out[one.name] = said end
	end
	return out
end

function M.read_facts(texts)
	--: is(texts, Map(String, String))
	--: returns(Facts)
	local facts = { width = nil, height = nil, sections = {}, properties = {}, problems = {} } --: is(facts, Facts)
	local function add_property(name, text)
		--: is(name, String); is(text, Optional(String))
		--: returns()
		if text and text ~= "" then facts.properties[#facts.properties + 1] = { discriminator = "text", name = name, text = text } end
	end
	local main = texts["maindoc.xml"]
	local doc, why = nil, nil --: is(doc, Optional(Element)); is(why, Optional(String))
	if main then doc, why = xml.read(main) end
	local image = doc and doc.name == "DOC" and xml.child(doc, "IMAGE", nil) or nil
	local about_image, layers = {}, {} --: is(about_image, List(Entry)); is(layers, List(Entry))
	if not main then facts.problems[1] = "there is no maindoc.xml in the file" elseif not image then facts.problems[1] = "maindoc.xml can't be read: " .. (why or "it has no image") end
	if doc and image then
		local own = image.attributes
		local width, height = tonumber(own.width or ""), tonumber(own.height or "")
		if width and height and width >= 1 and height >= 1 and width % 1 == 0 and height % 1 == 0 and width < 2 ^ 31 and height < 2 ^ 31 then
			facts.width, facts.height = width, height
		end
		-- Pixels per inch (kis_kra_saver.cpp writes the resolution in points times 72).
		local across, down = tonumber(own["x-res"] or ""), tonumber(own["y-res"] or "")
		if across and down and across > 0 and down > 0 then
			local function round(value)
				--: is(value, Number)
				--: returns(String, Number)
				return ("%.2f"):format(value):gsub("%.?0+$", "")
			end
			entries.add_text(about_image, "Resolution", (across == down and round(across) or round(across) .. " × " .. round(down)) .. " ppi")
		end
		local space = own.colorspacename or ""
		local model, depth = M.name_color_space(space)
		entries.add_text(about_image, "Color model", model or space)
		entries.add_text(about_image, "Bit depth", depth)
		entries.add_text(about_image, "Color profile", own.profile)
		entries.add_text(about_image, "Description", own.description)
		local editor, version = doc.attributes.editor or "", doc.attributes.kritaVersion or ""
		local software = editor .. (editor ~= "" and version ~= "" and " " or "") .. version
		entries.add_text(about_image, "Software", software)
		add_property("software", software)
		local count = { left = M.MOST_LAYERS, more = 0 } --: is(count, Count)
		layers = list_layers(image, count)
		if count.more > 0 then facts.problems[#facts.problems + 1] = count.more .. " more layers aren't listed" end
	end
	local about = {} --: is(about, List(Entry))
	local info = texts["documentinfo.xml"]
	local info_top, trouble = nil, nil --: is(info_top, Optional(Element)); is(trouble, Optional(String))
	if info then info_top, trouble = xml.read(info) end
	if info and not info_top then facts.problems[#facts.problems + 1] = "documentinfo.xml can't be read: " .. (trouble or "") end
	if info_top then
		local said, author = collect_texts(xml.child(info_top, "about", nil)), collect_texts(xml.child(info_top, "author", nil))
		local name = author["full-name"] or ((author["creator-first-name"] or "") .. " " .. (author["creator-last-name"] or "")):gsub("^%s+", ""):gsub("%s+$", "")
		local seconds, created, changed = tonumber(said["editing-time"] or ""), said["creation-date"], said.date
		entries.add_text(about, "Title", said.title)
		entries.add_text(about, "Subject", said.subject)
		entries.add_text(about, "Description", said.abstract or said.description)
		entries.add_text(about, "Keywords", said.keyword)
		entries.add_text(about, "Author", name)
		entries.add_text(about, "First author", said["initial-creator"] ~= name and said["initial-creator"] or nil)
		entries.add_text(about, "Created", created and M.format_time(created))
		entries.add_text(about, "Modified", changed and M.format_time(changed))
		entries.add_text(about, "Editing time", seconds and seconds > 0 and format_duration(seconds) or nil)
		entries.add_text(about, "Revisions", said["editing-cycles"])
		entries.add_text(about, "License", said.license)
		add_property("description", said.title)
		add_property("description", said.abstract or said.description)
		add_property("keywords", said.keyword)
		add_property("author", name)
	end
	if #about > 0 then facts.sections[#facts.sections + 1] = entries.create_group_entry("Document", about) end
	if #about_image > 0 then facts.sections[#facts.sections + 1] = entries.create_group_entry("Image", about_image) end
	if #layers > 0 then facts.sections[#facts.sections + 1] = entries.create_group_entry("Layers", layers) end
	return facts
end

return M
