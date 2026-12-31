-- Pictures that are drawn at a different size or angle than their own, resampled
-- as the list requests (draw.resampling), including pictures in steps and tiles
-- (image.tiled_image). For draw.gradients_and_images.
--
--   scaled.new(memory) -> Scaler
--   scaler:plan(paint, by, where) -> which source pixels make up the pixels of the
--     screen, for callers that do the calculation themselves; nil if nothing is
--     visible. by: from device pixels to the paint's coordinates
--   scaler:rows(paint, by, where) -> rows, as draw.gradients_and_images's Source
--
--   Where: x0 to y1: the clip, in device pixels; left to bottom: the visible part
--     of the target. is_content_moving: it's moving; is_content_resizing_or_rotating: its size or
--     angle is changing. later: receives slow work as Laters. Until make was called and
--     x0 to y1 are redrawn, a faster approximation is shown; nil: everything is done immediately
--
-- Results that the processor calculates at rest are cached, in squares (Cell) of CELL pixels.
local bit = require("bit")
local affines = require("draw.affine")
local changes = require("object_store.change_tracking")
local harfbuzz = require("text.harfbuzz")
local memories = require("bind.memory")
local pixel_images = require("draw.pixel_image")
local scalings = require("draw.resampling")
local steps = require("image.mipmap_tiles")

local abs, ceil, floor, huge, max, min, sqrt = math.abs, math.ceil, math.floor, math.huge, math.max, math.min, math.sqrt
local band, bor, lshift, rshift = bit.band, bit.bor, bit.lshift, bit.rshift
local PHASES = scalings.PHASES
-- For sums of two channels at a time times scalings' shares: HALVES rounds them, BITS are those of scalings.SHARES.
local HALVES, BITS, PAIR, SHARES = 0x400040, 7, 0xff00ff, scalings.INTEGER_WEIGHT_SUM

--: local Affine = harfbuzz.Affine
--: local Pixels = memories.UInt32s
--: local Scaling = scalings.Scaling
--: local Taps = scalings.Taps
--: TileImage = { tile = steps.Tile, image = pixel_images.PixelImage, tile_placement = steps.TilePlacement, source_box = steps.Box }
-- A picture in steps, as implemented by image.tiled_image's Viewer and Stepped. is_animated: it's soon replaced by another one, so it's drawn as requested at once, or it would flicker.
--: ImagePyramid = { is_animated = Boolean, width = Number, height = Number, last_level = Number, changes = changes.Changes, request_visible_tiles = Function({ steps.Box, Number, Number, Boolean }, { List(TileImage), Boolean }), tile = Function({ steps.Tile }, { Optional(pixel_images.PixelImage) }) }
-- x to h: the box of the whole picture. seen: the part of it that can be visible at any position, in its own pixels. number: the index if there are several pictures
--: ImagePyramidPaint = { discriminator = "steps", image_pyramid = ImagePyramid, number = Number, x = Number, y = Number, width = Number, height = Number, visible_source_box = Optional(steps.Box), scaling = Optional(Scaling) }
--: ScaledImagePaint = { discriminator = "picture", image = pixel_images.PixelImage, has_unreadable_pixels = Optional(Boolean), x = Number, y = Number, width = Number, height = Number, scaling = Optional(Scaling) }
-- is_on_card: the image's pixels aren't here, so it can't be halved.
-- What cells are cached for: an image or a picture in steps.
--: CellSource = {}
--: extends(pixel_images.PixelImage, CellSource); extends(ImagePyramid, CellSource)
--: DeferredRenderTask = { x0 = Number, y0 = Number, x1 = Number, y1 = Number, run = Function({}, {}) }
--: PaintRegion = { x0 = Number, y0 = Number, x1 = Number, y1 = Number, left = Number, top = Number, right = Number, bottom = Number, is_content_moving = Boolean, is_content_resizing_or_rotating = Boolean, deferred_render_tasks = Optional(List(DeferredRenderTask)) }
-- x0 to y1: the half-open box in the original that this piece shows; x, y: where its image starts in the original; size: original
-- pixels per pixel of the image. a to d: the box in device pixels, with a small margin
--: ImagePart = { image = pixel_images.PixelImage, x0 = Number, y0 = Number, x1 = Number, y1 = Number, x = Number, y = Number, size = Number, across = Taps, down = Taps, a = Number, b = Number, c = Number, d = Number }
-- by: from device pixels to the original's. stands_in: it's a temporary approximation of what the list requests
--: ScaledImagePlan = { discriminator = "scaled", device_to_source = Affine, pieces = List(ImagePart), scaling = Scaling, is_approximation = Boolean }

local M = {}

local Scaler = {}
Scaler.__index = Scaler

-- A tile's pixels with a margin. has: a bit mask of the neighbors that were available
--: ImageWithMargin = { image = pixel_images.PixelImage, edge = Number, has = Number }
-- images: the numbers of the images it was calculated from
--: Cell = { is_opaque = Boolean, pixels = Pixels, images = List(Number), used = Number }
-- The cached cells of one picture. They're shared by maps that only differ by a translation in whole pixels.
--: Grid = { by = Affine, scaling = Scaling, cells = Map(Number, Cell) }

