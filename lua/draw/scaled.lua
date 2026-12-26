-- Pictures that are drawn at a different size or angle than their own, resampled
-- as the list requests (draw.scaling), including pictures in steps and tiles
-- (picture.stepped). For draw.paint.
--
--   scaled.new(memory) -> Scaler
--   scaler:plan(paint, by, where) -> which source pixels make up the pixels of the
--     screen, for callers that do the calculation themselves; nil if nothing is
--     visible. by: from device pixels to the paint's coordinates
--   scaler:rows(paint, by, where) -> rows, as draw.paint's Source
--
--   Where: x0 to y1: the clip, in device pixels; left to bottom: the visible part
--     of the target. is_going_on: it's moving; is_bending: its size or
--     angle is changing. later: receives slow work as Laters. Until make was called and
--     x0 to y1 are redrawn, a faster approximation is shown; nil: everything is done immediately
--
-- Results that the processor calculates at rest are cached, in squares (Cell) of CELL pixels.
local bit = require("bit")
local affines = require("draw.affine")
local changes = require("things.changes")
local harfbuzz = require("text.harfbuzz")
local memories = require("bind.memory")
local scalings = require("draw.scaling")
local steps = require("picture.steps")

local abs, ceil, floor, huge, max, min, sqrt = math.abs, math.ceil, math.floor, math.huge, math.max, math.min, math.sqrt
local band, bor, lshift, rshift = bit.band, bit.bor, bit.lshift, bit.rshift
local PHASES = scalings.PHASES

--: local Affine = harfbuzz.Affine
--: local Pixels = memories.UInt32s
--: local Scaling = scalings.Scaling
--: local Taps = scalings.Taps
--: Image = { px = Pixels, w = Number, h = Number }
--: Part = { tile = steps.Tile, image = Image, at = steps.Place, box = steps.Box }
-- A picture in steps, as implemented by picture.stepped's Viewer and Stepped.
--: Steps = { width = Number, height = Number, last = Number, changes = changes.Changes, look = Function({ steps.Box, Number, Number, Boolean }, { List(Part), Boolean }), tile = Function({ steps.Tile }, { Optional(Image) }) }
-- x to h: the box of the whole picture. seen: the part of it that can be visible at any position, in its own pixels. number: the index if there are several pictures
--: Stepped = { kind = "steps", of = Steps, number = Number, x = Number, y = Number, w = Number, h = Number, seen = Optional(steps.Box), scaling = Optional(Scaling) }
--: Whole = { kind = "picture", image = Image, x = Number, y = Number, w = Number, h = Number, scaling = Optional(Scaling) }
-- What cells are cached for: an image or a picture in steps.
--: Key = {}
--: extends(Image, Key); extends(Steps, Key)
--: Later = { x0 = Number, y0 = Number, x1 = Number, y1 = Number, make = Function({}, {}) }
--: Where = { x0 = Number, y0 = Number, x1 = Number, y1 = Number, left = Number, top = Number, right = Number, bottom = Number, is_going_on = Boolean, is_bending = Boolean, later = Optional(List(Later)) }
-- x0 to y1: the half-open box in the original that this piece shows; x, y: where its image starts in the original; size: original
-- pixels per pixel of the image. a to d: the box in device pixels, with a small margin
--: Piece = { image = Image, x0 = Number, y0 = Number, x1 = Number, y1 = Number, x = Number, y = Number, size = Number, across = Taps, down = Taps, a = Number, b = Number, c = Number, d = Number }
-- by: from device pixels to the original's. stands_in: it's a temporary approximation of what the list requests
--: Plan = { kind = "scaled", by = Affine, pieces = List(Piece), scaling = Scaling, stands_in = Boolean }

local M = {}

local Scaler = {}
Scaler.__index = Scaler

-- A tile's pixels with a margin. has: a bit mask of the neighbors that were available
--: Edged = { image = Image, edge = Number, has = Number }
-- images: the numbers of the images it was calculated from
--: Cell = { px = Pixels, images = List(Number), used = Number }
-- The cached cells of one picture. They're shared by maps that only differ by a translation in whole pixels.
--: Grid = { by = Affine, scaling = Scaling, cells = Map(Number, Cell) }

