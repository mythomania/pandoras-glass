-- Draws a svg.scene Scene, at any size and any part of it.
--
--   painting.new(memory, scene, pictures) -> Painter. pictures: the pixels of those in it, by address, as many as there are: blue, green, red, alpha, multiplied by the alpha
--   Painter:draw(x, y, scale_x, scale_y, w, h, into): w by h pixels, the first of which is at x, y in the picture's own size, enlarged by the scales. into: 4 bytes per pixel: blue, green, red, alpha, not multiplied
--
-- A shape covers a pixel by its area in it, and what is covered several times is put over each other, so that shapes that only touch let a little through between them, as in browsers.
local affine = require("draw.affine")
local cover = require("svg.cover")
local filters = require("svg.filters")
local harfbuzz = require("text.harfbuzz")
local layering = require("svg.layers")
local memories = require("bind.memory")
local paths = require("svg.paths")
local scenes = require("svg.scene")
local stroke = require("svg.stroke")
local texts = require("svg.texts")

local M = {}

--: local Affine = harfbuzz.Affine
--: local Box = texts.Box
--: local Clip = scenes.Clip
--: local Gradient = scenes.Gradient
--: local Group = scenes.Group
--: local Layer = layering.Layer
--: local Node = scenes.Node
--: local Paint = scenes.Paint
--: local Pattern = scenes.Pattern
--: local Shape = scenes.Shape
-- What may be painted: pixels of the target, and how much of each. mask covers all of them
--: Seen = { x0 = Number, y0 = Number, x1 = Number, y1 = Number, mask = Optional(Layer) }
-- Writes the colors of the pixels from `from` to before `to` of a row into Painter.row, multiplied by the alpha
--: Source = Function({ Number, Number, Number }, {})

local abs, ceil, floor, max, min, sqrt = math.abs, math.ceil, math.floor, math.max, math.min, math.sqrt

-- How far a curve may be from its lines (pixels).
local TOLERANCE = 0.05
-- What all layers of one drawing may take (bytes), the most pixels in which a filter works, and the most that a tile of a pattern is drawn in.
local MOST_BYTES, MOST_FILTERED, MOST_TILE = 2 ^ 29, 2 ^ 21, 2 ^ 20
-- A stroke that is thinner is drawn as wide as this, and paler.
local THINNEST = 0.25
local SHADES = 1024
-- Patterns in patterns in masks: each can multiply the work.
local DEEPEST = 12

local SAME = { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 } --: is(SAME, Affine)

local Painter = {}
Painter.__index = Painter

--: Level = { w = Number, h = Number, px = memories.Bytes }

function M.new(memory, scene, pictures)
	--: is(memory, memories.Memory); is(scene, scenes.Scene); is(pictures, Map(String, Level))
	local levels, shades = {}, {} --: is(levels, Map(String, List(Level))); is(shades, Map(Gradient, memories.Floats))
	return setmetatable({ memory = memory, scene = scene, pictures = pictures, levels = levels, shades = shades, layers = layering.new(memory, MOST_BYTES), row = memory.Floats(4), scale = 1, depth = 0 }, Painter)
end
--: is_function(M.new, { memories.Memory, scenes.Scene, Map(String, Level) }, { Painter })

local function size_of(by)
	--: is(by, Affine)
	return sqrt(by.a * by.a + by.b * by.b), sqrt(by.c * by.c + by.d * by.d)
end
--: is_function(size_of, { Affine }, { Number, Number })

local function in_box(box)
	--: is(box, Box)
	return { a = box.x1 - box.x0, b = 0, c = 0, d = box.y1 - box.y0, e = box.x0, f = box.y0 }
end
--: is_function(in_box, { Box }, { Affine })

-- The pixels of a box, within what is seen; nil if there are none.
local function part_of(seen, box, by, more)
	--: is(seen, Seen); is(box, Optional(Box)); is(by, Affine); is(more, Number)
	if not box then return nil end
	local x0, y0, x1, y1 = affine.around(by, box.x0, box.y0, box.x1, box.y1)
	-- What isn't a number compares as false with everything.
	if not (x0 == x0 and y0 == y0 and x1 == x1 and y1 == y1) then return nil end
	local left, top, right, bottom = max(seen.x0, floor(max(-1e9, x0) - more)), max(seen.y0, floor(max(-1e9, y0) - more)), min(seen.x1, ceil(min(1e9, x1) + more)), min(seen.y1, ceil(min(1e9, y1) + more))
	if left >= right or top >= bottom then return nil end
	return { x0 = left, y0 = top, x1 = right, y1 = bottom, mask = seen.mask }
end
--: is_function(part_of, { Seen, Optional(Box), Affine, Number }, { Optional(Seen) })

-- Sources -------------------------------------------------------------------

function Painter:shades_of(gradient)
	--: is(gradient, Gradient)
	local known = self.shades[gradient]
	if known then return known end
	local out, stops, k = self.memory.Floats(4 * (SHADES + 1)), gradient.stops, 1
	for i = 0, SHADES do
		local t = i / SHADES
		local a, b = stops[k], stops[k + 1]
		while b and b.at <= t do
			k = k + 1
			a, b = b, stops[k + 1]
		end
		if a then
			local r, g, bl, al = a.r, a.g, a.b, a.a
			if b and t > a.at and b.at > a.at then
				local by = (t - a.at) / (b.at - a.at)
				r, g, bl, al = r + (b.r - r) * by, g + (b.g - g) * by, bl + (b.b - bl) * by, al + (b.a - al) * by
			end
			out:set(4 * i, r * al) out:set(4 * i + 1, g * al) out:set(4 * i + 2, bl * al) out:set(4 * i + 3, al)
		end
	end
	self.shades[gradient] = out
	return out
