-- Files of drawing programs that keep a ready-made flattened image beside their layers. They're shown as that image, by the reader of its own format: nothing here draws layers.
-- image.flattened_reading reads them. docs/media.md, "Layered files".
--
--   flattened.FORMATS: one Format for each kind of file. Another kind is another entry
--   flattened.recognize(begins) -> the Format of a file that begins so, or nil. flattened.find(mimetype) -> the Format that a `mimetype` entry names, or nil
--   flattened.has_ending(name) -> whether a file of this name is one by its ending, for where nobody reads the file
--   Format:
--     name: as media.format_detection calls it. label: for people
--     mimetypes: what the ZIP archive's entry `mimetype` says of such a file (as OpenDocument has it: the first entry, not compressed)
--     endings: of the names of such files, in small letters
--     full: the path, in the archive, of the image at its full size; nil: the format has none. small: of a small preview; nil: none
--     about: the paths of the entries that read_facts wants
--     read_facts(texts) -> Facts: what the file says about itself. texts: the content of each entry of `about` that is there, by its path
--   Facts (of image.flattened.krita): width, height: of the image, in pixels, if the file says them. sections: for the metadata view (image.metadata.entries). properties: what the file can be found by, without
--     width and height. problems: what couldn't be read of it
local krita = require("image.flattened.krita")
local openraster = require("image.flattened.openraster")

local M = {}

--: local Facts = krita.LayeredImageFacts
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

M.FORMATS = {
	-- Krita writes "application/x-krita"; "application/x-kra" is what maindoc.xml calls the same.
	{ name = "KRA", label = "Krita document", mimetypes = { "application/x-krita", "application/x-kra" }, file_extensions = { "kra", "krz" }, full_image_path = "mergedimage.png", preview_image_path = "preview.png",
		facts_paths = { "maindoc.xml", "documentinfo.xml" }, read_facts = krita.read_facts },
	{ name = "ORA", label = "OpenRaster image", mimetypes = { "image/openraster" }, file_extensions = { "ora" }, full_image_path = "mergedimage.png", preview_image_path = "Thumbnails/thumbnail.png",
		facts_paths = { "stack.xml" }, read_facts = openraster.read_facts },
} --: is(M.FORMATS, List(FlattenedImageFormat))

function M.find_format_by_mimetype(mimetype)
	--: is(mimetype, String)
	--: returns(Optional(FlattenedImageFormat))
	local trimmed_mimetype = mimetype:gsub("^%s+", ""):gsub("%s+$", "")
	for _, format in ipairs(M.FORMATS) do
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

-- The longest of M.FORMATS' mimetypes fits in this.
local MAX_MIMETYPE_LENGTH = 64

-- By the local file header of the first entry (APPNOTE.TXT 4.3.7): 30 bytes, then its name, an extra field and its content. Only an entry that isn't compressed can be read here.
function M.find_format_by_first_bytes(first_bytes)
	--: is(first_bytes, String)
	--: returns(Optional(FlattenedImageFormat))
	if first_bytes:sub(1, 4) ~= "PK\3\4" or first_bytes:sub(31, 38) ~= "mimetype" or read_number(first_bytes, 27, 2) ~= 8 or read_number(first_bytes, 9, 2) ~= 0 then return nil end
	local content_position, content_length = 39 + read_number(first_bytes, 29, 2), read_number(first_bytes, 19, 4)
	-- With bit 3 of the flags, the size comes after the content, which then ends where the next entry or the directory begins.
	if content_length == 0 then content_length = (first_bytes:find("PK", content_position, true) or content_position) - content_position end
	if content_length < 1 or content_length > MAX_MIMETYPE_LENGTH or content_position + content_length - 1 > #first_bytes then return nil end
	return M.find_format_by_mimetype(first_bytes:sub(content_position, content_position + content_length - 1))
end

function M.has_flattened_image_extension(name)
	--: is(name, String)
	--: returns(Boolean)
	local extension = (name:match("%.([^.]+)$") or ""):lower()
	for _, format in ipairs(M.FORMATS) do
		for _, known_extension in ipairs(format.file_extensions) do if known_extension == extension then return true end end
	end
	return false
end

return M
