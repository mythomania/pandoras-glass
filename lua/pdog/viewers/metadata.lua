-- Shows the metadata of an image or a font as a tree. It's converted to JSON, which the Way for data files displays (docs/metadata.md).
--
--   metadata({ reading, read_font, data, set }) -> a Way. reading: image.metadata.image_metadata's. read_font: of font.font_metadata; nil: fonts aren't read here. data: pdog.viewers.data's Way
--     set(thing) -> the properties that people set on it (search.editable_properties), which are the first section, "Properties"; nil: they aren't shown
local as_document = require("character_cards.markdown_from_card")
local cards = require("character_cards.card")
local entries = require("image.metadata.entries")
local font_metadata = require("font.font_metadata")
local interpreting = require("image.metadata.interpreting")
local json = require("web.json")
local kinds = require("files.file_categories")
local property_kind = require("search.property_type")
local settable = require("search.editable_properties")
local readings = require("image.metadata.image_metadata")
local recognized = require("pdog.content_detection")
local results = require("results")
local thing = require("pdog.resource")
local way = require("pdog.viewer")

--: local Entry = entries.MetadataEntry
--: Options = { reading = readings.MetadataReader, read_font = Optional(font_metadata.ReadFontMetadata), data = way.Viewer, set = Optional(Function({ thing.Resource }, { settable.EditableProperties })) }
--: is_data_type(Options)

-- For files in a folder, whose content hasn't been read yet.
local ENDINGS = {} --: is(ENDINGS, Set(String))
for one in ("png apng jpg jpeg jpe jfif webp gif tif tiff heic heif avif kra krz ora"):gmatch("%S+") do ENDINGS[one] = true end

-- The section of a character card (image.metadata.interpreting), and those of its texts that the card's own view shows as documents (image.metadata.ai_generator_metadata' labels).
local CARD, GREETINGS, EXAMPLES = "Character card", "Alternate greetings", "Example messages"
local CARD_TEXTS = {} --: is(CARD_TEXTS, Set(String))
for _, one in ipairs({ "Description", "Personality", "Scenario", "First message", "System prompt", "Post-history instructions", "Creator's notes", "Group only greetings" }) do CARD_TEXTS[one] = true end

-- The section of what people set.
local SET = "Properties"
-- About as many as the window has room for.
local LINES = 22

