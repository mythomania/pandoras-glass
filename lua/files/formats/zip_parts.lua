-- The parts of a ZIP archive as they're written (APPNOTE.TXT 6.3.10 of PKWARE). For files.formats.zip, which reads and changes archives, and files.archive_writer, which writes new ones.
--
--   parts.two(value), four(value), eight(value) -> the number in so many bytes, the lowest first
--   parts.written_time(unix) -> time and date as in 4.4.6. parts.utf8_flag(path) -> IS_UTF8 if the name has to say that it's UTF-8, else 0
--   parts.listed(entry, path, from) -> its entry in the central directory, under this name, if it begins at that byte of the archive
--   parts.ending(count, directory, from, comment) -> the directory of so many entries, which begins at that byte, with what ends the archive. comment: the archive's, after its length
--     in two bytes
local M = {}

-- One in the archive, as its directory describes it (section 4.3.12). at: where it begins; next_at: where what follows begins
--: Entry = { path = String, version_made_by = Number, version_needed_to_extract = Number, flags = Number, method = Number, last_mod_time_and_date = String, crc = Number, packed_bytes = Number, size = Number, extra_field = String, comment = String, internal_file_attributes = Number, outer = Number, local_header_offset = Number, next_at = Number }

M.ENTRY, M.LISTED, M.END, M.AFTER = "PK\3\4", "PK\1\2", "PK\5\6", "PK\7\8"
M.END_64, M.PLACE_64 = "PK\6\6", "PK\6\7"
M.END_64_BYTES = 56
M.ALL_ONES_16, M.ALL_ONES = 65535, 2 ^ 32 - 1
M.STORED, M.DEFLATED = 0, 8
M.HAS_SIZES_AFTER, M.IS_UTF8 = 8, 0x800
-- 4.4.2.2: made on Unix, whose modes are in the upper half of the outer attributes; 3.0 of the format
M.UNIX = 3 * 256 + 30
-- 4.4.3.2: what it needs to unpack "deflate" and folders, or ZIP64
M.PLAIN, M.NEEDS_64 = 20, 45
M.FOLDER, M.FILE, M.LINK = 0x4000, 0x8000, 0xA000
-- What may be more than it was said, once it's packed.
M.ROOM_64 = 2 ^ 31
local LISTED, END, END_64, PLACE_64, END_64_BYTES, ALL_ONES_16, ALL_ONES, IS_UTF8, UNIX, NEEDS_64 = M.LISTED, M.END, M.END_64, M.PLACE_64, M.END_64_BYTES, M.ALL_ONES_16, M.ALL_ONES, M.IS_UTF8, M.UNIX, M.NEEDS_64

local function two(value)
	--: is(value, Number)
	--: returns(String)
	return string.char(value % 256, math.floor(value / 256) % 256)
end
M.two = two
local function four(value)
	--: is(value, Number)
	--: returns(String)
	return two(value % 65536) .. two(math.floor(value / 65536))
end
M.four = four
local function eight(value)
	--: is(value, Number)
	--: returns(String)
	return four(value % 2 ^ 32) .. four(math.floor(value / 2 ^ 32))
end
M.eight = eight
-- 4.4.6: since 1980, in steps of two seconds
function M.written_time(unix)
	--: is(unix, Number)
	--: returns(String)
	local days = math.floor(unix / 86400)
	-- Howard Hinnant's civil_from_days
	local shifted = days + 719468
	local era = math.floor(shifted / 146097)
	local of_era = shifted - era * 146097
	local year_of_era = math.floor((of_era - math.floor(of_era / 1460) + math.floor(of_era / 36524) - math.floor(of_era / 146096)) / 365)
	local of_year = of_era - (365 * year_of_era + math.floor(year_of_era / 4) - math.floor(year_of_era / 100))
	local month_from_march = math.floor((5 * of_year + 2) / 153)
	local day = of_year - math.floor((153 * month_from_march + 2) / 5) + 1
	local month = month_from_march < 10 and month_from_march + 3 or month_from_march - 9
	local year = year_of_era + era * 400 + (month <= 2 and 1 or 0)
	if year < 1980 then return two(0) .. two(33) end
	local second = math.floor(unix % 86400)
	return two(math.floor(second / 3600) * 2048 + math.floor(second / 60) % 60 * 32 + math.floor(second % 60 / 2)) .. two((year - 1980) * 512 + month * 32 + day)
end
local function is_utf8(text)
	--: is(text, String)
	--: returns(Boolean)
	local left = 0
	for i = 1, #text do
		local byte = text:byte(i) or 0
		if left > 0 then
			if byte < 128 or byte >= 192 then return false end
			left = left - 1
		elseif byte >= 128 then
			left = byte >= 240 and byte < 248 and 3 or byte >= 224 and byte < 240 and 2 or byte >= 194 and byte < 224 and 1 or -1
			if left < 0 then return false end
		end
	end
	return left == 0
end
function M.utf8_flag(path)
	--: is(path, String)
	--: returns(Number)
	return is_utf8(path) and path:find("[\128-\255]") and IS_UTF8 or 0
end

function M.encode_central_directory_header(entry, path, from)
	--: is(entry, Entry); is(path, String); is(from, Number)
	--: returns(String)
	-- 4.5.3: only those that don't fit, in this order
	local long = (entry.size >= ALL_ONES and eight(entry.size) or "") .. (entry.packed_bytes >= ALL_ONES and eight(entry.packed_bytes) or "") .. (from >= ALL_ONES and eight(from) or "")
	local extra = (long ~= "" and "\1\0" .. two(#long) .. long or "") .. entry.extra_field
	return LISTED .. two(entry.version_made_by) .. two(long ~= "" and math.max(NEEDS_64, entry.version_needed_to_extract) or entry.version_needed_to_extract) .. two(entry.flags) .. two(entry.method) .. entry.last_mod_time_and_date .. four(entry.crc)
		.. four(math.min(entry.packed_bytes, ALL_ONES)) .. four(math.min(entry.size, ALL_ONES)) .. two(#path) .. two(#extra) .. two(#entry.comment) .. "\0\0" .. two(entry.internal_file_attributes) .. four(entry.outer)
		.. four(math.min(from, ALL_ONES)) .. path .. extra .. entry.comment
end

function M.encode_central_directory_end(count, directory, from, comment)
	--: is(count, Number); is(directory, String); is(from, Number); is(comment, String)
	--: returns(String)
	local long = ""
	if count >= ALL_ONES_16 or #directory >= ALL_ONES or from >= ALL_ONES then
		long = END_64 .. eight(END_64_BYTES - 12) .. two(UNIX) .. two(NEEDS_64) .. four(0) .. four(0) .. eight(count) .. eight(count) .. eight(#directory) .. eight(from) .. PLACE_64 .. four(0) .. eight(from + #directory) .. four(1)
	end
	return directory .. long .. END .. "\0\0\0\0" .. two(math.min(count, ALL_ONES_16)):rep(2) .. four(math.min(#directory, ALL_ONES)) .. four(math.min(from, ALL_ONES)) .. comment
end

return M
