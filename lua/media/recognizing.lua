-- What format a file has, by how it begins, as a File has no name that would say it.
--
--   recognizing.picture(begins) -> ImageMagick's name of it, or nil. Only of what is pixels or SVG, or holds a flattened image (picture.flattened): other formats of ImageMagick are scripts, or are read by further programs
--   recognizing.film(begins) -> a FilmKind, or nil. begins: recognizing.MOST_BYTES of it, or all if it has fewer
local flattened = require("picture.flattened")

local M = {}

--: FilmKind = { name = String, ending = String }

M.MOST_BYTES = 4096

-- Of "The Unix file command"'s magic numbers, and each format's specification.
local PICTURES = {
	{ "\137PNG\r\n\26\n", "PNG" }, { "\255\216\255", "JPEG" }, { "GIF87a", "GIF" }, { "GIF89a", "GIF" }, { "II*\0", "TIFF" }, { "MM\0*", "TIFF" }, { "II+\0", "TIFF64" }, { "MM\0+", "TIFF64" }, { "BM", "BMP" },
	{ "8BPS", "PSD" }, { "\0\0\1\0", "ICO" }, { "\255\10", "JXL" }, { "\0\0\0\12JXL \r\n\135\n", "JXL" }, { "\0\0\0\12jP  \r\n\135\n", "JP2" }, { "gimp xcf ", "XCF" }, { "v/1\1", "EXR" }, { "#?RADIANCE", "HDR" },
	{ "DDS ", "DDS" }, { "qoif", "QOI" }, { "farbfeld", "FARBFELD" }, { "P1", "PNM" }, { "P2", "PNM" }, { "P3", "PNM" }, { "P4", "PNM" }, { "P5", "PNM" }, { "P6", "PNM" }, { "P7\n", "PAM" },
} --: is(PICTURES, List(List(String)))
-- Brands of ISO/IEC 23008-12 and AV1 Image File Format.
local HEIC = { heic = true, heix = true, hevc = true, hevx = true, mif1 = true, msf1 = true } --: is(HEIC, Set(String))

function M.picture(begins)
	--: is(begins, String)
	for _, one in ipairs(PICTURES) do
		local first = one[1]
		if first and begins:sub(1, #first) == first then return one[2] end
	end
	if begins:sub(1, 4) == "RIFF" and begins:sub(9, 12) == "WEBP" then return "WEBP" end
	local packed = flattened.recognize(begins)
	if packed then return packed.name end
	if begins:sub(5, 8) == "ftyp" then
		local size = (begins:byte(3) or 0) * 256 + (begins:byte(4) or 0)
		local brands = begins:sub(9, size)
		if brands:find("avif", 1, true) or brands:find("avis", 1, true) then return "AVIF" end
		if HEIC[brands:sub(1, 4)] then return "HEIC" end
		return nil
	end
	-- What can be before the outermost element: U+FEFF, the declaration, comments, and which kind of document it is.
	local text = begins:sub(1, M.MOST_BYTES):gsub("^\239\187\191", "")
	while true do
		text = text:gsub("^%s+", "")
		local rest = text:match("^<%?.-%?>(.*)$") or text:match("^<!%-%-.-%-%->(.*)$") or text:match("^<!DOCTYPE[^>%[]*%[.-%]%s*>(.*)$") or text:match("^<!DOCTYPE[^>%[]*>(.*)$")
		if not rest then break end
		text = rest
	end
	if text:find("^<svg[%s>/]") or text:find("^<svg:svg[%s>/]") then return "SVG" end
	return nil
end
--: is_function(M.picture, { String }, { Optional(String) })

local function kind(name, ending) return { name = name, ending = ending } end
--: is_function(kind, { String, String }, { FilmKind })

function M.film(begins)
	--: is(begins, String)
	if begins:sub(5, 8) == "ftyp" then
		local brand = begins:sub(9, 12)
		if brand == "qt  " then return kind("QuickTime", "mov") end
		if brand == "M4A " or brand == "M4B " then return kind("MPEG-4 audio", "m4a") end
		return kind("MP4", "mp4")
	end
	-- The number of EBML, and the name of the kind of document in it (RFC 8794).
	if begins:sub(1, 4) == "\26\69\223\163" then return begins:sub(1, 100):find("webm", 1, true) and kind("WebM", "webm") or kind("Matroska", "mkv") end
	if begins:sub(1, 4) == "OggS" then return begins:sub(1, 200):find("OpusHead", 1, true) and kind("Opus", "opus") or kind("Ogg", "ogg") end
	if begins:sub(1, 4) == "RIFF" and begins:sub(9, 12) == "AVI " then return kind("AVI", "avi") end
	-- The GUID of the header object of Advanced Systems Format.
	if begins:sub(1, 16) == "\48\38\178\117\142\102\207\17\166\217\0\170\0\98\206\108" then return kind("Windows Media", "wmv") end
	if begins:sub(1, 4) == "FLV\1" then return kind("Flash Video", "flv") end
	if begins:sub(1, 4) == "\0\0\1\186" then return kind("MPEG program stream", "mpg") end
	-- Packets of 188 bytes that begin with 0x47, in M2TS with 4 bytes before each (ISO/IEC 13818-1).
	for _, packet in ipairs({ { 1, 188, "ts" }, { 5, 192, "m2ts" } }) do
		local at, size, ending = packet[1], packet[2], packet[3]
		local is_all = #begins >= 5 * 192
		for i = 0, 4 do is_all = is_all and begins:sub(at + i * size, at + i * size) == "G" end
		if is_all then return kind("MPEG transport stream", ending) end
	end
	if begins:sub(1, 4) == "fLaC" then return kind("FLAC", "flac") end
	if begins:sub(1, 4) == "RIFF" and begins:sub(9, 12) == "WAVE" then return kind("WAV", "wav") end
	-- ID3, or the 11 ones that each frame of MPEG audio begins with, of layer III.
	local first, second = begins:byte(1, 2)
	if begins:sub(1, 3) == "ID3" or first == 255 and second and second >= 224 and math.floor(second / 2) % 4 == 1 then return kind("MP3", "mp3") end
	return nil
end
--: is_function(M.film, { String }, { Optional(FilmKind) })

M.FILMS = { "AVI", "Windows Media", "Flash Video", "MPEG program stream", "MPEG transport stream", "MP4", "MPEG-4 audio", "QuickTime", "Matroska", "WebM", "MP3", "Opus", "Ogg", "FLAC", "WAV" } --: is(M.FILMS, List(String))

return M
