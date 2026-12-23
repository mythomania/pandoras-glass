-- Glyph images, rasterized once per face, glyph, size and subpixel
-- position while they are in use: coverage masks (text.outline) for
-- outline glyphs, premultiplied pixels (text.paint) for color ones.
--
--   glyphs(outline, paint, budget) -> { get }; budget: about how many bytes
--     of images to keep. Images are kept in two halves: when the newer is
--     full, the older is dropped, but for what was used since it was the
--     newer.
local floor = math.floor

-- Horizontal positions are rounded to 1/SUBPIXELS of a pixel.
local SUBPIXELS = 4
-- What an image takes besides its pixels, about.
local OVERHEAD = 256

local function size_of(image)
	return OVERHEAD + image.w * image.h * (image.px and 4 or 1)
end

return function(outline, paint, budget)
	local M = {}

	-- Images by face, then pixels per em, then glyph and subpixel position:
	-- { image } or, for a glyph drawn partly in the text color, { by_color }.
	local newer, older, used = {}, {}, 0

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
		local by_size = newer[face]
		if not by_size then
			by_size = {}
			newer[face] = by_size
		end
		local by_key = by_size[px]
		if not by_key then
			by_key = {}
			by_size[px] = by_key
		end
		by_key[key] = entry
		count(entry.bytes)
	end

	-- The image of glyph gid of face at px pixels per em whose origin lies at
	-- device x (fractional), for text in color (0xAARRGGBB); returns it and
	-- the whole pixel its left and top are relative to. The image has w, h,
	-- left, top and either alpha (a coverage mask, drawn in the text color)
	-- or px (premultiplied 0xAARRGGBB pixels, drawn as they are).
	function M.get(face, gid, px, x, color)
		local whole = floor(x)
		local sub = floor((x - whole) * SUBPIXELS + 0.5)
		if sub == SUBPIXELS then
			whole, sub = whole + 1, 0
		end
		local key = gid * SUBPIXELS + sub
		local entry = lookup(newer, face, px, key)
		if not entry then
			entry = lookup(older, face, px, key)
			if not entry then
				local image = face.color and face.font:color_kind(gid) and paint.glyph(face, gid, px, sub / SUBPIXELS, color)
				if image and image.fg then
					entry = { by_color = { [color] = image }, bytes = size_of(image) }
				else
					image = image or outline.mask(face, gid, px, sub / SUBPIXELS)
					entry = { image = image, bytes = size_of(image) }
				end
			end
			store(face, px, key, entry)
		end
		if entry.image then return entry.image, whole end
		local image = entry.by_color[color]
		if not image then
			image = paint.glyph(face, gid, px, sub / SUBPIXELS, color)
			entry.by_color[color] = image
			local bytes = size_of(image)
			entry.bytes = entry.bytes + bytes
			count(bytes)
		end
		return image, whole
	end

	return M
end
