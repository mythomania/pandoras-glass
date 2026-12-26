-- has_words(text, words) -> whether each of the words is somewhere in the text, as whoever looks for something means it (unicode.folding).
local fold = require("unicode.folding")

local function has_words(text, words)
	--: is(text, String)
	--: is(words, String)
	local folded = fold(text)
	for word in fold(words):gmatch("%S+") do if not folded:find(word, 1, true) then return false end end
	return true
end
--: is_function(has_words, { String, String }, { Boolean })

return has_words
