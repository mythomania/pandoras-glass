-- Writes the cover art that is inside a media file (video.video_reader's cover image) into a PNG file of its own, for the desktop, which is given its address over
-- MPRIS ("mpris:artUrl", pdog.mpris_service). A picture beside the media file, such as a folder's cover.jpg, isn't looked for.
--
--   create_mpris_cover_art_writer(open_video, png_encoder, write_private_file) -> Function(media_file_path, image_file_path, on_cover_art_written)
--     open_video: linux.system's open_film. write_private_file(path, bytes) -> whether the file was created, with these bytes, for this user only to read
--     on_cover_art_written(is_cover_art_written): false if the media file has no cover art, or it couldn't be read or written
local video_readers = require("video.video_reader")
local media_source = require("video.media_source")
local png_encoders = require("draw.png_encoder")

-- A desktop shows it small, and a larger one takes longer to encode.
local MAX_COVER_ART_SIDE_PIXELS = 512

local floor, max, min = math.floor, math.max, math.min

return function(open_video, png_encoder, write_private_file)
	--: is(open_video, Function({ media_source.MediaSource, video_readers.VideoOpenedCallback }, {})); is(png_encoder, png_encoders.PngEncoder); is(write_private_file, Function({ String, String }, { Boolean }))
	--: returns(Function({ String, String, Function({ Boolean }, {}) }, {}))
	return function(media_file_path, image_file_path, on_cover_art_written)
		--: is(media_file_path, String); is(image_file_path, String); is(on_cover_art_written, Function({ Boolean }, {}))
		--: returns()
		open_video({ path = media_file_path, bytes = nil }, function(opened_media_file)
			if not opened_media_file then return on_cover_art_written(false) end
			local cover_image_size = opened_media_file.cover_image_size
			if not cover_image_size then
				opened_media_file:close()
				return on_cover_art_written(false)
			end
			local cover_image_scale = min(1, MAX_COVER_ART_SIDE_PIXELS / max(cover_image_size.width, cover_image_size.height))
			local scaled_cover_image_size = { width = max(1, floor(cover_image_size.width * cover_image_scale + 0.5)), height = max(1, floor(cover_image_size.height * cover_image_scale + 0.5)) } --: is(scaled_cover_image_size, video_readers.FrameSize)
			opened_media_file:read_cover_image(scaled_cover_image_size, function(cover_image)
				opened_media_file:close()
				on_cover_art_written(cover_image ~= nil and write_private_file(image_file_path, png_encoder.encode_image(cover_image, {})))
			end)
		end)
	end
end
