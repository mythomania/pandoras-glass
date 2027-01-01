-- Compares a text that is being edited (text.edit) with another version of it, the base, and keeps the result up to date with the edits.
--
-- In the regions, `before` is the base and `after` is the edited text. on_display_changed() is called when something is shown differently
-- without an edit.
local colorings = require("writing.live_highlighting")
local difference = require("text.difference")
local edits = require("text.edit")
local pieces = require("text.piece_tree")

local M = {}

local max, min = math.max, math.min

-- How many unchanged lines stay visible next to a change, and how many there have to be left to hide them.
local CONTEXT_LINE_COUNT, MIN_HIDDEN_LINE_COUNT = 3, 4
-- About how many lines are read or compared in one step of compare_in_steps.
local LINES_PER_STEP = 2000
-- How many bytes are compared again at most after an edit, for a comparison from compare_in_steps.
local MAX_COMPARED_BYTES_PER_EDIT = 65536

-- Whole lines that don't have to be shown.
--: UnchangedRun = { start_byte = Number, end_byte = Number, hidden_line_count = Number }
--: ChangedWords = { removed = Optional(List(difference.Range)), added = Optional(List(difference.Range)) }

local Comparison = {}
Comparison.__index = Comparison

-- compared_content: The text that the regions are for.
--
-- Can be set on the result:
--   coloring: What is known of the colors of the base (writing.live_highlighting), or nil. close() closes it.
--   on_closed(): Is called by close().
--   swap_texts(): Continues with the base as the edited text. nil if that isn't possible. ui.field_comparison sets it.
-- revision changes with every change of the comparison.
local function create_from_regions(edited_text, base, options, on_display_changed, compared_content, regions)
	--: is(edited_text, edits.Text); is(base, pieces.PieceTree); is(options, difference.DifferenceOptions); is(on_display_changed, Function({}, {})); is(compared_content, pieces.PieceTree); is(regions, List(difference.Region))
	--: returns(Comparison)
	local coloring, max_compared_bytes = nil, nil --: is(coloring, Optional(colorings.LiveHighlighting)); is(max_compared_bytes, Optional(Number))
	local on_closed = nil --: is(on_closed, Optional(Function({}, {})))
	local swap = nil --: is(swap, Optional(Function({}, {})))
	local words_by_region, shown_run_starts, unsubscribe = weak_map(), {}, nil
	--: is(words_by_region, Map(difference.Region, ChangedWords)); is(shown_run_starts, List(Number)); is(unsubscribe, Optional(Function({}, {})))
	local self = setmetatable({ on_closed = on_closed, max_compared_bytes = max_compared_bytes, is_rough = false, edited_text = edited_text, coloring = coloring, swap_texts = swap, base = base, compared_content = compared_content, difference_options = options, on_display_changed = on_display_changed, regions = regions, words_by_region = words_by_region, shown_run_starts = shown_run_starts, revision = 0, unsubscribe = unsubscribe }, Comparison)
	self.unsubscribe = edited_text:subscribe_to_changes(function(from, to, text) self:update_after_edit(from, to, text) end)
	return self
end

function M.new(edited_text, base, options, on_display_changed)
	--: is(edited_text, edits.Text); is(base, pieces.PieceTree); is(options, difference.DifferenceOptions); is(on_display_changed, Function({}, {}))
	--: returns(Comparison)
	local search = difference.new(base, edited_text.content, options)
	while not search:run_next_step(1e9) do end
	return create_from_regions(edited_text, base, options, on_display_changed, edited_text.content, search.regions)
end

