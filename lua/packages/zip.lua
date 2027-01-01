-- Files as one ZIP archive (APPNOTE.TXT 6.3.10 of PKWARE), for the many formats that are one. Nothing is compressed, and all have the same time, so the same files give the
-- same archive. For big ones there is files.archive_writer, which writes piece by piece.
--
--   zip(crc32, files) -> the bytes of the archive. crc32: inflate's. files: the content of each by its path, with "/"; they are in the order of the paths
local parts = require("files.formats.zip_parts")

-- Who may do what, as a number of Unix: 644
local MODE = 420
local WHEN = parts.dos_time_from_unix_seconds(0)

local function zip(crc32, files)
	--: is(crc32, Function({ Number, String }, { Number })); is(files, Map(String, String))
	--: returns(String)
	local paths = {} --: is(paths, List(String))
	for path in pairs(files) do paths[#paths + 1] = path end
	table.sort(paths)
	local archive, listed, bytes = {}, {}, 0
	--: is(archive, List(String)); is(listed, List(String))
	for _, path in ipairs(paths) do
		local content = files[path] or ""
		local entry = { path = path, version_made_by = parts.VERSION_MADE_BY_UNIX, version_needed_to_extract = parts.VERSION_NEEDED, general_purpose_flags = parts.utf8_flag_from_path(path), compression_method = parts.STORED, last_mod_time_and_date = WHEN, crc = crc32(0, content) % 2 ^ 32,
			compressed_size = #content, uncompressed_size = #content, extra_field = "", comment = "", internal_file_attributes = 0, external_file_attributes = (parts.S_IFREG + MODE) * 65536, local_header_offset = bytes, next_entry_offset = bytes } --: is(entry, parts.ZipEntry)
		local head = parts.LOCAL_FILE_HEADER_SIGNATURE .. parts.uint16_bytes_from_number(entry.version_needed_to_extract) .. parts.uint16_bytes_from_number(entry.general_purpose_flags) .. parts.uint16_bytes_from_number(entry.compression_method) .. WHEN .. parts.uint32_bytes_from_number(entry.crc) .. parts.uint32_bytes_from_number(#content):rep(2)
			.. parts.uint16_bytes_from_number(#path) .. parts.uint16_bytes_from_number(0) .. path
		archive[#archive + 1], archive[#archive + 2], listed[#listed + 1] = head, content, parts.encode_central_directory_header(entry, path, bytes)
		bytes = bytes + #head + #content
	end
	return table.concat(archive) .. parts.encode_central_directory_end(#paths, table.concat(listed), bytes, parts.uint16_bytes_from_number(0))
end

return zip
