-- Images without their metadata (docs/metadata.md says what is removed and what stays).
--
--   removing({ reading (metadata.reading's), open (linux.system's open_picture), png (draw.png_file's write), cropping (image.image_cropper's) }) -> without(bytes, part, over, told)
--   over: what is drawn over the image, as in image.image_cropper, or nil
--   told(new, is_png, said): new: the content of a file without metadata. part: only this part of the image, as it's seen; nil: all of it. is_png: it's a PNG now, whatever it was before. said: what was removed, for people
--   told(nil, false, why): it isn't possible, or there is nothing to remove
--     The new file is read again before that. If there is any metadata in it, or it isn't an image of the same size, that's an error
local image_orientation = require("image.orientation")
local bytes_ = require("image.metadata.bytes")
local crop_file = require("image.image_cropper")
local icc = require("image.metadata.icc")
local in_png = require("image.metadata.in_png")
local pictures = require("image.image_reader")
local png_file = require("draw.png_file")
local raster = require("draw.raster")
local image_metadata = require("image.metadata.image_metadata")
local video_source = require("video.video_source")
local stealth_pnginfo = require("image.metadata.stealth_pnginfo")
local tiff_structure = require("image.metadata.tiff")
local tag_labels = require("image.metadata.tag_labels")

local M = {}

-- bytes: The content of the new file. is_png: The new file is a PNG file, whatever the original was. removal_message: What was removed, for the user.
--: ImageWithoutMetadata = { bytes = String, is_png = Boolean, removal_message = String }
-- Called with nil and an error message for the user if the metadata can't be removed, or there is none.
--: MetadataRemovedCallback = Function({ Optional(ImageWithoutMetadata), Optional(String) }, {})
-- remove_metadata(bytes, crop_rectangle, render_overlay, callback): Reads the new file again before it calls the callback. Fails if there is any metadata
-- left in it, or if the image has another size.
--   crop_rectangle: Keep only this part of the image as displayed, or nil.
--   render_overlay: Drawn over the image, or nil.
--: RemoveMetadata = Function({ String, Optional(image_orientation.ImageRectangle), Optional(pictures.RenderOverlay), MetadataRemovedCallback }, {})
--: RemoveMetadataOptions = { metadata_reader = image_metadata.MetadataReader, open = Function({ video_source.MediaSource, pictures.ImageOpenedCallback }, { pictures.Request }), write_png = Function({ raster.Image, Optional(Function({}, {})), Optional(List(String)), Optional(png_file.PngFileOptions) }, { String }), image_cropper = crop_file.ImageCropper }

-- What people care about most comes first.
local FIRST_CONTENTS = { "location", "camera", "prompt", "character card", "image generation settings", "metadata hidden in the pixels", "date taken", "author" } --: is(FIRST_CONTENTS, List(String))
-- These say nothing to most people, and what is in them mostly has a name of its own already.
local UNNAMED_CONTENTS = { ["other EXIF data"] = true, ["date changed"] = true, XMP = true, IPTC = true, ["other data"] = true } --: is(UNNAMED_CONTENTS, Set(String))
local NO_METADATA_ERROR, FAILURE_PREFIX = "This image has no metadata.", "Can't remove the metadata: "

