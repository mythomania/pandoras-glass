-- Affine transformations. Each maps (x, y) to (a x + c y + e, b x + d y + f).
local harfbuzz = require("text.harfbuzz")

local abs, max, min = math.abs, math.max, math.min

--: local Affine = harfbuzz.AffineTransform

local M = {}

-- Returns the transformation that applies b first, then a.
function M.multiply(a, b)
	--: is(a, Affine)
	--: is(b, Affine)
	--: returns(Affine)
	return { a = a.a * b.a + a.c * b.b, b = a.b * b.a + a.d * b.b, c = a.a * b.c + a.c * b.d, d = a.b * b.c + a.d * b.d,
		e = a.a * b.e + a.c * b.f + a.e, f = a.b * b.e + a.d * b.f + a.f }
end

-- Returns nil if affine maps the plane to a line or a point.
function M.invert(affine)
	--: is(affine, Affine)
	--: returns(Optional(Affine))
	local det = affine.a * affine.d - affine.b * affine.c
	if abs(det) < 1e-12 then return nil end
	return { a = affine.d / det, b = -affine.b / det, c = -affine.c / det, d = affine.a / det, e = (affine.c * affine.f - affine.d * affine.e) / det,
		f = (affine.b * affine.e - affine.a * affine.f) / det }
end

-- Returns x0, y0, x1, y1 of the bounding box of the transformed box.
function M.transform_bounds(affine, x0, y0, x1, y1)
	--: is(affine, Affine)
	--: is(x0, Number)
	--: is(y0, Number)
	--: is(x1, Number)
	--: is(y1, Number)
	--: returns(Number, Number, Number, Number)
	local ax, bx, cy, dy = affine.a * x0, affine.a * x1, affine.c * y0, affine.c * y1
	local ex, fx, gy, hy = affine.b * x0, affine.b * x1, affine.d * y0, affine.d * y1
	return min(ax, bx) + min(cy, dy) + affine.e, min(ex, fx) + min(gy, hy) + affine.f, max(ax, bx) + max(cy, dy) + affine.e,
		max(ex, fx) + max(gy, hy) + affine.f
end

return M
