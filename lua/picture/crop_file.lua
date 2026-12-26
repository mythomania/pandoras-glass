-- Makes a file of a part of a picture, without losing any of its quality (docs/metadata.md, "Pixels"): a JPEG whose blocks are copied if the area allows it, and otherwise a PNG with the pixels as they are in
-- the file, with their bit depth and color profile.
--
--   crop_file.new({ memory, reading, now_ms, wake }) -> Cropping. reading: picture.metadata.reading's
--   look(bytes) -> a Jpeg, or nil if this isn't one, or not one whose blocks can be copied
--   grid(picture, jpeg) -> x, y: where an area can begin and end so that blocks are copied and nothing outside of it is: each a Step (picture.finish). The edges of the picture are always possible
--   is_whole(picture, jpeg, part) -> whether the blocks of this area can be copied: only where it begins matters
--   crop(wanted, told): told(new), or told(nil, why). It never blocks for long
--     Wanted: picture: that of `bytes`, which stays open until then. part: as it's seen. jpeg: what look() said; nil: it becomes a PNG in any case. is_bare: without any metadata. over: drawn over it, or nil; it becomes a PNG then
--     Over: over(area) -> the pixels to put over this area of the picture, one for each of its own: premultiplied 0xAARRGGBB in sRGB
--     new: bytes, is_png. lost: what the new file doesn't have, for the user, or nil
local colors = require("picture.colors")
local cropping = require("picture.metadata.cropping")
local finishing = require("picture.finish")
local icc = require("picture.metadata.icc")
local in_png = require("picture.metadata.in_png")
local jpeg_crops = require("picture.jpeg_crop")
local memories = require("bind.memory")
local pictures = require("picture.picture")
local png_file = require("draw.png_file")
local png_rows = require("draw.png_rows")
local readings = require("picture.metadata.reading")
local tiffs = require("picture.metadata.tiff")

local M = {}

local floor, max, min = math.floor, math.max, math.min

-- The pixels that are read at once, and for how long this calculates until the program can do something else (ms).
local BAND, SLICE = 2 ^ 21, 4
-- The tag of TIFF that says which colors it has, and its value for CMYK (6.0, section 16).
local PHOTOMETRIC, SEPARATED = 262, 5

--: Options = { memory = memories.Memory, reading = readings.Reading, now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Number }, {}) }
--: Over = Function({ pictures.Part }, { memories.UInt32s })
--: Wanted = { picture = pictures.Picture, bytes = String, jpeg = Optional(jpeg_crops.Jpeg), part = pictures.Part, is_bare = Boolean, over = Optional(Over) }
--: New = { bytes = String, is_png = Boolean, lost = Optional(String) }
--: Told = Function({ Optional(New), Optional(String) }, {})
--: Cropping = { look = Function({ String }, { Optional(jpeg_crops.Jpeg) }), grid = Function({ pictures.Picture, jpeg_crops.Jpeg }, { finishing.Step, finishing.Step }), is_whole = Function({ pictures.Picture, jpeg_crops.Jpeg, pictures.Part }, { Boolean }), crop = Function({ Wanted, Told }, {}) }

-- How large the parts are that something has where one color is put over another. Neither color is premultiplied.
local function mix(under_alpha, alpha)
	--: is(under_alpha, Number); is(alpha, Number)
	local out = alpha + under_alpha * (1 - alpha)
	return out, out > 0 and alpha / out or 0
end
--: is_function(mix, { Number, Number }, { Number, Number })

