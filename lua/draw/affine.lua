-- Affine maps: (x, y) to (a x + c y + e, b x + d y + f).
local harfbuzz = require("text.harfbuzz")

local abs, max, min = math.abs, math.max, math.min

--: local Affine = harfbuzz.Affine

local M = {}

-- Applies b first, then a.
function M.times(a, b)
	--: is(a, Affine)
	--: is(b, Affine)
	return { a = a.a * b.a + a.c * b.b, b = a.b * b.a + a.d * b.b, c = a.a * b.c + a.c * b.d, d = a.b * b.c + a.d * b.d,
		e = a.a * b.e + a.c * b.f + a.e, f = a.b * b.e + a.d * b.f + a.f }
end
--: is_function(M.times, { Affine, Affine }, { Affine })

-- nil if the map flattens everything onto a line.
function M.inverse(m)
	--: is(m, Affine)
	local det = m.a * m.d - m.b * m.c
	if abs(det) < 1e-12 then return nil end
	return { a = m.d / det, b = -m.b / det, c = -m.c / det, d = m.a / det, e = (m.c * m.f - m.d * m.e) / det,
		f = (m.b * m.e - m.a * m.f) / det }
end
--: is_function(M.inverse, { Affine }, { Optional(Affine) })

-- The bounding box of a mapped box.
function M.around(m, x0, y0, x1, y1)
	--: is(m, Affine)
	local ax, bx, cy, dy = m.a * x0, m.a * x1, m.c * y0, m.c * y1
	local ex, fx, gy, hy = m.b * x0, m.b * x1, m.d * y0, m.d * y1
	return min(ax, bx) + min(cy, dy) + m.e, min(ex, fx) + min(gy, hy) + m.f, max(ax, bx) + max(cy, dy) + m.e,
		max(ex, fx) + max(gy, hy) + m.f
end

return M
