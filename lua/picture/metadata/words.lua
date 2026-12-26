-- Names in formats, as people would write them.
--
--   split("DateCreated") -> "Date created", split("first_mes") -> "First mes". An abbreviation stays: "ICCProfile" -> "ICC profile"
local M = {}

function M.split(name)
	--: is(name, String)
	local text = name:gsub("_", " "):gsub("(%l)(%u)", "%1 %2"):gsub("(%u)(%u%l)", "%1 %2")
	local out = text:gsub("%S+", function(word)
		--: is(word, String)
		return word:find("^%u%u") and word or word:lower()
	end)
	return out:sub(1, 1):upper() .. out:sub(2)
end
--: is_function(M.split, { String }, { String })

return M
