-- How a large picture is read as it is seen (picture.large), with a pretended one.
local display = require("draw.list")
local larges = require("picture.large")
local timers = require("ui.timer")
local support = ...
local eq, memory = support.eq, support.memory

local T = {}

-- A picture that only counts what is asked of it. Each of its pixels says where it is.
local function pretended(w, h, more)
	local picture = { width = w, height = h, count = 1, has_alpha = false, asked = {}, waiting = nil }
	for name, value in pairs(more or {}) do picture[name] = value end
	function picture:read(options, done)
		assert(not self.waiting, "one at a time")
		local part = options.part or { x = 0, y = 0, width = w, height = h }
		self.asked[#self.asked + 1] = ("%d %d %d %d as %d %d of %d"):format(part.x, part.y, part.width, part.height, options.size.width, options.size.height, options.number)
		local request = { is_cancelled = false }
		function request:cancel() self.is_cancelled = true end
		self.request = request
		self.waiting = function(why)
			self.waiting = nil
			if request.is_cancelled then return end
			local wide, high = options.size.width, options.size.height
			if why then return done(nil, why) end
			done({ px = memory.UInt32s(wide * high), w = wide, h = high, number = options.number, length = self.length, width = w, height = h })
		end
		return request
	end
	return picture
end
-- Where pictures were drawn, and how many pixels they have.
local function drawn(large, w, h, seen, scale)
	local list, out = display.new(), {}
	large:draw(list, w, h, { x = seen[1], y = seen[2], w = seen[3], h = seen[4] }, scale)
	for i, op in ipairs(list.ops) do
		out[i] = ("%g %g %g %g"):format(op.shape.x, op.shape.y, op.shape.w, op.shape.h)
	end
	return table.concat(out, "; ")
end

function T.only_what_is_seen_is_read()
	local picture = pretended(4000, 6000)
	local clock = timers.new()
	local large = larges.new(picture, clock)
	-- All of it, on a screen with two device pixels for each logical one.
	eq(drawn(large, 400, 600, { 0, 0, 400, 600 }, 2), "")
	eq(picture.asked[1], "0 0 4000 6000 as 800 1200 of 0")
	-- Nothing else is asked for as long as that is on its way.
	drawn(large, 400, 600, { 0, 0, 400, 600 }, 2)
	eq(#picture.asked, 1)
	picture.waiting()
	eq(drawn(large, 400, 600, { 0, 0, 400, 600 }, 2), "0 0 400 600")
	eq(#picture.asked, 1)
	-- Smaller needs nothing new.
	drawn(large, 200, 300, { 0, 0, 200, 300 }, 2)
	eq(#picture.asked, 1)
	-- Larger: what is there already, until the part is there, with a quarter more on each side.
	eq(drawn(large, 4000, 6000, { 1000, 2000, 400, 600 }, 1), "0 0 4000 6000")
	eq(picture.asked[2], "900 1850 600 900 as 600 900 of 0")
	picture.waiting()
	eq(drawn(large, 4000, 6000, { 1000, 2000, 400, 600 }, 1), "900 1850 600 900")
	eq(drawn(large, 4000, 6000, { 1090, 2100, 400, 600 }, 1), "900 1850 600 900")
	eq(#picture.asked, 2)
	-- Beyond that, both.
	eq(drawn(large, 4000, 6000, { 1200, 2000, 400, 600 }, 1), "0 0 4000 6000; 900 1850 600 900")
	eq(picture.asked[3], "1100 1850 600 900 as 600 900 of 0")
	picture.waiting()
	-- Never more pixels than it has, and nothing beyond its edges.
	eq(drawn(large, 40000, 60000, { 0, 0, 400, 600 }, 2), "0 0 40000 60000; 11000 18500 6000 9000")
	eq(picture.asked[4], "0 0 50 75 as 50 75 of 0")
	picture.waiting()
	eq(drawn(large, 40000, 60000, { 0, 0, 400, 600 }, 2), "0 0 500 750")
	large:stop()
end

function T.trouble_with_what_is_seen()
	local picture = pretended(1000, 1000)
	local large = larges.new(picture, timers.new())
	drawn(large, 100, 100, { 0, 0, 100, 100 }, 1)
	picture.waiting("it is damaged")
	eq(large.why, "it is damaged")
	-- The same isn't tried again.
	drawn(large, 100, 100, { 0, 0, 100, 100 }, 1)
	eq(#picture.asked, 1)
	drawn(large, 200, 200, { 0, 0, 200, 200 }, 1)
	eq(#picture.asked, 2)
	picture.waiting()
	eq(large.why, nil)
	drawn(large, 1000, 1000, { 0, 0, 200, 200 }, 1)
	large:stop()
	eq(picture.request.is_cancelled, true)
end

function T.what_can_be_seen_through_is_drawn_once()
	local picture = pretended(1000, 1000, { has_alpha = true })
	local large = larges.new(picture, timers.new())
	drawn(large, 100, 100, { 0, 0, 100, 100 }, 1)
	picture.waiting()
	drawn(large, 1000, 1000, { 0, 0, 100, 100 }, 1)
	picture.waiting()
	eq(drawn(large, 1000, 1000, { 0, 0, 100, 100 }, 1), "0 0 125 125")
	eq(drawn(large, 1000, 1000, { 200, 0, 100, 100 }, 1), "0 0 1000 1000")
	large:stop()
end

return T
