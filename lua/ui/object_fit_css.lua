-- Creates CSS for pictures that fill a box (ui.object_fit).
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

-- Returns image, position, size and repeat for a picture that isn't a nine-patch.
function M.get_background_values(pictures, layer)
	--: is(pictures, GetPictureResource); is(layer, style_sheets.PictureLayer)
	--: returns(String, String, String, String)
	local width, scale, size = layer.image_width_rem, layer.scale, layer.natural_size
	local image_width = size and size[1] or get_picture(pictures, layer.picture_name).width
	local position, size_value, repeat_mode = object_fit.get_css_background_values(layer.fit_mode, width and format_rem(width) or (scale or size) and format_number(image_width * (scale or 1)) .. "px" or nil)
	return format_css_url(pictures, layer.picture_name), position, size_value, repeat_mode
end

local function format_side_values(numbers, unit)
	--: is(numbers, List(Number))
	--: is(unit, Function({ Number }, { String }))
	--: returns(String)
	local parts = {}
	--: is(parts, List(String))
	for i, number in ipairs(numbers) do parts[i] = unit(number) end
	return table.concat(parts, " ")
end

-- Returns the border-image declaration for a nine-patch picture.
function M.create_border_image_declaration(pictures, layer)
	--: is(pictures, GetPictureResource); is(layer, style_sheets.PictureLayer)
	--: returns(String)
	local insets, scale, size = layer.slice_insets_px or {}, layer.scale or 1, layer.natural_size
	local image, image_insets = get_picture(pictures, layer.picture_name), {} --: is(image_insets, List(Number))
	-- The image can have a lower resolution than the picture.
	local horizontal_scale, vertical_scale = image.width / (size and size[1] or image.width), image.height / (size and size[2] or image.height)
	for i, inset in ipairs(insets) do image_insets[i] = math.floor(inset * (i % 2 == 0 and horizontal_scale or vertical_scale) + 0.5) end
	return ("border-image: %s %s fill / %s%s"):format(format_css_url(pictures, layer.picture_name), format_side_values(image_insets, format_number),
		layer.border_widths_rem and format_side_values(layer.border_widths_rem, format_rem) or format_side_values(insets, function(inset) return format_number(inset * scale) .. "px" end), layer.fit_mode == "tiled_nine_patch" and " round" or "")
end

-- Returns the declarations for the `style` attribute of a plane, because the background can change with every zoom. A nine-patch picture is
-- the last layer, as in style sheets.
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
