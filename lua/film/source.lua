-- The file of a film or picture that somebody wants to open, for a locked process to read.
--
--   source(files, from) -> an open file (linux.files), or nil and why; from: { path } or { bytes }. enlarged: of a picture without pixels: as if the file named a size so many times as large, 1 or more
local files = require("files.on_disk")

--: From = { path = Optional(String), bytes = Optional(String), enlarged = Optional(Number) }

local function source(its_files, from)
	--: is(its_files, files.Files)
	--: is(from, From)
	local path, bytes = from.path, from.bytes
	if not path then
		if not bytes or bytes == "" then return nil, "it's empty" end
		return its_files.in_memory("film", bytes)
	end
	local file, why = its_files.open(path)
	if not file then return nil, why end
	local size
	size, why = file:size()
	if size and size > 0 then return file end
	file:close()
	return nil, why or path .. " is empty"
end
--: is_function(source, { files.Files, From }, { Optional(files.File), Optional(String) })

return source