--: MissedChange = { start_byte = Number, end_byte = Number, inserted_text = String }
-- Compares in steps, between which the text can change. Calls on_ready(comparison) at the end. run_later(f): Runs f soon. Returns a
-- function that cancels it.
--
-- The result never compares much at once: after an edit in a large region, is_rough is true and the whole region counts as changed. The
-- caller then has to start a new comparison.
function M.compare_in_steps(edited_text, base, options, on_display_changed, run_later, on_ready)
	--: is(edited_text, edits.Text); is(base, pieces.PieceTree); is(options, difference.DifferenceOptions); is(on_display_changed, Function({}, {})); is(run_later, Function({ Function({}, {}) }, {})); is(on_ready, Function({ Comparison }, {}))
	--: returns(Function({}, {}))
	local compared_content, search, missed_changes, is_over = edited_text.content, difference.new(base, edited_text.content, options), {}, false --: is(missed_changes, List(MissedChange))
	local unsubscribe = edited_text:subscribe_to_changes(function(from, to, text) missed_changes[#missed_changes + 1] = { start_byte = from, end_byte = to, inserted_text = text } end)
	local function run_step()
		--: returns()
		if is_over then return end
		if not search:run_next_step(LINES_PER_STEP) then return run_later(run_step) end
		is_over = true
		unsubscribe()
		local comparison = create_from_regions(edited_text, base, options, on_display_changed, compared_content, search.regions)
		comparison.max_compared_bytes = MAX_COMPARED_BYTES_PER_EDIT
		for _, one in ipairs(missed_changes) do comparison:update_after_edit(one.start_byte, one.end_byte, one.inserted_text) end
		on_ready(comparison)
	end
	run_later(run_step)
	return function()
		if not is_over then unsubscribe() end
		is_over = true
	end
end

function Comparison:update_after_edit(start_byte, end_byte, inserted_text)
	--: is(start_byte, Number); is(end_byte, Number); is(inserted_text, String)
	--: returns()
	local compared_content = pieces.replace_text_range(self.compared_content, start_byte, end_byte, inserted_text)
	local exceeds_limit = false
	self.regions, exceeds_limit = difference.update_regions(self.regions, self.base, compared_content, start_byte, end_byte, #inserted_text, self.difference_options, self.max_compared_bytes)
	self.is_rough = self.is_rough or exceeds_limit
	self.compared_content, self.revision = compared_content, self.revision + 1
	local offset_shift = #inserted_text - (end_byte - start_byte)
	for i, at in ipairs(self.shown_run_starts) do if at >= end_byte then self.shown_run_starts[i] = at + offset_shift elseif at > start_byte then self.shown_run_starts[i] = start_byte end end
end

-- Returns the index of the first region that ends after the offset, or that is empty in the edited text and at or after it. Returns one
-- more than the number of regions if there is none.
function Comparison:get_first_region_index(offset)
	--: is(offset, Number)
	--: returns(Number)
	local regions = self.regions
	local low, high = 1, #regions + 1
	while low < high do
		local middle = math.floor((low + high) / 2)
		local one = regions[middle]
		if one and (one.after_end_byte > offset or one.after_start_byte >= offset) then high = middle else low = middle + 1 end
	end
	return low
end

-- Returns the region after (direction 1) or before (-1) the offset, or nil.
function Comparison:get_adjacent_region(offset, direction)
	--: is(offset, Number); is(direction, Number)
	--: returns(Optional(difference.Region))
	local regions = self.regions
	local index = self:get_first_region_index(offset)
	if direction < 0 then return regions[index - 1] end
	local one = regions[index]
	if one and one.after_start_byte <= offset then return regions[index + 1] end
	return one
end

-- Returns the text of the region in the base, without the line break at its end.
function Comparison:get_base_text(region)
	--: is(region, difference.Region)
	--: returns(String)
	return (pieces.get_text_range(self.base, region.before_start_byte, region.before_end_byte):gsub("\r?\n$", ""))
end

-- Returns the ranges that differ within the two sides of the region, or nil if they have too little in common.
function Comparison:get_changed_words(region)
	--: is(region, difference.Region)
	--: returns(Optional(List(difference.Range)), Optional(List(difference.Range)))
	local words = self.words_by_region[region]
	if not words then
		local removed, added = nil, nil
		--: is(removed, Optional(List(difference.Range))); is(added, Optional(List(difference.Range)))
		if region.before_end_byte - region.before_start_byte + region.after_end_byte - region.after_start_byte <= difference.MAX_COMPARED_WORD_BYTES then
			removed, added = difference.compare_words(pieces.get_text_range(self.base, region.before_start_byte, region.before_end_byte), pieces.get_text_range(self.compared_content, region.after_start_byte, region.after_end_byte))
		end
		words = { removed = removed, added = added } --: is(words, ChangedWords)
		self.words_by_region[region] = words
	end
	return words.removed, words.added
end

-- Replaces the region with the text of the base, as one edit.
function Comparison:revert_region(region)
	--: is(region, difference.Region)
	--: returns()
	if not self.edited_text.can_change then return end
	local base_text = pieces.get_text_range(self.base, region.before_start_byte, region.before_end_byte)
	self.edited_text:replace(region.after_start_byte, region.after_end_byte, base_text, "revert", region.after_start_byte, region.after_start_byte)
end

-- Call this after these bytes of the base were replaced.
function Comparison:replace_base_range(start_byte, end_byte, inserted_text)
	--: is(start_byte, Number); is(end_byte, Number); is(inserted_text, String)
	--: returns()
	self.base = pieces.replace_text_range(self.base, start_byte, end_byte, inserted_text)
	local coloring = self.coloring
	if coloring then coloring:on_text_replaced(start_byte, end_byte, inserted_text) end
	self:set_difference_options(self.difference_options)
end

-- Returns the offset in the base that corresponds to this one in the edited text.
function Comparison:map_to_base(offset)
	--: is(offset, Number)
	--: returns(Number)
	local index = self:get_first_region_index(offset)
	local one = self.regions[index]
	if one and one.after_start_byte <= offset and offset < one.after_end_byte then return min(one.before_end_byte, one.before_start_byte + offset - one.after_start_byte) end
	if one and one.after_end_byte <= offset then index = index + 1 end
	local last = self.regions[index - 1]
	return min(self.base.byte_count, offset + (last and last.before_end_byte - last.after_end_byte or 0))
end

-- Compares the whole texts again.
function Comparison:set_difference_options(options)
	--: is(options, difference.DifferenceOptions)
	--: returns()
	local search = difference.new(self.base, self.compared_content, options)
	while not search:run_next_step(1e9) do end
	self.difference_options, self.regions, self.revision = options, search.regions, self.revision + 1
	self.on_display_changed()
end

-- Returns the runs of unchanged lines that can be hidden. CONTEXT_LINE_COUNT lines next to each change and runs with a selection stay
-- visible.
function Comparison:list_unchanged_runs()
	--: returns(List(UnchangedRun))
	local runs, content, previous_region_end = {}, self.compared_content, 0
	--: is(runs, List(UnchangedRun))
	local regions = self.regions
	-- Without any change, there is nothing to look for between the runs either.
	if #regions == 0 then return runs end
	local function get_line_number(offset)
		--: is(offset, Number)
		--: returns(Number)
		return (pieces.get_measured_values_before(content, offset, pieces.line_and_utf16_measure)[1] or 0) + 1
	end
	for i = 1, #regions + 1 do
		local one = regions[i]
		local first_line_number = get_line_number(previous_region_end) + (i > 1 and CONTEXT_LINE_COUNT or 0)
		local end_line_number = one and get_line_number(one.after_start_byte) - CONTEXT_LINE_COUNT or get_line_number(content.byte_count)
		if end_line_number - first_line_number >= MIN_HIDDEN_LINE_COUNT then
			local start_byte, end_byte = pieces.get_line_start(content, first_line_number), pieces.get_line_start(content, end_line_number)
			local is_shown = false
			for _, place in ipairs(self.shown_run_starts) do is_shown = is_shown or place >= start_byte and place < end_byte end
			for _, selection in ipairs(self.edited_text.selected) do
				local selection_start, selection_end = min(selection.anchor, selection.caret), max(selection.anchor, selection.caret)
				is_shown = is_shown or selection_start < end_byte and selection_end >= start_byte
			end
			if not is_shown then runs[#runs + 1] = { start_byte = start_byte, end_byte = end_byte, hidden_line_count = end_line_number - first_line_number } end
		end
		if one then previous_region_end = one.after_end_byte end
	end
	return runs
end

-- Shows the run that begins there from now on.
function Comparison:show_unchanged_run(run_start_byte)
	--: is(run_start_byte, Number)
	--: returns()
	self.shown_run_starts[#self.shown_run_starts + 1], self.revision = run_start_byte, self.revision + 1
	self.on_display_changed()
end

function Comparison:close()
	--: returns()
	local unsubscribe = self.unsubscribe
	if unsubscribe then unsubscribe() end
	local coloring, on_closed = self.coloring, self.on_closed
	if coloring then coloring:close() end
	if on_closed then on_closed() end
	self.unsubscribe, self.coloring, self.on_closed = nil, nil, nil
end

M.Comparison = Comparison

return M
