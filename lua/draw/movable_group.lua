-- The transformation of a group in a display list. It can be changed without rebuilding the list, to move, zoom or rotate the group.
local affines = require("draw.affine")
local harfbuzz = require("text.harfbuzz")

--: local Affine = harfbuzz.AffineTransform

local M = {}

-- affine: From the group's coordinates to those of the display list that contains it.
-- affine_at_rest: The last transformation that was set with is_moving = false.
-- is_moving: More changes follow immediately. Painters don't align the content to whole pixels then, because lines and glyphs would jitter.
-- is_resizing_or_rotating: is_moving is true, and the transformation differs from affine_at_rest in more than its translation.
-- change_count: The number of calls of set_affine.
local MovableTransform = {}
MovableTransform.__index = MovableTransform

-- Returns the identity transformation, at rest.
function M.new()
	--: returns(MovableTransform)
	local affine = { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 } --: is(affine, Affine)
	return setmetatable({ affine = affine, affine_at_rest = affine, is_moving = false, is_resizing_or_rotating = false, change_count = 0 }, MovableTransform)
end

function MovableTransform:set_affine(affine, is_moving)
	--: is(affine, Affine)
	--: is(is_moving, Boolean)
	--: returns()
	local at_rest = self.affine_at_rest
	self.affine, self.is_moving, self.change_count = affine, is_moving, self.change_count + 1
	self.is_resizing_or_rotating = is_moving and not (at_rest.a == affine.a and at_rest.b == affine.b and at_rest.c == affine.c and at_rest.d == affine.d)
	if not is_moving then self.affine_at_rest = affine end
end

-- Converts a point to the group's coordinates. Returns nil if the transformation maps the group to a line or a point.
function MovableTransform:map_to_group(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Number, Number)
	--: returns(Nil, Nil)
	local inverse = affines.invert(self.affine)
	if not inverse then return nil, nil end
	return inverse.a * x + inverse.c * y + inverse.e, inverse.b * x + inverse.d * y + inverse.f
end

return M
