-- Operations on text that mean the same in UTF-8 and in UTF-16, for code that also runs in a page. There,
-- page/unicode/texts.js stands for this file. No position and no length ever comes out of them.
--
--   starts(text, beginning) -> whether it begins with that
--   fold(text) -> with small letters for A to Z, and nothing else changed
--   repeats(text, part) -> whether it is part again and again, at least once
local M = {}

function M.starts(text, beginning)
	--: is(text, String)
	--: is(beginning, String)
	return text:sub(1, #beginning) == beginning
end

function M.fold(text)
	--: is(text, String)
	return text:lower()
end

function M.repeats(text, part)
	--: is(text, String)
	--: is(part, String)
	local times = #text / #part
	return part ~= "" and times >= 1 and times % 1 == 0 and text == part:rep(times)
end

return M