local CELL = 128
-- The maximum number of cached cells: 64 MB.
local CELLS = 1024
-- The key of a cell is its row times this, plus its column.
local ROW = 2 ^ 20

function M.new(memory)
	--: is(memory, memories.Memory)
	local halves, edged, grids, numbers = weak_map(), weak_map(), weak_map(), weak_map()
	--: is(numbers, Map(Image, Number))
	--: is(halves, Map(Image, Image))
	--: is(edged, Map(Image, Edged))
	--: is(grids, Map(Key, List(Grid)))
	return setmetatable({ memory = memory, halves = halves, edged = edged, grids = grids, numbers = numbers, last = 0, count = 0, clock = 0 }, Scaler)
end

-- Cells refer to images by number, because a reference would keep the image from being collected.
function Scaler:number(image)
	--: is(image, Image)
	local known = self.numbers[image]
	if known then return known end
	self.last = self.last + 1
	self.numbers[image] = self.last
	return self.last
end
--: is_function(Scaler.number, { Scaler, Image }, { Number })

-- The images -----------------------------------------------------------------------------------------------------------

-- The image at half its size. Each pixel is the mean of up to four.
function Scaler:half(image)
	--: is(image, Image)
	local known = self.halves[image]
	if known then return known end
	local w, h, from = ceil(image.w / 2), ceil(image.h / 2), image.px
	local px, wide = self.memory.UInt32s(w * h), image.w
	for y = 0, h - 1 do
		local upper, lower = 2 * y * wide, min(2 * y + 1, image.h - 1) * wide
		for x = 0, w - 1 do
			local i, j = 2 * x, min(2 * x + 1, wide - 1)
			local p, q, r, s = from:get(upper + i), from:get(upper + j), from:get(lower + i), from:get(lower + j)
			local rb = band(p, 0xff00ff) + band(q, 0xff00ff) + band(r, 0xff00ff) + band(s, 0xff00ff) + 0x20002
			local ag = band(rshift(p, 8), 0xff00ff) + band(rshift(q, 8), 0xff00ff) + band(rshift(r, 8), 0xff00ff) + band(rshift(s, 8), 0xff00ff) + 0x20002
			px:set(y * w + x, bor(band(rshift(rb, 2), 0xff00ff), lshift(band(rshift(ag, 2), 0xff00ff), 8)))
		end
	end
	local new = { px = px, w = w, h = h }
	--: is(new, Image)
	self.halves[image] = new
	return new
end
--: is_function(Scaler.half, { Scaler, Image }, { Image })

-- The tile with a margin of `edge` pixels, copied from its neighbors, or repeating its own outermost pixels where there are none.
function Scaler:with_edges(of, part, edge)
	--: is(of, Steps)
	--: is(part, Part)
	--: is(edge, Number)
	local image, tile = part.image, part.tile
	local around, has = {}, 0
	--: is(around, Map(Number, Image))
	for index = 0, 8 do
		local column, row = tile.column + index % 3 - 1, tile.row + floor(index / 3) - 1
		if index ~= 4 and column >= 0 and row >= 0 then
			local one = of.tile({ step = tile.step, column = column, row = row, number = tile.number })
			if one then around[index], has = one, bor(has, lshift(1, index)) end
		end
	end
	local known = self.edged[image]
	if known and known.edge >= edge and band(has, bit.bnot(known.has)) == 0 then return known.image, known.edge end
	local w, h = image.w, image.h
	local wide, high = w + 2 * edge, h + 2 * edge
	local px = self.memory.UInt32s(wide * high)
	-- Converts a coordinate outside of the tile to one in the neighbor; nil if the neighbor doesn't have it.
	local function there(at, size, length)
		--: is(at, Number); is(size, Number); is(length, Number)
		if at < 0 then return steps.TILE + at end
		return at - size < length and at - size or nil
	end
	--: is_function(there, { Number, Number, Number }, { Optional(Number) })
	local function pixel(x, y)
		--: is(x, Number); is(y, Number)
		local column, row = x < 0 and 0 or x >= w and 2 or 1, y < 0 and 0 or y >= h and 2 or 1
		local one = around[row * 3 + column]
		if one then
			local i, j = column == 1 and x or there(x, w, one.w), row == 1 and y or there(y, h, one.h)
			if i and j and i < one.w and j < one.h then return one.px:get(j * one.w + i) end
		end
		return image.px:get(max(0, min(h - 1, y)) * w + max(0, min(w - 1, x)))
	end
	--: is_function(pixel, { Number, Number }, { Number })
	for y = -edge, h + edge - 1 do
		local at = (y + edge) * wide + edge
		if y >= 0 and y < h then
			px:copy(at, image.px, y * w, w)
			for x = 1, edge do
				px:set(at - x, pixel(-x, y))
				px:set(at + w - 1 + x, pixel(w - 1 + x, y))
			end
		else
			for x = -edge, w + edge - 1 do px:set(at + x, pixel(x, y)) end
		end
	end
	local new = { image = { px = px, w = wide, h = high }, edge = edge, has = has }
	--: is(new, Edged)
	self.edged[image] = new
	return new.image, edge
