-- Edits of whole lines, for all selections of a text at once. Each is one undo step. A line belongs to a selection if a part of it is
-- selected or the caret is in it. A selection that ends at the start of a line doesn't include that line.
--
-- Each function that edits returns whether it changed anything.
local edits = require("text.edit")
local pieces = require("text.piece_tree")

local M = {}

local max, min = math.max, math.min

-- More edits than this are merged to one that replaces everything between the first and the last, because the layout and the syntax
-- highlighting are notified of each one.
local MAX_SEPARATE_EDITS = 200
-- How much of a text is read to detect its indentation.
local INDENTATION_SAMPLE_BYTES = 65536

-- Whole lines, with the line break of the last one.
--: LineBlock = { start_byte = Number, end_byte = Number }
--: CommentMarkers = { line_comment_marker = Optional(String), block_comment_markers = Optional(List(String)) }
-- What a language has for blocks besides brackets. Words are only found as whole words, and can also be signs such as ":".
--   block_opening_words: A line that ends with one of these opens a block.
--   block_head_words: These open a block in a line that has none of block_closing_words after them.
--   block_closing_words: A line that begins with one of these is outside of the block again.
--: BlockWords = { block_opening_words = List(String), block_head_words = List(String), block_closing_words = List(String) }
-- indentation_unit: One level of indentation.
--: CodeLines = { indentation_unit = String, line_comment_marker = Optional(String), block_words = Optional(BlockWords) }

local function get_line_start_byte(content, offset)
	--: is(content, pieces.PieceTree); is(offset, Number)
	--: returns(Number)
	return pieces.get_line_start(content, (pieces.get_measured_values_before(content, offset, pieces.line_and_utf16_measure)[1] or 0) + 1)
end

local function get_line_end_byte(content, offset)
	--: is(content, pieces.PieceTree); is(offset, Number)
	--: returns(Number)
	return pieces.get_line_start(content, (pieces.get_measured_values_before(content, offset, pieces.line_and_utf16_measure)[1] or 0) + 2)
end

