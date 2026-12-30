-- The interface through which search.indexed_source gets things. Calendars, folders and so on have their own sources; others can be created from their normal interface. It isn't part of those interfaces.
--
--   Source(T): keys here are paths to things within the source
--     list_changes(known, told): see search.change_detection. It's called repeatedly, at any time
--     find_several(keys, told): the ones that currently exist. Keys that are missing in `there` no longer exist, except for those in `losses`, whose state is unknown. stamp: "" if fetching a single thing doesn't return one
--     ask_for(steps, thing, fail, next_): gets its properties, as for finding.by_asking
--     said(thing): after its unread texts were read: further properties that were found out while reading them. nil: there are none
--     follow(tell, fail): tell(keys, false): these may have changed or been removed; tell(nil, was_gap): anything may have changed. was_gap: whether notifications were lost, as opposed to a regular check. fail(trouble): there won't be any more notifications. nil: changes can't be followed, so the source is checked every again_ms
--     list_waiting(): keys of things that have changed, which weren't told to followers yet because they change all the time. nil: there are none
--     is_heard(): whether followers are notified of each change immediately. If not, there may be changes since the last check
--     is_tree: whether keys are hierarchical, with "/" between the key of a thing and its children's
--     version: has to change when the same thing would be read or interpreted differently, so that everything is indexed again
--
--   sources.listed({ tools, list, key_of, find_one, properties_of, follow, again_ms }) -> a Source for something that can only list everything: list(told): parts. find_one: nil if finding one takes as long as listing all
--   sources.one_by_one(find_one, at_once) -> a find_several. find_one(key, told): a Changed(T), or nil. at_once: how many are asked for at the same time; nil: 8
--   sources.following(follow_changes, key_of) -> a follow, and its is_heard. follow_changes(follower): as in calendars and notebooks. key_of(happening)
local changes = require("search.change_detection")
local finding = require("search.searchable")
local keys_of = require("search.item_keys")
local property = require("search.property")
local results = require("results")
local telling = require("search.index_protocol")

local M = {}

--: local Running = results.Operation
--: function FetchedItems(T) return { items_by_key = Map(String, changes.ChangedItem(T)), losses = Map(String, String) } end
--: ChangeCallback = Function({ Optional(List(String)), Boolean }, {})
--: SubscribeToChanges = Function({ ChangeCallback, Function({ results.ErrorResult }, {}) }, { Running })
--: function FindSeveral(T) return Function({ List(String), results.ResultCallback(FetchedItems(T)) }, { Running }) end
--: function RequestProperties(T) return Function({ results.OperationSequence, T, Function({ results.ErrorResult }, {}), Function({ List(property.Property), Optional(List(property.UnreadText)) }, {}) }, {}) end
--: function Source(T) return { list_changes = Function({ changes.PreviousState, results.ResultCallback(changes.ChangeSet(T)) }, { Running }), find_by_keys = FindSeveral(T), ask_for = RequestProperties(T), list_properties_found_while_reading = Optional(Function({ T }, { List(property.Property) })), list_waiting = Optional(Function({}, { List(String) })), follow = Optional(SubscribeToChanges), is_notified_immediately = Function({}, { Boolean }), again_ms = Number, is_tree = Boolean, version = String } end
--: function Listed(T) return { event_loop = results.EventLoop, list = Function({ results.ResultCallback(results.ListPage(T)) }, { Running }), get_key = Function({ T }, { String }), find_one = Optional(Function({ String, results.ResultCallback(Optional(T)) }, { Running })),
--:     properties_of = Function({ T }, { List(property.Property) }), follow = Optional(SubscribeToChanges), is_notified_immediately = Optional(Function({}, { Boolean })), again_ms = Number } end

-- For sources without notifications: often enough to find new things the same day, and rarely enough that the load isn't noticeable.
M.AGAIN_MS = 15 * 60 * 1000
-- The number of simultaneous requests.
local AT_ONCE = 8

