-- WOFF 1.0 files (https://www.w3.org/TR/WOFF/): a font file whose tables are each compressed with zlib.
--
--   woff.read(bytes, inflate) -> the font file in them, or nil and why. inflate: inflate(memory)
local font_file = require("text.font_file")
local inflate = require("inflate")
local memories = require("bind.memory")

local M = {}

local HEADER, ENTRY = 44, 20
-- What all tables may be together (bytes), and how many there may be.
local MOST, MOST_TABLES = 2 ^ 28, 4096

function M.read(bytes, inflater)
	--: is(bytes, memories.View); is(inflater, inflate.inflate)
	local number = font_file.number
	local count = number(bytes, 12, 2)
	if not count or count == 0 or count > MOST_TABLES then return nil, "it's damaged" end
	local tables, total = {}, 0 --: is(tables, Map(String, String))
	for i = 0, count - 1 do
		local entry = HEADER + i * ENTRY
		local at, packed, size = number(bytes, entry + 4, 4), number(bytes, entry + 8, 4), number(bytes, entry + 12, 4)
		if not at or not packed or not size or at + packed > bytes:size() or packed > size then return nil, "it's damaged" end
		total = total + size
		if total > MOST then return nil, "it's too large" end
		local content = bytes:text(at, packed)
		if packed < size then
			local whole = inflater.decompress(content)
			if not whole or #whole ~= size then return nil, "it's damaged" end
			content = whole
		end
		tables[bytes:text(entry, 4)] = content
	end
	return font_file.join(tables), nil
end
--: is_function(M.read, { memories.View, inflate.inflate }, { Optional(String), Optional(String) })

return M
