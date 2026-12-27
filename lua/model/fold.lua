-- A scene moved and scaled so that numbers of 32 bits are enough for it on a graphics card, the computer's or a browser's.
--
--   fold.fold(least, most) -> a Fold for the scene with this box around it
--   fold.folded(fold, to_screen, eye) -> to_screen and the eye for the folded scene
local M = {}

local huge, max = math.huge, math.max

-- A point p of the scene is at scale * (p - center).
--: Fold = { scale = Number, center = List(Number) }

-- How a scene is moved and scaled before its numbers get 32 bits: its middle to the origin, and its size to between
-- 1 and 2, by a power of two so that the scale rounds nothing. A node that is far from the origin then leaves its
-- corners their digits, which a card would spend on the distance.
function M.fold(least, most)
	--: is(least, List(Number)); is(most, List(Number))
	local size, center = 0, {}
	--: is(center, List(Number))
	for axis = 1, 3 do
		local low, high = least[axis] or 0, most[axis] or 0
		size, center[axis] = max(size, high - low), low + (high - low) / 2
	end
	local scale = 1
	if size > 0 and size < huge then
		while size * scale >= 2 do scale = scale / 2 end
		while size * scale < 1 do scale = scale * 2 end
	end
	return { scale = scale, center = center }
end
--: is_function(M.fold, { List(Number), List(Number) }, { Fold })

-- A projection of the scene as one of the folded scene: to_screen and where the eye is.
function M.folded(fold, to_screen, eye)
	--: is(fold, Fold); is(to_screen, List(Number)); is(eye, List(Number))
	local out, c, s = {}, fold.center, fold.scale
	--: is(out, List(Number))
	for i = 1, 12 do out[#out + 1] = (to_screen[i] or 0) / s end
	for row = 1, 4 do
		local x, y, z = to_screen[row] or 0, to_screen[row + 4] or 0, to_screen[row + 8] or 0
		out[#out + 1] = (to_screen[row + 12] or 0) + x * (c[1] or 0) + y * (c[2] or 0) + z * (c[3] or 0)
	end
	return out, { s * ((eye[1] or 0) - (c[1] or 0)), s * ((eye[2] or 0) - (c[2] or 0)), s * ((eye[3] or 0) - (c[3] or 0)) }
end
--: is_function(M.folded, { Fold, List(Number), List(Number) }, { List(Number), List(Number) })

return M
