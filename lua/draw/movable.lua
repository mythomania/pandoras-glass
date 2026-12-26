-- Where a group of a list lies, which can change without the list being made
-- anew: moved, zoomed or turned.
--
--   movable.new() -> movable, as it is without one
--   movable:put(map, is_going_on). map: { a, b, c, d, e, f }, as a group's;
--     is_going_on: it's still moving. Then nothing in it is fitted to whole
--     pixels, since lines and letters would jump back and forth
--   movable:back(x, y): the point of the group that lies there; nil if it's
--     drawn as a line
--   movable.map, movable.is_going_on, movable.count (how often it was put)
--   movable.is_bending: it's going on, and its size or angle was another at rest
local harfbuzz = require("text.harfbuzz")

local abs = math.abs

--: local Affine = harfbuzz.Affine

local M = {}

local Movable = {}
Movable.__index = Movable

function M.new()
	local map = { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 }
	--: is(map, Affine)
	return setmetatable({ map = map, rest = map, is_going_on = false, is_bending = false, count = 0 }, Movable)
end

function Movable:put(map, is_going_on)
	--: is(map, List(Number))
	--: is(is_going_on, Boolean)
	local a, b, c, d, e, f = map[1], map[2], map[3], map[4], map[5], map[6]
	if not (a and b and c and d and e and f) then error("a map has six numbers", 0) end
	local own = { a = a, b = b, c = c, d = d, e = e, f = f }
	--: is(own, Affine)
	local rest = self.rest
	self.map, self.is_going_on, self.count = own, is_going_on, self.count + 1
	self.is_bending = is_going_on and not (rest.a == a and rest.b == b and rest.c == c and rest.d == d)
	if not is_going_on then self.rest = own end
end

function Movable:back(x, y)
	--: is(x, Number)
	--: is(y, Number)
	local m = self.map
	local det = m.a * m.d - m.b * m.c
	if abs(det) < 1e-12 then return nil, 0 end
	x, y = x - m.e, y - m.f
	return (m.d * x - m.c * y) / det, (m.a * y - m.b * x) / det
end
--: is_function(Movable.back, { Movable, Number, Number }, { Optional(Number), Number })

return M