end
--: is_function(Painter.shades_of, { Painter, Gradient }, { memories.Floats })

function Painter:gradient_source(gradient, box, by)
	--: is(gradient, Gradient); is(box, Box); is(by, Affine)
	local to = by
	if gradient.is_box then
		if not (box.x1 > box.x0 and box.y1 > box.y0) then return nil end
		to = affine.times(to, in_box(box))
	end
	local back = paths.inverse(affine.times(to, gradient.transform))
	if not back then
		-- `inverse` gives up below a size that small shapes in large units have.
		return nil
	end
	local shades, row, spread = self:shades_of(gradient), self.row, gradient.spread
	local a, b, c, d, e, f = back.a, back.b, back.c, back.d, back.e, back.f
	local function put(at, t)
		--: is(at, Number); is(t, Number)
		if spread == "repeat" then t = t - floor(t) elseif spread == "reflect" then
			t = t - 2 * floor(t / 2)
			if t > 1 then t = 2 - t end
		end
		-- What isn't a number is the last color.
		local i = 4 * floor((t < 0 and 0 or t < 1 and t or 1) * SHADES + 0.5)
		row:set(at, shades:get(i)) row:set(at + 1, shades:get(i + 1)) row:set(at + 2, shades:get(i + 2)) row:set(at + 3, shades:get(i + 3))
	end
	if not gradient.is_radial then
		local x1, y1, dx, dy = gradient.x1, gradient.y1, gradient.x2 - gradient.x1, gradient.y2 - gradient.y1
		local size = dx * dx + dy * dy
		if size == 0 then return function(_, from, to_x) for x = from, to_x - 1 do put(4 * (x - from), 1) end end end
		dx, dy = dx / size, dy / size
		return function(y, from, to_x)
			local v = (c * (y + 0.5) + e - x1) * dx + (d * (y + 0.5) + f - y1) * dy
			local step = a * dx + b * dy
			for x = from, to_x - 1 do put(4 * (x - from), v + (x + 0.5) * step) end
		end
	end
	local cx, cy, r, fr = gradient.x2, gradient.y2, gradient.r, gradient.fr
	local fx, fy = gradient.fx, gradient.fy
	if r <= 0 then return function(_, from, to_x) for x = from, to_x - 1 do put(4 * (x - from), 1) end end end
	-- The focus is moved into the circle.
	local far = sqrt((fx - cx) ^ 2 + (fy - cy) ^ 2)
	local most = max(0, r - fr) * 0.999
	if far > most then
		local by_ = far > 0 and most / far or 0
		fx, fy = cx + (fx - cx) * by_, cy + (fy - cy) * by_
	end
	-- The circles between that around the focus and the outer one: |p - (f + t (c - f))| = fr + t (r - fr).
	local gx, gy, gr = cx - fx, cy - fy, r - fr
	local qa = gx * gx + gy * gy - gr * gr
	return function(y, from, to_x)
		for x = from, to_x - 1 do
			local px, py = a * (x + 0.5) + c * (y + 0.5) + e - fx, b * (x + 0.5) + d * (y + 0.5) + f - fy
			local qb, qc = px * gx + py * gy + fr * gr, px * px + py * py - fr * fr
			local t = 1
			if abs(qa) < 1e-12 then t = qb ~= 0 and qc / (2 * qb) or 1 else
				local inside = qb * qb - qa * qc
				-- qa is below 0, as the focus is inside.
				if inside >= 0 then t = (qb - sqrt(inside)) / qa end
			end
			put(4 * (x - from), t)
		end
	end
end
--: is_function(Painter.gradient_source, { Painter, Gradient, Box, Affine }, { Optional(Source) })

-- From pixels that are elsewhere: back takes the middle of a pixel to theirs. repeats: they go on and on.
function Painter:layer_source(layer, back, repeats)
	--: is(layer, Layer); is(back, Affine); is(repeats, Boolean)
	local px, w, h, row = layer.px, layer.w, layer.h, self.row
	local a, b, c, d, e, f = back.a, back.b, back.c, back.d, back.e, back.f
	return function(y, from, to)
		for x = from, to - 1 do
			local u, v = a * (x + 0.5) + c * (y + 0.5) + e - 0.5, b * (x + 0.5) + d * (y + 0.5) + f - 0.5
			local i, j = floor(u), floor(v)
			local s, t = u - i, v - j
			local i1, j1 = i + 1, j + 1
			if repeats then i, j, i1, j1 = i % w, j % h, i1 % w, j1 % h
			else i, j, i1, j1 = max(0, min(w - 1, i)), max(0, min(h - 1, j)), max(0, min(w - 1, i1)), max(0, min(h - 1, j1)) end
			local p, q, r, o, at = 4 * (j * w + i), 4 * (j * w + i1), 4 * (j1 * w + i), 4 * (j1 * w + i1), 4 * (x - from)
			for k = 0, 3 do row:set(at + k, (px:get(p + k) * (1 - s) + px:get(q + k) * s) * (1 - t) + (px:get(r + k) * (1 - s) + px:get(o + k) * s) * t) end
		end
	end
