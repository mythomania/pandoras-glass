-- Something that has to be opened before it can be used, can end at any time, and is opened again: a session with a server, or a
-- program that is spoken with.
--
--   keeping.keep(tools, open) -> { with, follow, happened, close }; tools: { now_ms, wake }
--     open(done, lost) -> cancel(): begins to open one. done(session) once it can be used, or done(nil, why, outcome), with an
--       Outcome (net.service) if trying again is no use, such as a wrong password: it isn't by itself, then. lost(why): it has ended by
--       itself; only after done(session)
--     with(use, fail): use(session) as soon as there is one, which opens it if need be, or fail(why, again_ms, outcome). Neither is
--       called before this returns. After a failure, those that ask before it's worth another try are told so at once
--     follow(hear) -> stop(): hear(Happening) (net.service): "there" and "away", and whatever happened(happening) tells. As long as
--       somebody follows, it's opened again by itself
--     close(session's close): ends it for good, with what is handed: a function that gets the session, if there is one
local services = require("net.service")

local M = {}

--: EventLoop = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}) }

-- Until the next try (ms). Each failure in a row doubles it.
local FIRST_MS, MOST_MS = 1000, 60000

function M.create_reconnecting_session(tools, open)
	--: is(tools, EventLoop)
	local session, cancel, is_opening, is_closed = nil, nil, false, false
	--: is(cancel, Optional(Function({}, {})))
	local pause, next_try, last_why = FIRST_MS, 0, ""
	local last_outcome = nil
	--: is(last_outcome, Optional(services.CallOutcome))
	local waiting, hearers = {}, {}
	--: is(hearers, Set(Function({ services.ServiceEvent }, {})))

	local function tell(happening)
		--: is(happening, services.ServiceEvent)
		--: returns()
		local all = {}
		--: is(all, List(Function({ services.ServiceEvent }, {})))
		for hear in pairs(hearers) do all[#all + 1] = hear end
		for _, hear in ipairs(all) do if hearers[hear] then hear(happening) end end
	end
	local function begin() end

	local function away(why, outcome)
		--: is(why, String)
		--: is(outcome, Optional(services.CallOutcome))
		--: returns()
		last_outcome = outcome
		session, is_opening, cancel = nil, false, nil
		last_why, next_try = why, tools.now_ms() + pause
		local again_ms = pause
		pause = math.min(MOST_MS, pause * 2)
		local list = waiting
		waiting = {}
		for _, one in ipairs(list) do one.fail(why, again_ms, outcome) end
		if is_closed then return end
		if next(hearers) ~= nil and not outcome then tools.schedule(begin, next_try) end
		tell({ discriminator = "away", error_message = why, again_ms = not outcome and again_ms or nil })
	end

	function begin()
		tools.schedule(begin, nil)
		if session or is_opening or is_closed then return end
		is_opening = true
		cancel = open(function(made, why, outcome)
			if is_closed then return end
			if not made then return away(why or "it can't be opened", outcome) end
			session, is_opening, cancel = made, false, nil
			pause = FIRST_MS
			local list = waiting
			waiting = {}
			for _, one in ipairs(list) do one.use(made) end
			tell({ discriminator = "there" })
		end, function(why)
			--: is(why, String)
			if session or is_opening then away(why) end
		end)
	end

	return {
		with = function(use, fail)
			--: is(fail, Function({ String, Number, Optional(services.CallOutcome) }, {}))
			local own = session
			if own then return tools.schedule(function()
				-- It may have ended since.
				if session == own then use(own) else fail(last_why, math.max(0, next_try - tools.now_ms()), last_outcome) end
			end, tools.now_ms()) end
			local left = next_try - tools.now_ms()
			if is_closed or left > 0 and not is_opening then
				return tools.schedule(function() fail(is_closed and "it's closed" or last_why, math.max(0, left), last_outcome) end, tools.now_ms())
			end
			waiting[#waiting + 1] = { use = use, fail = fail }
			tools.schedule(begin, tools.now_ms())
		end,
		follow = function(hear)
			--: is(hear, Function({ services.ServiceEvent }, {}))
			hearers[hear] = true
			if session then
				tools.schedule(function() if session and hearers[hear] then hear({ discriminator = "there" }) end end, tools.now_ms())
			else tools.schedule(begin, math.max(next_try, tools.now_ms())) end
			return function()
				hearers[hear] = nil
				if next(hearers) == nil and #waiting == 0 then tools.schedule(begin, nil) end
			end
		end,
		happened = tell,
		close = function(end_it)
			is_closed = true
			tools.schedule(begin, nil)
			if cancel then cancel() end
			local own = session
			session = nil
			if own then end_it(own) end
		end,
	}
end

return M
