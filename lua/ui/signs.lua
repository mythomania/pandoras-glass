-- The signs on the buttons of a player, such as play and pause.
--
--   signs.SIGNS[name] -> strokes: lines, each a list of x, y, x, y, … in a square of 16 logical pixels; wide: how wide they are drawn
local M = {}

-- A triangle that points to the right from x on, `long` wide and 2 * half high, in the middle of the square.
local function arrow(x, long, half)
	--: is(x, Number); is(long, Number); is(half, Number)
	local out = {} --: is(out, List(List(Number)))
	local count = math.ceil(half * 2)
	for i = 0, count do
		local y = -half + 2 * half * i / count
		local reach = math.abs(long) * (1 - math.abs(y) / half)
		out[#out + 1] = { x, 8 + y, x + (long < 0 and -reach or reach), 8 + y }
	end
	return out
end
--: is_function(arrow, { Number, Number, Number }, { List(List(Number)) })
local function joined(one, other)
	--: is(one, List(List(Number))); is(other, List(List(Number)))
	for _, each in ipairs(other) do one[#one + 1] = each end
	return one
end
--: is_function(joined, { List(List(Number)), List(List(Number)) }, { List(List(Number)) })
local function speaker() return { { 2, 6.5, 5, 6.5 }, { 2, 8, 6, 8 }, { 2, 9.5, 5, 9.5 }, { 5, 6.5, 8, 4, 8, 12, 5, 9.5 }, { 6.5, 6, 6.5, 10 } } end
--: is_function(speaker, {}, { List(List(Number)) })
-- What the signs are made of: strokes in a square of 16, and how wide they are.
--: Sign = { strokes = List(List(Number)), wide = Number }
local function sign(strokes, wide)
	--: is(strokes, List(List(Number))); is(wide, Number)
	return { strokes = strokes, wide = wide }
end
--: is_function(sign, { List(List(Number)), Number }, { Sign })
M.SIGNS = {
	play = sign(arrow(4, 9, 5), 1.4),
	pause = sign({ { 5, 3.5, 5, 12.5 }, { 11, 3.5, 11, 12.5 } }, 2.6),
	again = sign(joined(arrow(8, -4, 3), { { 8, 5, 10, 5, 12.5, 7, 12.5, 10, 10, 12.5, 5, 12.5, 3, 11 } }), 1.4),
	step_back = sign(joined(arrow(9, -6, 4), { { 12, 4, 12, 12 } }), 1.4),
	step_forward = sign(joined(arrow(7, 6, 4), { { 4, 4, 4, 12 } }), 1.4),
	sound = sign(joined(speaker(), { { 10.5, 6, 11.5, 8, 10.5, 10 }, { 12.5, 4, 14, 8, 12.5, 12 } }), 1.4),
	close = sign({ { 4.5, 4.5, 11.5, 11.5 }, { 11.5, 4.5, 4.5, 11.5 } }, 1.4),
	levels = sign({ { 4, 12.5, 4, 8.5 }, { 8, 12.5, 8, 3.5 }, { 12, 12.5, 12, 6.5 } }, 1.8),
	no_sound = sign(joined(speaker(), { { 10.5, 6, 14.5, 10 }, { 14.5, 6, 10.5, 10 } }), 1.4),
} --: is(M.SIGNS, Map(String, Sign))

return M