end
--: is_function(Painter.layer_source, { Painter, Layer, Affine, Boolean }, { Source })

-- A picture that gets smaller is halved first, until each of its pixels counts.
function Painter:picture_source(image, by)
	--: is(image, scenes.Image); is(by, Affine)
	local first = self.pictures[image.address]
	if not first then return nil end
	local across, down = size_of(affine.times(by, { a = image.w / first.w, b = 0, c = 0, d = image.h / first.h, e = 0, f = 0 }))
	local levels = self.levels[image.address] or { first }
	local wanted, scale = 1, min(1, max(across, down))
	while scale < 0.5 do
		scale, wanted = scale * 2, wanted + 1
		local last = levels[wanted - 1]
		if not last or last.w == 1 and last.h == 1 then
			wanted = wanted - 1
			break
		end
		if not levels[wanted] then
			local w, h = max(1, floor(last.w / 2)), max(1, floor(last.h / 2))
			local px, from = self.memory.Bytes(4 * w * h), last.px
			for y = 0, h - 1 do
				local y0, y1 = min(last.h - 1, 2 * y) * last.w, min(last.h - 1, 2 * y + 1) * last.w
				for x = 0, w - 1 do
					local x0, x1 = min(last.w - 1, 2 * x), min(last.w - 1, 2 * x + 1)
					for k = 0, 3 do px:set(4 * (y * w + x) + k, floor((from:get(4 * (y0 + x0) + k) + from:get(4 * (y0 + x1) + k) + from:get(4 * (y1 + x0) + k) + from:get(4 * (y1 + x1) + k) + 2) / 4)) end
				end
			end
			local new = { w = w, h = h, px = px } --: is(new, Level)
			levels[wanted] = new
		end
	end
	self.levels[image.address] = levels
	local level = levels[wanted]
	if not level then return nil end
	local back = paths.inverse(affine.times(by, { a = image.w / level.w, b = 0, c = 0, d = image.h / level.h, e = 0, f = 0 }))
	if not back then return nil end
	local px, w, h, row = level.px, level.w, level.h, self.row
	local a, b, c, d, e, f, is_sharp = back.a, back.b, back.c, back.d, back.e, back.f, image.is_sharp and scale >= 1
	return function(y, from, to)
		for x = from, to - 1 do
			local u, v = a * (x + 0.5) + c * (y + 0.5) + e - 0.5, b * (x + 0.5) + d * (y + 0.5) + f - 0.5
			if is_sharp then u, v = floor(u + 0.5), floor(v + 0.5) end
			local i, j = floor(u), floor(v)
			local s, t = u - i, v - j
			local i0, j0, i1, j1 = max(0, min(w - 1, i)), max(0, min(h - 1, j)), max(0, min(w - 1, i + 1)), max(0, min(h - 1, j + 1))
			local p, q, r, o, at = 4 * (j0 * w + i0), 4 * (j0 * w + i1), 4 * (j1 * w + i0), 4 * (j1 * w + i1), 4 * (x - from)
			for k = 0, 3 do
				-- Blue comes first there.
				local value = (px:get(p + k) * (1 - s) + px:get(q + k) * s) * (1 - t) + (px:get(r + k) * (1 - s) + px:get(o + k) * s) * t
				row:set(at + (k == 3 and 3 or 2 - k), value / 255)
			end
		end
	end
end
--: is_function(Painter.picture_source, { Painter, scenes.Image, Affine }, { Optional(Source) })

-- Painting --------------------------------------------------------------------

-- What was scan converted, onto the target.
function Painter:fill(area, is_even_odd, seen, target, r, g, b, alpha, source)
	--: is(area, cover.Cover); is(is_even_odd, Boolean); is(seen, Seen); is(target, Layer); is(r, Number); is(g, Number); is(b, Number); is(alpha, Number); is(source, Optional(Source))
	local px, wide, mask, row = target.px, target.w, seen.mask, self.row
	local red, green, blue = r * alpha, g * alpha, b * alpha
	area:rows(is_even_odd, function(y, covered, from, to)
		local at, first = 4 * ((y - target.y0) * wide + from - target.x0), from - area.x0
		local mask_px, mask_at = mask and mask.px, mask and (y - mask.y0) * mask.w + from - mask.x0 or 0
		if source then
			source(y, from, to)
			for i = 0, to - from - 1 do
				local c = covered:get(first + i) * alpha
				if mask_px then c = c * mask_px:get(mask_at + i) end
				if c > 0 then
					local k, s = at + 4 * i, 4 * i
					local rest = 1 - row:get(s + 3) * c
					px:set(k, px:get(k) * rest + row:get(s) * c) px:set(k + 1, px:get(k + 1) * rest + row:get(s + 1) * c)
					px:set(k + 2, px:get(k + 2) * rest + row:get(s + 2) * c) px:set(k + 3, px:get(k + 3) * rest + row:get(s + 3) * c)
				end
			end
			return
		end
		for i = 0, to - from - 1 do
			local c = covered:get(first + i)
			if mask_px then c = c * mask_px:get(mask_at + i) end
			if c > 0 then
				local k, rest = at + 4 * i, 1 - alpha * c
				px:set(k, px:get(k) * rest + red * c) px:set(k + 1, px:get(k + 1) * rest + green * c) px:set(k + 2, px:get(k + 2) * rest + blue * c) px:set(k + 3, px:get(k + 3) * rest + alpha * c)
			end
		end
	end)
