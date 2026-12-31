-- What an OpenRaster file (.ora) says about itself in stack.xml (the Layer Stack Specification, openraster.org/baseline/layer-stack-spec.html): its size, its resolution and its layers.
--
--   openraster.read_facts(texts) -> a Facts of image.flattened. texts: the content of each entry that is there, by its path
local entries = require("image.metadata.entries")
local krita = require("image.flattened.krita")
local xml = require("net.xml")

local M = {}

--: local Entry = entries.MetadataEntry
--: local Element = xml.Element

-- The first element of a stack is the uppermost layer. What the file leaves out has the specification's default.
local function list_layers(stack, count)
	--: is(stack, Element); is(count, krita.Count)
	--: returns(List(Entry))
	local out = {} --: is(out, List(Entry))
	for _, element in ipairs(xml.children(stack, nil, nil)) do
		if element.name ~= "layer" and element.name ~= "stack" then continue end
		if count.left <= 0 then
			count.more = count.more + 1
			continue
		end
		count.left = count.left - 1
		local own = element.attributes
		local name, kind = own.name or "", element.name == "stack" and "Group" or "Layer"
		local rest = krita.describe("", own.visibility ~= "hidden", tonumber(own.opacity or "") or 1, own["composite-op"] or "svg:src-over"):sub(#" · " + 1)
		if name == "" then name = "(unnamed)" end
		if element.name == "layer" then
			out[#out + 1] = entries.create_text_entry(name, kind .. " · " .. rest)
		else
			local inside = list_layers(element, count)
			table.insert(inside, 1, entries.create_text_entry(kind, rest))
			out[#out + 1] = entries.create_group_entry(name, inside)
		end
	end
	return out
end

function M.read_facts(texts)
	--: is(texts, Map(String, String))
	--: returns(krita.Facts)
	local facts = { width = nil, height = nil, sections = {}, properties = {}, problems = {} } --: is(facts, krita.Facts)
	local stack_xml = texts["stack.xml"]
	local image, why = nil, nil --: is(image, Optional(Element)); is(why, Optional(String))
	if stack_xml then image, why = xml.read(stack_xml) end
	if image and image.name ~= "image" then image = nil end
	if not stack_xml then facts.problems[1] = "there is no stack.xml in the file" elseif not image then facts.problems[1] = "stack.xml can't be read: " .. (why or "it has no image") end
	if not image then return facts end
	local own, about = image.attributes, {} --: is(about, List(Entry))
	local width, height = tonumber(own.w or ""), tonumber(own.h or "")
	if width and height and width >= 1 and height >= 1 and width % 1 == 0 and height % 1 == 0 and width < 2 ^ 31 and height < 2 ^ 31 then
		facts.width, facts.height = width, height
	end
	-- Pixels per inch, 72 if the file doesn't say.
	local across, down = tonumber(own.xres or "") or 72, tonumber(own.yres or "") or 72
	if across >= 1 and down >= 1 then entries.add_text(about, "Resolution", (across == down and tostring(across) or across .. " × " .. down) .. " ppi") end
	entries.add_text(about, "OpenRaster version", own.version)
	if #about > 0 then facts.sections[1] = entries.create_group_entry("Image", about) end
	local count = { left = krita.MOST_LAYERS, more = 0 } --: is(count, krita.Count)
	local top = xml.child(image, "stack", nil)
	local layers = top and list_layers(top, count) or {}
	if #layers > 0 then facts.sections[#facts.sections + 1] = entries.create_group_entry("Layers", layers) end
	if count.more > 0 then facts.problems[#facts.problems + 1] = count.more .. " more layers aren't listed" end
	return facts
end

return M