-- LuaJIT gives memory of at least 128 KB back to the system as soon as it is collected, and smaller parts often never. A cell has 144 KB.
local CELL = 192
-- The maximum number of cached cells: 63 MB.
local CELLS = 448
-- If at least this many pixels aren't cached, Scalings with a `quick` one show that first.
local LARGE = 2 ^ 20
-- The key of a cell is its row times this, plus its column.
local ROW = 2 ^ 20

function M.new(memory)
	--: is(memory, memories.Memory)
	--: returns(Scaler)
	local halves, edged, grids, numbers = weak_map(), weak_map(), weak_map(), weak_map()
	--: is(numbers, Map(pixel_images.PixelImage, Number))
	--: is(halves, Map(pixel_images.PixelImage, pixel_images.PixelImage))
	--: is(edged, Map(pixel_images.PixelImage, ImageWithMargin))
	--: is(grids, Map(CellSource, List(Grid)))
	return setmetatable({ memory = memory, halves = halves, edged = edged, grids = grids, numbers = numbers, last = 0, count = 0, clock = 0 }, Scaler)
end

-- Cells refer to images by number, because a reference would keep the image from being collected.
function Scaler:number(image)
	--: is(image, pixel_images.PixelImage)
	--: returns(Number)
	local known = self.numbers[image]
	if known then return known end
	self.last = self.last + 1
	self.numbers[image] = self.last
	return self.last
end

-- The images -----------------------------------------------------------------------------------------------------------

-- The image at half its size. Each pixel is the mean of up to four.
function Scaler:half(image)
	--: is(image, pixel_images.PixelImage)
	--: returns(pixel_images.PixelImage)
	local known = self.halves[image]
	if known then return known end
	local w, h, from = ceil(image.width / 2), ceil(image.height / 2), image.pixels
	local px, width = self.memory.UInt32s(w * h), image.width
	for y = 0, h - 1 do
		local upper, lower = 2 * y * width, min(2 * y + 1, image.height - 1) * width
		for x = 0, w - 1 do
			local i, j = 2 * x, min(2 * x + 1, width - 1)
			local p, q, r, s = from:get(upper + i), from:get(upper + j), from:get(lower + i), from:get(lower + j)
			local rb = band(p, 0xff00ff) + band(q, 0xff00ff) + band(r, 0xff00ff) + band(s, 0xff00ff) + 0x20002
			local ag = band(rshift(p, 8), 0xff00ff) + band(rshift(q, 8), 0xff00ff) + band(rshift(r, 8), 0xff00ff) + band(rshift(s, 8), 0xff00ff) + 0x20002
			px:set(y * w + x, bor(band(rshift(rb, 2), 0xff00ff), lshift(band(rshift(ag, 2), 0xff00ff), 8)))
		end
	end
	local new = { pixels = px, width = w, height = h }
	--: is(new, pixel_images.PixelImage)
	self.halves[image] = new
	return new
end

-- The tile with a margin of `edge` pixels, copied from its neighbors, or repeating its own outermost pixels where there are none.
function Scaler:with_edges(of, part, edge)
	--: is(of, ImagePyramid)
	--: is(part, TileImage)
	--: is(edge, Number)
	--: returns(pixel_images.PixelImage, Number)
	local image, tile = part.image, part.tile
	local around, has = {}, 0
	--: is(around, Map(Number, pixel_images.PixelImage))
	for index = 0, 8 do
		local column, row = tile.column + index % 3 - 1, tile.row + floor(index / 3) - 1
		if index ~= 4 and column >= 0 and row >= 0 then
			local one = of.tile({ mipmap_level = tile.mipmap_level, column = column, row = row, number = tile.number })
			if one then around[index], has = one, bor(has, lshift(1, index)) end
		end
	end
	local known = self.edged[image]
	if known and known.edge >= edge and band(has, bit.bnot(known.has)) == 0 then return known.image, known.edge end
	local w, h = image.width, image.height
	local width, height = w + 2 * edge, h + 2 * edge
	local px = self.memory.UInt32s(width * height)
	-- Converts a coordinate outside of the tile to one in the neighbor; nil if the neighbor doesn't have it.
	local function there(at, size, length)
		--: is(at, Number); is(size, Number); is(length, Number)
		--: returns(Optional(Number))
		if at < 0 then return steps.TILE + at end
		return at - size < length and at - size or nil
	end
	local function pixel(x, y)
		--: is(x, Number); is(y, Number)
		--: returns(Number)
		local column, row = x < 0 and 0 or x >= w and 2 or 1, y < 0 and 0 or y >= h and 2 or 1
		local one = around[row * 3 + column]
		if one then
			local i, j = column == 1 and x or there(x, w, one.width), row == 1 and y or there(y, h, one.height)
			if i and j and i < one.width and j < one.height then return one.pixels:get(j * one.width + i) end
		end
		return image.pixels:get(max(0, min(h - 1, y)) * w + max(0, min(w - 1, x)))
	end
	for y = -edge, h + edge - 1 do
		local offset = (y + edge) * width + edge
		if y >= 0 and y < h then
			px:copy(offset, image.pixels, y * w, w)
			for x = 1, edge do
				px:set(offset - x, pixel(-x, y))
				px:set(offset + w - 1 + x, pixel(w - 1 + x, y))
			end
		else
			for x = -edge, w + edge - 1 do px:set(offset + x, pixel(x, y)) end
		end
	end
	local new = { image = { pixels = px, width = width, height = height }, edge = edge, has = has }
	--: is(new, ImageWithMargin)
	self.edged[image] = new
	return new.image, edge
