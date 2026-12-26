-- Paints with the program FFmpeg (docs/making.md), in 16 bits for each number.
--
--   ffmpeg_painter(workshop, memory) -> a Painter (media.painting). workshop: media.workshop's, with the program `ffmpeg`
--   It can't paint SVG, as most builds can't. Its own gblur, overlay and rotate aren't used, as they mean something else: gblur is up to 19 of 255 off.
local by_formula = require("media.by_formula")
local ffmpeg = require("commands.made.ffmpeg")
local formulas = require("media.formulas")
local formula_text = require("media.formula_text")
local images = require("media.images")
local kernels = require("media.kernels")
local memories = require("bind.memory")
local padding = require("media.padding")
local painting = require("media.painting")
local pictures = require("media.pictures")
local results = require("results")
local workshops = require("media.workshop")

local ceil, max, min = math.ceil, math.max, math.min

--: Arguments = List(ffmpeg.OfFfmpeg)
--: Work = { inputs = List(workshops.Input), sizes = List(images.Frame), filters = Function({ List(String) }, { String }) }

local command = ffmpeg.itself
-- The farthest pixel that `convolution` takes, from its 49 weights in a row. Its sums are 32 bits, so with 16 bits of color the weights have 15 together.
local REACH, WHOLE = 24, 2 ^ 14
-- Wider ones would take hundreds of passes.
local WIDEST = 50
-- What is laid around a picture that is moved, so that there's nothing beyond it.
local AROUND = 2
-- In the dark, one step of 16 bits of light is 13 of sRGB, and what resizes has only half of them: 26 of 65535 are 0.1 of 255. Two such steps can add up.
local MOST_OFF = 0.2 / 255

local function number(value) return value < 0 and ("(%.17g)"):format(value) or ("%.17g"):format(value) end
--: is_function(number, { Number }, { String })

local LETTERS = { red = "r", green = "g", blue = "b", opacity = "alpha" } --: is(LETTERS, Map(String, String))
local function lit(text) return ("if(lte(%s,0.04045),%s/12.92,pow((%s+0.055)/1.055,2.4))"):format(text, text, text) end
--: is_function(lit, { String }, { String })
-- As geq wants it, whole and rounded.
local function stored(text, mixing)
	--: is(text, String)
	--: is(mixing, pictures.Mixing)
	if mixing == "sRGB" then return ("clip(%s,0,1)*65535+0.5"):format(text) end
	return ("st(0,clip(%s,0,1))*0+if(lte(ld(0),0.0031308),ld(0)*12.92,1.055*pow(ld(0),1/2.4)-0.055)*65535+0.5"):format(text)
end
--: is_function(stored, { String, pictures.Mixing }, { String })
local function geq(of)
	--: is(of, Function({ formulas.Channel }, { String }))
	-- Without the format behind it, FFmpeg may choose one without opacities for it, and blend with black.
	return ("geq=r='%s':g='%s':b='%s':a='%s',format=gbrap16le"):format(of("red"), of("green"), of("blue"), of("opacity"))
end
--: is_function(geq, { Function({ formulas.Channel }, { String }) }, { String })

-- Colors times opacity, in 16 bits, as they can be added up; and back. room: brought between 1/4 and 3/4, as what a scaler makes in between would be cut off.
local function opened(mixing, room)
	--: is(mixing, pictures.Mixing)
	--: is(room, Boolean)
	return geq(function(channel)
		local text = ("%s(X,Y)/65535"):format(LETTERS[channel] or "")
		if channel ~= "opacity" then text = (mixing == "light" and lit(text) or text) .. "*alpha(X,Y)/65535" end
		return room and ("(%s*0.5+0.25)*65535+0.5"):format(text) or ("(%s)*65535+0.5"):format(text)
	end)