function M.one_by_one(find_one, at_once)
	--: is(find_one, Function({ String, results.ResultCallback(Optional(changes.ChangedItem(T))) }, { Running })); is(at_once, Optional(Number))
	--: returns(FindSeveral(T))
	return function(keys, told)
		--: is(keys, List(String)); is(told, results.ResultCallback(FetchedItems(T)))
		local found, asked, at, count, is_over, is_asking = { items_by_key = {}, losses = {} }, {}, 0, 0, false, false
		--: is(found, FetchedItems(T)); is(asked, Map(String, Running)); is(is_over, Boolean); is(is_asking, Boolean)
		local go_on
		local function stop()
			for _, one in pairs(asked) do one.cancel() end
		end
		go_on = function()
			if is_asking then return end
			is_asking = true
			while not is_over and count < (at_once or AT_ONCE) and at < #keys do
				at, count = at + 1, count + 1
				local key, is_told = keys[at] or "", false
				--: is(is_told, Boolean)
				local running = find_one(key, function(one)
					count, asked[key], is_told = count - 1, nil, true
					if is_over then return end
					if one.discriminator == "failed" then found.losses[key] = one.error_message
					elseif one.discriminator ~= "done" then
						is_over = true
						stop()
						return told(one)
					else found.items_by_key[key] = one.value end
					go_on()
				end)
				if not is_told then asked[key] = running end
			end
			is_asking = false
			if not is_over and count == 0 and at >= #keys then
				is_over = true
				told(results.success(found))
			end
		end
		go_on()
		return { cancel = function()
			at = #keys
			stop()
		end }
	end
end

function M.following(follow_changes, key_of)
	--: is(follow_changes, Function({ results.Follower(T) }, { Running })); is(key_of, Function({ T }, { String }))
	--: returns(SubscribeToChanges, Function({}, { Boolean }))
	local is_hearing = false
	return function(tell)
		local is_first = true
		return follow_changes({ started = function(gap)
			is_hearing = true
			if not is_first or gap.can_have_missed_events then tell(nil, true) end
			is_first = false
		end, on_event = function(happening) tell({ key_of(happening) }, false) end, interrupted = function() is_hearing = false end })
	end, function() return is_hearing end
end

function M.create_source_from_list(options)
	--: is(options, Listed(T))
	--: returns(Source(T))
	local tools, key_of, properties_of, find_one = options.event_loop, options.get_key, options.properties_of, options.find_one
	local function whole(thing)
		--: is(thing, T)
		--: returns(changes.ChangedItem(T))
		local out = {}
		--: is(out, List(String))
		telling.put_properties(out, properties_of(thing))
		return { key = key_of(thing), stamp = keys_of.of_content(out), item = thing }
	end
	local function by_listing(keys, told)
		--: is(keys, List(String)); is(told, results.ResultCallback(FetchedItems(T)))
		return results.list_all(options.list, function(all)
			if all.discriminator ~= "done" then return told(all) end
			local wanted, found = {}, { items_by_key = {}, losses = {} }
			--: is(wanted, Set(String)); is(found, FetchedItems(T))
			for _, key in ipairs(keys) do wanted[key] = true end
			for _, one in ipairs(all.value) do if wanted[key_of(one)] then found.items_by_key[key_of(one)] = whole(one) end end
			told(results.success(found))
		end)
	end
	--: is(by_listing, FindSeveral(T))
	local several = nil
	--: is(several, Optional(FindSeveral(T)))
	if find_one then
		local ask = find_one
		several = M.one_by_one(function(key, told) return ask(key, function(one)
			if one.discriminator ~= "done" then return told(one) end
			local thing = one.value
			if thing == nil then return told(results.success(nil)) end
			told(results.success(whole(thing)))
		end) end)
	end
	local function ask_for(_, thing, _, next_) return next_(properties_of(thing), nil) end
	--: is(ask_for, RequestProperties(T))
	return { list_changes = function(known, told)
		local steps = results.create_operation_sequence()
		steps.set_current_operation(results.list_all_with_losses(options.list, function(all)
			if all.discriminator ~= "done" then return told(all) end
			local things = {}
			--: is(things, List(changes.ChangedItem(T)))
			for i, one in ipairs(all.value.value) do things[i] = whole(one) end
			steps.set_current_operation(changes.of_all(things, known, function(new)
				if new.discriminator ~= "done" then return told(new) end
				new.value.losses = all.value.losses
				told(new)
			end))
		end))
		return steps.operation
	end, find_by_keys = several or by_listing, ask_for = ask_for, follow = options.follow, is_notified_immediately = options.is_notified_immediately or function() return false end, again_ms = options.again_ms, is_tree = false, version = "1" }
end

return M
