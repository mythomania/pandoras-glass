-- Images of glyphs, kept while they are in use: coverage masks (text.glyph_rasterizer) for outlines, and premultiplied pixels
-- (text.color_glyphs) for color glyphs.
--
-- max_cached_bytes: About how much memory the images can take. They are kept in two halves. When the recent one is full, the previous one
-- is dropped, except for the images that were used in the meantime.
local memories = require("bind.memory")
local fonts = require("text.fonts")
local glyph_rasterizers = require("text.glyph_rasterizer")
local color_glyph_painters = require("text.color_glyphs")

local ceil, floor, max, min, sqrt = math.ceil, math.floor, math.max, math.min, math.sqrt

--: local Face = fonts.Face
--: local Image = glyph_rasterizers.GlyphBitmap
-- image_by_text_color: For a glyph that is partly drawn in the text color, or nil.
--: CachedGlyph = { image = Image, image_by_text_color = Optional(Map(Number, Image)), byte_count = Number }
--: GlyphCache = Map(Face, Map(Number, Map(Number, CachedGlyph)))

-- Horizontal positions are rounded to this fraction of a pixel.
local SUBPIXEL_POSITIONS = 4
-- About how much memory an image takes in addition to its pixels.
local IMAGE_OVERHEAD_BYTES = 256

local function get_byte_count(image)
	--: is(image, Image)
	--: returns(Number)
	return IMAGE_OVERHEAD_BYTES + image.width * image.height * (image.color_pixels and 4 or 1)
end

-- In device pixels. The mask takes work for each pixel of the image and each position within the distance.
local MAX_HALO_DISTANCE = 4