end

function Painter:paint(area, is_even_odd, seen, target, paint, box, by, alpha)
	--: is(area, cover.Cover); is(is_even_odd, Boolean); is(seen, Seen); is(target, Layer); is(paint, Paint); is(box, Box); is(by, Affine); is(alpha, Number)
	local all = paint.a * alpha
	if self.row:size() < 4 * (seen.x1 - seen.x0) then self.row = self.memory.Floats(4 * (seen.x1 - seen.x0)) end
	if paint.gradient then
		local gradient = paint.gradient
		local source = gradient and self:gradient_source(gradient, box, by)
		if source then self:fill(area, is_even_odd, seen, target, 0, 0, 0, all, source) end
	elseif paint.pattern then
		local pattern = paint.pattern
		local layer = pattern and self:pattern_layer(pattern, box, by, seen)
		if layer then
			self:fill(area, is_even_odd, seen, target, 0, 0, 0, all, self:layer_source(layer, { a = 1, b = 0, c = 0, d = 1, e = -layer.x0, f = -layer.y0 }, false))
			self.layers:free(layer)
		end
	else self:fill(area, is_even_odd, seen, target, paint.r, paint.g, paint.b, all, nil) end
end

function Painter:shape(shape, by, seen, target, alpha)
	--: is(shape, Shape); is(by, Affine); is(seen, Seen); is(target, Layer); is(alpha, Number)
	local part = part_of(seen, shape.ink, by, 1)
	if not part then return end
	local area = cover.new(self.memory, part.x0, part.y0, part.x1, part.y1)
	local function fill()
		local paint = shape.fill
		if not paint then return end
		area:clear()
		for _, line in ipairs(paths.flattened(shape.path, by, TOLERANCE)) do area:add(line.points) end
		self:paint(area, shape.is_even_odd, part, target, paint, shape.box, by, alpha)
	end
	local function draw_line()
		local line = shape.stroke
		if not line then return end
		area:clear()
		local across, down = size_of(by)
		local scale = max(1e-12, sqrt(abs(by.a * by.d - by.b * by.c)))
		if line.is_fixed then scale = self.scale end
		local width, paler = line.width, 1
		if width * scale < THINNEST then width, paler = THINNEST / scale, width * scale / THINNEST end
		local lines = paths.flattened(shape.path, line.is_fixed and by or SAME, line.is_fixed and TOLERANCE or TOLERANCE / max(1e-12, across, down))
		local dashes, by_ = line.dashes, line.is_fixed and scale or 1 --: is(dashes, List(Number))
		if by_ ~= 1 then
			dashes = {}
			for i, one in ipairs(line.dashes) do dashes[i] = one * by_ end
		end
		for _, polygon in ipairs(stroke.polygons(lines, { width = width * by_, cap = line.cap, join = line.join, limit = line.limit, dashes = dashes, offset = line.offset * by_, tolerance = line.is_fixed and TOLERANCE or TOLERANCE / max(1e-12, across, down) })) do
			if not line.is_fixed then
				for i = 1, #polygon - 1, 2 do
					local x, y = polygon[i] or 0, polygon[i + 1] or 0
					polygon[i], polygon[i + 1] = by.a * x + by.c * y + by.e, by.b * x + by.d * y + by.f
				end
			end
			area:add(polygon)
		end
		self:paint(area, false, part, target, line.paint, shape.box, by, alpha * paler)
	end
	if shape.is_stroke_first then
		draw_line()
		fill()
	else
		fill()
		draw_line()
	end
end

function Painter:picture(image, by, seen, target, alpha)
	--: is(image, scenes.Image); is(by, Affine); is(seen, Seen); is(target, Layer); is(alpha, Number)
	local part = part_of(seen, image.ink, by, 1)
	if not part then return end
	if self.row:size() < 4 * (part.x1 - part.x0) then self.row = self.memory.Floats(4 * (part.x1 - part.x0)) end
	local source = self:picture_source(image, by)
	if not source then return end
	local area = cover.new(self.memory, part.x0, part.y0, part.x1, part.y1)
	for _, line in ipairs(paths.flattened(paths.rectangle(0, 0, image.w, image.h, 0, 0), by, 1)) do area:add(line.points) end
	self:fill(area, false, part, target, 0, 0, 0, alpha, source)
end

-- Clipping --------------------------------------------------------------------

-- Adds how much of each pixel the shapes cover.
function Painter:cover_nodes(nodes, by, seen, into)
	--: is(nodes, List(Node)); is(by, Affine); is(seen, Seen); is(into, Layer)
	for _, node in ipairs(nodes) do
		if node.is == "shape" then
			local part = part_of(seen, node.box, by, 1)
			if part then
				local area, mask = cover.new(self.memory, part.x0, part.y0, part.x1, part.y1), part.mask
				for _, line in ipairs(paths.flattened(node.path, by, TOLERANCE)) do area:add(line.points) end
				area:rows(node.is_even_odd, function(y, covered, from, to)
					local at, first = (y - into.y0) * into.w + from - into.x0, from - area.x0
					local mask_at = mask and (y - mask.y0) * mask.w + from - mask.x0 or 0
					for i = 0, to - from - 1 do
						local c, was = covered:get(first + i), into.px:get(at + i)
						if mask then c = c * mask.px:get(mask_at + i) end
						into.px:set(at + i, was + c - was * c)
					end
				end)
			end
		elseif node.is == "group" then
			local its = affine.times(by, node.transform)
			local inner, frees = self:clipped(node, its, seen)
			if inner then self:cover_nodes(node.nodes, its, inner, into) end
			for _, one in ipairs(frees) do self.layers:free(one) end
		else end
	end
