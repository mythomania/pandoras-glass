-- Paints with GraphicsMagick (docs/making.md), as it is mostly built: with 8 bits.
--
--   gm_painter(workshop, memory) -> a Painter (media.painting). workshop: media.workshop's, with the program `gm`
--   8 bits are too few for light: its 22 darkest steps of sRGB would be one or none. So it only paints what is mixed as sRGB, and says no to all else.
local gm = require("commands.made.gm")
local images = require("media.images")
local memories = require("bind.memory")
local padding = require("media.padding")
local painting = require("media.painting")
local results = require("results")
local workshops = require("media.workshop")

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

--: Arguments = List(gm.OfGmConvert)
--: Work = { inputs = List(workshops.Input), arguments = Function({ List(String) }, { Arguments }), finished = Function({ String }, { Optional(images.Image) }) }

local command = gm.convert
-- Its -blur takes the curve in the middle of each pixel, which is too steep below 1 px: 2.5 of 255 off at 0.5. Wide ones lose what is beyond its reach: 2.5 at 15.
local WIDEST = 10

return function(workshop, memory)
	--: is(workshop, workshops.Workshop)
	--: is(memory, memories.Memory)

	-- Colors times opacity, and the opacities as a gray picture: with an opacity of its own, -blur would mix colors that can't be seen.
	local function inputs(image)
		--: is(image, images.Image)
		local count, values = image.frame.width_px * image.frame.height_px, image.values
		local colors, opacities = memory.Bytes(max(1, count * 3)), memory.Bytes(max(1, count * 3))
		for i = 0, count - 1 do
			local opacity = values:get(i * 4 + 3)
			for channel = 0, 2 do
				colors:set(i * 3 + channel, floor(values:get(i * 4 + channel) * opacity / 65535 / 257 + 0.5))
				opacities:set(i * 3 + channel, floor(opacity / 257 + 0.5))
			end
		end
		return { { ending = "rgb", content = colors:text(0, count * 3) }, { ending = "rgb", content = opacities:text(0, count * 3) } }
	end
	--: is_function(inputs, { images.Image }, { List(workshops.Input) })
	local function read(names, frame)
		--: is(names, List(String))
		--: is(frame, images.Frame)
		return { command.size(("%dx%d"):format(frame.width_px, frame.height_px)), command.depth("8"), command.raw("rgb:" .. (names[1] or "")), command.raw("rgb:" .. (names[2] or "")) }
	end
	--: is_function(read, { List(String), images.Frame }, { Arguments })
	-- Both pictures come one after the other.
	local function put_together(frame)
		--: is(frame, images.Frame)
		return function(output)
			--: is(output, String)
			local count = frame.width_px * frame.height_px
			if #output ~= count * 6 then return nil end
			local bytes, image = memory.view(output), images.new(memory, frame)
			for i = 0, count - 1 do
				local opacity = bytes:get(count * 3 + i * 3)
				for channel = 0, 2 do image.values:set(i * 4 + channel, opacity > 0 and min(65535, floor(bytes:get(i * 3 + channel) / opacity * 65535 + 0.5)) or 0) end
				image.values:set(i * 4 + 3, opacity * 257)
			end
			return image
		end
	end
	--: is_function(put_together, { images.Frame }, { Function({ String }, { Optional(images.Image) }) })

	local function why_not(step)
		--: is(step, painting.Step)
		if step.is == "text" then return "GraphicsMagick knows neither kerning nor ligatures" end
		if step.is ~= "blurred" and step.is ~= "resized" then return "GraphicsMagick can only blur and resize as precisely as it's meant" end
		if step.mixing == "light" then return "GraphicsMagick's 8 bits are too few to mix light" end
		if step.is == "resized" and step.kernel ~= "triangle" then return "GraphicsMagick cuts off what lanczos3 has beyond black and white between its two passes" end
		if step.is == "blurred" and (step.standard_deviation_px > WIDEST or step.standard_deviation_px < 1) then return ("GraphicsMagick is too far off below 1 and above %d px"):format(WIDEST) end
		return nil
	end
	--: is_function(why_not, { painting.Step }, { Optional(String) })

	local function work_of(step)
		--: is(step, painting.Step)
		local frame = step.frame
		if step.is == "blurred" then
			local deviation = step.standard_deviation_px
			-- It wants a picture larger than its reach.
			local reach = max(2, ceil(4 * deviation))
			local wide, own = images.grown(frame, reach), step.image.frame
			local padded = images.copied(memory, step.image, wide, function(x, y) return max(0, min(own.width_px - 1, x - reach)), max(0, min(own.height_px - 1, y - reach)) end)
			return { inputs = inputs(padded), finished = put_together(frame), arguments = function(names)
				local list = read(names, wide)
				list[#list + 1] = command.blur(("%dx%.6f"):format(reach, deviation))
				list[#list + 1] = command.crop(("%dx%d+%d+%d"):format(frame.width_px, frame.height_px, reach, reach))
				return list
			end }
		elseif step.is == "resized" then
			local padded, x, y, width, height = padding.padded(memory, step)
			return { inputs = inputs(padded), finished = put_together(frame), arguments = function(names)
				local list = read(names, padded.frame)
				for _, one in ipairs({ command.filter("Triangle"), command.resize(("%dx%d!"):format(width, height)), command.crop(("%dx%d+%d+%d"):format(frame.width_px, frame.height_px, x, y)) }) do list[#list + 1] = one end
				return list
			end }
		else error("GraphicsMagick doesn't paint this", 0) end
	end
	--: is_function(work_of, { painting.Step }, { Work })

	-- Both of its passes round to 8 bits, and so does what goes in: 3 times half a step, and once more what the opacity is off.
	return { name = "GraphicsMagick", most_off = 2 / 255, why_not = why_not, paint = function(step, told)
		local refused = why_not(step)
		if refused then return results.later(workshop.tools, told, results.failed(refused)) end
		local work = work_of(step)
		return workshops.work(workshop, work.inputs, function(bench)
			local list = work.arguments(bench.names)
			list[#list + 1] = command.depth("8")
			list[#list + 1] = command.raw("rgb:-")
			bench.run(command.call(list), nil, function(output)
				local image = work.finished(output)
				bench.tell(image and results.done(image) or results.failed("GraphicsMagick made something of another size"))
			end)
		end, told)
	end }
end
