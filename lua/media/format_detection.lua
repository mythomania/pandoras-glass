-- Detects file formats from the content, because a file has no name that would tell.
local flattened = require("image.flattened")

local M = {}

--: VideoFileFormat = { name = String, file_extension = String }

M.MAX_BYTES = 4096

-- From the signatures of the program `file` and the specification of each format.
local IMAGE_SIGNATURES = {
	{ "\137PNG\r\n\26\n", "PNG" }, { "\255\216\255", "JPEG" }, { "GIF87a", "GIF" }, { "GIF89a", "GIF" }, { "II*\0", "TIFF" }, { "MM\0*", "TIFF" }, { "II+\0", "TIFF64" }, { "MM\0+", "TIFF64" }, { "BM", "BMP" },
	{ "8BPS", "PSD" }, { "\0\0\1\0", "ICO" }, { "\255\10", "JXL" }, { "\0\0\0\12JXL \r\n\135\n", "JXL" }, { "\0\0\0\12jP  \r\n\135\n", "JP2" }, { "gimp xcf ", "XCF" }, { "v/1\1", "EXR" }, { "#?RADIANCE", "HDR" },
	{ "DDS ", "DDS" }, { "qoif", "QOI" }, { "farbfeld", "FARBFELD" }, { "P1", "PNM" }, { "P2", "PNM" }, { "P3", "PNM" }, { "P4", "PNM" }, { "P5", "PNM" }, { "P6", "PNM" }, { "P7\n", "PAM" },
} --: is(IMAGE_SIGNATURES, List(List(String)))
-- The brands of ISO/IEC 23008-12 and AV1 Image File Format.
local HEIC_BRANDS = { heic = true, heix = true, hevc = true, hevx = true, mif1 = true, msf1 = true } --: is(HEIC_BRANDS, Set(String))

-- Returns ImageMagick's name of the format, or nil. Only detects pixel formats, SVG, and files that contain a flattened image
-- (image.flattened). ImageMagick's other formats are scripts or are read by other programs.
-- first_bytes: the first MAX_BYTES bytes of the file, also in detect_video_format().
function M.detect_image_format(first_bytes)
	--: is(first_bytes, String)
	--: returns(Optional(String))
	for _, signature in ipairs(IMAGE_SIGNATURES) do
		local signature_bytes = signature[1]
		if signature_bytes and first_bytes:sub(1, #signature_bytes) == signature_bytes then return signature[2] end
	end
	if first_bytes:sub(1, 4) == "RIFF" and first_bytes:sub(9, 12) == "WEBP" then return "WEBP" end
	local flattened_format = flattened.find_format_by_first_bytes(first_bytes)
	if flattened_format then return flattened_format.name end
	if first_bytes:sub(5, 8) == "ftyp" then
		local size = (first_bytes:byte(3) or 0) * 256 + (first_bytes:byte(4) or 0)
		local brands = first_bytes:sub(9, size)
		if brands:find("avif", 1, true) or brands:find("avis", 1, true) then return "AVIF" end
		if HEIC_BRANDS[brands:sub(1, 4)] then return "HEIC" end
		return nil
	end
	-- Skips what can precede the root element: U+FEFF, the XML declaration, comments and the document type.
	local text = first_bytes:sub(1, M.MAX_BYTES):gsub("^\239\187\191", "")
	while true do
		text = text:gsub("^%s+", "")
		local remaining_text = text:match("^<%?.-%?>(.*)$") or text:match("^<!%-%-.-%-%->(.*)$") or text:match("^<!DOCTYPE[^>%[]*%[.-%]%s*>(.*)$") or text:match("^<!DOCTYPE[^>%[]*>(.*)$")
		if not remaining_text then break end
		text = remaining_text
	end
	if text:find("^<svg[%s>/]") or text:find("^<svg:svg[%s>/]") then return "SVG" end
	return nil
end

local function create_format(name, file_extension)
	--: is(name, String); is(file_extension, String)
	--: returns(VideoFileFormat)
	return { name = name, file_extension = file_extension }
end

-- Also detects audio files. Returns nil if the format is unknown.
function M.detect_video_format(first_bytes)
	--: is(first_bytes, String)
	--: returns(Optional(VideoFileFormat))
	if first_bytes:sub(5, 8) == "ftyp" then
		local brand = first_bytes:sub(9, 12)
		if brand == "qt  " then return create_format("QuickTime", "mov") end
		if brand == "M4A " or brand == "M4B " then return create_format("MPEG-4 audio", "m4a") end
		return create_format("MP4", "mp4")
	end
	-- The EBML header, which contains the document type (RFC 8794).
	if first_bytes:sub(1, 4) == "\26\69\223\163" then return first_bytes:sub(1, 100):find("webm", 1, true) and create_format("WebM", "webm") or create_format("Matroska", "mkv") end
	if first_bytes:sub(1, 4) == "OggS" then return first_bytes:sub(1, 200):find("OpusHead", 1, true) and create_format("Opus", "opus") or create_format("Ogg", "ogg") end
	if first_bytes:sub(1, 4) == "RIFF" and first_bytes:sub(9, 12) == "AVI " then return create_format("AVI", "avi") end
	-- The GUID of the header object of Advanced Systems Format.
	if first_bytes:sub(1, 16) == "\48\38\178\117\142\102\207\17\166\217\0\170\0\98\206\108" then return create_format("Windows Media", "wmv") end
	if first_bytes:sub(1, 4) == "FLV\1" then return create_format("Flash Video", "flv") end
	if first_bytes:sub(1, 4) == "\0\0\1\186" then return create_format("MPEG program stream", "mpg") end
	-- Packets of 188 bytes that start with 0x47, in M2TS with 4 bytes before each (ISO/IEC 13818-1).
	for _, packet in ipairs({ { 1, 188, "ts" }, { 5, 192, "m2ts" } }) do
		local position, size, file_extension = packet[1], packet[2], packet[3]
		local has_all_sync_bytes = #first_bytes >= 5 * 192
		for i = 0, 4 do has_all_sync_bytes = has_all_sync_bytes and first_bytes:sub(position + i * size, position + i * size) == "G" end
		if has_all_sync_bytes then return create_format("MPEG transport stream", file_extension) end
	end
	if first_bytes:sub(1, 4) == "fLaC" then return create_format("FLAC", "flac") end
	if first_bytes:sub(1, 4) == "RIFF" and first_bytes:sub(9, 12) == "WAVE" then return create_format("WAV", "wav") end
	-- An ID3 tag, or the 11 set bits at the start of each MPEG audio frame, for layer III.
	local first_byte, second_byte = first_bytes:byte(1, 2)
	if first_bytes:sub(1, 3) == "ID3" or first_byte == 255 and second_byte and second_byte >= 224 and math.floor(second_byte / 2) % 4 == 1 then return create_format("MP3", "mp3") end
	return nil
end

M.VIDEO_FORMAT_NAMES = { "AVI", "Windows Media", "Flash Video", "MPEG program stream", "MPEG transport stream", "MP4", "MPEG-4 audio", "QuickTime", "Matroska", "WebM", "MP3", "Opus", "Ogg", "FLAC", "WAV" } --: is(M.VIDEO_FORMAT_NAMES, List(String))

return M