end

-- An upright rectangle on whole pixels, which needs no mask.
local function upright(nodes, by)
	--: is(nodes, List(Node)); is(by, Affine)
	local one = nodes[1]
	if #nodes ~= 1 or not one or one.is ~= "shape" then return nil end
	local path = one.path
	if #path ~= 13 or path[4] ~= paths.LINE or path[7] ~= paths.LINE or path[10] ~= paths.LINE or path[13] ~= paths.CLOSE or abs(by.b) + abs(by.c) > 1e-9 then return nil end
	local x0, y0, x1, y1 = path[2] or 0, path[3] or 0, path[8] or 0, path[9] or 0
	if not (path[5] == x1 and path[6] == y0 and path[11] == x0 and path[12] == y1) and not (path[5] == x0 and path[6] == y1 and path[11] == x1 and path[12] == y0) then return nil end
	local left, top, right, bottom = affine.around(by, min(x0, x1), min(y0, y1), max(x0, x1), max(y0, y1))
	local function is_whole(v)
		--: is(v, Number)
		return abs(v - floor(v + 0.5)) < 0.02
	end
	--: is_function(is_whole, { Number }, { Boolean })
	if not (is_whole(left) and is_whole(top) and is_whole(right) and is_whole(bottom)) then return nil end
	return { x0 = floor(left + 0.5), y0 = floor(top + 0.5), x1 = floor(right + 0.5), y1 = floor(bottom + 0.5), mask = nil }
end
--: is_function(upright, { List(Node), Affine }, { Optional(Seen) })

