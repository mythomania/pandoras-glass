-- Pixels, as they go from one step to the next, whoever carries it out.
--
--   Image: frame: where its pixels are on the plane, in whole px. values: red, green, blue and opacity of each, row by row, from 0 to 65535, as sRGB
--     (IEC 61966-2-1) has them, and not multiplied by the opacity. Whoever has one never changes it
--   Frame: its edges. In a Picture they needn't be whole
--
--   images.new(memory, frame) -> an Image with nothing in it
--   images.of_text(memory, frame, bytes) -> the Image, or nil if that isn't as many bytes as it needs. images.text(image): as the programs take it: the lower byte of
--     each value first. images.text_of_8_bits(memory, image): one byte for each
--   images.cut(memory, image, frame) -> the pixels in this frame; where the image has none, there's nothing. The same Image if it has that frame already
--   images.filled(memory, frame, color)
--   images.copied(memory, image, frame, from): each pixel is the one that from(x, y) -> x, y names. x, y count from the corners of the two
--   images.difference(a, b) -> Difference: how far two images of the same size are from each other in what can be seen: colors times opacity, and the opacity.
--     largest: from 0 to 1, and where: at_x, at_y. mean: over all pixels, of each one's largest
--   images.on_black(memory, image) -> how it looks on black, by its light: opaque. The same Image if it is that already
--   images.brightness(memory, image) -> Floats: how bright each pixel is
--   images.channel(image, channel, out): 0 to 2: how much red, green or blue each pixel has, times its opacity; 3: its opacity
--   images.light(value) -> the light of a number of sRGB, both from 0 to 1. images.stored(light): the other way
--   images.for_screen(memory, image) -> as draw.list and lua/film have them: 8 bits, multiplied by the opacity. images.of_screen(memory, picture, left_px, top_px)
--   images.intersection(a, b), images.grown(frame, px), images.same_frame(a, b), images.whole(frame, scale): the edges times scale, rounded to whole px, at least 1 px apart
local memories = require("bind.memory")
local results = require("results")
local raster = require("draw.raster")

local floor, min, max, abs = math.floor, math.min, math.max, math.abs

local M = {}

--: Frame = { left_px = Number, top_px = Number, width_px = Number, height_px = Number }
--: Image = { frame = Frame, values = results.Content(memories.UInt16s) }
--: Color = { red = Number, green = Number, blue = Number, opacity = Number }
--: Difference = { largest = Number, mean = Number, at_x = Number, at_y = Number }

function M.new(memory, frame)
	--: is(memory, memories.Memory)
	--: is(frame, Frame)
	return { frame = frame, values = memory.UInt16s(max(1, frame.width_px * frame.height_px * 4)) }
end
--: is_function(M.new, { memories.Memory, Frame }, { Image })

function M.of_text(memory, frame, bytes)
	--: is(memory, memories.Memory)
	--: is(frame, Frame)
	--: is(bytes, String)
	if #bytes ~= frame.width_px * frame.height_px * 8 then return nil end
	local image = M.new(memory, frame)
	image.values:bytes():put(0, bytes)
	return image
end
--: is_function(M.of_text, { memories.Memory, Frame, String }, { Optional(Image) })
function M.text(image)
	--: is(image, Image)
	return image.values:bytes():text(0, image.frame.width_px * image.frame.height_px * 8)
end
--: is_function(M.text, { Image }, { String })

function M.same_frame(a, b)
	--: is(a, Frame)
	--: is(b, Frame)
	return a.left_px == b.left_px and a.top_px == b.top_px and a.width_px == b.width_px and a.height_px == b.height_px
end
function M.intersection(a, b)
	--: is(a, Frame)
	--: is(b, Frame)
	local left, top = max(a.left_px, b.left_px), max(a.top_px, b.top_px)
	return { left_px = left, top_px = top, width_px = max(0, min(a.left_px + a.width_px, b.left_px + b.width_px) - left), height_px = max(0, min(a.top_px + a.height_px, b.top_px + b.height_px) - top) }
end
--: is_function(M.intersection, { Frame, Frame }, { Frame })
function M.grown(frame, px)
	--: is(frame, Frame)
	--: is(px, Number)
	return { left_px = frame.left_px - px, top_px = frame.top_px - px, width_px = frame.width_px + 2 * px, height_px = frame.height_px + 2 * px }
