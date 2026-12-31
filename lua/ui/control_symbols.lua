-- The symbols in controls, such as checkmarks and arrows, with the same shapes in windows and pages. They have the color of the text around
-- them.
local layout_interface = require("ui.layouts.layout_interface")

local M = {}

--: SymbolPoint = { Number, Number }
-- size_em: the side of its square, relative to the size of the text around it. The checkmark of a checkbox fills the box instead. points:
-- the corners relative to the size of the square, clockwise, with y downward.
--: ControlSymbol = { size_em = Number, points = List(SymbolPoint) }

local circle_points = {} --: is(circle_points, List(SymbolPoint))
for i = 0, 23 do
	local angle = i * math.pi / 12
	local corner = { 0.5 + 0.28 * math.sin(angle), 0.5 - 0.28 * math.cos(angle) } --: is(corner, SymbolPoint)
	circle_points[#circle_points + 1] = corner
end
local SYMBOLS = {
	-- Checked, and partly checked.
	tick = { size_em = 0.75, points = { { 0.12, 0.52 }, { 0.26, 0.38 }, { 0.42, 0.54 }, { 0.74, 0.2 }, { 0.88, 0.34 }, { 0.42, 0.82 } } },
	dash = { size_em = 0.75, points = { { 0.2, 0.4 }, { 0.8, 0.4 }, { 0.8, 0.6 }, { 0.2, 0.6 } } },
	-- A selected radio button.
	dot = { size_em = 0.75, points = circle_points },
	-- Opens something below or beside.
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
	local symbol = SYMBOLS[symbol_name] or error("there is no mark " .. symbol_name, 0)
	if not is_right_to_left or symbol_name ~= "beside" then return symbol end
	local control_symbol = mirrored_symbols[symbol_name]
	if control_symbol then return control_symbol end
	local points = {}
	--: is(points, List(SymbolPoint))
	for i, point in ipairs(symbol.points) do
		local x, y = point[1], point[2]
		local corner = { 1 - x, y }
		--: is(corner, SymbolPoint)
		points[i] = corner
	end
	local other_mark = { size_em = symbol.size_em, points = points }
	--: is(other_mark, ControlSymbol)
	mirrored_symbols[symbol_name] = other_mark
	return other_mark
end

-- Returns the symbol as a value for clip-path.
function M.format_css_polygon(symbol)
	--: is(symbol, ControlSymbol)
	--: returns(String)
	local parts = {}
	--: is(parts, List(String))
	for i, point in ipairs(symbol.points) do parts[i] = layout_interface.format_percentage(point[1]) .. " " .. layout_interface.format_percentage(point[2]) end
	return "polygon(" .. table.concat(parts, ", ") .. ")"
end

return M
