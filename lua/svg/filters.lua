-- The filters of SVG (Filter Effects Module Level 1) on a svg.layers' Layer.
--
--   filters.apply(layers, given, steps, o) -> a new Layer as large as `given`, which stays the caller's
--     o: sx, sy: pixels per unit of the numbers in the steps, across and down; base_x, base_y, base_w, base_h: what `x` and `width` of a step count from, in pixels, with is_box; region: that of the filter
--   filters.reach(steps, sx, sy) -> how far away a pixel can be that changes another one, in pixels
-- Steps that aren't in scene.FILTERS leave everything as it is.
local blending = require("draw.blend")
local layering = require("svg.layers")
local memories = require("bind.memory")
local paths = require("svg.paths")
local scenes = require("svg.scene")
local style = require("svg.style")

local M = {}

--: local Layer = layering.Layer
--: local Layers = layering.Layers
--: local Primitive = scenes.Primitive
--: Options = { sx = Number, sy = Number, is_box = Boolean, base_x = Number, base_y = Number, base_w = Number, base_h = Number }
-- is_linear: its colors are in linearRGB. region: where it can be anything but transparent, in pixels of the layer
--: Result = { layer = Layer, is_linear = Boolean, x0 = Number, y0 = Number, x1 = Number, y1 = Number }

local abs, exp, floor, max, min, pi, sqrt = math.abs, math.exp, math.floor, math.max, math.min, math.pi, math.sqrt


local function pair(text, usual)
	--: is(text, Optional(String)); is(usual, Number)
	local n = paths.numbers(text or "")
	local a = n[1] or usual
	return a, n[2] or a
end
--: is_function(pair, { Optional(String), Number }, { Number, Number })

function M.reach(steps, sx, sy)
	--: is(steps, List(Primitive)); is(sx, Number); is(sy, Number)
	local far, by = 0, max(sx, sy)
	for _, step in ipairs(steps) do
		local at = step.attributes
		if step.name == "feGaussianBlur" or step.name == "feDropShadow" then
			local a, b = pair(at.stdDeviation, step.name == "feDropShadow" and 2 or 0)
			far = far + 3 * max(0, a, b) * by + 2
		end
		if step.name == "feOffset" or step.name == "feDropShadow" then
			local usual = step.name == "feDropShadow" and 2 or 0
			far = far + max(abs(style.number(at.dx, usual)), abs(style.number(at.dy, usual))) * by + 1
		elseif step.name == "feMorphology" then
			local a, b = pair(at.radius, 0)
			far = far + max(0, a, b) * by + 1
		elseif step.name == "feTile" then return math.huge end
	end
	return far
end
--: is_function(M.reach, { List(Primitive), Number, Number }, { Number })

local function to_linear(v)
	--: is(v, Number)
	return v <= 0.04045 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
end
--: is_function(to_linear, { Number }, { Number })
local function to_srgb(v)
	--: is(v, Number)
	return v <= 0.0031308 and v * 12.92 or 1.055 * v ^ (1 / 2.4) - 0.055
end
--: is_function(to_srgb, { Number }, { Number })
local STEPS = 4096
local LINEAR, SRGB = {}, {} --: is(LINEAR, List(Number)); is(SRGB, List(Number))
for i = 0, STEPS do LINEAR[i + 1], SRGB[i + 1] = to_linear(i / STEPS), to_srgb((i / STEPS) ^ 2) end

local function convert(px, count, is_linear)
	--: is(px, memories.Floats); is(count, Number); is(is_linear, Boolean)
	for i = 0, 4 * (count - 1), 4 do
		local a = px:get(i + 3)
		if a > 0 then
			for k = i, i + 2 do
				local v = min(1, px:get(k) / a)
				if v > 0 then
					-- Dark colors of linearRGB are far apart in sRGB, so this one is by the root.
					if is_linear then v = LINEAR[floor(v * STEPS + 0.5) + 1] or v else v = SRGB[floor(sqrt(v) * STEPS + 0.5) + 1] or v end
					px:set(k, v * a)
				end
			end
		end
	end
end

