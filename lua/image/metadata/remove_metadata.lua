-- Images without their metadata (docs/metadata.md says what is removed and what stays).
--
--   removing({ reading (metadata.reading's), open (linux.system's open_picture), png (draw.png_file's write), cropping (image.crop_file's) }) -> without(bytes, part, over, told)
--   over: what is drawn over the image, as in image.crop_file, or nil
--   told(new, is_png, said): new: the content of a file without metadata. part: only this part of the image, as it's seen; nil: all of it. is_png: it's a PNG now, whatever it was before. said: what was removed, for people
--   told(nil, false, why): it isn't possible, or there is nothing to remove
--     The new file is read again before that. If there is any metadata in it, or it isn't an image of the same size, that's an error
local bytes_ = require("image.metadata.bytes")
local crop_files = require("image.crop_file")
local icc = require("image.metadata.icc")
local in_png = require("image.metadata.in_png")
local pictures = require("image.image")
local pixel_images = require("draw.pixel_image")
local png_file = require("draw.png_file")
local readings = require("image.metadata.image_metadata")
local sources = require("video.video_source")
local stealth = require("image.metadata.stealth_pnginfo")
local tiffs = require("image.metadata.tiff")
local words = require("image.metadata.tag_labels")

--: Told = Function({ Optional(String), Boolean, String }, {})
--: RemoveMetadata = Function({ String, Optional(pictures.ImageRectangle), Optional(crop_files.RenderOverlay), Told }, {})
--: Options = { metadata_reader = readings.MetadataReader, open = Function({ sources.MediaSource, pictures.ImageOpenedCallback }, { pictures.Request }), png = Function({ pixel_images.PixelImage, Optional(Function({}, {})), Optional(List(String)), Optional(png_file.PngFileOptions) }, { String }), cropping = crop_files.Cropping }

-- What people care about most comes first.
local FIRST = { "location", "camera", "prompt", "character card", "image generation settings", "metadata hidden in the pixels", "date taken", "author" } --: is(FIRST, List(String))
-- These say nothing to most people, and what is in them mostly has a name of its own already.
local OTHER = { ["other EXIF data"] = true, ["date changed"] = true, XMP = true, IPTC = true, ["other data"] = true } --: is(OTHER, Set(String))
local NONE, FAILED = "This image has no metadata.", "Can't remove the metadata: "

