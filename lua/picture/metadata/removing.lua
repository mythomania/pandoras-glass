-- Images without their metadata (docs/metadata.md says what is removed and what stays).
--
--   removing({ reading (metadata.reading's), open (linux.system's open_picture), png (draw.png_file's write) }) -> without(bytes, part, told)
--   told(new, is_png, said): new: the content of a file without metadata. part: only this part of the image, as it's seen; nil: all of it. is_png: it's a PNG now, whatever it was before. said: what was removed, for people
--   told(nil, false, why): it isn't possible, or there is nothing to remove
--     The new file is read again before that. If there is any metadata in it, or it isn't an image of the same size, that's an error
local bytes_ = require("picture.metadata.bytes")
local in_png = require("picture.metadata.in_png")
local pictures = require("picture.picture")
local png_file = require("draw.png_file")
local raster = require("draw.raster")
local readings = require("picture.metadata.reading")
local sources = require("film.source")
local stealth = require("picture.metadata.stealth")
local tiffs = require("picture.metadata.tiff")

--: Told = Function({ Optional(String), Boolean, String }, {})
--: Without = Function({ String, Optional(pictures.Part), Told }, {})
--: Options = { reading = readings.Reading, open = Function({ sources.From, pictures.Opened }, { pictures.Request }), png = Function({ raster.Image, Optional(Function({}, {})), Optional(List(String)), Optional(png_file.More) }, { String }) }

-- What people care about most comes first.
local FIRST = { "location", "camera", "prompt", "character card", "image generation settings", "metadata hidden in the pixels", "date taken", "author" } --: is(FIRST, List(String))
-- These say nothing to most people, and what is in them mostly has a name of its own already.
local OTHER = { ["other EXIF data"] = true, ["date changed"] = true, XMP = true, IPTC = true, ["other data"] = true } --: is(OTHER, Set(String))
-- What is said beside a window isn't wrapped. So many letters are in a line at most.
local WIDE = 60
local NONE, FAILED = "This picture has no metadata.", "Can't remove the metadata: "

local function said_of(read)
	--: is(read, readings.Read)
	local out, is_there, is_said = {}, {}, {} --: is(out, List(String)); is(is_there, Set(String)); is(is_said, Set(String))
	for _, one in ipairs(read.contents) do is_there[one] = true end
	for _, one in ipairs(FIRST) do if is_there[one] then out[#out + 1], is_said[one] = one, true end end
	local has_other = false
	for _, one in ipairs(read.contents) do
		if OTHER[one] then has_other = true elseif not is_said[one] then out[#out + 1] = one end
	end
	if has_other then out[#out + 1] = #out > 0 and "other metadata" or "metadata" end
	if #read.found.problems > 0 then out[#out + 1] = "metadata that can't be read" end
	local text, line = "", "Removed: "
	for i, one in ipairs(out) do
		local next_ = one .. (i < #out and "," or "")
		if #line + #next_ > WIDE then text, line = text .. line:gsub(" $", "") .. "\n", "" end
		line = line .. next_ .. " "
	end
	return text .. line:gsub(" $", "")
end
--: is_function(said_of, { readings.Read }, { String })

-- How the image is turned, where a file says this in EXIF.
local function orientation_of(read)
	--: is(read, readings.Read)
	for _, one in ipairs(read.found.blocks) do
		if one.kind == "exif" then
			local way = attempt(function()
				local tiff = tiffs.open(one.bytes, false)
				local tag = tiffs.find(tiff, "Image", tiffs.ORIENTATION)
				return tag and tiffs.numbers(tiff, tag)[1] or 1
			end)
			return way and way >= 1 and way <= 8 and way or 1
		end
	end
	return 1
end
--: is_function(orientation_of, { readings.Read }, { Number })

-- The chunk with a color profile (11.3.2.3), compressed as blocks that are only stored (RFC 1950 and 1951).
local function profile_chunk(profile)
	--: is(profile, String)
	local a, b, parts = 1, 0, {} --: is(parts, List(String))
	for i = 1, #profile do
		a = (a + (profile:byte(i) or 0)) % 65521
		b = (b + a) % 65521
	end
	for at = 1, #profile, 65535 do
		local part = profile:sub(at, at + 65534)
		parts[#parts + 1] = (at + 65535 > #profile and "\1" or "\0") .. bytes_.write(#part, 2, true) .. bytes_.write(65535 - #part, 2, true) .. part
	end
	return { kind = "iCCP", data = "ICC profile\0\0\120\1" .. table.concat(parts) .. bytes_.write(b, 2, false) .. bytes_.write(a, 2, false) }
end
--: is_function(profile_chunk, { String }, { png_file.Chunk })

return function(o)
	--: is(o, Options)
	-- The pixels again, without what is hidden in them.
	local function clean(bytes, read, hidden, part, told)
		--: is(bytes, String); is(read, readings.Read); is(hidden, stealth.Hidden); is(part, Optional(pictures.Part)); is(told, Told)
		if read.found.is_animated then return told(nil, false, FAILED .. "it's also in the pixels, and this picture is animated.") end
		o.open({ bytes = bytes }, function(picture, why)
			if not picture then return told(nil, false, FAILED .. (why or "")) end
			local wanted = { part = part, is_stored = true } --: is(wanted, pictures.Wanted)
			picture:read(wanted, function(image, trouble)
				local way = picture.way or 1
				picture:close()
				if not image then return told(nil, false, FAILED .. (trouble or "")) end
				-- Where a part of the image begins in what is hidden isn't looked for, so all of it is cleared.
				if part then stealth.clear(image.px, image.w, image.h, 1, { text = "", is_alpha = hidden.is_alpha, bits = image.w * image.h * 3 })
				else stealth.clear(image.px, image.w, image.h, way, hidden) end
				local chunks = {} --: is(chunks, List(png_file.Chunk))
				if read.found.format == "PNG" then
					-- The new file has red, green and blue, for which a profile of gray doesn't count.
					local kind = bytes:byte(26) or 0
					for _, one in ipairs(in_png.kept(bytes)) do if one.kind ~= "iCCP" or kind ~= 0 and kind ~= 4 then chunks[#chunks + 1] = one end end
				else
					for _, one in ipairs(read.found.blocks) do if one.kind == "icc" and #chunks == 0 then chunks[1] = profile_chunk(one.bytes) end end
				end
				local has_color = false
				for _, one in ipairs(chunks) do has_color = has_color or one.kind ~= "pHYs" end
				told(o.png(image, nil, nil, { chunks = chunks, is_straight = true, has_color = has_color }), true, "")
			end)
		end)
	end
	--: is_function(clean, { String, readings.Read, stealth.Hidden, Optional(pictures.Part), Told }, {})
	local function without(bytes, part, told)
		--: is(bytes, String); is(part, Optional(pictures.Part)); is(told, Told)
		o.reading.read(bytes, function(read)
			local container, hidden = read.container, read.hidden
			if not container then return told(nil, false, FAILED .. "this file format isn't supported.") end
			if #read.contents == 0 and #read.found.problems == 0 then return told(nil, false, NONE) end
			-- w, h: how large it is to be; nil: as before.
			local function verify(new, is_png, w, h)
				--: is(new, String); is(is_png, Boolean); is(w, Number); is(h, Number)
				o.reading.read(new, function(again)
					if #again.contents > 0 or again.hidden or #again.found.problems > 0 then return told(nil, false, FAILED .. "some of it would be left (" .. (again.contents[1] or "it can't be read") .. ").") end
					o.open({ bytes = new }, function(picture, why)
						local is_same = picture ~= nil and picture.width == w and picture.height == h
						if picture then picture:close() end
						if not is_same then return told(nil, false, FAILED .. (why or "the picture would be a different one") .. ".") end
						told(new, is_png, said_of(read))
					end)
				end)
			end
			--: is_function(verify, { String, Boolean, Number, Number }, {})
			o.open({ bytes = bytes }, function(picture, why)
				if not picture then return told(nil, false, FAILED .. (why or "the picture can't be read") .. ".") end
				local w, h = part and part.width or picture.width, part and part.height or picture.height
				if hidden then
					picture:close()
					return clean(bytes, read, hidden, part, function(new, is_png, trouble)
						if new then verify(new, is_png, w, h) else told(nil, false, trouble) end
					end)
				end
				if part then
					local wanted = { part = part, size = { width = w, height = h } } --: is(wanted, pictures.Wanted)
					picture:read(wanted, function(image, trouble)
						picture:close()
						if image then verify(o.png(image, nil, nil, nil), true, w, h) else told(nil, false, FAILED .. (trouble or "") .. ".") end
					end)
					return
				end
				picture:close()
				local new, trouble = attempt(function() return container.without(bytes, orientation_of(read)) end)
				if new then verify(new, false, w, h) else told(nil, false, FAILED .. (trouble or "") .. ".") end
			end)
		end)
	end
	--: is(without, Without)
	return without
end
