-- What a color profile (ICC.1) says about itself.
--
--   name(profile) -> its description, or nil
local bytes = require("picture.metadata.bytes")

local M = {}

local MOST_TAGS, ENGLISH = 200, "en"

function M.name(s)
	--: is(s, String)
	local number, part = bytes.number, bytes.part
	local name = attempt(function()
		for i = 0, math.min(MOST_TAGS, number(s, 129, 4, false)) - 1 do
			local at = 133 + i * 12
			if s:sub(at, at + 3) ~= "desc" then continue end
			local from = number(s, at + 4, 4, false) + 1
			local kind = part(s, from, 4)
			if kind == "desc" then return bytes.text((part(s, from + 12, number(s, from + 8, 4, false)):gsub("%z.*$", ""))) end
			if kind ~= "mluc" then return nil end
			-- One text for each language.
			local first = nil --: is(first, Optional(String))
			for k = 0, math.min(MOST_TAGS, number(s, from + 8, 4, false)) - 1 do
				local record = from + 16 + k * 12
				local text = bytes.utf16(part(s, from + number(s, record + 8, 4, false), number(s, record + 4, 4, false)), false):gsub("%z+$", "")
				if part(s, record, 2) == ENGLISH then return text end
				first = first or text
			end
			return first
		end
		return nil
	end)
	return name
end
--: is_function(M.name, { String }, { Optional(String) })

return M