-- One row or column after the other, each number's neighbors summed up. along: from one pixel to the next, in numbers; across: from one line to the next.
local function box_blur(from, to, lines, length, along, across, before, size)
	--: is(from, memories.Floats); is(to, memories.Floats); is(lines, Number); is(length, Number); is(along, Number); is(across, Number); is(before, Number); is(size, Number)
	local after = size - 1 - before
	for line = 0, lines - 1 do
		for k = 0, 3 do
			local base, sum = line * across + k, 0
			for i = 0, min(length, after) - 1 do sum = sum + from:get(base + i * along) end
			for i = 0, length - 1 do
				if i + after < length then sum = sum + from:get(base + (i + after) * along) end
				if i - before - 1 >= 0 then sum = sum - from:get(base + (i - before - 1) * along) end
				to:set(base + i * along, max(0, sum / size))
			end
		end
	end
end

local function kernel_blur(from, to, lines, length, along, across, deviation)
	--: is(from, memories.Floats); is(to, memories.Floats); is(lines, Number); is(length, Number); is(along, Number); is(across, Number); is(deviation, Number)
	local far, parts, sum = math.ceil(3 * deviation), {}, 0 --: is(parts, List(Number))
	for i = -far, far do
		local part = exp(-i * i / (2 * deviation * deviation))
		parts[i + far + 1], sum = part, sum + part
	end
	for i = 1, #parts do parts[i] = (parts[i] or 0) / sum end
	for line = 0, lines - 1 do
		for i = 0, length - 1 do
			local r, g, b, a = 0, 0, 0, 0
			for j = max(-far, -i), min(far, length - 1 - i) do
				local at, part = line * across + (i + j) * along, parts[j + far + 1] or 0
				r, g, b, a = r + from:get(at) * part, g + from:get(at + 1) * part, b + from:get(at + 2) * part, a + from:get(at + 3) * part
			end
			local at = line * across + i * along
			to:set(at, r) to:set(at + 1, g) to:set(at + 2, b) to:set(at + 3, a)
		end
	end
end

