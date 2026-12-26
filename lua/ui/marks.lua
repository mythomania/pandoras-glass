-- The symbols that are part of controls, as in browsers: checkmarks, and arrows for things that
-- open. Drawn in the color of the surrounding text, with the same shapes in windows and pages.
--
--   marks.of(name, rtl) -> mark: size: of its square, relative to the height of the surrounding text; the tick of a checkbox fills the
--     box instead. points: its corners as fractions of the square, clockwise, y down
--   marks.polygon(mark) -> the same for clip-path in a style sheet

local M = {}

--: Corner = { Number, Number }
--: Mark = { size = Number, points = List(Corner) }

local MARKS = {
	-- checked, and partly checked
	tick = { size = 0.75, points = { { 0.12, 0.52 }, { 0.26, 0.38 }, { 0.42, 0.54 }, { 0.74, 0.2 }, { 0.88, 0.34 }, { 0.42, 0.82 } } },
	dash = { size = 0.75, points = { { 0.2, 0.4 }, { 0.8, 0.4 }, { 0.8, 0.6 }, { 0.2, 0.6 } } },
	-- selected radio button
	dot = { size = 0.75, points = {} },
	-- opens something below, or to the side
	down = { size = 0.625, points = { { 0, 0.2 }, { 1, 0.2 }, { 0.5, 0.8 } } },
	beside = { size = 0.625, points = { { 0.2, 0 }, { 0.8, 0.5 }, { 0.2, 1 } } },
}
--: is(MARKS, Map(String, Mark))
for i = 0, 23 do
	local angle, dot = i * math.pi / 12, MARKS.dot
	if dot then dot.points[i + 1] = { 0.5 + 0.28 * math.sin(angle), 0.5 - 0.28 * math.cos(angle) } end
end

local back = {}
--: is(back, Map(String, Mark))

function M.of(name, rtl)
	--: is(name, String)
	--: is(rtl, Boolean)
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
	local other = { size = mark.size, points = points }
	--: is(other, Mark)
	back[name] = other
	return other
end
--: is_function(M.of, { String, Boolean }, { Mark })

local function percent(x)
	--: is(x, Number)
	return x == 0 and "0" or (("%.2f"):format(x * 100):gsub("%.?0+$", "")) .. "%"
end

function M.polygon(mark)
	--: is(mark, Mark)
	local out = {}
	--: is(out, List(String))
	for i, p in ipairs(mark.points) do out[i] = percent(p[1]) .. " " .. percent(p[2]) end
	return "polygon(" .. table.concat(out, ", ") .. ")"
end
--: is_function(M.polygon, { Mark }, { String })

return M
