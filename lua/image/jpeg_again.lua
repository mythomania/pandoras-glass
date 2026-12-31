-- Encodes pixels as a JPEG again, as closely as possible to how their file was: with its quantization tables, the resolution of its colors and its color space.
--
--   jpeg_again(memory) -> { like, group }; memory: bind.memory
--   like(jpeg, wanted) -> Form: what the new file is like. jpeg: jpeg_crop.describe's of the old one; nil: nothing is known about it
--     Wanted: is_gray: whether the pixels only have brightness. has_new_colors: whether there are some that the old file couldn't have, such as those of a drawing on a gray picture
--       quality: 1 to 100 for the usual tables instead of those of the file; nil: those of the file
--   Form: step_x, step_y: how large the blocks are that belong together (pixels). size: how many numbers they have. keeps_adobe: whether the old file's marker for its color space still holds
--   group(form, pixel, left, top, width, height, out, to): the blocks whose first pixel is left, top: their numbers go to out[to] and on, by component, as in the file
--     pixel(x, y) -> red, green, blue: from 0 to form.most. width, height: of the image; what lies beyond its edge is made like the edge
local blocks_of = require("image.jpeg_blocks")
local crops = require("image.jpeg_crop")
local memories = require("bind.memory")
local writing = require("image.jpeg_writing")

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

local DQT, APP0, APP14 = 0xDB, 0xE0, 0xEE
-- For a file whose tables can't be read.
local USUAL = 90

--: Wanted = { is_gray = Boolean, has_new_colors = Boolean, quality = Optional(Number) }
--: Pixel = Function({ Number, Number }, { Number, Number, Number })
-- by: for each component, what its blocks are divided by
--: Form = { step_x = Number, step_y = Number, size = Number, bits = Number, most = Number, is_rgb = Boolean, keeps_adobe = Boolean, components = List(writing.Component), quantizers = List(String), by = List(memories.Doubles) }

-- By number: 64 numbers in the order of the file.
local function tables_of(jpeg)
	--: is(jpeg, crops.Jpeg)
	--: returns(Map(Number, List(Number)))
	local out, s = {}, jpeg.bytes --: is(out, Map(Number, List(Number)))
	for _, segment in ipairs(jpeg.segments) do
		local position = segment.data_position
		while segment.marker == DQT and position <= segment.end_position do
			local head = s:byte(position) or 0
			local width, list = head >= 16 and 2 or 1, {} --: is(list, List(Number))
			for i = 0, 63 do
				local a, b = s:byte(position + 1 + i * width, position + (i + 1) * width)
				list[i + 1] = max(1, (a or 1) * (b and 256 or 1) + (b or 0))
			end
			out[head % 16], position = list, position + 1 + 64 * width
		end
	end
	return out
end

-- As libjpeg decides it: whether three components are red, green and blue.
local function is_in_rgb(jpeg)
	--: is(jpeg, crops.Jpeg)
	--: returns(Boolean)
	local s, components, adobe = jpeg.bytes, jpeg.components, nil --: is(adobe, Optional(Number))
	for _, segment in ipairs(jpeg.segments) do
		if segment.marker == APP0 and s:sub(segment.data_position, segment.data_position + 4) == "JFIF\0" then return false end
		if segment.marker == APP14 and s:sub(segment.data_position, segment.data_position + 4) == "Adobe" then adobe = s:byte(segment.data_position + 11) end
	end
	if adobe then return adobe == 0 end
	local r, g, b = components[1], components[2], components[3]
	return r ~= nil and g ~= nil and b ~= nil and r.id == 82 and g.id == 71 and b.id == 66
end