end
--: is_function(Scaler.with_edges, { Scaler, Steps, Part, Number }, { Image, Number })

-- What is needed --------------------------------------------------------------------------------------------------------

function Scaler:plan(paint, by, where)
	--: is(paint, OneOf(Stepped, Whole))
	--: is(by, Affine)
	--: is(where, Where)
	local of, image, seen = nil, nil, nil
	--: is(of, Optional(Steps)); is(image, Optional(Image)); is(seen, Optional(steps.Box))
	if paint.kind == "steps" then of, seen = paint.of, paint.seen else image = paint.image end
	local width, height = of and of.width or image and image.w or 0, of and of.height or image and image.h or 0
	if width <= 0 or height <= 0 or paint.w <= 0 or paint.h <= 0 then return nil end
	local across, down = width / paint.w, height / paint.h
	local map = { a = by.a * across, b = by.b * down, c = by.c * across, d = by.d * down, e = (by.e - paint.x) * across, f = (by.f - paint.y) * down }
	--: is(map, Affine)
	local forth = affines.inverse(map)
	if not forth then return nil end
	local scaling, stands_in = paint.scaling or scalings.linear, false
	local other = scaling.moving
	-- The card recalculates every frame, while the processor has cached results for pictures at rest.
	if other and where.is_bending then scaling, stands_in = other, true end
	-- The width and height of a screen pixel, in pixels of the picture.
	local wide, high = sqrt(map.a * map.a + map.c * map.c), sqrt(map.b * map.b + map.d * map.d)
	local least, finer = min(wide, high), 2 ^ scaling.finer
	local pieces = {}
	--: is(pieces, List(Piece))
	local upright = map.b == 0 and map.c == 0
	local function add(one, x0, y0, x1, y1, x, y, size)
		--: is(one, Image)
		--: is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number); is(x, Number); is(y, Number); is(size, Number)
		local a, b, c, d = affines.around(forth, x0, y0, x1, y1)
		a, b, c, d = floor(a) - 1, floor(b) - 1, ceil(c) + 1, ceil(d) + 1
		-- Extends the picture beyond its own edges, for pixels that are only partly covered.
		local is_first, is_top, is_last, is_bottom = x0 <= 0, y0 <= 0, x1 >= width, y1 >= height
		if is_first then x0 = -huge end
		if is_top then y0 = -huge end
		if is_last then x1 = huge end
		if is_bottom then y1 = huge end
		if not upright then
			if is_first or is_top or is_last or is_bottom then a, b, c, d = where.left, where.top, where.right, where.bottom end
		else
			if map.a < 0 then is_first, is_last = is_last, is_first end
			if map.d < 0 then is_top, is_bottom = is_bottom, is_top end
			if is_first then a = where.left end
			if is_top then b = where.top end
			if is_last then c = where.right end
			if is_bottom then d = where.bottom end
		end
		if a >= where.right or b >= where.bottom or c <= where.left or d <= where.top then return end
		pieces[#pieces + 1] = { image = one, x0 = x0, y0 = y0, x1 = x1, y1 = y1, x = x, y = y, size = size, across = scalings.taps(self.memory, scaling, wide / size),
			down = scalings.taps(self.memory, scaling, high / size), a = a, b = b, c = c, d = d }
	end
	-- Halves the image until it has no more pixels than needed.
	local function halved(one, size)
		--: is(one, Image)
		--: is(size, Number)
		while least / size >= 2 * finer * 0.995 and max(one.w, one.h) > 1 do one, size = self:half(one), size * 2 end
		return one, size
	end
	--: is_function(halved, { Image, Number }, { Image, Number })
	if image then
		local one, size = halved(image, 1)
		add(one, 0, 0, width, height, 0, 0, size)
	elseif of then
		local x0, y0, x1, y1 = affines.around(map, where.left, where.top, where.right, where.bottom)
		if seen then x0, y0, x1, y1 = max(x0, seen.x), max(y0, seen.y), min(x1, seen.x + seen.w), min(y1, seen.y + seen.h) end
		x0, y0, x1, y1 = max(0, x0), max(0, y0), min(width, x1), min(height, y1)
		if x0 >= x1 or y0 >= y1 then return nil end
		local parts = of.look({ x = x0, y = y0, w = x1 - x0, h = y1 - y0 }, finer / least, paint.kind == "steps" and paint.number or 0, where.is_bending)
		for _, part in ipairs(parts) do
			local at, box, size = part.at, part.box, 2 ^ part.tile.step
			local one, edge = part.image, 0
			if part.tile.step == of.last then one, size = halved(one, size)
			else one, edge = self:with_edges(of, part, scaling.finer > 0 and scalings.HALF or 4) end
			add(one, box.x, box.y, box.x + box.w, box.y + box.h, at.x - edge * size, at.y - edge * size, size)
		end
	end
	if #pieces == 0 then return nil end
	return { kind = "scaled", by = map, pieces = pieces, scaling = scaling, stands_in = stands_in }