--: GlyphImages = {
--:   get_glyph_image = Function({ Face, Number, Number, Number, Number }, { Image, Number }), get_halo_mask = Function({ Image, Number }, { Image }),
--: }
return function(glyph_rasterizer, color_glyph_painter, max_cached_bytes, memory)
	--: is(max_cached_bytes, Number)
	--: returns(GlyphImages)
	--: is(memory, memories.Memory)
	--: is(glyph_rasterizer, glyph_rasterizers.GlyphRasterizer)
	--: is(color_glyph_painter, color_glyph_painters.ColorGlyphPainter)

	-- By face, pixels per em, and then glyph and subpixel position.
	local recent_glyphs, previous_glyphs, recent_byte_count = {}, {}, 0
	--: is(recent_glyphs, GlyphCache)
	--: is(previous_glyphs, GlyphCache)

	local function find_cached_glyph(glyph_cache, face, pixels_per_em, glyph_key)
		local glyphs_by_size = glyph_cache[face]
		local glyph_by_key = glyphs_by_size and glyphs_by_size[pixels_per_em]
		return glyph_by_key and glyph_by_key[glyph_key]
	end

	local function add_byte_count(byte_count)
		recent_byte_count = recent_byte_count + byte_count
		if recent_byte_count > max_cached_bytes / 2 then recent_glyphs, previous_glyphs, recent_byte_count = {}, recent_glyphs, 0 end
	end

	local function store_glyph(face, pixels_per_em, glyph_key, cached_glyph)
		--: is(cached_glyph, CachedGlyph)
		--: returns()
		local glyphs_by_size = recent_glyphs[face] or {}
		local glyph_by_key = glyphs_by_size[pixels_per_em] or {}
		glyph_by_key[glyph_key] = cached_glyph
		glyphs_by_size[pixels_per_em] = glyph_by_key
		recent_glyphs[face] = glyphs_by_size
		add_byte_count(cached_glyph.byte_count)
	end

	local function draw_glyph(face, glyph_id, pixels_per_em, subpixel_offset, text_color)
		--: is(face, Face)
		--: returns(Image)
		return face.has_color_glyphs and face.harfbuzz_font:find_color_format(glyph_id) and color_glyph_painter.create_color_bitmap(face, glyph_id, pixels_per_em, subpixel_offset, text_color)
			or glyph_rasterizer.create_mask(face, glyph_id, pixels_per_em, subpixel_offset)
	end

	-- Returns the image of a glyph whose origin is at x in device pixels, and the whole pixel that the image's left edge is relative to.
	-- text_color: 0xAARRGGBB.
	local function get_glyph_image(face, glyph_id, pixels_per_em, x, text_color)
		--: is(face, Face); is(glyph_id, Number); is(pixels_per_em, Number); is(x, Number); is(text_color, Number)
		--: returns(Image, Number)
		local whole_x = floor(x)
		local subpixel_position = floor((x - whole_x) * SUBPIXEL_POSITIONS + 0.5)
		if subpixel_position == SUBPIXEL_POSITIONS then
			whole_x, subpixel_position = whole_x + 1, 0
		end
		local glyph_key = glyph_id * SUBPIXEL_POSITIONS + subpixel_position
		local cached_glyph = find_cached_glyph(recent_glyphs, face, pixels_per_em, glyph_key)
		--: is(cached_glyph, Optional(CachedGlyph))
		if not cached_glyph then
			cached_glyph = find_cached_glyph(previous_glyphs, face, pixels_per_em, glyph_key)
			if not cached_glyph then
				local image = draw_glyph(face, glyph_id, pixels_per_em, subpixel_position / SUBPIXEL_POSITIONS, text_color)
				cached_glyph = { image = image, image_by_text_color = image.uses_text_color and { [text_color] = image } or nil, byte_count = get_byte_count(image) }
			end
			store_glyph(face, pixels_per_em, glyph_key, cached_glyph)
		end
		local image_by_text_color = cached_glyph.image_by_text_color
		if not image_by_text_color then return cached_glyph.image, whole_x end
		local image = image_by_text_color[text_color]
		if not image then
			image = draw_glyph(face, glyph_id, pixels_per_em, subpixel_position / SUBPIXEL_POSITIONS, text_color)
			image_by_text_color[text_color] = image
			local byte_count = get_byte_count(image)
			cached_glyph.byte_count = cached_glyph.byte_count + byte_count
			add_byte_count(byte_count)
		end
		return image, whole_x
	end

	-- By distance, for each image. Weak, so the masks are dropped with the image.
	local halo_masks_by_image = weak_map() --: is(halo_masks_by_image, Map(Image, Map(Number, Image)))

	-- Returns a coverage mask that extends about this many device pixels beyond the image with a soft edge, and covers the image too.
	local function get_halo_mask(image, distance)
		--: is(image, Image); is(distance, Number)
		--: returns(Image)
		distance = max(0.75, min(MAX_HALO_DISTANCE, floor(distance * 4 + 0.5) / 4))
		local mask_by_distance = halo_masks_by_image[image] or {}
		local cached_mask = mask_by_distance[distance]
		if cached_mask then return cached_mask end
		local margin, width, height = ceil(distance * 1.5), image.width, image.height
		local alpha, color_pixels = image.alpha, image.color_pixels
		local mask_width, mask_height = width + 2 * margin, height + 2 * margin
		local mask_alpha = memory.Bytes(max(1, mask_width * mask_height))
		if width > 0 and height > 0 then
			local offsets_x, offsets_y, offset_coverages, offset_count = {}, {}, {}, 0 --: is(offsets_x, List(Number)); is(offsets_y, List(Number)); is(offset_coverages, List(Number))
			for y = -margin, margin do for x = -margin, margin do
				local coverage = min(1, 1.5 - sqrt(x * x + y * y) / distance)
				if coverage > 0 then
					offset_count = offset_count + 1
					offsets_x[offset_count], offsets_y[offset_count], offset_coverages[offset_count] = x, y, coverage
				end
			end end
			for y = 0, height - 1 do for x = 0, width - 1 do
				local pixel_alpha = alpha and alpha:get(y * width + x) or color_pixels and floor(color_pixels:get(y * width + x) / 2 ^ 24) or 0
				if pixel_alpha > 0 then
					local center_index = (y + margin) * mask_width + x + margin
					for offset_index = 1, offset_count do
						local mask_index = center_index + (offsets_y[offset_index] or 0) * mask_width + (offsets_x[offset_index] or 0)
						local coverage = floor(pixel_alpha * (offset_coverages[offset_index] or 0))
						if coverage > mask_alpha:get(mask_index) then mask_alpha:set(mask_index, coverage) end
					end
				end
			end end
		end
		local halo_mask = { width = mask_width, height = mask_height, left = image.left - margin, top = image.top + margin, alpha = mask_alpha } --: is(halo_mask, Image)
		mask_by_distance[distance] = halo_mask
		halo_masks_by_image[image] = mask_by_distance
		return halo_mask
	end

	return { get_glyph_image = get_glyph_image, get_halo_mask = get_halo_mask }
end
