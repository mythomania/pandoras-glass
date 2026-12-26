-- The color behind what is selected, so that it is recognized over anything: a window can be seen through, and nobody knows what is behind it.
--
--   highlight.of(ink, paper, accent) -> Highlight: fill: opaque, the accent as far as the letters stay readable on it; edge: for a line around it, of the letters' color
--     Fill and edge have a contrast of at least CONTRAST. Whatever is behind can't be close to both, so one of them has a contrast of at least the root of that with it.
--   highlight.contrast(one, other) -> as WCAG 2.2 has it, from 1 to 21; transparency is ignored
local code_colors = require("ui.code_colors")

local M = {}

local floor, max, min = math.floor, math.max, math.min

-- 3 with anything behind, which is what WCAG 2.2 asks for controls and states (1.4.11), and 9 for the letters, where it asks for 4.5.
M.CONTRAST = 9
-- And the least for each of the syntax colors. The faintest have 5 on the paper itself; where what is behind can be seen, all letters have some of the paper's color around them, too.
M.COLORED = 4
-- The fill has no more of the accent than this, and no less than the other, so that it always has some color.
local MOST, LEAST = 0.7, 0.15

local function linear(c)
	--: is(c, Number)
	c = c / 255
	return c <= 0.04045 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4
end
--: is_function(linear, { Number }, { Number })

local function light(color)
	--: is(color, Number)
	return 0.2126 * linear(floor(color / 65536) % 256) + 0.7152 * linear(floor(color / 256) % 256) + 0.0722 * linear(color % 256)
end
--: is_function(light, { Number }, { Number })

function M.contrast(one, other)
	--: is(one, Number); is(other, Number)
	local a, b = light(one), light(other)
	return (max(a, b) + 0.05) / (min(a, b) + 0.05)
end
--: is_function(M.contrast, { Number, Number }, { Number })

local function mixed(one, other, part)
	--: is(one, Number); is(other, Number); is(part, Number)
	local out = 0xff000000
	for _, place in ipairs({ 65536, 256, 1 }) do out = out + floor(floor(one / place) % 256 * part + floor(other / place) % 256 * (1 - part) + 0.5) * place end
	return out
end
--: is_function(mixed, { Number, Number, Number }, { Number })

--: Highlight = { fill = Number, edge = Number }
function M.of(ink, paper, accent)
	--: is(ink, Number); is(paper, Number); is(accent, Number)
	local part, colors = MOST, code_colors.on(ink)
	local function is_readable(fill)
		--: is(fill, Number)
		if M.contrast(ink, fill) < M.CONTRAST then return false end
		for _, one in pairs(colors) do if M.contrast(one, fill) < M.COLORED then return false end end
		return true
	end
	while part > LEAST and not is_readable(mixed(accent, paper, part)) do part = part - 0.01 end
	return { fill = mixed(accent, paper, max(part, LEAST)), edge = 0xff000000 + ink % 2 ^ 24 }
end
--: is_function(M.of, { Number, Number, Number }, { Highlight })

return M
