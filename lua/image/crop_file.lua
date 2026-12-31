-- Makes a file from a crop of an image (docs/metadata.md, "Pixels"): of a JPEG another JPEG, of which only the blocks that need it are re-encoded, and otherwise a PNG with the pixels as they are in the file, with their
-- bit depth and color profile.
--
--   crop_file.new({ memory, reading, now_ms, wake, quality, write }) -> Cropping. write: a image.image_encoder, for the other formats; nil: there are none. reading: image.metadata.image_metadata's. quality() -> 1 to 100 for a JPEG that is re-encoded as a whole, or nil: as the file has it
--   look(bytes) -> a Jpeg, or nil if this isn't one, or not one whose blocks can be copied
--   is_jpeg(bytes)
--   grid(picture, jpeg) -> x, y: where an area can begin and end so that blocks are copied and nothing outside of it is: each a Step (image.orientation). The edges of the picture are always possible
--   crop(wanted, told): told(new), or told(nil, why). It never blocks for long
--     Wanted: picture: that of `bytes`, which stays open until then. crop_rectangle: as it's seen. output_format: "png"; "jpeg": transparent areas become white; or "webp", "avif" or "gif", if formats() has it: WebP and GIF keep all frames of an animation. nil: a JPEG stays one, and anything else becomes a PNG. quality: for a JPEG or one of these that isn't as the file or as the usual one; nil: blocks are copied where they can be. is_bare: without any metadata, and without any pixel that can't be seen. over: drawn over it, or nil
--     Over: over(area) -> the pixels to put over this area of the picture, one for each of its own: premultiplied 0xAARRGGBB in sRGB
--       Quality: step: "closest", "smaller" or "smallest", or "exact" for WebP. most_bytes: the largest that the file may be; told(nil, why) if none of it is that small. number: the format's own
--         quality as the format's usual encoders have it: 1 to 100 for JPEG, 0 to 100 for WebP and AVIF
--     part_dimensions: how wide and high the part gets (image.resizing), or nil: as it is. Then no block of a JPEG is copied; `over` is resized with it. told(nil, why) if it can't be so
--   formats() -> the other formats that can be written now
--     new: bytes; format: "png", "jpeg" or another output_format. data_loss_message: what the new file doesn't have, for the user, or nil
local colors = require("image.colors")
local cropping = require("image.metadata.cropping")
local turned = require("image.orientation")
local icc = require("image.metadata.icc")
local in_png = require("image.metadata.in_png")
local jpeg_agains = require("image.jpeg_again")
local jpeg_crops = require("image.jpeg_crop")
local jpeg_writing = require("image.jpeg_writing")
local memories = require("bind.memory")
local pictures = require("image.image")
local png_file = require("draw.png_file")
local png_rows = require("draw.png_rows")
local readings = require("image.metadata.image_metadata")
local resizeds = require("image.resized")
local resizing = require("image.resizing")
local tiffs = require("image.metadata.tiff")
local writing = require("image.image_encoder")

local M = {}

local ceil, floor, max, min = math.ceil, math.floor, math.max, math.min

-- The pixels that are read at once, and for how long this calculates until the program can do something else (ms).
local BAND, SLICE = 2 ^ 21, 4
-- The tag of TIFF that says which colors it has, and its value for CMYK (6.0, section 16).
local PHOTOMETRIC, SEPARATED = 262, 5
-- The bytes of a color profile in one segment of a JPEG: 65533 without the 14 that say what it is.
local ICC_PIECE = 65519
-- What the steps of quality are for this encoder: the number that scales the usual tables (1 to 100).
local STEPS = { closest = 97, smaller = 75, smallest = 50 } --: is(STEPS, Map(String, Number))
-- The same for the encoders of image.image_encoder, whose numbers go from 0 to 100, and 101 is exact. usual: without a step. is_moving: it can be an animation.
--: Other = { name = String, steps = Map(String, Number), usual = Number, is_moving = Boolean, has_alpha = Boolean, keeps = Boolean }
local OTHERS = {
	webp = { name = "WebP", steps = { closest = 95, smaller = 60, smallest = 40, exact = 101 }, usual = 80, is_moving = true, has_alpha = true, keeps = true },
	avif = { name = "AVIF", steps = { closest = 85, smaller = 45, smallest = 30 }, usual = 60, is_moving = false, has_alpha = true, keeps = true },
	gif = { name = "GIF", steps = {}, usual = 100, is_moving = true, has_alpha = true, keeps = false },
} --: is(OTHERS, Map(String, Other))
-- How hard the encoders try, from 0 to 10: each one's own middle.
local EFFORT = 5