function M.apply(layers, given, steps, o)
	--: is(layers, Layers); is(given, Layer); is(steps, List(Primitive)); is(o, Options)
	local w, h = given.w, given.h
	local count = w * h
	local size = count * 4
	local all = {} --: is(all, List(Layer))
	local function new()
		local layer = layers:layer(given.x0, given.y0, given.x1, given.y1)
		all[#all + 1] = layer
		return layer
	end
	--: is_function(new, {}, { Layer })
	local function copy_of(layer)
		--: is(layer, Layer)
		local out = new()
		out.px:copy(0, layer.px, 0, size)
		return out
	end
	--: is_function(copy_of, { Layer }, { Layer })
	local function result(layer, is_linear)
		--: is(layer, Layer); is(is_linear, Boolean)
		return { layer = layer, is_linear = is_linear, x0 = 0, y0 = 0, x1 = w, y1 = h }
	end
	--: is_function(result, { Layer, Boolean }, { Result })
	local source = result(given, false)
	local named, last = {}, source --: is(named, Map(String, Result))

	-- In the space of colors of the step; what comes out isn't changed by anybody.
	local function input(name, is_linear)
		--: is(name, Optional(String)); is(is_linear, Boolean)
		local one = last
		if name == "SourceGraphic" then one = source
		elseif name == "SourceAlpha" then
			local known = named[" alpha"]
			if not known then
				local layer = copy_of(given)
				for i = 0, size - 1, 4 do
					layer.px:set(i, 0) layer.px:set(i + 1, 0) layer.px:set(i + 2, 0)
				end
				known = result(layer, is_linear)
				named[" alpha"] = known
			end
			known.is_linear = is_linear
			return known
		elseif name == "BackgroundImage" or name == "BackgroundAlpha" then return result(new(), is_linear)
		elseif name and name ~= "" then one = named[name] or last end
		if one.is_linear == is_linear then return one end
		local layer = copy_of(one.layer)
		convert(layer.px, count, is_linear)
		return { layer = layer, is_linear = is_linear, x0 = one.x0, y0 = one.y0, x1 = one.x1, y1 = one.y1 }
	end
	--: is_function(input, { Optional(String), Boolean }, { Result })

	local function flood(layer, own, is_linear)
		--: is(layer, Layer); is(own, style.Style); is(is_linear, Boolean)
		local r, g, b, a = style.color(own["flood-color"] or "black", own)
		local red, green, blue, alpha = r or 0, g or 0, b or 0, (a or 1) * max(0, min(1, style.number(own["flood-opacity"], 1)))
		if is_linear then red, green, blue = to_linear(red), to_linear(green), to_linear(blue) end
		for i = 0, size - 1, 4 do
			layer.px:set(i, red * alpha) layer.px:set(i + 1, green * alpha) layer.px:set(i + 2, blue * alpha) layer.px:set(i + 3, alpha)
		end
	end
	local function blur(from, x, y)
		--: is(from, Layer); is(x, Number); is(y, Number)
		local current = from
		local function one(deviation, lines, length, along, across)
			--: is(deviation, Number); is(lines, Number); is(length, Number); is(along, Number); is(across, Number)
			if deviation < 0.1 then return end
			if deviation < 2 then
				local out = new()
				kernel_blur(current.px, out.px, lines, length, along, across, deviation)
				current = out
				return
			end
			local d = floor(deviation * 3 * sqrt(2 * pi) / 4 + 0.5)
			-- Longer than everything there is can't change more.
			d = min(d, 2 * length + 1)
			local a, b = new(), new()
			local half = floor(d / 2)
			if d % 2 == 1 then
				box_blur(current.px, a.px, lines, length, along, across, half, d)
				box_blur(a.px, b.px, lines, length, along, across, half, d)
				box_blur(b.px, a.px, lines, length, along, across, half, d)
			else
				box_blur(current.px, a.px, lines, length, along, across, half, d)
				box_blur(a.px, b.px, lines, length, along, across, half - 1, d)
				box_blur(b.px, a.px, lines, length, along, across, half, d + 1)
			end
			current = a
		end
		one(x, h, w, 4, 4 * w)
		one(y, w, h, 4 * w, 4)
		return current
	end
	--: is_function(blur, { Layer, Number, Number }, { Layer })
	local function shifted(from, x, y)
		--: is(from, Layer); is(x, Number); is(y, Number)
		local out = new()
		local dx, dy = floor(x + 0.5), floor(y + 0.5)
		if abs(dx) >= w or abs(dy) >= h then return out end
		for row = max(0, dy), min(h, h + dy) - 1 do out.px:copy((row * w + max(0, dx)) * 4, from.px, ((row - dy) * w + max(0, -dx)) * 4, (w - abs(dx)) * 4) end
		return out
	end
	--: is_function(shifted, { Layer, Number, Number }, { Layer })
	local function over(top, below)
		--: is(top, memories.Floats); is(below, memories.Floats)
		for i = 0, size - 1, 4 do
			local rest = 1 - top:get(i + 3)
			for k = i, i + 3 do below:set(k, top:get(k) + below:get(k) * rest) end
		end
	end

	for _, step in ipairs(steps) do
		local name, at, own = step.name, step.attributes, step.style
		local is_linear = (own["color-interpolation-filters"] or "linearRGB"):lower() ~= "srgb"
		local made = nil --: is(made, Optional(Layer))
		if name == "feGaussianBlur" then
			local x, y = pair(at.stdDeviation, 0)
			made = blur(input(at["in"], is_linear).layer, max(0, x) * o.sx, max(0, y) * o.sy)
		elseif name == "feOffset" then made = shifted(input(at["in"], is_linear).layer, style.number(at.dx, 0) * o.sx, style.number(at.dy, 0) * o.sy)
		elseif name == "feFlood" then
			made = new()
			flood(made, own, is_linear)
		elseif name == "feDropShadow" then
			local from = input(at["in"], is_linear).layer
			local x, y = pair(at.stdDeviation, 2)
			local shade = blur(shifted(from, style.number(at.dx, 2) * o.sx, style.number(at.dy, 2) * o.sy), max(0, x) * o.sx, max(0, y) * o.sy)
			local out = new()
			flood(out, own, is_linear)
			for i = 0, size - 1, 4 do
				local a = shade.px:get(i + 3)
				for k = i, i + 3 do out.px:set(k, out.px:get(k) * a) end
			end
			over(from.px, out.px)
			made = out
		elseif name == "feMerge" then
			local out = new()
			for _, part in ipairs(step.parts) do if part.name == "feMergeNode" then over(input(part.attributes["in"], is_linear).layer.px, out.px) end end
			made = out
		elseif name == "feColorMatrix" then
			local from, out, n = input(at["in"], is_linear).layer, new(), paths.numbers(at.values or "")
			local kind = at.type or "matrix"
			if kind == "luminanceToAlpha" then n = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.2125, 0.7154, 0.0721, 0, 0 }
			elseif kind == "saturate" then
				local s = n[1] or 1
				n = { 0.213 + 0.787 * s, 0.715 - 0.715 * s, 0.072 - 0.072 * s, 0, 0, 0.213 - 0.213 * s, 0.715 + 0.285 * s, 0.072 - 0.072 * s, 0, 0, 0.213 - 0.213 * s, 0.715 - 0.715 * s, 0.072 + 0.928 * s, 0, 0, 0, 0, 0, 1, 0 }
			elseif kind == "hueRotate" then
				local c, s = math.cos(math.rad(n[1] or 0)), math.sin(math.rad(n[1] or 0))
				n = { 0.213 + c * 0.787 - s * 0.213, 0.715 - c * 0.715 - s * 0.715, 0.072 - c * 0.072 + s * 0.928, 0, 0, 0.213 - c * 0.213 + s * 0.143, 0.715 + c * 0.285 + s * 0.140, 0.072 - c * 0.072 - s * 0.283, 0, 0,
					0.213 - c * 0.213 - s * 0.787, 0.715 - c * 0.715 + s * 0.715, 0.072 + c * 0.928 + s * 0.072, 0, 0, 0, 0, 0, 1, 0 }
			end
			if #n ~= 20 then n = { 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0 } end
			for i = 0, size - 1, 4 do
				local a = from.px:get(i + 3)
				local r, g, b = 0, 0, 0
				if a > 0 then r, g, b = from.px:get(i) / a, from.px:get(i + 1) / a, from.px:get(i + 2) / a end
				local function line(k)
					--: is(k, Number)
					return max(0, min(1, (n[k] or 0) * r + (n[k + 1] or 0) * g + (n[k + 2] or 0) * b + (n[k + 3] or 0) * a + (n[k + 4] or 0)))
				end
				local alpha = line(16)
				out.px:set(i, line(1) * alpha) out.px:set(i + 1, line(6) * alpha) out.px:set(i + 2, line(11) * alpha) out.px:set(i + 3, alpha)
			end
			made = out
		elseif name == "feComponentTransfer" then
			local from, out, tables = input(at["in"], is_linear).layer, new(), {} --: is(tables, List(List(Number)))
			for channel, its in ipairs({ "feFuncR", "feFuncG", "feFuncB", "feFuncA" }) do
				local values = {} --: is(values, List(Number))
				for i = 0, 1024 do values[i + 1] = i / 1024 end
				for _, part in ipairs(step.parts) do
					if part.name == its then
						local said, listed = part.attributes, paths.numbers(part.attributes.tableValues or "")
						local count_of = #listed
						for i = 0, 1024 do
							local c = i / 1024
							local v = c
							if said.type == "linear" then v = style.number(said.slope, 1) * c + style.number(said.intercept, 0)
							elseif said.type == "gamma" then v = style.number(said.amplitude, 1) * c ^ style.number(said.exponent, 1) + style.number(said.offset, 0)
							elseif said.type == "discrete" and count_of > 0 then v = listed[min(count_of, floor(c * count_of) + 1)] or c
							elseif said.type == "table" and count_of > 0 then
								local k = min(max(0, count_of - 2), floor(c * (count_of - 1)))
								local a, b = listed[k + 1] or 0, listed[k + 2] or listed[k + 1] or 0
								v = a + (c * (count_of - 1) - k) * (b - a)
							end
							values[i + 1] = max(0, min(1, v))
						end
					end
				end
				tables[channel] = values
			end
			local red, green, blue, alphas = tables[1] or {}, tables[2] or {}, tables[3] or {}, tables[4] or {}
			for i = 0, size - 1, 4 do
				local a = from.px:get(i + 3)
				local r, g, b = 0, 0, 0
				if a > 0 then r, g, b = from.px:get(i) / a, from.px:get(i + 1) / a, from.px:get(i + 2) / a end
				local alpha = alphas[floor(min(1, a) * 1024 + 0.5) + 1] or a
				out.px:set(i, (red[floor(min(1, r) * 1024 + 0.5) + 1] or r) * alpha) out.px:set(i + 1, (green[floor(min(1, g) * 1024 + 0.5) + 1] or g) * alpha)
				out.px:set(i + 2, (blue[floor(min(1, b) * 1024 + 0.5) + 1] or b) * alpha) out.px:set(i + 3, alpha)
			end
			made = out
		elseif name == "feComposite" then
			local a, b, out = input(at["in"], is_linear).layer.px, input(at.in2, is_linear).layer.px, new()
			local kind = at.operator or "over"
			local k1, k2, k3, k4 = style.number(at.k1, 0), style.number(at.k2, 0), style.number(at.k3, 0), style.number(at.k4, 0)
			for i = 0, size - 1, 4 do
				local aa, ba = a:get(i + 3), b:get(i + 3)
				local by_a, by_b = 1, 1 - aa
				if kind == "in" then by_a, by_b = ba, 0 elseif kind == "out" then by_a, by_b = 1 - ba, 0 elseif kind == "atop" then by_a, by_b = ba, 1 - aa elseif kind == "xor" then by_a, by_b = 1 - ba, 1 - aa elseif kind == "lighter" then by_b = 1 end
				if kind == "arithmetic" then
					local alpha = max(0, min(1, k1 * aa * ba + k2 * aa + k3 * ba + k4))
					for k = i, i + 2 do out.px:set(k, max(0, min(alpha, k1 * a:get(k) * b:get(k) + k2 * a:get(k) + k3 * b:get(k) + k4))) end
					out.px:set(i + 3, alpha)
				else for k = i, i + 3 do out.px:set(k, min(1, a:get(k) * by_a + b:get(k) * by_b)) end end
			end
			made = out
		elseif name == "feBlend" then
			made = copy_of(input(at.in2, is_linear).layer)
			M.blend(input(at["in"], is_linear).layer.px, made.px, 0, count, at.mode or own.mode or "normal")
		elseif name == "feMorphology" then
			local from, x, y = input(at["in"], is_linear).layer, pair(at.radius, 0)
			local is_dilated = at.operator == "dilate"
			local function one(lines, length, along, across, radius)
				--: is(lines, Number); is(length, Number); is(along, Number); is(across, Number); is(radius, Number)
				-- Further than this, all is the same, or nobody waits for it.
				local far, out = min(floor(radius + 0.5), length, 256), new()
				for line = 0, lines - 1 do
					for i = 0, length - 1 do
						for k = 0, 3 do
							local best = is_dilated and 0 or 1
							if not is_dilated and (i - far < 0 or i + far >= length) then best = 0 end
							for j = max(0, i - far), min(length - 1, i + far) do
								local v = from.px:get(line * across + j * along + k)
								if is_dilated then best = max(best, v) else best = min(best, v) end
							end
							out.px:set(line * across + i * along + k, best)
						end
					end
				end
				from = out
			end
			if x > 0 or y > 0 then
				one(h, w, 4, 4 * w, x * o.sx)
				one(w, h, 4 * w, 4, y * o.sy)
			end
			made = from
		elseif name == "feTile" then
			local from, out = input(at["in"], is_linear), new()
			local x0, y0, tile_w, tile_h = floor(from.x0 + 0.5), floor(from.y0 + 0.5), floor(from.x1 - from.x0 + 0.5), floor(from.y1 - from.y0 + 0.5)
			if tile_w > 0 and tile_h > 0 then
				for y = 0, h - 1 do
					local its_y = y0 + (y - y0) % tile_h
					if its_y >= 0 and its_y < h then
						for x = 0, w - 1 do
							local its_x = x0 + (x - x0) % tile_w
							if its_x >= 0 and its_x < w then for k = 0, 3 do out.px:set((y * w + x) * 4 + k, from.layer.px:get((its_y * w + its_x) * 4 + k)) end end
						end
					end
				end
			end
			made = out
		else made = input(at["in"], is_linear).layer end
		local done = result(made, is_linear)
		if at.x or at.y or at.width or at.height then
			local function place(text, base, whole, by, usual)
				--: is(text, Optional(String)); is(base, Number); is(whole, Number); is(by, Number); is(usual, Number)
				local length = style.length(text, 1, 16)
				if not length then return usual end
				return base + (o.is_box and length * whole or length * by)
			end
			--: is_function(place, { Optional(String), Number, Number, Number, Number }, { Number })
			local x0, y0 = place(at.x, o.base_x, o.base_w, o.sx, 0), place(at.y, o.base_y, o.base_h, o.sy, 0)
			local x1, y1 = at.width and x0 + place(at.width, 0, o.base_w, o.sx, 0) or w, at.height and y0 + place(at.height, 0, o.base_h, o.sy, 0) or h
			done.x0, done.y0, done.x1, done.y1 = x0, y0, x1, y1
			local left, top, right, bottom = floor(x0 + 0.5), floor(y0 + 0.5), floor(x1 + 0.5), floor(y1 + 0.5)
			if left > 0 or top > 0 or right < w or bottom < h then
				local cut = new()
				local from, to = max(0, left), min(w, right)
				if to > from then for y = max(0, top), min(h, bottom) - 1 do cut.px:copy((y * w + from) * 4, made.px, (y * w + from) * 4, (to - from) * 4) end end
				done.layer = cut
			end
		end
		last = done
		if at.result then named[at.result] = done end
	end
	local out = last.layer
	-- What it was made of stays as it is.
	if out == given or last.is_linear then
		out = copy_of(out)
		if last.is_linear then convert(out.px, count, false) end
	end
	for _, one in ipairs(all) do if one ~= out then layers:free(one) end end
	return out
