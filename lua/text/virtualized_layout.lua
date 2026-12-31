-- The layout of a text of any length. Only what is near the viewport is laid out. The heights of everything else are estimated from sums
-- over the pieces of the text (text.piece_tree), so nothing depends on how long the text is. The methods with the same names as in
-- text.layout do the same for any position in the text.
--
-- viewport_layout is the text.layout of what is near the viewport, to draw from. It is always the same table, but its lines and their
-- indices change with show_range, replace_text_range and set_width.
--
-- Rows (set_rows) take up room between paragraphs, or replace paragraphs, which are hidden then. Moving up and down skips hidden
-- paragraphs. Moving by a character or a word goes into them, because otherwise, deleting backward from the paragraph below would delete
-- them all.
--
-- A paragraph of more than MAX_UNSPLIT_BYTES is laid out in chunks, which end where a line can break. So a line can be shorter than others
-- at the end of a chunk, and bidi reordering ends there. Where chunks begin depends on where the paragraph was first displayed.
local layouts = require("text.layout")
local line_breaking = require("unicode.line_breaking")
local bidi = require("unicode.bidi")
local piece_trees = require("text.piece_tree")
local segmentation = require("unicode.segmentation")
local utf8 = require("unicode.utf8")

local virtualized_layout = {}

-- The first visible line, and how far below the top of the viewport it begins. A scroll position in pixels would be different in another
-- layout of the same text, because most heights are estimated.
--: ScrollPosition = { line_start_byte = Number, offset_from_viewport_top_px = Number }

local floor, huge, max, min = math.floor, math.huge, math.max, math.min
local get_byte = string.byte

local MAX_UNSPLIT_BYTES, CHUNK_BYTES, MIN_CHUNK_BYTES = 6144, 4096, 1024
-- The end of a chunk is searched in this many bytes.
local CUT_SEARCH_BYTES = 1024
-- The direction and indentation of a paragraph depend on this many bytes at its start.
local PARAGRAPH_START_BYTES = 1024
-- Used before anything was displayed, and for a tiny viewport.
local MIN_VIEWPORT_HEIGHT = 400
-- What is further away than this many viewports is removed.
local MAX_VIEWPORTS_AWAY = 4

-- Estimates -------------------------------------------------------------------

-- The measure of a text consists of the number of paragraph ends, and for each of these widths, how many lines are added by wrapping.
local MEASURED_COLUMN_COUNTS = { 32, 64, 128, 256, 512, 1024, 2048 }

-- Returns the position of the last byte of the paragraph end that begins at a position (from 1), or nil. Has the same paragraph ends as
-- layout.find_paragraph_end.
local function get_paragraph_end_at(text, position, last_position)
	--: is(text, String); is(position, Number); is(last_position, Number)
	--: returns(Optional(Number))
	local first_byte = get_byte(text, position) or 0
	if first_byte >= 10 and first_byte <= 12 or first_byte >= 28 and first_byte <= 30 then return position end
	if first_byte == 13 then return position < last_position and get_byte(text, position + 1) == 10 and position + 1 or position end
	if first_byte == 0xC2 then return position < last_position and get_byte(text, position + 1) == 0x85 and position + 1 or nil end
	if first_byte == 0xE2 and position + 1 < last_position and get_byte(text, position + 1) == 0x80 then
		local third_byte = get_byte(text, position + 2)
		if third_byte == 0xA8 or third_byte == 0xA9 then return position + 2 end
	end
	return nil
end

local line_count_measure = piece_trees.create_measure(function(text, start_byte, end_byte)
	--: is(text, String); is(start_byte, Number); is(end_byte, Number)
	local measured_values = { 0, 0, 0, 0, 0, 0, 0, 0 } --: is(measured_values, List(Number))
	local paragraph_start, break_count = start_byte + 1, 0
	local function add_paragraph(byte_count)
		--: is(byte_count, Number)
		--: returns()
		for column_index, column_count in ipairs(MEASURED_COLUMN_COUNTS) do
			if byte_count <= column_count then break end
			measured_values[column_index + 1] = (measured_values[column_index + 1] or 0) + floor((byte_count - 1) / column_count)
		end
	end
	local position = paragraph_start
	while position <= end_byte do
		local next_byte = get_byte(text, position) or 0
		-- A paragraph end begins with one of these bytes.
		local paragraph_end = (next_byte < 32 or next_byte == 0xC2 or next_byte == 0xE2) and get_paragraph_end_at(text, position, end_byte) or nil
		if paragraph_end then
			add_paragraph(paragraph_end - paragraph_start)
			break_count, paragraph_start, position = break_count + 1, paragraph_end + 1, paragraph_end
		end
		position = position + 1
	end
	if break_count == 0 then
		-- This is a part of a longer paragraph, where the errors from rounding down would add up.
		for column_index, column_count in ipairs(MEASURED_COLUMN_COUNTS) do measured_values[column_index + 1] = (end_byte - start_byte) / column_count end
	else add_paragraph(end_byte - paragraph_start + 1) end
	measured_values[1] = break_count
	return measured_values
end)

