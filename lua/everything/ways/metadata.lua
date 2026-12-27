-- Shows the metadata of an image or a font as a tree. It's converted to JSON, which the Way for data files displays (docs/metadata.md).
--
--   metadata({ reading, read_font, data, set }) -> a Way. reading: picture.metadata.reading's. read_font: of font.metadata; nil: fonts aren't read here. data: everything.ways.data's Way
--     set(thing) -> the properties that people set on it (finding.settable), which are the first section, "Properties"; nil: they aren't shown
local as_document = require("character_cards.as_document")
local cards = require("character_cards.card")
local entries = require("picture.metadata.entries")
local font_metadata = require("font.metadata")
local interpreting = require("picture.metadata.interpreting")
local json = require("web.json")
local kinds = require("files.kinds")
local property_kind = require("finding.property_kind")
local settable = require("finding.settable")
local readings = require("picture.metadata.reading")
local recognized = require("everything.recognized")
local results = require("results")
local thing = require("everything.thing")
local way = require("everything.way")

--: local Entry = entries.Entry
--: Options = { reading = readings.Reading, read_font = Optional(font_metadata.Read), data = way.Way, set = Optional(Function({ thing.Thing }, { settable.Settable })) }

-- For files in a folder, whose content hasn't been read yet.
local ENDINGS = {} --: is(ENDINGS, Set(String))
for one in ("png apng jpg jpeg jpe jfif webp gif tif tiff heic heif avif kra krz ora"):gmatch("%S+") do ENDINGS[one] = true end