end
--: is_function(M.apply, { Layers, Layer, List(Primitive), Options }, { Layer })

-- Puts `top` over `below`, both multiplied by their alpha, from pixel `from` on. mode: as in mix-blend-mode.
function M.blend(top, below, from, count, mode)
	--: is(top, memories.Floats); is(below, memories.Floats); is(from, Number); is(count, Number); is(mode, String)
	local name = mode:gsub("-", "_")
	local separable, whole = blending.separable[name], blending.whole[name]
	for i = 4 * from, 4 * (from + count) - 4, 4 do
		local as = top:get(i + 3)
		if as > 0 then
			local ab = below:get(i + 3)
			if ab > 0 and (separable or whole) then
				local rs, gs, bs, rb, gb, bb = min(1, top:get(i) / as), min(1, top:get(i + 1) / as), min(1, top:get(i + 2) / as), min(1, below:get(i) / ab), min(1, below:get(i + 1) / ab), min(1, below:get(i + 2) / ab)
				local r, g, b = 0, 0, 0
				if separable then r, g, b = separable(rb, rs), separable(gb, gs), separable(bb, bs)
				elseif whole then r, g, b = whole(rb, gb, bb, rs, gs, bs) end
				below:set(i, top:get(i) * (1 - ab) + below:get(i) * (1 - as) + as * ab * r)
				below:set(i + 1, top:get(i + 1) * (1 - ab) + below:get(i + 1) * (1 - as) + as * ab * g)
				below:set(i + 2, top:get(i + 2) * (1 - ab) + below:get(i + 2) * (1 - as) + as * ab * b)
			else for k = i, i + 2 do below:set(k, top:get(k) + below:get(k) * (1 - as)) end end
			below:set(i + 3, as + ab * (1 - as))
		end
	end
end
--: is_function(M.blend, { memories.Floats, memories.Floats, Number, Number, String }, {})

return M
