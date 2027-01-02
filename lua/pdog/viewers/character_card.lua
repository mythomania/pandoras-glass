-- Shows a character card (character_cards.card) as a document: its texts become Markdown, which the Way for documents displays, as the Way for metadata hands JSON to the one for data.
--
--   card({ document, view_of }) -> an Other of pdog.viewers.alternative_views: the card as another view of the file, in the same window. document: pdog.viewers.document's Way.
--     view_of("character_card"): "card" if files with a card open as one. It's offered for JSON that begins as a card, and for a PNG with a card in a text chunk
local also = require("pdog.viewers.alternative_views")
local as_document = require("character_cards.markdown_from_card")
local cards = require("character_cards.card")
local recognized = require("pdog.content_detection")
local results = require("results")
local thing = require("pdog.resource")
local way = require("pdog.viewer")

--: Options = { document = way.Viewer, view_of = Function({ String }, { Optional(String) }) }
--: is_data_type(Options)

local CARD = { id = "character_card", value = "card", label = "character card" } --: is(CARD, also.Kind)

return function(o)
	--: is(o, Options)
	local function open(around, told)
		--: is(around, way.ViewerContext); is(told, Function({ Optional(way.View) }, {}))
		--: returns()
		around.begins(function(begins)
			if begins.discriminator ~= "done" then return told(nil) end
			if not recognized.is(begins.value, "png") and not recognized.is(begins.value, "character_card") then return told(nil) end
			local function read_with(read, hear)
				--: is(read, Function({ results.ResultCallback(String) }, {})); is(hear, results.ResultCallback(String))
				--: returns()
				read(function(content)
					if content.discriminator ~= "done" then return hear(content) end
					local card, why = cards.read(content.value)
					if card then hear(results.success(as_document.markdown(card))) else hear(results.failed(why or "no character card")) end
				end)
			end
			read_with(around.read, function(first)
				if first.discriminator ~= "done" then
					return told(nil)
				end
				local text = first.value
				local function part_of(one)
					--: is(one, thing.Resource)
					--: returns(thing.Resource)
					return { address = one.address, versioned_address = one.versioned_address, type_name = one.type_name, name = one.name .. ".md", value = {}, can = {} }
				end
				local derived = { is_draft = false, is_derived = true, tried_background = around.tried_background, format = "chat_markdown", timers = around.timers, click = around.click, drag_of = around.drag_of, refuse = around.refuse, clock = around.clock, opens = around.opens, link_to = around.link_to, frame = around.frame, applied = nil, resource = part_of(around.resource), viewed_part = part_of(around.viewed_part), saved_state = also.saved_of(around, "card"), resource_client = around.resource_client, types = around.types, person = around.person, kept = around.kept:get_scoped_state("card"), now_ms = around.now_ms,
					log = around.log, show_message = around.show_message, begins = function(hear) hear(results.success(text:sub(1, way.BEGINS))) end, read = function(hear) hear(results.success(text)) end, read_again = function(hear) read_with(around.read_again, hear) end,
					replace = function(_, hear) hear(results.failed("A card shown as a document can't be edited.")) end, note = around.note, label = around.label, key = around.key, sign = around.sign, get_address = around.get_address, follow = around.follow, follow_link = around.follow_link, add = around.add, put_in_trash = around.put_in_trash, get_theme = around.get_theme, small = around.small, small_again = around.small_again,
					did = around.did, on_state_changed = around.on_state_changed, copy = around.copy, copied = around.copied, edited = around.edited, run = around.run } --: is(derived, way.ViewerContext)
				o.document.open(derived, told)
			end)
		end)
	end
	local own = { view_id = "card", action = "as_card", open = open, offers = function(around, begins, hear)
		if recognized.is(begins, "character_card") then return hear(true) end
		if not recognized.is(begins, "png") then return hear(false) end
		-- The card is behind the pixels. The image's view has read the file already.
		around.read(function(content) hear(content.discriminator == "done" and cards.json_in_png(content.value) ~= nil) end)
	end, shares = false, blocked = "", cant = "Can't show the file as a card: no character card.", is_initial_view = function() return o.view_of("character_card") == "card" end, kind = function() return CARD end } --: is(own, also.AlternativeView)
	return own
end