--: Options = { memory = memories.Memory, metadata_reader = readings.MetadataReader, now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Number }, {}), quality = Function({}, { Optional(Number) }), write = Optional(writing.Writing) }
--: RenderOverlay = Function({ pictures.ImageRectangle }, { memories.UInt32s })
--: Quality = { quality_preset = Optional(String), most_bytes = Optional(Number), number = Optional(Number) }
--: Wanted = { part_dimensions = Optional(resizing.WantedDimensions), picture = pictures.Picture, bytes = String, crop_rectangle = pictures.ImageRectangle, output_format = Optional(String), quality = Optional(Quality), should_remove_hidden_data = Boolean, render_overlay = Optional(RenderOverlay) }
-- parsed_jpeg: nil if the file isn't a JPEG whose blocks can be copied, and if the part is resized.
-- resized_part: what is encoded, if it has other dimensions than in the picture. The request's crop_rectangle is all of it then.
--: CropJob = { crop_request = Wanted, encoded_format = String, parsed_jpeg = Optional(jpeg_crops.Jpeg), resized_part = Optional(resizeds.ResizedPart) }
--: New = { bytes = String, format = String, data_loss_message = Optional(String) }
--: Told = Function({ Optional(New), Optional(String) }, {})
--: Cropping = { parse_jpeg = Function({ String }, { Optional(jpeg_crops.Jpeg) }), grid = Function({ pictures.Picture, jpeg_crops.Jpeg }, { turned.Step, turned.Step }), is_jpeg = Function({ String }, { Boolean }), formats = Function({}, { List(String) }), crop = Function({ Wanted, Told }, {}) }

-- How large the parts are that something has where one color is put over another. Neither color is premultiplied.
local function mix(under_alpha, alpha)
	--: is(under_alpha, Number); is(alpha, Number)
	--: returns(Number, Number)
	local out = alpha + under_alpha * (1 - alpha)
	return out, out > 0 and alpha / out or 0
end
-- Puts what is drawn over a color of the picture: its red, green, blue and alpha, each from 0 to `most`.
--: Paint = Function({ Number, Number, Number, Number, Number, Number }, { Number, Number, Number, Number })
local function painter(map)
	--: is(map, Optional(colors.Change))
	--: returns(Paint)
	local known = {} --: is(known, Map(Number, List(Number)))
	-- A color of the drawing, in those of the picture.
	local function color_of(r, g, b)
		--: is(r, Number); is(g, Number); is(b, Number)
		--: returns(List(Number))
		local key = r * 65536 + g * 256 + b
		local found = known[key]
		if not found then
			if map then found = { colors.profile_rgb_from_srgb(map, key) } else found = { r / 255, g / 255, b / 255 } end
			known[key] = found
		end
		return found
	end
	-- now: premultiplied, and not transparent.
	return function(now, r, g, b, under, most)
		local alpha = floor(now / 2 ^ 24)
		local whole, share = mix(under / most, alpha / 255)
		local its = color_of(min(255, floor(floor(now / 65536) % 256 * 255 / alpha + 0.5)), min(255, floor(floor(now / 256) % 256 * 255 / alpha + 0.5)), min(255, floor(now % 256 * 255 / alpha + 0.5)))
		return r + ((its[1] or 0) * most - r) * share, g + ((its[2] or 0) * most - g) * share, b + ((its[3] or 0) * most - b) * share, whole * most
	end
end

local function is_jpeg(bytes)
	--: is(bytes, String)
	--: returns(Boolean)
	return bytes:sub(1, 3) == "\255\216\255"
end

-- Whoever wanted the file can have closed the picture between two parts of it.
local function read_from(source, wanted, callback)
	--: is(source, CropJob); is(wanted, pictures.ImageReadOptions); is(callback, pictures.ImageReadCallback)
	--: returns()
	local picture, resized = source.crop_request.picture, source.resized_part
	if picture.is_closed then return callback(nil, "the image is closed") end
	if resized then return resized.read_resized(wanted, callback) end
	picture:read(wanted, callback)
end

