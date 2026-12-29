-- Questions whose answers come at once, later or never (ui.asking), and that what waits for them keeps its order.
local askings = require("ui.asking")
local controls = require("ui.control")

local function eq(got, want, what)
	--: is(what, Optional(String))
	if got ~= want then error((what or "") .. ": expected " .. tostring(want) .. ", got " .. tostring(got), 2) end
end

local T = {}

local KEYS = { "a", "b", "c", "d", "e" }

-- All items are here; the answers come only when `come` is called, one at a time.
--: Late = { asking = askings.Asking, asked = askings.Asked, come = Function({}, { Boolean }) }
local function late()
	local source = {
		count = function() return #KEYS end, key_at = function(i) return KEYS[i] end,
		index_of = function(key)
			for i, one in ipairs(KEYS) do
				if one == key then return i, true end
			end
			return 1, false
		end,
		name = function(key) return key end,
	}
	--: is(source, controls.Source)
	local now, held, asking = askings.answers(source), {}, askings.new()
	--: is(held, List(Function({}, {})))
	local asked = asking:asked({
		step = function(from, by, f)
			held[#held + 1] = function()
				local key = now.step(from, by)
				f(key)
			end
		end,
		between = function(a, b, f) held[#held + 1] = function() f(now.between(a, b)) end end,
		all = function(f) held[#held + 1] = function() f({ keys = now.all(), many = nil, but = nil }) end end,
		next = function(text, from, after, f)
			held[#held + 1] = function()
				local key = now.next(text, from, after)
				f(key)
			end
		end,
		among = function(keys, f) held[#held + 1] = function() f(now.among(keys)) end end,
	})
	return { asking = asking, asked = asked, come = function()
		local one = table.remove(held, 1)
		if one then one() end
		return one ~= nil
	end }
end
--: is_function(late, {}, { Late })

function T.what_was_done_later_waits_for_the_answer()
	local l, did = late(), {}
	--: is(did, List(String))
	l.asked.step(nil, 1, function(key) did[#did + 1] = "first " .. (key or "none") end)
	l.asked.turn(function() did[#did + 1] = "turn" end)
	l.asked.all(function(some) did[#did + 1] = #some.keys .. " keys" end)
	l.asking:answer()
	eq(table.concat(did, ", "), "") eq(l.asking:is_busy(), true)
	l.come()
	eq(table.concat(did, ", "), "first a, turn")
	l.come()
	eq(table.concat(did, ", "), "first a, turn, 5 keys") eq(l.asking:is_busy(), false)
	eq(l.come(), false, "nothing was asked twice")
end
--: is_function(T.what_was_done_later_waits_for_the_answer, {}, {})

function T.what_an_answer_asks_comes_before_what_waited()
	local l, did = late(), {}
	--: is(did, List(String))
	l.asked.step("a", 1, function(key)
		l.asked.step(key, 1, function(other) did[#did + 1] = other or "none" end)
	end)
	l.asked.turn(function() did[#did + 1] = "turn" end)
	l.asking:answer()
	while l.come() do end
	eq(table.concat(did, ", "), "c, turn")
end
--: is_function(T.what_an_answer_asks_comes_before_what_waited, {}, {})

function T.what_comes_after_a_change_waits_for_its_end()
	local l, did, ends = late(), {}, {}
	--: is(did, List(String))
	--: is(ends, List(Function({}, {})))
	l.asked.act(function(done)
		did[#did + 1] = "sent"
		ends[1] = done
	end)
	eq(table.concat(did, ", "), "sent", "at once, as nothing was waiting")
	l.asked.turn(function() did[#did + 1] = "turn" end)
	eq(table.concat(did, ", "), "sent") eq(l.asking:is_busy(), true)
	local ended = ends[1] or error("it wasn't asked", 0)
	ended()
	eq(table.concat(did, ", "), "sent, turn") eq(l.asking:is_busy(), false)
	ended()
	eq(table.concat(did, ", "), "sent, turn", "an end counts once")
end
--: is_function(T.what_comes_after_a_change_waits_for_its_end, {}, {})

function T.what_is_let_go_does_not_happen_and_nothing_hangs()
	local l, did = late(), {}
	--: is(did, List(String))
	l.asked.step(nil, 1, function() did[#did + 1] = "answer" end)
	l.asked.turn(function() did[#did + 1] = "turn" end)
	l.asking:answer()
	l.asking:let_go()
	eq(l.asking:is_busy(), false)
	l.asked.turn(function() did[#did + 1] = "after" end)
	eq(table.concat(did, ", "), "after")
	l.asked.step("b", 1, function(key) did[#did + 1] = key or "none" end)
	l.asking:answer()
	l.come()
	eq(table.concat(did, ", "), "after", "the answer that was let go of comes late, and isn't taken for the next one")
	l.come()
	eq(table.concat(did, ", "), "after, c")
end
--: is_function(T.what_is_let_go_does_not_happen_and_nothing_hangs, {}, {})

return T
