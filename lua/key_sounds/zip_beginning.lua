-- Which folder a ZIP begins with, from its first bytes alone. For files that aren't known to be of interest: listing one with 20,000 entries takes a second.
--
--   zip_beginning.first_folder(begins) -> the name of the first folder at its top, or nil: these bytes don't tell. Files at the top are passed over as long as they lie in these bytes
--
-- Local file headers as in APPNOTE.TXT 6.3.10 of PKWARE, 4.3.7. The names are only a hint: what counts is the directory at the end of the ZIP.
local parts = require("files.formats.zip_parts")

local M = {}

-- Before the name.
local HEAD_BYTES = 30

function M.first_folder(begins)
	--: is(begins, String)
	--: returns(Optional(String))
	local function number(at, count)
		--: is(at, Number); is(count, Number)
		--: returns(Number)
		local out = 0
		for i = count - 1, 0, -1 do out = out * 256 + (begins:byte(at + i) or 0) end
		return out
	end
	local at = 1
	while begins:sub(at, at + 3) == parts.ENTRY do
		local name_bytes = number(at + 26, 2)
		local path = begins:sub(at + HEAD_BYTES, at + HEAD_BYTES + name_bytes - 1)
		if #path < name_bytes then return nil end
		local folder = path:match("^([^/]+)/")
		-- macOS adds this one.
		if folder and folder ~= "__MACOSX" then return folder end
		-- Then its size comes after it.
		if math.floor(number(at + 6, 2) / parts.HAS_SIZES_AFTER) % 2 == 1 then return nil end
		at = at + HEAD_BYTES + name_bytes + number(at + 28, 2) + number(at + 18, 4)
	end
	return nil
end

return M
