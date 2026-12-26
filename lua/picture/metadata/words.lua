-- Names in formats, as people would write them.
--
--   split("DateCreated") -> "Date created", split("first_mes") -> "First mes". An abbreviation stays: "ICCProfile" -> "ICC profile"
--   lines(begins, list) -> the list behind that, separated by commas, in lines that are short enough for what is said beside a window, as that isn't wrapped
local M = {}

local WIDE = 60 -- letters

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

function M.lines(begins, list)
	--: is(begins, String); is(list, List(String))
	local text, line = "", begins
	for i, one in ipairs(list) do
		local next_ = one .. (i < #list and "," or "")
		if #line + #next_ > WIDE and line ~= "" then text, line = text .. line:gsub(" $", "") .. "\n", "" end
		line = line .. next_ .. " "
	end
	return text .. line:gsub(" $", "")
end
--: is_function(M.lines, { String, List(String) }, { String })

return M