end

-- What is needed --------------------------------------------------------------------------------------------------------

function Scaler:plan(paint, by, where)
	--: is(paint, OneOf(ImagePyramidPaint, ScaledImagePaint))
	--: is(by, Affine)
	--: is(where, PaintRegion)
	--: returns(Optional(ScaledImagePlan))
	local of, image, seen = nil, nil, nil
	--: is(of, Optional(ImagePyramid)); is(image, Optional(pixel_images.PixelImage)); is(seen, Optional(steps.Box))
	if paint.discriminator == "steps" then of, seen = paint.image_pyramid, paint.visible_source_box else image = paint.image end
	local width, height = of and of.width or image and image.width or 0, of and of.height or image and image.height or 0
	if width <= 0 or height <= 0 or paint.width <= 0 or paint.height <= 0 then return nil end
	local across, down = width / paint.width, height / paint.height
	local map = { a = by.a * across, b = by.b * down, c = by.c * across, d = by.d * down, e = (by.e - paint.x) * across, f = (by.f - paint.y) * down }
	--: is(map, Affine)
	local forth = affines.invert(map)
	if not forth then return nil end
	local scaling, stands_in = paint.scaling or scalings.linear, false
	local other = scaling.scaling_while_resizing
	-- The card recalculates every frame, while the processor has cached results for pictures at rest.
	if other and where.is_content_resizing_or_rotating then scaling, stands_in = other, true end
	-- The width and height of a screen pixel, in pixels of the picture.
	local wide, high = sqrt(map.a * map.a + map.c * map.c), sqrt(map.b * map.b + map.d * map.d)
	local least, finer = min(wide, high), 2 ^ scaling.source_oversampling_log2
	local pieces = {}
	--: is(pieces, List(ImagePart))
	local upright = map.b == 0 and map.c == 0
	local function add(one, x0, y0, x1, y1, x, y, size)
		--: is(one, pixel_images.PixelImage)
		--: is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number); is(x, Number); is(y, Number); is(size, Number)
		--: returns()
		local a, b, c, d = affines.transform_bounds(forth, x0, y0, x1, y1)
		a, b, c, d = floor(a) - 1, floor(b) - 1, ceil(c) + 1, ceil(d) + 1
		-- Extends the picture beyond its own edges, for pixels that are only partly covered. Never less than its own box, even outside of the surface: cached cells are also used for other surfaces and positions.
		local is_first, is_top, is_last, is_bottom = x0 <= 0, y0 <= 0, x1 >= width, y1 >= height
		if is_first then x0 = -huge end
		if is_top then y0 = -huge end
		if is_last then x1 = huge end
		if is_bottom then y1 = huge end
		if not upright then
			if is_first or is_top or is_last or is_bottom then a, b, c, d = min(a, where.left), min(b, where.top), max(c, where.right), max(d, where.bottom) end
		else
			if map.a < 0 then is_first, is_last = is_last, is_first end
			if map.d < 0 then is_top, is_bottom = is_bottom, is_top end
			if is_first then a = min(a, where.left) end
			if is_top then b = min(b, where.top) end
			if is_last then c = max(c, where.right) end
			if is_bottom then d = max(d, where.bottom) end
		end
		if a >= where.right or b >= where.bottom or c <= where.left or d <= where.top then return end
		pieces[#pieces + 1] = { image = one, x0 = x0, y0 = y0, x1 = x1, y1 = y1, x = x, y = y, size = size, across = scalings.get_taps(self.memory, scaling, wide / size),
			down = scalings.get_taps(self.memory, scaling, high / size), a = a, b = b, c = c, d = d }
	end
	-- Halves the image until it has no more pixels than needed.
	local function halved(one, size)
		--: is(one, pixel_images.PixelImage)
		--: is(size, Number)
		--: returns(pixel_images.PixelImage, Number)
		while least / size >= 2 * finer * 0.995 and max(one.width, one.height) > 1 do one, size = self:half(one), size * 2 end
		return one, size
	end
	if image then
		local one, size = image, 1
		if paint.discriminator == "steps" or not paint.has_unreadable_pixels then one, size = halved(image, 1)
		else
			-- It's drawn as it is.
		end
		add(one, 0, 0, width, height, 0, 0, size)
	elseif of then
		local x0, y0, x1, y1 = affines.transform_bounds(map, where.left, where.top, where.right, where.bottom)
		if seen then x0, y0, x1, y1 = max(x0, seen.x), max(y0, seen.y), min(x1, seen.x + seen.w), min(y1, seen.y + seen.h) end
		x0, y0, x1, y1 = max(0, x0), max(0, y0), min(width, x1), min(height, y1)
		if x0 >= x1 or y0 >= y1 then return nil end
		local parts = of.request_visible_tiles({ x = x0, y = y0, w = x1 - x0, h = y1 - y0 }, finer / least, paint.discriminator == "steps" and paint.number or 0, where.is_content_resizing_or_rotating)
		for _, part in ipairs(parts) do
			local at, box, size = part.tile_placement, part.source_box, 2 ^ part.tile.mipmap_level
			local one, edge = part.image, 0
			if part.tile.mipmap_level == of.last_level then one, size = halved(one, size)
			else one, edge = self:with_edges(of, part, scaling.source_oversampling_log2 > 0 and scalings.MAX_TAPS_PER_SIDE or 4) end
			add(one, box.x, box.y, box.x + box.w, box.y + box.h, at.x - edge * size, at.y - edge * size, size)
		end
	end
	if #pieces == 0 then return nil end
	return { discriminator = "scaled", device_to_source = map, pieces = pieces, scaling = scaling, is_approximation = stands_in }
