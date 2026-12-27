-- Shows a character card (character_cards.card) as a document: its texts become Markdown, which the Way for documents displays, as the Way for metadata hands JSON to the one for data.
--
--   card({ document, view_of }) -> an Other of everything.ways.also: the card as another view of the file, in the same window. document: everything.ways.document's Way.
--     view_of("character_card"): "card" if files with a card open as one. It's offered for JSON that begins as a card, and for a PNG with a card in a text chunk
local also = require("everything.ways.also")
local as_document = require("character_cards.as_document")
local cards = require("character_cards.card")
local recognized = require("everything.recognized")
local results = require("results")
local thing = require("everything.thing")
local way = require("everything.way")

--: Options = { document = way.Way, view_of = Function({ String }, { Optional(String) }) }

local CARD = { id = "character_card", value = "card", back = "file", label = "character card" } --: is(CARD, also.Kind)

return function(o)
	--: is(o, Options)
	local function open(around, told)
		--: is(around, way.Around); is(told, Function({ Optional(way.View) }, {}))
		around.begins(function(begins)
			if begins.is ~= "done" then return told(nil) end
			if not recognized.is(begins.value, "png") and not recognized.is(begins.value, "character_card") then return told(nil) end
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
					return told(nil)
				end
				local text = first.value
				local function part_of(one)
					--: is(one, thing.Thing)
					return { at = one.at, seen = one.seen, type = one.type, name = one.name .. ".md", value = {}, can = {} }
				end
				--: is_function(part_of, { thing.Thing }, { thing.Thing })
				local derived = { is_draft = false, is_derived = true, tried_background = around.tried_background, format = "chat_markdown", timers = around.timers, click = around.click, drag_of = around.drag_of, refuse = around.refuse, clock = around.clock, opens = around.opens, link_to = around.link_to, frame = around.frame, applied = nil, thing = part_of(around.thing), part = part_of(around.part), saved = also.saved_of(around, "card"), reach = around.reach, types = around.types, person = around.person, kept = around.kept:under("card"), now_ms = around.now_ms,
					log = around.log, say = around.say, begins = function(hear) hear(results.done(text:sub(1, way.BEGINS))) end, read = function(hear) hear(results.done(text)) end, read_again = function(hear) read_with(around.read_again, hear) end,
					replace = function(_, hear) hear(results.failed("A card shown as a document can't be edited.")) end, note = around.note, label = around.label, key = around.key, sign = around.sign, at = around.at, follow = around.follow, follow_link = around.follow_link, add = around.add, put_in_trash = around.put_in_trash, seen = around.seen, small = around.small, small_again = around.small_again,
					did = around.did, keep = around.keep, copy = around.copy, copied = around.copied, edited = around.edited, run = around.run } --: is(derived, way.Around)
				o.document.open(derived, told)
			end)
		end)
	end
	--: is_function(open, { way.Around, Function({ Optional(way.View) }, {}) }, {})
	local own = { as = "card", action = "as_card", open = open, offers = function(around, begins, hear)
		if recognized.is(begins, "character_card") then return hear(true) end
		if not recognized.is(begins, "png") then return hear(false) end
		-- The card is behind the pixels. The image's view has read the file already.
		around.read(function(content) hear(content.is == "done" and cards.json_in_png(content.value) ~= nil) end)
	end, shares = false, blocked = "", cant = "Can't show the file as a card: no character card.", first = function() return o.view_of("character_card") == "card" end, kind = function() return CARD end } --: is(own, also.Other)
	return own
end
