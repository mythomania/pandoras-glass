-- Files as one ZIP archive (APPNOTE.TXT 6.3.10 of PKWARE), for the many formats that are one. Nothing is compressed, and all have the same time, so the same files give the
-- same archive. For big ones there is files.packing, which writes piece by piece.
--
--   zip(crc32, files) -> the bytes of the archive. crc32: inflate's. files: the content of each by its path, with "/"; they are in the order of the paths
local parts = require("files.formats.zip_parts")

-- Who may do what, as a number of Unix: 644
local MODE = 420
local WHEN = parts.written_time(0)

local function zip(crc32, files)
	--: is(crc32, Function({ Number, String }, { Number })); is(files, Map(String, String))
	local paths = {} --: is(paths, List(String))
	for path in pairs(files) do paths[#paths + 1] = path end
	table.sort(paths)
	local archive, listed, bytes = {}, {}, 0
	--: is(archive, List(String)); is(listed, List(String))
	for _, path in ipairs(paths) do
		local content = files[path] or ""
		local entry = { path = path, made_by = parts.UNIX, needs = parts.PLAIN, flags = parts.utf8_flag(path), method = parts.STORED, when = WHEN, crc = crc32(0, content) % 2 ^ 32,
			packed_bytes = #content, size = #content, extra = "", comment = "", inner = 0, outer = (parts.FILE + MODE) * 65536, at = bytes, next_at = bytes } --: is(entry, parts.Entry)
		local head = parts.ENTRY .. parts.two(entry.needs) .. parts.two(entry.flags) .. parts.two(entry.method) .. WHEN .. parts.four(entry.crc) .. parts.four(#content):rep(2)
			.. parts.two(#path) .. parts.two(0) .. path
		archive[#archive + 1], archive[#archive + 2], listed[#listed + 1] = head, content, parts.listed(entry, path, bytes)
		bytes = bytes + #head + #content
	end
	return table.concat(archive) .. parts.ending(#paths, table.concat(listed), bytes, parts.two(0))
end
--: is_function(zip, { Function({ Number, String }, { Number }), Map(String, String) }, { String })

return zip
