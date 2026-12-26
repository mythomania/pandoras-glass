-- Where texts are kept that programs exchange, each about one thing: an event with all its repetitions, a task, a person (net.content_lines). Calendars, task
-- lists and address books are made of these, so none of them knows whether it's a server, a folder or a file. It isn't for whoever uses these.
--
--   Cards:
--     list(wanted, told): at least those that have the component in it, and any part between the two times. It can be more
--     find_one(key, told): nil if there is none with this key now
--     list_parts(uid, told): at least those whose RELATED-TO is this. nil where they'd only be found among all
--     add(card, told): uid: the UID or, of a person, what is as good as one. nil where one can only read
--     remove_all(told): with where they are
--   Card: key: the same for the same thing, as long as it's there. replace, remove: fail if the text isn't what it was any more
--
--   card.followed(tools, poll_ms, list, follower): tells { is, card } of what was added, changed or removed, by looking again and again
local results = require("results")

local M = {}

--: local Running = results.Running
--: Card = { key = String, text = String, replace = Optional(Function({ String, results.Told(Card) }, { Running })), remove = Optional(Function({ results.Told(results.Nothing) }, { Running })) }
--: NewCard = { uid = String, text = String }
--: Wanted = { component = String, from_unix_seconds = Optional(Number), before_unix_seconds = Optional(Number) }
--: Cards = { list = Function({ Wanted, results.Told(List(Card)) }, { Running }), find_one = Function({ String, results.Told(Optional(Card)) }, { Running }), list_parts = Optional(Function({ String, results.Told(List(Card)) }, { Running })), add = Optional(Function({ NewCard, results.Told(Card) }, { Running })), remove_all = Optional(Function({ results.Told(results.Nothing) }, { Running })) }
--: Changed = { is = OneOf("added", "changed", "removed"), card = Card }

function M.followed(tools, poll_ms, list, given)
	--: is(tools, results.Tools)
	--: is(poll_ms, Number)
	--: is(list, Function({ results.Told(List(Card)) }, { Running }))
	--: is(given, results.Follower(Changed))
	local steps, follower, is_over, known = results.steps(), results.steady(given), false, nil
	--: is(known, Optional(Map(String, Card)))
	local look
	local function again()
		tools.wake(function() if not is_over then look() end end, tools.now_ms() + poll_ms)
	end
	look = function()
		steps.now(list(function(listed)
			--: is(listed, results.Result(List(Card)))
			if is_over then return end
			if listed.is ~= "done" then
				follower.interrupted(results.why(listed))
				return again()
			end
			local before, now = known, {}
			--: is(now, Map(String, Card))
			for _, one in ipairs(listed.value) do now[one.key] = one end
			known = now
			-- Two changes of the same card since the last look are heard as one.
			follower.started({ can_have_missed_some = false })
			if before then
				for _, one in ipairs(listed.value) do
					local old = before[one.key]
					if is_over then return end
					if not old then follower.heard({ is = "added", card = one }) elseif old.text ~= one.text then follower.heard({ is = "changed", card = one }) end
				end
				for key, one in pairs(before) do if not now[key] and not is_over then follower.heard({ is = "removed", card = one }) end end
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
--: is_function(M.followed, { results.Tools, Number, Function({ results.Told(List(Card)) }, { Running }), results.Follower(Changed) }, { Running })

return M