end
--: is_function(Scaler.plan, { Scaler, OneOf(Stepped, Whole), Affine, Where }, { Optional(Plan) })

-- With the processor ----------------------------------------------------------------------------------------------------

local function byte(v) return v <= 0 and 0 or v >= 255 and 255 or floor(v + 0.5) end

-- Premultiplied, so no component may exceed the alpha.
local function pack(r, g, b, a)
	a = byte(a)
	return bor(lshift(a, 24), lshift(min(a, byte(r)), 16), lshift(min(a, byte(g)), 8), min(a, byte(b)))
end

-- A piece of a plan that is parallel to the screen's axes, for the columns from `left` on. rows: rows of its image that are already
-- resampled horizontally, one per slot; has: the row that is in each slot
--: Upright = { piece = Piece, from = Number, to = Number, index = memories.Int32s, phase = memories.Int32s, rows = memories.Floats, has = Map(Number, Number) }

-- The last pixel of an image whose center is at or before p, and the distance from its center, in PHASES.
local function find(p, start, size)
	local u = (p - start) / size - 0.5
	local i = floor(u)
	local phase = floor((u - i) * PHASES + 0.5)
	if phase == PHASES then return i + 1, 0 end
	return i, phase
end

local function new_upright(memory, by, piece, x0, x1)
	--: is(memory, memories.Memory)
	--: is(by, Affine)
	--: is(piece, Piece)
	--: is(x0, Number); is(x1, Number)
	local w, from, to = x1 - x0, huge, -huge
	local index, phase = memory.Int32s(w), memory.Int32s(w)
	for x = max(x0, piece.a), min(x1, piece.c) - 1 do
		local p = by.a * (x + 0.5) + by.e
		if p >= piece.x0 and p < piece.x1 then
			from, to = min(from, x), x + 1
			local i, f = find(p, piece.x, piece.size)
			index:set(x - x0, i + piece.across.first) phase:set(x - x0, f * piece.across.count)
		end
	end
	if from >= to then return nil end
	return { piece = piece, from = from, to = to, index = index, phase = phase, rows = memory.Floats(4 * w * piece.down.count), has = {} }
end
--: is_function(new_upright, { memories.Memory, Affine, Piece, Number, Number }, { Optional(Upright) })

