-- The interface through which finding.indexed gets things. Calendars, folders and so on have their own sources; others can be created from their normal interface. It isn't part of those interfaces.
--
--   Source(T): keys here are paths to things within the source
--     list_changes(known, told): see finding.changes. It's called repeatedly, at any time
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
local changes = require("finding.changes")
local finding = require("finding.finding")
local keys_of = require("finding.keys")
local property = require("finding.property")
local results = require("results")
local telling = require("finding.telling")

local M = {}

--: local Running = results.Running
--: function Found(T) return { there = Map(String, changes.Changed(T)), losses = Map(String, String) } end
--: Tell = Function({ Optional(List(String)), Boolean }, {})
--: Follow = Function({ Tell, Function({ results.Trouble }, {}) }, { Running })
--: function FindSeveral(T) return Function({ List(String), results.Told(Found(T)) }, { Running }) end
--: function AskFor(T) return Function({ results.Steps, T, Function({ results.Trouble }, {}), Function({ List(property.Property), Optional(List(property.UnreadText)) }, {}) }, {}) end
--: function Source(T) return { list_changes = Function({ changes.Known, results.Told(changes.Changes(T)) }, { Running }), find_several = FindSeveral(T), ask_for = AskFor(T), said = Optional(Function({ T }, { List(property.Property) })), list_waiting = Optional(Function({}, { List(String) })), follow = Optional(Follow), is_heard = Function({}, { Boolean }), again_ms = Number, is_tree = Boolean, version = String } end
--: function Listed(T) return { tools = results.Tools, list = Function({ results.Told(results.Part(T)) }, { Running }), key_of = Function({ T }, { String }), find_one = Optional(Function({ String, results.Told(Optional(T)) }, { Running })),
--:     properties_of = Function({ T }, { List(property.Property) }), follow = Optional(Follow), is_heard = Optional(Function({}, { Boolean })), again_ms = Number } end

-- For sources without notifications: often enough to find new things the same day, and rarely enough that the load isn't noticeable.
M.AGAIN_MS = 15 * 60 * 1000
-- The number of simultaneous requests.
local AT_ONCE = 8

function M.one_by_one(find_one, at_once)
	--: is(find_one, Function({ String, results.Told(Optional(changes.Changed(T))) }, { Running })); is(at_once, Optional(Number))
	return function(keys, told)
		--: is(keys, List(String)); is(told, results.Told(Found(T)))
		local found, asked, at, count, is_over, is_asking = { there = {}, losses = {} }, {}, 0, 0, false, false
		--: is(found, Found(T)); is(asked, Map(String, Running)); is(is_over, Boolean); is(is_asking, Boolean)
		local go_on
		local function stop()
			for _, one in pairs(asked) do one.stop() end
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
					if one.is == "failed" then found.losses[key] = one.why
					elseif one.is ~= "done" then
						is_over = true
						stop()
						return told(one)
					else found.there[key] = one.value end
					go_on()
				end)
				if not is_told then asked[key] = running end
			end
			is_asking = false
			if not is_over and count == 0 and at >= #keys then
				is_over = true
				told(results.done(found))
			end
		end
		go_on()
		return { stop = function()
			at = #keys
			stop()
		end }
	end
end
--: is_function(M.one_by_one, { Function({ String, results.Told(Optional(changes.Changed(T))) }, { Running }), Optional(Number) }, { FindSeveral(T) })

function M.following(follow_changes, key_of)
	--: is(follow_changes, Function({ results.Follower(T) }, { Running })); is(key_of, Function({ T }, { String }))
	local is_hearing = false
	return function(tell)
		local is_first = true
		return follow_changes({ started = function(gap)
			is_hearing = true
			if not is_first or gap.can_have_missed_some then tell(nil, true) end
			is_first = false
		end, heard = function(happening) tell({ key_of(happening) }, false) end, interrupted = function() is_hearing = false end })
	end, function() return is_hearing end
end
--: is_function(M.following, { Function({ results.Follower(T) }, { Running }), Function({ T }, { String }) }, { Follow, Function({}, { Boolean }) })

function M.listed(options)
	--: is(options, Listed(T))
	local tools, key_of, properties_of, find_one = options.tools, options.key_of, options.properties_of, options.find_one
	local function whole(thing)
		--: is(thing, T)
		local out = {}
		--: is(out, List(String))
		telling.put_properties(out, properties_of(thing))
		return { key = key_of(thing), stamp = keys_of.of_content(out), thing = thing }
	end
	--: is_function(whole, { T }, { changes.Changed(T) })
	local function by_listing(keys, told)
		--: is(keys, List(String)); is(told, results.Told(Found(T)))
		return results.list_all(options.list, function(all)
			if all.is ~= "done" then return told(all) end
			local wanted, found = {}, { there = {}, losses = {} }
			--: is(wanted, Set(String)); is(found, Found(T))
			for _, key in ipairs(keys) do wanted[key] = true end
			for _, one in ipairs(all.value) do if wanted[key_of(one)] then found.there[key_of(one)] = whole(one) end end
			told(results.done(found))
		end)
	end
	--: is(by_listing, FindSeveral(T))
	local several = nil
	--: is(several, Optional(FindSeveral(T)))
	if find_one then
		local ask = find_one
		several = M.one_by_one(function(key, told) return ask(key, function(one)
			if one.is ~= "done" then return told(one) end
			local thing = one.value
			if thing == nil then return told(results.done(nil)) end
			told(results.done(whole(thing)))
		end) end)
	end
	local function ask_for(_, thing, _, next_) return next_(properties_of(thing), nil) end
	--: is(ask_for, AskFor(T))
	return { list_changes = function(known, told)
		local steps = results.steps()
		steps.now(results.list_all_with_losses(options.list, function(all)
			if all.is ~= "done" then return told(all) end
			local things = {}
			--: is(things, List(changes.Changed(T)))
			for i, one in ipairs(all.value.value) do things[i] = whole(one) end
			steps.now(changes.of_all(things, known, function(new)
				if new.is ~= "done" then return told(new) end
				new.value.losses = all.value.losses
				told(new)
			end))
		end))
		return steps.running
	end, find_several = several or by_listing, ask_for = ask_for, follow = options.follow, is_heard = options.is_heard or function() return false end, again_ms = options.again_ms, is_tree = false, version = "1" }
end
--: is_function(M.listed, { Listed(T) }, { Source(T) })

return M
