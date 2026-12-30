-- Which pixels were written again after a painter may have seen them, such as those of an earlier picture of a film. Whoever
-- keeps a copy of pixels, like the graphics card, compares the count.
--
--   rewritten.note(px): they're about to be written again. rewritten.count(px) -> how often that happened
local memories = require("bind.memory")

local M = {}

local counts = weak_map() --: is(counts, Map(memories.UInt32s, Number))

function M.count(px)
	--: is(px, memories.UInt32s)
	--: returns(Number)
	return counts[px] or 0
end

function M.mark_changed(px)
	--: is(px, memories.UInt32s)
	--: returns()
	counts[px] = (counts[px] or 0) + 1
end

return M