-- Resamples row `row` of the image horizontally; returns its position in rows.
local function across(one, row, left, w)
	--: is(one, Upright)
	--: is(row, Number); is(left, Number); is(w, Number)
	local piece, rows = one.piece, one.rows
	local image, taps = piece.image, piece.across
	row = max(0, min(image.h - 1, row))
	local slot = row % piece.down.count
	local start = 4 * w * slot
	if one.has[slot] == row then return start end
	one.has[slot] = row
	local px, weights, count, last, index, phase, base = image.px, taps.weights, taps.count, image.w - 1, one.index, one.phase, row * image.w
	for x = one.from - left, one.to - left - 1 do
		local i, f, r, g, b, a = index:get(x), phase:get(x), 0, 0, 0, 0
		for k = 0, count - 1 do
			local c, weight = px:get(base + max(0, min(last, i + k))), weights:get(f + k)
			a, r = a + rshift(c, 24) * weight, r + band(rshift(c, 16), 255) * weight
			g, b = g + band(rshift(c, 8), 255) * weight, b + band(c, 255) * weight
		end
		local o = start + 4 * x
		rows:set(o, r) rows:set(o + 1, g) rows:set(o + 2, b) rows:set(o + 3, a)
	end
	return start
end
--: is_function(across, { Upright, Number, Number, Number }, { Number })

-- Calculates the pixels of a plan in the columns x0 to x1, row by row.
local Lines = {}
Lines.__index = Lines

