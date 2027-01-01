-- Which lines of a text are folded. A line can be folded if the lines below it are indented more. Those are hidden then, up to the last
-- one. This is right for almost all code, without knowing its language, and only has to read the lines in question. It doesn't recognize a
-- block that contains a line with less indentation, such as a string of several lines or an `#if`: that line ends the fold.
--
-- What an edit does never depends on what is folded. An edit opens the folds that it changes.
local edits = require("text.edit")
local pieces = require("text.piece_tree")

local M = {}

local max, min = math.max, math.min

-- How many bytes are read at once. The first read is small, as most questions are about a few lines.
local MIN_READ_BYTES, MAX_READ_BYTES = 1024, 65536
-- After more empty lines than this, can_fold returns false.
local MAX_EMPTY_LINE_COUNT = 100
-- The width of a tab in the indentation. Only matters where tabs and spaces are mixed.
local TAB_WIDTH = 4

-- The hidden bytes, which are whole lines with their line breaks. A last line without a line break stays visible.
--: Fold = { start_byte = Number, end_byte = Number, hidden_line_count = Number }
--: SelectedRange = { start_byte = Number, end_byte = Number }

local function get_line_start_byte(content, offset)
	--: is(content, pieces.PieceTree); is(offset, Number)
	--: returns(Number)
	return pieces.get_line_start(content, (pieces.get_measured_values_before(content, offset, pieces.line_and_utf16_measure)[1] or 0) + 1)
end