end

-- With the processor ----------------------------------------------------------------------------------------------------

local function byte(v) return v <= 0 and 0 or v >= 255 and 255 or floor(v + 0.5) end

-- Premultiplied, so no component may exceed the alpha.
local function pack(r, g, b, a)
	a = byte(a)
	return bor(lshift(a, 24), lshift(min(a, byte(r)), 16), lshift(min(a, byte(g)), 8), min(a, byte(b)))
end

-- A piece of a plan that is parallel to the screen's axes, for the columns from `left` on. rows: rows of its image that are already
-- resampled horizontally, one per slot; has: the row that is in each slot
-- With `shares`, the rows are in reds_blues and alphas_greens instead, two channels per number.
--: Shares = { across = memories.Int32s, down = memories.Int32s, reds_blues = List(memories.Int32s), alphas_greens = List(memories.Int32s) }
--: AxisAlignedPart = { shares = Optional(Shares), piece = ImagePart, from = Number, to = Number, index = memories.Int32s, phase = memories.Int32s, rows = memories.Floats, has = Map(Number, Number) }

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
	--: is(piece, ImagePart)
	--: is(x0, Number); is(x1, Number)
	--: returns(Optional(AxisAlignedPart))
	local w, from, to = x1 - x0, huge, -huge
	local index, phase = memory.Int32s(w), memory.Int32s(w)
	for x = max(x0, piece.a), min(x1, piece.c) - 1 do
		local p = by.a * (x + 0.5) + by.e
		if p >= piece.x0 and p < piece.x1 then
			from, to = min(from, x), x + 1
			local i, f = find(p, piece.x, piece.size)
			index:set(x - x0, i + piece.across.first_tap_offset) phase:set(x - x0, f * piece.across.tap_count)
		end
	end
	if from >= to then return nil end
	local by_across, by_down, shares = piece.across.integer_weights, piece.down.integer_weights, nil --: is(shares, Optional(Shares))
	if by_across and by_down then
		local reds_blues, alphas_greens = {}, {} --: is(reds_blues, List(memories.Int32s)); is(alphas_greens, List(memories.Int32s))
		for slot = 1, piece.down.tap_count do reds_blues[slot], alphas_greens[slot] = memory.Int32s(w), memory.Int32s(w) end
		shares = { across = by_across, down = by_down, reds_blues = reds_blues, alphas_greens = alphas_greens }
	end
	return { shares = shares, piece = piece, from = from, to = to, index = index, phase = phase, rows = memory.Floats(shares and 0 or 4 * w * piece.down.tap_count), has = {} }
end

-- Resamples row `row` of the image horizontally; returns its position in rows.
local function across(one, row, left, w)
	--: is(one, AxisAlignedPart)
	--: is(row, Number); is(left, Number); is(w, Number)
	--: returns(Number)
	local piece, rows = one.piece, one.rows
	local image, taps = piece.image, piece.across
	row = max(0, min(image.height - 1, row))
	local slot = row % piece.down.tap_count
	local start = 4 * w * slot
	if one.has[slot] == row then return start end
	one.has[slot] = row
	local px, weights, count, last, index, phase, base = image.pixels, taps.weights, taps.tap_count, image.width - 1, one.index, one.phase, row * image.width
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

