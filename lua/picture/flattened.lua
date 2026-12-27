-- Files of drawing programs that keep a ready-made flattened image beside their layers. They're shown as that image, by the reader of its own format: nothing here draws layers.
-- picture.flattened_reading reads them. docs/media.md, "Layered files".
--
--   flattened.FORMATS: one Format for each kind of file. Another kind is another entry
--   flattened.recognize(begins) -> the Format of a file that begins so, or nil. flattened.find(mimetype) -> the Format that a `mimetype` entry names, or nil
--   flattened.has_ending(name) -> whether a file of this name is one by its ending, for where nobody reads the file
--   Format:
--     name: as media.recognizing calls it. label: for people
--     mimetypes: what the ZIP archive's entry `mimetype` says of such a file (as OpenDocument has it: the first entry, not compressed)
--     endings: of the names of such files, in small letters
--     full: the path, in the archive, of the image at its full size; nil: the format has none. small: of a small preview; nil: none
--     about: the paths of the entries that read_facts wants
--     read_facts(texts) -> Facts: what the file says about itself. texts: the content of each entry of `about` that is there, by its path
--   Facts (of picture.flattened.krita): width, height: of the image, in pixels, if the file says them. sections: for the metadata view (picture.metadata.entries). properties: what the file can be found by, without
--     width and height. problems: what couldn't be read of it
local krita = require("picture.flattened.krita")
local openraster = require("picture.flattened.openraster")

local M = {}

--: local Facts = krita.Facts
--: Format = {
--:   name = String,
--:   label = String,
--:   mimetypes = List(String),
--:   endings = List(String),
--:   full = Optional(String),
--:   small = Optional(String),
--:   about = List(String),
--:   read_facts = Function({ Map(String, String) }, { Facts }),
--: }

M.FORMATS = {
	-- Krita writes "application/x-krita"; "application/x-kra" is what maindoc.xml calls the same.
	{ name = "KRA", label = "Krita document", mimetypes = { "application/x-krita", "application/x-kra" }, endings = { "kra", "krz" }, full = "mergedimage.png", small = "preview.png",
		about = { "maindoc.xml", "documentinfo.xml" }, read_facts = krita.read_facts },
	{ name = "ORA", label = "OpenRaster image", mimetypes = { "image/openraster" }, endings = { "ora" }, full = "mergedimage.png", small = "Thumbnails/thumbnail.png",
		about = { "stack.xml" }, read_facts = openraster.read_facts },
} --: is(M.FORMATS, List(Format))

function M.find(mimetype)
	--: is(mimetype, String)
	local said = mimetype:gsub("^%s+", ""):gsub("%s+$", "")
	for _, format in ipairs(M.FORMATS) do
		for _, one in ipairs(format.mimetypes) do if one == said then return format end end
	end
	return nil
end
--: is_function(M.find, { String }, { Optional(Format) })

local function read_number(text, at, count)
	--: is(text, String); is(at, Number); is(count, Number)
	local value = 0
	for i = at + count - 1, at, -1 do value = value * 256 + (text:byte(i) or 0) end
	return value
end
--: is_function(read_number, { String, Number, Number }, { Number })

-- The longest of M.FORMATS' mimetypes fits in this.
local LONGEST = 64

-- By the local file header of the first entry (APPNOTE.TXT 4.3.7): 30 bytes, then its name, an extra field and its content. Only an entry that isn't compressed can be read here.
function M.recognize(begins)
	--: is(begins, String)
	if begins:sub(1, 4) ~= "PK\3\4" or begins:sub(31, 38) ~= "mimetype" or read_number(begins, 27, 2) ~= 8 or read_number(begins, 9, 2) ~= 0 then return nil end
	local from, size = 39 + read_number(begins, 29, 2), read_number(begins, 19, 4)
	-- With bit 3 of the flags, the size comes after the content, which then ends where the next entry or the directory begins.
	if size == 0 then size = (begins:find("PK", from, true) or from) - from end
	if size < 1 or size > LONGEST or from + size - 1 > #begins then return nil end
	return M.find(begins:sub(from, from + size - 1))
end
--: is_function(M.recognize, { String }, { Optional(Format) })

function M.has_ending(name)
	--: is(name, String)
	local ending = (name:match("%.([^.]+)$") or ""):lower()
	for _, format in ipairs(M.FORMATS) do
		for _, one in ipairs(format.endings) do if one == ending then return true end end
	end
	return false
end
--: is_function(M.has_ending, { String }, { Boolean })

return M