local function removal_message_from_metadata(metadata)
	--: is(metadata, image_metadata.ImageMetadata)
	--: returns(String)
	local listed_contents, is_present, is_listed = {}, {}, {} --: is(listed_contents, List(String)); is(is_present, Set(String)); is(is_listed, Set(String))
	for _, content in ipairs(metadata.content_labels) do is_present[content] = true end
	for _, content in ipairs(FIRST_CONTENTS) do if is_present[content] then listed_contents[#listed_contents + 1], is_listed[content] = content, true end end
	local has_other = false
	for _, content in ipairs(metadata.content_labels) do
		if UNNAMED_CONTENTS[content] then has_other = true elseif not is_listed[content] then listed_contents[#listed_contents + 1] = content end
	end
	if has_other then listed_contents[#listed_contents + 1] = #listed_contents > 0 and "other metadata" or "metadata" end
	if #metadata.found_metadata.problems > 0 then listed_contents[#listed_contents + 1] = "metadata that can't be read" end
	return tag_labels.join_in_lines("Removed: ", listed_contents)
end

-- How the image is turned, where a file says this in EXIF.
local function get_orientation(metadata)
	--: is(metadata, image_metadata.ImageMetadata)
	--: returns(Number)
	for _, block in ipairs(metadata.found_metadata.blocks) do
		if block.block_type == "exif" then
			local worked, orientation = pcall(function()
				local tiff = tiff_structure.parse_tiff(block.bytes, false)
				local tag = tiff_structure.find_tag(tiff, "Image", tiff_structure.ORIENTATION_TAG)
				return tag and tiff_structure.read_numbers(tiff, tag)[1] or 1
			end)
			if not worked then orientation = nil end
			return orientation and orientation >= 1 and orientation <= 8 and orientation or 1
		end
	end
	return 1
end

function M.create_metadata_remover(options)
	--: is(options, RemoveMetadataOptions)
	--: returns(RemoveMetadata)
	-- The pixels again, without what is hidden in them.
	local function clear_pixels(bytes, metadata, pixel_metadata, crop_rectangle, callback)
		--: is(bytes, String); is(metadata, image_metadata.ImageMetadata); is(pixel_metadata, stealth_pnginfo.PixelMetadata); is(crop_rectangle, Optional(image_orientation.ImageRectangle)); is(callback, Function({ Optional(String), Optional(String) }, {}))
		--: returns()
		if metadata.found_metadata.is_animated then return callback(nil, FAILURE_PREFIX .. "it's also in the pixels of an animated image.") end
		options.open({ bytes = bytes }, function(picture, error_message)
			if not picture then return callback(nil, FAILURE_PREFIX .. (error_message or "")) end
			local read_options = { crop_rectangle = crop_rectangle, should_keep_stored_colors = true } --: is(read_options, pictures.ImageReadOptions)
			picture:read(read_options, function(image, read_error)
				local orientation = picture.exif_orientation or 1
				picture:close()
				if not image then return callback(nil, FAILURE_PREFIX .. (read_error or "")) end
				-- Where a part of the image begins in what is hidden isn't looked for, so all of it is cleared.
				if crop_rectangle then stealth_pnginfo.clear_pixel_metadata(image.px, image.w, image.h, 1, { text = "", is_in_alpha = pixel_metadata.is_in_alpha, bit_count = image.w * image.h * 3 })
				else stealth_pnginfo.clear_pixel_metadata(image.px, image.w, image.h, orientation, pixel_metadata) end
				local chunks = {} --: is(chunks, List(png_file.Chunk))
				if metadata.found_metadata.format_name == "PNG" then
					-- The new file has red, green and blue, for which a profile of gray doesn't count.
					local color_type = bytes:byte(26) or 0
					for _, chunk in ipairs(in_png.list_color_and_density_chunks(bytes)) do if chunk.chunk_type ~= "iCCP" or color_type ~= 0 and color_type ~= 4 then chunks[#chunks + 1] = chunk end end
				else
					for _, block in ipairs(metadata.found_metadata.blocks) do if block.block_type == "icc" and #chunks == 0 then chunks[1] = icc.create_png_profile_chunk(block.bytes) end end
				end
				local has_color = false
				for _, chunk in ipairs(chunks) do has_color = has_color or chunk.chunk_type ~= "pHYs" end
				callback(options.write_png(image, nil, nil, { chunks = chunks, is_straight = true, has_color = has_color }), nil)
			end)
		end)
	end
	local function remove_metadata(bytes, crop_rectangle, render_overlay, callback)
		--: is(bytes, String); is(crop_rectangle, Optional(image_orientation.ImageRectangle)); is(render_overlay, Optional(pictures.RenderOverlay)); is(callback, MetadataRemovedCallback)
		options.metadata_reader.read_metadata(bytes, function(metadata)
			local container, pixel_metadata = metadata.container, metadata.pixel_metadata
			if not container then return callback(nil, FAILURE_PREFIX .. "this file format isn't supported.") end
			if #metadata.content_labels == 0 and #metadata.found_metadata.problems == 0 then return callback(nil, NO_METADATA_ERROR) end
			-- w, h: how large it is to be; nil: as before.
			local function verify(new_bytes, is_png, w, h)
				--: is(new_bytes, String); is(is_png, Boolean); is(w, Number); is(h, Number)
				--: returns()
				options.metadata_reader.read_metadata(new_bytes, function(remaining_metadata)
					if #remaining_metadata.content_labels > 0 or remaining_metadata.pixel_metadata or #remaining_metadata.found_metadata.problems > 0 then return callback(nil, FAILURE_PREFIX .. "some would remain (" .. (remaining_metadata.content_labels[1] or "it can't be read") .. ").") end
					options.open({ bytes = new_bytes }, function(picture, error_message)
						local is_same = picture ~= nil and picture.width == w and picture.height == h
						if picture then picture:close() end
						if not is_same then return callback(nil, FAILURE_PREFIX .. (error_message or "the pixels would change") .. ".") end
						callback({ bytes = new_bytes, is_png = is_png, removal_message = removal_message_from_metadata(metadata) }, nil)
					end)
				end)
			end
			options.open({ bytes = bytes }, function(picture, error_message)
				if not picture then return callback(nil, FAILURE_PREFIX .. (error_message or "the image can't be read") .. ".") end
				local w, h = crop_rectangle and crop_rectangle.width or picture.width, crop_rectangle and crop_rectangle.height or picture.height
				if pixel_metadata then
					picture:close()
					if render_overlay then return callback(nil, FAILURE_PREFIX .. "it's also in the pixels. Save the drawing first.") end
					return clear_pixels(bytes, metadata, pixel_metadata, crop_rectangle, function(new_bytes, clear_error)
						if new_bytes then verify(new_bytes, true, w, h) else callback(nil, clear_error) end
					end)
				end
				if crop_rectangle or render_overlay then
					return options.image_cropper.crop_image({ source_image = picture, source_bytes = bytes, crop_rectangle = crop_rectangle or { x = 0, y = 0, width = w, height = h }, should_remove_hidden_data = true, render_overlay = render_overlay }, function(new_file, crop_error)
						picture:close()
						if new_file then verify(new_file.bytes, new_file.format == "png", w, h) else callback(nil, FAILURE_PREFIX .. (crop_error or "") .. ".") end
					end)
				end
				picture:close()
				local worked, new_bytes = pcall(function() return container.remove_metadata(bytes, get_orientation(metadata)) end)
				if worked then verify(new_bytes, false, w, h) else callback(nil, FAILURE_PREFIX .. new_bytes .. ".") end
			end)
		end)
	end
	--: is(remove_metadata, RemoveMetadata)
	return remove_metadata
end

return M
