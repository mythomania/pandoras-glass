-- Pictures that fill a box (ui.object_fit) in CSS.
--
--   filling_css.filled_with(pictures, layer) -> what background-image, -position, -size and -repeat say of it. layer: a Picture of ui.style_sheets. pictures(name) -> { address, w, h }, or nil
--   filling_css.frame_of(pictures, layer) -> a declaration of border-image, for one in nine parts
--   filling_css.fills(layers, pictures) -> declarations for an element's own style
local object_fit = require("ui.object_fit")
local style_sheets = require("ui.style_sheets")
local layout_interface = require("ui.layouts.layout_interface")

local M = {}

--: PictureResource = { url = String, width = Number, height = Number }
--: GetPictureResource = Function({ String }, { Optional(PictureResource) })

local format_rem, format_number = layout_interface.format_rem, layout_interface.format_number

local function get_picture(pictures, name)
	--: is(pictures, GetPictureResource)
	--: is(name, String)
	--: returns(PictureResource)
	return pictures(name) or error("nobody handed over the picture " .. name, 0)
end

local function format_css_url(pictures, name)
	--: is(pictures, GetPictureResource)
	--: is(name, String)
	--: returns(String)
	local address = get_picture(pictures, name).url:gsub('"', "%%22"):gsub("\\", "%%5C"):gsub("\n", "")
	return 'url("' .. address .. '")'
end

-- A picture that isn't cut into nine parts, as image, position, size and repeat.
function M.get_background_values(pictures, layer)
	--: is(pictures, GetPictureResource); is(layer, style_sheets.PictureLayer)
	--: returns(String, String, String, String)
	local width, scale, size = layer.image_width_rem, layer.scale, layer.natural_size
	local own = size and size[1] or get_picture(pictures, layer.picture_name).width
	local place, large, repeated = object_fit.get_css_background_values(layer.fit_mode, width and format_rem(width) or (scale or size) and format_number(own * (scale or 1)) .. "px" or nil)
	return format_css_url(pictures, layer.picture_name), place, large, repeated
end

local function format_side_values(numbers, unit)
	--: is(numbers, List(Number))
	--: is(unit, Function({ Number }, { String }))
	--: returns(String)
	local parts = {}
	--: is(parts, List(String))
	for i, n in ipairs(numbers) do parts[i] = unit(n) end
	return table.concat(parts, " ")
end

-- One in nine parts.
function M.create_border_image_declaration(pictures, layer)
	--: is(pictures, GetPictureResource); is(layer, style_sheets.PictureLayer)
	--: returns(String)
	local insets, scale, size = layer.slice_insets_px or {}, layer.scale or 1, layer.natural_size
	local image, cut = get_picture(pictures, layer.picture_name), {} --: is(cut, List(Number))
	-- The image can have fewer pixels than the picture.
	local across, down = image.width / (size and size[1] or image.width), image.height / (size and size[2] or image.height)
	for i, inset in ipairs(insets) do cut[i] = math.floor(inset * (i % 2 == 0 and across or down) + 0.5) end
	return ("border-image: %s %s fill / %s%s"):format(format_css_url(pictures, layer.picture_name), format_side_values(cut, format_number),
		layer.border_widths_rem and format_side_values(layer.border_widths_rem, format_rem) or format_side_values(insets, function(inset) return format_number(inset * scale) .. "px" end), layer.fit_mode == "tiled_nine_patch" and " round" or "")
end

-- What a plane is filled with, as declarations for its own style, since it can change with every zoom. One in nine parts is the last, as in looks.
function M.format_background_declarations(layers, pictures)
	--: is(layers, List(style_sheets.PictureLayer)); is(pictures, GetPictureResource)
	--: returns(String)
	local images, places, sizes, repeats, frame = {}, {}, {}, {}, "none" --: is(images, List(String)); is(places, List(String)); is(sizes, List(String)); is(repeats, List(String))
	for i = #layers, 1, -1 do
		local layer = layers[i]
		if layer then
			if style_sheets.is_nine_patch_layer(layer) then frame = M.create_border_image_declaration(pictures, layer):gsub("^border%-image: ", "")
			else images[#images + 1], places[#places + 1], sizes[#sizes + 1], repeats[#repeats + 1] = M.get_background_values(pictures, layer) end
		end
	end
	return "border-image: " .. frame .. (#images > 0 and ("; background-image: %s; background-position: %s; background-size: %s; background-repeat: %s"):format(table.concat(images, ", "), table.concat(places, ", "), table.concat(sizes, ", "), table.concat(repeats, ", ")) or "")
end

return M