end
--: is_function(M.grown, { Frame, Number }, { Frame })
function M.whole(frame, scale)
	--: is(frame, Frame)
	--: is(scale, Number)
	local left, top = floor(frame.left_px * scale + 0.5), floor(frame.top_px * scale + 0.5)
	return { left_px = left, top_px = top, width_px = max(1, floor((frame.left_px + frame.width_px) * scale + 0.5) - left), height_px = max(1, floor((frame.top_px + frame.height_px) * scale + 0.5) - top) }
end
--: is_function(M.whole, { Frame, Number }, { Frame })

function M.cut(memory, image, frame)
	--: is(memory, memories.Memory)
	--: is(image, Image)
	--: is(frame, Frame)
	local own = image.frame
	if M.same_frame(own, frame) then return image end
	local out, both = M.new(memory, frame), M.intersection(own, frame)
	if both.width_px > 0 then
		for y = both.top_px, both.top_px + both.height_px - 1 do
			out.values:copy(((y - frame.top_px) * frame.width_px + both.left_px - frame.left_px) * 4, image.values, ((y - own.top_px) * own.width_px + both.left_px - own.left_px) * 4, both.width_px * 4)
		end
	end
	return out
end
--: is_function(M.cut, { memories.Memory, Image, Frame }, { Image })

function M.filled(memory, frame, color)
	--: is(memory, memories.Memory)
	--: is(frame, Frame)
	--: is(color, Color)
	local out = M.new(memory, frame)
	for channel, value in ipairs({ color.red, color.green, color.blue, color.opacity }) do
		local stored = floor(max(0, min(1, value)) * 65535 + 0.5)
		for i = channel - 1, frame.width_px * frame.height_px * 4 - 1, 4 do out.values:set(i, stored) end
	end
	return out
end
--: is_function(M.filled, { memories.Memory, Frame, Color }, { Image })

function M.copied(memory, image, frame, from)
	--: is(memory, memories.Memory)
	--: is(image, Image)
	--: is(frame, Frame)
	--: is(from, Function({ Number, Number }, { Number, Number }))
	local out, width = M.new(memory, frame), image.frame.width_px
	for y = 0, frame.height_px - 1 do
		for x = 0, frame.width_px - 1 do
			local x0, y0 = from(x, y)
			out.values:copy((y * frame.width_px + x) * 4, image.values, (y0 * width + x0) * 4, 4)
		end
	end
	return out
end
--: is_function(M.copied, { memories.Memory, Image, Frame, Function({ Number, Number }, { Number, Number }) }, { Image })

function M.difference(a, b)
	--: is(a, Image)
	--: is(b, Image)
	local width, height = a.frame.width_px, a.frame.height_px
	if b.frame.width_px ~= width or b.frame.height_px ~= height then error("these images have different sizes", 0) end
	local largest, sum, at = 0, 0, 0
	for i = 0, width * height - 1 do
		local own, other = a.values:get(i * 4 + 3), b.values:get(i * 4 + 3)
		local most = abs(own - other) / 65535
		for channel = 0, 2 do most = max(most, abs(a.values:get(i * 4 + channel) * own - b.values:get(i * 4 + channel) * other) / 65535 ^ 2) end
		sum = sum + most
		if most > largest then largest, at = most, i end
	end
	return { largest = largest, mean = sum / max(1, width * height), at_x = at % max(1, width), at_y = floor(at / max(1, width)) }
end
--: is_function(M.difference, { Image, Image }, { Difference })

function M.on_black(memory, image)
	--: is(memory, memories.Memory)
	--: is(image, Image)
	local old, count, is_clear = image.values, image.frame.width_px * image.frame.height_px, false
	for i = 0, count - 1 do
		if old:get(i * 4 + 3) < 65535 then
			is_clear = true
			break
		end
	end
	if not is_clear then return image end
	local out = M.new(memory, image.frame)
	for i = 0, count - 1 do
		local opacity = old:get(i * 4 + 3) / 65535
		for channel = 0, 2 do out.values:set(i * 4 + channel, floor(65535 * M.stored(M.light(old:get(i * 4 + channel) / 65535) * opacity) + 0.5)) end
		out.values:set(i * 4 + 3, 65535)
	end
	return out