-- Calls on_line(line_start, indentation_width) for each line from the one that begins at line_start_byte, until it returns true.
-- indentation_width: In columns, or nil for an empty line. Returns whether on_line returned true.
local function for_each_line_from(content, line_start_byte, on_line)
	--: is(content, pieces.PieceTree); is(line_start_byte, Number); is(on_line, Function({ Number, Optional(Number) }, { Boolean }))
	--: returns(Boolean)
	local read_byte_count = MIN_READ_BYTES
	while line_start_byte < content.byte_count do
		local text = pieces.get_text_range(content, line_start_byte, line_start_byte + read_byte_count)
		local is_text_end, line_start_position = line_start_byte + #text >= content.byte_count, 1
		while line_start_position <= #text do
			local _, indentation_end = text:find("^[ \t]*", line_start_position)
			indentation_end = indentation_end or line_start_position - 1
			local line_break_position = text:find("[\r\n]", indentation_end + 1)
			-- A line that is cut off is read again from its start. A CR at the end can be the start of a CR LF.
			if not is_text_end and (not line_break_position or line_break_position == #text) and line_start_position > 1 then break end
			-- Only indentation was read so far.
			if not is_text_end and indentation_end == #text and read_byte_count < MAX_READ_BYTES then break end
			local indentation_width = nil --: is(indentation_width, Optional(Number))
			if line_break_position ~= indentation_end + 1 and indentation_end < #text then
				local tab_count = 0
				for _ in text:sub(line_start_position, indentation_end):gmatch("\t") do tab_count = tab_count + 1 end
				indentation_width = indentation_end - line_start_position + 1 + tab_count * (TAB_WIDTH - 1)
			end
			if on_line(line_start_byte + line_start_position - 1, indentation_width) then return true end
			if not line_break_position or not is_text_end and line_break_position == #text then
				local cut_line_start = line_start_byte + line_start_position - 1
				local next_line_start = pieces.get_line_start(content, (pieces.get_measured_values_before(content, cut_line_start, pieces.line_and_utf16_measure)[1] or 0) + 2)
				if next_line_start <= cut_line_start then return false end
				line_start_byte, line_start_position, text = next_line_start, 1, ""
				break
			end
			line_start_position = line_break_position + (text:sub(line_break_position, line_break_position + 1) == "\r\n" and 2 or 1)
		end
		line_start_byte, read_byte_count = line_start_byte + line_start_position - 1, min(read_byte_count * 8, MAX_READ_BYTES)
		if text ~= "" and is_text_end then return false end
	end
	return false
end

-- A line that can have folded lines below it. hidden_start_byte, line_index: Where the next line begins, and its index.
-- hidden_start_byte is -1 until that is known.
--: OpenBlock = { indentation_width = Number, hidden_start_byte = Number, line_index = Number }

-- Returns what can be folded from the line that begins at line_start_byte: only below that line, or everywhere up to the end of the text.
local function find_folds(content, line_start_byte, is_only_first_line)
	--: is(content, pieces.PieceTree); is(line_start_byte, Number); is(is_only_first_line, Boolean)
	--: returns(List(Fold))
	local folds, open_blocks, line_index = {}, {}, 0 --: is(folds, List(Fold)); is(open_blocks, List(OpenBlock))
	-- is_line_open: Whether the previous line has content. Its end isn't known until the next line begins. last_line_end: Where the last
	-- such line ended.
	local is_line_open, last_line_end, last_line_end_index = false, line_start_byte, 0
	local function close_blocks(indentation_width)
		--: is(indentation_width, Number)
		--: returns()
		local last_block = open_blocks[#open_blocks]
		while last_block and last_block.indentation_width >= indentation_width do
			open_blocks[#open_blocks] = nil
			if last_line_end > last_block.hidden_start_byte and last_block.hidden_start_byte >= 0 then folds[#folds + 1] = { start_byte = last_block.hidden_start_byte, end_byte = last_line_end, hidden_line_count = last_line_end_index - last_block.line_index } end
			last_block = open_blocks[#open_blocks]
		end
	end
	local function begin_line(line_start)
		--: is(line_start, Number)
		--: returns()
		if not is_line_open then return end
		is_line_open, last_line_end, last_line_end_index = false, line_start, line_index
		local last_block = open_blocks[#open_blocks]
		if last_block and last_block.hidden_start_byte < 0 then last_block.hidden_start_byte, last_block.line_index = line_start, line_index end
	end
	local is_done = for_each_line_from(content, line_start_byte, function(line_start, indentation_width)
		begin_line(line_start)
		if indentation_width then
			close_blocks(indentation_width)
			if is_only_first_line and line_index > 0 and #open_blocks == 0 then return true end
			if not is_only_first_line or line_index == 0 then open_blocks[#open_blocks + 1] = { indentation_width = indentation_width, hidden_start_byte = -1, line_index = 0 } end
			is_line_open = true
		elseif is_only_first_line and line_index == 0 then return true end
		line_index = line_index + 1
		return false
	end)
	if not is_done then
		-- A last line without a line break can't be hidden (text.virtualized_layout).
		local last_character = pieces.get_text_range(content, content.byte_count - 1, content.byte_count)
		if last_character == "\n" or last_character == "\r" then begin_line(content.byte_count) end
		close_blocks(0)
	end
	table.sort(folds, function(a, b) return a.start_byte < b.start_byte end)
	return folds
end

local Folding = {}
Folding.__index = Folding

-- on_display_changed(): Is called when something is shown differently without an edit. revision changes with every change of the folds.
function M.new(edited_text, on_display_changed)
	--: is(edited_text, edits.Text); is(on_display_changed, Function({}, {}))
	--: returns(Folding)
	local folds, unsubscribe = {}, nil --: is(folds, List(Fold)); is(unsubscribe, Optional(Function({}, {})))
	local self = setmetatable({ edited_text = edited_text, on_display_changed = on_display_changed, folds = folds, revision = 0, last_selections = edited_text.selected, unsubscribe = unsubscribe }, Folding)
	self.unsubscribe = edited_text:subscribe_to_changes(function(from, to, text) self:update_after_edit(from, to, text) end)
	return self
end

function Folding:update_after_edit(start_byte, end_byte, inserted_text)
	--: is(start_byte, Number); is(end_byte, Number); is(inserted_text, String)
	--: returns()
	if #self.folds == 0 then return end
	local remaining_folds, offset_shift, has_break = {}, #inserted_text - (end_byte - start_byte), inserted_text:find("[\r\n]") ~= nil --: is(remaining_folds, List(Fold))
	for _, one in ipairs(self.folds) do
		-- A line break at the end of the line above would leave the fold below another line. Before that end, there can be a CR LF.
		local is_touched = start_byte < one.end_byte and (end_byte >= one.start_byte or has_break and end_byte >= one.start_byte - 2)
		if not is_touched then
			-- Text that is inserted at the end of the line above moves the fold as well.
			if end_byte <= one.start_byte then remaining_folds[#remaining_folds + 1] = { start_byte = one.start_byte + offset_shift, end_byte = one.end_byte + offset_shift, hidden_line_count = one.hidden_line_count } else remaining_folds[#remaining_folds + 1] = one end
		end
	end
	self.folds, self.revision = remaining_folds, self.revision + 1
end

-- Returns the outermost folds, in order. They can contain others, which stay folded when these are opened.
function Folding:list_outermost_folds()
	--: returns(List(Fold))
	local outermost_folds, last_end_byte = {}, 0 --: is(outermost_folds, List(Fold))
	for _, one in ipairs(self.folds) do
		if one.start_byte >= last_end_byte then outermost_folds[#outermost_folds + 1], last_end_byte = one, one.end_byte end
	end
	return outermost_folds
end

-- Opens the folds that a selection has reached. Has to be called before the folds are shown.
function Folding:open_folds_at_selections()
	--: returns()
	local edited_text = self.edited_text
	if self.last_selections == edited_text.selected then return end
	self.last_selections = edited_text.selected
	if #self.folds == 0 then return end
	local selected_ranges, remaining_folds, index = {}, {}, 1 --: is(selected_ranges, List(SelectedRange)); is(remaining_folds, List(Fold))
	for i, one in ipairs(edited_text:list_selections_in_order()) do selected_ranges[i] = { start_byte = min(one.anchor, one.caret), end_byte = max(one.anchor, one.caret) } end
	for _, one in ipairs(self.folds) do
		local selected_range = selected_ranges[index]
		while selected_range and selected_range.end_byte < one.start_byte do
			index = index + 1
			selected_range = selected_ranges[index]
		end
		if not selected_range or selected_range.start_byte >= one.end_byte then remaining_folds[#remaining_folds + 1] = one end
	end
	if #remaining_folds ~= #self.folds then self.folds, self.revision = remaining_folds, self.revision + 1 end
end

-- Adds the folds, and moves selections out of them to the end of the line above. Returns whether there were new ones.
local function add_folds(self, new_folds)
	--: is(self, Folding); is(new_folds, List(Fold))
	--: returns(Boolean)
	local edited_text, is_start_folded, all_folds = self.edited_text, {}, {} --: is(is_start_folded, Set(Number)); is(all_folds, List(Fold))
	for _, one in ipairs(self.folds) do is_start_folded[one.start_byte], all_folds[#all_folds + 1] = true, one end
	for _, one in ipairs(new_folds) do if not is_start_folded[one.start_byte] then all_folds[#all_folds + 1] = one end end
	if #all_folds == #self.folds then return false end
	table.sort(all_folds, function(a, b) return a.start_byte < b.start_byte end)
	self.folds, self.revision = all_folds, self.revision + 1
	local outermost_folds, new_selections, is_moved = self:list_outermost_folds(), {}, false --: is(new_selections, List(edits.Selection))
	for i, one in ipairs(edited_text.selected) do
		new_selections[i] = one
		local start_byte, end_byte = min(one.anchor, one.caret), max(one.anchor, one.caret)
		for _, fold in ipairs(outermost_folds) do
			if start_byte < fold.end_byte and end_byte >= fold.start_byte then
				local preceding_bytes = pieces.get_text_range(edited_text.content, fold.start_byte - 2, fold.start_byte)
				local line_end = fold.start_byte - (preceding_bytes == "\r\n" and 2 or 1)
				new_selections[i], is_moved = { anchor = line_end, caret = line_end }, true
				break
			end
		end
	end
	if is_moved then edited_text:select_ranges(new_selections) end
	self.last_selections = edited_text.selected
	self.on_display_changed()
	return true
end

-- Returns whether there is something to fold below the line that begins at line_start_byte.
function Folding:can_fold(line_start_byte)
	--: is(line_start_byte, Number)
	--: returns(Boolean)
	local own_indentation_width, has_deeper_line, line_count = nil, false, 0 --: is(own_indentation_width, Optional(Number))
	for_each_line_from(self.edited_text.content, line_start_byte, function(_, indentation_width)
		if line_count == 0 then own_indentation_width = indentation_width elseif indentation_width then
			has_deeper_line = own_indentation_width ~= nil and indentation_width > own_indentation_width
			return true
		end
		line_count = line_count + 1
		return own_indentation_width == nil or line_count > MAX_EMPTY_LINE_COUNT
	end)
	return has_deeper_line
end

-- Returns the fold directly below the line that begins at line_start_byte.
local function find_fold_below(self, line_start_byte)
	--: is(self, Folding); is(line_start_byte, Number)
	--: returns(Optional(Fold))
	local content = self.edited_text.content
	local next_line_start = pieces.get_line_start(content, (pieces.get_measured_values_before(content, line_start_byte, pieces.line_and_utf16_measure)[1] or 0) + 2)
	for _, one in ipairs(self.folds) do if one.start_byte == next_line_start then return one end end
	return nil
end

function Folding:get_fold_below(line_start_byte)
	--: is(line_start_byte, Number)
	--: returns(Optional(Fold))
	return find_fold_below(self, line_start_byte)
end

-- Returns what would be folded with the line that begins at line_start_byte, or nil. Reads no further than the first line after
-- max_start_byte. hidden_line_count of the result is 0.
function Folding:get_foldable_range(line_start_byte, max_start_byte)
	--: is(line_start_byte, Number); is(max_start_byte, Number)
	--: returns(Optional(Fold))
	local own_indentation_width, start_byte, last_line_start, is_first = nil, nil, line_start_byte, true --: is(own_indentation_width, Optional(Number)); is(start_byte, Optional(Number))
	local is_done = for_each_line_from(self.edited_text.content, line_start_byte, function(line_start, indentation_width)
		if is_first then
			own_indentation_width, is_first = indentation_width, false
			return own_indentation_width == nil
		end
		start_byte = start_byte or line_start
		if indentation_width and own_indentation_width and indentation_width <= own_indentation_width or line_start > max_start_byte then return true end
		-- Empty lines at the end are not folded. They only count if a line with more indentation follows.
		if indentation_width then last_line_start = line_start end
		return false
	end)
	local hidden_start_byte = start_byte
	if not own_indentation_width or not hidden_start_byte or last_line_start < hidden_start_byte then return nil end
	-- last_line_start is where the last line begins, not where it ends.
	local content = self.edited_text.content
	local last_line_end = pieces.get_line_start(content, (pieces.get_measured_values_before(content, last_line_start, pieces.line_and_utf16_measure)[1] or 0) + 2)
	return { start_byte = hidden_start_byte, end_byte = last_line_end > last_line_start and last_line_end or is_done and last_line_start or content.byte_count, hidden_line_count = 0 }
end

-- Folds the lines below the line at the offset, or else the innermost block around it. Returns whether anything was folded.
function Folding:fold(offset)
	--: is(offset, Number)
	--: returns(Boolean)
	local content = self.edited_text.content
	local line_start = get_line_start_byte(content, offset)
	local enclosing_indentation_width = math.huge
	if not find_fold_below(self, line_start) then
		local own_folds = find_folds(content, line_start, true)
		if #own_folds > 0 then return add_folds(self, own_folds) end
	end
	for_each_line_from(content, line_start, function(_, indentation_width)
		enclosing_indentation_width = indentation_width or math.huge
		return true
	end)
	-- Goes up, each time to a line with less indentation.
	while line_start > 0 and enclosing_indentation_width > 0 do
		line_start = get_line_start_byte(content, line_start - 1)
		local own_indentation_width = nil --: is(own_indentation_width, Optional(Number))
		for_each_line_from(content, line_start, function(_, indentation_width)
			own_indentation_width = indentation_width
			return true
		end)
		if own_indentation_width and own_indentation_width < enclosing_indentation_width then
			enclosing_indentation_width = own_indentation_width
			local found_folds = find_folds(content, line_start, true)
			local outermost_fold = found_folds[1]
			if outermost_fold and offset < outermost_fold.end_byte and not find_fold_below(self, line_start) then return add_folds(self, found_folds) end
		end
	end
	return false
end

-- Opens the fold below the line at the offset. Returns whether there was one.
function Folding:unfold(offset)
	--: is(offset, Number)
	--: returns(Boolean)
	local fold_to_open = find_fold_below(self, get_line_start_byte(self.edited_text.content, offset))
	if not fold_to_open then return false end
	local remaining_folds = {} --: is(remaining_folds, List(Fold))
	for _, other in ipairs(self.folds) do if other ~= fold_to_open then remaining_folds[#remaining_folds + 1] = other end end
	self.folds, self.revision = remaining_folds, self.revision + 1
	self.on_display_changed()
	return true
end

-- Opens or folds only what is directly below the line at the offset. Returns whether anything changed.
function Folding:toggle(offset)
	--: is(offset, Number)
	--: returns(Boolean)
	if self:unfold(offset) then return true end
	return add_folds(self, find_folds(self.edited_text.content, get_line_start_byte(self.edited_text.content, offset), true))
end

function Folding:fold_all()
	--: returns(Boolean)
	return add_folds(self, find_folds(self.edited_text.content, 0, false))
end

function Folding:unfold_all()
	--: returns(Boolean)
	if #self.folds == 0 then return false end
	self.folds, self.revision = {}, self.revision + 1
	self.on_display_changed()
	return true
end

-- Returns where the lines begin that have a fold below them, for restore_folds.
function Folding:list_folded_line_starts()
	--: returns(List(Number))
	local line_starts, content = {}, self.edited_text.content --: is(line_starts, List(Number))
	for i, one in ipairs(self.folds) do line_starts[i] = get_line_start_byte(content, one.start_byte - 1) end
	return line_starts
end

-- Folds again what list_folded_line_starts returned for the same text. Ignores offsets where no line begins.
function Folding:restore_folds(line_starts)
	--: is(line_starts, List(Number))
	--: returns()
	local restored_folds, content = {}, self.edited_text.content --: is(restored_folds, List(Fold))
	for _, at in ipairs(line_starts) do
		if at >= 0 and at < content.byte_count and at % 1 == 0 and get_line_start_byte(content, at) == at then
			for _, one in ipairs(find_folds(content, at, true)) do restored_folds[#restored_folds + 1] = one end
		end
	end
	add_folds(self, restored_folds)
end

function Folding:close()
	--: returns()
	local unsubscribe = self.unsubscribe
	if unsubscribe then unsubscribe() end
	self.unsubscribe = nil
end

M.Folding = Folding

return M