local function said_of(read)
	--: is(read, readings.Read)
	--: returns(String)
	local out, is_there, is_said = {}, {}, {} --: is(out, List(String)); is(is_there, Set(String)); is(is_said, Set(String))
	for _, one in ipairs(read.contents) do is_there[one] = true end
	for _, one in ipairs(FIRST) do if is_there[one] then out[#out + 1], is_said[one] = one, true end end
	local has_other = false
	for _, one in ipairs(read.contents) do
		if OTHER[one] then has_other = true elseif not is_said[one] then out[#out + 1] = one end
	end
	if has_other then out[#out + 1] = #out > 0 and "other metadata" or "metadata" end
	if #read.found.problems > 0 then out[#out + 1] = "metadata that can't be read" end
	return words.lines("Removed: ", out)
end

-- How the image is turned, where a file says this in EXIF.
local function orientation_of(read)
	--: is(read, readings.Read)
	--: returns(Number)
	for _, one in ipairs(read.found.blocks) do
		if one.kind == "exif" then
			local worked, way = pcall(function()
				local tiff = tiffs.open(one.bytes, false)
				local tag = tiffs.find_tag(tiff, "Image", tiffs.ORIENTATION)
				return tag and tiffs.numbers(tiff, tag)[1] or 1
			end)
			if not worked then way = nil end
			return way and way >= 1 and way <= 8 and way or 1
		end
	end
	return 1
end

return function(o)
	--: is(o, Options)
	-- The pixels again, without what is hidden in them.
	local function clean(bytes, read, hidden, part, told)
		--: is(bytes, String); is(read, readings.Read); is(hidden, stealth.Hidden); is(part, Optional(pictures.ImageRectangle)); is(told, Told)
		--: returns()
		if read.found.is_animated then return told(nil, false, FAILED .. "it's also in the pixels of an animated image.") end
		o.open({ bytes = bytes }, function(picture, why)
			if not picture then return told(nil, false, FAILED .. (why or "")) end
			local wanted = { crop_rectangle = part, is_stored = true } --: is(wanted, pictures.ImageReadOptions)
			picture:read(wanted, function(image, trouble)
				local way = picture.exif_orientation or 1
				picture:close()
				if not image then return told(nil, false, FAILED .. (trouble or "")) end
				-- Where a part of the image begins in what is hidden isn't looked for, so all of it is cleared.
				if part then stealth.clear(image.pixels, image.width, image.height, 1, { text = "", is_alpha = hidden.is_alpha, bits = image.width * image.height * 3 })
				else stealth.clear(image.pixels, image.width, image.height, way, hidden) end
				local chunks = {} --: is(chunks, List(png_file.Chunk))
				if read.found.format == "PNG" then
					-- The new file has red, green and blue, for which a profile of gray doesn't count.
					local kind = bytes:byte(26) or 0
					for _, one in ipairs(in_png.list_color_and_density_chunks(bytes)) do if one.chunk_type ~= "iCCP" or kind ~= 0 and kind ~= 4 then chunks[#chunks + 1] = one end end
				else
					for _, one in ipairs(read.found.blocks) do if one.kind == "icc" and #chunks == 0 then chunks[1] = icc.chunk(one.bytes) end end
				end
				local has_color = false
				for _, one in ipairs(chunks) do has_color = has_color or one.chunk_type ~= "pHYs" end
				told(o.png(image, nil, nil, { chunks = chunks, is_straight = true, has_color = has_color }), true, "")
			end)
		end)
	end
	local function without(bytes, part, over, told)
		--: is(bytes, String); is(part, Optional(pictures.ImageRectangle)); is(over, Optional(crop_files.RenderOverlay)); is(told, Told)
		o.metadata_reader.read(bytes, function(read)
			local container, hidden = read.container, read.hidden
			if not container then return told(nil, false, FAILED .. "this file format isn't supported.") end
			if #read.contents == 0 and #read.found.problems == 0 then return told(nil, false, NONE) end
			-- w, h: how large it is to be; nil: as before.
			local function verify(new, is_png, w, h)
				--: is(new, String); is(is_png, Boolean); is(w, Number); is(h, Number)
				--: returns()
				o.metadata_reader.read(new, function(again)
					if #again.contents > 0 or again.hidden or #again.found.problems > 0 then return told(nil, false, FAILED .. "some would remain (" .. (again.contents[1] or "it can't be read") .. ").") end
					o.open({ bytes = new }, function(picture, why)
						local is_same = picture ~= nil and picture.width == w and picture.height == h
						if picture then picture:close() end
						if not is_same then return told(nil, false, FAILED .. (why or "the pixels would change") .. ".") end
						told(new, is_png, said_of(read))
					end)
				end)
			end
			o.open({ bytes = bytes }, function(picture, why)
				if not picture then return told(nil, false, FAILED .. (why or "the image can't be read") .. ".") end
				local w, h = part and part.width or picture.width, part and part.height or picture.height
				if hidden then
					picture:close()
					if over then return told(nil, false, FAILED .. "it's also in the pixels. Save the drawing first.") end
					return clean(bytes, read, hidden, part, function(new, is_png, trouble)
						if new then verify(new, is_png, w, h) else told(nil, false, trouble) end
					end)
				end
				if part or over then
					return o.cropping.crop({ picture = picture, bytes = bytes, jpeg = o.cropping.parse_jpeg(bytes), crop_rectangle = part or { x = 0, y = 0, width = w, height = h }, is_png = false, should_remove_hidden_data = true, render_overlay = over }, function(new, trouble)
						picture:close()
						if new then verify(new.bytes, new.is_png, w, h) else told(nil, false, FAILED .. (trouble or "") .. ".") end
					end)
				end
				picture:close()
				local worked, new = pcall(function() return container.without(bytes, orientation_of(read)) end)
				if worked then verify(new, false, w, h) else told(nil, false, FAILED .. new .. ".") end
			end)
		end)
	end
	--: is(without, RemoveMetadata)
	return without
end
