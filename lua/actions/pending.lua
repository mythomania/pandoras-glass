-- What was begun and isn't over yet, so that one place can call it off, the latest first. From ~/git/interact, packages/actions.
--
--   pending.new() -> Pending: start() -> Work. cancel() -> whether there was anything to call off. is_active()
--   Work: is_stopped(). when_stopped(f): f runs once if it's called off; the last f given is the one. done(): it's over, however it ended
local M = {}

--: Work = { is_stopped = Function({}, { Boolean }), when_stopped = Function({ Function({}, {}) }, {}), done = Function({}, {}) }
--: Pending = { start = Function({}, { Work }), cancel = Function({}, { Boolean }), is_active = Function({}, { Boolean }) }
--: One = { is_stopped = Boolean, stopped = Optional(Function({}, {})) }

function M.new()
	local all = {} --: is(all, List(One))
	local function drop(one)
		--: is(one, One)
		for i, other in ipairs(all) do
			if other == one then
				table.remove(all, i)
				return
			end
		end
	end
	--: is_function(drop, { One }, {})
	return {
		start = function()
			local one = { is_stopped = false, stopped = nil } --: is(one, One)
			all[#all + 1] = one
			return { is_stopped = function() return one.is_stopped end, when_stopped = function(f) one.stopped = f end, done = function() drop(one) end }
		end,
		cancel = function()
			local one = table.remove(all)
			if not one then return false end
			one.is_stopped = true
			local stopped = one.stopped
			if stopped then stopped() end
			return true
		end,
		is_active = function() return #all > 0 end,
	}
end
--: is_function(M.new, {}, { Pending })

return M