end
--: is_function(M.on_black, { memories.Memory, Image }, { Image })

-- With 8 bits for each number, for programs whose own rounding adds noise.
function M.text_of_8_bits(memory, image)
	--: is(memory, memories.Memory)
	--: is(image, Image)
	local count, values = image.frame.width_px * image.frame.height_px * 4, image.values
	local bytes = memory.Bytes(max(1, count))
	for i = 0, count - 1 do bytes:set(i, floor(values:get(i) / 257 + 0.5)) end
	return bytes:text(0, count)
end
--: is_function(M.text_of_8_bits, { memories.Memory, Image }, { String })

-- How bright each pixel is, from 0 to 1: numbers of sRGB, weighted as ITU-R BT.709 does, times the opacity.
function M.brightness(memory, image)
	--: is(memory, memories.Memory)
	--: is(image, Image)
	local count, values = image.frame.width_px * image.frame.height_px, image.values
	local out = memory.Floats(max(1, count))
	for i = 0, count - 1 do
		out:set(i, (0.2126 * values:get(i * 4) + 0.7152 * values:get(i * 4 + 1) + 0.0722 * values:get(i * 4 + 2)) / 65535 * values:get(i * 4 + 3) / 65535)
	end
	return out
end
--: is_function(M.brightness, { memories.Memory, Image }, { memories.Floats })

function M.channel(image, channel, out)
	--: is(image, Image)
	--: is(channel, Number)
	--: is(out, memories.Doubles)
	local count, values = image.frame.width_px * image.frame.height_px, image.values
	if channel == 3 then for i = 0, count - 1 do out:set(i, values:get(i * 4 + 3) / 65535) end
	else for i = 0, count - 1 do out:set(i, values:get(i * 4 + channel) / 65535 * (values:get(i * 4 + 3) / 65535)) end end
end
--: is_function(M.channel, { Image, Number, memories.Doubles }, {})

function M.light(value) return value <= 0.04045 and value / 12.92 or ((value + 0.055) / 1.055) ^ 2.4 end
--: is_function(M.light, { Number }, { Number })
function M.stored(light) return light <= 0.0031308 and light * 12.92 or 1.055 * light ^ (1 / 2.4) - 0.055 end
--: is_function(M.stored, { Number }, { Number })

function M.for_screen(memory, image)
	--: is(memory, memories.Memory)
	--: is(image, Image)
	local width, height, values = image.frame.width_px, image.frame.height_px, image.values
	local px = memory.UInt32s(max(1, width * height))
	for i = 0, width * height - 1 do
		local opacity = values:get(i * 4 + 3)
		local share = opacity / (257 * 65535)
		px:set(i, floor(opacity / 257 + 0.5) * 2 ^ 24 + floor(values:get(i * 4) * share + 0.5) * 65536 + floor(values:get(i * 4 + 1) * share + 0.5) * 256 + floor(values:get(i * 4 + 2) * share + 0.5))
	end
	return { px = px, w = width, h = height }
end
--: is_function(M.for_screen, { memories.Memory, Image }, { raster.Image })

function M.of_screen(memory, picture, left_px, top_px)
	--: is(memory, memories.Memory)
	--: is(picture, raster.Image)
	local image = M.new(memory, { left_px = left_px, top_px = top_px, width_px = picture.w, height_px = picture.h })
	local values = image.values
	for i = 0, picture.w * picture.h - 1 do
		local v = picture.px:get(i)
		local opacity = floor(v / 2 ^ 24)
		if opacity > 0 then
			local share = 65535 / opacity
			values:set(i * 4, min(65535, floor(floor(v / 65536) % 256 * share + 0.5)))
			values:set(i * 4 + 1, min(65535, floor(floor(v / 256) % 256 * share + 0.5)))
			values:set(i * 4 + 2, min(65535, floor(v % 256 * share + 0.5)))
			values:set(i * 4 + 3, opacity * 257)
		end
	end
	return image
end
--: is_function(M.of_screen, { memories.Memory, raster.Image, Number, Number }, { Image })

return M
