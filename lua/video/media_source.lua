-- Opens the video, sound or image file that a sandboxed process reads.
local files = require("files.file_system")

-- Either `path` or `bytes` is set. `vector_image_scale` multiplies the size of an image without pixels (such as SVG), 1 or more.
--: MediaSource = { path = Optional(String), bytes = Optional(String), vector_image_scale = Optional(Number) }

-- Returns the open file, or nil and an error message. An empty file is an error.
local function open_media_source(file_system, media_source)
	--: is(file_system, files.FileSystem)
	--: is(media_source, MediaSource)
	--: returns(Optional(files.OpenFile), Optional(String))
	local path, bytes = media_source.path, media_source.bytes
	if not path then
		if not bytes or bytes == "" then return nil, "it's empty" end
		return file_system.create_memory_file("film", bytes)
	end
	local file, error_message = file_system.open_file_for_reading(path)
	if not file then return nil, error_message end
	local size_bytes
	size_bytes, error_message = file:size()
	if size_bytes and size_bytes > 0 then return file end
	file:close()
	return nil, error_message or path .. " is empty"
end

return open_media_source