local function list_line_blocks(edited_text)
	--: is(edited_text, edits.Text)
	--: returns(List(LineBlock))
	local blocks, content = {}, edited_text.content --: is(blocks, List(LineBlock))
	for _, one in ipairs(edited_text:list_selections_in_order()) do
		local start_byte, end_byte = min(one.anchor, one.caret), max(one.anchor, one.caret)
		local block_start = get_line_start_byte(content, start_byte)
		local block_end = end_byte > start_byte and get_line_start_byte(content, end_byte) == end_byte and end_byte or get_line_end_byte(content, end_byte)
		local previous_block = blocks[#blocks]
		if previous_block and block_start <= previous_block.end_byte and block_end > block_start then previous_block.end_byte = max(previous_block.end_byte, block_end)
		else blocks[#blocks + 1] = { start_byte = block_start, end_byte = block_end } end
	end
	return blocks
end

local function get_final_line_break(text)
	--: is(text, String)
	--: returns(String)
	return text:match("\r?\n$") or text:match("\r$") or ""
end

-- Returns where a position is after these replacements. is_after_insertion: Whether it goes after text that is inserted exactly there.
local function map_offset(offset, replacements, is_after_insertion)
	--: is(offset, Number); is(replacements, List(edits.TextReplacement)); is(is_after_insertion, Boolean)
	--: returns(Number)
	local offset_shift = 0
	for _, one in ipairs(replacements) do
		local end_byte = one.pos + #one.removed
		if one.pos > offset or one.pos == offset and (not is_after_insertion or #one.removed > 0) then break end
		if end_byte > offset then return one.pos + offset_shift + min(offset - one.pos, #one.inserted) end
		offset_shift = offset_shift + #one.inserted - #one.removed
	end
	return offset + offset_shift
end

-- Merges more than MAX_SEPARATE_EDITS replacements to one with the same result.
local function merge_many_replacements(content, replacements)
	--: is(content, pieces.PieceTree); is(replacements, List(edits.TextReplacement))
	--: returns(List(edits.TextReplacement))
	local first_replacement, last_replacement = replacements[1], replacements[#replacements]
	if #replacements <= MAX_SEPARATE_EDITS or not first_replacement or not last_replacement then return replacements end
	local start_byte, end_byte, copied_end_byte, inserted_parts = first_replacement.pos, last_replacement.pos + #last_replacement.removed, first_replacement.pos, {} --: is(inserted_parts, List(String))
	for _, one in ipairs(replacements) do
		inserted_parts[#inserted_parts + 1], inserted_parts[#inserted_parts + 2] = pieces.get_text_range(content, copied_end_byte, one.pos), one.inserted
		copied_end_byte = one.pos + #one.removed
	end
	return { { pos = start_byte, removed = pieces.get_text_range(content, start_byte, end_byte), inserted = table.concat(inserted_parts) } }
end

-- Applies the replacements. The selections move with their text, or to where map_selection_offset(offset, is_after_insertion) says.
local function apply_replacements(edited_text, replacements, edit_category, map_selection_offset)
	--: is(edited_text, edits.Text); is(replacements, List(edits.TextReplacement)); is(edit_category, String); is(map_selection_offset, Optional(Function({ Number, Boolean }, { Number })))
	--: returns(Boolean)
	if #replacements == 0 or not edited_text.can_change then return false end
	local new_selections = {} --: is(new_selections, List(edits.Selection))
	for i, one in ipairs(edited_text.selected) do
		local is_caret = one.anchor == one.caret
		local function map_selection_end(offset, is_selection_start)
			--: is(offset, Number); is(is_selection_start, Boolean)
			local is_after_insertion = is_caret or not is_selection_start
			if map_selection_offset then return map_selection_offset(offset, is_after_insertion) end
			return map_offset(offset, replacements, is_after_insertion)
		end
		new_selections[i] = { anchor = map_selection_end(one.anchor, one.anchor <= one.caret), caret = map_selection_end(one.caret, one.caret < one.anchor) }
	end
	edited_text:replace_ranges(merge_many_replacements(edited_text.content, replacements), edit_category, new_selections)
	return true
end

-- Calls on_line(line_start, text) for each selected line. The text doesn't include the line break.
local function for_each_line(edited_text, on_line)
	--: is(edited_text, edits.Text); is(on_line, Function({ Number, String }, {}))
	--: returns()
	for _, block in ipairs(list_line_blocks(edited_text)) do
		local block_start, text = block.start_byte, edited_text:get_text_range(block.start_byte, block.end_byte)
		local line_start_position = 1
		while line_start_position <= #text or line_start_position == 1 do
			local line_break_position, line_end_position = text:find("\r?\n", line_start_position)
			if not line_break_position or not line_end_position then line_break_position, line_end_position = #text + 1, #text end
			on_line(block_start + line_start_position - 1, text:sub(line_start_position, line_break_position - 1))
			line_start_position = line_end_position + 1
			if line_start_position == 1 then break end
		end
	end
end

-- Swaps the lines with the one above (direction -1) or below (1).
function M.move_lines(edited_text, direction)
	--: is(edited_text, edits.Text); is(direction, Number)
	--: returns(Boolean)
	local content, blocks, replacements, offset_shift_by_block = edited_text.content, list_line_blocks(edited_text), {}, {} --: is(replacements, List(edits.TextReplacement)); is(offset_shift_by_block, List(Number))
	local length = edited_text:length()
	for i, block in ipairs(blocks) do
		local block_text = edited_text:get_text_range(block.start_byte, block.end_byte)
		if direction < 0 then
			if block.start_byte == 0 then return false end
			local line_start = get_line_start_byte(content, block.start_byte - 1)
			local neighbor_line = edited_text:get_text_range(line_start, block.start_byte)
			local line_break = get_final_line_break(neighbor_line)
			-- The last line of a text has no line break, so it gets that of the other line.
			local inserted = get_final_line_break(block_text) == "" and line_break .. neighbor_line:sub(1, -#line_break - 1) or neighbor_line
			replacements[#replacements + 1] = { pos = line_start, removed = neighbor_line, inserted = "" }
			replacements[#replacements + 1] = { pos = block.end_byte, removed = "", inserted = inserted }
			offset_shift_by_block[i] = -#neighbor_line
		else
			local line_end = block.end_byte < length and get_line_end_byte(content, block.end_byte) or block.end_byte
			local line_break = get_final_line_break(block_text)
			if block.end_byte >= length and line_break == "" then return false end
			local neighbor_line = edited_text:get_text_range(block.end_byte, line_end)
			local is_last_line = get_final_line_break(neighbor_line) == ""
			-- Lines can't be moved below an empty line at the end.
			if is_last_line and neighbor_line == "" then return false end
			local inserted = is_last_line and neighbor_line .. line_break or neighbor_line
			replacements[#replacements + 1] = { pos = block.start_byte, removed = "", inserted = inserted }
			replacements[#replacements + 1] = is_last_line and { pos = block.end_byte - #line_break, removed = line_break .. neighbor_line, inserted = "" } or { pos = block.end_byte, removed = neighbor_line, inserted = "" }
			offset_shift_by_block[i] = #inserted
		end
	end
	return apply_replacements(edited_text, replacements, "lines", function(offset)
		for i, block in ipairs(blocks) do
			if offset >= block.start_byte and (offset < block.end_byte or offset == block.end_byte and (i == #blocks or edited_text:get_text_range(offset - 1, offset) ~= "\n")) then return offset + (offset_shift_by_block[i] or 0) end
		end
		-- A selection that ends at the start of the next line.
		for i, block in ipairs(blocks) do if offset == block.end_byte then return offset + (offset_shift_by_block[i] or 0) end end
		return offset
	end)
end

-- Inserts a copy below, and selects it.
function M.duplicate_lines(edited_text)
	--: is(edited_text, edits.Text)
	--: returns(Boolean)
	local replacements, blocks = {}, list_line_blocks(edited_text) --: is(replacements, List(edits.TextReplacement))
	for i, block in ipairs(blocks) do
		local block_text = edited_text:get_text_range(block.start_byte, block.end_byte)
		local line_break = get_final_line_break(block_text)
		if line_break == "" then
			local previous_line_break = get_final_line_break(edited_text:get_text_range(max(0, block.start_byte - 2), block.start_byte))
			replacements[i] = { pos = block.end_byte, removed = "", inserted = (previous_line_break ~= "" and previous_line_break or "\n") .. block_text }
		else replacements[i] = { pos = block.end_byte, removed = "", inserted = block_text } end
	end
	return apply_replacements(edited_text, replacements, "lines", function(offset)
		local offset_shift = 0
		for i, block in ipairs(blocks) do
			local replacement = replacements[i]
			local inserted_byte_count = replacement and #replacement.inserted or 0
			if offset <= block.end_byte then return offset + offset_shift + inserted_byte_count end
			offset_shift = offset_shift + inserted_byte_count
		end
		return offset + offset_shift
	end)
end

function M.delete_lines(edited_text)
	--: is(edited_text, edits.Text)
	--: returns(Boolean)
	local replacements = {} --: is(replacements, List(edits.TextReplacement))
	for _, block in ipairs(list_line_blocks(edited_text)) do
		local start_byte, removed_text = block.start_byte, edited_text:get_text_range(block.start_byte, block.end_byte)
		-- Together with the last line, the line break before it is deleted.
		if get_final_line_break(removed_text) == "" and start_byte > 0 then
			local previous_line_break = get_final_line_break(edited_text:get_text_range(max(0, start_byte - 2), start_byte))
			local last_replacement = replacements[#replacements]
			if not last_replacement or last_replacement.pos + #last_replacement.removed < start_byte then start_byte, removed_text = start_byte - #previous_line_break, previous_line_break .. removed_text end
		end
		if removed_text ~= "" then replacements[#replacements + 1] = { pos = start_byte, removed = removed_text, inserted = "" } end
	end
	return apply_replacements(edited_text, replacements, "lines", nil)
end

-- Skips empty lines.
function M.indent_lines(edited_text, indentation_unit)
	--: is(edited_text, edits.Text); is(indentation_unit, String)
	--: returns(Boolean)
	local replacements = {} --: is(replacements, List(edits.TextReplacement))
	for_each_line(edited_text, function(line_start, text)
		if text:find("%S") then replacements[#replacements + 1] = { pos = line_start, removed = "", inserted = indentation_unit } end
	end)
	return apply_replacements(edited_text, replacements, "lines", nil)
end

-- Removes a tab or up to max_space_count spaces from each line.
function M.outdent_lines(edited_text, max_space_count)
	--: is(edited_text, edits.Text); is(max_space_count, Number)
	--: returns(Boolean)
	local replacements = {} --: is(replacements, List(edits.TextReplacement))
	for_each_line(edited_text, function(line_start, text)
		local spaces = text:match("^ *") or ""
		local removed = text:sub(1, 1) == "\t" and "\t" or spaces:sub(1, max_space_count)
		if #spaces > 0 and #spaces < max_space_count and text:sub(#spaces + 1, #spaces + 1) == "\t" then removed = spaces .. "\t" end
		if removed ~= "" then replacements[#replacements + 1] = { pos = line_start, removed = removed, inserted = "" } end
	end)
	return apply_replacements(edited_text, replacements, "lines", nil)
end

-- Joins the line with the next one, or all lines of a selection.
function M.join_lines(edited_text)
	--: is(edited_text, edits.Text)
	--: returns(Boolean)
	local replacements, length = {}, edited_text:length() --: is(replacements, List(edits.TextReplacement))
	for _, one in ipairs(edited_text:list_selections_in_order()) do
		local start_byte, end_byte = min(one.anchor, one.caret), max(one.anchor, one.caret)
		local line_end = get_line_end_byte(edited_text.content, start_byte)
		repeat
			local last_replacement = replacements[#replacements]
			local text_around_line_end = edited_text:get_text_range(max(0, line_end - 2), line_end)
			local line_break = get_final_line_break(text_around_line_end)
			if line_break ~= "" and not (last_replacement and last_replacement.pos >= line_end - #line_break) then
				local next_indentation = edited_text:get_text_range(line_end, min(length, line_end + 1000)):match("^[ \t]*") or ""
				local previous_character = edited_text:get_text_range(line_end - #line_break - 1, line_end - #line_break)
				local next_character = edited_text:get_text_range(line_end + #next_indentation, line_end + #next_indentation + 1)
				local needs_space = previous_character:find("%S") and next_character:find("%S")
				replacements[#replacements + 1] = { pos = line_end - #line_break, removed = line_break .. next_indentation, inserted = needs_space and " " or "" }
			end
			local next_line_end = get_line_end_byte(edited_text.content, line_end)
			local is_last_line = next_line_end <= line_end or next_line_end >= end_byte
			line_end = next_line_end
		until is_last_line
	end
	return apply_replacements(edited_text, replacements, "lines", nil)
end

-- Comments the lines out, or removes the comment markers if all of the lines have them already.
function M.toggle_comment(edited_text, comment_markers)
	--: is(edited_text, edits.Text); is(comment_markers, CommentMarkers)
	--: returns(Boolean)
	local lines, are_all_commented, min_indentation_length = {}, true, math.huge
	--: LineToComment = { start_byte = Number, text = String }
	--: is(lines, List(LineToComment))
	local block_comment_markers = comment_markers.block_comment_markers
	local opening_marker, closing_marker = comment_markers.line_comment_marker or block_comment_markers and block_comment_markers[1] or "", not comment_markers.line_comment_marker and block_comment_markers and block_comment_markers[2] or ""
	if opening_marker == "" then return false end
	for_each_line(edited_text, function(line_start, text)
		local indentation, line_content = text:match("^([ \t]*)(.-)[ \t]*$")
		if not indentation or not line_content or line_content == "" then return end
		lines[#lines + 1], min_indentation_length = { start_byte = line_start, text = text }, min(min_indentation_length, #indentation)
		are_all_commented = are_all_commented and line_content:sub(1, #opening_marker) == opening_marker and (closing_marker == "" or #line_content >= #opening_marker + #closing_marker and line_content:sub(-#closing_marker) == closing_marker)
	end)
	local replacements = {} --: is(replacements, List(edits.TextReplacement))
	for _, line in ipairs(lines) do
		local indentation, line_content = line.text:match("^([ \t]*)(.-)[ \t]*$")
		if indentation and line_content then
			if are_all_commented then
				local content_start = line.start_byte + #indentation
				local has_space = line_content:sub(#opening_marker + 1, #opening_marker + 1) == " "
				replacements[#replacements + 1] = { pos = content_start, removed = opening_marker .. (has_space and " " or ""), inserted = "" }
				if closing_marker ~= "" then
					local commented_text = line_content:sub(#opening_marker + (has_space and 2 or 1), -#closing_marker - 1)
					local removed_end = (commented_text:sub(-1) == " " and " " or "") .. closing_marker
					replacements[#replacements + 1] = { pos = content_start + #line_content - #removed_end, removed = removed_end, inserted = "" }
				end
			else
				-- Inserts all markers at the same column, so that the lines keep their indentation when the markers are removed.
				local column = closing_marker == "" and min_indentation_length or #indentation
				replacements[#replacements + 1] = { pos = line.start_byte + column, removed = "", inserted = opening_marker .. " " }
				if closing_marker ~= "" then replacements[#replacements + 1] = { pos = line.start_byte + #indentation + #line_content, removed = "", inserted = " " .. closing_marker } end
			end
		end
	end
	return apply_replacements(edited_text, replacements, "lines", function(offset, is_after_insertion)
		-- Keeps a caret at the end of a line within the comment.
		for _, one in ipairs(replacements) do
			if closing_marker ~= "" and one.pos == offset and one.inserted == " " .. closing_marker then return map_offset(offset, replacements, is_after_insertion) - (is_after_insertion and #one.inserted or 0) end
		end
		return map_offset(offset, replacements, is_after_insertion)
	end)
end

-- How much of a line is read to compute the indentation of the next one.
local MAX_LINE_CONTEXT_BYTES = 4096

-- Returns the last position of one of these words in the line, or nil. only_at_start, only_at_end: Only finds a word there.
local function find_last_word(line, words, only_at_start, only_at_end)
	--: is(line, String); is(words, List(String)); is(only_at_start, Boolean); is(only_at_end, Boolean)
	--: returns(Optional(Number))
	local last_position = nil --: is(last_position, Optional(Number))
	for _, word in ipairs(words) do
		local search_position = 1
		while true do
			local start_position, end_position = line:find(word, search_position, true)
			if not start_position or not end_position then break end
			search_position = start_position + 1
			local previous_character, next_character = line:sub(start_position - 1, start_position - 1), line:sub(end_position + 1, end_position + 1)
			if start_position > 1 and word:find("^[%w_]") and previous_character:find("[%w_.:]") or word:find("[%w_]$") and next_character:find("[%w_]") then continue end
			if only_at_start and start_position > 1 or only_at_end and end_position < #line then continue end
			last_position = max(last_position or 0, start_position)
		end
	end
	return last_position
end

local function does_line_open_block(line, code_lines)
	--: is(line, String); is(code_lines, CodeLines)
	--: returns(Boolean)
	local line_content, blocks, line_comment_marker = line:match("^%s*(.-)%s*$") or "", code_lines.block_words, code_lines.line_comment_marker
	if line_comment_marker and line_content:sub(1, #line_comment_marker) == line_comment_marker then return false end
	if line_content:find("[%[%({]$") then return true end
	if not blocks then return false end
	if find_last_word(line_content, blocks.block_opening_words, false, true) then return true end
	local head_word_position = find_last_word(line_content, blocks.block_head_words, false, false)
	return head_word_position ~= nil and not find_last_word(line_content:sub(head_word_position + 1), blocks.block_closing_words, false, false)
end

local function get_indentation(line)
	--: is(line, String)
	--: returns(String)
	return line:match("^[ \t]*") or ""
end

-- Returns the indentation of a line that closes a block: one level less than within the block. Returns nil if the line doesn't have the
-- indentation that is expected within the block.
local function get_closing_line_indentation(edited_text, line_start, line, code_lines)
	--: is(edited_text, edits.Text); is(line_start, Number); is(line, String); is(code_lines, CodeLines)
	--: returns(Optional(String))
	local indentation, previous_line_start = get_indentation(line), line_start
	if indentation == "" then return nil end
	-- Looks for the previous line that is not empty.
	for _ = 1, 100 do
		if previous_line_start == 0 then return nil end
		local previous_line_end = previous_line_start
		previous_line_start = get_line_start_byte(edited_text.content, previous_line_start - 1)
		local previous_line = edited_text:get_text_range(previous_line_start, min(previous_line_end, previous_line_start + MAX_LINE_CONTEXT_BYTES)):gsub("[\r\n]+$", "")
		if previous_line:find("%S") then
			local expected_indentation = get_indentation(previous_line) .. (does_line_open_block(previous_line, code_lines) and code_lines.indentation_unit or "")
			if indentation ~= expected_indentation or indentation:sub(-#code_lines.indentation_unit) ~= code_lines.indentation_unit then return nil end
			return indentation:sub(1, -#code_lines.indentation_unit - 1)
		end
	end
	return nil
end

-- Inserts a line break and the indentation of the current line. With code_lines, the new line gets one level more after a line that opens a
-- block, and a line that only begins with a closing word is outdented by one level.
function M.insert_line_break(edited_text, code_lines)
	--: is(edited_text, edits.Text); is(code_lines, Optional(CodeLines))
	--: returns(Boolean)
	if not edited_text.can_change then return false end
	local inserted_texts, selections = {}, edited_text:list_selections_in_order() --: is(inserted_texts, List(String))
	for i, one in ipairs(selections) do
		local start_byte = min(one.anchor, one.caret)
		local line_start = get_line_start_byte(edited_text.content, start_byte)
		local line_before_caret = edited_text:get_text_range(max(line_start, start_byte - MAX_LINE_CONTEXT_BYTES), start_byte)
		local indentation = get_indentation(edited_text:get_text_range(line_start, min(start_byte, line_start + 1000)))
		local block_words = code_lines and code_lines.block_words
		if code_lines and block_words and #selections == 1 and start_byte - line_start <= MAX_LINE_CONTEXT_BYTES and find_last_word(line_before_caret:match("^%s*(.*)$") or "", block_words.block_closing_words, true, false) then
			local closing_indentation = get_closing_line_indentation(edited_text, line_start, line_before_caret, code_lines)
			if closing_indentation then
				local end_byte = max(one.anchor, one.caret)
				local inserted_text = closing_indentation .. line_before_caret:sub(#indentation + 1) .. "\n" .. closing_indentation .. (does_line_open_block(line_before_caret, code_lines) and code_lines.indentation_unit or "")
				edited_text:replace_ranges({ { pos = line_start, removed = edited_text:get_text_range(line_start, end_byte), inserted = inserted_text } }, "type", { { anchor = line_start + #inserted_text, caret = line_start + #inserted_text } })
				return true
			end
		end
		inserted_texts[i] = "\n" .. indentation .. (code_lines and does_line_open_block(line_before_caret, code_lines) and code_lines.indentation_unit or "")
	end
	edited_text:replace_selections(inserted_texts, "type")
	return true
end

-- Call this after a closing bracket was typed. If it is the first character of its line, the line is outdented by one level.
function M.outdent_closing_line(edited_text, code_lines)
	--: is(edited_text, edits.Text); is(code_lines, CodeLines)
	--: returns(Boolean)
	local caret, selection = edited_text.caret, edited_text.selected[1]
	if #edited_text.selected > 1 or not selection or selection.anchor ~= selection.caret then return false end
	local line_start = get_line_start_byte(edited_text.content, caret)
	local line_before_caret = edited_text:get_text_range(line_start, min(caret, line_start + MAX_LINE_CONTEXT_BYTES))
	if not line_before_caret:find("^[ \t]+[%]%)}]$") then return false end
	local closing_indentation = get_closing_line_indentation(edited_text, line_start, line_before_caret, code_lines)
	if not closing_indentation then return false end
	local inserted_text = closing_indentation .. line_before_caret:sub(-1)
	edited_text:replace_ranges({ { pos = line_start, removed = line_before_caret, inserted = inserted_text } }, "type", { { anchor = line_start + #inserted_text, caret = line_start + #inserted_text } })
	return true
end

-- Inserts a tab, or spaces up to the next multiple of the indentation.
function M.insert_tab(edited_text, indentation_unit)
	--: is(edited_text, edits.Text); is(indentation_unit, String)
	--: returns(Boolean)
	if not edited_text.can_change then return false end
	local inserted_texts = {} --: is(inserted_texts, List(String))
	for i, one in ipairs(edited_text:list_selections_in_order()) do
		local start_byte = min(one.anchor, one.caret)
		local line_start = max(get_line_start_byte(edited_text.content, start_byte), start_byte - 4096)
		-- UTF-8 continuation bytes aren't columns.
		local _, column_count = edited_text:get_text_range(line_start, start_byte):gsub("[^\128-\191]", "")
		inserted_texts[i] = indentation_unit == "\t" and indentation_unit or (" "):rep(#indentation_unit - column_count % #indentation_unit)
	end
	edited_text:replace_selections(inserted_texts, "type")
	return true
end

-- Returns "\t" or the spaces of one level, or nil if nothing in the first INDENTATION_SAMPLE_BYTES is indented.
function M.detect_indentation_unit(content)
	--: is(content, pieces.PieceTree)
	--: returns(Optional(String))
	local text = "\n" .. pieces.get_text_range(content, 0, INDENTATION_SAMPLE_BYTES)
	local line_count_by_step, tab_line_count, last_space_count = {}, 0, 0 --: is(line_count_by_step, Map(Number, Number))
	for space in text:gmatch("\n([ \t]*)[^ \t\r\n]") do
		if space:sub(1, 1) == "\t" then tab_line_count, last_space_count = tab_line_count + 1, 0
		else
			-- By how many more spaces this line is indented than the previous one.
			local step = #space - last_space_count
			if step > 1 and step <= 8 then line_count_by_step[step] = (line_count_by_step[step] or 0) + 1 end
			last_space_count = #space
		end
	end
	local most_common_step, max_line_count = nil, 0 --: is(most_common_step, Optional(Number))
	for by = 2, 8 do
		local count = line_count_by_step[by] or 0
		if count > max_line_count then most_common_step, max_line_count = by, count end
	end
	if tab_line_count > 0 and tab_line_count >= max_line_count then return "\t" end
	return most_common_step and (" "):rep(most_common_step) or nil
end

return M
