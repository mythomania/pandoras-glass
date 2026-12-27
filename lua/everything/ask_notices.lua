-- Tells the person, where they are told things (notifications.notifier), that another program asks them something (everything.asks), unless they have its window before them anyway.
-- Not of what a program only shows.
-- The notification goes when the ask is answered, when whoever asked is gone, and when its window has been in front.
--
--   ask_notices.new({ notifier, list, says, open, now_ms, wake }) -> Notices
--     notifier(): where to tell; asked once, when there is first something to tell. nil: nowhere
--     list(): the asks that wait. says(ask): who asks, as a line. open(ask): brings its window
--   Notices: follow(): the asks, or what is said of them, may be different now. stop(): nothing is told any more
local asking = require("everything.asks")
local notifiers = require("notifications.notifier")
local results = require("results")

local M = {}

-- A new window usually comes to the front by itself. Only after this time the person is told of one that didn't (ms).
local AFTER_MS = 1000

--: Options = {
--:   notifier = Function({}, { Optional(notifiers.Notifier) }),
--:   list = Function({}, { List(asking.Ask) }),
--:   says = Function({ asking.Ask }, { String }),
--:   open = Function({ asking.Ask }, {}),
--:   now_ms = Function({}, { Number }),
--:   wake = Function({ Function({}, {}), Optional(Number) }, {}),
--: }
--: Notices = { follow = Function({}, {}), stop = Function({}, {}) }

function M.new(o)
	--: is(o, Options)
	-- shown: what is told now. is_known: what was told, or is going to be: each ask is told once.
	local shown, is_known = {}, {} --: is(shown, Map(asking.Ask, results.Running)); is(is_known, Set(asking.Ask))
	local notifier, is_asked = nil, false --: is(notifier, Optional(notifiers.Notifier))
	local function waits(ask)
		--: is(ask, asking.Ask)
		if ask.was_seen then return false end
		for _, one in ipairs(o.list()) do if one == ask then return true end end
		return false
	end
	--: is_function(waits, { asking.Ask }, { Boolean })
	local function tell(ask)
		--: is(ask, asking.Ask)
		if not is_asked then notifier, is_asked = o.notifier(), true end
		local to, question = notifier, ask.how.question
		if not to or not waits(ask) then return end
		local is_over = false
		local running = to.show({ title = o.says(ask), text = question and question .. "\n" .. ask.name or ask.name, urgency = "normal", answers = {}, shown_ms = nil }, function(result)
			is_over, shown[ask] = true, nil
			local reaction = result.is == "done" and result.value or nil
			-- Closed, run out or not shown at all: it still waits, and the list has it.
			if reaction and reaction.is == "opened" then o.open(ask) else return end
		end)
		if not is_over then shown[ask] = running end
	end
	--: is_function(tell, { asking.Ask }, {})
	local out = { follow = function()
		for _, ask in ipairs(o.list()) do
			-- Something that is only shown doesn't ring: a program may show many things.
			if not is_known[ask] and not ask.was_seen and not ask.how.shows then
				is_known[ask] = true
				o.wake(function() tell(ask) end, o.now_ms() + AFTER_MS)
			end
		end
		local listed = {} --: is(listed, Set(asking.Ask))
		for _, ask in ipairs(o.list()) do listed[ask] = true end
		for ask in pairs(is_known) do if not listed[ask] then is_known[ask] = nil end end
		local over = {} --: is(over, List(asking.Ask))
		for ask in pairs(shown) do if not waits(ask) then over[#over + 1] = ask end end
		for _, ask in ipairs(over) do
			local running = shown[ask]
			shown[ask] = nil
			if running then running.stop() end
		end
	end, stop = function()
		local all = shown
		shown = {}
		for _, running in pairs(all) do running.stop() end
	end } --: is(out, Notices)
	return out
end
--: is_function(M.new, { Options }, { Notices })

return M
