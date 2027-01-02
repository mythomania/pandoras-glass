-- Where texts are kept that programs exchange, each about one thing: an event with all its repetitions, a task, a person (net.content_lines). Calendars, task
-- lists and address books are made of these, so none of them knows whether it's a server, a folder or a file. It isn't for whoever uses these.
--
--   Cards:
--     list(wanted, told): at least those that have the component in it, and any part between the two times. It can be more
--     find_one(key, told): nil if there is none with this key now
--     list_changes(known, told): what is another one since then (search.change_detection). Components of all kinds can be among them
--     list_parts(uid, told): at least those whose RELATED-TO is this. nil where they'd only be found among all
--     add(card, told): uid: the UID or, of a person, what is as good as one. nil where one can only read
--     remove_all(told): with where they are
--   Card: key: the same for the same thing, as long as it's there. replace, remove: fail if the text isn't what it was any more
--
--   card.followed(tools, poll_ms, cards, follower): tells { is, card } of what was added, changed or removed, by asking for that again and again
--   card.source({ tools, poll_ms, cards, make, find_one, properties_of }) -> a search.index_source Source of what these are. make(card): nil if it's something else. find_one(key, told): the whole thing
local changes = require("search.change_detection")
local property = require("search.property")
local results = require("results")
local sources = require("search.index_source")

local M = {}

--: local Running = results.Operation
local Card = {} --: is_interface(Card)
Card.key = {} --: is_interface_field(Card.key, String)
Card.text = {} --: is_interface_field(Card.text, String)
Card.replace = {} --: is_interface_field(Card.replace, Optional(Function({ String, results.ResultCallback(Card) }, { Running })))
Card.remove = {} --: is_interface_field(Card.remove, Optional(Function({ results.ResultCallback(results.NoValue) }, { Running })))
--: NewCard = { uid = String, text = String }
--: Wanted = { component = String, from_unix_seconds = Optional(Number), before_unix_seconds = Optional(Number) }
local Cards = {} --: is_interface(Cards)
function Cards.list(wanted_cards, on_cards_listed)
	--: is(wanted_cards, Wanted)
	--: is(on_cards_listed, results.ResultCallback(List(Card)))
	--: returns(Running)
end
function Cards.find_one(card_key, on_card_found)
	--: is(card_key, String)
	--: is(on_card_found, results.ResultCallback(Optional(Card)))
	--: returns(Running)
end
function Cards.list_changes(previous_change_state, on_changes_listed)
	--: is(previous_change_state, changes.PreviousState)
	--: is(on_changes_listed, results.ResultCallback(changes.ChangeSet(Card)))
	--: returns(Running)
end
Cards.list_parts = {} --: is_interface_field(Cards.list_parts, Optional(Function({ String, results.ResultCallback(List(Card)) }, { Running })))
Cards.add_card = {} --: is_interface_field(Cards.add_card, Optional(Function({ NewCard, results.ResultCallback(Card) }, { Running })))
Cards.remove_all = {} --: is_interface_field(Cards.remove_all, Optional(Function({ results.ResultCallback(results.NoValue) }, { Running })))
--: Changed = { discriminator = OneOf("added", "changed", "removed"), card = Card }

--: function ToFind(T) return { event_loop = results.EventLoop, poll_ms = Number, card_store = Cards, item_from_card = Function({ Card }, { Optional(T) }), find_one = Function({ String, results.ResultCallback(Optional(T)) }, { Running }), properties_of = Function({ T }, { List(property.Property) }) } end

function M.source(options)
	--: is(options, ToFind(T))
	--: returns(sources.IndexSource(T))
	local tools, find_one, properties_of = options.event_loop, options.find_one, options.properties_of
	local function ask_for(_, thing, _, next_) return next_(properties_of(thing), nil) end
	--: is(ask_for, sources.RequestProperties(T))
	return { list_changes = function(known, told)
		return options.card_store.list_changes(known, function(new) if new.discriminator == "done" then told(results.success(changes.map_items(new.value, options.item_from_card))) else told(new) end end)
	end, find_items_by_keys = sources.create_find_items_by_keys(function(key, told)
		return find_one(key, function(one)
			if one.discriminator ~= "done" then return told(one) end
			local thing = one.value
			if thing == nil then return told(results.success(nil)) end
			local own = { key = key, stamp = "", item = thing } --: is(own, changes.ChangedItem(T))
			told(results.success(own))
		end)
	end), request_item_properties = ask_for, subscribe_to_item_changes = function(tell)
		local is_over = false
		local function again()
			--: returns()
			if is_over then return end
			tell(nil, false)
			tools.schedule(again, tools.now_ms() + options.poll_ms)
		end
		tools.schedule(again, tools.now_ms() + options.poll_ms)
		return { cancel = function() is_over = true end }
	end, is_notified_immediately = function() return false end, check_interval_ms = options.poll_ms, has_hierarchical_keys = false, version = "1" }
end

function M.subscribe_by_polling(tools, poll_ms, cards, given)
	--: is(tools, results.EventLoop)
	--: is(poll_ms, Number)
	--: is(cards, Cards)
	--: is(given, results.EventListener(Changed))
	--: returns(Running)
	local steps, follower, is_over, known, stamps, token, is_first = results.create_operation_sequence(), results.create_order_enforcing_listener(given), false, {}, {}, "", true
	--: is(known, Map(String, Card)); is(stamps, Map(String, String)); is(token, String)
	local look
	local function again()
		tools.schedule(function() if not is_over then look() end end, tools.now_ms() + poll_ms)
	end
	look = function()
		--: returns()
		steps.set_current_operation(cards.list_changes(changes.previous_state_from_stamps(tools, token, stamps), function(listed)
			if is_over then return end
			if listed.discriminator ~= "done" then
				follower.on_interrupted(results.error_message_from_result(listed))
				return again()
			end
			local new, was_first = listed.value, is_first
			token, is_first = new.token, false
			-- Two changes of the same card since the last look are heard as one.
			follower.on_started({ can_have_missed_events = false })
			local gone = new.deleted_keys
			if new.is_complete then
				local there = {}
				--: is(there, Set(String))
				for _, key in ipairs(new.unchanged_keys) do there[key] = true end
				for _, one in ipairs(new.changed_items) do there[one.key] = true end
				gone = {}
				for key in pairs(known) do if not there[key] then gone[#gone + 1] = key end end
			end
			for _, one in ipairs(new.changed_items) do
				local old, thing = known[one.key], one.item
				known[one.key], stamps[one.key] = thing, one.stamp
				if was_first or not thing then continue end
				if is_over then return end
				if not old then follower.on_event({ discriminator = "added", card = thing }) elseif old.text ~= thing.text then follower.on_event({ discriminator = "changed", card = thing }) end
			end
			for _, key in ipairs(gone) do
				local old = known[key]
				known[key], stamps[key] = nil, nil
				if old and not is_over then follower.on_event({ discriminator = "removed", card = old }) end
			end
			again()
		end))
	end
	look()
	return { cancel = function()
		is_over = true
		steps.operation.cancel()
	end }
end

M.Card, M.Cards = Card, Cards

return M