-- The section of a character card (picture.metadata.interpreting), and those of its texts that the card's own view shows as documents (picture.metadata.generators' labels).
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
	local out, is_common, left, has_any = {}, {}, LINES - #sections, false --: is(out, List(json.Json)); is(is_common, Set(String))
	for _, name in ipairs(interpreting.MOST_COMMON) do is_common[name] = true end
	for _, one in ipairs(sections) do
		if not is_common[one.name] then continue end
		has_any = true
		for _, name in ipairs({ "", "/Settings", "/Character 1", "/Character 2" }) do out[#out + 1] = "/0/" .. one.name .. name end
		left = left - #(one.entries or {})
	end
	for _, one in ipairs(sections) do
		local count = #(one.entries or {})
		if is_common[one.name] or has_any and count > left then continue end
		has_any, left = true, left - count
		out[#out + 1] = "/0/" .. one.name
	end
	return out
end
--: is_function(expanded, { List(Entry) }, { List(json.Json) })

-- Of a font: what is short.
local function opened_of(sections)
	--: is(sections, List(Entry))
	local out = {} --: is(out, List(json.Json))
	for _, one in ipairs(sections) do if one.entries then out[#out + 1] = "/0/" .. one.name end end
	return out
end
--: is_function(opened_of, { List(Entry) }, { List(json.Json) })

return function(o)
	--: is(o, Options)
	local function open(around, told)
		--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
		local read_font = kinds.of(around.thing.name) == "font" and o.read_font or nil
		around.begins(function(begins)
			if begins.is ~= "done" or not read_font and not recognized.is(begins.value, "picture") then return told(nil) end
			local sections = {} --: is(sections, List(Entry))
			-- A long text of a card as the document that the card's own view has for it, with the length that view says.
			local function render(names, text)
				--: is(names, List(String)); is(text, String)
				local label = names[2]
				if names[1] ~= CARD or not label or not (CARD_TEXTS[label] or label == GREETINGS or label == EXAMPLES) or #names ~= ((label == GREETINGS or label == "Group only greetings") and 3 or 2) then return nil end
				if not as_document.is_long(text) then return nil end
				local card = nil --: is(card, Optional(List(Entry)))
				for _, one in ipairs(sections) do if one.name == CARD then card = one.entries end end
				local front = as_document.front_for(card and (entries.text_of(card, "Nickname") or entries.text_of(card, "Name")) or "") .. "\n\n"
				local own = (text:gsub("\r\n?", "\n"))
				if label == EXAMPLES then
					local said, count = as_document.examples(own)
					return { content = front .. said, format = "chat_markdown", summary = as_document.counted(count, "exchange", "exchanges") }
				end
				return { content = front .. own, format = "chat_markdown", summary = as_document.counted(cards.words(own), "word", "words") }
			end
			--: is_function(render, { List(String), String }, { Optional(way.Rendered) })
			local has_set = false
			-- Tells the sections, after the one of what people set, where each name is one line with all that it has.
			local function tell(all, hear)
				--: is(all, List(Entry)); is(hear, results.Told(String))
				local set = o.set
				if not set then
					sections = all
					return hear(results.done(entries.write(all)))
				end
				set(around.thing).list(function(listed)
					local names, said = {}, {} --: is(names, List(String)); is(said, Map(String, String))
					for _, one in ipairs(listed.is == "done" and listed.value or {}) do
						local before = said[one.name]
						if not before then names[#names + 1] = one.name end
						said[one.name] = (before and before .. ", " or "") .. property_kind.said(one)
					end
					local own, with = {}, {} --: is(own, List(Entry)); is(with, List(Entry))
					for i, name in ipairs(names) do own[i] = entries.text(name, said[name] or "") end
					has_set = #own > 0
					if has_set then with[1] = entries.group(SET, own) end
					for _, one in ipairs(all) do with[#with + 1] = one end
					sections = with
					hear(results.done(entries.write(with)))
				end)
			end
			--: is_function(tell, { List(Entry), results.Told(String) }, {})
			local function read_with(read, hear)
				--: is(read, Function({ results.Told(String) }, {})); is(hear, results.Told(String))
				if read_font then
					return read_font(around.at(), function(all, why)
						if not all then return hear(results.failed("Can't read this font: " .. (why or "it can't be read") .. ".")) end
						tell(all, hear)
					end)
				end
				read(function(content)
					if content.is ~= "done" then return hear(content) end
					o.reading.read(content.value, function(found) tell(found.sections, hear) end)
				end)
			end
			--: is_function(read_with, { Function({ results.Told(String) }, {}), results.Told(String) }, {})
			read_with(around.read, function(first)
				if first.is ~= "done" then return told(nil) end
				local text = first.value
				local saved = around.saved --: is(saved, Optional(json.Json))
				if saved == nil then
					local open = read_font and opened_of(sections) or expanded(sections)
					if has_set and not read_font then open[#open + 1] = "/0/" .. SET end
					saved = { is = "object", fields = { as = "tree", open = { is = "list", items = open } } }
				end
				local function part_of(one)
					--: is(one, thing.Thing)
					return { at = one.at, seen = one.seen, type = one.type, name = one.name .. ".json", value = {}, can = {} }
				end
				--: is_function(part_of, { thing.Thing }, { thing.Thing })
				local derived = { is_draft = false, is_derived = true, render = render, timers = around.timers, tried_background = around.tried_background, click = around.click, drag_of = around.drag_of, refuse = around.refuse, clock = around.clock, opens = around.opens, link_to = around.link_to, frame = around.frame, applied = nil, thing = part_of(around.thing), part = part_of(around.part), saved = saved, reach = around.reach, types = around.types, person = around.person, kept = around.kept, now_ms = around.now_ms,
					log = around.log, say = around.say, begins = function(hear) hear(results.done(text:sub(1, way.BEGINS))) end, read = function(hear) hear(results.done(text)) end, read_again = function(hear) read_with(around.read_again, hear) end,
					replace = function(_, hear) hear(results.failed("Metadata can't be edited.")) end, note = around.note, label = around.label, key = around.key, sign = around.sign, at = around.at, follow = around.follow, add = around.add, put_in_trash = around.put_in_trash, seen = around.seen, small = around.small, small_again = around.small_again,
					did = around.did, keep = around.keep, copy = around.copy, copied = around.copied, edited = around.edited, run = around.run } --: is(derived, way.Around)
				o.data.open(derived, told)
			end)
		end)
	end
	--: is_function(open, { way.Around, Function({ Optional(way.View) }, {}) }, {})
	local own = { id = "metadata", shows = "files.file.File", open = open, asked = { action = "show_metadata", control = "info", fits = function(name, shown_by)
		return shown_by == "picture" or o.read_font ~= nil and kinds.of(name) == "font" and (shown_by == "font" or shown_by == nil) or shown_by == nil and ENDINGS[(name:match("%.([^.]+)$") or ""):lower()] == true
	end, title = function(name) return "Metadata of " .. name end } } --: is(own, way.Way)
	return own
end