-- The same with whole numbers; returns the slot.
local function across_pairs(one, shares, row, left)
	--: is(one, AxisAlignedPart); is(shares, Shares)
	--: is(row, Number); is(left, Number)
	--: returns(Number)
	local piece = one.piece
	local image, count = piece.image, piece.across.tap_count
	row = max(0, min(image.height - 1, row))
	local slot = row % piece.down.tap_count + 1
	local rb, ag = shares.reds_blues[slot], shares.alphas_greens[slot]
	if one.has[slot] == row or not rb or not ag then return slot end
	one.has[slot] = row
	local px, weights, index, phase, base, last, first, final = image.pixels, shares.across, one.index, one.phase, row * image.width, image.width - 1, one.from - left, one.to - left - 1
	-- Most pieces lie within their image, and are faster without limiting each index.
	local one_end, other_end = index:get(first), index:get(final)
	local is_within = min(one_end, other_end) >= 0 and max(one_end, other_end) + count - 1 <= last
	if count == 2 and is_within then
		for x = first, final do
			local i, f = base + index:get(x), phase:get(x)
			local p, q, v = px:get(i), px:get(i + 1), weights:get(f)
			local w = SHARES - v
			rb:set(x, band(rshift(band(p, PAIR) * v + band(q, PAIR) * w + HALVES, BITS), PAIR))
			ag:set(x, band(rshift(band(rshift(p, 8), PAIR) * v + band(rshift(q, 8), PAIR) * w + HALVES, BITS), PAIR))
		end
		return slot
	elseif count == 4 and is_within then
		for x = first, final do
			local i, f = base + index:get(x), phase:get(x)
			local p, q, r, s, v, w, t = px:get(i), px:get(i + 1), px:get(i + 2), px:get(i + 3), weights:get(f), weights:get(f + 1), weights:get(f + 2)
			local u = SHARES - v - w - t
			rb:set(x, band(rshift(band(p, PAIR) * v + band(q, PAIR) * w + band(r, PAIR) * t + band(s, PAIR) * u + HALVES, BITS), PAIR))
			ag:set(x, band(rshift(band(rshift(p, 8), PAIR) * v + band(rshift(q, 8), PAIR) * w + band(rshift(r, 8), PAIR) * t + band(rshift(s, 8), PAIR) * u + HALVES, BITS), PAIR))
		end
		return slot
	elseif count == 2 then
		for x = first, final do
			local i, f = index:get(x), phase:get(x)
			local p, q, v, w = px:get(base + max(0, min(last, i))), px:get(base + max(0, min(last, i + 1))), weights:get(f), weights:get(f + 1)
			rb:set(x, band(rshift(band(p, PAIR) * v + band(q, PAIR) * w + HALVES, BITS), PAIR))
			ag:set(x, band(rshift(band(rshift(p, 8), PAIR) * v + band(rshift(q, 8), PAIR) * w + HALVES, BITS), PAIR))
		end
		return slot
	end
	rb:fill(first, final - first + 1, HALVES)
	ag:fill(first, final - first + 1, HALVES)
	for k = 0, count - 1 do
		for x = first, final do
			local c, weight = px:get(base + max(0, min(last, index:get(x) + k))), weights:get(phase:get(x) + k)
			rb:set(x, rb:get(x) + band(c, PAIR) * weight)
			ag:set(x, ag:get(x) + band(rshift(c, 8), PAIR) * weight)
		end
	end
	for x = first, final do
		rb:set(x, band(rshift(rb:get(x), BITS), PAIR))
		ag:set(x, band(rshift(ag:get(x), BITS), PAIR))
	end
	return slot
end

-- Calculates the pixels of a plan in the columns x0 to x1, row by row.
local ScaledRowWriter = {}
ScaledRowWriter.__index = ScaledRowWriter

