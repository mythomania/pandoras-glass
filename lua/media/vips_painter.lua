-- Paints with the library libvips (docs/making.md), which runs in a process of its own (apart.libraries). It calculates with floats of 32 bits.
--
--   vips_painter(tools, memory, library) -> a Painter (media.painting). library: libvips, started from its typelib. It's the caller's to close, or to start again when it's gone
--   Its own gaussblur isn't used: it takes the curve in the middle of each pixel, and leaves out what is below a fifth of the middle.
local by_formula = require("media.by_formula")
local formulas = require("media.formulas")
local images = require("media.images")
local kernels = require("media.kernels")
local libraries = require("apart.libraries")
local memories = require("bind.memory")
local padding = require("media.padding")
local painting = require("media.painting")
local pictures = require("media.pictures")
local results = require("results")
local values = require("apart.values")

local max = math.max

--: local Value = values.Value
-- One of its operations. from: which of the things made so far go in, by the operation's name for them. all: those for "in", if there can be many.
--: Operation = { is = "operation", name = String, settings = Map(String, Value), from = Map(String, Number), all = Optional(List(Number)) }
--: Given = { is = "given", image = images.Image }
-- A row of weights
--: Mask = { is = "mask", weights = List(Number) }
--: Bilinear = { is = "bilinear" }
-- An SVG, stretched to that size
--: Drawn = { is = "drawn", content = String, width_px = Number, height_px = Number }
--: Make = OneOf(Operation, Given, Mask, Bilinear, Drawn)
--: Plan = { makes = List(Make) }
--: Setting = { name = String, value = Value }
--: Stopping = { is_stopped = Boolean, number = Number }

-- One answer of its process has at most 2^28 bytes, and each pixel 8.
local MOST_PIXELS = 2 ^ 25 - 2 ^ 10
-- Floats of 32 bits have 24 for light, and what is written has 16, whose rounding shows most where the opacity is low.
local MOST_OFF = 4 / 65535

