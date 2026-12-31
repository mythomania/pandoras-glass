-- Glyph images, rasterized once per face, glyph, size and subpixel
-- position while they are in use: coverage masks (text.glyph_rasterizer) for
-- outline glyphs, premultiplied pixels (text.color_glyphs) for color ones.
--
--   glyphs(outline, paint, budget, memory) -> { get, around }; budget: about how many bytes
--     of images to keep. Images are kept in two halves: when the newer is
--     full, the older is dropped, but for what was used since it was the
--     newer.
local memories = require("bind.memory")
local fonts = require("text.fonts")
local outlines = require("text.glyph_rasterizer")
local paints = require("text.color_glyphs")

local ceil, floor, max, min, sqrt = math.ceil, math.floor, math.max, math.min, math.sqrt

--: local Face = fonts.Face
--: local Image = outlines.Image
-- by_color: the images of a glyph drawn partly in the text color.
--: Entry = { image = Image, by_color = Optional(Map(Number, Image)), bytes = Number }
--: Half = Map(Face, Map(Number, Map(Number, Entry)))

-- Horizontal positions are rounded to 1/SUBPIXELS of a pixel.
local SUBPIXELS = 4
-- What an image takes besides its pixels, about.
local OVERHEAD = 256

local function size_of(image)
	--: is(image, Image)
	--: returns(Number)
	return OVERHEAD + image.w * image.h * (image.px and 4 or 1)
end

-- The farthest that the edge around a letter goes, in device pixels: it's made anew for each pixel of the image.
local FARTHEST = 4

return function(outline, paint, budget, memory)
	--: is(memory, memories.Memory)
	--: is(outline, outlines.M)
	--: is(paint, paints.M)
	local M = {}

	-- Images by face, then pixels per em, then glyph and subpixel position.
	local newer, older, used = {}, {}, 0
	--: is(newer, Half)
	--: is(older, Half)

	local function lookup(half, face, px, key)
		local by_size = half[face]
		local by_key = by_size and by_size[px]
		return by_key and by_key[key]
	end

	local function count(bytes)
		used = used + bytes
		if used > budget / 2 then newer, older, used = {}, newer, 0 end
	end

	local function store(face, px, key, entry)
		--: is(entry, Entry)
		--: returns()
		local by_size = newer[face] or {}
		local by_key = by_size[px] or {}
		by_key[key] = entry
		by_size[px] = by_key
		newer[face] = by_size
		count(entry.bytes)
	end

	local function draw(face, gid, px, dx, color)
		--: is(face, Face)
		--: returns(Image)
		return face.has_color_glyphs and face.harfbuzz_font:color_kind(gid) and paint.glyph(face, gid, px, dx, color)
			or outline.mask(face, gid, px, dx)
	end

	-- The image of glyph gid of face at px pixels per em whose origin lies at
	-- device x (fractional), for text in color (0xAARRGGBB); returns it and
	-- the whole pixel its left and top are relative to. The image has w, h,
	-- left, top and either alpha (a coverage mask, drawn in the text color)
	-- or px (premultiplied 0xAARRGGBB pixels, drawn as they are).
	function M.get_glyph_image(face, gid, px, x, color)
		local whole = floor(x)
		local sub = floor((x - whole) * SUBPIXELS + 0.5)
		if sub == SUBPIXELS then
			whole, sub = whole + 1, 0
		end
		local key = gid * SUBPIXELS + sub
		local entry = lookup(newer, face, px, key)
		--: is(entry, Optional(Entry))
		if not entry then
			entry = lookup(older, face, px, key)
			if not entry then
				local image = draw(face, gid, px, sub / SUBPIXELS, color)
				entry = { image = image, by_color = image.fg and { [color] = image } or nil, bytes = size_of(image) }
			end
			store(face, px, key, entry)
		end
		local by_color = entry.by_color
		if not by_color then return entry.image, whole end
		local image = by_color[color]
		if not image then
			image = draw(face, gid, px, sub / SUBPIXELS, color)
			by_color[color] = image
			local bytes = size_of(image)
			entry.bytes = entry.bytes + bytes
			count(bytes)
		end
		return image, whole
	end

	-- What is around the letters of an image that M.get gave, by how far it goes. They go when that image does.
	local edges = weak_map() --: is(edges, Map(Image, Map(Number, Image)))

	-- A coverage mask that goes about `far` device pixels beyond the image, softly, and covers the image itself.
	function M.get_halo_mask(image, far)
		--: is(image, Image); is(far, Number)
		--: returns(Image)
		far = max(0.75, min(FARTHEST, floor(far * 4 + 0.5) / 4))
		local known = edges[image] or {}
		local before = known[far]
		if before then return before end
		local more, w, h = ceil(far * 1.5), image.w, image.h
		local alpha, px = image.alpha, image.px
		local wide, high = w + 2 * more, h + 2 * more
		local out = memory.Bytes(max(1, wide * high))
		if w > 0 and h > 0 then
			local dx, dy, part, count = {}, {}, {}, 0 --: is(dx, List(Number)); is(dy, List(Number)); is(part, List(Number))
			for y = -more, more do for x = -more, more do
				local covers = min(1, 1.5 - sqrt(x * x + y * y) / far)
				if covers > 0 then
					count = count + 1
					dx[count], dy[count], part[count] = x, y, covers
				end
			end end
			for y = 0, h - 1 do for x = 0, w - 1 do
				local a = alpha and alpha:get(y * w + x) or px and floor(px:get(y * w + x) / 2 ^ 24) or 0
				if a > 0 then
					local at = (y + more) * wide + x + more
					for i = 1, count do
						local to = at + (dy[i] or 0) * wide + (dx[i] or 0)
						local covers = floor(a * (part[i] or 0))
						if covers > out:get(to) then out:set(to, covers) end
					end
				end
			end end
		end
		local new = { w = wide, h = high, left = image.left - more, top = image.top + more, alpha = out } --: is(new, Image)
		known[far] = new
		edges[image] = known
		return new
	end

	return M
end
