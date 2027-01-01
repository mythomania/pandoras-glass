-- Keeps the highlighted ranges of a text while it's edited: moves the known ranges along with each edit, and requests those of the visible
-- part.
local syntax_highlighter = require("writing.syntax_highlighter")

local M = {}

-- This many bytes before and after the visible part are requested, too, so that they are already highlighted when the user scrolls.
local EXTRA_BYTES = 8192

local LiveHighlighting = {}
LiveHighlighting.__index = LiveHighlighting

-- session: A highlighting session that was opened with the current text. on_ranges_changed(): Called when a request has returned other
-- ranges than the known ones.
function M.new(session, on_ranges_changed)
	--: is(session, syntax_highlighter.HighlightingSession); is(on_ranges_changed, Function({}, {}))
	--: returns(LiveHighlighting)
	local ranges = {} --: is(ranges, List(syntax_highlighter.HighlightedRange))
	return setmetatable({ session = session, on_ranges_changed = on_ranges_changed, ranges = ranges, requested_start_byte = 0, requested_end_byte = 0, has_requested = false }, LiveHighlighting)
end

local function are_ranges_equal(ranges, other_ranges)
	--: is(ranges, List(syntax_highlighter.HighlightedRange)); is(other_ranges, List(syntax_highlighter.HighlightedRange))
	--: returns(Boolean)
	if #ranges ~= #other_ranges then return false end
	for i, range in ipairs(ranges) do
		local other_range = other_ranges[i]
		if not other_range or range.start_byte ~= other_range.start_byte or range.end_byte ~= other_range.end_byte or range.highlight_name ~= other_range.highlight_name then return false end
	end
	return true
end

-- Reports that the bytes from start_byte to before end_byte were replaced with inserted_text.
function LiveHighlighting:on_text_replaced(start_byte, end_byte, inserted_text)
	--: is(start_byte, Number); is(end_byte, Number); is(inserted_text, String)
	--: returns()
	local edit = { start_byte = start_byte, removed_byte_count = end_byte - start_byte, added_text = inserted_text }
	--: is(edit, syntax_highlighter.HighlighterEdit)
	self.ranges = syntax_highlighter.move_ranges_by_edits(self.ranges, { edit })
	local offset_change = #inserted_text - (end_byte - start_byte)
	-- Move the requested part with the text, as the highlighter also does.
	if self.requested_start_byte > start_byte then self.requested_start_byte = math.max(start_byte, self.requested_start_byte + offset_change) end
	if self.requested_end_byte >= start_byte then self.requested_end_byte = math.max(start_byte, self.requested_end_byte + offset_change) end
	self.session.apply_edits({ edit })
end

-- Call this for the visible part each time that it's drawn. Only sends a request if the previous one doesn't include the part.
function LiveHighlighting:request_range(start_byte, end_byte)
	--: is(start_byte, Number); is(end_byte, Number)
	--: returns()
	if self.has_requested and start_byte >= self.requested_start_byte and end_byte <= self.requested_end_byte then return end
	start_byte, end_byte = math.max(0, start_byte - EXTRA_BYTES), end_byte + EXTRA_BYTES
	self.requested_start_byte, self.requested_end_byte, self.has_requested = start_byte, end_byte, true
	self.session.request_highlights(start_byte, end_byte, function(ranges)
		--: is(ranges, List(syntax_highlighter.HighlightedRange))
		local previous_ranges = self.ranges
		self.ranges = ranges
		if not are_ranges_equal(previous_ranges, ranges) then self.on_ranges_changed() end
	end)
end

-- Returns the known ranges that overlap this part.
function LiveHighlighting:get_ranges_between(start_byte, end_byte)
	--: is(start_byte, Number); is(end_byte, Number)
	--: returns(List(syntax_highlighter.HighlightedRange))
	local found_ranges, ranges = {}, self.ranges
	--: is(found_ranges, List(syntax_highlighter.HighlightedRange))
	local i = syntax_highlighter.find_first_range_index_after(ranges, start_byte)
	local range = ranges[i]
	while range and range.start_byte < end_byte do
		found_ranges[#found_ranges + 1] = range
		i = i + 1
		range = ranges[i]
	end
	return found_ranges
end

function LiveHighlighting:close()
	--: returns()
	self.session.close()
end

M.Coloring = LiveHighlighting

return M
