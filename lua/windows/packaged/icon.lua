-- Renders the program's icon: three cards of clear glass, fanned out, the right one in front. Each card hides what is behind it. Writes
-- these files in data/built_from_source: windows/pdog.ico for Windows, pdog.png for Linux desktops, and tray.ico, which has darker edges,
-- for notification areas (pdog.icon_file). lua/built_from_source/luajit.lua puts pdog.ico into the .exe files, also if it was replaced with
-- another icon.
--
--   bin/luajit lua/windows/packaged/icon.lua
local root = arg[0]:match("^(.*)/lua/windows/packaged/[^/]*$") or "."
local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local system = dofile(root .. "/lua/platform.lua")({ root = root, log = print, create_vector_operation_compiler = require("pdog.startup.vector_operation_compiler_implementation").create_vector_operation_compiler })

-- Lengths are in 64ths of the icon's width.
local HALF_WIDTH, HALF_HEIGHT, CORNER_RADIUS, BEVEL_WIDTH = 12, 21, 5.5, 2.6
local PIVOT_X, PIVOT_Y, PIVOT_OFFSET_Y = 32, 56, 27 -- the point the cards turn around, and how far it is below their centers
local CARD_ANGLE = math.rad(23)
local CARD_ANGLES = { CARD_ANGLE, 0, -CARD_ANGLE } -- from the front to the back
local DARKENING_PER_CARD = 0.07 -- each card than the one in front of it
-- The darkness, from 0 to 1, of the line around the cards, and of a card next to the one in front of it. In a notification area, the icon
-- is small and often on a light background.
local DEFAULT_EDGE_STYLE, TRAY_EDGE_STYLE = { outline = 0.4, beside_front = 0.38 }, { outline = 0.9, beside_front = 0.75 }
local DARK_COLOR = { 34, 40, 52 }

local exp, sqrt, max, min = math.exp, math.sqrt, math.max, math.min
local COS, SIN = {}, {}
for i, turn in ipairs(CARD_ANGLES) do COS[i], SIN[i] = math.cos(turn), math.sin(turn) end

local function clamp_to_unit(value) return max(0, min(1, value)) end
-- Increases from 0 at edge_start to 1 at edge_end, which may be smaller than edge_start.
local function smoothstep(edge_start, edge_end, value)
	value = clamp_to_unit((value - edge_start) / (edge_end - edge_start))
	return value * value * (3 - 2 * value)
end
-- Converts a point to coordinates relative to the center of a card.
local function to_card_coordinates(card_index, x, y)
	x, y = x - PIVOT_X, y - PIVOT_Y
	return x * COS[card_index] + y * SIN[card_index], y * COS[card_index] - x * SIN[card_index] + PIVOT_OFFSET_Y
end
-- Returns the distance of a point from the edge of a card, which is negative inside.
local function compute_signed_distance(card_index, x, y)
	local local_x, local_y = to_card_coordinates(card_index, x, y)
	local_x, local_y = math.abs(local_x) - HALF_WIDTH + CORNER_RADIUS, math.abs(local_y) - HALF_HEIGHT + CORNER_RADIUS
	return sqrt(max(local_x, 0) ^ 2 + max(local_y, 0) ^ 2) + min(max(local_x, local_y), 0) - CORNER_RADIUS
end

