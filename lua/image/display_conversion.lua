-- The last steps from a picture as it's stored to one that can be drawn: smaller, its colors for the screen, times its alpha, and turned.
-- Here and not where it's decoded, since Lua is slow there. A picture can be large, so all of it goes on for a while and then again.
--
--   finish(from, alpha, count, change, to, at, right, is_stored): from: count pixels in a row (as bind.memory's UInt32s, 0xAARRGGBB, not
--     premultiplied). They go to `to`, premultiplied, the first one to at and each next one `right` further. alpha: their alpha
--     from another picture, or nil. change: of image.colors, or nil. is_stored (optional): not premultiplied and no color changed
--   is_mixed(from, count): whether one of these pixels is neither opaque nor fully transparent
--   reducer(memory, w, h, to_w, to_h) -> Reducer, which makes a picture smaller. Each new pixel is the mean of the old ones
--     that it covers, by how much, and by how opaque they are. So what is transparent gives its neighbors no color:
--     row(from, alpha): the next row; px: the new picture, not premultiplied, there after the last one
local colors = require("image.colors")
local memories = require("bind.memory")

local floor, min = math.floor, math.min


local function finish(from, alpha, count, change, to, offset, right, is_stored)
	--: is(is_stored, Optional(Boolean))
	--: is(from, memories.UInt32s)
	--: is(alpha, Optional(memories.Bytes))
	--: is(count, Number)
	--: is(change, Optional(colors.Change))
	--: is(to, memories.UInt32s)
	--: is(offset, Number)
	--: is(right, Number)
	--: returns()
	for i = 0, count - 1 do
		local v = from:get(i)
		local a = alpha and alpha:get(i) or floor(v / 2 ^ 24)
		if is_stored then
			if alpha then v = v % 2 ^ 24 + a * 2 ^ 24 end
		elseif a == 255 and not alpha then
			if change then v = 255 * 2 ^ 24 + colors.srgb_from_profile_rgb(change, v % 2 ^ 24) end
		else
			local r, g, b = floor(v / 65536) % 256, floor(v / 256) % 256, v % 256
			if change then r, g, b = colors.apply(change, r, g, b) end
			if a < 255 then r, g, b = floor(r * a / 255 + 0.5), floor(g * a / 255 + 0.5), floor(b * a / 255 + 0.5) end
			v = a * 2 ^ 24 + r * 65536 + g * 256 + b
		end
		to:set(offset + i * right, v)
	end
end

local function is_mixed(from, count)
	--: is(from, memories.UInt32s); is(count, Number)
	--: returns(Boolean)
	for i = 0, count - 1 do
		local v = from:get(i)
		if v >= 2 ^ 24 and v < 255 * 2 ^ 24 then return true end
	end
	return false
end

local Reducer = {}
Reducer.__index = Reducer

-- The row that is complete, and an empty one.
local function put(self)
	--: is(self, Reducer)
	--: returns()
	local sums, px, to_w = self.sums, self.px, self.to_w
	local area, first = self.w / to_w * self.h / self.to_h, self.to_y * to_w
	for x = 0, to_w - 1 do
		local a = sums:get(x * 4)
		if a > 0 then
			-- The sums of the colors are times the alpha.
			local r, g, b = floor(sums:get(x * 4 + 1) / a + 0.5), floor(sums:get(x * 4 + 2) / a + 0.5), floor(sums:get(x * 4 + 3) / a + 0.5)
			px:set(first + x, min(255, floor(a / area + 0.5)) * 2 ^ 24 + min(255, r) * 65536 + min(255, g) * 256 + min(255, b))
		end
	end
	for i = 0, to_w * 4 - 1 do sums:set(i, 0) end
	self.to_y = self.to_y + 1
end

-- Adds a row of pixels to the new row, by that share of its height.
local function add(self, from, alpha, share)
	--: is(self, Reducer)
	--: is(from, memories.UInt32s)
	--: is(alpha, Optional(memories.Bytes))
	--: is(share, Number)
	--: returns()
	local sums, by, to_w = self.sums, self.to_w / self.w, self.to_w
	for x = 0, self.w - 1 do
		local v = from:get(x)
		local a = alpha and alpha:get(x) or floor(v / 2 ^ 24)
		if a > 0 then
			local r, g, b = floor(v / 65536) % 256, floor(v / 256) % 256, v % 256
			local left, right = x * by, (x + 1) * by
			local column = floor(left)
			-- At most two new pixels, as they're at least as wide.
			local over = right - column - 1
			if over < 1e-9 or column + 1 >= to_w then over = 0 end
			local weight = a * share * (right - left - over) / by
			local i = column * 4
			sums:set(i, sums:get(i) + weight) sums:set(i + 1, sums:get(i + 1) + weight * r)
			sums:set(i + 2, sums:get(i + 2) + weight * g) sums:set(i + 3, sums:get(i + 3) + weight * b)
			if over > 0 then
				weight, i = a * share * over / by, i + 4
				sums:set(i, sums:get(i) + weight) sums:set(i + 1, sums:get(i + 1) + weight * r)
				sums:set(i + 2, sums:get(i + 2) + weight * g) sums:set(i + 3, sums:get(i + 3) + weight * b)
			end
		end
	end
end

function Reducer:row(from, alpha)
	--: is(from, memories.UInt32s)
	--: is(alpha, Optional(memories.Bytes))
	--: returns()
	local top, bottom = self.y * self.to_h / self.h, (self.y + 1) * self.to_h / self.h
	self.y = self.y + 1
	local over = bottom - self.to_y - 1
	if self.y == self.h then over = 0 end
	local by = self.to_h / self.h
	if over > -1e-9 then
		if over < 1e-9 then over = 0 end
		add(self, from, alpha, (bottom - top - over) / by)
		put(self)
		if over > 0 then add(self, from, alpha, over / by) end
	else
		add(self, from, alpha, 1)
	end
end

local function reducer(memory, w, h, to_w, to_h)
	--: is(memory, memories.Memory)
	--: is(w, Number)
	--: is(h, Number)
	--: is(to_w, Number)
	--: is(to_h, Number)
	--: returns(Reducer)
	-- sums: of the new row to_y: for each pixel the alpha, and red, green and blue times it. y: which row comes next.
	return setmetatable({ w = w, h = h, to_w = to_w, to_h = to_h, y = 0, to_y = 0, sums = memory.Doubles(to_w * 4), px = memory.UInt32s(to_w * to_h) }, Reducer)
end

return { finish = finish, is_mixed = is_mixed, reducer = reducer }