local function add(plan, make)
	--: is(plan, Plan)
	--: is(make, Make)
	plan.makes[#plan.makes + 1] = make
	return #plan.makes
end
--: is_function(add, { Plan, Make }, { Number })
local function operate(plan, name, from, settings)
	--: is(plan, Plan)
	--: is(name, String)
	--: is(from, Map(String, Number))
	--: is(settings, Map(String, Value))
	return add(plan, { is = "operation", name = name, settings = settings, from = from, all = nil })
end
--: is_function(operate, { Plan, String, Map(String, Number), Map(String, Value) }, { Number })
local function numbers(...)
	local items = {} --: is(items, List(Value))
	for i, one in ipairs({ ... }) do items[i] = one end
	return { kind = "items", items = items }
end
--: is_function(numbers, { Rest(Number) }, { values.Items })
local function linear(plan, image, factor, more) return operate(plan, "linear", { ["in"] = image }, { a = numbers(factor), b = numbers(more) }) end
--: is_function(linear, { Plan, Number, Number, Number }, { Number })
local function channel(plan, image, number) return operate(plan, "extract_band", { ["in"] = image }, { band = number }) end
--: is_function(channel, { Plan, Number, Number }, { Number })
local function joined(plan, all) return add(plan, { is = "operation", name = "bandjoin", settings = {}, from = {}, all = all }) end
--: is_function(joined, { Plan, List(Number) }, { Number })
local function if_less(plan, image, limit, yes, no)
	--: is(plan, Plan)
	return operate(plan, "ifthenelse", { cond = operate(plan, "relational_const", { ["in"] = image }, { relational = "less", c = numbers(limit) }), in1 = yes, in2 = no }, {})
end
--: is_function(if_less, { Plan, Number, Number, Number, Number }, { Number })
local function power(plan, image, exponent) return operate(plan, "math2_const", { ["in"] = image }, { math2 = "pow", c = numbers(exponent) }) end
--: is_function(power, { Plan, Number, Number }, { Number })
local function between(plan, image, least, most)
	--: is(plan, Plan)
	local low = if_less(plan, image, least, linear(plan, image, 0, least), image)
	return if_less(plan, low, most, low, linear(plan, low, 0, most))
end
--: is_function(between, { Plan, Number, Number, Number }, { Number })
local function lit(plan, image) return if_less(plan, image, 0.04045, linear(plan, image, 1 / 12.92, 0), power(plan, linear(plan, image, 1 / 1.055, 0.055 / 1.055), 2.4)) end
--: is_function(lit, { Plan, Number }, { Number })
local function stored(plan, image)
	--: is(plan, Plan)
	local cut = between(plan, image, 0, 1)
	return if_less(plan, cut, 0.0031308, linear(plan, cut, 12.92, 0), linear(plan, power(plan, cut, 1 / 2.4), 1.055, -0.055))
end
--: is_function(stored, { Plan, Number }, { Number })

-- An image from 0 to 1 -> its colors and its opacity.
local function parts(plan, image, mixing)
	--: is(plan, Plan)
	--: is(image, images.Image)
	--: is(mixing, pictures.Mixing)
	local all = linear(plan, add(plan, { is = "given", image = image }), 1 / 65535, 0)
	local colors = operate(plan, "extract_band", { ["in"] = all }, { band = 0, n = 3 })
	return mixing == "light" and lit(plan, colors) or colors, channel(plan, all, 3)
end
--: is_function(parts, { Plan, images.Image, pictures.Mixing }, { Number, Number })
-- Colors times opacity, as they can be added up.
local function opened(plan, image, mixing)
	--: is(plan, Plan)
	--: is(image, images.Image)
	--: is(mixing, pictures.Mixing)
	local colors, opacity = parts(plan, image, mixing)
	return joined(plan, { operate(plan, "multiply", { left = colors, right = opacity }, {}), opacity })
end
--: is_function(opened, { Plan, images.Image, pictures.Mixing }, { Number })
-- Whole numbers of 16 bits again. Casting cuts off what is after the point.
local function finished(plan, colors, opacity, mixing)
	--: is(plan, Plan)
	--: is(colors, Number)
	--: is(opacity, Number)
	--: is(mixing, pictures.Mixing)
	local whole = joined(plan, { mixing == "light" and stored(plan, colors) or between(plan, colors, 0, 1), between(plan, opacity, 0, 1) })
	return operate(plan, "cast", { ["in"] = linear(plan, whole, 65535, 0.5) }, { format = "ushort" })
end
--: is_function(finished, { Plan, Number, Number, pictures.Mixing }, { Number })
local function closed(plan, image, mixing)
	--: is(plan, Plan)
	--: is(image, Number)
	--: is(mixing, pictures.Mixing)
	local opacity = channel(plan, image, 3)
	local safe = if_less(plan, opacity, 1e-7, linear(plan, opacity, 0, 1), opacity)
	return finished(plan, operate(plan, "divide", { left = operate(plan, "extract_band", { ["in"] = image }, { band = 0, n = 3 }), right = safe }, {}), opacity, mixing)
end
--: is_function(closed, { Plan, Number, pictures.Mixing }, { Number })
local function cropped(plan, image, x, y, width, height) return operate(plan, "extract_area", { input = image }, { left = x, top = y, width = width, height = height }) end
--: is_function(cropped, { Plan, Number, Number, Number, Number, Number }, { Number })

local function calculated(plan, step)
	--: is(plan, Plan)
	--: is(step, painting.CalculatedStep)
	local all, frame = {}, step.frame
	--: is(all, List(Map(String, Number)))
	for i, image in ipairs(step.images) do
		local colors, opacity = parts(plan, image, step.mixing)
		all[i] = { red = channel(plan, colors, 0), green = channel(plan, colors, 1), blue = channel(plan, colors, 2), opacity = opacity }
	end
	local places = operate(plan, "xyz", {}, { width = frame.width_px, height = frame.height_px })
	local x = linear(plan, channel(plan, places, 0), 1 / step.px_per_unit, (frame.left_px + 0.5) / step.px_per_unit)
	local y = linear(plan, channel(plan, places, 1), 1 / step.px_per_unit, (frame.top_px + 0.5) / step.px_per_unit)
	local function constant(value) return linear(plan, x, 0, value) end
	--: is_function(constant, { Number }, { Number })
	local function both(name, a, b) return operate(plan, name, { left = a, right = b }, {}) end
	--: is_function(both, { String, Number, Number }, { Number })
	local function where_less(a, b, yes, no) return operate(plan, "ifthenelse", { cond = operate(plan, "relational", { left = a, right = b }, { relational = "less" }), in1 = yes, in2 = no }, {}) end
	--: is_function(where_less, { Number, Number, Number, Number }, { Number })
	local function made(formula)
		--: is(formula, formulas.Formula)
		if type(formula) == "number" then return constant(formula) end
		local function joined_by(list, none, join)
			--: is(list, List(formulas.Formula))
			--: is(none, Number)
			--: is(join, Function({ Number, Number }, { Number }))
			local all = list[1] and made(list[1]) or constant(none)
			for i = 2, #list do all = join(all, made(list[i] or 0)) end
			return all
		end
		--: is_function(joined_by, { List(formulas.Formula), Number, Function({ Number, Number }, { Number }) }, { Number })
		if formula.is == "color of" then
			local own = all[formula.picture]
			return own and own[formula.channel] or constant(0)
		elseif formula.is == "x px" then return x
		elseif formula.is == "y px" then return y
		elseif formula.is == "sum" then return joined_by(formula.of, 0, function(a, b) return both("add", a, b) end)
		elseif formula.is == "product" then return joined_by(formula.of, 1, function(a, b) return both("multiply", a, b) end)
		elseif formula.is == "least" then return joined_by(formula.of, 0, function(a, b) return where_less(a, b, a, b) end)
		elseif formula.is == "greatest" then return joined_by(formula.of, 0, function(a, b) return where_less(a, b, b, a) end)
		elseif formula.is == "difference" then return both("subtract", made(formula.a), made(formula.b))
		-- It gives 0 for what is divided by 0, as is meant.
		elseif formula.is == "quotient" then return both("divide", made(formula.a), made(formula.b))
		elseif formula.is == "power" then
			local base, none = made(formula.base), constant(0)
			return where_less(base, none, none, operate(plan, "math2", { left = where_less(base, none, none, base), right = made(formula.exponent) }, { math2 = "pow" }))
		-- It counts in degrees.
		elseif formula.is == "sine" then return operate(plan, "math", { ["in"] = linear(plan, made(formula.of_radians), 180 / math.pi, 0) }, { math = "sin" })
		elseif formula.is == "if less" then return where_less(made(formula.a), made(formula.b), made(formula.then_), made(formula.otherwise))
		-- What changes with time has been put in before.
		else return constant(0) end
	end
	--: is_function(made, { formulas.Formula }, { Number })
	return finished(plan, joined(plan, { made(step.red), made(step.green), made(step.blue) }), made(step.opacity), step.mixing)
end
--: is_function(calculated, { Plan, painting.CalculatedStep }, { Number })

-- Each new pixel is the old ones around M * its place, bilinear, and nothing beyond the edges. a to d turn an old place into a new one, right and down come on top.
local function affine(plan, image, frame, matrix, right, down)
	--: is(plan, Plan)
	--: is(image, Number)
	--: is(frame, images.Frame)
	--: is(matrix, values.Items)
	--: is(right, Number)
	--: is(down, Number)
	return operate(plan, "affine", { ["in"] = image, interpolate = add(plan, { is = "bilinear" }) },
		{ matrix = matrix, oarea = numbers(0, 0, frame.width_px, frame.height_px), odx = right, ody = down, extend = "background", premultiplied = true })
end
--: is_function(affine, { Plan, Number, images.Frame, values.Items, Number, Number }, { Number })

local function is_in_steps(from, to) return to >= from or from * 32 % to == 0 end
--: is_function(is_in_steps, { Number, Number }, { Boolean })

local function why_not(step)
	--: is(step, painting.Step)
	if step.is == "text" then return "libvips looks for fonts where the system has them, and can't be given one" end
	local own, new = step.is == "resized" and step.image.frame or step.frame, step.frame
	if step.is == "resized" and step.kernel == "lanczos3" and (new.width_px > own.width_px or new.height_px > own.height_px) then return "libvips can't enlarge with lanczos3" end
	-- VIPS_TRANSFORM_SCALE, vips/transform.h. It's up to 7 of 255 off otherwise, in the dark beside something bright.
	if not (is_in_steps(own.width_px, new.width_px) and is_in_steps(own.height_px, new.height_px)) then return "libvips only looks at every 64th of a px when it makes something smaller, and this lies between" end
	if step.frame.width_px * step.frame.height_px > MOST_PIXELS then return "this is more than libvips can answer at once" end
	return nil
end
--: is_function(why_not, { painting.Step }, { Optional(String) })

local function plan_of(memory, step)
	--: is(memory, memories.Memory)
	--: is(step, painting.Step)
	local plan, frame = { makes = {} }, step.frame
	--: is(plan, Plan)
	if step.is == "calculated" then calculated(plan, step)
	elseif step.is == "mixed" then calculated(plan, by_formula.mixed(step))
	elseif step.is == "laid" then calculated(plan, by_formula.laid(step))
	elseif step.is == "blurred" then
		local weights, reach = kernels.gaussian(step.standard_deviation_px)
		local list = {} --: is(list, List(Number))
		for i = -reach, reach do list[#list + 1] = weights[i] or 0 end
		-- Beyond the edges it takes the color at the edge by itself.
		closed(plan, operate(plan, "convsep", { ["in"] = opened(plan, step.image, step.mixing), mask = add(plan, { is = "mask", weights = list }) }, { precision = "float" }), step.mixing)
	elseif step.is == "resized" then
		local padded, x, y, width, height = padding.padded(memory, step)
		local own, image = padded.frame, opened(plan, padded, step.mixing)
		local across, down = own.width_px / width, own.height_px / height
		local kernel = step.kernel == "triangle" and "linear" or "lanczos3"
		if across > 1 then image = operate(plan, "reduceh", { ["in"] = image }, { hshrink = across, kernel = kernel }) end
		if down > 1 then image = operate(plan, "reducev", { ["in"] = image }, { vshrink = down, kernel = kernel }) end
		local a, d = across < 1 and 1 / across or 1, down < 1 and 1 / down or 1
		if a > 1 or d > 1 then image = affine(plan, image, { left_px = 0, top_px = 0, width_px = width, height_px = height }, numbers(a, 0, 0, d), a / 2 - 0.5, d / 2 - 0.5) end
		closed(plan, cropped(plan, image, x, y, frame.width_px, frame.height_px), step.mixing)
	elseif step.is == "moved" then
		local own, cos, sin = step.image.frame, math.cos(math.rad(step.degrees_clockwise)), math.sin(math.rad(step.degrees_clockwise))
		-- Where the middle of its first pixel goes, from the middle of the first new one.
		local x, y = own.left_px + 0.5 - step.around_x_px, own.top_px + 0.5 - step.around_y_px
		closed(plan, affine(plan, opened(plan, step.image, step.mixing), frame, numbers(cos, -sin, sin, cos), x * cos - y * sin + step.around_x_px + step.right_px - frame.left_px - 0.5, x * sin + y * cos + step.around_y_px + step.down_px - frame.top_px - 0.5), step.mixing)
	elseif step.is == "noise" then
		local gray = operate(plan, "gaussnoise", {}, { width = frame.width_px, height = frame.height_px, mean = step.mean, sigma = step.standard_deviation, seed = step.seed % 2 ^ 31 })
		finished(plan, joined(plan, { gray, gray, gray }), linear(plan, gray, 0, 1), "sRGB")
	elseif step.is == "SVG" then
		-- It keeps the ratio of the sides. So it's drawn larger, its pixels are taken as often as they are needed, and averaged.
		local times = painting.larger(frame)
		local large = linear(plan, add(plan, { is = "drawn", content = step.content, width_px = frame.width_px * times, height_px = frame.height_px * times }), 1 / 255, 0)
		local opacity = channel(plan, large, 3)
		local colors = operate(plan, "multiply", { left = operate(plan, "extract_band", { ["in"] = large }, { band = 0, n = 3 }), right = opacity }, {})
		closed(plan, operate(plan, "shrink", { ["in"] = joined(plan, { colors, opacity }) }, { hshrink = times, vshrink = times }), "sRGB")
	else error("libvips doesn't paint this", 0) end
	return plan
end
--: is_function(plan_of, { memories.Memory, painting.Step }, { Plan })

return function(tools, memory, library)
	--: is(tools, results.Tools)
	--: is(memory, memories.Memory)
	--: is(library, libraries.Library)

	-- Makes one after the other, and tells the last.
	local function carry_out(plan, stopping, tell, done)
		--: is(plan, Plan)
		--: is(stopping, Stopping)
		--: is(tell, Function({ String }, {}))
		--: is(done, Function({ Value }, {}))
		local things = {} --: is(things, List(Value))
		local function ask(name, list, go_on)
			--: is(name, String)
			--: is(list, List(Value))
			--: is(go_on, Function({ Value }, {}))
			stopping.number = library:call(name, list, function(answers, trouble)
				if stopping.is_stopped then return tell("stopped") end
				if trouble then return tell("libvips: " .. trouble.text) end
				go_on(answers and answers[1] or values.NONE)
			end)
		end
		--: is_function(ask, { String, List(Value), Function({ Value }, {}) }, {})
		local function run(name, sets, go_on)
			--: is(name, String)
			--: is(sets, List(Setting))
			--: is(go_on, Function({ Value }, {}))
			ask("Vips.Operation.new", { name }, function(operation)
				local function set(i)
					--: is(i, Number)
					local one = sets[i]
					if one then return ask("(set)", { operation, one.name, one.value }, function() set(i + 1) end) end
					ask("Vips.cache_operation_build", { operation }, function(built) ask("(get)", { built, "out" }, go_on) end)
				end
				--: is_function(set, { Number }, {})
				set(1)
			end)
		end
		--: is_function(run, { String, List(Setting), Function({ Value }, {}) }, {})
		local function next_one()
			local make = plan.makes[#things + 1]
			local function made(thing)
				--: is(thing, Value)
				things[#things + 1] = thing
				next_one()
			end
			--: is_function(made, { Value }, {})
			if not make then return done(things[#things] or values.NONE) end
			if make.is == "given" then ask("Vips.Image.new_from_memory", { images.text(make.image), make.image.frame.width_px, make.image.frame.height_px, 4, "ushort" }, made)
			elseif make.is == "mask" then
				local count = #make.weights
				local bytes = memory.Doubles(count)
				for i, weight in ipairs(make.weights) do bytes:set(i - 1, weight) end
				ask("Vips.Image.new_from_memory", { bytes:bytes():text(0, count * 8), count, 1, 1, "double" }, made)
			elseif make.is == "bilinear" then ask("Vips.Interpolate.new", { "bilinear" }, made)
			elseif make.is == "drawn" then
				local function drawn(scale, go_on) run("svgload_buffer", { { name = "buffer", value = make.content }, { name = "scale", value = scale } }, go_on) end
				--: is_function(drawn, { Number, Function({ Value }, {}) }, {})
				local function measured(image, go_on)
					--: is(image, Value)
					--: is(go_on, Function({ Number, Number }, {}))
					ask("Vips.Image.get_width", { image }, function(width)
						ask("Vips.Image.get_height", { image }, function(height)
							if type(width) ~= "number" or type(height) ~= "number" then return tell("libvips doesn't say how large this SVG is") end
							go_on(width, height)
						end)
					end)
				end
				--: is_function(measured, { Value, Function({ Number, Number }, {}) }, {})
				drawn(1, function(small)
					measured(small, function(width, height)
						drawn(max(make.width_px / width, make.height_px / height), function(large)
							measured(large, function(wide, high)
								run("resize", { { name = "in", value = large }, { name = "scale", value = make.width_px / wide }, { name = "vscale", value = make.height_px / high }, { name = "kernel", value = "nearest" } }, made)
							end)
						end)
					end)
				end)
			else
				local sets = {} --: is(sets, List(Setting))
				for name, value in pairs(make.settings) do sets[#sets + 1] = { name = name, value = value } end
				for name, at in pairs(make.from) do sets[#sets + 1] = { name = name, value = things[at] or values.NONE } end
				local many = make.all
				if many then
					local items = {} --: is(items, List(Value))
					for i, at in ipairs(many) do items[i] = things[at] or values.NONE end
					local list = { kind = "items", items = items } --: is(list, values.Items)
					sets[#sets + 1] = { name = "in", value = list }
				end
				run(make.name, sets, made)
			end
		end
		--: is_function(next_one, {}, {})
		next_one()
	end
	--: is_function(carry_out, { Plan, Stopping, Function({ String }, {}), Function({ Value }, {}) }, {})

	return { name = "libvips", most_off = MOST_OFF, why_not = why_not, paint = function(step, told)
		local refused = why_not(step)
		if refused then return results.later(tools, told, results.failed(refused)) end
		local stopping = { is_stopped = false, number = 0 } --: is(stopping, Stopping)
		local function tell(why) if stopping.is_stopped then told({ is = "stopped" }) else told(results.failed(why)) end end
		--: is_function(tell, { String }, {})
		carry_out(plan_of(memory, step), stopping, tell, function(last)
			stopping.number = library:call("Vips.Image.write_to_memory", { last }, function(answers, trouble)
				if stopping.is_stopped then return told({ is = "stopped" }) end
				if trouble then return tell("libvips: " .. trouble.text) end
				local bytes = answers and answers[1]
				local image = type(bytes) == "string" and images.of_text(memory, step.frame, bytes) or nil
				told(image and results.done(image) or results.failed("libvips made something of another size"))
			end)
		end)
		return { stop = function()
			if stopping.is_stopped then return end
			stopping.is_stopped = true
			library:stop(stopping.number)
		end }
	end }
end
