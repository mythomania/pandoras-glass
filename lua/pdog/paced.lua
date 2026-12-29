-- Repeats work that others ask for, such as listing a folder again after each change, without letting it take most of the time.
--
--   paced.new({ now_ms, after }, work) -> { ask, stop }. work(done). after(ms, run): runs it so much later
--     ask(): the work begins at once, or, if it runs or has just run, some time after it has ended: however often it's asked, once more is enough. It rests longer the longer it took
local M = {}

--: Tools = { now_ms = Function({}, { Number }), after = Function({ Number, Function({}, {}) }, {}) }
--: Paced = { ask = Function({}, {}), stop = Function({}, {}) }

-- How much longer it rests than it took.
local REST = 3

function M.new(o, work)
	--: is(o, Tools); is(work, Function({ Function({}, {}) }, {}))
	local is_running, is_wanted, is_waiting, is_over, rests_until = false, false, false, false, 0 --: is(rests_until, Number)
	local go
	local function ask()
		if is_over then return end
		is_wanted = true
		if is_running or is_waiting then return end
		local now = o.now_ms()
		if now >= rests_until then return go() end
		is_waiting = true
		o.after(rests_until - now, function()
			is_waiting = false
			go()
		end)
	end
	function go()
		if is_over or is_running or not is_wanted then return end
		is_running, is_wanted = true, false
		local began = o.now_ms()
		work(function()
			if not is_running then return end
			local now = o.now_ms()
			is_running, rests_until = false, now + REST * (now - began)
			if is_wanted then ask() end
		end)
	end
	--: is_function(go, {}, {})
	return { ask = ask, stop = function() is_over = true end }
end
--: is_function(M.new, { Tools, Function({ Function({}, {}) }, {}) }, { Paced })

return M