-- Returns the amounts of white and of dark at a point of a card, from 0 to 1. inner_distance: To the edge of the card. front_distance: To
-- the nearest card in front of it; nil for the front card.
local function shade_glass(edge_style, card_index, x, y, inner_distance, front_distance, outline_width)
	local epsilon = 0.05
	local slope_x, slope_y = (compute_signed_distance(card_index, x + epsilon, y) - compute_signed_distance(card_index, x - epsilon, y)) / (2 * epsilon), (compute_signed_distance(card_index, x, y + epsilon) - compute_signed_distance(card_index, x, y - epsilon)) / (2 * epsilon)
	local steepness = 1 - clamp_to_unit(inner_distance / BEVEL_WIDTH)
	local normal_x, normal_y, normal_z = slope_x * steepness, slope_y * steepness, sqrt(1 - steepness * steepness)
	local local_x, local_y = to_card_coordinates(card_index, x, y)
	local light_factor = -0.6 * slope_x - 0.8 * slope_y -- the light is at the top left
	local dark = 0.10 + 0.42 * steepness ^ 2.2 * (1 - 0.5 * clamp_to_unit(light_factor)) + 0.05 * clamp_to_unit(local_y / HALF_HEIGHT + 0.3)
	if front_distance then dark = dark + edge_style.beside_front * exp(-max(front_distance, 0) / 1.6) end
	local light = 0.10 + 0.16 * smoothstep(HALF_HEIGHT, -HALF_HEIGHT, local_y)
	-- Two slanted streaks, which bend at the edge.
	local streak_position = local_x * 0.8 + local_y * 0.6 + (normal_x * 0.8 + normal_y * 0.6) * 5
	light = light + 0.50 * smoothstep(-9.5, -7.5, streak_position) * smoothstep(-1.5, -3.5, streak_position) + 0.28 * smoothstep(0, 1, streak_position) * smoothstep(3, 2, streak_position)
	-- The rim, where the light enters and leaves the glass.
	light = light + smoothstep(0, 0.25, inner_distance) * smoothstep(1.5, 0.45, inner_distance) * (0.95 * clamp_to_unit(light_factor) ^ 1.5 + 0.7 * clamp_to_unit(-light_factor) ^ 2.5 + 0.12)
	light = light + 0.9 * clamp_to_unit(-0.42 * normal_x - 0.56 * normal_y + 0.71 * normal_z) ^ 40 * smoothstep(0, 0.5, steepness)
	light = light + 0.22 * clamp_to_unit(-light_factor) ^ 2 * smoothstep(BEVEL_WIDTH * 2, BEVEL_WIDTH * 0.6, inner_distance) * smoothstep(0.4, 1.4, inner_distance)
	local card_darkening = DARKENING_PER_CARD * (card_index - 1)
	dark, light = dark + (1 - dark) * card_darkening, light * (1 - card_darkening)
	local outline_strength = edge_style.outline * smoothstep(0.55 * outline_width, 0.1 * outline_width, inner_distance)
	return clamp_to_unit(light * (1 - 0.9 * outline_strength)), clamp_to_unit(dark + (1 - dark) * outline_strength * 0.8)
end
local function shade_shadow(edge_style, x, y, outline_width)
	local shadow_distance, nearest_distance = math.huge, math.huge
	for card_index = 1, #CARD_ANGLES do shadow_distance, nearest_distance = min(shadow_distance, compute_signed_distance(card_index, x, y - 1.2)), min(nearest_distance, compute_signed_distance(card_index, x, y)) end
	local dark = 0.22 * exp(-max(shadow_distance, 0) / 1.1)
	return 0, clamp_to_unit(dark + (1 - dark) * edge_style.outline * 0.75 * exp(-max(nearest_distance, 0) / (0.45 * outline_width)))
end
local function shade_point(edge_style, x, y, outline_width)
	local front_distance
	for card_index = 1, #CARD_ANGLES do
		local signed_distance = compute_signed_distance(card_index, x, y)
		if signed_distance < 0 then return shade_glass(edge_style, card_index, x, y, -signed_distance, front_distance, outline_width) end
		front_distance = min(front_distance or signed_distance, signed_distance)
	end
	return shade_shadow(edge_style, x, y, outline_width)
end

