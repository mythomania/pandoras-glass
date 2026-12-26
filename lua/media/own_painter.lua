-- Paints in Lua, on this program's own processor, a few milliseconds at a time. It calculates with floats and is what the others are compared with.
--
--   own_painter(tools, memory, hb) -> a Painter (media.painting). hb: text.harfbuzz's functions, or nil: no letters then
--   It can't paint SVG.
local covers = require("draw.cover")
local font_file = require("text.font_file")
local fonts_of = require("text.fonts")
local formulas = require("media.formulas")
local harfbuzz = require("text.harfbuzz")
local images = require("media.images")
local kernels = require("media.kernels")
local layouts = require("text.layout")
local memories = require("bind.memory")
local painting = require("media.painting")
local pictures = require("media.pictures")
local results = require("results")

local floor, max, min = math.floor, math.max, math.min

--: local Image = images.Image
--: local Floats = memories.Floats
--: Pause = Function({}, {})

--: extends(fonts_of.FontList, layouts.Fonts)
-- A font that is in memory already.
local Held = {}
Held.__index = Held
function Held:bytes(from, count)
	local rest = min(count, self.view:size() - from)
	if rest < 0 then return nil, "beyond its end" end
	return self.view:view(from, rest), nil
end
function Held:size() return self.view:size(), nil end
function Held:close() end
local function held(view)
	--: is(view, memories.View)
	return setmetatable({ view = view }, Held)
end
--: extends(Held, font_file.File)

-- For how long it calculates until the rest of the program has its turn.
local SLICE_MS = 4