-- The sections to expand at first: always the most common ones, with their children, or the first one if there are none of these; then others, as long as there's room for all their lines.
local function expanded(sections)
	--: is(sections, List(Entry))
	--: returns(List(json.Json))
	local out, is_common, left, has_any = {}, {}, LINES - #sections, false --: is(out, List(json.Json)); is(is_common, Set(String))
	for _, name in ipairs(interpreting.INITIALLY_OPEN_SECTIONS) do is_common[name] = true end
	for _, one in ipairs(sections) do
		if not is_common[one.name] then continue end
		has_any = true
		for _, name in ipairs({ "", "/Settings", "/Character 1", "/Character 2" }) do out[#out + 1] = "/0/" .. one.name .. name end
		left = left - #(one.child_entries or {})
	end
	for _, one in ipairs(sections) do
		local count = #(one.child_entries or {})
		if is_common[one.name] or has_any and count > left then continue end
		has_any, left = true, left - count
		out[#out + 1] = "/0/" .. one.name
	end
	return out
end

-- Of a font: what is short.
local function opened_of(sections)
	--: is(sections, List(Entry))
	--: returns(List(json.Json))
	local out = {} --: is(out, List(json.Json))
	for _, one in ipairs(sections) do if one.child_entries then out[#out + 1] = "/0/" .. one.name end end
	return out
end

return function(o)
	--: is(o, Options)
	local function open(around, told)
		--: is(around, way.ViewerContext); is(told, Function({ Optional(way.View) }, {}))
		--: returns()
		local read_font = kinds.category_id_from_file_name(around.resource.name) == "font" and o.read_font or nil
		around.begins(function(begins)
			if begins.discriminator ~= "done" or not read_font and not recognized.is(begins.value, "picture") then return told(nil) end
			local sections = {} --: is(sections, List(Entry))
			-- A long text of a card as the document that the card's own view has for it, with the length that view says.
			local function render(names, text)
				--: is(names, List(String)); is(text, String)
				--: returns(Optional(way.Rendered))
				local label = names[2]
				if names[1] ~= CARD or not label or not (CARD_TEXTS[label] or label == GREETINGS or label == EXAMPLES) or #names ~= ((label == GREETINGS or label == "Group only greetings") and 3 or 2) then return nil end
				if not as_document.is_long(text) then return nil end
				local card = nil --: is(card, Optional(List(Entry)))
				for _, one in ipairs(sections) do if one.name == CARD then card = one.child_entries end end
				local front = as_document.front_for(card and (entries.find_text(card, "Nickname") or entries.find_text(card, "Name")) or "") .. "\n\n"
				local own = (text:gsub("\r\n?", "\n"))
				if label == EXAMPLES then
					local said, count = as_document.examples(own)
					return { content = front .. said, format = "chat_markdown", summary = as_document.format_count(count, "exchange", "exchanges") }
				end
				return { content = front .. own, format = "chat_markdown", summary = as_document.format_count(cards.count_words(own), "word", "words") }
			end
			local has_set = false
			-- Tells the sections, after the one of what people set, where each name is one line with all that it has.
			local function tell(all, hear)
				--: is(all, List(Entry)); is(hear, results.ResultCallback(String))
				--: returns()
				local set = o.set
				if not set then
					sections = all
					return hear(results.success(entries.serialize_entries(all)))
				end
				set(around.resource).list_properties(function(listed)
					local names, said = {}, {} --: is(names, List(String)); is(said, Map(String, String))
					for _, one in ipairs(listed.discriminator == "done" and listed.value or {}) do
						local before = said[one.name]
						if not before then names[#names + 1] = one.name end
						said[one.name] = (before and before .. ", " or "") .. property_kind.display_text_from_property(one)
					end
					local own, with = {}, {} --: is(own, List(Entry)); is(with, List(Entry))
					for i, name in ipairs(names) do own[i] = entries.create_text_entry(name, said[name] or "") end
					has_set = #own > 0
					if has_set then with[1] = entries.create_group_entry(SET, own) end
					for _, one in ipairs(all) do with[#with + 1] = one end
					sections = with
					hear(results.success(entries.serialize_entries(with)))
				end)
			end
			local function read_with(read, hear)
				--: is(read, Function({ results.ResultCallback(String) }, {})); is(hear, results.ResultCallback(String))
				--: returns()
				if read_font then
					return read_font(around.get_address(), function(all, why)
						if not all then return hear(results.failed("Can't read this font: " .. (why or "it can't be read") .. ".")) end
						tell(all, hear)
					end)
				end
				read(function(content)
					if content.discriminator ~= "done" then return hear(content) end
					o.reading.read_metadata(content.value, function(found) tell(found.sections, hear) end)
				end)
			end
			read_with(around.read, function(first)
				if first.discriminator ~= "done" then return told(nil) end
				local text = first.value
				local saved = around.saved_state --: is(saved, Optional(json.Json))
				if saved == nil then
					local open = read_font and opened_of(sections) or expanded(sections)
					if has_set and not read_font then open[#open + 1] = "/0/" .. SET end
					saved = { discriminator = "object", fields = { as = "tree", open = { discriminator = "list", items = open } } }
				end
				local function part_of(one)
					--: is(one, thing.Resource)
					--: returns(thing.Resource)
					return { address = one.address, versioned_address = one.versioned_address, type_name = one.type_name, name = one.name .. ".json", value = {}, can = {} }
				end
				local derived = { is_draft = false, is_derived = true, render = render, timers = around.timers, tried_background = around.tried_background, click = around.click, drag_of = around.drag_of, refuse = around.refuse, clock = around.clock, opens = around.opens, link_to = around.link_to, frame = around.frame, applied = nil, resource = part_of(around.resource), viewed_part = part_of(around.viewed_part), saved_state = saved, resource_client = around.resource_client, types = around.types, person = around.person, kept = around.kept, now_ms = around.now_ms,
					log = around.log, show_message = around.show_message, begins = function(hear) hear(results.success(text:sub(1, way.BEGINS))) end, read = function(hear) hear(results.success(text)) end, read_again = function(hear) read_with(around.read_again, hear) end,
					replace = function(_, hear) hear(results.failed("Metadata can't be edited.")) end, note = around.note, label = around.label, key = around.key, sign = around.sign, get_address = around.get_address, follow = around.follow, add = around.add, put_in_trash = around.put_in_trash, get_theme = around.get_theme, small = around.small, small_again = around.small_again,
					did = around.did, on_state_changed = around.on_state_changed, copy = around.copy, copied = around.copied, edited = around.edited, run = around.run } --: is(derived, way.ViewerContext)
				o.data.open(derived, told)
			end)
		end)
	end
	local own = { id = "metadata", supported_type_name = "files.file.File", open = open, on_demand_options = { action = "show_metadata", control = "info", fits = function(name, shown_by)
		return shown_by == "picture" or o.read_font ~= nil and kinds.category_id_from_file_name(name) == "font" and (shown_by == "font" or shown_by == nil) or shown_by == nil and ENDINGS[(name:match("%.([^.]+)$") or ""):lower()] == true
	end, title = function(name) return "Metadata of " .. name end } } --: is(own, way.Viewer)
	return own
end