-- Doesn't count the paragraph that continues after the text.
local function estimate_line_count(measured_values, column_count)
	--: is(measured_values, List(Number)); is(column_count, Number)
	--: returns(Number)
	local break_count, most_wraps, fewest_wraps = measured_values[1] or 0, measured_values[2] or 0, measured_values[#MEASURED_COLUMN_COUNTS + 1] or 0
	local narrowest, widest = MEASURED_COLUMN_COUNTS[1] or 1, MEASURED_COLUMN_COUNTS[#MEASURED_COLUMN_COUNTS] or 1
	if column_count <= narrowest then return break_count + most_wraps * narrowest / max(1, column_count) end
	if column_count >= widest then return break_count + fewest_wraps * widest / column_count end
	local column_index = 1
	while (MEASURED_COLUMN_COUNTS[column_index + 1] or huge) <= column_count do column_index = column_index + 1 end
	local fewer_columns, more_columns, wraps_with_fewer_columns, wraps_with_more_columns = MEASURED_COLUMN_COUNTS[column_index] or 1, MEASURED_COLUMN_COUNTS[column_index + 1] or 1, measured_values[column_index + 1] or 0, measured_values[column_index + 2] or 0
	-- Between two widths, interpolates the inverse of the width.
	return break_count + wraps_with_more_columns + (wraps_with_fewer_columns - wraps_with_more_columns) * (1 / column_count - 1 / more_columns) / (1 / fewer_columns - 1 / more_columns)
end

-- The average letter width is measured with this text.
local SAMPLE_TEXT = "the quick brown fox jumps over the lazy dog, "

-- The layout ------------------------------------------------------------------

local VirtualizedLayout = {}
VirtualizedLayout.__index = VirtualizedLayout

-- The first visible line begins at start_byte, which is at y. All other coordinates are relative to it.
--: AnchorLine = { start_byte = Number, y = Number }
-- A row that replaces the paragraphs from start_byte to before end_byte. If both are the same, it is above the paragraph that begins there.
-- name: For the caller of set_rows.
--: BlockRow = { start_byte = Number, end_byte = Number, height = Number, name = String }
--: PlacedRow = { row = BlockRow, y = Number }
-- y: The estimated start of the row. height_reduction: How much higher everything after the row is than it would be without rows.
--: EstimatedRow = { y = Number, height_reduction = Number }

-- style: See text.layout. previous_layout: Another layout of the same text, whose scroll position is used.
function virtualized_layout.create_virtualized_layout(content, style, previous_layout)
	--: is(content, piece_trees.PieceTree)
	--: is(style, layouts.TextStyle)
	--: is(previous_layout, Optional(VirtualizedLayout))
	--: returns(VirtualizedLayout)
	local ascent, descent, line_height = layouts.get_line_metrics(style.fonts, style.size)
	local sample_layout = layouts.create_layout(SAMPLE_TEXT:rep(4), { fonts = style.fonts, size = style.size, language = style.language })
	local other_part = nil --: is(other_part, Optional(layouts.TextLayout))
	local scroll_anchor = { start_byte = previous_layout and previous_layout.scroll_anchor.start_byte or 0, y = previous_layout and previous_layout.scroll_anchor.y or 0 } --: is(scroll_anchor, AnchorLine)
	local width = nil --: is(width, Optional(Number))
	local list_emphasis = nil --: is(list_emphasis, Optional(Function({ Number, Number }, { List(layouts.Emphasis) })))
	local rows, estimated_rows, spare_paragraphs = {}, nil, {}
	--: is(rows, List(BlockRow)); is(estimated_rows, Optional(List(EstimatedRow))); is(spare_paragraphs, Map(Number, layouts.Paragraph))
	local requested_scroll_position = nil --: is(requested_scroll_position, Optional(ScrollPosition))
	return setmetatable({ content = content, requested_scroll_position = requested_scroll_position, first_line_offset = 0, rows = rows, estimated_rows = estimated_rows, spare_paragraphs = spare_paragraphs, list_emphasis = list_emphasis, style = style, viewport_layout = layouts.create_partial_layout(style), other_part = other_part, other_part_offset = 0, width = width,
		line_height = line_height or ascent + descent, average_letter_width = sample_layout:get_max_content_width() / (#SAMPLE_TEXT * 4 - 1), scroll_anchor = scroll_anchor, unreported_movement = 0, viewport_height = MIN_VIEWPORT_HEIGHT }, VirtualizedLayout)
end

local function estimate_height(self, measured_values)
	--: is(self, VirtualizedLayout); is(measured_values, List(Number))
	--: returns(Number)
	local width = self.width
	if not width then return (measured_values[1] or 0) * self.line_height end
	return floor(estimate_line_count(measured_values, max(1, floor(width / self.average_letter_width)))) * self.line_height
end

local function estimate_y_without_rows(self, byte_offset)
	--: is(self, VirtualizedLayout); is(byte_offset, Number)
	--: returns(Number)
	if byte_offset <= 0 then return 0 end
	return estimate_height(self, piece_trees.get_measured_values_before(self.content, byte_offset, line_count_measure))
end

local function get_estimated_rows(self)
	--: is(self, VirtualizedLayout)
	--: returns(List(EstimatedRow))
	local cached_rows = self.estimated_rows
	if cached_rows then return cached_rows end
	local estimated_rows, height_reduction = {}, 0 --: is(estimated_rows, List(EstimatedRow))
	for i, row in ipairs(self.rows) do
		local start_y = estimate_y_without_rows(self, row.start_byte)
		local y = start_y - height_reduction
		height_reduction = height_reduction + (row.end_byte > row.start_byte and estimate_y_without_rows(self, row.end_byte) - start_y or 0) - row.height
		estimated_rows[i] = { y = y, height_reduction = height_reduction }
	end
	self.estimated_rows = estimated_rows
	return estimated_rows
end

-- Returns the index of the last row for which is_before returns true, or 0. It has to be true for all rows before that one, too.
local function find_last_row_index(self, is_before)
	--: is(self, VirtualizedLayout); is(is_before, Function({ Number }, { Boolean }))
	--: returns(Number)
	local low, high = 0, #self.rows
	while low < high do
		local middle = floor((low + high + 1) / 2)
		if is_before(middle) then low = middle else high = middle - 1 end
	end
	return low
end

-- Returns the estimated y coordinate of a byte, or of the row above it.
local function estimate_y(self, byte_offset)
	--: is(self, VirtualizedLayout); is(byte_offset, Number)
	--: returns(Number)
	local rows = self.rows
	if #rows == 0 then return estimate_y_without_rows(self, byte_offset) end
	local index = find_last_row_index(self, function(row_index) local other_row = rows[row_index] return other_row ~= nil and other_row.start_byte < byte_offset end)
	local row, estimated_row = rows[index], get_estimated_rows(self)[index]
	if not row or not estimated_row then return estimate_y_without_rows(self, byte_offset) end
	if byte_offset < row.end_byte then return estimated_row.y end
	return estimate_y_without_rows(self, byte_offset) - estimated_row.height_reduction
end

-- Returns how many paragraphs end before the offset.
local function count_paragraph_ends_before(self, byte_offset)
	--: is(self, VirtualizedLayout); is(byte_offset, Number)
	--: returns(Number)
	local end_count = piece_trees.get_measured_values_before(self.content, byte_offset, line_count_measure)[1] or 0
	if piece_trees.get_text_range(self.content, byte_offset - 1, byte_offset + 1) == "\r\n" then return end_count - 1 end
	return end_count
end

-- Returns the start of the paragraph that contains the byte.
local function get_paragraph_start(self, byte_offset)
	--: is(self, VirtualizedLayout); is(byte_offset, Number)
	--: returns(Number)
	local end_count = count_paragraph_ends_before(self, byte_offset)
	if end_count == 0 then return 0 end
	local piece, piece_start, values_before = piece_trees.get_first_matching_piece(self.content, line_count_measure, function(values) return (values[1] or 0) >= end_count end)
	local position = 1
	for _ = 1, end_count - (values_before[1] or 0) do position = (layouts.find_paragraph_end(piece, position) or #piece) + 1 end
	return min(byte_offset, piece_start + position - 1)
end

-- Returns the end of the paragraph that contains the byte, after its line break.
local function get_paragraph_end(self, byte_offset)
	--: is(self, VirtualizedLayout); is(byte_offset, Number)
	--: returns(Number)
	local content = self.content
	local next_text = piece_trees.get_text_range(content, byte_offset, byte_offset + CUT_SEARCH_BYTES)
	local end_position = layouts.find_paragraph_end(next_text, 1)
	-- A CR at the end of this part could be the start of CR LF.
	if end_position and end_position < #next_text then return byte_offset + end_position end
	local end_count = count_paragraph_ends_before(self, byte_offset)
	if end_count >= (piece_trees.get_measured_values(content, line_count_measure)[1] or 0) then return content.byte_count end
	local piece, piece_start, values_before = piece_trees.get_first_matching_piece(content, line_count_measure, function(values) return (values[1] or 0) > end_count end)
	local position = 1
	for _ = 1, end_count + 1 - (values_before[1] or 0) do position = (layouts.find_paragraph_end(piece, position) or #piece) + 1 end
	return piece_start + position - 1
end

-- Returns the last position within CUT_SEARCH_BYTES before the offset where a line can break, or where a grapheme ends if there is none.
local function find_cut_before(self, byte_offset)
	--: is(self, VirtualizedLayout); is(byte_offset, Number)
	--: returns(Number)
	local text, start_byte = piece_trees.get_text_range(self.content, byte_offset - CUT_SEARCH_BYTES, byte_offset), byte_offset - CUT_SEARCH_BYTES
	local continuation_byte_count = #(text:match("^[\128-\191]*") or "")
	if continuation_byte_count <= 3 then text, start_byte = text:sub(continuation_byte_count + 1), start_byte + continuation_byte_count end
	local code_points, code_point_starts = utf8.decode_lossy(text)
	local line_breaks, grapheme_ends = line_breaking.find_line_breaks(code_points), segmentation.find_grapheme_cluster_boundaries(code_points)
	-- The last code point can be incomplete.
	for index = #code_points - 2, 1, -1 do
		if line_breaks[index] == line_breaking.BREAK_OPPORTUNITY then return start_byte + (code_point_starts[index + 1] or 0) end
	end
	for index = #code_points - 2, 1, -1 do
		if grapheme_ends[index] then return start_byte + (code_point_starts[index + 1] or 0) end
	end
	return byte_offset
end

-- known_block_starts: Where other blocks already begin, in order.
local function get_block_end(self, start_byte, known_block_starts)
	--: is(self, VirtualizedLayout); is(start_byte, Number); is(known_block_starts, List(Number))
	--: returns(Number)
	local paragraph_end = get_paragraph_end(self, start_byte)
	if paragraph_end - start_byte <= MAX_UNSPLIT_BYTES then return paragraph_end end
	for _, block_start in ipairs(known_block_starts) do
		if block_start > start_byte + MIN_CHUNK_BYTES and block_start <= start_byte + MAX_UNSPLIT_BYTES then return block_start end
	end
	return find_cut_before(self, start_byte + CHUNK_BYTES)
end

-- Returns the start of the block that ends at this offset.
local function get_block_start(self, end_byte)
	--: is(self, VirtualizedLayout); is(end_byte, Number)
	--: returns(Number)
	local paragraph_start_byte = get_paragraph_start(self, end_byte - 1)
	if end_byte - paragraph_start_byte <= MAX_UNSPLIT_BYTES then return paragraph_start_byte end
	return find_cut_before(self, end_byte - CHUNK_BYTES)
end

-- Returns the emphasized ranges of a block, relative to its start.
local function list_emphasis_in_block(self, start_byte, end_byte)
	--: is(self, VirtualizedLayout); is(start_byte, Number); is(end_byte, Number)
	--: returns(List(layouts.Emphasis))
	local list_emphasis, block_emphasis = self.list_emphasis, {} --: is(block_emphasis, List(layouts.Emphasis))
	if not list_emphasis then return block_emphasis end
	for _, emphasis_range in ipairs(list_emphasis(start_byte, end_byte)) do
		local range_start, range_end = max(emphasis_range.start_byte, start_byte), min(emphasis_range.end_byte, end_byte)
		if range_start < range_end then block_emphasis[#block_emphasis + 1] = { start_byte = range_start - start_byte, end_byte = range_end - start_byte, font_style = emphasis_range.font_style } end
	end
	return block_emphasis
end

local function is_same_emphasis(ranges, other_ranges)
	--: is(ranges, List(layouts.Emphasis)); is(other_ranges, List(layouts.Emphasis))
	--: returns(Boolean)
	if #ranges ~= #other_ranges then return false end
	for i, range in ipairs(ranges) do
		local other_range = other_ranges[i]
		if not other_range or range.start_byte ~= other_range.start_byte or range.end_byte ~= other_range.end_byte or range.font_style ~= other_range.font_style then return false end
	end
	return true
end

-- Returns the height of the rows directly above the paragraph that begins at the offset, and how many bytes they hide.
local function get_rows_above(self, byte_offset)
	--: is(self, VirtualizedLayout); is(byte_offset, Number)
	--: returns(Number, Number)
	local rows = self.rows
	if #rows == 0 then return 0, 0 end
	local index = find_last_row_index(self, function(row_index) local other_row = rows[row_index] return other_row ~= nil and other_row.end_byte <= byte_offset end)
	local height, start_byte, row = 0, byte_offset, rows[index]
	while row and row.end_byte == start_byte do
		height, start_byte, index = height + row.height, row.start_byte, index - 1
		row = rows[index]
	end
	return height, byte_offset - start_byte
end

-- Returns the start of the next paragraph that isn't hidden, if the one before it ends at the offset.
local function skip_hidden_paragraphs(self, byte_offset)
	--: is(self, VirtualizedLayout); is(byte_offset, Number)
	--: returns(Number)
	local rows = self.rows
	if #rows == 0 then return byte_offset end
	local index = find_last_row_index(self, function(row_index) local other_row = rows[row_index] return other_row ~= nil and other_row.start_byte < byte_offset end)
	local row = rows[index]
	if row and row.end_byte > byte_offset then byte_offset = row.end_byte end
	row = rows[index + 1]
	while row and row.start_byte == byte_offset do
		byte_offset, index = row.end_byte, index + 1
		row = rows[index + 1]
	end
	return byte_offset
end

local function create_block(self, start_byte, end_byte, similar_paragraph)
	--: is(self, VirtualizedLayout); is(start_byte, Number); is(end_byte, Number); is(similar_paragraph, Optional(layouts.Paragraph))
	--: returns(layouts.Paragraph)
	local rows_above_height, hidden_byte_count = get_rows_above(self, start_byte)
	local spare_paragraph = self.spare_paragraphs[start_byte]
	if spare_paragraph and #spare_paragraph.text == end_byte - start_byte then
		spare_paragraph.rows_above_height, spare_paragraph.hidden_byte_count = rows_above_height, hidden_byte_count
		return spare_paragraph
	end
	local paragraph_start_byte, paragraph_beginning, style = get_paragraph_start(self, start_byte), nil, self.viewport_layout.style
	--: is(paragraph_beginning, Optional(layouts.ParagraphStart))
	if paragraph_start_byte < start_byte then
		local beginning_text = piece_trees.get_text_range(self.content, paragraph_start_byte, min(start_byte, paragraph_start_byte + PARAGRAPH_START_BYTES))
		paragraph_beginning = { is_right_to_left = bidi.resolve_paragraph((utf8.decode_lossy(beginning_text)), style.direction).paragraph_level % 2 == 1, indentation_width = style.should_indent_wrapped_lines and layouts.measure_indentation(beginning_text, style) or 0 }
	end
	local block = layouts.create_paragraph(piece_trees.get_text_range(self.content, start_byte, end_byte), style, similar_paragraph, paragraph_beginning, list_emphasis_in_block(self, start_byte, end_byte))
	block.rows_above_height, block.hidden_byte_count = rows_above_height, hidden_byte_count
	return block
end

local function is_paragraph_start(self, byte_offset)
	--: is(self, VirtualizedLayout); is(byte_offset, Number)
	--: returns(Boolean)
	return byte_offset > 0 and get_paragraph_start(self, byte_offset) == byte_offset
end

-- Returns whether there is a paragraph after a part. After a line break at the end of the text, there is an empty one.
local function has_text_after(self, part)
	--: is(self, VirtualizedLayout); is(part, layouts.TextLayout)
	--: returns(Boolean)
	local last_block = part.paragraphs[#part.paragraphs]
	if part.end_byte < self.content.byte_count then return true end
	return last_block ~= nil and last_block.text ~= "" and is_paragraph_start(self, part.end_byte)
end

-- Adds blocks to a part until its height above the first block and below the last one is sufficient, or the text ends. Returns whether any
-- was added.
local function extend_part(self, part, height_above, height_below)
	--: is(self, VirtualizedLayout); is(part, layouts.TextLayout); is(height_above, Number); is(height_below, Number)
	--: returns(Boolean)
	local width, has_changed = self.width or huge, false
	local blocks = part.paragraphs
	while height_below > 0 and has_text_after(self, part) do
		local start_byte = skip_hidden_paragraphs(self, part.end_byte)
		local end_byte = get_block_end(self, start_byte, {})
		local block = create_block(self, start_byte, end_byte, nil)
		block:lay_out(width)
		blocks[#blocks + 1], part.end_byte, height_below, has_changed = block, end_byte, height_below - block.height - block.rows_above_height, true
	end
	local blocks_before = {} --: is(blocks_before, List(layouts.Paragraph))
	while height_above > 0 and part.start_byte > 0 do
		local start_byte = get_block_start(self, part.start_byte)
		local block = create_block(self, start_byte, part.start_byte, nil)
		block:lay_out(width)
		blocks_before[#blocks_before + 1], part.start_byte, height_above, has_changed = block, start_byte - block.hidden_byte_count, height_above - block.height - block.rows_above_height, true
	end
	if #blocks_before > 0 then
		local all_blocks = {} --: is(all_blocks, List(layouts.Paragraph))
		for i = #blocks_before, 1, -1 do all_blocks[#all_blocks + 1] = blocks_before[i] end
		for _, block in ipairs(blocks) do all_blocks[#all_blocks + 1] = block end
		part.paragraphs = all_blocks
	end
	return has_changed
end

local function assemble_part(self, part)
	--: is(self, VirtualizedLayout); is(part, layouts.TextLayout)
	--: returns()
	part.start_y = estimate_y(self, part.start_byte)
	part:assemble()
end

-- Creates the first block of a part, which contains the byte at the offset.
local function start_part_at(self, part, byte_offset)
	--: is(self, VirtualizedLayout); is(part, layouts.TextLayout); is(byte_offset, Number)
	--: returns()
	byte_offset = max(0, min(byte_offset, self.content.byte_count))
	local block_start_byte = get_paragraph_start(self, byte_offset)
	block_start_byte = skip_hidden_paragraphs(self, block_start_byte)
	byte_offset = max(byte_offset, block_start_byte)
	local block_end_byte = get_paragraph_end(self, block_start_byte)
	if block_end_byte - block_start_byte > MAX_UNSPLIT_BYTES then
		if byte_offset - block_start_byte > MIN_CHUNK_BYTES then block_start_byte = find_cut_before(self, byte_offset) end
		block_end_byte = get_block_end(self, block_start_byte, {})
	end
	local block = create_block(self, block_start_byte, block_end_byte, nil)
	block:lay_out(self.width or huge)
	part.paragraphs, part.start_byte, part.end_byte = { block }, block_start_byte - block.hidden_byte_count, block_end_byte
end

local function contains_offset(part, byte_offset)
	--: is(part, layouts.TextLayout); is(byte_offset, Number)
	--: returns(Boolean)
	return #part.paragraphs > 0 and byte_offset >= part.start_byte and byte_offset <= part.end_byte
end

-- Updates the y coordinate of the anchor after something above it has changed.
local function update_anchor(self)
	--: is(self, VirtualizedLayout)
	--: returns()
	local viewport_layout, scroll_anchor = self.viewport_layout, self.scroll_anchor
	if not contains_offset(viewport_layout, scroll_anchor.start_byte) then return end
	local y = viewport_layout:get_line_at(scroll_anchor.start_byte, "down").top
	self.unreported_movement, scroll_anchor.y = self.unreported_movement + y - scroll_anchor.y, y
end

-- Removes blocks from the ends of a part that are further than max_distance from y.
local function remove_distant_blocks(self, part, y, max_distance)
	--: is(self, VirtualizedLayout); is(part, layouts.TextLayout); is(y, Number); is(max_distance, Number)
	--: returns()
	local blocks = part.paragraphs
	local kept_blocks = {} --: is(kept_blocks, List(layouts.Paragraph))
	for _, block in ipairs(blocks) do
		if block.top + block.height >= y - max_distance and block.top - block.rows_above_height <= y + max_distance then kept_blocks[#kept_blocks + 1] = block end
	end
	local first_block = kept_blocks[1]
	if not first_block or #kept_blocks == #blocks then return end
	part.paragraphs, part.start_byte = kept_blocks, first_block.start_byte - first_block.hidden_byte_count
	assemble_part(self, part)
	update_anchor(self)
end

-- Returns a byte offset that is near this estimated y coordinate.
local function estimate_offset_at_y(self, y)
	--: is(self, VirtualizedLayout); is(y, Number)
	--: returns(Number)
	if y <= 0 then return 0 end
	local rows, estimated_rows, min_offset, max_offset = self.rows, get_estimated_rows(self), 0, self.content.byte_count
	local index = find_last_row_index(self, function(row_index) local estimated_row = estimated_rows[row_index] return estimated_row ~= nil and estimated_row.y <= y end)
	local row, estimated_row, next_row = rows[index], estimated_rows[index], rows[index + 1]
	if row and estimated_row then
		if y < estimated_row.y + row.height then return row.end_byte end
		y, min_offset = y + estimated_row.height_reduction, row.end_byte
	end
	if next_row then max_offset = max(min_offset, next_row.start_byte - 1) end
	local piece, piece_start, values_before = piece_trees.get_first_matching_piece(self.content, line_count_measure, function(values) return estimate_height(self, values) > y end)
	local height_before = estimate_height(self, values_before)
	local height_with_piece = estimate_height(self, piece_trees.get_measured_values_before(self.content, piece_start + #piece, line_count_measure))
	local fraction = height_with_piece > height_before and min(1, (y - height_before) / (height_with_piece - height_before)) or 0
	return max(min_offset, min(max_offset, piece_start + floor(#piece * fraction)))
end

local function get_part_at(self, byte_offset)
	--: is(self, VirtualizedLayout); is(byte_offset, Number)
	--: returns(layouts.TextLayout)
	for _, part in ipairs({ self.viewport_layout, self.other_part or self.viewport_layout }) do
		if contains_offset(part, byte_offset) then
			local block_index = part:get_paragraph_at(byte_offset).index
			if (block_index > 1 or part.start_byte == 0) and (block_index < #part.paragraphs or not has_text_after(self, part)) then return part end
		end
	end
	local new_part = layouts.create_partial_layout(self.style)
	new_part.max_width = self.width or huge
	start_part_at(self, new_part, byte_offset)
	extend_part(self, new_part, 1, 1)
	assemble_part(self, new_part)
	self.other_part, self.other_part_offset = new_part, byte_offset
	return new_part
end

-- Lays out what is between two y coordinates, and as much again above and below it. When a real height replaces an estimated one, the
-- coordinates of what is below change. Returns how far the visible text has moved down since the last call; the caller has to move the
-- viewport by the same distance.
function VirtualizedLayout:show_range(top, bottom)
	--: is(top, Number); is(bottom, Number)
	--: returns(Number)
	local requested_position = self.requested_scroll_position
	if requested_position then
		self.requested_scroll_position = nil
		local requested_top = get_part_at(self, min(requested_position.line_start_byte, self.content.byte_count)):get_line_at(min(requested_position.line_start_byte, self.content.byte_count), "down").top - requested_position.offset_from_viewport_top_px
		return requested_top - top + self:show_range(requested_top, requested_top + bottom - top)
	end
	local viewport_layout, scroll_anchor, other_part = self.viewport_layout, self.scroll_anchor, self.other_part
	local range_height = max(bottom - top, 1)
	self.viewport_height = max(range_height, MIN_VIEWPORT_HEIGHT)
	local max_distance = self.viewport_height
	local function is_near(part, movement)
		--: is(part, layouts.TextLayout); is(movement, Number)
		--: returns(Boolean)
		return #part.paragraphs > 0 and part.start_y <= bottom + movement + max_distance and part.start_y + part.height >= top + movement - max_distance
	end
	if not is_near(viewport_layout, self.unreported_movement) then
		if other_part and is_near(other_part, 0) then
			-- The view was scrolled to text for which a position was needed before, such as the caret.
			viewport_layout.paragraphs, viewport_layout.start_byte, viewport_layout.end_byte = other_part.paragraphs, other_part.start_byte, other_part.end_byte
			assemble_part(self, viewport_layout)
			local line = viewport_layout:get_line_at(self.other_part_offset, "down")
			scroll_anchor.start_byte, scroll_anchor.y, self.other_part = line.start_byte, line.top, nil
		else
			start_part_at(self, viewport_layout, estimate_offset_at_y(self, top))
			assemble_part(self, viewport_layout)
			local line = viewport_layout:get_line_at_y(top)
			scroll_anchor.start_byte, scroll_anchor.y = line.start_byte, line.top
		end
		self.unreported_movement = 0
	end
	-- From here on, all heights near the viewport are real, so coordinates are computed from the anchor.
	local anchor_y = scroll_anchor.y - self.unreported_movement
	if extend_part(self, viewport_layout, anchor_y - (top - max_distance) - (scroll_anchor.y - viewport_layout.start_y), bottom + max_distance - anchor_y - (viewport_layout.start_y + viewport_layout.height - scroll_anchor.y)) then
		assemble_part(self, viewport_layout)
		update_anchor(self)
	end
	local movement = self.unreported_movement
	if viewport_layout.height > (2 * MAX_VIEWPORTS_AWAY + 1) * max_distance then
		remove_distant_blocks(self, viewport_layout, top + movement + range_height / 2, MAX_VIEWPORTS_AWAY * max_distance)
		movement = self.unreported_movement
	end
	local line = viewport_layout:get_line_at_y(top + movement + 0.5)
	scroll_anchor.start_byte, scroll_anchor.y, self.unreported_movement = line.start_byte, line.top, 0
	self.first_line_offset = line.top - top - movement
	return movement
end

-- The position is relative to the top of the range that was displayed last.
function VirtualizedLayout:get_scroll_position()
	--: returns(ScrollPosition)
	return self.requested_scroll_position or { line_start_byte = self.scroll_anchor.start_byte, offset_from_viewport_top_px = self.first_line_offset }
end

-- The next call of show_range displays this position, whatever its parameters are.
function VirtualizedLayout:request_scroll_position(scroll_position)
	--: is(scroll_position, ScrollPosition)
	--: returns()
	self.requested_scroll_position = scroll_position
end

-- Returns the height of the whole text, which is partly estimated.
function VirtualizedLayout:get_height()
	--: returns(Number)
	local viewport_layout, content = self.viewport_layout, self.content
	if #viewport_layout.paragraphs == 0 then self:show_range(0, self.viewport_height) end
	local viewport_end_y = viewport_layout.start_y + viewport_layout.height
	if not has_text_after(self, viewport_layout) then return viewport_end_y end
	return viewport_end_y + estimate_y(self, content.byte_count + 1) - estimate_y(self, viewport_layout.end_byte) + self.line_height
end

-- The first visible line stays where it is, except for the movement that the next show_range returns.
function VirtualizedLayout:set_width(width)
	--: is(width, Optional(Number))
	--: returns()
	if width == self.width then return end
	self.width, self.other_part, self.estimated_rows = width, nil, nil
	self.viewport_layout.max_width = width or huge
	if #self.viewport_layout.paragraphs == 0 then return end
	assemble_part(self, self.viewport_layout)
	update_anchor(self)
end

-- Has to be called after the results of list_emphasis have changed.
function VirtualizedLayout:update_emphasis()
	--: returns()
	local viewport_layout, has_changed = self.viewport_layout, false
	for i, block in ipairs(viewport_layout.paragraphs) do
		local block_end_byte = block.start_byte + #block.text
		if not is_same_emphasis(block.emphasis, list_emphasis_in_block(self, block.start_byte, block_end_byte)) then
			local new_block = create_block(self, block.start_byte, block_end_byte, block)
			new_block:lay_out(self.width or huge)
			viewport_layout.paragraphs[i], has_changed = new_block, true
		end
	end
	if not has_changed then return end
	self.other_part = nil
	assemble_part(self, viewport_layout)
	update_anchor(self)
end

-- How many blocks an edit lays out at once. The others are laid out when they are displayed.
local MAX_BLOCKS_PER_CHANGE = 200

-- The first visible line stays where it is, except for the movement that the next show_range returns.
function VirtualizedLayout:replace_text_range(start_byte, end_byte, inserted_text)
	--: is(start_byte, Number); is(end_byte, Number); is(inserted_text, String)
	--: returns()
	local viewport_layout, scroll_anchor = self.viewport_layout, self.scroll_anchor
	local byte_count_change = #inserted_text - (end_byte - start_byte)
	self.content, self.other_part = piece_trees.replace_text_range(self.content, start_byte, end_byte, inserted_text), nil
	-- The first line of the text stays the first one, even if text is inserted before it.
	if scroll_anchor.start_byte > 0 then
		if scroll_anchor.start_byte >= end_byte and (start_byte < end_byte or scroll_anchor.start_byte > end_byte) then scroll_anchor.start_byte = scroll_anchor.start_byte + byte_count_change elseif scroll_anchor.start_byte > start_byte then scroll_anchor.start_byte = start_byte end
	end
	self:move_rows_after_edit(start_byte, end_byte, byte_count_change)
	if #viewport_layout.paragraphs == 0 then return end
	if end_byte < viewport_layout.start_byte then
		viewport_layout.start_byte, viewport_layout.end_byte = viewport_layout.start_byte + byte_count_change, viewport_layout.end_byte + byte_count_change
	elseif start_byte <= viewport_layout.end_byte then
		local kept_blocks, replaced_blocks, blocks_after, known_block_starts = {}, {}, {}, {}
		--: is(kept_blocks, List(layouts.Paragraph)); is(replaced_blocks, List(layouts.Paragraph)); is(blocks_after, List(layouts.Paragraph)); is(known_block_starts, List(Number))
		for _, block in ipairs(viewport_layout.paragraphs) do
			local block_end_byte = block.start_byte + #block.text
			if block_end_byte < start_byte or block_end_byte == start_byte and block.text:sub(-1) == "\n" then kept_blocks[#kept_blocks + 1] = block
			elseif block.start_byte > end_byte then blocks_after[#blocks_after + 1], known_block_starts[#known_block_starts + 1] = block, block.start_byte + byte_count_change
			else replaced_blocks[#replaced_blocks + 1] = block end
		end
		local block_start_byte = viewport_layout.start_byte
		local last_kept_block = kept_blocks[#kept_blocks]
		if last_kept_block then block_start_byte = last_kept_block.start_byte + #last_kept_block.text end
		if #kept_blocks == 0 and (start_byte < block_start_byte or piece_trees.get_text_range(self.content, block_start_byte - 1, block_start_byte + 1) == "\r\n") then
			local cut_limit = min(block_start_byte, start_byte)
			local paragraph_start_byte = get_paragraph_start(self, cut_limit)
			block_start_byte = cut_limit - paragraph_start_byte > MAX_UNSPLIT_BYTES and find_cut_before(self, cut_limit) or paragraph_start_byte
			local _, hidden_byte_count = get_rows_above(self, block_start_byte)
			viewport_layout.start_byte = block_start_byte - hidden_byte_count
		end
		local new_blocks, next_known_index, is_block_reused = {}, 1, {} --: is(new_blocks, List(layouts.Paragraph)); is(is_block_reused, Map(layouts.Paragraph, Boolean))
		local max_width = self.width or huge
		while true do
			block_start_byte = skip_hidden_paragraphs(self, block_start_byte)
			local block_end_byte = get_block_end(self, block_start_byte, known_block_starts)
			local block_text = piece_trees.get_text_range(self.content, block_start_byte, block_end_byte)
			local is_after_insertion = block_end_byte >= start_byte + #inserted_text
			local equal_block = nil --: is(equal_block, Optional(layouts.Paragraph))
			for _, replaced_block in ipairs(replaced_blocks) do
				if replaced_block.text == block_text and not is_block_reused[replaced_block] then
					equal_block = replaced_block
					break
				end
			end
			local similar_block = equal_block or is_after_insertion and replaced_blocks[#replaced_blocks] or #new_blocks == 0 and replaced_blocks[1] or nil
			if similar_block and is_block_reused[similar_block] then similar_block = nil end
			local can_reuse_block = equal_block and similar_block == equal_block and not equal_block.is_continued and get_paragraph_start(self, block_start_byte) == block_start_byte and is_same_emphasis(equal_block.emphasis, list_emphasis_in_block(self, block_start_byte, block_end_byte))
			local block = can_reuse_block and equal_block or create_block(self, block_start_byte, block_end_byte, similar_block)
			block.rows_above_height, block.hidden_byte_count = get_rows_above(self, block_start_byte)
			if similar_block then is_block_reused[similar_block] = true end
			block:lay_out(max_width)
			new_blocks[#new_blocks + 1], block_start_byte = block, block_end_byte
			while (known_block_starts[next_known_index] or huge) < block_start_byte do next_known_index = next_known_index + 1 end
			if known_block_starts[next_known_index] == block_start_byte then break end
			if is_after_insertion and next_known_index > #known_block_starts and (block_start_byte < self.content.byte_count or not is_paragraph_start(self, block_start_byte) or block_text == "") then break end
			if #new_blocks >= MAX_BLOCKS_PER_CHANGE then
				next_known_index = #known_block_starts + 1
				break
			end
		end
		for _, new_block in ipairs(new_blocks) do kept_blocks[#kept_blocks + 1] = new_block end
		for i = next_known_index, #blocks_after do
			local block_after, known_start = blocks_after[i], known_block_starts[i]
			if block_after and known_start then
				block_after.rows_above_height, block_after.hidden_byte_count = get_rows_above(self, known_start)
				kept_blocks[#kept_blocks + 1] = block_after
			end
		end
		viewport_layout.paragraphs = kept_blocks
	end
	assemble_part(self, viewport_layout)
	update_anchor(self)
	if not contains_offset(viewport_layout, scroll_anchor.start_byte) then
		-- The visible text was deleted. show_range lays out what is there now.
		viewport_layout.paragraphs = {}
		start_part_at(self, viewport_layout, scroll_anchor.start_byte)
		assemble_part(self, viewport_layout)
		update_anchor(self)
	end
end

-- Rows --------------------------------------------------------------------------

function VirtualizedLayout:move_rows_after_edit(start_byte, end_byte, byte_count_change)
	--: is(start_byte, Number); is(end_byte, Number); is(byte_count_change, Number)
	--: returns()
	self.estimated_rows = nil
	if #self.rows == 0 then return end
	local moved_rows = {} --: is(moved_rows, List(BlockRow))
	local function is_start(byte_offset)
		--: is(byte_offset, Number)
		--: returns(Boolean)
		return byte_offset == 0 or is_paragraph_start(self, byte_offset)
	end
	for _, known_row in ipairs(self.rows) do
		local is_after_edit = known_row.start_byte >= end_byte and known_row.start_byte > start_byte
		if is_after_edit or known_row.end_byte <= start_byte then
			local moved_row = is_after_edit and { start_byte = known_row.start_byte + byte_count_change, end_byte = known_row.end_byte + byte_count_change, height = known_row.height, name = known_row.name } or known_row
			--: is(moved_row, BlockRow)
			-- Only paragraphs next to the edit can have been joined.
			if (known_row.start_byte > end_byte + 1 or known_row.end_byte < start_byte - 1) or is_start(moved_row.start_byte) and is_start(moved_row.end_byte) then moved_rows[#moved_rows + 1] = moved_row end
		end
	end
	self.rows = moved_rows
end

-- The rows have to be in order, and can't overlap. A row is left out if one of its ends isn't the start of a paragraph. Edits move the
-- rows, and remove those that they change text in. The first visible line stays where it is.
function VirtualizedLayout:set_rows(rows)
	--: is(rows, List(BlockRow))
	--: returns()
	local viewport_layout, scroll_anchor, valid_rows, last_end_byte, is_unchanged = self.viewport_layout, self.scroll_anchor, {}, 0, true
	--: is(valid_rows, List(BlockRow))
	for _, row in ipairs(rows) do
		local is_at_paragraph_starts = (row.start_byte == 0 or is_paragraph_start(self, row.start_byte)) and (row.end_byte == row.start_byte or is_paragraph_start(self, row.end_byte))
		if is_at_paragraph_starts and row.start_byte >= last_end_byte and row.end_byte <= self.content.byte_count then
			valid_rows[#valid_rows + 1], last_end_byte = row, row.end_byte
			local old_row = self.rows[#valid_rows]
			is_unchanged = is_unchanged and old_row ~= nil and old_row.start_byte == row.start_byte and old_row.end_byte == row.end_byte and old_row.height == row.height
		end
	end
	is_unchanged = is_unchanged and #valid_rows == #self.rows
	self.rows = valid_rows
	if is_unchanged then return end
	self.estimated_rows, self.other_part = nil, nil
	if #viewport_layout.paragraphs == 0 then return end
	local height_above, height_below = scroll_anchor.y - viewport_layout.start_y, viewport_layout.start_y + viewport_layout.height - scroll_anchor.y
	self.spare_paragraphs = {}
	for _, block in ipairs(viewport_layout.paragraphs) do self.spare_paragraphs[block.start_byte] = block end
	scroll_anchor.start_byte = self:is_hidden(scroll_anchor.start_byte) and skip_hidden_paragraphs(self, scroll_anchor.start_byte) or scroll_anchor.start_byte
	start_part_at(self, viewport_layout, scroll_anchor.start_byte)
	extend_part(self, viewport_layout, height_above, height_below)
	self.spare_paragraphs = {}
	assemble_part(self, viewport_layout)
	update_anchor(self)
end

-- Returns whether a row replaces the paragraph that contains the byte.
function VirtualizedLayout:is_hidden(byte_offset)
	--: is(byte_offset, Number)
	--: returns(Boolean)
	local rows = self.rows
	local row = rows[find_last_row_index(self, function(row_index) local other_row = rows[row_index] return other_row ~= nil and other_row.start_byte <= byte_offset end)]
	return row ~= nil and byte_offset < row.end_byte
end

-- Returns the height of the rows directly above the paragraph that begins at the offset.
function VirtualizedLayout:get_rows_height_above(byte_offset)
	--: is(byte_offset, Number)
	--: returns(Number)
	return (get_rows_above(self, byte_offset))
end

-- Returns where the paragraph that begins at the offset begins, which is below the rows above it. At the end of a text without a line break
-- at the end, returns where the last paragraph ends. The result is estimated for text that isn't laid out.
function VirtualizedLayout:get_paragraph_y(byte_offset)
	--: is(byte_offset, Number)
	--: returns(Number)
	local viewport_layout, rows_above_height = self.viewport_layout, self:get_rows_height_above(byte_offset)
	if #viewport_layout.paragraphs == 0 then return estimate_y(self, byte_offset) + rows_above_height end
	if byte_offset < viewport_layout.start_byte then return viewport_layout.start_y - (estimate_y(self, viewport_layout.start_byte) - estimate_y(self, byte_offset)) + rows_above_height end
	if contains_offset(viewport_layout, byte_offset) then
		local block = viewport_layout:get_paragraph_at(byte_offset)
		if byte_offset == block.start_byte then return block.top end
		if byte_offset == viewport_layout.end_byte and has_text_after(self, viewport_layout) then return block.top + block.height + rows_above_height end
		return block.top + block.height
	end
	return viewport_layout.start_y + viewport_layout.height + estimate_y(self, byte_offset) - estimate_y(self, viewport_layout.end_byte) + rows_above_height
end

-- Returns the rows that are visible between two y coordinates.
function VirtualizedLayout:list_rows_between(top, bottom)
	--: is(top, Number); is(bottom, Number)
	--: returns(List(PlacedRow))
	local placed_rows, rows = {}, self.rows --: is(placed_rows, List(PlacedRow))
	if #rows == 0 then return placed_rows end
	for _, block in ipairs(self.viewport_layout.paragraphs) do
		if block.rows_above_height > 0 and block.top > top and block.top - block.rows_above_height < bottom then
			local block_start_byte = block.start_byte
			local index = find_last_row_index(self, function(row_index) local other_row = rows[row_index] return other_row ~= nil and other_row.end_byte <= block_start_byte end)
			local row, y, start_byte = rows[index], block.top, block_start_byte
			local rows_above_block = {} --: is(rows_above_block, List(PlacedRow))
			while row and row.end_byte == start_byte do
				y, start_byte, index = y - row.height, row.start_byte, index - 1
				if y < bottom and y + row.height > top then rows_above_block[#rows_above_block + 1] = { row = row, y = y } end
				row = rows[index]
			end
			for i = #rows_above_block, 1, -1 do placed_rows[#placed_rows + 1] = rows_above_block[i] end
		end
	end
	return placed_rows
end

-- Positions ---------------------------------------------------------------------


-- Extends the part that contains the offset in one direction, until is_sufficient(part) returns true or the text ends.
local function extend_until(self, byte_offset, direction, is_sufficient)
	--: is(self, VirtualizedLayout); is(byte_offset, Number); is(direction, Number); is(is_sufficient, Function({ layouts.TextLayout }, { Boolean }))
	--: returns()
	local part = get_part_at(self, byte_offset)
	while not is_sufficient(part) do
		if direction > 0 and not has_text_after(self, part) or direction < 0 and part.start_byte == 0 then return end
		if part == self.viewport_layout then
			part = layouts.create_partial_layout(self.style)
			part.max_width = self.width or huge
			start_part_at(self, part, byte_offset)
			self.other_part, self.other_part_offset = part, byte_offset
		end
		extend_part(self, part, direction < 0 and self.viewport_height or 0, direction > 0 and self.viewport_height or 0)
		assemble_part(self, part)
	end
end

function VirtualizedLayout:get_line_at_y(y)
	--: is(y, Number)
	--: returns(layouts.Line)
	local viewport_layout = self.viewport_layout
	local is_above, is_below = y < viewport_layout.start_y, y >= viewport_layout.start_y + viewport_layout.height
	if #viewport_layout.paragraphs == 0 or is_above and viewport_layout.start_byte > 0 or is_below and has_text_after(self, viewport_layout) then
		-- The caller uses the coordinates from before. The movement is returned by the next call of show_range.
		local movement = self:show_range(y, y + self.viewport_height)
		self.unreported_movement = self.unreported_movement + movement
		y = y + movement
	end
	return viewport_layout:get_line_at_y(y)
end

function VirtualizedLayout:get_line_at(byte_offset, affinity)
	--: is(byte_offset, Number); is(affinity, Optional(String))
	--: returns(layouts.Line)
	return get_part_at(self, byte_offset):get_line_at(byte_offset, affinity)
end

function VirtualizedLayout:get_line_relative_to(byte_offset, affinity, line_offset)
	--: is(line_offset, Number)
	--: is(byte_offset, Number); is(affinity, String)
	--: returns(Optional(layouts.Line))
	local line = nil --: is(line, Optional(layouts.Line))
	extend_until(self, byte_offset, line_offset, function(part)
		line = part:get_line_relative_to(byte_offset, affinity, line_offset)
		return line ~= nil
	end)
	return line
end

function VirtualizedLayout:get_line_direction(line)
	--: is(line, layouts.Line)
	--: returns(String)
	return self.viewport_layout:get_line_direction(line)
end
function VirtualizedLayout:get_caret_rectangle(byte_offset, affinity, width)
	--: is(byte_offset, Number); is(affinity, Optional(String)); is(width, Optional(Number))
	--: returns(Number, Number, Number, Number)
	return get_part_at(self, byte_offset):get_caret_rectangle(byte_offset, affinity, width)
end
function VirtualizedLayout:find_caret_position_in_line(line, x)
	--: is(line, layouts.Line); is(x, Number)
	--: returns(Number, String)
	return self.viewport_layout:find_caret_position_in_line(line, x)
end
function VirtualizedLayout:find_caret_position(x, y)
	--: is(x, Number); is(y, Number)
	--: returns(Number, String)
	return self.viewport_layout:find_caret_position_in_line(self:get_line_at_y(y), x)
end
-- Calls the function while no paragraph is hidden.
local function call_without_rows(self, callback)
	--: is(self, VirtualizedLayout); is(callback, Function({}, {}))
	--: returns()
	local viewport_layout, other_part, other_part_offset, rows, estimated_rows, has_hidden_text = self.viewport_layout, self.other_part, self.other_part_offset, self.rows, self.estimated_rows, false
	for _, row in ipairs(rows) do has_hidden_text = has_hidden_text or row.end_byte > row.start_byte end
	if not has_hidden_text then return callback() end
	self.viewport_layout, self.other_part, self.rows, self.estimated_rows = layouts.create_partial_layout(self.style), nil, {}, nil
	callback()
	self.viewport_layout, self.other_part, self.other_part_offset, self.rows, self.estimated_rows = viewport_layout, other_part, other_part_offset, rows, estimated_rows
end

function VirtualizedLayout:find_next_grapheme_offset(byte_offset, direction)
	--: is(byte_offset, Number); is(direction, Number)
	--: returns(Number)
	local next_offset = byte_offset
	call_without_rows(self, function() next_offset = get_part_at(self, byte_offset):find_next_grapheme_offset(byte_offset, direction) end)
	return next_offset
end

function VirtualizedLayout:find_visually_adjacent_position(byte_offset, affinity, direction)
	--: is(byte_offset, Number); is(affinity, String); is(direction, Number)
	--: returns(Number, String)
	local next_offset, next_affinity = byte_offset, affinity
	call_without_rows(self, function() next_offset, next_affinity = get_part_at(self, byte_offset):find_visually_adjacent_position(byte_offset, affinity, direction) end)
	return next_offset, next_affinity
end

function VirtualizedLayout:get_line_bounds(byte_offset, affinity)
	--: is(byte_offset, Number); is(affinity, Optional(String))
	--: returns(Number, String, Number, String)
	return get_part_at(self, byte_offset):get_line_bounds(byte_offset, affinity)
end
function VirtualizedLayout:get_word_range(byte_offset)
	--: is(byte_offset, Number)
	--: returns(Number, Number)
	return get_part_at(self, byte_offset):get_word_range(byte_offset)
end

-- Only returns rectangles in viewport_layout.
function VirtualizedLayout:list_selection_rectangles(start_byte, end_byte, first_line_index, last_line_index)
	--: is(start_byte, Number); is(end_byte, Number); is(first_line_index, Optional(Number)); is(last_line_index, Optional(Number))
	--: returns(List(layouts.LineRectangle))
	local viewport_layout = self.viewport_layout
	if min(start_byte, end_byte) >= viewport_layout.end_byte and viewport_layout.end_byte < self.content.byte_count or max(start_byte, end_byte) <= viewport_layout.start_byte then return {} end
	return viewport_layout:list_selection_rectangles(start_byte, end_byte, first_line_index, last_line_index)
end

function VirtualizedLayout:find_word_boundary(byte_offset, direction, word_edge)
	--: is(direction, Number)
	--: is(byte_offset, Number); is(word_edge, String)
	--: returns(Number)
	local word_boundary = direction > 0 and self.content.byte_count or 0
	call_without_rows(self, function()
		extend_until(self, byte_offset, direction, function(part)
			local boundary = part:find_word_boundary_in_paragraphs(byte_offset, direction, word_edge)
			word_boundary = boundary or word_boundary
			return boundary ~= nil
		end)
	end)
	return word_boundary
end

function VirtualizedLayout:get_paragraph_content_range(byte_offset)
	--: is(byte_offset, Number)
	--: returns(Number, Number)
	local start_byte = get_paragraph_start(self, byte_offset)
	local end_byte = get_paragraph_end(self, start_byte)
	local last_characters = piece_trees.get_text_range(self.content, max(start_byte, end_byte - 3), end_byte)
	for _, break_pattern in ipairs({ "\r\n$", "[\n\r\v\f\28-\30]$", "\194\133$", "\226\128[\168\169]$" }) do
		local break_position = last_characters:find(break_pattern)
		if break_position then return start_byte, end_byte - (#last_characters - break_position + 1) end
	end
	return start_byte, end_byte
end

-- Returns whether the text at the offset is laid out near the viewport, so that its coordinates aren't estimated.
function VirtualizedLayout:is_laid_out(byte_offset)
	--: is(byte_offset, Number)
	--: returns(Boolean)
	return contains_offset(self.viewport_layout, byte_offset)
end

-- Returns the number of the line that contains the byte, from 1. Wrapped lines don't count.
function VirtualizedLayout:get_line_number(byte_offset)
	--: is(byte_offset, Number)
	--: returns(Number)
	return (piece_trees.get_measured_values_before(self.content, byte_offset, piece_trees.line_and_utf16_measure)[1] or 0) + 1
end

virtualized_layout.VirtualizedLayout = VirtualizedLayout

return virtualized_layout
