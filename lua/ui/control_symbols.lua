-- The symbols that are part of controls, as in browsers: checkmarks, and arrows for things that
-- open. Drawn in the color of the surrounding text, with the same shapes in windows and pages.
--
--   marks.of(name, rtl) -> mark: size: of its square, relative to the height of the surrounding text; the tick of a checkbox fills the
--     box instead. points: its corners as fractions of the square, clockwise, y down
--   marks.polygon(mark) -> the same for clip-path in a style sheet
local types = require("ui.layouts.layout_interface")

local M = {}

--: Corner = { Number, Number }
--: Mark = { size = Number, points = List(Corner) }

local round = {} --: is(round, List(Corner))
for i = 0, 23 do
	local angle = i * math.pi / 12
	local corner = { 0.5 + 0.28 * math.sin(angle), 0.5 - 0.28 * math.cos(angle) } --: is(corner, Corner)
	round[#round + 1] = corner
end
local MARKS = {
	-- checked, and partly checked
	tick = { size = 0.75, points = { { 0.12, 0.52 }, { 0.26, 0.38 }, { 0.42, 0.54 }, { 0.74, 0.2 }, { 0.88, 0.34 }, { 0.42, 0.82 } } },
	dash = { size = 0.75, points = { { 0.2, 0.4 }, { 0.8, 0.4 }, { 0.8, 0.6 }, { 0.2, 0.6 } } },
	-- selected radio button
	dot = { size = 0.75, points = round },
	-- opens something below, or to the side
	down = { size = 0.625, points = { { 0, 0.2 }, { 1, 0.2 }, { 0.5, 0.8 } } },
	beside = { size = 0.625, points = { { 0.2, 0 }, { 0.8, 0.5 }, { 0.2, 1 } } },
}
--: is(MARKS, Map(String, Mark))

local back = {}
--: is(back, Map(String, Mark))

function M.get_symbol(name, rtl)
	--: is(name, String)
	--: is(rtl, Boolean)
	--: returns(Mark)
	local mark = MARKS[name] or error("there is no mark " .. name, 0)
	if not rtl or name ~= "beside" then return mark end
	local known = back[name]
	if known then return known end
	local points = {}
	--: is(points, List(Corner))
	for i, p in ipairs(mark.points) do
		local x, y = p[1], p[2]
		local corner = { 1 - x, y }
		--: is(corner, Corner)
		points[i] = corner
	end
	local other_mark = { size = mark.size, points = points }
	--: is(other_mark, Mark)
	back[name] = other_mark
	return other_mark
end

function M.polygon(mark)
	--: is(mark, Mark)
	--: returns(String)
	local parts = {}
	--: is(parts, List(String))
	for i, p in ipairs(mark.points) do parts[i] = types.format_percentage(p[1]) .. " " .. types.format_percentage(p[2]) end
	return "polygon(" .. table.concat(parts, ", ") .. ")"
end

return M