function M.new(o)
	--: is(o, Options)
	--: returns(Cropping)
	local jpegs, agains, written, new_rows = jpeg_crops(o.memory), jpeg_agains(o.memory), jpeg_writing(o.memory), png_rows(o.memory)
	-- Runs f a few ms at a time.
	local function run(f, callback)
		--: is(f, Function({ Function({}, {}) }, {})); is(callback, Function({ Optional(String) }, {}))
		--: returns()
		local go_on = create_step_function(f)
		local function some()
			local until_, is_over = o.now_ms() + SLICE, false
			local ok, error_message = pcall(function()
				repeat is_over = go_on() until is_over or o.now_ms() >= until_
			end)
			if not ok then return callback(error_message) end
			if is_over then callback(nil) else o.schedule(some, 0) end
		end
		some()
	end

	local function grid(picture, jpeg)
		--: is(picture, pictures.Picture); is(jpeg, jpeg_crops.Jpeg)
		--: returns(turned.Step, turned.Step)
		return turned.grid(picture.exif_orientation, jpeg.width, jpeg.height, jpeg.step_x, jpeg.step_y)
	end
	-- Calls each(image, pause) for the part, some rows at a time.
	local function bands(source, part, is_deep, each, callback)
		--: is(source, CropJob); is(part, pictures.ImageRectangle); is(is_deep, Boolean); is(each, Function({ pictures.Image, Function({}, {}) }, {})); is(callback, Function({ Optional(String) }, {}))
		--: returns()
		local rows = max(1, floor(BAND / part.width))
		local function band(y)
			--: is(y, Number)
			--: returns()
			if y >= part.height then return callback(nil) end
			local high = min(rows, part.height - y)
			local its = { x = part.x, y = part.y + y, width = part.width, height = high } --: is(its, pictures.ImageRectangle)
			local wanted = { crop_rectangle = its, output_size = { width = part.width, height = high }, should_keep_stored_colors = true, should_read_16_bit_channels = is_deep } --: is(wanted, pictures.ImageReadOptions)
			read_from(source, wanted, function(image, error_message)
				if not image then return callback(error_message or "the image can't be read") end
				run(function(pause) each(image, pause) end, function(trouble)
					if trouble then callback(trouble) else band(y + high) end
				end)
			end)
		end
		band(0)
	end

	local function is_cmyk(job)
		--: is(job, CropJob)
		--: returns(Boolean)
		local jpeg, bytes = job.parsed_jpeg, job.crop_request.bytes
		if jpeg then return #jpeg.components == 4 end
		local worked, kind = pcall(function()
			local tiff = tiffs.parse_tiff(bytes, true)
			local tag = tiffs.find_tag(tiff, "Image", PHOTOMETRIC)
			return tag and tiffs.read_numbers(tiff, tag)[1] or 0
		end)
		if not worked then kind = nil end
		return kind == SEPARATED
	end
	-- What says how the values of the pixels are meant.
	local function colors_of(job)
		--: is(job, CropJob)
		--: returns(List(png_file.Chunk), List(String), Boolean)
		local wanted = job.crop_request
		local picture, chunks, lost = wanted.picture, {}, {} --: is(chunks, List(png_file.Chunk)); is(lost, List(String))
		if picture.frame_count > 1 then lost[1] = "Only the first frame of the animation is kept." end
		if is_cmyk(job) then lost[#lost + 1] = "CMYK colors are converted to RGB." end
		if picture.bits_per_channel > 16 then lost[#lost + 1] = "Color depth is reduced to 16 bits per channel." end
		if wanted.bytes:sub(1, 8) == in_png.SIGNATURE then return in_png.list_color_and_density_chunks(wanted.bytes), lost, picture.is_grayscale end
		local profile, numbers = picture.icc_profile_bytes, picture.cicp_color_codes
		local space = profile and icc.get_color_space(profile) or ""
		if profile and (space == "RGB" or space == "GRAY") then chunks[1] = icc.create_png_profile_chunk(profile)

		elseif numbers then
			-- 11.3.2.6: also that it isn't YCbCr, and uses the full range.
			local primaries, curve = numbers:match("^(%d+) (%d+)$")
			chunks[1] = { chunk_type = "cICP", data = string.char((tonumber(primaries) or 1) % 256, (tonumber(curve) or 13) % 256, 0, 1) }
		end
		-- A profile for gray is only valid for a picture that has nothing else, and one for colors only for those.
		return chunks, lost, space == "GRAY" or picture.is_grayscale and space ~= "RGB"
	end

	local function doubt_of(picture)
		--: is(picture, pictures.Picture)
		--: returns(Optional(String))
		if not picture.cicp_color_codes or picture.cicp_color_codes == "1 13" or picture.icc_profile_bytes then return nil end
		return "Drawn colors can look different: the image's color space isn't sRGB."
	end

	local function as_png(job, read, callback)
		--: is(job, CropJob); is(read, Optional(readings.ImageMetadata)); is(callback, Told)
		--: returns()
		local wanted = job.crop_request
		local picture, part = wanted.picture, wanted.crop_rectangle
		local chunks, lost, is_gray = colors_of(job)
		local is_deep, has_color, over = picture.bits_per_channel > 8, false, wanted.render_overlay
		local profile = picture.icc_profile_bytes
		local map = over and profile and colors.colors(profile, o.memory) or nil
		if over then
			-- What is drawn can have any color, and a profile for gray is only valid for a picture that has none.
			if is_gray then
				local left = {} --: is(left, List(png_file.Chunk))
				for _, chunk in ipairs(chunks) do if chunk.chunk_type == "pHYs" then left[#left + 1] = chunk end end
				if #left < #chunks then lost[#lost + 1] = "The grayscale color profile is removed." end
				chunks, is_gray, map = left, false, nil
			end
			lost[#lost + 1] = doubt_of(picture)
		end
		for _, chunk in ipairs(chunks) do has_color = has_color or chunk.chunk_type ~= "pHYs" end
		if read then
			local parts, said = cropping.filter_for_cropped_image(read, part.width, part.height, nil)
			for _, chunk in ipairs(cropping.png_chunks_from_parts(parts)) do chunks[#chunks + 1] = chunk end
			if said then lost[#lost + 1] = said end
		end
		local function write(has_alpha)
			--: is(has_alpha, Boolean)
			--: returns()
			local rows = new_rows({ w = part.width, h = part.height, bits = is_deep and 16 or 8, is_gray = is_gray, has_alpha = has_alpha, chunks = chunks, has_color = has_color })
			local top, paint = 0, painter(map)
			bands(job, part, is_deep, function(image, pause)
				local deep, px, drawn = image.rgba16_pixels, image.px, over and over({ x = part.x, y = part.y + top, width = image.w, height = image.h }) or nil
				top = top + image.h
				local width = image.w
				local function read(y, row)
					--: is(y, Number); is(row, memories.Int32s)
					if deep then
						for i = 0, width * 4 - 1 do row:set(i, deep:get(y * width * 4 + i)) end
						return
					end
					for x = 0, width - 1 do
						local value = px:get(y * width + x)
						row:set(x * 4, floor(value / 65536) % 256)
						row:set(x * 4 + 1, floor(value / 256) % 256)
						row:set(x * 4 + 2, value % 256)
						row:set(x * 4 + 3, floor(value / 2 ^ 24))
					end
				end
				--: is(read, png_rows.PixelRowReader)
				if not drawn then return rows.write_rows(read, image.h, pause) end
				local most, own = deep and 65535 or 255, drawn --: is(own, memories.UInt32s)
				local function read_mixed(y, row)
					--: is(y, Number); is(row, memories.Int32s)
					read(y, row)
					for x = 0, width - 1 do
						local now = own:get(y * width + x)
						if now >= 2 ^ 24 then
							local offset = x * 4
							local r, g, b, a = paint(now, row:get(offset), row:get(offset + 1), row:get(offset + 2), has_alpha and row:get(offset + 3) or most, most)
							row:set(offset, floor(r + 0.5))
							row:set(offset + 1, floor(g + 0.5))
							row:set(offset + 2, floor(b + 0.5))
							row:set(offset + 3, floor(a + 0.5))
						end
					end
				end
				--: is(read_mixed, png_rows.PixelRowReader)
				rows.write_rows(read_mixed, image.h, pause)
			end, function(error_message)
				if error_message then return callback(nil, error_message) end
				callback({ bytes = rows.finish(), format = "png", data_loss_message = #lost > 0 and table.concat(lost, "\n") or nil })
			end)
		end
		if not picture.has_alpha then return write(false) end
		-- Many files can have transparent pixels, but don't.
		local is_opaque = true
		bands(job, part, is_deep, function(image, pause)
			local deep, px, most = image.rgba16_pixels, image.px, is_deep and 65535 or 255
			for i = 0, image.w * image.h - 1 do
				if (deep and deep:get(i * 4 + 3) or floor(px:get(i) / 2 ^ 24)) < most then
					is_opaque = false
					return
				end
				if i % 65536 == 65535 then pause() end
			end
		end, function(error_message)
			if error_message then callback(nil, error_message) else write(not is_opaque) end
		end)
	end

	-- number: all of it is encoded with this quality; nil: as the file is, and blocks are copied where they can be.
	local function as_jpeg(job, read, callback, number)
		--: is(job, CropJob); is(read, Optional(readings.ImageMetadata)); is(callback, Told); is(number, Optional(Number))
		--: returns()
		local wanted = job.crop_request
		local picture, jpeg, over, way = wanted.picture, job.parsed_jpeg, wanted.render_overlay, job.resized_part and 1 or wanted.picture.exif_orientation
		local resized = job.resized_part
		local seen_width, seen_height = resized and resized.resize_plan.result_width or picture.width, resized and resized.resize_plan.result_height or picture.height
		local header = jpeg or not resized and jpegs.describe(wanted.bytes) or nil
		local w, h = header and header.width or way > 4 and seen_height or seen_width, header and header.height or way > 4 and seen_width or seen_height
		local area, count = turned.as_stored(way, w, h, wanted.crop_rectangle), header and #header.components or picture.is_grayscale and 1 or 3
		local profile, lost, head = picture.icc_profile_bytes, {}, "" --: is(lost, List(String))
		local space = profile and icc.get_color_space(profile) or ""
		-- What is drawn can have any color, and only one or three components can.
		local has_new_colors = over ~= nil and count == 1
		-- Only a file that isn't a JPEG can have transparent pixels.
		local has_alpha, is_clear = picture.has_alpha and not header, false
		if over then lost[1] = doubt_of(picture) end
		if not header then
			if picture.frame_count > 1 then lost[#lost + 1] = "Only the first frame of the animation is kept." end
			if picture.bits_per_channel > 8 then lost[#lost + 1] = "Color depth is reduced to 8 bits per channel." end
			if picture.cicp_color_codes and picture.cicp_color_codes ~= "1 13" then lost[#lost + 1] = "Colors can look different: the color space isn't sRGB and has no profile to embed." end
		end
		if read then
			local parts, said = cropping.filter_for_cropped_image(read, area.width, area.height, way)
			head = cropping.jpeg_segments_from_parts(parts)
			if said then lost[#lost + 1] = said end
		elseif way ~= 1 then head = cropping.jpeg_segments_from_parts({ cropping.create_orientation_part(way) }) end
		local paint = painter(over and profile and space ~= "GRAY" and colors.colors(profile, o.memory) or nil)

		-- Encodes the blocks for which is_wanted(x, y, drawn) says so, by rows: x, y: which blocks, counted from the beginning of the area. drawn: whether something is drawn there. each(x, y): they are in `out` from to() on now
		local function encode(form, is_wanted, out, to, each, done)
			--: is(form, jpeg_agains.Form); is(is_wanted, Function({ Number, Number, Boolean }, { Boolean })); is(out, Function({}, { memories.Int16s })); is(to, Function({}, { Number })); is(each, Function({ Number, Number }, {})); is(done, Function({ Optional(String) }, {}))
			--: returns()
			local step_x, step_y, is_deep = form.step_x, form.step_y, picture.bits_per_channel > 8
			local across, rows = ceil(area.width / step_x), max(1, floor(BAND / area.width / step_y)) * step_y
			local function band(top)
				--: is(top, Number)
				--: returns()
				if top >= area.height then return done(nil) end
				local high = min(rows, area.height - top)
				local seen = turned.as_seen(way, w, h, { x = area.x, y = area.y + top, width = area.width, height = high })
				local its = { x = seen.x, y = seen.y, width = seen.width, height = seen.height } --: is(its, pictures.ImageRectangle)
				local first, right, down = turned.spread(way, area.width, high)
				local drawn = over and over(its)
				local list = {} --: is(list, List(Number))
				run(function(pause)
					for y = 0, ceil(high / step_y) - 1 do
						for x = 0, across - 1 do
							local has_drawn = false
							if drawn then
								for v = y * step_y, min(high, (y + 1) * step_y) - 1 do
									for u = x * step_x, min(area.width, (x + 1) * step_x) - 1 do has_drawn = has_drawn or drawn:get(first + u * right + v * down) >= 2 ^ 24 end
								end
							end
							if is_wanted(x, top / step_y + y, has_drawn) then list[#list + 1] = y * across + x end
						end
						pause()
					end
				end, function(error_message)
					if error_message then return done(error_message) end
					if #list == 0 then return band(top + high) end
					local request = { crop_rectangle = its, output_size = { width = its.width, height = its.height }, should_keep_stored_colors = true, should_read_16_bit_channels = is_deep } --: is(request, pictures.ImageReadOptions)
					read_from(job, request, function(image, why)
						if not image then return done(why or "the image can't be read") end
						local deep, px = image.rgba16_pixels, image.px
						local from = deep and 65535 or 255
						local scale = form.most / from
						local function pixel(x, y)
							--: is(x, Number); is(y, Number)
							local offset = first + x * right + y * down
							local value = deep and 0 or px:get(offset)
							local r, g, b = floor(value / 65536) % 256, floor(value / 256) % 256, value % 256
							if deep then r, g, b = deep:get(offset * 4), deep:get(offset * 4 + 1), deep:get(offset * 4 + 2) end
							if has_alpha then
								local alpha = deep and deep:get(offset * 4 + 3) or floor(value / 2 ^ 24)
								if alpha < from then
									-- Over white, with the values as they are stored, as other programs do.
									local share = alpha / from
									r, g, b, is_clear = from + (r - from) * share, from + (g - from) * share, from + (b - from) * share, true
								end
							end
							local now = drawn and drawn:get(offset) or 0
							if now >= 2 ^ 24 then r, g, b = paint(now, r, g, b, from, from) end
							return r * scale, g * scale, b * scale
						end
						--: is(pixel, jpeg_agains.Pixel)
						run(function(pause)
							for i, one in ipairs(list) do
								local x = one % across
								local y = (one - x) / across
								agains.group(form, pixel, x * step_x, y * step_y, area.width, high, out(), to())
								each(x, top / step_y + y)
								if i % 16 == 0 then pause() end
							end
						end, function(later)
							if later then done(later) else band(top + high) end
						end)
					end)
				end)
			end
			band(0)
		end

		local function finish(bytes)
			--: is(bytes, String)
			--: returns()
			if is_clear then lost[#lost + 1] = "Transparent areas become white." end
			callback({ bytes = bytes, format = "jpeg", data_loss_message = #lost > 0 and table.concat(lost, "\n") or nil })
		end
		local function all_again()
			local keeps_profile = profile ~= nil and (count == 1 and not has_new_colors or count == 3 and space ~= "GRAY")
			if count == 4 then lost[#lost + 1] = "CMYK colors are converted to RGB." elseif has_new_colors and profile then lost[#lost + 1] = "The grayscale color profile is removed." end
			local form = agains.like(header, { is_gray = picture.is_grayscale, has_new_colors = has_new_colors, quality = number or o.quality() })
			local components, step_x, step_y, values, sink, replay = form.components, form.step_x, form.step_y, o.memory.Int16s(form.size), written.recorder()
			local add = written.blocks(sink, form.bits)
			encode(form, function() return true end, function() return values end, function() return 0 end, function(x, y)
				local from = 0
				for i, component in ipairs(components) do
					local width, tall = ceil(ceil(area.width * component.across * 8 / step_x) / 8), ceil(ceil(area.height * component.down * 8 / step_y) / 8)
					for v = 0, component.down - 1 do
						for u = 0, component.across - 1 do
							add(i, x * component.across + u < width and y * component.down + v < tall and values or nil, from)
							from = from + 64
						end
					end
				end
			end, function(error_message)
				if error_message then return callback(nil, error_message) end
				local density, marks = "", ""
				if header then density, marks = written.kept(header, form.keeps_adobe, keeps_profile)
				elseif profile and keeps_profile then
					-- ICC.1:2010, B.4: in pieces that fit a segment, each with its number and how many there are.
					local many = ceil(#profile / ICC_PIECE)
					if many > 255 then lost[#lost + 1] = "The color profile is removed: it's too large for JPEG." else
						for i = 1, many do
							local data = "ICC_PROFILE\0" .. string.char(i, many) .. profile:sub((i - 1) * ICC_PIECE + 1, i * ICC_PIECE)
							marks = marks .. "\255\226" .. string.char(floor((#data + 2) / 256), (#data + 2) % 256) .. data
						end
					end
				end
				local bytes = ""
				run(function(pause)
					bytes = written.file({ width = area.width, height = area.height, bits = form.bits, components = components, quantizers = form.quantizers, density = density, head = head, colors = marks }, replay, pause)
				end, function(trouble)
					if trouble then callback(nil, trouble) else finish(bytes) end
				end)
			end)
		end
		if number or not jpeg or area.x % jpeg.step_x > 0 or area.y % jpeg.step_y > 0 then return all_again() end
		local hidden = jpegs.hidden(jpeg, area)
		local clears = hidden > 0 and wanted.should_remove_hidden_data
		if (over or clears) and (has_new_colors or count ~= 1 and count ~= 3) then return all_again() end

		-- The rest of the blocks is copied.
		local function some_again(form, is_wanted)
			--: is(form, Optional(jpeg_agains.Form)); is(is_wanted, Function({ Number, Number, Boolean }, { Boolean }))
			--: returns()
			local size, room = form and form.size or 64, 1
			local values, groups, across = o.memory.Int16s(size), {}, ceil(area.width / jpeg.step_x) --: is(groups, List(Number))
			local function copy(error_message)
				--: is(error_message, Optional(String))
				--: returns()
				if error_message then return callback(nil, error_message) end
				local bytes = ""
				run(function(pause)
					bytes = jpegs.crop(jpeg, area, head, pause, { groups = groups, values = values, size = size })
				end, function(trouble)
					-- FFmpeg shows what it can of a damaged file.
					if trouble then return all_again() end
					if hidden > 0 and not wanted.should_remove_hidden_data then lost[#lost + 1] = ("Up to %d px outside the crop remain in the file."):format(hidden) end
					finish(bytes)
				end)
			end
			if not form then return copy(nil) end
			encode(form, is_wanted, function() return values end, function() return #groups * size end, function(x, y)
				groups[#groups + 1] = y * across + x
				if #groups == room then
					local more = o.memory.Int16s(room * 2 * size)
					more:copy(0, values, 0, room * size)
					values, room = more, room * 2
				end
			end, copy)
		end
		if not over and not clears then return some_again(nil, function() return false end) end
		local last_x, last_y = ceil(area.width / jpeg.step_x) - 1, ceil(area.height / jpeg.step_y) - 1
		-- Blocks that also have hidden pixels are made of what is seen of them.
		some_again(agains.like(jpeg, { is_gray = picture.is_grayscale, has_new_colors = false, quality = nil }), function(x, y, has_drawn) return has_drawn or clears and (x == last_x or y == last_y) end)
	end

	-- In another format, with the encoders of o.write. number: its quality; nil: the usual one.
	local function as_other(job, read, callback, number)
		--: is(job, CropJob); is(read, Optional(readings.ImageMetadata)); is(callback, Told); is(number, Optional(Number))
		--: returns()
		local wanted = job.crop_request
		local picture, part, over, write, format = wanted.picture, wanted.crop_rectangle, wanted.render_overlay, o.write, job.encoded_format
		local other = OTHERS[format]
		if not write or not other then return callback(nil, "this format can't be written here") end
		local lost, profile, exif, xmp = {}, picture.icc_profile_bytes, nil, nil --: is(lost, List(String)); is(exif, Optional(String)); is(xmp, Optional(String))
		local count = other.is_moving and picture.frame_count or 1
		if picture.frame_count > count then lost[#lost + 1] = "Only the first frame of the animation is kept." end
		if is_cmyk(job) then lost[#lost + 1] = "CMYK colors are converted to RGB." end
		if picture.bits_per_channel > 8 then lost[#lost + 1] = "Color depth is reduced to 8 bits per channel." end
		if format == "gif" then lost[#lost + 1] = "GIF frames have at most 256 colors and no partial transparency." end
		if picture.cicp_color_codes and picture.cicp_color_codes ~= "1 13" then lost[#lost + 1] = "Colors can look different: the color space isn't sRGB and has no profile to embed." end
		if profile and not other.keeps then
			lost[#lost + 1] = "Colors can look different: " .. other.name .. " can't store the color profile."
			profile = nil
		elseif profile and icc.get_color_space(profile) == "GRAY" then
			-- The pixels are written with three colors.
			lost[#lost + 1] = "The grayscale color profile is removed."
			profile = nil
		end
		if over then lost[#lost + 1] = doubt_of(picture) end
		if read then
			local parts, said = cropping.filter_for_cropped_image(read, part.width, part.height, nil)
			local left = false
			for _, one in ipairs(parts) do
				if one.block_type == "exif" and other.keeps then exif = one.bytes elseif one.block_type == "xmp" and other.keeps then xmp = one.bytes else left = true end
			end
			if said then lost[#lost + 1] = said end
			if left then lost[#lost + 1] = other.keeps and "Comments and IPTC data are removed: " .. other.name .. " can't store them." or "Metadata is removed: " .. other.name .. " can't store it." end
		end
		local encoding, error_message = write.begin({ format = format, width = part.width, height = part.height, quality = number or other.usual, effort = EFFORT, loops = 0, icc = profile, exif = exif, xmp = xmp })
		if not encoding then return callback(nil, error_message) end
		local paint, lengths = painter(over and profile and colors.colors(profile, o.memory) or nil), picture.frame_durations_seconds
		local pixels, rows = o.memory.Bytes(part.width * part.height * 4), max(1, floor(BAND / part.width))
		local function fail(trouble)
			--: is(trouble, Optional(String))
			--: returns()
			encoding.drop()
			callback(nil, trouble or "the image can't be read")
		end
		local function image(number_)
			--: is(number_, Number)
			--: returns()
			if number_ == count then
				encoding.finish(function(bytes, trouble)
					if not bytes then return callback(nil, trouble) end
					callback({ bytes = bytes, format = format, data_loss_message = #lost > 0 and table.concat(lost, "\n") or nil })
				end)
				return
			end
			local function band(y)
				--: is(y, Number)
				--: returns()
				if y >= part.height then
					local added, trouble = encoding.add(pixels, (lengths and lengths[number_ + 1] or 0) * 1000)
					if not added then return fail(trouble) end
					return image(number_ + 1)
				end
				local high = min(rows, part.height - y)
				local its = { x = part.x, y = part.y + y, width = part.width, height = high } --: is(its, pictures.ImageRectangle)
				local request = { frame_number = number_, crop_rectangle = its, output_size = { width = part.width, height = high }, should_keep_stored_colors = true } --: is(request, pictures.ImageReadOptions)
				read_from(job, request, function(got, trouble)
					if not got then return fail(trouble) end
					local px, drawn, offset = got.px, over and over(its) or nil, y * part.width * 4
					run(function(pause)
						for i = 0, got.w * got.h - 1 do
							local value = px:get(i)
							local r, g, b, a = floor(value / 65536) % 256, floor(value / 256) % 256, value % 256, floor(value / 2 ^ 24)
							local now = drawn and drawn:get(i) or 0
							if now >= 2 ^ 24 then
								r, g, b, a = paint(now, r, g, b, picture.has_alpha and a or 255, 255)
								r, g, b, a = floor(r + 0.5), floor(g + 0.5), floor(b + 0.5), floor(a + 0.5)
							end
							pixels:set(offset + i * 4, r)
							pixels:set(offset + i * 4 + 1, g)
							pixels:set(offset + i * 4 + 2, b)
							pixels:set(offset + i * 4 + 3, picture.has_alpha and a or 255)
							if i % 65536 == 65535 then pause() end
						end
					end, function(later)
						if later then fail(later) else band(y + high) end
					end)
				end)
			end
			band(0)
		end
		image(0)
	end

	-- The closest one that isn't larger than this: as it would be anyway if that fits, and otherwise by halving the range of qualities, which takes 7 more.
	-- encode(number, told): makes it with this quality, from low to high; nil: as it would be anyway.
	local function at_most(encode, low, high, name, most, callback)
		--: is(encode, Function({ Optional(Number), Told }, {})); is(low, Number); is(high, Number); is(name, String); is(most, Number); is(callback, Told)
		--: returns()
		local best, smallest = nil, nil --: is(best, Optional(New)); is(smallest, Optional(Number))
		local function try()
			--: returns()
			if low > high then
				if best then return callback(best) end
				return callback(nil, ("no %s is that small: the smallest is %d bytes"):format(name, smallest or 0))
			end
			local middle = floor((low + high) / 2)
			encode(middle, function(new, error_message)
				if not new then return callback(nil, error_message) end
				if #new.bytes <= most then best, low = new, middle + 1 else
					high = middle - 1
					smallest = min(smallest or #new.bytes, #new.bytes)
				end
				try()
			end)
		end
		encode(nil, function(new, error_message)
			if not new then return callback(nil, error_message) end
			if #new.bytes <= most then callback(new) else try() end
		end)
	end

	-- The same with another picture, if it's to have other dimensions; or nil and why it can't have them.
	local function resized(job, callback)
		--: is(job, CropJob); is(callback, Told)
		--: returns(Optional(CropJob), Told, Optional(String))
		local wanted = job.crop_request
		local dimensions, part, picture, over = wanted.part_dimensions, wanted.crop_rectangle, wanted.picture, wanted.render_overlay
		if not dimensions then return job, callback, nil end
		local plan, error_message = resizing.plan(dimensions, part.width, part.height)
		if not plan then return nil, callback, error_message end
		if not resizing.is_changed(plan, part.width, part.height) then return job, callback, nil end
		local tools = { pixel_memory = o.memory, run_in_slices = run } --: is(tools, resizeds.ResizingTools)
		local new_over = nil --: is(new_over, Optional(RenderOverlay))
		if over then
			local all = resizeds.resize_overlay(tools, over, part, plan)
			new_over = function(area) return all(area) end
		end
		local new_request = { part_dimensions = nil, picture = picture, bytes = wanted.bytes, crop_rectangle = { x = 0, y = 0, width = plan.result_width, height = plan.result_height }, output_format = job.encoded_format,
			quality = wanted.quality, should_remove_hidden_data = wanted.should_remove_hidden_data, render_overlay = new_over } --: is(new_request, Wanted)
		local new = { crop_request = new_request, encoded_format = job.encoded_format, parsed_jpeg = nil, resized_part = resizeds.new(tools, picture, part, plan) } --: is(new, CropJob)
		-- The JPEG that it becomes doesn't know what the original was.
		if job.encoded_format ~= "jpeg" or not is_cmyk(job) then return new, callback, nil end
		return new, function(made, trouble)
			if made then made.data_loss_message = "CMYK colors are converted to RGB." .. (made.data_loss_message and "\n" .. made.data_loss_message or "") end
			callback(made, trouble)
		end, nil
	end

	local function crop(wanted, callback)
		--: is(wanted, Wanted); is(callback, Told)
		--: returns()
		local encoded_format = wanted.output_format or is_jpeg(wanted.bytes) and "jpeg" or "png"
		if encoded_format ~= "png" and encoded_format ~= "jpeg" and not OTHERS[encoded_format] then return callback(nil, "this format can't be written here") end
		local unresized_job = { crop_request = wanted, encoded_format = encoded_format, parsed_jpeg = jpegs.look(wanted.bytes), resized_part = nil } --: is(unresized_job, CropJob)
		local new, told, problem = resized(unresized_job, callback)
		if not new then return callback(nil, problem) end
		local job = new
		local function go(read)
			--: is(read, Optional(readings.ImageMetadata))
			--: returns()
			local quality, other = wanted.quality, OTHERS[job.encoded_format]
			local most, step = quality and quality.most_bytes, quality and quality.quality_preset or ""
			local number = quality and quality.number
			if number then number = max(other and 0 or 1, min(100, floor(number + 0.5))) end
			if other then
				if most then return at_most(function(number_, told_) as_other(job, read, told_, number_) end, 0, 100, other.name, most, told) end
				return as_other(job, read, told, next(other.steps) and number or other.steps[step])
			end
			if job.encoded_format == "png" then return as_png(job, read, told) end
			if most then at_most(function(number, told_) as_jpeg(job, read, told_, number) end, 1, 100, "JPEG", most, told) else as_jpeg(job, read, told, number or STEPS[step]) end
		end
		if wanted.should_remove_hidden_data then go(nil) else o.metadata_reader.read_metadata(wanted.bytes, go) end
	end
	local function formats()
		--: returns(List(String))
		local out, write = {}, o.write --: is(out, List(String))
		for _, name in ipairs({ "webp", "avif", "gif" }) do if write and write.has(name) then out[#out + 1] = name end end
		return out
	end
	return { parse_jpeg = jpegs.look, grid = grid, is_jpeg = is_jpeg, formats = formats, crop = crop }
end

return M
