-- Counts how often pixel buffers were overwritten. The GPU painter keeps copies of pixel buffers, and compares the counts to find outdated
-- copies.
-- Code that reuses a buffer that a painter may have drawn, such as for the next frame of a video, calls mark_changed.
local memories = require("bind.memory")

local M = {}

local change_counts = weak_map() --: is(change_counts, Map(memories.UInt32s, Number))

function M.get_change_count(pixels)
	--: is(pixels, memories.UInt32s)
	--: returns(Number)
	return change_counts[pixels] or 0
end

function M.mark_changed(pixels)
	--: is(pixels, memories.UInt32s)
	--: returns()
	change_counts[pixels] = (change_counts[pixels] or 0) + 1
end

return M
