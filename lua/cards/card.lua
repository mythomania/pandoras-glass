-- Where texts are kept that programs exchange, each about one thing: an event with all its repetitions, a task, a person (net.content_lines). Calendars, task
-- lists and address books are made of these, so none of them knows whether it's a server, a folder or a file. It isn't for whoever uses these.
--
--   Cards:
--     list(wanted, told): at least those that have the component in it, and any part between the two times. It can be more
--     find_one(key, told): nil if there is none with this key now
--     list_changes(known, told): what is another one since then (finding.changes). Components of all kinds can be among them
--     list_parts(uid, told): at least those whose RELATED-TO is this. nil where they'd only be found among all
--     add(card, told): uid: the UID or, of a person, what is as good as one. nil where one can only read
--     remove_all(told): with where they are
--   Card: key: the same for the same thing, as long as it's there. replace, remove: fail if the text isn't what it was any more
--
--   card.followed(tools, poll_ms, cards, follower): tells { is, card } of what was added, changed or removed, by asking for that again and again
local changes = require("finding.changes")
local results = require("results")

local M = {}

--: local Running = results.Running
--: Card = { key = String, text = String, replace = Optional(Function({ String, results.Told(Card) }, { Running })), remove = Optional(Function({ results.Told(results.Nothing) }, { Running })) }
--: NewCard = { uid = String, text = String }
--: Wanted = { component = String, from_unix_seconds = Optional(Number), before_unix_seconds = Optional(Number) }
--: Cards = { list = Function({ Wanted, results.Told(List(Card)) }, { Running }), find_one = Function({ String, results.Told(Optional(Card)) }, { Running }), list_changes = Function({ changes.Known, results.Told(changes.Changes(Card)) }, { Running }), list_parts = Optional(Function({ String, results.Told(List(Card)) }, { Running })), add = Optional(Function({ NewCard, results.Told(Card) }, { Running })), remove_all = Optional(Function({ results.Told(results.Nothing) }, { Running })) }
--: Changed = { is = OneOf("added", "changed", "removed"), card = Card }

function M.followed(tools, poll_ms, cards, given)
	--: is(tools, results.Tools)
	--: is(poll_ms, Number)
	--: is(cards, Cards)
	--: is(given, results.Follower(Changed))
	local steps, follower, is_over, known, stamps, token, is_first = results.steps(), results.steady(given), false, {}, {}, "", true
	--: is(known, Map(String, Card)); is(stamps, Map(String, String)); is(token, String)
	local since = { token = "", stamp_of = function(key) return stamps[key] end } --: is(since, changes.Known)
	local look
	local function again()
		tools.wake(function() if not is_over then look() end end, tools.now_ms() + poll_ms)
	end
	look = function()
		since.token = token
		steps.now(cards.list_changes(since, function(listed)
			if is_over then return end
			if listed.is ~= "done" then
				follower.interrupted(results.why(listed))
				return again()
			end
			local new, was_first = listed.value, is_first
			token, is_first = new.token, false
			-- Two changes of the same card since the last look are heard as one.
			follower.started({ can_have_missed_some = false })
			local gone = new.gone
			if new.is_all then
				local there = {}
				--: is(there, Set(String))
				for _, key in ipairs(new.same) do there[key] = true end
				for _, one in ipairs(new.changed) do there[one.key] = true end
				gone = {}
				for key in pairs(known) do if not there[key] then gone[#gone + 1] = key end end
			end
			for _, one in ipairs(new.changed) do
				local old = known[one.key]
				known[one.key], stamps[one.key] = one.thing, one.stamp
				if was_first then continue end
				if is_over then return end
				if not old then follower.heard({ is = "added", card = one.thing }) elseif old.text ~= one.thing.text then follower.heard({ is = "changed", card = one.thing }) end
			end
			for _, key in ipairs(gone) do
				local old = known[key]
				known[key], stamps[key] = nil, nil
				if old and not is_over then follower.heard({ is = "removed", card = old }) end
			end
			again()
		end))
	end
	--: is_function(look, {}, {})
	look()
	return { stop = function()
		is_over = true
		steps.running.stop()
	end }
end
--: is_function(M.followed, { results.Tools, Number, Cards, results.Follower(Changed) }, { Running })

return M
