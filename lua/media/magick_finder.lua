-- Finds with ImageMagick 7.
--
--   magick_finder(workshop, memory) -> a PictureFinder (media.finding). workshop: media.workshop's, with the program `magick`
local finding = require("media.finding")
local images = require("media.images")
local magick = require("commands.made.magick")
local memories = require("bind.memory")
local results = require("results")
local workshops = require("media.workshop")

--: Arguments = List(magick.OfMagick)

local command = magick.itself

return function(workshop, memory)
	--: is(workshop, workshops.Workshop)
	--: is(memory, memories.Memory)
	local function sized(image) return command.size(("%dx%d"):format(image.frame.width_px, image.frame.height_px)) end
	--: is_function(sized, { images.Image }, { magick.OfMagick })

	local function find_inside(wanted, told)
		--: is(wanted, finding.BorderSearch)
		--: is(told, results.Told(finding.Inside))
		local image = wanted.image
		local values, color, none = image.values, wanted.color, { frame = nil }
		--: is(none, finding.Inside)
		if image.frame.width_px * image.frame.height_px == 0 then return results.later(workshop.tools, told, results.done(none)) end
		local looked_for = color or { red = values:get(0) / 65535, green = values:get(1) / 65535, blue = values:get(2) / 65535, opacity = values:get(3) / 65535 }
		return workshops.work(workshop, { { ending = "rgba", content = images.text(image) } }, function(bench)
			local parts = {} --: is(parts, List(String))
			for name, value in pairs({ r = looked_for.red, g = looked_for.green, b = looked_for.blue }) do parts[#parts + 1] = ("abs(u.%s*u.a-%.12g)"):format(name, value * looked_for.opacity) end
			local far = ("max(max(%s,%s),max(%s,abs(u.a-%.12g)))>%.12g"):format(parts[1] or "0", parts[2] or "0", parts[3] or "0", looked_for.opacity, wanted.tolerance)
			-- White where it's something else, black around it, and then what isn't black.
			bench.run(command.call({ sized(image), command.depth("16"), command.endian("LSB"), command.raw("rgba:" .. (bench.names[1] or "")), command.fx(("channel(%s,%s,%s,0,1)"):format(far, far, far)), command.alpha("off"), command.bordercolor("black"),
				command.border("1"), command.format("%@"), command.raw("info:-") }), nil, function(output)
				local width, height, left, top = output:match("^(%d+)x(%d+)%+(%-?%d+)%+(%-?%d+)")
				local w, h, x, y = tonumber(width or ""), tonumber(height or ""), tonumber(left or ""), tonumber(top or "")
				if not w or not h or not x or not y then return bench.tell(results.failed("ImageMagick can't be understood")) end
				if w == 0 or h == 0 then return bench.tell(results.done(none)) end
				local inside = { frame = { left_px = image.frame.left_px + x - 1, top_px = image.frame.top_px + y - 1, width_px = w, height_px = h } } --: is(inside, finding.Inside)
				bench.tell(results.done(inside))
			end)
		end, told)
	end
	--: is_function(find_inside, { finding.BorderSearch, results.Told(finding.Inside) }, { results.Running })

	-- One of its four numbers for each pixel, as a gray picture of doubles.
	local function gray(image, channel)
		--: is(image, images.Image)
		--: is(channel, Number)
		local count = image.frame.width_px * image.frame.height_px
		local all = memory.Doubles(math.max(1, count))
		images.channel(image, channel, all)
		return { ending = "gray", content = all:bytes():text(0, count * 8) }
	end
	--: is_function(gray, { images.Image, Number }, { workshops.Input })

	local function measure_similarity(pair, told)
		--: is(pair, finding.Pair)
		--: is(told, results.Told(Number))
		local one, other = pair.one, pair.other
		if one.frame.width_px ~= other.frame.width_px or one.frame.height_px ~= other.frame.height_px then return results.later(workshop.tools, told, results.failed("these images have different sizes")) end
		if one.frame.width_px * one.frame.height_px == 0 then return results.later(workshop.tools, told, results.done(1)) end
		local inputs = {} --: is(inputs, List(workshops.Input))
		for channel = 0, 3 do inputs[channel * 2 + 1], inputs[channel * 2 + 2] = gray(one, channel), gray(other, channel) end
		return workshops.work(workshop, inputs, function(bench)
			-- What its SSIM is has changed between versions, but DSSIM always was (1 - SSIM) / 2.
			local list = { sized(one), command.depth("64"), command.define("quantum:format=floating-point"), command.endian("LSB"), command.define("compare:ssim-radius=5"), command.define("compare:ssim-sigma=1.5") } --: is(list, Arguments)
			for channel = 0, 3 do
				for _, more in ipairs({ command.raw("("), command.raw("gray:" .. (bench.names[channel * 2 + 1] or "")), command.raw("gray:" .. (bench.names[channel * 2 + 2] or "")), command.raw("-metric"), command.raw("DSSIM"), command.compare(), command.raw(")") }) do list[#list + 1] = more end
			end
			for _, more in ipairs({ command.format("%[distortion]\n"), command.raw("info:-") }) do list[#list + 1] = more end
			bench.run(command.call(list), nil, function(output)
				local least, count = 1, 0
				for line in output:gmatch("[^\n]+") do
					local value = tonumber(line)
					if value then least, count = math.min(least, 1 - 2 * value), count + 1 end
				end
				bench.tell(count == 4 and results.done(least) or results.failed("ImageMagick can't be understood"))
			end)
		end, told)
	end
	--: is_function(measure_similarity, { finding.Pair, results.Told(Number) }, { results.Running })

	return { name = "ImageMagick", most_off = 1e-5, find_inside = find_inside, measure_similarity = measure_similarity }
end
