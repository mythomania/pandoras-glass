-- Colors for a selection that is recognizable on any background, because a window can be translucent and what is behind it isn't known.
local code_colors = require("ui.code_colors")

local M = {}

local floor, max, min = math.floor, math.max, math.min

-- This gives a contrast of 3 to any background, which WCAG 2.2 requires for controls and states (1.4.11), and 9 for the text, for which it
-- requires 4.5.
M.MIN_TEXT_CONTRAST = 9
-- The minimum contrast of each syntax color. The faintest ones have 5 on the normal background. Where the window is translucent, all
-- letters also have a halo in the background color.
M.MIN_SYNTAX_COLOR_CONTRAST = 4
-- The minimum and maximum share of the accent color in the background, so that it always has some color.
local MAX_ACCENT_SHARE, MIN_ACCENT_SHARE = 0.7, 0.15

local function linear_from_srgb(channel)
	--: is(channel, Number)
	--: returns(Number)
	channel = channel / 255
	return channel <= 0.04045 and channel / 12.92 or ((channel + 0.055) / 1.055) ^ 2.4
end

-- Returns the relative luminance as defined in WCAG 2.2, from 0 to 1. Ignores transparency.
function M.compute_luminance(color)
	--: is(color, Number)
	--: returns(Number)
	return 0.2126 * linear_from_srgb(floor(color / 65536) % 256) + 0.7152 * linear_from_srgb(floor(color / 256) % 256) + 0.0722 * linear_from_srgb(color % 256)
end

-- Returns the contrast as defined in WCAG 2.2, from 1 to 21. Ignores transparency.
function M.compute_contrast(first_color, second_color)
	--: is(first_color, Number); is(second_color, Number)
	--: returns(Number)
	local a, b = M.compute_luminance(first_color), M.compute_luminance(second_color)
	return (max(a, b) + 0.05) / (min(a, b) + 0.05)
end

local function mix_colors(first_color, second_color, first_share)
	--: is(first_color, Number); is(second_color, Number); is(first_share, Number)
	--: returns(Number)
	local mixed_color = 0xff000000
	for _, channel_factor in ipairs({ 65536, 256, 1 }) do mixed_color = mixed_color + floor(floor(first_color / channel_factor) % 256 * first_share + floor(second_color / channel_factor) % 256 * (1 - first_share) + 0.5) * channel_factor end
	return mixed_color
end

-- background_color: opaque, with as much of the accent color as possible while the text stays readable. outline_color: for a line around
-- it, in the color of the text.
-- The two have a contrast of at least MIN_TEXT_CONTRAST. No background can be similar to both, so one of them has a contrast to it of at
-- least the square root of that.
--: Highlight = { background_color = Number, outline_color = Number }
function M.create_highlight(text_color, background_color, accent_color)
	--: is(text_color, Number); is(background_color, Number); is(accent_color, Number)
	--: returns(Highlight)
	local accent_share, colors = MAX_ACCENT_SHARE, code_colors.get_syntax_colors(text_color)
	local function is_readable(fill)
		--: is(fill, Number)
		--: returns(Boolean)
		if M.compute_contrast(text_color, fill) < M.MIN_TEXT_CONTRAST then return false end
		for _, color in pairs(colors) do if M.compute_contrast(color, fill) < M.MIN_SYNTAX_COLOR_CONTRAST then return false end end
		return true
	end
	while accent_share > MIN_ACCENT_SHARE and not is_readable(mix_colors(accent_color, background_color, accent_share)) do accent_share = accent_share - 0.01 end
	return { background_color = mix_colors(accent_color, background_color, max(accent_share, MIN_ACCENT_SHARE)), outline_color = 0xff000000 + text_color % 2 ^ 24 }
end

return M