-- known: the Uprights of the cells above in the same column, which have the same places and maybe the next source rows; nil: none
local function new_lines(memory, by, pieces, x0, x1, known)
	--: is(known, Optional(Map(ImagePart, AxisAlignedPart)))
	--: is(memory, memories.Memory)
	--: is(by, Affine)
	--: is(pieces, List(ImagePart))
	--: is(x0, Number); is(x1, Number)
	--: returns(ScaledRowWriter)
	local is_upright, upright = by.b == 0 and by.c == 0, {}
	--: is(upright, List(AxisAlignedPart))
	if is_upright then
		for _, piece in ipairs(pieces) do
			local one = known and known[piece] or new_upright(memory, by, piece, x0, x1)
			if one then
				upright[#upright + 1] = one
				if known then known[piece] = one end
			end
		end
	end
	-- Sums of two channels each: red and blue, alpha and green.
	local reds_blues, alphas_greens = memory.Int32s(x1 - x0), memory.Int32s(x1 - x0)
	return setmetatable({ by = by, pieces = pieces, x0 = x0, x1 = x1, is_upright = is_upright, upright = upright, sums = memory.Floats(4 * (x1 - x0)), reds_blues = reds_blues, alphas_greens = alphas_greens }, ScaledRowWriter)
end

-- Writes [from, to) of row y; column x goes to out[at + x].
function ScaledRowWriter:write(y, out, offset, from, to)
	--: is(out, Pixels)
	--: is(y, Number); is(offset, Number); is(from, Number); is(to, Number)
	--: returns()
	out:fill(offset + from, to - from, 0)
	if self.is_upright then return self:write_upright(y, out, offset, from, to) end
	local by = self.by
	for _, piece in ipairs(self.pieces) do
		if y >= piece.b and y < piece.d then
			local image, taps, other = piece.image, piece.across, piece.down
			local px, w, last, bottom, first, top = image.pixels, image.width, image.width - 1, image.height - 1, taps.first_tap_offset, other.first_tap_offset
			local n, m, weights, others = taps.tap_count, other.tap_count, taps.weights, other.weights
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
					out:set(offset + x, pack(r, g, b, a))
				end
			end
		end
	end
end

-- One row of a piece with whole numbers. j, e: the source row and the phase, as find returns them.
function ScaledRowWriter:write_pairs(one, shares, j, e, out, offset, x0, x1)
	--: is(one, AxisAlignedPart); is(shares, Shares); is(j, Number); is(e, Number); is(out, Pixels); is(offset, Number); is(x0, Number); is(x1, Number)
	--: returns()
	local left, count, weights = self.x0, one.piece.down.tap_count, shares.down
	local row, from, to = j + one.piece.down.first_tap_offset, x0 - left, x1 - left - 1
	offset = offset + left
	if count == 2 then
		local v, w = weights:get(e * 2), weights:get(e * 2 + 1)
		local upper = across_pairs(one, shares, v ~= 0 and row or row + 1, left)
		local lower = w ~= 0 and across_pairs(one, shares, row + 1, left) or upper
		local a, b, c, d = shares.reds_blues[upper], shares.alphas_greens[upper], shares.reds_blues[lower], shares.alphas_greens[lower]
		if not a or not b or not c or not d then return end
		for x = from, to do
			out:set(offset + x, bor(band(rshift(a:get(x) * v + c:get(x) * w + HALVES, BITS), PAIR), lshift(band(rshift(b:get(x) * v + d:get(x) * w + HALVES, BITS), PAIR), 8)))
		end
		return
	end
	if count == 4 then
		local a, b, c, d = across_pairs(one, shares, row, left), across_pairs(one, shares, row + 1, left), across_pairs(one, shares, row + 2, left), across_pairs(one, shares, row + 3, left)
		local v, w, t, u = weights:get(e * 4), weights:get(e * 4 + 1), weights:get(e * 4 + 2), weights:get(e * 4 + 3)
		local rb, ag = shares.reds_blues, shares.alphas_greens
		local ra, rc, re, rg, aa, ac, ae, ah = rb[a], rb[b], rb[c], rb[d], ag[a], ag[b], ag[c], ag[d]
		if not ra or not rc or not re or not rg or not aa or not ac or not ae or not ah then return end
		for x = from, to do
			out:set(offset + x, bor(band(rshift(ra:get(x) * v + rc:get(x) * w + re:get(x) * t + rg:get(x) * u + HALVES, BITS), PAIR),
				lshift(band(rshift(aa:get(x) * v + ac:get(x) * w + ae:get(x) * t + ah:get(x) * u + HALVES, BITS), PAIR), 8)))
		end
		return
	end
	local rb, ag = self.reds_blues, self.alphas_greens
	rb:fill(from, to - from + 1, HALVES)
	ag:fill(from, to - from + 1, HALVES)
	for l = 0, count - 1 do
		local weight = weights:get(e * count + l)
		if weight ~= 0 then
			local slot = across_pairs(one, shares, row + l, left)
			local a, b = shares.reds_blues[slot], shares.alphas_greens[slot]
			if a and b then
				for x = from, to do
					rb:set(x, rb:get(x) + a:get(x) * weight)
					ag:set(x, ag:get(x) + b:get(x) * weight)
				end
			end
		end
	end
	for x = from, to do out:set(offset + x, bor(band(rshift(rb:get(x), BITS), PAIR), lshift(band(rshift(ag:get(x), BITS), PAIR), 8))) end
end

function ScaledRowWriter:write_upright(y, out, offset, from, to)
	--: is(out, Pixels)
	--: is(y, Number); is(offset, Number); is(from, Number); is(to, Number)
	--: returns()
	local by, left, w, sums = self.by, self.x0, self.x1 - self.x0, self.sums
	local q = by.d * (y + 0.5) + by.f
	for _, one in ipairs(self.upright) do
		local piece = one.piece
		local x0, x1 = max(from, one.from), min(to, one.to)
		if q >= piece.y0 and q < piece.y1 and x0 < x1 then
			local j, e = find(q, piece.y, piece.size)
			local shares = one.shares
			if shares then
				self:write_pairs(one, shares, j, e, out, offset, x0, x1)
				continue
			end
			local taps, rows, o, size = piece.down, one.rows, 4 * (x0 - left), 4 * (x1 - x0)
			sums:fill(o, size, 0)
			for l = 0, taps.tap_count - 1 do
				local weight = taps.weights:get(e * taps.tap_count + l)
				if weight ~= 0 then
					local start = across(one, j + taps.first_tap_offset + l, left, w)
					for i = o, o + size - 1 do sums:set(i, sums:get(i) + rows:get(start + i) * weight) end
				end
			end
			for x = x0, x1 - 1 do
				local i = 4 * (x - left)
				out:set(offset + x, pack(sums:get(i), sums:get(i + 1), sums:get(i + 2), sums:get(i + 3)))
			end
		end
	end
end

local UncachedRows = {}
UncachedRows.__index = UncachedRows

function UncachedRows:write_row(y, out, x0, x1)
	--: is(y, Number); is(out, Pixels); is(x0, Number); is(x1, Number)
	--: returns()
	self.lines:write(y, out, 0, x0, x1)
end

-- Rows that are assembled from cells. x, y: the device pixel at the origin of the grid.
local CachedRows = {}
CachedRows.__index = CachedRows

function Scaler:grid(source, by, scaling)
	--: is(source, CellSource)
	--: is(by, Affine)
	--: is(scaling, Scaling)
	--: returns(Grid, Number, Number)
	local list, x, y, affine = self.grids[source] or {}, 0, 0, by
	--: is(list, List(Grid))
	if by.b == 0 and by.c == 0 then
		x, y = floor(-by.e / by.a), floor(-by.f / by.d)
		local near = { a = by.a, b = 0, c = 0, d = by.d, e = by.e + by.a * x, f = by.f + by.d * y }
		--: is(near, Affine)
		affine = near
	end
	local function near(a, b, size)
		--: is(a, Number); is(b, Number); is(size, Number)
		--: returns(Boolean)
		return abs(a - b) <= 1e-5 * abs(size)
	end
	for _, grid in ipairs(list) do
		local g = grid.by
		if grid.scaling == scaling and abs(g.a - affine.a) + abs(g.b - affine.b) + abs(g.c - affine.c) + abs(g.d - affine.d) < 1e-9 * (abs(affine.a) + abs(affine.b))
			and near(g.e, affine.e, abs(affine.a) + abs(affine.c)) and near(g.f, affine.f, abs(affine.b) + abs(affine.d)) then return grid, x, y end
	end
	local new = { by = affine, scaling = scaling, cells = {} }
	--: is(new, Grid)
	list[#list + 1] = new
	self.grids[source] = list
	return new, x, y
end

-- Drops the least recently used quarter of the cells if there are too many.
function Scaler:evict_old_cells()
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
function CachedRows:find(column, row)
	--: is(column, Number); is(row, Number)
	--: returns(Optional(Cell), Optional(Function({}, { Cell })))
	local scaler, grid, images, pieces = self.scaler, self.grid, {}, {}
	--: is(images, List(Number))
	--: is(pieces, List(ImagePart))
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
			return known, nil
		end
	end
	return nil, function()
		local uprights = self.uprights[column] or {} --: is(uprights, Map(ImagePart, AxisAlignedPart))
		self.uprights[column] = uprights
		local px, lines = scaler.memory.UInt32s(CELL * CELL), new_lines(scaler.memory, grid.by, pieces, x, x + CELL, uprights)
		local every = grid.scaling.skips_source_pixels and 2 or 1
		for line = 0, CELL - 1 do
			if line % every == 0 then lines:write(y + line, px, line * CELL - x, x, x + CELL) else px:copy(line * CELL, px, (line - 1) * CELL, CELL) end
		end
		if not grid.cells[number] then scaler.count = scaler.count + 1 end
		local all = 0xffffffff
		for i = 0, CELL * CELL - 1 do all = band(all, px:get(i)) end
		local cell = { is_opaque = rshift(all, 24) == 255, pixels = px, images = images, used = scaler.clock }
		--: is(cell, Cell)
		grid.cells[number] = cell
		return cell
	end
end

function CachedRows:write_row(y, out, x0, x1)
	--: is(y, Number); is(out, Pixels); is(x0, Number); is(x1, Number)
	--: returns()
	local left, row = self.x, floor((y - self.y) / CELL)
	local line = y - self.y - row * CELL
	if row ~= self.at then self.at, self.now = row, {} end
	self.is_opaque = true
	for column = floor((x0 - left) / CELL), floor((x1 - 1 - left) / CELL) do
		local cell = self.now[column]
		if not cell then
			local known, make = self:find(column, row)
			local instead, later = self.instead, self.later
			if known then
				cell = known
			elseif make and instead and later then
				cell = instead:cell(column, row)
				local deferred_render_task = { x0 = left + column * CELL, y0 = self.y + row * CELL, x1 = left + (column + 1) * CELL, y1 = self.y + (row + 1) * CELL, run = function() self:cell(column, row) end }
				--: is(deferred_render_task, DeferredRenderTask)
				later[#later + 1] = deferred_render_task
			elseif make then
				cell = make()
			end
			if not cell then
				self.is_opaque = false
				return
			end
			self.now[column] = cell
		end
		self.is_opaque = self.is_opaque and cell.is_opaque
		local from, to = max(x0, left + column * CELL), min(x1, left + (column + 1) * CELL)
		out:copy(from, cell.pixels, line * CELL + from - left - column * CELL, to - from)
	end
end

function CachedRows:cell(column, row)
	--: is(column, Number); is(row, Number)
	--: returns(Optional(Cell))
	local cell, make = self:find(column, row)
	if cell then return cell end
	return make and make() or nil
end

-- quick: what to show until all is calculated, if there is `later`; nil: the Scaling's `moving`.
function Scaler:cells(source, plan, later, quick)
	--: is(quick, Optional(Scaling))
	--: is(source, CellSource)
	--: is(plan, ScaledImagePlan)
	--: is(later, Optional(List(DeferredRenderTask)))
	--: returns(CachedRows)
	local grid, x, y = self:grid(source, plan.device_to_source, plan.scaling)
	local pieces, now, other = {}, {}, quick or plan.scaling.scaling_while_resizing
	--: is(pieces, List(ImagePart))
	--: is(now, Map(Number, Cell))
	for index, p in ipairs(plan.pieces) do
		pieces[index] = { image = p.image, x0 = p.x0, y0 = p.y0, x1 = p.x1, y1 = p.y1, x = p.x, y = p.y, size = p.size, across = p.across, down = p.down, a = p.a - x, b = p.b - y,
			c = p.c - x, d = p.d - y }
	end
	local instead = nil
	--: is(instead, Optional(CachedRows))
	if other and later then
		local by, those = plan.device_to_source, {}
		--: is(those, List(ImagePart))
		local width, height = sqrt(by.a * by.a + by.c * by.c), sqrt(by.b * by.b + by.d * by.d)
		for index, p in ipairs(plan.pieces) do
			those[index] = { image = p.image, x0 = p.x0, y0 = p.y0, x1 = p.x1, y1 = p.y1, x = p.x, y = p.y, size = p.size, across = scalings.get_taps(self.memory, other, width / p.size),
				down = scalings.get_taps(self.memory, other, height / p.size), a = p.a, b = p.b, c = p.c, d = p.d }
		end
		local simpler = { discriminator = "scaled", device_to_source = by, pieces = those, scaling = other, is_approximation = true }
		--: is(simpler, ScaledImagePlan)
		instead = self:cells(source, simpler, nil, nil)
	end
	local is_opaque, uprights = nil, {} --: is(is_opaque, Optional(Boolean)); is(uprights, Map(Number, Map(ImagePart, AxisAlignedPart)))
	return setmetatable({ uprights = uprights, scaler = self, grid = grid, pieces = pieces, x = x, y = y, at = huge, now = now, is_opaque = is_opaque, instead = instead, later = later }, CachedRows)
end

-- How many pixels of the visible part of the plan aren't cached.
function Scaler:count_uncached_pixels(source, plan, where)
	--: is(source, CellSource); is(plan, ScaledImagePlan); is(where, PaintRegion)
	--: returns(Number)
	local a, b, c, d = huge, huge, -huge, -huge
	for _, piece in ipairs(plan.pieces) do a, b, c, d = min(a, piece.a), min(b, piece.b), max(c, piece.c), max(d, piece.d) end
	a, b, c, d = max(a, where.x0), max(b, where.y0), min(c, where.x1), min(d, where.y1)
	if (c - a) * (d - b) < LARGE or c <= a then return 0 end
	local grid, x, y = self:grid(source, plan.device_to_source, plan.scaling)
	local count = 0
	for row = floor((b - y) / CELL), floor((d - 1 - y) / CELL) do
		for column = floor((a - x) / CELL), floor((c - 1 - x) / CELL) do if not grid.cells[row * ROW + column] then count = count + 1 end end
	end
	return count * CELL * CELL
end

function Scaler:rows(paint, by, where)
	--: is(paint, OneOf(ImagePyramidPaint, ScaledImagePaint))
	--: is(by, Affine)
	--: is(where, PaintRegion)
	local plan = self:plan(paint, by, where)
	if not plan then return nil end
	if where.is_content_moving then
		local is_opaque = nil --: is(is_opaque, Optional(Boolean))
		return setmetatable({ is_opaque = is_opaque, lines = new_lines(self.memory, plan.device_to_source, plan.pieces, where.x0, where.x1, nil) }, UncachedRows)
	end
	self.clock = self.clock + 1
	if self.count > CELLS then self:evict_old_cells() end
	local source = nil --: is(source, Optional(CellSource))
	local is_animated = false
	if paint.discriminator == "steps" then source, is_animated = paint.image_pyramid, paint.image_pyramid.is_animated else source = paint.image end
	if not source then return nil end
	local quick = not is_animated and plan.scaling.preview_scaling or nil
	if quick and self:count_uncached_pixels(source, plan, where) < LARGE then quick = nil end
	return self:cells(source, plan, where.deferred_render_tasks, quick)
end

M.Moving, M.Cells = UncachedRows, CachedRows

return M
