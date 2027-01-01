-- Formats the names of metadata fields for people.
local M = {}

local MAX_LINE_LENGTH = 60 -- letters

-- label_from_tag_name(name): Returns "Date created" for "DateCreated" and "First mes" for "first_mes". Keeps abbreviations: "ICCProfile"
-- becomes "ICC profile".
function M.label_from_tag_name(name)
	--: is(name, String)
	--: returns(String)
	local text = name:gsub("_", " "):gsub("(%l)(%u)", "%1 %2"):gsub("(%u)(%u%l)", "%1 %2")
	local label = text:gsub("%S+", function(word)
		--: is(word, String)
		return word:find("^%u%u") and word or word:lower()
	end)
	return label:sub(1, 1):upper() .. label:sub(2)
end

-- join_in_lines(introduction, texts): Returns the introduction and the texts, separated by commas, with line breaks, because messages
-- beside a window aren't wrapped.
function M.join_in_lines(introduction, texts)
	--: is(introduction, String); is(texts, List(String))
	--: returns(String)
	local text, line = "", introduction
	for i, item in ipairs(texts) do
		local part = item .. (i < #texts and "," or "")
		if #line + #part > MAX_LINE_LENGTH and line ~= "" then text, line = text .. line:gsub(" $", "") .. "\n", "" end
		line = line .. part .. " "
	end
	return text .. line:gsub(" $", "")
end

return M
