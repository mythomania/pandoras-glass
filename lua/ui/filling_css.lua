-- Pictures that fill a box (ui.filling) in CSS.
--
--   filling_css.filled_with(pictures, layer) -> what background-image, -position, -size and -repeat say of it. layer: a Picture of ui.looks. pictures(name) -> { address, w, h }, or nil
--   filling_css.frame_of(pictures, layer) -> a declaration of border-image, for one in nine parts
--   filling_css.fills(layers, pictures) -> declarations for an element's own style
local filling = require("ui.filling")
local looks = require("ui.looks")
local types = require("ui.lays.types")

local M = {}

--: Picture = { address = String, w = Number, h = Number }
--: Pictures = Function({ String }, { Optional(Picture) })

local rem, plain_number = types.rem, types.number

local function picture_of(pictures, name)
	--: is(pictures, Pictures)
	--: is(name, String)
	return pictures(name) or error("nobody handed over the picture " .. name, 0)
end
--: is_function(picture_of, { Pictures, String }, { Picture })

local function address_of(pictures, name)
	--: is(pictures, Pictures)
	--: is(name, String)
	local address = picture_of(pictures, name).address:gsub('"', "%%22"):gsub("\\", "%%5C"):gsub("\n", "")
	return 'url("' .. address .. '")'
end

-- A picture that isn't cut into nine parts, as image, position, size and repeat.
function M.filled_with(pictures, layer)
	--: is(pictures, Pictures); is(layer, looks.Picture)
	local wide, scale, size = layer.wide, layer.scale, layer.size
	local own = size and size[1] or picture_of(pictures, layer.picture).w
	local place, large, repeated = filling.css(layer.mode, wide and rem(wide) or (scale or size) and plain_number(own * (scale or 1)) .. "px" or nil)
	return address_of(pictures, layer.picture), place, large, repeated
end
--: is_function(M.filled_with, { Pictures, looks.Picture }, { String, String, String, String })

local function sides_of(numbers, unit)
	--: is(numbers, List(Number))
	--: is(unit, Function({ Number }, { String }))
	local out = {}
	--: is(out, List(String))
	for i, n in ipairs(numbers) do out[i] = unit(n) end
	return table.concat(out, " ")
end
--: is_function(sides_of, { List(Number), Function({ Number }, { String }) }, { String })

-- One in nine parts.
function M.frame_of(pictures, layer)
	--: is(pictures, Pictures); is(layer, looks.Picture)
	local insets, scale, size = layer.insets or {}, layer.scale or 1, layer.size
	local image, cut = picture_of(pictures, layer.picture), {} --: is(cut, List(Number))
	-- The image can have fewer pixels than the picture.
	local across, down = image.w / (size and size[1] or image.w), image.h / (size and size[2] or image.h)
	for i, inset in ipairs(insets) do cut[i] = math.floor(inset * (i % 2 == 0 and across or down) + 0.5) end
	return ("border-image: %s %s fill / %s%s"):format(address_of(pictures, layer.picture), sides_of(cut, plain_number),
		layer.sides and sides_of(layer.sides, rem) or sides_of(insets, function(inset) return plain_number(inset * scale) .. "px" end), layer.mode == "tiled_nine_patch" and " round" or "")
end
--: is_function(M.frame_of, { Pictures, looks.Picture }, { String })

-- What a plane is filled with, as declarations for its own style, since it can change with every zoom. One in nine parts is the last, as in looks.
function M.fills(layers, pictures)
	--: is(layers, List(looks.Picture)); is(pictures, Pictures)
	local images, places, sizes, repeats, frame = {}, {}, {}, {}, "none" --: is(images, List(String)); is(places, List(String)); is(sizes, List(String)); is(repeats, List(String))
	for i = #layers, 1, -1 do
		local layer = layers[i]
		if layer then
			if looks.is_frame(layer) then frame = M.frame_of(pictures, layer):gsub("^border%-image: ", "")
			else images[#images + 1], places[#places + 1], sizes[#sizes + 1], repeats[#repeats + 1] = M.filled_with(pictures, layer) end
		end
	end
	return "border-image: " .. frame .. (#images > 0 and ("; background-image: %s; background-position: %s; background-size: %s; background-repeat: %s"):format(table.concat(images, ", "), table.concat(places, ", "), table.concat(sizes, ", "), table.concat(repeats, ", ")) or "")
end
--: is_function(M.fills, { List(looks.Picture), Pictures }, { String })

return M
