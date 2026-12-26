-- Paints with ImageMagick 7 (docs/making.md). Built with HDRI, as it usually is, it calculates with floats.
--
--   magick_painter(workshop, memory) -> a Painter (media.painting). workshop: media.workshop's, with the program `magick`
local by_formula = require("media.by_formula")
local formulas = require("media.formulas")
local formula_text = require("media.formula_text")
local images = require("media.images")
local kernels = require("media.kernels")
local magick = require("commands.made.magick")
local memories = require("bind.memory")
local padding = require("media.padding")
local painting = require("media.painting")
local pictures = require("media.pictures")
local results = require("results")
local workshops = require("media.workshop")

local floor = math.floor

--: Arguments = List(magick.OfMagick)
--: Work = { inputs = List(workshops.Input), arguments = Function({ List(String) }, { Arguments }) }

local command = magick.itself

local function number(value) return value < 0 and ("(%.17g)"):format(value) or ("%.17g"):format(value) end
--: is_function(number, { Number }, { String })
local LETTERS = { red = "r", green = "g", blue = "b", opacity = "a" } --: is(LETTERS, Map(String, String))

local function join(list, more)
	--: is(list, Arguments)
	--: is(more, Arguments)
	for _, one in ipairs(more) do list[#list + 1] = one end
	return list
end
--: is_function(join, { Arguments, Arguments }, { Arguments })

-- The programs' formulas count pixels from 0, in the frame.
local function language(step)
	--: is(step, painting.CalculatedStep)
	return { number = number, color_of = function(picture, channel) return ("u[%d].%s"):format(picture - 1, LETTERS[channel] or "r") end,
		x_px = ("((i+%s)/%s)"):format(number(step.frame.left_px + 0.5), number(step.px_per_unit)), y_px = ("((j+%s)/%s)"):format(number(step.frame.top_px + 0.5), number(step.px_per_unit)),
		least = function(a, b) return ("min(%s,%s)"):format(a, b) end, greatest = function(a, b) return ("max(%s,%s)"):format(a, b) end, power = function(a, b) return ("pow(%s,%s)"):format(a, b) end,
		sine = function(a) return ("sin(%s)"):format(a) end, if_less = function(a, b, c, d) return ("((%s<%s)?%s:%s)"):format(a, b, c, d) end }
end
--: is_function(language, { painting.CalculatedStep }, { formula_text.Language })

return function(workshop, memory)
	--: is(workshop, workshops.Workshop)
	--: is(memory, memories.Memory)
	local function input(image)
		--: is(image, images.Image)
		return { ending = "rgba", content = images.text(image) }
	end
	--: is_function(input, { images.Image }, { workshops.Input })
	-- Reads what input() wrote, as light if that is mixed.
	local function read(names, frame, mixing)
		--: is(names, List(String))
		--: is(frame, images.Frame)
		--: is(mixing, pictures.Mixing)
		local list = { command.size(("%dx%d"):format(frame.width_px, frame.height_px)), command.depth("16"), command.endian("LSB") } --: is(list, Arguments)
		for _, name in ipairs(names) do list[#list + 1] = command.raw("rgba:" .. name) end
		-- This changes all that have been read, so it comes once.
		list[#list + 1] = command.set("colorspace", "sRGB")
		if mixing == "light" then list[#list + 1] = command.colorspace("RGB") end
		return list
	end
	--: is_function(read, { List(String), images.Frame, pictures.Mixing }, { Arguments })
	local function empty(frame)
		--: is(frame, images.Frame)
		return { command.size(("%dx%d"):format(frame.width_px, frame.height_px)), command.raw("xc:none"), command.alpha("set") }
	end
	--: is_function(empty, { images.Frame }, { Arguments })

	local function calculated(step)
		--: is(step, painting.CalculatedStep)
		local inputs, own = {}, language(step)
		--: is(inputs, List(workshops.Input))
		for i, image in ipairs(step.images) do inputs[i] = input(image) end
		return { inputs = inputs, arguments = function(names)
			local list = #names > 0 and read(names, step.frame, step.mixing) or join(empty(step.frame), { command.set("colorspace", step.mixing == "light" and "RGB" or "sRGB") })
			return join(list, { command.fx(("channel(%s,%s,%s,0,%s)"):format(formula_text.written(step.red, own), formula_text.written(step.green, own), formula_text.written(step.blue, own), formula_text.written(step.opacity, own))) })
		end }
	end
	--: is_function(calculated, { painting.CalculatedStep }, { Work })

	local function work_of(step)
		--: is(step, painting.Step)
		local frame = step.frame
		if step.is == "calculated" then return calculated(step)
		elseif step.is == "mixed" then return calculated(by_formula.mixed(step))
		elseif step.is == "laid" then return calculated(by_formula.laid(step))
		elseif step.is == "blurred" then
			-- Its own -blur is up to 1.3 of 255 off for narrow ones.
			local weights, reach = kernels.gaussian(step.standard_deviation_px)
			local list = {} --: is(list, List(String))
			for i = -reach, reach do list[#list + 1] = ("%.12f"):format(weights[i] or 0) end
			local text = table.concat(list, ",")
			return { inputs = { input(step.image) }, arguments = function(names)
				return join(read(names, step.image.frame, step.mixing), { command.virtual_pixel("edge"), command.morphology("Convolve", ("%dx1:%s"):format(#list, text)), command.morphology("Convolve", ("1x%d:%s"):format(#list, text)) })
			end }
		elseif step.is == "resized" then
			local padded, x, y, width, height = padding.padded(memory, step)
			return { inputs = { input(padded) }, arguments = function(names)
				return join(read(names, padded.frame, step.mixing), { command.filter(step.kernel == "triangle" and "Triangle" or "Lanczos"), command.resize(("%dx%d!"):format(width, height)),
					command.crop(("%dx%d+%d+%d"):format(frame.width_px, frame.height_px, x, y)), command.raw("+repage") })
			end }
		elseif step.is == "moved" then
			local own = step.image.frame
			local x, y = step.around_x_px - own.left_px, step.around_y_px - own.top_px
			return { inputs = { input(step.image) }, arguments = function(names)
				return join(read(names, own, step.mixing), { command.virtual_pixel("transparent"), command.interpolate("bilinear"), command.filter("point"),
					command.set("option:distort:viewport", ("%dx%d%+d%+d"):format(frame.width_px, frame.height_px, frame.left_px - own.left_px, frame.top_px - own.top_px)),
					command.distort("SRT", ("%.12g,%.12g 1 %.12g %.12g,%.12g"):format(x, y, step.degrees_clockwise, x + step.right_px, y + step.down_px)), command.raw("+repage") })
			end }
		elseif step.is == "noise" then
			local none = {} --: is(none, List(workshops.Input))
			return { inputs = none, arguments = function()
				-- With several threads, what is random comes in another order each time. Every channel is calculated for itself, so the others are copied.
				return join({ command.limit("thread", "1"), command.seed(("%d"):format(step.seed)) }, join(empty(frame), { command.fx(("channel(%s+%s*sqrt(-2*ln(max(rand(),1e-12)))*cos(2*pi*rand()),0,0,0,1)"):format(number(step.mean), number(step.standard_deviation))),
					command.channel("GB"), command.fx("u.r"), command.raw("+channel") }))
			end }
		elseif step.is == "text" then
			return { inputs = { { ending = "font", content = step.font.content } }, arguments = function(names)
				local text = step.text:gsub("[\\%%]", "%0%0"):gsub("^@", "\\@")
				local color, times = step.color, painting.larger(frame)
				local wide = { left_px = 0, top_px = 0, width_px = frame.width_px * times, height_px = frame.height_px * times } --: is(wide, images.Frame)
				return join(empty(wide), { command.density("72"), command.font(names[1] or ""), command.pointsize(number(step.size_px * times)), command.define("type:hinting=off"), command.fill(("srgba(%.6f%%,%.6f%%,%.6f%%,%.8f)"):format(color.red * 100, color.green * 100, color.blue * 100, color.opacity)),
					command.annotate(("%+.6f%+.6f"):format((step.left_px - frame.left_px) * times, (step.baseline_px - frame.top_px) * times), text), command.scale(("%dx%d!"):format(frame.width_px, frame.height_px)) })
			end }
		else
			return { inputs = { { ending = "svg", content = step.content } }, arguments = function(names)
				-- It keeps the ratio of the sides. So what is stretched is drawn larger, and averaged.
				local times = painting.larger(frame)
				return { command.background("none"), command.size(("%dx%d"):format(frame.width_px * times, frame.height_px * times)), command.raw("svg:" .. (names[1] or "")), command.scale(("%dx%d!"):format(frame.width_px, frame.height_px)), command.alpha("set") }
			end }
		end
	end
	--: is_function(work_of, { painting.Step }, { Work })

	return { name = "ImageMagick", most_off = 2 / 65535, why_not = function() return nil end, paint = function(step, told)
		local work = work_of(step)
		return workshops.work(workshop, work.inputs, function(bench)
			local list = work.arguments(bench.names)
			bench.run(command.call(join(list, { command.colorspace("sRGB"), command.depth("16"), command.endian("LSB"), command.raw("rgba:-") })), nil, function(output)
				local image = images.of_text(memory, step.frame, output)
				bench.tell(image and results.done(image) or results.failed("ImageMagick made something of another size"))
			end)
		end, told)
	end }
end
