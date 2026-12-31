-- How a picture fills a box that isn't of its own size. The same for a window, a background, a frame around something, and small pictures in lists.
--
--   filling.MODES: the ids, in the order in which people see them
--     fit: as large as it can be with all of it visible. cover: as small as it can be without empty space; what sticks out isn't seen. stretch: as large as the box, whatever its shape was
--     center: at its own size. tile: at its own size, again and again from the top left. mirrored_tile: the same, and every second one is mirrored, so that their edges fit each other
--     nine_patch: cut into nine parts. The corners stay as they are, the edges are stretched along the box, and the middle in both directions. tiled_nine_patch: edges and middle are repeated instead
--   filling.is_mode(id), filling.is_nine(mode), filling.is_tiled(mode)
--   filling.place(mode, w, h, box_w, box_h, scale) -> x, y, wide, high: where a picture of w by h is in the box, or the first one of its tiles. scale: of its own size, for the modes that have that
--   filling.css(mode, wide) -> position, size, repeat: the same in CSS, where wide is how wide the picture is at that scale, as CSS has it. Not for nine parts, which are a border-image
--   filling.insets(given, w, h) -> how wide the edges of nine parts are (top, right, bottom, left), in whole pixels of the picture, with a middle between them. given: nil: a third of its shorter side
--   filling.along(mode, size, room, scale, first, last, repeats) -> f(at) -> which place of the picture is seen there: in one direction, for stretch, tiles and nine parts. size: of the picture, not mirrored. room: of the box
--     first, last: the insets in this direction. repeats: how much larger than in the picture a repeated middle is, before it's made to fit a whole number of times
--
-- Whoever hands over a picture for mirrored_tile makes it of two by two (image.background_pixels), as CSS can't mirror one.
local M = {}

local floor, max, min = math.floor, math.max, math.min

M.FIT_MODES = { "fit", "cover", "stretch", "center", "tile", "mirrored_tile", "nine_patch", "tiled_nine_patch" }
--: is(M.FIT_MODES, List(String))
local IS_FIT_MODE = {} --: is(IS_FIT_MODE, Set(String))
for _, one in ipairs(M.FIT_MODES) do IS_FIT_MODE[one] = true end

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

function M.compute_image_rect(fit_mode, image_width, image_height, box_width, box_height, scale)
	--: is(fit_mode, String); is(image_width, Number); is(image_height, Number); is(box_width, Number); is(box_height, Number); is(scale, Number)
	--: returns(Number, Number, Number, Number)
	if fit_mode == "stretch" or M.is_nine_patch(fit_mode) then return 0, 0, box_width, box_height end
	if M.is_tiled(fit_mode) then return 0, 0, image_width * scale, image_height * scale end
	local fit_scale = fit_mode == "fit" and min(box_width / image_width, box_height / image_height) or fit_mode == "cover" and max(box_width / image_width, box_height / image_height) or scale
	local width, height = image_width * fit_scale, image_height * fit_scale
	return (box_width - width) / 2, (box_height - height) / 2, width, height
end

function M.get_css_background_values(mode, wide)
	--: is(mode, String); is(wide, Optional(String))
	--: returns(String, String, String)
	if mode == "fit" then return "center", "contain", "no-repeat" elseif mode == "cover" then return "center", "cover", "no-repeat" elseif mode == "stretch" then return "0 0", "100% 100%", "no-repeat" end
	return M.is_tiled(mode) and "0 0" or "center", wide or "auto", M.is_tiled(mode) and "repeat" or "no-repeat"
end

function M.normalize_slice_insets(requested_insets, image_width, image_height)
	--: is(requested_insets, Optional(List(Number))); is(image_width, Number); is(image_height, Number)
	--: returns(List(Number))
	local default_inset = floor(min(image_width, image_height) / 3)
	local insets = requested_insets or { default_inset, default_inset, default_inset, default_inset }
	local top, right, bottom, left = insets[1] or 0, insets[2] or 0, insets[3] or 0, insets[4] or 0
	local function clamp_pair(one, other, size)
		--: is(one, Number); is(other, Number); is(size, Number)
		--: returns(Number, Number)
		one = max(0, min(size - 1, floor(one + 0.5)))
		return one, max(0, min(size - 1 - one, floor(other + 0.5)))
	end
	left, right = clamp_pair(left, right, image_width)
	top, bottom = clamp_pair(top, bottom, image_height)
	return { top, right, bottom, left }
end

function M.create_axis_mapping(fit_mode, image_length, box_length, scale, start_inset, end_inset, tile_scale)
	--: is(fit_mode, String); is(image_length, Number); is(box_length, Number); is(scale, Number); is(start_inset, Number); is(end_inset, Number); is(tile_scale, Number)
	--: returns(Function({ Number }, { Number }))
	if M.is_tiled(fit_mode) then
		return function(at)
			local place = at / scale
			local number = floor(place / image_length)
			place = place - number * image_length
			return fit_mode == "mirrored_tile" and number % 2 == 1 and image_length - place or place
		end
	elseif not M.is_nine_patch(fit_mode) then return function(at) return at * image_length / box_length end end
	-- As draw.paint has it: edges that don't fit are made smaller together.
	local inset_scale = (start_inset + end_inset) * scale > box_length and box_length / ((start_inset + end_inset) * scale) or 1
	local middle_start, middle_end, middle = start_inset * scale * inset_scale, box_length - end_inset * scale * inset_scale, image_length - start_inset - end_inset
	local tile_count = fit_mode == "tiled_nine_patch" and max(1, floor((middle_end - middle_start) / (middle * tile_scale) + 0.5)) or 1
	return function(at)
		if at < middle_start then return at / (scale * inset_scale) elseif at >= middle_end then return image_length - (box_length - at) / (scale * inset_scale) end
		return start_inset + (at - middle_start) / (middle_end - middle_start) * tile_count % 1 * middle
	end
end

return M