return function(memory)
	--: is(memory, memories.Memory)
	local blocks, written = blocks_of(memory), writing(memory)

	local function like(jpeg, wanted)
		--: is(jpeg, Optional(crops.Jpeg)); is(wanted, Wanted)
		--: returns(Form)
		local light, color, components, tables, quality = 0, 1, {}, {}, wanted.quality --: is(components, List(writing.Component)); is(tables, Map(Number, List(Number)))
		local is_same, bits, is_rgb = false, 8, false
		if jpeg then
			local count, first, second = #jpeg.components, jpeg.components[1], jpeg.components[2]
			tables, bits, is_same = tables_of(jpeg), jpeg.bits, (count == 1 or count == 3) and not wanted.has_new_colors
			light = first and first.quantizer or 0
			color = second and second.quantizer or light
			if is_same then components, is_rgb = jpeg.components, count == 3 and is_in_rgb(jpeg)
			elseif count == 1 then components = { { id = 1, across = 1, down = 1, quantizer = light }, { id = 2, across = 1, down = 1, quantizer = color }, { id = 3, across = 1, down = 1, quantizer = color } }
			elseif count > 2 then
				for i = 1, 3 do
					local component = jpeg.components[i]
					if component then components[i] = { id = i, across = component.across, down = component.down, quantizer = component.quantizer } end
				end
			end
		end
		if #components == 0 then
			local is_gray = wanted.is_gray and not wanted.has_new_colors
			components[1] = { id = 1, across = is_gray and 1 or 2, down = is_gray and 1 or 2, quantizer = light }
			for i = 2, is_gray and 1 or 3 do components[i] = { id = i, across = 1, down = 1, quantizer = color } end
		end
		local is_known = true
		for _, component in ipairs(components) do is_known = is_known and tables[component.quantizer] ~= nil end
		-- The usual tables are only meant for 8 bits.
		if not is_known or quality and bits == 8 then
			local usual, usual_color, own = {}, {}, {} --: is(own, List(writing.Component))
			usual, usual_color = blocks.tables(quality or USUAL)
			tables = { [0] = usual, [1] = usual_color }
			for i, component in ipairs(components) do own[i] = { id = component.id, across = component.across, down = component.down, quantizer = (i == 1 or is_rgb) and 0 or 1 } end
			components = own
		end
		local step_x, step_y, size, quantizers, by, is_there = 1, 1, 0, {}, {}, {} --: is(quantizers, List(String)); is(by, List(memories.Doubles)); is(is_there, Set(Number))
		for i, component in ipairs(components) do
			step_x, step_y, size = max(step_x, component.across), max(step_y, component.down), size + component.across * component.down * 64
			local list, digits = tables[component.quantizer] or {}, {} --: is(digits, List(String))
			by[i] = blocks.divisors(list)
			if not is_there[component.quantizer] then
				is_there[component.quantizer] = true
				local is_wide = false
				for _, n in ipairs(list) do is_wide = is_wide or n > 255 end
				for k, n in ipairs(list) do digits[k] = is_wide and string.char(floor(n / 256), n % 256) or string.char(n) end
				quantizers[#quantizers + 1] = written.segment(DQT, string.char((is_wide and 16 or 0) + component.quantizer) .. table.concat(digits))
			end
		end
		return { step_x = step_x * 8, step_y = step_y * 8, size = size, bits = bits, most = 2 ^ bits - 1, is_rgb = is_rgb, keeps_adobe = is_same, components = components, quantizers = quantizers, by = by }
	end

	-- At most 4 blocks in each direction belong together (B.2.2).
	local SIDE = 32
	local full = { memory.Floats(SIDE * SIDE), memory.Floats(SIDE * SIDE), memory.Floats(SIDE * SIDE) } --: is(full, List(memories.Floats))
	local small = memory.Floats(SIDE * SIDE)
	local function group(form, pixel, left, top, width, height, out, to)
		--: is(form, Form); is(pixel, Pixel); is(left, Number); is(top, Number); is(width, Number); is(height, Number); is(out, memories.Int16s); is(to, Number)
		--: returns()
		local step_x, step_y, components, middle = form.step_x, form.step_y, form.components, (form.most + 1) / 2
		local one, two, three, is_rgb, has_colors = full[1], full[2], full[3], form.is_rgb, #components > 1
		if not one or not two or not three then return end
		local wide, high = min(step_x, width - left), min(step_y, height - top)
		for y = 0, step_y - 1 do
			local from, row = y * step_x, min(y, high - 1) * step_x
			for x = 0, step_x - 1 do
				local offset = from + x
				if y >= high or x >= wide then
					local edge = row + min(x, wide - 1)
					one:set(offset, one:get(edge))
					two:set(offset, two:get(edge))
					three:set(offset, three:get(edge))
				else
					local r, g, b = pixel(left + x, top + y)
					if is_rgb then
						one:set(offset, r - middle)
						two:set(offset, g - middle)
						three:set(offset, b - middle)
					else
						-- JFIF 1.02.
						one:set(offset, 0.299 * r + 0.587 * g + 0.114 * b - middle)
						if has_colors then
							two:set(offset, -0.168736 * r - 0.331264 * g + 0.5 * b)
							three:set(offset, 0.5 * r - 0.418688 * g - 0.081312 * b)
						end
					end
				end
			end
		end
		for i, component in ipairs(components) do
			local samples, row, by = full[i] or one, component.across * 8, form.by[i]
			local across, down = step_x / row, step_y / (component.down * 8)
			if across > 1 or down > 1 then
				for y = 0, component.down * 8 - 1 do
					local first_y = floor(y * down)
					local last_y = max(first_y, ceil((y + 1) * down) - 1)
					for x = 0, row - 1 do
						local first_x, sum = floor(x * across), 0
						local last_x = max(first_x, ceil((x + 1) * across) - 1)
						for v = first_y, last_y do
							for u = first_x, last_x do sum = sum + samples:get(v * step_x + u) end
						end
						small:set(y * row + x, sum / ((last_x - first_x + 1) * (last_y - first_y + 1)))
					end
				end
				samples = small
			end
			for v = 0, component.down - 1 do
				for h = 0, component.across - 1 do
					if by then blocks.turn(samples, v * 8 * row + h * 8, row, by, to, out) end
					to = to + 64
				end
			end
		end
	end

	return { like = like, group = group }
end