-- What is seen through a clip as well; nil: nothing. frees: gets the layers that are no longer needed afterwards.
function Painter:clip(clip, box, by, seen, frees)
	--: is(clip, Clip); is(box, Optional(Box)); is(by, Affine); is(seen, Seen); is(frees, List(Layer))
	local its = by
	if clip.is_box then
		if not box then return nil end
		its = affine.times(its, in_box(box))
	end
	its = affine.times(its, clip.transform)
	local ink = nil --: is(ink, Optional(Box))
	for _, node in ipairs(clip.nodes) do
		local own = nil --: is(own, Optional(Box))
		if node.is == "group" then own = scenes.mapped(node.transform, node.box) else own = node.box end
		local last = ink
		if own and last then ink = { x0 = min(last.x0, own.x0), y0 = min(last.y0, own.y0), x1 = max(last.x1, own.x1), y1 = max(last.y1, own.y1) } elseif own then ink = own end
	end
	local out = part_of(seen, ink, its, 0)
	if not out then return nil end
	local simple = upright(clip.nodes, its)
	if simple then
		out.x0, out.y0, out.x1, out.y1 = max(out.x0, simple.x0), max(out.y0, simple.y0), min(out.x1, simple.x1), min(out.y1, simple.y1)
		if out.x0 >= out.x1 or out.y0 >= out.y1 then return nil end
	else
		local mask, before = self.layers:mask(out.x0, out.y0, out.x1, out.y1), seen.mask
		frees[#frees + 1] = mask
		self:cover_nodes(clip.nodes, its, { x0 = out.x0, y0 = out.y0, x1 = out.x1, y1 = out.y1, mask = nil }, mask)
		if before then
			for y = out.y0, out.y1 - 1 do
				local at, from = (y - out.y0) * mask.w, (y - before.y0) * before.w + out.x0 - before.x0
				for x = 0, mask.w - 1 do mask.px:set(at + x, mask.px:get(at + x) * before.px:get(from + x)) end
			end
		end
		out.mask = mask
	end
	local more = clip.clip
	if more then return self:clip(more, box, by, out, frees) end
	return out
end
--: is_function(Painter.clip, { Painter, Clip, Optional(Box), Affine, Seen, List(Layer) }, { Optional(Seen) })

-- What is seen of a group: its clip path, and the frame of a viewport. by: of what is in it.
function Painter:clipped(group, by, seen)
	--: is(group, Group); is(by, Affine); is(seen, Seen)
	local frees, out = {}, seen --: is(frees, List(Layer)); is(out, Optional(Seen))
	local frame, ink, clip = group.frame, group.ink, group.clip
	if frame and ink and (ink.x0 < frame.x0 or ink.y0 < frame.y0 or ink.x1 > frame.x1 or ink.y1 > frame.y1) then
		local shape = { is = "shape", path = paths.rectangle(frame.x0, frame.y0, frame.x1 - frame.x0, frame.y1 - frame.y0, 0, 0), box = frame, ink = frame, fill = nil, is_even_odd = false, stroke = nil, is_stroke_first = false } --: is(shape, Shape)
		out = self:clip({ is_box = false, transform = { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 }, nodes = { shape }, clip = nil }, nil, by, seen, frees)
	end
	local now = out
	if clip and now then out = self:clip(clip, group.box, by, now, frees) end
	return out, frees
end
--: is_function(Painter.clipped, { Painter, Group, Affine, Seen }, { Optional(Seen), List(Layer) })

-- Patterns, masks, groups -------------------------------------------------------

-- The pattern in all pixels of `seen`.
function Painter:pattern_layer(pattern, box, by, seen)
	--: is(pattern, Pattern); is(box, Box); is(by, Affine); is(seen, Seen)
	if self.depth >= DEEPEST then return nil end
	local x, y, w, h = pattern.x, pattern.y, pattern.w, pattern.h
	local box_w, box_h = box.x1 - box.x0, box.y1 - box.y0
	if pattern.is_box then
		if not (box_w > 0 and box_h > 0) then return nil end
		x, y, w, h = box.x0 + x * box_w, box.y0 + y * box_h, w * box_w, h * box_h
	end
	local its = affine.times(affine.times(by, pattern.transform), { a = 1, b = 0, c = 0, d = 1, e = x, f = y })
	local back = paths.inverse(its)
	if not back or not (w > 0 and h > 0) then return nil end
	local content, view = { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 }, pattern.view --: is(content, Affine)
	if view then content = scenes.fitted(view, w, h)
	elseif pattern.is_content_box then content = { a = box_w, b = 0, c = 0, d = box_h, e = 0, f = 0 }
	else content = { a = 1, b = 0, c = 0, d = 1, e = -x, f = -y } end
	self.depth = self.depth + 1
	local x0, y0, x1, y1 = affine.around(back, seen.x0, seen.y0, seen.x1, seen.y1)
	local first_x, first_y, last_x, last_y = floor(x0 / w), floor(y0 / h), ceil(x1 / w) - 1, ceil(y1 / h) - 1
	local out = self.layers:layer(seen.x0, seen.y0, seen.x1, seen.y1)
	local frame = { x0 = 0, y0 = 0, x1 = w, y1 = h } --: is(frame, Box)
	local group = { is = "group", transform = content, nodes = pattern.nodes, opacity = 1, blend = "normal", is_isolated = false, clip = nil, mask = nil, filters = {}, frame = nil, box = nil, ink = nil } --: is(group, Group)
	for _, node in ipairs(pattern.nodes) do
		local ink = nil --: is(ink, Optional(Box))
		if node.is == "group" then ink = scenes.mapped(node.transform, node.ink) else ink = node.ink end
		local was = group.ink
		if ink and was then group.ink = { x0 = min(was.x0, ink.x0), y0 = min(was.y0, ink.y0), x1 = max(was.x1, ink.x1), y1 = max(was.y1, ink.y1) } elseif ink then group.ink = ink end
	end
	local outer = { is = "group", transform = its, nodes = { group }, opacity = 1, blend = "normal", is_isolated = false, clip = nil, mask = nil, filters = {}, frame = pattern.is_clipped and frame or nil, box = nil, ink = scenes.mapped(content, group.ink) } --: is(outer, Group)
	local whole = { x0 = seen.x0, y0 = seen.y0, x1 = seen.x1, y1 = seen.y1, mask = nil } --: is(whole, Seen)
	local across, down = size_of(its)
	if (last_x - first_x + 1) * (last_y - first_y + 1) <= 9 then
		for row = first_y, last_y do
			for column = first_x, last_x do
				outer.transform = affine.times(its, { a = 1, b = 0, c = 0, d = 1, e = column * w, f = row * h })
				self:group(outer, SAME, whole, out, 1)
			end
		end
	else
		-- One tile, a whole number of pixels large.
		local wide, high = max(1, ceil(w * across)), max(1, ceil(h * down))
		local less = min(1, sqrt(MOST_TILE / (wide * high)))
		wide, high = max(1, floor(wide * less)), max(1, floor(high * less))
		local tile = self.layers:layer(0, 0, wide, high)
		local scale = { a = wide / w, b = 0, c = 0, d = high / h, e = 0, f = 0 } --: is(scale, Affine)
		outer.transform = scale
		local all = { x0 = 0, y0 = 0, x1 = wide, y1 = high, mask = nil } --: is(all, Seen)
		self:group(outer, SAME, all, tile, 1)
		if self.row:size() < 4 * (seen.x1 - seen.x0) then self.row = self.memory.Floats(4 * (seen.x1 - seen.x0)) end
		local source, row = self:layer_source(tile, affine.times(scale, back), true), self.row
		for line = seen.y0, seen.y1 - 1 do
			source(line, seen.x0, seen.x1)
			out.px:copy((line - seen.y0) * out.w * 4, row, 0, out.w * 4)
		end
		self.layers:free(tile)
	end
	self.depth = self.depth - 1
	return out
end
--: is_function(Painter.pattern_layer, { Painter, Pattern, Box, Affine, Seen }, { Optional(Layer) })

-- Leaves of a layer what the mask lets through.
function Painter:mask(mask, box, by, layer)
	--: is(mask, scenes.Mask); is(box, Optional(Box)); is(by, Affine); is(layer, Layer)
	local x, y, w, h, frees = mask.x, mask.y, mask.w, mask.h, {} --: is(frees, List(Layer))
	if (mask.is_box or mask.is_content_box) and not box or self.depth >= DEEPEST then return end
	if mask.is_box and box then x, y, w, h = box.x0 + x * (box.x1 - box.x0), box.y0 + y * (box.y1 - box.y0), w * (box.x1 - box.x0), h * (box.y1 - box.y0) end
	self.depth = self.depth + 1
	local through = self.layers:layer(layer.x0, layer.y0, layer.x1, layer.y1)
	local whole = { x0 = layer.x0, y0 = layer.y0, x1 = layer.x1, y1 = layer.y1, mask = nil } --: is(whole, Seen)
	local seen = part_of(whole, { x0 = x, y0 = y, x1 = x + w, y1 = y + h }, by, 0)
	local clip = mask.clip
	if seen and clip then seen = self:clip(clip, box, by, seen, frees) end
	if seen then self:nodes(mask.nodes, mask.is_content_box and box and affine.times(by, in_box(box)) or by, seen, through) end
	local more = mask.mask
	if more then self:mask(more, box, by, through) end
	local from, to = through.px, layer.px
	for i = 0, 4 * (layer.w * layer.h - 1), 4 do
		local m = mask.is_alpha and from:get(i + 3) or 0.2126 * from:get(i) + 0.7152 * from:get(i + 1) + 0.0722 * from:get(i + 2)
		if m < 1 then for k = i, i + 3 do to:set(k, to:get(k) * m) end end
	end
	for _, one in ipairs(frees) do self.layers:free(one) end
	self.layers:free(through)
	self.depth = self.depth - 1
end

-- Puts a layer on another one.
function Painter:put(layer, target, seen, alpha, blend)
	--: is(layer, Layer); is(target, Layer); is(seen, Seen); is(alpha, Number); is(blend, String)
	local from, to, mask = layer.px, target.px, seen.mask
	for y = layer.y0, layer.y1 - 1 do
		local at, into = 4 * (y - layer.y0) * layer.w, 4 * ((y - target.y0) * target.w + layer.x0 - target.x0)
		if mask or alpha < 1 then
			local mask_at = mask and (y - mask.y0) * mask.w + layer.x0 - mask.x0 or 0
			for i = 0, layer.w - 1 do
				local m = mask and mask.px:get(mask_at + i) * alpha or alpha
				if m < 1 then for k = at + 4 * i, at + 4 * i + 3 do from:set(k, from:get(k) * m) end end
			end
		end
		if blend ~= "normal" then filters.blend(from:part(at, 4 * layer.w), to:part(into, 4 * layer.w), 0, layer.w, blend) else
			for i = 0, 4 * (layer.w - 1), 4 do
				local a = from:get(at + i + 3)
				if a > 0 then for k = i, i + 3 do to:set(into + k, to:get(into + k) * (1 - a) + from:get(at + k)) end end
			end
		end
	end
end

-- The group through its filters, as pixels of `seen`.
function Painter:filtered(group, by, seen)
	--: is(group, Group); is(by, Affine); is(seen, Seen)
	local across, down = size_of(by)
	local reach = 0
	for _, filter in ipairs(group.filters) do reach = reach + filters.reach(filter.steps, across, down) end
	reach = min(reach, 1e9)
	local everywhere = { x0 = seen.x0 - ceil(reach), y0 = seen.y0 - ceil(reach), x1 = seen.x1 + ceil(reach), y1 = seen.y1 + ceil(reach), mask = nil } --: is(everywhere, Seen)
	local box, wanted = group.box, group.ink --: is(wanted, Optional(Box))
	-- What it's made of can be larger than what comes out.
	for _, node in ipairs(group.nodes) do
		local ink = nil --: is(ink, Optional(Box))
		if node.is == "group" then ink = scenes.mapped(node.transform, node.ink) else ink = node.ink end
		local was = wanted
		if ink and was then wanted = { x0 = min(was.x0, ink.x0), y0 = min(was.y0, ink.y0), x1 = max(was.x1, ink.x1), y1 = max(was.y1, ink.y1) } end
	end
	local part = part_of(everywhere, wanted, by, 2)
	if not part then return nil end
	-- Too many pixels are fewer and larger ones.
	local less = min(1, sqrt(MOST_FILTERED / ((part.x1 - part.x0) * (part.y1 - part.y0))))
	local x0, y0, wide, high = part.x0, part.y0, max(1, ceil((part.x1 - part.x0) * less)), max(1, ceil((part.y1 - part.y0) * less))
	local its = affine.times({ a = less, b = 0, c = 0, d = less, e = -x0 * less, f = -y0 * less }, by)
	local layer = self.layers:layer(0, 0, wide, high)
	self:nodes(group.nodes, its, { x0 = 0, y0 = 0, x1 = wide, y1 = high, mask = nil }, layer)
	for _, filter in ipairs(group.filters) do
		local x, y, w, h = filter.x, filter.y, filter.w, filter.h
		if filter.is_box and box then x, y, w, h = box.x0 + x * (box.x1 - box.x0), box.y0 + y * (box.y1 - box.y0), w * (box.x1 - box.x0), h * (box.y1 - box.y0) end
		local base = box or { x0 = x, y0 = y, x1 = x + w, y1 = y + h } --: is(base, Box)
		local base_x0, base_y0, base_x1, base_y1 = affine.around(its, base.x0, base.y0, base.x1, base.y1)
		local sx, sy = across * less, down * less
		if filter.is_content_box then sx, sy = base_x1 - base_x0, base_y1 - base_y0 end
		local origin_x, origin_y = its.e, its.f
		if filter.is_content_box then origin_x, origin_y = base_x0, base_y0 end
		local made = filters.apply(self.layers, layer, filter.steps, { sx = sx, sy = sy, is_box = filter.is_content_box, base_x = origin_x, base_y = origin_y, base_w = base_x1 - base_x0, base_h = base_y1 - base_y0 })
		self.layers:free(layer)
		layer = made
		-- Nothing is outside of its region. CSS's functions have none.
		if w >= 0 then
			local left, top, right, bottom = affine.around(its, x, y, x + w, y + h)
			local from_x, from_y, to_x, to_y = floor(left + 0.5), floor(top + 0.5), floor(right + 0.5), floor(bottom + 0.5)
			for line = 0, high - 1 do
				if line < from_y or line >= to_y then layer.px:fill(4 * line * wide, 4 * wide, 0) else
					if from_x > 0 then layer.px:fill(4 * line * wide, 4 * min(wide, from_x), 0) end
					if to_x < wide then layer.px:fill(4 * (line * wide + max(0, to_x)), 4 * (wide - max(0, to_x)), 0) end
				end
			end
		end
	end
	local out = self.layers:layer(seen.x0, seen.y0, seen.x1, seen.y1)
	local from_x, to_x = max(seen.x0, part.x0), min(seen.x1, part.x1)
	if to_x > from_x then
		if self.row:size() < 4 * (to_x - from_x) then self.row = self.memory.Floats(4 * (to_x - from_x)) end
		local source, row = self:layer_source(layer, { a = less, b = 0, c = 0, d = less, e = -x0 * less, f = -y0 * less }, false), self.row
		for y = max(seen.y0, part.y0), min(seen.y1, part.y1) - 1 do
			local at = 4 * ((y - out.y0) * out.w + from_x - out.x0)
			if less == 1 then out.px:copy(at, layer.px, 4 * ((y - y0) * wide + from_x - x0), 4 * (to_x - from_x)) else
				source(y, from_x, to_x)
				out.px:copy(at, row, 0, 4 * (to_x - from_x))
			end
		end
	end
	self.layers:free(layer)
	return out
end
--: is_function(Painter.filtered, { Painter, Group, Affine, Seen }, { Optional(Layer) })

function Painter:group(group, around, given, target, alpha)
	--: is(group, Group); is(around, Affine); is(given, Seen); is(target, Layer); is(alpha, Number)
	local by = affine.times(around, group.transform)
	local part = part_of(given, group.ink, by, 1)
	if not part then return end
	local seen, frees = self:clipped(group, by, part)
	if seen then
		local first, all = group.nodes[1], group.opacity * alpha
		local mask = group.mask
		-- One shape that covers nothing of itself is just as pale by itself.
		local is_single = #group.nodes == 1 and first ~= nil and (first.is == "image" or first.is == "shape" and not (first.fill and first.stroke))
		if group.blend == "normal" and not mask and #group.filters == 0 and not group.is_isolated and (all == 1 or is_single) then
			for _, node in ipairs(group.nodes) do
				if node.is == "group" then self:group(node, by, seen, target, all) elseif node.is == "shape" then self:shape(node, by, seen, target, all) else self:picture(node, by, seen, target, all) end
			end
		else
			local layer = nil --: is(layer, Optional(Layer))
			if #group.filters > 0 then layer = self:filtered(group, by, seen) else
				local new = self.layers:layer(seen.x0, seen.y0, seen.x1, seen.y1)
				self:nodes(group.nodes, by, { x0 = seen.x0, y0 = seen.y0, x1 = seen.x1, y1 = seen.y1, mask = nil }, new)
				layer = new
			end
			local done = layer
			if done then
				if mask then self:mask(mask, group.box, by, done) end
				self:put(done, target, seen, all, group.blend)
				self.layers:free(done)
			end
		end
	end
	for _, one in ipairs(frees) do self.layers:free(one) end
end

function Painter:nodes(nodes, by, seen, target)
	--: is(nodes, List(Node)); is(by, Affine); is(seen, Seen); is(target, Layer)
	for _, node in ipairs(nodes) do
		if node.is == "group" then self:group(node, by, seen, target, 1) elseif node.is == "shape" then self:shape(node, by, seen, target, 1) else self:picture(node, by, seen, target, 1) end
	end
end

function Painter:draw(x, y, scale_x, scale_y, w, h, into)
	--: is(x, Number); is(y, Number); is(scale_x, Number); is(scale_y, Number); is(w, Number); is(h, Number); is(into, memories.Bytes)
	self.scale, self.depth, self.layers = sqrt(scale_x * scale_y), 0, layering.new(self.memory, MOST_BYTES)
	local layer = self.layers:layer(0, 0, w, h)
	self:group(self.scene.group, { a = scale_x, b = 0, c = 0, d = scale_y, e = -x * scale_x, f = -y * scale_y }, { x0 = 0, y0 = 0, x1 = w, y1 = h, mask = nil }, layer, 1)
	local px = layer.px
	for i = 0, 4 * (w * h - 1), 4 do
		local a = px:get(i + 3)
		if a > 0 then
			local by = 255 / a
			into:set(i, floor(max(0, min(255, px:get(i + 2) * by)) + 0.5)) into:set(i + 1, floor(max(0, min(255, px:get(i + 1) * by)) + 0.5))
			into:set(i + 2, floor(max(0, min(255, px:get(i) * by)) + 0.5)) into:set(i + 3, floor(min(1, a) * 255 + 0.5))
		else
			into:set(i, 0) into:set(i + 1, 0) into:set(i + 2, 0) into:set(i + 3, 0)
		end
	end
end

M.Painter = Painter

return M