end
--: is_function(opened, { pictures.Mixing, Boolean }, { String })
local function closed(mixing, room)
	--: is(mixing, pictures.Mixing)
	--: is(room, Boolean)
	return geq(function(channel)
		local function read(name) return room and ("(%s(X,Y)/65535-0.25)*2"):format(name) or ("%s(X,Y)/65535"):format(name) end
		--: is_function(read, { String }, { String })
		if channel == "opacity" then return stored(read("alpha"), "sRGB") end
		return stored(("(%s)/max(%s,1e-6)"):format(read(LETTERS[channel] or ""), read("alpha")), mixing)
	end)
end
--: is_function(closed, { pictures.Mixing, Boolean }, { String })

local function convolved(weights, reach)
	--: is(weights, kernels.Weights)
	--: is(reach, Number)
	local list, sum = {}, 0
	--: is(list, List(String))
	for i = -reach, reach do
		local whole = math.floor((weights[i] or 0) * WHOLE + 0.5)
		list[#list + 1], sum = ("%d"):format(whole), sum + whole
	end
	local text, parts = table.concat(list, " "), {}
	--: is(parts, List(String))
	for plane = 0, 3 do parts[#parts + 1] = ("%dm='%s':%drdiv=%.12g:%dmode=row"):format(plane, text, plane, 1 / sum, plane) end
	-- In FFmpeg 9.0.2, mode=column leaves the first columns of narrow kernels empty. So the picture is laid on its side instead.
	local along = "convolution=" .. table.concat(parts, ":") .. ",transpose=dir=clock"
	return along .. "," .. along:gsub("clock$", "cclock")
end
--: is_function(convolved, { kernels.Weights, Number }, { String })

-- Gaussians one after the other are one, whose variance is the sum of theirs. Only the last has the pixels' width in it.
local function gaussians(deviation)
	--: is(deviation, Number)
	local out, left, one = {}, deviation * deviation, REACH / 5
	--: is(out, List(String))
	while left > one * one do
		local weights, reach = kernels.sampled_gaussian(one, REACH)
		out[#out + 1], left = convolved(weights, reach), left - one * one
		-- A narrow last one would be mostly its rounding.
		if left < 1 and left > 0 then break end
	end
	if left > 0 then
		local weights, reach = kernels.gaussian(math.sqrt(left))
		out[#out + 1] = convolved(weights, min(REACH, reach))
	end
	return table.concat(out, ",")
end
--: is_function(gaussians, { Number }, { String })

return function(workshop, memory)
	--: is(workshop, workshops.Workshop)
	--: is(memory, memories.Memory)
	local function input(image)
		--: is(image, images.Image)
		return { ending = "rgba", content = images.text(image) }
	end
	--: is_function(input, { images.Image }, { workshops.Input })
	-- One picture through these filters.
	local function through(image, filters)
		--: is(image, images.Image)
		--: is(filters, List(String))
		local text = "[0:v]format=gbrap16le," .. table.concat(filters, ",")
		return { inputs = { input(image) }, sizes = { image.frame }, filters = function() return text end }
	end
	--: is_function(through, { images.Image, List(String) }, { Work })

	local function calculated(step)
		--: is(step, painting.CalculatedStep)
		local frame, inputs, sizes = step.frame, {}, {}
		--: is(inputs, List(workshops.Input))
		--: is(sizes, List(images.Frame))
		local list = step.images
		if #list == 0 then list = { images.new(memory, frame) } end
		local heads = {} --: is(heads, List(String))
		for i, image in ipairs(list) do
			inputs[i], sizes[i] = input(image), frame
			heads[i] = ("[%d:v]"):format(i - 1)
		end
		-- geq has one picture, so they are laid beside each other.
		local own = { number = number, color_of = function(picture, channel)
			local text = ("%s(X+%d,Y)/65535"):format(LETTERS[channel] or "", (picture - 1) * frame.width_px)
			return "(" .. (step.mixing == "light" and channel ~= "opacity" and lit(text) or text) .. ")"
		end, x_px = ("((X+%s)/%s)"):format(number(frame.left_px + 0.5), number(step.px_per_unit)), y_px = ("((Y+%s)/%s)"):format(number(frame.top_px + 0.5), number(step.px_per_unit)),
			least = function(a, b) return ("min(%s,%s)"):format(a, b) end, greatest = function(a, b) return ("max(%s,%s)"):format(a, b) end, power = function(a, b) return ("pow(%s,%s)"):format(a, b) end,
			sine = function(a) return ("sin(%s)"):format(a) end, if_less = function(a, b, c, d) return ("if(lt(%s,%s),%s,%s)"):format(a, b, c, d) end } --: is(own, formula_text.Language)
		local text = table.concat(heads) .. (#list > 1 and ("hstack=inputs=%d,"):format(#list) or "") .. "format=gbrap16le," .. geq(function(channel)
			if channel == "opacity" then return stored(formula_text.written(step.opacity, own), "sRGB") end
			return stored(formula_text.written(channel == "red" and step.red or channel == "green" and step.green or step.blue, own), step.mixing)
		end) .. (",crop=%d:%d:0:0:exact=1"):format(frame.width_px, frame.height_px)
		return { inputs = inputs, sizes = sizes, filters = function() return text end }
	end
	--: is_function(calculated, { painting.CalculatedStep }, { Work })

	local function why_not(step)
		--: is(step, painting.Step)
		if step.is == "SVG" then return "FFmpeg can only draw SVG if it was built with librsvg, and few are" end
		if step.is == "blurred" and step.standard_deviation_px > WIDEST then return ("FFmpeg would need hundreds of passes for more than %d px"):format(WIDEST) end
		return nil
	end
	--: is_function(why_not, { painting.Step }, { Optional(String) })

	local function work_of(step)
		--: is(step, painting.Step)
		local frame = step.frame
		if step.is == "calculated" then return calculated(step)
		elseif step.is == "mixed" then return calculated(by_formula.mixed(step))
		elseif step.is == "laid" then return calculated(by_formula.laid(step))
		elseif step.is == "blurred" then
			local more = ceil(5 * step.standard_deviation_px) + 1
			return through(step.image, { opened(step.mixing, false), ("pad=iw+%d:ih+%d:%d:%d"):format(2 * more, 2 * more, more, more), ("fillborders=%d:%d:%d:%d:mode=smear"):format(more, more, more, more), gaussians(step.standard_deviation_px),
				("crop=%d:%d:%d:%d:exact=1"):format(frame.width_px, frame.height_px, more, more), closed(step.mixing, false) })
		elseif step.is == "resized" then
			-- Its usual scaler has 15 bits in between, which are too few for light. zscale mirrors what is at the edge.
			local padded, x, y, width, height = padding.padded(memory, step)
			local scale = ("zscale=%d:%d:filter=%s,crop=%d:%d:%d:%d:exact=1"):format(width, height, step.kernel == "triangle" and "bilinear" or "lanczos:param_a=3", frame.width_px, frame.height_px, x, y)
			-- It multiplies colors with an opacity by itself, so it gets each channel as a gray picture. extractplanes gives them in this order, whatever order it is told.
			local parts = {} --: is(parts, List(String))
			for _, plane in ipairs({ "g", "b", "r", "a" }) do parts[#parts + 1] = ("[%s]%s[%s2]"):format(plane, scale, plane) end
			return through(padded, { opened(step.mixing, true), "extractplanes=r+g+b+a[r][g][b][a];" .. table.concat(parts, ";") .. ";[g2][b2][r2][a2]mergeplanes=0x00102030:gbrap16le", closed(step.mixing, true) })
		elseif step.is == "moved" then
			local own, cos, sin = step.image.frame, math.cos(math.rad(step.degrees_clockwise)), math.sin(math.rad(step.degrees_clockwise))
			local right, down = frame.left_px + 0.5 - step.right_px - step.around_x_px, frame.top_px + 0.5 - step.down_px - step.around_y_px
			-- geq reads between pixels, bilinear, and counts from the middle of the first.
			local u = ("(X+%s)*%s+(Y+%s)*%s+%s"):format(number(right), number(cos), number(down), number(sin), number(step.around_x_px - own.left_px - 0.5 + AROUND))
			local v = ("(Y+%s)*%s-(X+%s)*%s+%s"):format(number(down), number(cos), number(right), number(sin), number(step.around_y_px - own.top_px - 0.5 + AROUND))
			return through(step.image, { opened(step.mixing, false), ("pad=%d:%d:%d:%d:color=black@0"):format(max(own.width_px + 2 * AROUND, frame.width_px), max(own.height_px + 2 * AROUND, frame.height_px), AROUND, AROUND),
				geq(function(channel) return ("%s(%s,%s)+0.5"):format(LETTERS[channel] or "", u, v) end), ("crop=%d:%d:0:0:exact=1"):format(frame.width_px, frame.height_px), closed(step.mixing, false) })
		elseif step.is == "noise" then
			-- geq's random() goes on from pixel to pixel in each of its threads, so the numbers are made of the place: the usual hash of shaders.
			local function uniform(a, b, c) return ("mod(abs(sin(X*%s+Y*%s+%s)*43758.5453123),1)"):format(a, b, c) end
			--: is_function(uniform, { String, String, String }, { String })
			local seed = step.seed % 9973
			local gray = ("clip(%s+%s*sqrt(-2*log(max(%s,1e-12)))*cos(2*PI*%s),0,1)*65535+0.5"):format(number(step.mean), number(step.standard_deviation), uniform("12.9898", "78.233", number(seed * 0.6180339)), uniform("39.3468", "11.1353", number(seed * 0.7548777 + 1)))
			return through(images.new(memory, frame), { geq(function(channel) return channel == "opacity" and "65535" or gray end) })
		elseif step.is == "text" then
			local color, times = step.color, painting.larger(frame)
			local none = images.filled(memory, { left_px = 0, top_px = 0, width_px = 1, height_px = 1 }, { red = 0, green = 0, blue = 0, opacity = 1 })
			return { inputs = { input(none), { ending = "font", content = step.font.content }, { ending = "txt", content = step.text } }, sizes = { none.frame }, filters = function(names)
				return ("[0:v]pad=%d:%d,format=gbrap16le,drawtext=fontfile=%s:textfile=%s:expansion=none:fontsize=%s:fontcolor=white:y_align=baseline:x=%s:y=%s:ft_load_flags=no_hinting,scale=%d:%d:flags=area+accurate_rnd,format=gbrap16le,"):format(frame.width_px * times, frame.height_px * times, names[2] or "", names[3] or "", number(step.size_px * times), number((step.left_px - frame.left_px) * times),
						number((step.baseline_px - frame.top_px) * times), frame.width_px, frame.height_px)
					.. geq(function(channel)
						if channel == "opacity" then return ("r(X,Y)*%s+0.5"):format(number(color.opacity)) end
						return ("%.0f"):format((channel == "red" and color.red or channel == "green" and color.green or color.blue) * 65535)
					end)
			end }
		else return through(images.new(memory, frame), { "null" }) end
	end
	--: is_function(work_of, { painting.Step }, { Work })

	return { name = "FFmpeg", most_off = MOST_OFF, why_not = why_not, paint = function(step, told)
		local refused = why_not(step)
		if refused then return results.later(workshop.tools, told, results.failed(refused)) end
		local work = work_of(step)
		return workshops.work(workshop, work.inputs, function(bench)
			local list = { command.hide_banner(), command.loglevel("error") } --: is(list, Arguments)
			for i, size in ipairs(work.sizes) do
				for _, one in ipairs({ command.f("rawvideo"), command.pix_fmt("rgba64le", nil), command.s(("%dx%d"):format(size.width_px, size.height_px), nil), command.i(bench.names[i] or "") }) do list[#list + 1] = one end
			end
			for _, one in ipairs({ command.filter_complex(work.filters(bench.names)), command.frames("1", "v"), command.f("rawvideo"), command.pix_fmt("rgba64le", nil), command.raw("pipe:1") }) do list[#list + 1] = one end
			bench.run(command.call(list), nil, function(output)
				local image = images.of_text(memory, step.frame, output)
				bench.tell(image and results.done(image) or results.failed("FFmpeg made something of another size"))
			end)
		end, told)
	end }
end
