-- Describes the files of drawing programs that contain a flattened image beside their layers (docs/media.md, "Files with a flattened image inside"). The app
-- shows that image and never renders layers. image.flattened_reading reads the files.
local krita = require("image.flattened.krita")
local openraster = require("image.flattened.openraster")

local M = {}

--: local Facts = krita.LayeredImageFacts
-- name: The name in media.format_detection. label: The name for people.
-- mimetypes: Possible contents of the ZIP entry `mimetype`, which is the first entry and isn't compressed, as in OpenDocument.
-- file_extensions: In lowercase.
-- full_image_path, preview_image_path: Paths in the archive of the image at full size and of a small preview, or nil if the format has
-- none.
-- facts_paths: Paths of the entries that read_facts needs.
-- read_facts(texts_by_path): Returns what the file says about itself. texts_by_path: The contents of the entries of facts_paths that exist.
--: FlattenedImageFormat = {
--:   name = String,
--:   label = String,
--:   mimetypes = List(String),
--:   file_extensions = List(String),
--:   full_image_path = Optional(String),
--:   preview_image_path = Optional(String),
--:   facts_paths = List(String),
--:   read_facts = Function({ Map(String, String) }, { Facts }),
--: }

local FORMATS = {
	-- Krita writes "application/x-krita" here, but uses "application/x-kra" in maindoc.xml.
	{ name = "KRA", label = "Krita document", mimetypes = { "application/x-krita", "application/x-kra" }, file_extensions = { "kra", "krz" }, full_image_path = "mergedimage.png", preview_image_path = "preview.png",
		facts_paths = { "maindoc.xml", "documentinfo.xml" }, read_facts = krita.read_facts },
	{ name = "ORA", label = "OpenRaster image", mimetypes = { "image/openraster" }, file_extensions = { "ora" }, full_image_path = "mergedimage.png", preview_image_path = "Thumbnails/thumbnail.png",
		facts_paths = { "stack.xml" }, read_facts = openraster.read_facts },
} --: is(FORMATS, List(FlattenedImageFormat))

-- find_format_by_mimetype(mimetype): Returns the format whose files have this content in their entry `mimetype`, or nil.
function M.find_format_by_mimetype(mimetype)
	--: is(mimetype, String)
	--: returns(Optional(FlattenedImageFormat))
	local trimmed_mimetype = mimetype:gsub("^%s+", ""):gsub("%s+$", "")
	for _, format in ipairs(FORMATS) do
		for _, known_mimetype in ipairs(format.mimetypes) do if known_mimetype == trimmed_mimetype then return format end end
	end
	return nil
end

local function read_number(text, position, byte_count)
	--: is(text, String); is(position, Number); is(byte_count, Number)
	--: returns(Number)
	local value = 0
	for i = position + byte_count - 1, position, -1 do value = value * 256 + (text:byte(i) or 0) end
	return value
end

-- At least the length of the longest entry of mimetypes.
local MAX_MIMETYPE_LENGTH = 64

-- find_format_by_first_bytes(first_bytes): Returns the format of a file that starts with these bytes, or nil.
-- Reads the local file header of the first entry (APPNOTE.TXT 4.3.7): 30 bytes, the name, an extra field, and the content. The entry must
-- not be compressed.
function M.find_format_by_first_bytes(first_bytes)
	--: is(first_bytes, String)
	--: returns(Optional(FlattenedImageFormat))
	if first_bytes:sub(1, 4) ~= "PK\3\4" or first_bytes:sub(31, 38) ~= "mimetype" or read_number(first_bytes, 27, 2) ~= 8 or read_number(first_bytes, 9, 2) ~= 0 then return nil end
	local content_position, content_length = 39 + read_number(first_bytes, 29, 2), read_number(first_bytes, 19, 4)
	-- If bit 3 of the flags is set, the size follows the content, so the content ends where the next entry or the central directory starts.
	if content_length == 0 then content_length = (first_bytes:find("PK", content_position, true) or content_position) - content_position end
	if content_length < 1 or content_length > MAX_MIMETYPE_LENGTH or content_position + content_length - 1 > #first_bytes then return nil end
	return M.find_format_by_mimetype(first_bytes:sub(content_position, content_position + content_length - 1))
end

-- has_flattened_image_extension(name): Returns whether the file extension is that of a format with a flattened image. For places where the
-- content isn't read.
function M.has_flattened_image_extension(name)
	--: is(name, String)
	--: returns(Boolean)
	local extension = (name:match("%.([^.]+)$") or ""):lower()
	for _, format in ipairs(FORMATS) do
		for _, known_extension in ipairs(format.file_extensions) do if known_extension == extension then return true end end
	end
	return false
end

return M