return function(tools, memory, hb)
	--: is(tools, results.Tools)
	--: is(memory, memories.Memory)
	--: is(hb, Optional(harfbuzz.M))
	local lights = nil
	--: is(lights, Optional(memories.Doubles))
	-- The light of each of the 65536 numbers.
	local function light_table()
		local known = lights
		if known then return known end
		local all = memory.Doubles(65536)
		for i = 0, 65535 do all:set(i, images.light(i / 65535)) end
		lights = all
		return all
	end
	--: is_function(light_table, {}, { memories.Doubles })

	-- Colors times opacity, as numbers that can be added up.
	local function opened(image, mixing, pause)
		--: is(image, Image)
		--: is(mixing, pictures.Mixing)
		--: is(pause, Pause)
		local width, height, values, lit = image.frame.width_px, image.frame.height_px, image.values, light_table()
		local out = memory.Floats(max(1, width * height * 4))
		for y = 0, height - 1 do
			for i = y * width * 4, (y + 1) * width * 4 - 1, 4 do
				local opacity = values:get(i + 3) / 65535
				for channel = 0, 2 do
					local value = values:get(i + channel)
					out:set(i + channel, (mixing == "light" and lit:get(value) or value / 65535) * opacity)
				end
				out:set(i + 3, opacity)
			end
			pause()
		end
		return out
	end
	--: is_function(opened, { Image, pictures.Mixing, Pause }, { Floats })

	local function put(values, i, red, green, blue, opacity, mixing)
		--: is(values, memories.UInt16s)
		--: is(mixing, pictures.Mixing)
		red, green, blue, opacity = max(0, min(1, red)), max(0, min(1, green)), max(0, min(1, blue)), max(0, min(1, opacity))
		if mixing == "light" then red, green, blue = images.stored(red), images.stored(green), images.stored(blue) end
		values:set(i, floor(red * 65535 + 0.5))
		values:set(i + 1, floor(green * 65535 + 0.5))
		values:set(i + 2, floor(blue * 65535 + 0.5))
		values:set(i + 3, floor(opacity * 65535 + 0.5))
	end
	--: is_function(put, { memories.UInt16s, Number, Number, Number, Number, Number, pictures.Mixing }, {})

	local function closed(colors, frame, mixing, pause)
		--: is(colors, Floats)
		--: is(frame, images.Frame)
		--: is(mixing, pictures.Mixing)
		--: is(pause, Pause)
		local out, width = images.new(memory, frame), frame.width_px
		for y = 0, frame.height_px - 1 do
			for i = y * width * 4, (y + 1) * width * 4 - 1, 4 do
				local opacity = colors:get(i + 3)
				if opacity > 1e-7 then put(out.values, i, colors:get(i) / opacity, colors:get(i + 1) / opacity, colors:get(i + 2) / opacity, opacity, mixing) end
			end
			pause()
		end
		return out
	end
	--: is_function(closed, { Floats, images.Frame, pictures.Mixing, Pause }, { Image })

	-- Each of `count` rows of so many pixels: the new pixels along it, by the weights of the old ones. step: how far one pixel is from the next along it; row: from one
	-- row to the next, in the old and the new.
	local function mix_along(from, old_count, old_step, old_row, to, new_count, new_step, new_row, count, spans, pause)
		--: is(from, Floats)
		--: is(to, Floats)
		--: is(spans, Function({ Number }, { kernels.Span }))
		--: is(pause, Pause)
		for new = 0, new_count - 1 do
			local span = spans(new)
			for row = 0, count - 1 do
				local a, b, c, d = 0, 0, 0, 0
				for k, weight in ipairs(span.weights) do
					local i = old_row * row + old_step * max(0, min(old_count - 1, span.first + k - 1))
					a, b, c, d = a + weight * from:get(i), b + weight * from:get(i + 1), c + weight * from:get(i + 2), d + weight * from:get(i + 3)
				end
				local o = new_row * row + new_step * new
				to:set(o, a)
				to:set(o + 1, b)
				to:set(o + 2, c)
				to:set(o + 3, d)
			end
			pause()
		end
	end
	--: is_function(mix_along, { Floats, Number, Number, Number, Floats, Number, Number, Number, Number, Function({ Number }, { kernels.Span }), Pause }, {})

	local function separate(image, frame, mixing, across, down, pause)
		--: is(image, Image)
		--: is(frame, images.Frame)
		--: is(across, Function({ Number }, { kernels.Span }))
		--: is(down, Function({ Number }, { kernels.Span }))
		--: is(pause, Pause)
		local w, h, width, height = image.frame.width_px, image.frame.height_px, frame.width_px, frame.height_px
		local between, last = memory.Floats(width * h * 4), memory.Floats(width * height * 4)
		mix_along(opened(image, mixing, pause), w, 4, w * 4, between, width, 4, width * 4, h, across, pause)
		mix_along(between, h, width * 4, 4, last, height, width * 4, 4, width, down, pause)
		return closed(last, frame, mixing, pause)
	end
	--: is_function(separate, { Image, images.Frame, pictures.Mixing, Function({ Number }, { kernels.Span }), Function({ Number }, { kernels.Span }), Pause }, { Image })

	local function blurred(step, pause)
		--: is(step, painting.BlurredStep)
		--: is(pause, Pause)
		local weights, reach = kernels.gaussian(step.standard_deviation_px)
		local list = {} --: is(list, List(Number))
		for i = -reach, reach do list[#list + 1] = weights[i] or 0 end
		local function span(new) return { first = new - reach, weights = list } end
		--: is_function(span, { Number }, { kernels.Span })
		return separate(step.image, step.frame, step.mixing, span, span, pause)
	end
	--: is_function(blurred, { painting.BlurredStep, Pause }, { Image })

	local function resized(step, pause)
		--: is(step, painting.ResizedStep)
		--: is(pause, Pause)
		local across, down = kernels.resizing(step.kernel, step.image.frame.width_px, step.frame.width_px), kernels.resizing(step.kernel, step.image.frame.height_px, step.frame.height_px)
		local none = { first = 0, weights = {} } --: is(none, kernels.Span)
		return separate(step.image, step.frame, step.mixing, function(new) return across[new] or none end, function(new) return down[new] or none end, pause)
	end
	--: is_function(resized, { painting.ResizedStep, Pause }, { Image })

	local function moved(step, pause)
		--: is(step, painting.MovedStep)
		--: is(pause, Pause)
		local own, frame, colors = step.image.frame, step.frame, opened(step.image, step.mixing, pause)
		local out, width, height = memory.Floats(frame.width_px * frame.height_px * 4), own.width_px, own.height_px
		local cos, sin = math.cos(math.rad(step.degrees_clockwise)), math.sin(math.rad(step.degrees_clockwise))
		for y = 0, frame.height_px - 1 do
			for x = 0, frame.width_px - 1 do
				local right, down = frame.left_px + x + 0.5 - step.right_px - step.around_x_px, frame.top_px + y + 0.5 - step.down_px - step.around_y_px
				-- From the middle of the first pixel on.
				local u, v = right * cos + down * sin + step.around_x_px - own.left_px - 0.5, down * cos - right * sin + step.around_y_px - own.top_px - 0.5
				local x0, y0 = floor(u), floor(v)
				local o = (y * frame.width_px + x) * 4
				for corner = 0, 3 do
					local cx, cy = x0 + corner % 2, y0 + floor(corner / 2)
					local weight = (corner % 2 == 1 and u - x0 or 1 - u + x0) * (corner > 1 and v - y0 or 1 - v + y0)
					if weight > 0 and cx >= 0 and cx < width and cy >= 0 and cy < height then
						local i = (cy * width + cx) * 4
						for channel = 0, 3 do out:set(o + channel, out:get(o + channel) + weight * colors:get(i + channel)) end
					end
				end
			end
			pause()
		end
		return closed(out, frame, step.mixing, pause)
	end
	--: is_function(moved, { painting.MovedStep, Pause }, { Image })

	local function calculated(step, pause)
		--: is(step, painting.CalculatedStep)
		--: is(pause, Pause)
		local frame, out = step.frame, images.new(memory, step.frame)
		local red, green, blue, opacity = formulas.compiled(step.red), formulas.compiled(step.green), formulas.compiled(step.blue), formulas.compiled(step.opacity)
		local lit, colors = light_table(), {}
		--: is(colors, List(Number))
		for y = 0, frame.height_px - 1 do
			local y_px = (frame.top_px + y + 0.5) / step.px_per_unit
			for x = 0, frame.width_px - 1 do
				local i = (y * frame.width_px + x) * 4
				for n, image in ipairs(step.images) do
					for channel = 0, 3 do
						local value = image.values:get(i + channel)
						colors[(n - 1) * 4 + channel + 1] = channel < 3 and step.mixing == "light" and lit:get(value) or value / 65535
					end
				end
				local x_px = (frame.left_px + x + 0.5) / step.px_per_unit
				put(out.values, i, red(x_px, y_px, colors), green(x_px, y_px, colors), blue(x_px, y_px, colors), opacity(x_px, y_px, colors), step.mixing)
			end
			pause()
		end
		return out
	end
	--: is_function(calculated, { painting.CalculatedStep, Pause }, { Image })

	local function mixed(step, pause)
		--: is(step, painting.MixedStep)
		--: is(pause, Pause)
		local from, to, mask, width = opened(step.from, step.mixing, pause), opened(step.to, step.mixing, pause), step.mask, step.frame.width_px
		for y = 0, step.frame.height_px - 1 do
			for i = y * width * 4, (y + 1) * width * 4 - 1, 4 do
				local share = step.share
				if mask then
					local values = mask.values
					share = share * values:get(i + 3) / 65535 * (0.2126 * values:get(i) + 0.7152 * values:get(i + 1) + 0.0722 * values:get(i + 2)) / 65535
				end
				for o = i, i + 3 do from:set(o, from:get(o) * (1 - share) + to:get(o) * share) end
			end
			pause()
		end
		return closed(from, step.frame, step.mixing, pause)
	end
	--: is_function(mixed, { painting.MixedStep, Pause }, { Image })

	local function laid(step, pause)
		--: is(step, painting.LaidStep)
		--: is(pause, Pause)
		local below, above, blend, width = opened(step.below, step.mixing, pause), opened(step.above, step.mixing, pause), step.blend, step.frame.width_px
		for y = 0, step.frame.height_px - 1 do
			for i = y * width * 4, (y + 1) * width * 4 - 1, 4 do
				local opacity_above, opacity_below = above:get(i + 3), below:get(i + 3)
				for o = i, i + 3 do
					local a, b = above:get(o), below:get(o)
					local value
					if blend == "normal" then value = a + b * (1 - opacity_above)
					elseif blend == "screen" then value = a + b - a * b
					elseif blend == "add" then value = a + b
					elseif o == i + 3 then value = a + b - a * b
					else value = a * b + a * (1 - opacity_below) + b * (1 - opacity_above) end
					below:set(o, min(1, value))
				end
			end
			pause()
		end
		return closed(below, step.frame, step.mixing, pause)
	end
	--: is_function(laid, { painting.LaidStep, Pause }, { Image })

	local function noise(step, pause)
		--: is(step, painting.NoiseStep)
		--: is(pause, Pause)
		local out, width = images.new(memory, step.frame), step.frame.width_px
		-- Park and Miller, "Random number generators: good ones are hard to find", 1988: no number is larger than 2^53.
		local state = step.seed % 2147483646 + 1
		local function next_one()
			state = state * 48271 % 2147483647
			return state / 2147483647
		end
		for _ = 1, 10 do next_one() end
		for y = 0, step.frame.height_px - 1 do
			for x = 0, width - 1, 2 do
				-- Box and Muller, 1958: two at a time.
				local far, angle = math.sqrt(-2 * math.log(next_one())) * step.standard_deviation, 2 * math.pi * next_one()
				for n = 0, min(1, width - 1 - x) do
					local value = step.mean + far * (n == 0 and math.cos(angle) or math.sin(angle))
					put(out.values, (y * width + x + n) * 4, value, value, value, 1, "sRGB")
				end
			end
			pause()
		end
		return out
	end
	--: is_function(noise, { painting.NoiseStep, Pause }, { Image })

	local function written(step, letters, pause)
		--: is(step, painting.TextStep)
		--: is(letters, harfbuzz.M)
		--: is(pause, Pause)
		local file = held(memory.view(step.font.content))
		local fonts = fonts_of({ hb = letters, locale = "C", system = nil, files = { open = function() return file, nil end } })
		local face, why = fonts.face("the font")
		if not face then error(why or "this isn't a font", 0) end
		local line = layouts.new(step.text, { fonts = fonts.list({ face }), size = step.size_px }).lines[1]
		local frame, out, cover = step.frame, images.new(memory, step.frame), covers.new(memory, step.frame.width_px)
		local row = memory.Doubles(max(1, frame.width_px))
		if not line then return out end
		local red, green, blue = floor(step.color.red * 65535 + 0.5), floor(step.color.green * 65535 + 0.5), floor(step.color.blue * 65535 + 0.5)
		for _, run in ipairs(line.runs) do
			local scale, x = step.size_px / run.face.units, step.left_px + run.x - frame.left_px
			for _, glyph in ipairs(run.glyphs) do
				local shift, contours = glyph.shift, run.face.font:outline(glyph.gid)
				if contours then
					local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
					local left, base = x + (shift and shift.x or 0), step.baseline_px - frame.top_px + (shift and shift.y or 0)
					for _, contour in ipairs(contours) do
						for _, point in ipairs(contour) do
							x0, x1 = min(x0, left + point[1] * scale), max(x1, left + point[1] * scale)
							y0, y1 = min(y0, base - point[2] * scale), max(y1, base - point[2] * scale)
						end
					end
					x0, y0, x1, y1 = max(0, floor(x0)), max(0, floor(y0)), min(frame.width_px, math.ceil(x1)), min(frame.height_px, math.ceil(y1))
					if x0 < x1 and y0 < y1 then
						local source = cover:outline(contours, { a = scale, b = 0, c = 0, d = -scale, e = left, f = base }, x0, y0, x1, y1)
						for y = y0, y1 - 1 do
							local a, b, m0, m1, all = source:row(y, row, x0, x1)
							for at = a, b - 1 do
								local covered = at >= m0 and at < m1 and all or row:get(at)
								local i = (y * frame.width_px + at) * 4
								-- Letters that touch cover what neither has covered yet.
								local opacity = 1 - (1 - out.values:get(i + 3) / 65535) * (1 - max(0, min(1, covered)) * step.color.opacity)
								out.values:set(i, red)
								out.values:set(i + 1, green)
								out.values:set(i + 2, blue)
								out.values:set(i + 3, floor(opacity * 65535 + 0.5))
							end
						end
					end
				end
				x = x + glyph.adv
				pause()
			end
		end
		return out
	end
	--: is_function(written, { painting.TextStep, harfbuzz.M, Pause }, { Image })

	local function why_not(step)
		--: is(step, painting.Step)
		if step.is == "SVG" then return "it can't draw SVG" end
		if step.is == "text" and not hb then return "it has nothing that knows fonts" end
		return nil
	end
	--: is_function(why_not, { painting.Step }, { Optional(String) })

	local function calculate(step, pause)
		--: is(step, painting.Step)
		--: is(pause, Pause)
		if step.is == "blurred" then return blurred(step, pause)
		elseif step.is == "resized" then return resized(step, pause)
		elseif step.is == "moved" then return moved(step, pause)
		elseif step.is == "calculated" then return calculated(step, pause)
		elseif step.is == "mixed" then return mixed(step, pause)
		elseif step.is == "laid" then return laid(step, pause)
		elseif step.is == "noise" then return noise(step, pause)
		elseif step.is == "text" then
			local letters = hb
			if letters then return written(step, letters, pause) end
			error("it has nothing that knows fonts", 0)
		else error("it can't draw SVG", 0) end
	end
	--: is_function(calculate, { painting.Step, Pause }, { Image })

	return { name = "our own", most_off = 1 / 65535, why_not = why_not, paint = function(step, told)
		local made, is_stopped = nil, false
		--: is(made, Optional(Image))
		local go_on = in_pieces(function(pause) made = calculate(step, pause) end)
		local function slice()
			if is_stopped then return told({ is = "stopped" }) end
			local until_ms, is_done = tools.now_ms() + SLICE_MS, false
			local ran, why = attempt(function()
				repeat is_done = go_on() until is_done or tools.now_ms() >= until_ms
				return true
			end)
			if not ran then return told(results.failed(why or "it can't be calculated")) end
			if not is_done then return tools.wake(slice, tools.now_ms()) end
			local image = made
			if image then told(results.done(image)) else told(results.failed("nothing was painted")) end
		end
		--: is_function(slice, {}, {})
		tools.wake(slice, tools.now_ms())
		return { stop = function() is_stopped = true end }
	end }
end
