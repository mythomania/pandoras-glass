-- Shows a character card (character_cards.card) as a document: its texts become Markdown, which the Way for documents displays, as the Way for metadata hands JSON to the one for data.
--
--   card({ document, view_of }) -> { asked, first }: two Ways. document: everything.ways.document's Way. view_of("character_card"): "card" if files with a card open as one
--     asked: opens when the user asks to see a file as a card, in a window of its own
--     first: goes before the Ways for pictures and data, and takes a file with a card if view_of says so
local as_document = require("character_cards.as_document")
local cards = require("character_cards.card")
local recognized = require("everything.recognized")
local results = require("results")
local thing = require("everything.thing")
local way = require("everything.way")

--: Options = { document = way.Way, view_of = Function({ String }, { Optional(String) }) }
--: Ways = { asked = way.Way, first = way.Way }

-- For files in a folder, whose content hasn't been read yet.
local ENDINGS = { png = true, apng = true, json = true } --: is(ENDINGS, Set(String))

return function(o)
	--: is(o, Options)
	local function open_for(is_asked)
		--: is(is_asked, Boolean)
		return function(around, told)
			--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
			if not is_asked and o.view_of("character_card") ~= "card" then return told(nil) end
			around.begins(function(begins)
				if begins.is ~= "done" then return told(nil) end
				if not recognized.is(begins.value, "png") and not recognized.is(begins.value, "character_card") then
					if is_asked then around.refuse("Can't show “" .. around.thing.name .. "” as a card: no character card.") end
					return told(nil)
				end
				local function read_with(read, hear)
					--: is(read, Function({ results.Told(String) }, {})); is(hear, results.Told(String))
					read(function(content)
						if content.is ~= "done" then return hear(content) end
						local card, why = cards.read(content.value)
						if card then hear(results.done(as_document.markdown(card))) else hear(results.failed(why or "no character card")) end
					end)
				end
				--: is_function(read_with, { Function({ results.Told(String) }, {}), results.Told(String) }, {})
				read_with(around.read, function(first)
					if first.is ~= "done" then
						if is_asked then around.refuse("Can't show “" .. around.thing.name .. "” as a card: " .. results.why(first) .. ".") end
						return told(nil)
					end
					local text = first.value
					local function part_of(one)
						--: is(one, thing.Thing)
						return { at = one.at, seen = one.seen, type = one.type, name = one.name .. ".md", value = {}, can = {} }
					end
					--: is_function(part_of, { thing.Thing }, { thing.Thing })
					local derived = { is_draft = false, is_derived = true, format = "chat_markdown", timers = around.timers, click = around.click, drag_of = around.drag_of, refuse = around.refuse, clock = around.clock, opens = around.opens, link_to = around.link_to, frame = around.frame, applied = nil, thing = part_of(around.thing), part = part_of(around.part), saved = around.saved, reach = around.reach, types = around.types, person = around.person, kept = around.kept, now_ms = around.now_ms,
						log = around.log, say = around.say, begins = function(hear) hear(results.done(text:sub(1, way.BEGINS))) end, read = function(hear) hear(results.done(text)) end, read_again = function(hear) read_with(around.read_again, hear) end,
						replace = function(_, hear) hear(results.failed("A card shown as a document can't be edited.")) end, note = around.note, label = around.label, key = around.key, at = around.at, follow = around.follow, follow_link = around.follow_link, add = around.add, put_in_trash = around.put_in_trash, seen = around.seen, small = around.small, small_again = around.small_again,
						did = around.did, keep = around.keep, copy = around.copy, copied = around.copied, edited = around.edited, run = around.run } --: is(derived, way.Around)
					o.document.open(derived, told)
				end)
			end)
		end
	end
	--: is_function(open_for, { Boolean }, { Function({ way.Around, Function({ Optional(way.View) }, {}) }, {}) })
	local asked = { id = "card", shows = "files.file.File", open = open_for(true), asked = { action = "show_as_card", control = nil, fits = function(name, _, _, formats)
		if formats then return formats.character_card == true end
		return ENDINGS[(name:match("%.([^.]+)$") or ""):lower()] == true
	end, title = function(name) return "Character card of " .. name end } } --: is(asked, way.Way)
	local first = { id = "card", shows = "files.file.File", open = open_for(false) } --: is(first, way.Way)
	local own = { asked = asked, first = first } --: is(own, Ways)
	return own
end