function M.new(o)
	--: is(o, Options)
	local jpegs, new_rows = jpeg_crops(o.memory), png_rows(o.memory)
	-- Runs f a few ms at a time.
	local function run(f, told)
		--: is(f, Function({ Function({}, {}) }, {})); is(told, Function({ Optional(String) }, {}))
		local go_on = in_pieces(f)
		local function some()
			local until_, is_over = o.now_ms() + SLICE, false
			local ok, why = attempt(function()
				repeat is_over = go_on() until is_over or o.now_ms() >= until_
				return true
			end)
			if not ok then return told(why or "") end
			if is_over then told(nil) else o.wake(some, 0) end
		end
		some()
	end
	--: is_function(run, { Function({ Function({}, {}) }, {}), Function({ Optional(String) }, {}) }, {})

	local function stored(picture, jpeg, part) return finishing.as_stored(picture.way, jpeg.width, jpeg.height, part) end
	--: is_function(stored, { pictures.Picture, jpeg_crops.Jpeg, pictures.Part }, { finishing.Area })
	local function grid(picture, jpeg)
		--: is(picture, pictures.Picture); is(jpeg, jpeg_crops.Jpeg)
		return finishing.grid(picture.way, jpeg.width, jpeg.height, jpeg.step_x, jpeg.step_y)
	end
	--: is_function(grid, { pictures.Picture, jpeg_crops.Jpeg }, { finishing.Step, finishing.Step })
	local function is_whole(picture, jpeg, part)
		--: is(picture, pictures.Picture); is(jpeg, jpeg_crops.Jpeg); is(part, pictures.Part)
		local area = stored(picture, jpeg, part)
		return area.x % jpeg.step_x == 0 and area.y % jpeg.step_y == 0
	end
	--: is_function(is_whole, { pictures.Picture, jpeg_crops.Jpeg, pictures.Part }, { Boolean })

	-- Calls each(image, pause) for the part, some rows at a time.
	local function bands(picture, part, is_deep, each, told)
		--: is(picture, pictures.Picture); is(part, pictures.Part); is(is_deep, Boolean); is(each, Function({ pictures.Image, Function({}, {}) }, {})); is(told, Function({ Optional(String) }, {}))
		local rows = max(1, floor(BAND / part.width))
		local function band(y)
			--: is(y, Number)
			if y >= part.height then return told(nil) end
			local high = min(rows, part.height - y)
			local its = { x = part.x, y = part.y + y, width = part.width, height = high } --: is(its, pictures.Part)
			local wanted = { part = its, size = { width = part.width, height = high }, is_stored = true, is_deep = is_deep } --: is(wanted, pictures.Wanted)
			picture:read(wanted, function(image, why)
				if not image then return told(why or "the picture can't be read") end
				run(function(pause) each(image, pause) end, function(trouble)
					if trouble then told(trouble) else band(y + high) end
				end)
			end)
		end
		band(0)
	end
	--: is_function(bands, { pictures.Picture, pictures.Part, Boolean, Function({ pictures.Image, Function({}, {}) }, {}), Function({ Optional(String) }, {}) }, {})

	local function is_cmyk(wanted)
		--: is(wanted, Wanted)
		local jpeg, bytes = wanted.jpeg, wanted.bytes
		if jpeg then return #jpeg.components == 4 end
		local kind = attempt(function()
			local tiff = tiffs.open(bytes, true)
			local tag = tiffs.find(tiff, "Image", PHOTOMETRIC)
			return tag and tiffs.numbers(tiff, tag)[1] or 0
		end)
		return kind == SEPARATED
	end
	--: is_function(is_cmyk, { Wanted }, { Boolean })
	-- What says how the values of the pixels are meant.
	local function colors_of(wanted)
		--: is(wanted, Wanted)
		local picture, out, lost = wanted.picture, {}, {} --: is(out, List(png_file.Chunk)); is(lost, List(String))
		if picture.count > 1 then lost[1] = "Only the first image of the animation is kept." end
		if is_cmyk(wanted) then lost[#lost + 1] = "CMYK colors are converted to RGB." end
		if picture.bits > 16 then lost[#lost + 1] = "Colors are rounded to 16 bits." end
		if wanted.bytes:sub(1, 8) == in_png.BEGINS then return in_png.kept(wanted.bytes), lost, picture.is_gray end
		local profile, numbers = picture.profile, picture.numbers
		local space = profile and icc.space(profile) or ""
		if profile and (space == "RGB" or space == "GRAY") then out[1] = icc.chunk(profile)

		elseif numbers then
			-- 11.3.2.6: also that it isn't YCbCr, and uses the full range.
			local primaries, curve = numbers:match("^(%d+) (%d+)$")
			out[1] = { kind = "cICP", data = string.char((tonumber(primaries) or 1) % 256, (tonumber(curve) or 13) % 256, 0, 1) }
		end
		-- A profile for gray is only valid for a picture that has nothing else, and one for colors only for those.
		return out, lost, space == "GRAY" or picture.is_gray and space ~= "RGB"
	end
	--: is_function(colors_of, { Wanted }, { List(png_file.Chunk), List(String), Boolean })

	local function as_png(wanted, read, told)
		--: is(wanted, Wanted); is(read, Optional(readings.Read)); is(told, Told)
		local picture, part = wanted.picture, wanted.part
		local chunks, lost, is_gray = colors_of(wanted)
		local is_deep, has_color, over = picture.bits > 8, false, wanted.over
		local profile = picture.profile
		local map = over and profile and colors.colors(profile, o.memory) or nil
		if over then
			-- What is drawn can have any color, and a profile for gray is only valid for a picture that has none.
			if is_gray then
				local left = {} --: is(left, List(png_file.Chunk))
				for _, one in ipairs(chunks) do if one.kind == "pHYs" then left[#left + 1] = one end end
				if #left < #chunks then lost[#lost + 1] = "The color profile for gray is removed." end
				chunks, is_gray, map = left, false, nil
			end
			if picture.numbers and picture.numbers ~= "1 13" and not profile then lost[#lost + 1] = "The colors of the drawing can look different, because the picture's color space isn't sRGB." end
		end
		for _, one in ipairs(chunks) do has_color = has_color or one.kind ~= "pHYs" end
		if read then
			local kept, said = cropping.kept(read, part.width, part.height, nil)
			for _, one in ipairs(cropping.chunks(kept)) do chunks[#chunks + 1] = one end
			if said then lost[#lost + 1] = said end
		end
		local function write(has_alpha)
			--: is(has_alpha, Boolean)
			local rows = new_rows({ w = part.width, h = part.height, bits = is_deep and 16 or 8, is_gray = is_gray, has_alpha = has_alpha, chunks = chunks, has_color = has_color })
			local top, known = 0, {} --: is(known, Map(Number, List(Number)))
			-- A color of the drawing, in those of the picture.
			local function color_of(r, g, b)
				--: is(r, Number); is(g, Number); is(b, Number)
				local key = r * 65536 + g * 256 + b
				local found = known[key]
				if not found then
					if map then found = { colors.into(map, key) } else found = { r / 255, g / 255, b / 255 } end
					known[key] = found
				end
				return found
			end
			--: is_function(color_of, { Number, Number, Number }, { List(Number) })
			bands(picture, part, is_deep, function(image, pause)
				local deep, px, drawn = image.deep, image.px, over and over({ x = part.x, y = part.y + top, width = image.w, height = image.h }) or nil
				top = top + image.h
				local wide = image.w
				local function read(y, row)
					--: is(y, Number); is(row, memories.Int32s)
					if deep then
						for i = 0, wide * 4 - 1 do row:set(i, deep:get(y * wide * 4 + i)) end
						return
					end
					for x = 0, wide - 1 do
						local value = px:get(y * wide + x)
						row:set(x * 4, floor(value / 65536) % 256)
						row:set(x * 4 + 1, floor(value / 256) % 256)
						row:set(x * 4 + 2, value % 256)
						row:set(x * 4 + 3, floor(value / 2 ^ 24))
					end
				end
				--: is(read, png_rows.Read)
				if not drawn then return rows.add(read, image.h, pause) end
				local most, own = deep and 65535 or 255, drawn --: is(own, memories.UInt32s)
				local function read_mixed(y, row)
					--: is(y, Number); is(row, memories.Int32s)
					read(y, row)
					for x = 0, wide - 1 do
						local now = own:get(y * wide + x)
						if now >= 2 ^ 24 then
							local alpha = floor(now / 2 ^ 24)
							local whole, share = mix(has_alpha and row:get(x * 4 + 3) / most or 1, alpha / 255)
							local its = color_of(min(255, floor(floor(now / 65536) % 256 * 255 / alpha + 0.5)), min(255, floor(floor(now / 256) % 256 * 255 / alpha + 0.5)), min(255, floor(now % 256 * 255 / alpha + 0.5)))
							for color = 0, 2 do
								local value = row:get(x * 4 + color)
								row:set(x * 4 + color, floor(value + ((its[color + 1] or 0) * most - value) * share + 0.5))
							end
							row:set(x * 4 + 3, floor(whole * most + 0.5))
						end
					end
				end
				--: is(read_mixed, png_rows.Read)
				rows.add(read_mixed, image.h, pause)
			end, function(why)
				if why then return told(nil, why) end
				told({ bytes = rows.finish(), is_png = true, lost = #lost > 0 and table.concat(lost, "\n") or nil })
			end)
		end
		if not picture.has_alpha then return write(false) end
		-- Many files can have transparent pixels, but don't.
		local is_opaque = true
		bands(picture, part, is_deep, function(image, pause)
			local deep, px, most = image.deep, image.px, is_deep and 65535 or 255
			for i = 0, image.w * image.h - 1 do
				if (deep and deep:get(i * 4 + 3) or floor(px:get(i) / 2 ^ 24)) < most then
					is_opaque = false
					return
				end
				if i % 65536 == 65535 then pause() end
			end
		end, function(why)
			if why then told(nil, why) else write(not is_opaque) end
		end)
	end
	--: is_function(as_png, { Wanted, Optional(readings.Read), Told }, {})

	local function crop(wanted, told)
		--: is(wanted, Wanted); is(told, Told)
		local picture, jpeg = wanted.picture, wanted.jpeg
		local function go(read)
			--: is(read, Optional(readings.Read))
			if wanted.over or not jpeg or not is_whole(picture, jpeg, wanted.part) then return as_png(wanted, read, told) end
			local area, way, new, said, head = stored(picture, jpeg, wanted.part), picture.way, "", nil, "" --: is(said, Optional(String))
			local hidden = jpegs.hidden(jpeg, area)
			-- That is for sharing an image, so nothing may stay in it.
			if hidden > 0 and wanted.is_bare then return as_png(wanted, read, told) end
			run(function(pause)
				if read then
					local kept, lost = cropping.kept(read, area.width, area.height, way)
					head, said = cropping.segments(kept), lost
				elseif way ~= 1 then head = cropping.segments({ cropping.turned(way) }) end
				new = jpegs.crop(jpeg, area, head, pause)
				if hidden > 0 then
					local strip = ("Up to %d pixels beyond the new edges stay hidden in the file, because JPEG stores whole blocks."):format(hidden)
					said = said and said .. "\n" .. strip or strip
				end
			end, function(why)
				-- FFmpeg shows what it can of a damaged file.
				if why then as_png(wanted, read, told) else told({ bytes = new, is_png = false, lost = said }) end
			end)
		end
		if wanted.is_bare then go(nil) else o.reading.read(wanted.bytes, go) end
	end
	return { look = jpegs.look, grid = grid, is_whole = is_whole, crop = crop }
end
--: is_function(M.new, { Options }, { Cropping })

return M