-- Returns red, green, blue and alpha of a pixel, from 0 to 255. The colors aren't multiplied by alpha.
local function render_pixel(edge_style, side_px, pixel_x, pixel_y)
	local samples_per_side = side_px > 48 and 4 or 16
	local outline_width = side_px >= 48 and 1 or side_px > 16 and 1.8 or 3 -- wider where it would be lost
	local color_sum, alpha_sum = { 0, 0, 0 }, 0
	for sample_index = 0, samples_per_side * samples_per_side - 1 do
		local light, dark = shade_point(edge_style, (pixel_x + (sample_index % samples_per_side + 0.5) / samples_per_side) * 64 / side_px, (pixel_y + (math.floor(sample_index / samples_per_side) + 0.5) / samples_per_side) * 64 / side_px, outline_width)
		dark = dark * (1 - light)
		for channel = 1, 3 do color_sum[channel] = color_sum[channel] + 255 * light + DARK_COLOR[channel] * dark end
		alpha_sum = alpha_sum + light + dark
	end
	local mean_alpha = math.floor(alpha_sum / (samples_per_side * samples_per_side) * 255 + 0.5)
	if mean_alpha == 0 then return 0, 0, 0, 0 end
	for channel = 1, 3 do color_sum[channel] = math.floor(color_sum[channel] / alpha_sum + 0.5) end
	return color_sum[1], color_sum[2], color_sum[3], mean_alpha
end

local function encode_little_endian(value, byte_count)
	local characters = {}
	for byte_index = 1, byte_count do characters[byte_index], value = string.char(value % 256), math.floor(value / 256) end
	return table.concat(characters)
end

-- Returns a bitmap as .ico files contain it (https://learn.microsoft.com/en-us/windows/win32/menurc/resources-in-ico-files): the rows from
-- bottom to top, and then a mask, which is empty because the image has an alpha channel.
local function encode_bitmap(edge_style, side_px)
	local rows = { encode_little_endian(40, 4), encode_little_endian(side_px, 4), encode_little_endian(side_px * 2, 4), encode_little_endian(1, 2), encode_little_endian(32, 2), ("\0"):rep(24) }
	for y = side_px - 1, 0, -1 do
		for x = 0, side_px - 1 do
			local red, green, blue, alpha = render_pixel(edge_style, side_px, x, y)
			rows[#rows + 1] = string.char(blue, green, red, alpha)
		end
	end
	return table.concat(rows) .. ("\0"):rep(math.ceil(side_px / 32) * 4 * side_px)
end
local function encode_png(side_px)
	local pixels = system.memory.UInt32s(side_px * side_px)
	for y = 0, side_px - 1 do
		for x = 0, side_px - 1 do
			local red, green, blue, alpha = render_pixel(DEFAULT_EDGE_STYLE, side_px, x, y)
			local function premultiply(value) return math.floor(value * alpha / 255 + 0.5) end
			pixels:set(y * side_px + x, alpha * 2 ^ 24 + premultiply(red) * 65536 + premultiply(green) * 256 + premultiply(blue))
		end
	end
	return modules.require("draw.png_encoder")(system.memory).encode_image({ pixels = pixels, width = side_px, height = side_px }, {})
end

local function write_icon_file(file_name, bytes)
	local file = assert(io.open(root .. "/data/built_from_source/" .. file_name, "wb"))
	file:write(bytes)
	file:close()
end
local function encode_icon_file(edge_style, side_lengths_px)
	local directory_parts, image_parts, image_offset = { encode_little_endian(0, 2), encode_little_endian(1, 2), encode_little_endian(#side_lengths_px, 2) }, {}, 6 + 16 * #side_lengths_px
	for image_index, side_px in ipairs(side_lengths_px) do
		image_parts[image_index] = side_px < 256 and encode_bitmap(edge_style, side_px) or encode_png(side_px)
		directory_parts[#directory_parts + 1] = encode_little_endian(side_px % 256, 1):rep(2) .. "\0\0" .. encode_little_endian(1, 2) .. encode_little_endian(32, 2) .. encode_little_endian(#image_parts[image_index], 4) .. encode_little_endian(image_offset, 4)
		image_offset = image_offset + #image_parts[image_index]
	end
	return table.concat(directory_parts) .. table.concat(image_parts)
end

write_icon_file("windows/pdog.ico", encode_icon_file(DEFAULT_EDGE_STYLE, { 16, 20, 24, 32, 48, 256 }))
-- The sizes of common taskbars at scales of 1, 1.5 and 2.
write_icon_file("tray.ico", encode_icon_file(TRAY_EDGE_STYLE, { 16, 22, 24, 32, 48 }))
write_icon_file("pdog.png", encode_png(256))
