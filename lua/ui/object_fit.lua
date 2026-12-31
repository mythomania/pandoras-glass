-- How a picture fills a box with a different size, for windows, backgrounds, borders and small pictures in lists. The modes:
-- "fit": as large as possible with all of it visible. "cover": as small as possible without empty space, and cut off at the edges.
-- "stretch": the size of the box, regardless of the aspect ratio. "center": its original size.
-- "tile": its original size, repeated from the top left corner. "mirrored_tile": the same, with every second tile mirrored so that the
-- edges match.
-- "nine_patch": divided into nine parts. The corners keep their size, the edges are stretched along the box, and the middle is stretched in
-- both directions. "tiled_nine_patch": the edges and the middle are repeated instead.
--
-- CSS can't mirror pictures, so the picture for "mirrored_tile" must already contain two by two tiles (image.background_pixels).
local M = {}

local floor, max, min = math.floor, math.max, math.min

M.FIT_MODES = { "fit", "cover", "stretch", "center", "tile", "mirrored_tile", "nine_patch", "tiled_nine_patch" }
--: is(M.FIT_MODES, List(String))
local IS_FIT_MODE = {} --: is(IS_FIT_MODE, Set(String))
for _, fit_mode in ipairs(M.FIT_MODES) do IS_FIT_MODE[fit_mode] = true end

function M.is_fit_mode(id)
	--: is(id, String)
	--: returns(Boolean)
	return IS_FIT_MODE[id] == true
end

function M.is_nine_patch(mode)
	--: is(mode, String)
	--: returns(Boolean)
	return mode == "nine_patch" or mode == "tiled_nine_patch"
end

function M.is_tiled(mode)
	--: is(mode, String)
	--: returns(Boolean)
	return mode == "tile" or mode == "mirrored_tile"
end

-- Returns the position and the size of the picture in the box, or those of the first tile. scale: that of the picture, for modes that keep
-- the original size.
function M.compute_image_rect(fit_mode, image_width, image_height, box_width, box_height, scale)
	--: is(fit_mode, String); is(image_width, Number); is(image_height, Number); is(box_width, Number); is(box_height, Number); is(scale, Number)
	--: returns(Number, Number, Number, Number)
	if fit_mode == "stretch" or M.is_nine_patch(fit_mode) then return 0, 0, box_width, box_height end
	if M.is_tiled(fit_mode) then return 0, 0, image_width * scale, image_height * scale end
	local fit_scale = fit_mode == "fit" and min(box_width / image_width, box_height / image_height) or fit_mode == "cover" and max(box_width / image_width, box_height / image_height) or scale
	local width, height = image_width * fit_scale, image_height * fit_scale
	return (box_width - width) / 2, (box_height - height) / 2, width, height
end

-- Returns background-position, background-size and background-repeat. image_width_css: the width of the picture at its scale, as a CSS
-- length. Nine-patch pictures need a border-image instead.
function M.get_css_background_values(mode, image_width_css)
	--: is(mode, String); is(image_width_css, Optional(String))
	--: returns(String, String, String)
	if mode == "fit" then return "center", "contain", "no-repeat" elseif mode == "cover" then return "center", "cover", "no-repeat" elseif mode == "stretch" then return "0 0", "100% 100%", "no-repeat" end
	return M.is_tiled(mode) and "0 0" or "center", image_width_css or "auto", M.is_tiled(mode) and "repeat" or "no-repeat"
end

-- Returns the widths of the edges of a nine-patch picture (top, right, bottom, left) in whole pixels of the picture, with at least some
-- space between them. requested_insets: nil for a third of the shorter side.
function M.normalize_slice_insets(requested_insets, image_width, image_height)
	--: is(requested_insets, Optional(List(Number))); is(image_width, Number); is(image_height, Number)
	--: returns(List(Number))
	local default_inset = floor(min(image_width, image_height) / 3)
	local insets = requested_insets or { default_inset, default_inset, default_inset, default_inset }
	local top, right, bottom, left = insets[1] or 0, insets[2] or 0, insets[3] or 0, insets[4] or 0
	local function clamp_pair(start_size, end_size, size)
		--: is(start_size, Number); is(end_size, Number); is(size, Number)
		--: returns(Number, Number)
		start_size = max(0, min(size - 1, floor(start_size + 0.5)))
		return start_size, max(0, min(size - 1 - start_size, floor(end_size + 0.5)))
	end
	left, right = clamp_pair(left, right, image_width)
	top, bottom = clamp_pair(top, bottom, image_height)
	return { top, right, bottom, left }
end

-- Returns a function that converts a position in the box to one in the picture, for one axis, for the modes that stretch, repeat or divide
-- the picture. image_length: without the mirrored tile. start_inset, end_inset: the widths of the edges on this axis. tile_scale: the scale
-- of a repeated middle before it's adjusted to fit a whole number of times.
function M.create_axis_mapping(fit_mode, image_length, box_length, scale, start_inset, end_inset, tile_scale)
	--: is(fit_mode, String); is(image_length, Number); is(box_length, Number); is(scale, Number); is(start_inset, Number); is(end_inset, Number); is(tile_scale, Number)
	--: returns(Function({ Number }, { Number }))
	if M.is_tiled(fit_mode) then
		return function(position)
			local scaled_position = position / scale
			local number = floor(scaled_position / image_length)
			scaled_position = scaled_position - number * image_length
			return fit_mode == "mirrored_tile" and number % 2 == 1 and image_length - scaled_position or scaled_position
		end
	elseif not M.is_nine_patch(fit_mode) then return function(position) return position * image_length / box_length end end
	-- As in draw.paint, edges that don't fit are scaled down together.
	local inset_scale = (start_inset + end_inset) * scale > box_length and box_length / ((start_inset + end_inset) * scale) or 1
	local middle_start, middle_end, middle = start_inset * scale * inset_scale, box_length - end_inset * scale * inset_scale, image_length - start_inset - end_inset
	local tile_count = fit_mode == "tiled_nine_patch" and max(1, floor((middle_end - middle_start) / (middle * tile_scale) + 0.5)) or 1
	return function(position)
		if position < middle_start then return position / (scale * inset_scale) elseif position >= middle_end then return image_length - (box_length - position) / (scale * inset_scale) end
		return start_inset + (position - middle_start) / (middle_end - middle_start) * tile_count % 1 * middle
	end
end

return M