local function new_lines(memory, by, pieces, x0, x1)
	--: is(memory, memories.Memory)
	--: is(by, Affine)
	--: is(pieces, List(Piece))
	--: is(x0, Number); is(x1, Number)
	local is_upright, upright = by.b == 0 and by.c == 0, {}
	--: is(upright, List(Upright))
	if is_upright then
		for _, piece in ipairs(pieces) do
			local one = new_upright(memory, by, piece, x0, x1)
			if one then upright[#upright + 1] = one end
		end
	end
	return setmetatable({ by = by, pieces = pieces, x0 = x0, x1 = x1, is_upright = is_upright, upright = upright, sums = memory.Floats(4 * (x1 - x0)) }, Lines)
end

-- Writes [from, to) of row y; column x goes to out[at + x].
function Lines:write(y, out, at, from, to)
	--: is(out, Pixels)
	--: is(y, Number); is(at, Number); is(from, Number); is(to, Number)
	out:fill(at + from, to - from, 0)
	if self.is_upright then return self:write_upright(y, out, at, from, to) end
	local by = self.by
	for _, piece in ipairs(self.pieces) do
		if y >= piece.b and y < piece.d then
			local image, taps, other = piece.image, piece.across, piece.down
			local px, w, last, bottom, first, top = image.px, image.w, image.w - 1, image.h - 1, taps.first, other.first
			local n, m, weights, others = taps.count, other.count, taps.weights, other.weights
			for x = max(from, piece.a), min(to, piece.c) - 1 do
				local p, q = by.a * (x + 0.5) + by.c * (y + 0.5) + by.e, by.b * (x + 0.5) + by.d * (y + 0.5) + by.f
				if p >= piece.x0 and p < piece.x1 and q >= piece.y0 and q < piece.y1 then
					local i, f = find(p, piece.x, piece.size)
					local j, e = find(q, piece.y, piece.size)
					local r, g, b, a = 0, 0, 0, 0
					for l = 0, m - 1 do
						local base, weight = max(0, min(bottom, j + top + l)) * w, others:get(e * m + l)
						if weight ~= 0 then
							for k = 0, n - 1 do
								local c, both = px:get(base + max(0, min(last, i + first + k))), weight * weights:get(f * n + k)
								a, r = a + rshift(c, 24) * both, r + band(rshift(c, 16), 255) * both
								g, b = g + band(rshift(c, 8), 255) * both, b + band(c, 255) * both
							end
						end
					end
					out:set(at + x, pack(r, g, b, a))
				end
			end
		end
	end
end

function Lines:write_upright(y, out, at, from, to)
	--: is(out, Pixels)
	--: is(y, Number); is(at, Number); is(from, Number); is(to, Number)
	local by, left, w, sums = self.by, self.x0, self.x1 - self.x0, self.sums
	local q = by.d * (y + 0.5) + by.f
	for _, one in ipairs(self.upright) do
		local piece = one.piece
		local x0, x1 = max(from, one.from), min(to, one.to)
		if q >= piece.y0 and q < piece.y1 and x0 < x1 then
			local j, e = find(q, piece.y, piece.size)
			local taps, rows, o, size = piece.down, one.rows, 4 * (x0 - left), 4 * (x1 - x0)
			sums:fill(o, size, 0)
			for l = 0, taps.count - 1 do
				local weight = taps.weights:get(e * taps.count + l)
				if weight ~= 0 then
					local start = across(one, j + taps.first + l, left, w)
					for i = o, o + size - 1 do sums:set(i, sums:get(i) + rows:get(start + i) * weight) end
				end
			end
			for x = x0, x1 - 1 do
				local i = 4 * (x - left)
				out:set(at + x, pack(sums:get(i), sums:get(i + 1), sums:get(i + 2), sums:get(i + 3)))
			end
		end
	end
end

local Moving = {}
Moving.__index = Moving

function Moving:row(y, out, x0, x1)
	--: is(out, Pixels)
	self.lines:write(y, out, 0, x0, x1)
end

-- Rows that are assembled from cells. x, y: the device pixel at the origin of the grid.
local Cells = {}
Cells.__index = Cells

function Scaler:grid(source, by, scaling)
	--: is(source, Key)
	--: is(by, Affine)
	--: is(scaling, Scaling)
	local list, x, y, own = self.grids[source] or {}, 0, 0, by
	--: is(list, List(Grid))
	self.grids[source] = list
	if by.b == 0 and by.c == 0 then
		x, y = floor(-by.e / by.a), floor(-by.f / by.d)
		local near = { a = by.a, b = 0, c = 0, d = by.d, e = by.e + by.a * x, f = by.f + by.d * y }
		--: is(near, Affine)
		own = near
	end
	local function near(a, b, size) return abs(a - b) <= 1e-5 * abs(size) end
	--: is_function(near, { Number, Number, Number }, { Boolean })
	for _, grid in ipairs(list) do
		local g = grid.by
		if grid.scaling == scaling and abs(g.a - own.a) + abs(g.b - own.b) + abs(g.c - own.c) + abs(g.d - own.d) < 1e-9 * (abs(own.a) + abs(own.b))
			and near(g.e, own.e, abs(own.a) + abs(own.c)) and near(g.f, own.f, abs(own.b) + abs(own.d)) then return grid, x, y end
	end
	local new = { by = own, scaling = scaling, cells = {} }
	--: is(new, Grid)
	list[#list + 1] = new
	return new, x, y
end
--: is_function(Scaler.grid, { Scaler, Key, Affine, Scaling }, { Grid, Number, Number })

-- Drops the least recently used quarter of the cells if there are too many.
function Scaler:make_room()
	local all = {}
	--: is(all, List(Number))
	for _, list in pairs(self.grids) do
		for _, grid in ipairs(list) do
			for _, cell in pairs(grid.cells) do all[#all + 1] = cell.used end
		end
	end
	self.count = #all
	if #all <= CELLS then return end
	table.sort(all)
	local before = all[floor(#all / 4)] or 0
	for _, list in pairs(self.grids) do
		for index = #list, 1, -1 do
			local grid, left = list[index], 0
			if grid then
				for number, cell in pairs(grid.cells) do
					if cell.used <= before then grid.cells[number], self.count = nil, self.count - 1 else left = left + 1 end
				end
				if left == 0 then table.remove(list, index) end
			end
		end
	end
end

-- The cell of the grid in this column and row. If it isn't cached: nil, and a function that creates it.
function Cells:find(column, row)
	--: is(column, Number); is(row, Number)
	local scaler, grid, images, pieces = self.scaler, self.grid, {}, {}
	--: is(images, List(Number))
	--: is(pieces, List(Piece))
	local x, y = column * CELL, row * CELL
	for _, piece in ipairs(self.pieces) do
		if piece.a < x + CELL and piece.c > x and piece.b < y + CELL and piece.d > y then images[#images + 1], pieces[#pieces + 1] = scaler:number(piece.image), piece end
	end
	local number = row * ROW + column
	local known = grid.cells[number]
	if known and #known.images == #images then
		local is_same = true
		for index, image in ipairs(images) do is_same = is_same and known.images[index] == image end
		if is_same then
			known.used = scaler.clock
			return known.px, nil
		end
	end
	return nil, function()
		local px, lines = scaler.memory.UInt32s(CELL * CELL), new_lines(scaler.memory, grid.by, pieces, x, x + CELL)
		for line = 0, CELL - 1 do lines:write(y + line, px, line * CELL - x, x, x + CELL) end
		if not grid.cells[number] then scaler.count = scaler.count + 1 end
		local cell = { px = px, images = images, used = scaler.clock }
		--: is(cell, Cell)
		grid.cells[number] = cell
		return px
	end
end
--: is_function(Cells.find, { Cells, Number, Number }, { Optional(Pixels), Optional(Function({}, { Pixels })) })

function Cells:row(y, out, x0, x1)
	--: is(out, Pixels)
	local left, row = self.x, floor((y - self.y) / CELL)
	local line = y - self.y - row * CELL
	if row ~= self.at then self.at, self.now = row, {} end
	for column = floor((x0 - left) / CELL), floor((x1 - 1 - left) / CELL) do
		local px = self.now[column]
		if not px then
			local known, make = self:find(column, row)
			local instead, later = self.instead, self.later
			if known then
				px = known
			elseif make and instead and later then
				px = instead:cell(column, row)
				local one = { x0 = left + column * CELL, y0 = self.y + row * CELL, x1 = left + (column + 1) * CELL, y1 = self.y + (row + 1) * CELL, make = function() self:cell(column, row) end }
				--: is(one, Later)
				later[#later + 1] = one
			elseif make then
				px = make()
			end
			if not px then return end
			self.now[column] = px
		end
		local from, to = max(x0, left + column * CELL), min(x1, left + (column + 1) * CELL)
		out:copy(from, px, line * CELL + from - left - column * CELL, to - from)
	end
end

function Cells:cell(column, row)
	local known, make = self:find(column, row)
	if known then return known end
	return make and make() or nil
end
--: is_function(Cells.cell, { Cells, Number, Number }, { Optional(Pixels) })

function Scaler:cells(source, plan, later)
	--: is(source, Key)
	--: is(plan, Plan)
	--: is(later, Optional(List(Later)))
	local grid, x, y = self:grid(source, plan.by, plan.scaling)
	local pieces, now, other = {}, {}, plan.scaling.moving
	--: is(pieces, List(Piece))
	--: is(now, Map(Number, Pixels))
	for index, p in ipairs(plan.pieces) do
		pieces[index] = { image = p.image, x0 = p.x0, y0 = p.y0, x1 = p.x1, y1 = p.y1, x = p.x, y = p.y, size = p.size, across = p.across, down = p.down, a = p.a - x, b = p.b - y,
			c = p.c - x, d = p.d - y }
	end
	local instead = nil
	--: is(instead, Optional(Cells))
	if other and later then
		local by, those = plan.by, {}
		--: is(those, List(Piece))
		local wide, high = sqrt(by.a * by.a + by.c * by.c), sqrt(by.b * by.b + by.d * by.d)
		for index, p in ipairs(plan.pieces) do
			those[index] = { image = p.image, x0 = p.x0, y0 = p.y0, x1 = p.x1, y1 = p.y1, x = p.x, y = p.y, size = p.size, across = scalings.taps(self.memory, other, wide / p.size),
				down = scalings.taps(self.memory, other, high / p.size), a = p.a, b = p.b, c = p.c, d = p.d }
		end
		local simpler = { kind = "scaled", by = by, pieces = those, scaling = other, stands_in = true }
		--: is(simpler, Plan)
		instead = self:cells(source, simpler, nil)
	end
	return setmetatable({ scaler = self, grid = grid, pieces = pieces, x = x, y = y, at = huge, now = now, instead = instead, later = later }, Cells)
end
--: is_function(Scaler.cells, { Scaler, Key, Plan, Optional(List(Later)) }, { Cells })

function Scaler:rows(paint, by, where)
	--: is(paint, OneOf(Stepped, Whole))
	--: is(by, Affine)
	--: is(where, Where)
	local plan = self:plan(paint, by, where)
	if not plan then return nil end
	if where.is_going_on then
		return setmetatable({ lines = new_lines(self.memory, plan.by, plan.pieces, where.x0, where.x1) }, Moving)
	end
	self.clock = self.clock + 1
	if self.count > CELLS then self:make_room() end
	if paint.kind == "steps" then return self:cells(paint.of, plan, where.later) end
	return self:cells(paint.image, plan, where.later)
end

M.Moving, M.Cells = Moving, Cells

return M
