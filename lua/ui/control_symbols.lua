-- The symbols that are part of controls, as in browsers: checkmarks, and arrows for things that
-- open. Drawn in the color of the surrounding text, with the same shapes in windows and pages.
--
--   marks.of(name, rtl) -> mark: size: of its square, relative to the height of the surrounding text; the tick of a checkbox fills the
--     box instead. points: its corners as fractions of the square, clockwise, y down
--   marks.polygon(mark) -> the same for clip-path in a style sheet
local layout_interface = require("ui.layouts.layout_interface")

local M = {}

--: SymbolPoint = { Number, Number }
--: ControlSymbol = { size_em = Number, points = List(SymbolPoint) }

local circle_points = {} --: is(circle_points, List(SymbolPoint))
for i = 0, 23 do
	local angle = i * math.pi / 12
	local corner = { 0.5 + 0.28 * math.sin(angle), 0.5 - 0.28 * math.cos(angle) } --: is(corner, SymbolPoint)
	circle_points[#circle_points + 1] = corner
end
local SYMBOLS = {
	-- checked, and partly checked
	tick = { size_em = 0.75, points = { { 0.12, 0.52 }, { 0.26, 0.38 }, { 0.42, 0.54 }, { 0.74, 0.2 }, { 0.88, 0.34 }, { 0.42, 0.82 } } },
	dash = { size_em = 0.75, points = { { 0.2, 0.4 }, { 0.8, 0.4 }, { 0.8, 0.6 }, { 0.2, 0.6 } } },
	-- selected radio button
	dot = { size_em = 0.75, points = circle_points },
	-- opens something below, or to the side
	down = { size_em = 0.625, points = { { 0, 0.2 }, { 1, 0.2 }, { 0.5, 0.8 } } },
	beside = { size_em = 0.625, points = { { 0.2, 0 }, { 0.8, 0.5 }, { 0.2, 1 } } },
}
--: is(SYMBOLS, Map(String, ControlSymbol))

local mirrored_symbols = {}
--: is(mirrored_symbols, Map(String, ControlSymbol))

function M.get_symbol(symbol_name, is_right_to_left)
	--: is(symbol_name, String)
	--: is(is_right_to_left, Boolean)
	--: returns(ControlSymbol)
	local mark = SYMBOLS[symbol_name] or error("there is no mark " .. symbol_name, 0)
	if not is_right_to_left or symbol_name ~= "beside" then return mark end
	local known = mirrored_symbols[symbol_name]
	if known then return known end
	local points = {}
	--: is(points, List(SymbolPoint))
	for i, p in ipairs(mark.points) do
		local x, y = p[1], p[2]
		local corner = { 1 - x, y }
		--: is(corner, SymbolPoint)
		points[i] = corner
	end
	local other_mark = { size_em = mark.size_em, points = points }
	--: is(other_mark, ControlSymbol)
	mirrored_symbols[symbol_name] = other_mark
	return other_mark
end

function M.format_css_polygon(symbol)
	--: is(symbol, ControlSymbol)
	--: returns(String)
	local parts = {}
	--: is(parts, List(String))
	for i, p in ipairs(symbol.points) do parts[i] = layout_interface.format_percentage(p[1]) .. " " .. layout_interface.format_percentage(p[2]) end
	return "polygon(" .. table.concat(parts, ", ") .. ")"
end

return M
