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

	local function find_inside(image, border, told)
		--: is(image, images.Image)
		--: is(border, finding.Border)
		--: is(told, results.Told(finding.Inside))
		local values, color, none = image.values, border.color, { frame = nil }
		--: is(none, finding.Inside)
		if image.frame.width_px * image.frame.height_px == 0 then return results.later(workshop.tools, told, results.done(none)) end
		local wanted = color or { red = values:get(0) / 65535, green = values:get(1) / 65535, blue = values:get(2) / 65535, opacity = values:get(3) / 65535 }
		return workshops.work(workshop, { { ending = "rgba", content = images.text(image) } }, function(bench)
			local parts = {} --: is(parts, List(String))
			for name, value in pairs({ r = wanted.red, g = wanted.green, b = wanted.blue }) do parts[#parts + 1] = ("abs(u.%s*u.a-%.12g)"):format(name, value * wanted.opacity) end
			local far = ("max(max(%s,%s),max(%s,abs(u.a-%.12g)))>%.12g"):format(parts[1] or "0", parts[2] or "0", parts[3] or "0", wanted.opacity, border.tolerance)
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
	--: is_function(find_inside, { images.Image, finding.Border, results.Told(finding.Inside) }, { results.Running })

	local function gray(image)
		--: is(image, images.Image)
		local count, brightness = image.frame.width_px * image.frame.height_px, images.brightness(memory, image)
		local all = memory.Floats(math.max(1, count))
		all:copy(0, brightness, 0, count)
		return { ending = "gray", content = all:bytes():text(0, count * 4) }
	end
	--: is_function(gray, { images.Image }, { workshops.Input })

	local function measure_similarity(one, other, told)
		--: is(one, images.Image)
		--: is(other, images.Image)
		--: is(told, results.Told(Number))
		if one.frame.width_px ~= other.frame.width_px or one.frame.height_px ~= other.frame.height_px then return results.later(workshop.tools, told, results.failed("these images have different sizes")) end
		return workshops.work(workshop, { gray(one), gray(other) }, function(bench)
			local list = { sized(one), command.depth("32"), command.define("quantum:format=floating-point"), command.endian("LSB"), command.raw("gray:" .. (bench.names[1] or "")), command.raw("gray:" .. (bench.names[2] or "")) } --: is(list, Arguments)
			-- What its SSIM is has changed between versions, but DSSIM always was (1 - SSIM) / 2.
			for _, one_more in ipairs({ command.define("compare:ssim-radius=5"), command.define("compare:ssim-sigma=1.5"), command.raw("-metric"), command.raw("DSSIM"), command.compare(), command.format("%[distortion]"), command.raw("info:-") }) do list[#list + 1] = one_more end
			bench.run(command.call(list), nil, function(output)
				local value = tonumber(output)
				bench.tell(value and results.done(1 - 2 * value) or results.failed("ImageMagick can't be understood"))
			end)
		end, told)
	end
	--: is_function(measure_similarity, { images.Image, images.Image, results.Told(Number) }, { results.Running })

	return { name = "ImageMagick", most_off = 1e-5, find_inside = find_inside, measure_similarity = measure_similarity }
end
