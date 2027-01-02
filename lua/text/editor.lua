-- Shows a text that is being edited (text.edit): lays it out, says where carets, selections and marks are, moves the carets on the screen,
-- and handles the preedit of an input method. It draws nothing and handles no keys. The caller decides what a key or the pointer does,
-- draws what the methods return, and scrolls.
--
-- edited_text: The text. Typing, pasting and undo use it directly. Only one editor can show it.
-- layout: The text.layout to draw, which includes the preedit.
--
-- Coordinates are those of the layout: logical pixels from the upper left corner of the first line. A text with several lines is only laid
-- out near the viewport (text.virtualized_layout), so coordinates elsewhere are estimated. A password is displayed as one bullet for each
-- character, and input methods are told only that it is a password.
--
-- What callers can set:
--   highlighting: The colors of the text (writing.live_highlighting), or nil.
--   font_style_by_mark_name: Which highlighted text is "bold", "italic" or "bold italic". A mark such as "function.call" also gets the
--   style of "function".
--   search_match_provider: The search matches to mark (ui.field_search), or nil.
--   token_provider: The tokens of the text (ui.text_field), or nil.
--   problem_provider: The problems to mark (ui.field_help), or nil.
--   marked_comparison: A text.comparison whose differences are only marked next to the lines, or nil.
--   should_scroll_to_caret: Scrolls to the caret when it is drawn next, even without the focus.
local brackets = require("text.brackets")
local comparisons = require("text.comparison")
local syntax_highlighters = require("writing.syntax_highlighter")
local live_highlighting = require("writing.live_highlighting")
local difference = require("text.difference")
local edits = require("text.edit")
local foldings = require("text.folding")
local assisted_texts = require("writing.assisted_text")
local line_edits = require("text.line_edits")
local input_methods = require("input.input_method")
local layouts = require("text.layout")
local virtualized_layouts = require("text.virtualized_layout")
local regular_expressions = require("text.regular_expression")
local piece_trees = require("text.piece_tree")
local segmentation = require("unicode.segmentation")
local utf8 = require("unicode.utf8")

local M = {}

local floor, max, min = math.floor, math.max, math.min
local one_line = edits.collapse_line_breaks

-- About how many bytes of text around the caret input methods get.
local MAX_SURROUNDING_BYTES = 4000

local SearchMatchProvider = {} --: is_interface(SearchMatchProvider)
function SearchMatchProvider.list_matches_in_range(start_byte, end_byte)
	--: is(start_byte, Number); is(end_byte, Number)
	--: returns(List(regular_expressions.Match))
end
--: ProblemProvider = { list_problems_in_range = Method({ Number, Number }, { List(assisted_texts.LocatedProblem) }) }
-- A part of the text that is displayed as one unit, such as a name with its value in a search. It is still edited character by character.
-- name_end_byte: After its name.
--: TextToken = { start_byte = Number, name_end_byte = Number, end_byte = Number }
local TokenProvider = {} --: is_interface(TokenProvider)
function TokenProvider.list_tokens_in_range(start_byte, end_byte)
	--: is(start_byte, Number); is(end_byte, Number)
	--: returns(List(TextToken))
end

-- What a layout has to provide, with positions in the edited text.
--: DisplayedText = { get_line_at_y = Method({ Number }, { layouts.Line }), get_line_at = Method({ Number, Optional(String) }, { layouts.Line }), get_line_direction = Method({ layouts.Line }, { String }), get_caret_rectangle = Method({ Number, Optional(String), Optional(Number) }, { Number, Number, Number, Number }), find_caret_position = Method({ Number, Number }, { Number, String }), find_caret_position_in_line = Method({ layouts.Line, Number }, { Number, String }), get_line_relative_to = Method({ Number, String, Number }, { Optional(layouts.Line) }), list_selection_rectangles = Method({ Number, Number, Optional(Number), Optional(Number) }, { List(layouts.LineRectangle) }), find_next_grapheme_offset = Method({ Number, Number }, { Number }), find_visually_adjacent_position = Method({ Number, String, Number }, { Number, String }), find_word_boundary = Method({ Number, Number, String }, { Number }), get_line_bounds = Method({ Number, String }, { Number, String, Number, String }), get_word_range = Method({ Number }, { Number, Number }), get_paragraph_content_range = Method({ Number }, { Number, Number }), replace_text_range = Method({ Number, Number, String }, {}), set_width = Method({ Optional(Number), Optional(Number) }, {}) }

-- Text that an input method is composing. cursor_byte: In this text. nil hides the caret.
--: local PreeditSegment = input_methods.PreeditSegment
--: Preedit = { text = String, cursor_byte = Optional(Number), segments = List(PreeditSegment) }

-- A selection in the base of a comparison. text_selections, comparison_revision: Those at the time it was made. The selection ends when
-- they change.
-- pressed_start_byte, pressed_end_byte: The unit where the pointer was pressed.
--: BaseSelection = { start_byte = Number, end_byte = Number, pressed_start_byte = Number, pressed_end_byte = Number, selection_unit = String, text_selections = List(edits.Selection), comparison_revision = Number }
--: PointerSelection = { selection_unit = String, pressed_start_byte = Number, pressed_end_byte = Number, other_selections = List(edits.Selection) }

-- Returns the last code point boundary at or before the offset.
local function get_code_point_boundary_before(content, byte_offset)
	--: is(content, piece_trees.PieceTree)
	--: returns(Number)
	byte_offset = max(0, min(byte_offset, content.byte_count))
	while byte_offset > 0 and piece_trees.get_text_range(content, byte_offset, byte_offset + 1):find("^[\128-\191]") do byte_offset = byte_offset - 1 end
	return byte_offset
end

local function get_code_point_boundary_after(content, byte_offset)
	--: is(content, piece_trees.PieceTree)
	--: returns(Number)
	byte_offset = max(0, min(byte_offset, content.byte_count))
	while piece_trees.get_text_range(content, byte_offset, byte_offset + 1):find("^[\128-\191]") do byte_offset = byte_offset + 1 end
	return byte_offset
end

-- Masked text ---------------------------------------------------------------

-- Is displayed for each grapheme cluster of a password.
local MASK_CHARACTER = "\226\128\162"

-- A password: its text, and mask_layout with one bullet for each grapheme cluster. Words aren't recognizable, so the whole text counts as
-- one word.
-- bullet_count_by_offset: How many bullets are before each grapheme boundary.
local MaskedText = {}
MaskedText.__index = MaskedText

function MaskedText:set_text(text)
	--: is(text, String)
	--: returns()
	local code_points, code_point_starts = utf8.decode_lossy(text)
	local grapheme_ends = segmentation.find_grapheme_cluster_boundaries(code_points)
	local grapheme_boundaries, bullet_count_by_offset = { 0 }, { [0] = 0 }
	--: is(bullet_count_by_offset, Map(Number, Number))
	for i, code_point_start in ipairs(code_point_starts) do
		if i > 1 and (grapheme_ends[i - 1] or i > #code_points) then
			bullet_count_by_offset[code_point_start] = #grapheme_boundaries
			grapheme_boundaries[#grapheme_boundaries + 1] = code_point_start
		end
	end
	self.text, self.grapheme_boundaries, self.bullet_count_by_offset = text, grapheme_boundaries, bullet_count_by_offset
	self.mask_layout:replace_text_range(0, #self.mask_layout.text, MASK_CHARACTER:rep(#grapheme_boundaries - 1))
end

local function create_masked_text(text, style)
	local masked_text = setmetatable({ text = "", grapheme_boundaries = { 0 }, bullet_count_by_offset = { [0] = 0 }, mask_layout = layouts.create_layout("", style) }, MaskedText)
	masked_text:set_text(text)
	return masked_text
end

-- For an offset within a grapheme cluster, returns the position of its start.
function MaskedText:get_mask_offset(byte_offset)
	--: is(byte_offset, Number)
	--: returns(Number)
	local bullet_count = self.bullet_count_by_offset[byte_offset]
	while not bullet_count do
		byte_offset = byte_offset - 1
		bullet_count = self.bullet_count_by_offset[byte_offset]
	end
	return bullet_count * #MASK_CHARACTER
end

function MaskedText:get_text_offset(mask_offset) return self.grapheme_boundaries[floor(mask_offset / #MASK_CHARACTER) + 1] or #self.text end

function MaskedText:set_width(max_width, box_width) self.mask_layout:set_width(max_width, box_width) end

function MaskedText:replace_text_range(start_byte, end_byte, inserted_text) self:set_text(self.text:sub(1, start_byte) .. inserted_text .. self.text:sub(end_byte + 1)) end

function MaskedText:get_line_at_y(y) return self.mask_layout:get_line_at_y(y) end

function MaskedText:get_line_direction(line) return self.mask_layout:get_line_direction(line) end

function MaskedText:get_line_at(byte_offset, affinity) return self.mask_layout:get_line_at(self:get_mask_offset(byte_offset), affinity) end

function MaskedText:get_caret_rectangle(byte_offset, affinity) return self.mask_layout:get_caret_rectangle(self:get_mask_offset(byte_offset), affinity) end

function MaskedText:find_caret_position(x, y)
	local mask_offset, affinity = self.mask_layout:find_caret_position(x, y)
	return self:get_text_offset(mask_offset), affinity
end

function MaskedText:find_caret_position_in_line(line, x)
	local mask_offset, affinity = self.mask_layout:find_caret_position_in_line(line, x)
	return self:get_text_offset(mask_offset), affinity
end

function MaskedText:get_line_relative_to(byte_offset, affinity, line_offset) return self.mask_layout:get_line_relative_to(self:get_mask_offset(byte_offset), affinity, line_offset) end

function MaskedText:list_selection_rectangles(start_byte, end_byte, first_line_index, last_line_index)
	return self.mask_layout:list_selection_rectangles(self:get_mask_offset(start_byte), self:get_mask_offset(end_byte), first_line_index, last_line_index)
end

function MaskedText:find_next_grapheme_offset(byte_offset, direction) return self:get_text_offset(self.mask_layout:find_next_grapheme_offset(self:get_mask_offset(byte_offset), direction)) end

function MaskedText:find_visually_adjacent_position(byte_offset, affinity, direction)
	local mask_offset, new_affinity = self.mask_layout:find_visually_adjacent_position(self:get_mask_offset(byte_offset), affinity, direction)
	return self:get_text_offset(mask_offset), new_affinity
end

function MaskedText:find_word_boundary(_, direction) return direction > 0 and #self.text or 0 end

function MaskedText:get_line_bounds(byte_offset, affinity)
	local start_offset, start_affinity, end_offset, end_affinity = self.mask_layout:get_line_bounds(self:get_mask_offset(byte_offset), affinity)
	return self:get_text_offset(start_offset), start_affinity, self:get_text_offset(end_offset), end_affinity
end

function MaskedText:get_word_range() return 0, #self.text end

function MaskedText:get_paragraph_content_range() return 0, #self.text end
--: extends(MaskedText, DisplayedText)
--: extends(layouts.TextLayout, DisplayedText)
--: extends(virtualized_layouts.VirtualizedLayout, DisplayedText)

-- The editor ------------------------------------------------------------------

-- displayed_text is the edited text, with the preedit inserted at the caret. There is no selection while there is a preedit. Everything
-- that moves the caret or changes the text removes the preedit first.
local TextEditor = {}
TextEditor.__index = TextEditor

-- Returns what displays the text, the layout to draw, and for a text with several lines, its virtualized layout. previous_layout: The one
-- in another style.
local function create_displayed_text(edited_text, style, is_password_visible, previous_layout)
	--: is(edited_text, edits.Text)
	--: is(style, layouts.TextStyle)
	--: is(is_password_visible, Boolean)
	--: is(previous_layout, Optional(virtualized_layouts.VirtualizedLayout))
	--: returns(DisplayedText, layouts.TextLayout, Optional(virtualized_layouts.VirtualizedLayout))
	if edited_text.password and not is_password_visible then
		local masked_text = create_masked_text(edited_text:text(), style)
		return masked_text, masked_text.mask_layout, nil
	elseif edited_text.multiline then
		local virtualized_layout = virtualized_layouts.create_virtualized_layout(edited_text.content, style, previous_layout)
		return virtualized_layout, virtualized_layout.viewport_layout, virtualized_layout
	end
	local text_layout = layouts.create_layout(edited_text:text(), style)
	return text_layout, text_layout, nil
end

-- Returns the value for the name of a mark. If there is none for "function.call", returns that of "function".
local function find_by_mark_name(value_by_mark_name, mark_name)
	--: is(value_by_mark_name, Map(String, T))
	--: is(mark_name, String)
	--: returns(Optional(T))
	local value = value_by_mark_name[mark_name]
	while not value and mark_name:find(".", 1, true) do
		mark_name = mark_name:match("^(.*)%.") or ""
		value = value_by_mark_name[mark_name]
	end
	return value
end
M.find_by_mark_name = find_by_mark_name

function M.create_editor(edited_text, style)
	--: is(style, layouts.TextStyle)
	--: is(edited_text, edits.Text)
	--: returns(TextEditor)
	local displayed_text, drawn_layout, virtualized_layout = create_displayed_text(edited_text, style, false, nil)
	local highlighting = nil
	--: is(highlighting, Optional(live_highlighting.LiveHighlighting))
	local font_style_by_mark_name, displayed_marks = nil, nil
	--: is(font_style_by_mark_name, Optional(Map(String, String)))
	--: is(displayed_marks, Optional(List(syntax_highlighters.HighlightedRange)))
	local comparison, removed_text_layouts, displayed_revision = nil, {}, -1
	--: is(comparison, Optional(comparisons.Comparison)); is(removed_text_layouts, Map(String, virtualized_layouts.VirtualizedLayout))
	local marked_comparison = nil --: is(marked_comparison, Optional(comparisons.Comparison))
	local base_selection, folding = nil, nil --: is(base_selection, Optional(BaseSelection)); is(folding, Optional(foldings.Folding))
	local problem_provider = nil --: is(problem_provider, Optional(ProblemProvider))
	local pointer_selection = nil --: is(pointer_selection, Optional(PointerSelection))
	local indentation_unit_content = nil --: is(indentation_unit_content, Optional(piece_trees.PieceTree))
	local search_match_provider, selected_whole_words = nil, nil --: is(search_match_provider, Optional(SearchMatchProvider)); is(selected_whole_words, Optional(List(edits.Selection)))
	local editor = setmetatable({ indentation_unit = "    ", indentation_unit_content = indentation_unit_content, problem_provider = problem_provider, search_match_provider = search_match_provider, token_provider = nil, selected_whole_words = selected_whole_words, should_scroll_to_caret = false, edited_text = edited_text, folding = folding, comparison = comparison, marked_comparison = marked_comparison, removed_text_layouts = removed_text_layouts, displayed_revision = displayed_revision, is_base_beside_text = false, base_offset_x = 0, base_edge_distance = 0, base_selection = base_selection, height_below_text = 0, highlighting = highlighting, font_style_by_mark_name = font_style_by_mark_name, displayed_marks = displayed_marks, highlights_brackets = false, displayed_text = displayed_text, layout = drawn_layout, virtualized_layout = virtualized_layout, width = nil, preedit = nil, pointer_selection = pointer_selection, hovered_fold_offset = nil }, TextEditor)
	--: is(editor.hovered_fold_offset, Optional(Number)); is(editor.token_provider, Optional(TokenProvider))
	edited_text.view = {
		on_before_change = function() editor:drop_preedit() end,
		on_text_replaced = function(start_byte, end_byte, inserted_text) editor.displayed_text:replace_text_range(start_byte, end_byte, inserted_text) end,
		on_content_shared = function(content) if virtualized_layout then virtualized_layout.content = content end end,
	}
	editor:connect_emphasis()
	return editor
end

-- Returns the highlighting marks in a range of the displayed text, with the preedit taken into account. is_visible: Whether the range is
-- drawn now.
function TextEditor:list_marks(start_byte, end_byte, is_visible)
	--: is(start_byte, Number)
	--: is(end_byte, Number)
	--: is(is_visible, Boolean)
	--: returns(List(syntax_highlighters.HighlightedRange))
	local highlighting, preedit, caret = self.highlighting, self.preedit, self.edited_text.caret
	if not highlighting or self.edited_text.password then return {} end
	local preedit_byte_count = preedit and #preedit.text or 0
	local text_start_byte = start_byte <= caret and start_byte or max(caret, start_byte - preedit_byte_count)
	local text_end_byte = end_byte <= caret and end_byte or max(caret, end_byte - preedit_byte_count)
	if is_visible then highlighting:request_range(text_start_byte, text_end_byte) end
	local marks = highlighting:get_ranges_between(text_start_byte, text_end_byte)
	return preedit and syntax_highlighters.move_ranges_by_edits(marks, { { start_byte = caret, removed_byte_count = 0, added_text = preedit.text } }) or marks
end

function TextEditor:connect_emphasis()
	--: returns()
	local virtualized_layout = self.virtualized_layout
	if not virtualized_layout then return end
	virtualized_layout.list_emphasis = function(start_byte, end_byte)
		--: is(start_byte, Number); is(end_byte, Number)
		--: returns(List(layouts.Emphasis))
		local emphasis_ranges, font_style_by_mark_name = {}, self.font_style_by_mark_name
		--: is(emphasis_ranges, List(layouts.Emphasis))
		if not font_style_by_mark_name then return emphasis_ranges end
		for _, mark in ipairs(self:list_marks(start_byte, end_byte, false)) do
			local font_style = find_by_mark_name(font_style_by_mark_name, mark.highlight_name)
			if font_style then emphasis_ranges[#emphasis_ranges + 1] = { start_byte = mark.start_byte, end_byte = mark.end_byte, font_style = font_style } end
		end
		return emphasis_ranges
	end
end

-- Returns the colored ranges of each line, as draw.display_list needs them. layout_start_byte: Where the text of the lines begins in the
-- text of the marks.
local function get_colored_ranges_by_line(lines, first_line_index, last_line_index, marks, layout_start_byte, color_by_mark_name)
	--: is(lines, List(layouts.Line)); is(first_line_index, Number); is(last_line_index, Number); is(marks, List(syntax_highlighters.HighlightedRange)); is(layout_start_byte, Number); is(color_by_mark_name, Map(String, Number))
	--: returns(Map(Number, List(layouts.ColoredRange)))
	local colored_ranges_by_line = {} --: is(colored_ranges_by_line, Map(Number, List(layouts.ColoredRange)))
	local mark_index = 1
	for line_index = first_line_index, last_line_index do
		local line, colored_ranges = lines[line_index], {}
		--: is(colored_ranges, List(layouts.ColoredRange))
		local mark = marks[mark_index]
		while line and mark and mark.start_byte - layout_start_byte < line.end_byte do
			local color = find_by_mark_name(color_by_mark_name, mark.highlight_name)
			if color and mark.end_byte - layout_start_byte > line.start_byte then
				local paragraph, paragraph_start = line.paragraph, line.start_byte - line.start_in_paragraph
				local first_index, last_index = paragraph:get_code_point_index(max(mark.start_byte - layout_start_byte, line.start_byte) - paragraph_start), paragraph:get_code_point_index(min(mark.end_byte - layout_start_byte, line.end_byte) - 1 - paragraph_start)
				colored_ranges[#colored_ranges + 1] = { first_code_point_offset = first_index - line.first_code_point_index, last_code_point_offset = last_index - line.first_code_point_index, color = color }
			end
			-- If it continues in the next line, it is needed there too.
			if mark.end_byte - layout_start_byte > line.end_byte then break end
			mark_index = mark_index + 1
			mark = marks[mark_index]
		end
		if #colored_ranges > 0 then colored_ranges_by_line[line_index] = colored_ranges end
	end
	return colored_ranges_by_line
end
M.get_colored_ranges_by_line = get_colored_ranges_by_line

-- Returns the colored ranges by line index, for the lines that have any. color_by_mark_name: See find_by_mark_name.
function TextEditor:get_line_colors(first_line_index, last_line_index, color_by_mark_name)
	--: is(first_line_index, Number)
	--: is(last_line_index, Number)
	--: is(color_by_mark_name, Map(String, Number))
	--: returns(Map(Number, List(layouts.ColoredRange)))
	local highlighting, lines = self.highlighting, self.layout.lines
	local first_line, last_line = lines[first_line_index], lines[last_line_index]
	if not highlighting or not first_line or not last_line or self.edited_text.password then return {} end
	return get_colored_ranges_by_line(lines, first_line_index, last_line_index, self:list_marks(first_line.start_byte, last_line.end_byte, true), 0, color_by_mark_name)
end


-- Does the same as get_line_colors for the lines of removed text.
function TextEditor:get_removed_line_colors(removed_lines, color_by_mark_name)
	--: is(removed_lines, RemovedLines); is(color_by_mark_name, Map(String, Number))
	--: returns(Map(Number, List(layouts.ColoredRange)))
	local highlighting, lines = self.comparison and self.comparison.coloring, removed_lines.removed_text_layout.viewport_layout.lines
	local first_line, last_line = lines[removed_lines.first_line_index], lines[removed_lines.last_line_index]
	if not highlighting or not first_line or not last_line then return {} end
	return get_colored_ranges_by_line(lines, removed_lines.first_line_index, removed_lines.last_line_index, highlighting:get_ranges_between(removed_lines.base_start_byte + first_line.start_byte, removed_lines.base_start_byte + last_line.end_byte), removed_lines.base_start_byte, color_by_mark_name)
end

-- Does the same as get_line_colors for a line that the base has too. base_byte_delta: How much further it is in the base. Returns nil if
-- the colors of the base aren't known.
function TextEditor:get_unchanged_line_colors(line_index, base_byte_delta, color_by_mark_name)
	--: is(line_index, Number); is(base_byte_delta, Number); is(color_by_mark_name, Map(String, Number))
	--: returns(Optional(List(layouts.ColoredRange)))
	local highlighting, lines = self.comparison and self.comparison.coloring, self.layout.lines
	local line = lines[line_index]
	if not highlighting or not line then return nil end
	return get_colored_ranges_by_line(lines, line_index, line_index, highlighting:get_ranges_between(line.start_byte + base_byte_delta, line.end_byte + base_byte_delta), base_byte_delta, color_by_mark_name)[line_index]
end

-- Lays out the text in another style. is_password_visible: Displays the text of a password.
function TextEditor:set_style(style, is_password_visible)
	--: is(style, layouts.TextStyle)
	--: is(is_password_visible, Optional(Boolean))
	--: returns()
	self:drop_preedit()
	self.displayed_text, self.layout, self.virtualized_layout = create_displayed_text(self.edited_text, style, is_password_visible == true, self.virtualized_layout)
	self.removed_text_layouts, self.displayed_revision = {}, -1
	self:connect_emphasis()
	self.displayed_text:set_width(self.width)
end

local MAX_LAYOUT_ROUNDS = 8

-- See the method of text.virtualized_layout.
function TextEditor:set_visible_range(top, bottom)
	--: is(top, Number)
	--: is(bottom, Number)
	--: returns(Number)
	local virtualized_layout, highlighting = self.virtualized_layout, self.highlighting
	if not virtualized_layout then return 0 end
	local marks = highlighting and self.font_style_by_mark_name and highlighting.ranges or nil
	if marks ~= self.displayed_marks then
		self.displayed_marks = marks
		virtualized_layout:update_emphasis()
	end
	if not self.comparison then
		self:update_fold_rows(virtualized_layout)
		return virtualized_layout:show_range(top, bottom)
	end
	self:update_comparison_rows(virtualized_layout)
	local movement, round_count, has_changed = 0, 0, false
	repeat
		movement, round_count = movement + virtualized_layout:show_range(top + movement, bottom + movement), round_count + 1
		has_changed = self:lay_out_removed_text(virtualized_layout, top + movement, bottom + movement)
		if has_changed then
			self.displayed_revision = -1
			self:update_comparison_rows(virtualized_layout)
		end
	-- This ends soon, because real heights replace estimated ones. Otherwise, the rows are correct in the next frame.
	until not has_changed or round_count == MAX_LAYOUT_ROUNDS
	return movement
end

-- While a comparison is displayed, only unchanged lines are folded.
function TextEditor:update_fold_rows(virtualized_layout)
	--: is(virtualized_layout, virtualized_layouts.VirtualizedLayout)
	--: returns()
	local folding = self.folding
	if not folding then return end
	folding:open_folds_at_selections()
	if self.displayed_revision == folding.revision then return end
	self.displayed_revision = folding.revision
	local rows = {} --: is(rows, List(virtualized_layouts.BlockRow))
	for i, fold in ipairs(folding:list_outermost_folds()) do rows[i] = { start_byte = fold.start_byte, end_byte = fold.end_byte, height = 0, name = ("fold %d %d"):format(fold.hidden_line_count, fold.start_byte) } end
	virtualized_layout:set_rows(rows)
end

-- Hides the folded lines of a text.folding.
function TextEditor:set_folding(folding)
	--: is(folding, Optional(foldings.Folding))
	--: returns()
	if self.folding == folding then return end
	self.folding, self.displayed_revision = folding, -1
	local virtualized_layout = self.virtualized_layout
	if virtualized_layout and not folding and not self.comparison then virtualized_layout:set_rows({}) end
end

-- x, y, width, height: Of the mark that replaces the hidden lines, after the end of the line. It is only drawn if is_folded. line_top,
-- ascent: Of the first line that the paragraph is wrapped to. line_start_byte: Where the paragraph begins.
--: FoldMark = { x = Number, y = Number, width = Number, height = Number, ascent = Number, is_folded = Boolean, line_start_byte = Number, line_top = Number }
-- Returns a mark for each line that is folded or can be.
function TextEditor:list_fold_marks(first_line_index, last_line_index)
	--: is(first_line_index, Number); is(last_line_index, Number)
	--: returns(List(FoldMark))
	local fold_marks, folding, virtualized_layout, lines = {}, self.folding, self.virtualized_layout, self.layout.lines --: is(fold_marks, List(FoldMark))
	if not folding or not virtualized_layout or self.comparison then return fold_marks end
	local font_size = virtualized_layout.style.size
	for line_index = first_line_index, last_line_index do
		local line, next_line, previous_line = lines[line_index], lines[line_index + 1], lines[line_index - 1]
		-- The mark is after the last line of the paragraph, and the control next to its first line.
		if line and not line.paragraph.is_continued and (not previous_line or previous_line.paragraph ~= line.paragraph) then
			local last_wrapped_line = line
			while next_line and next_line.paragraph == line.paragraph do last_wrapped_line, next_line = next_line, lines[next_line.index + 1] end
			local is_folded = next_line ~= nil and next_line.paragraph.hidden_byte_count > 0
			if is_folded or folding:can_fold(line.start_byte) then
				local mark_width = font_size * 1.5
				fold_marks[#fold_marks + 1] = { x = max(0, min(last_wrapped_line.x + last_wrapped_line.width + font_size * 0.5, (self.width or math.huge) - mark_width)), y = last_wrapped_line.top, width = mark_width, height = last_wrapped_line.height, ascent = line.ascent, is_folded = is_folded, line_start_byte = line.start_byte, line_top = line.top }
			end
		end
	end
	return fold_marks
end

-- Returns the start of the lines that a press at this point folds or unfolds, or nil.
local function get_fold_control_at(self, x, y)
	--: is(self, TextEditor); is(x, Number); is(y, Number)
	--: returns(Optional(Number))
	local virtualized_layout, folding = self.virtualized_layout, self.folding
	if not virtualized_layout or not folding or self.comparison then return nil end
	local line_index = virtualized_layout:get_line_at_y(y).index
	local lines = self.layout.lines
	while line_index > 1 and (lines[line_index - 1] or error("no line")).paragraph == (lines[line_index] or error("no line")).paragraph do line_index = line_index - 1 end
	local fold_mark = self:list_fold_marks(line_index, line_index)[1]
	if not fold_mark then return nil end
	local is_on_mark = fold_mark.is_folded and x >= fold_mark.x and x < fold_mark.x + fold_mark.width and y >= fold_mark.y and y < fold_mark.y + fold_mark.height
	local is_in_gutter = x < 0 and x >= -virtualized_layout.style.size and y >= fold_mark.line_top and y < fold_mark.y + fold_mark.height
	return (is_on_mark or is_in_gutter) and fold_mark.line_start_byte or nil
end

-- Handles a movement of the pointer; nil means that it isn't over the text. Returns whether anything has to be drawn differently, and the
-- start of the folded lines whose mark it is over, or nil.
function TextEditor:set_pointer_position(x, y)
	--: is(x, Optional(Number)); is(y, Optional(Number))
	--: returns(Boolean, Optional(foldings.Fold))
	local fold_offset = x and y and not self:is_in_base_column(x) and get_fold_control_at(self, x, y) or nil
	local has_changed, folding = fold_offset ~= self.hovered_fold_offset, self.folding
	self.hovered_fold_offset = fold_offset
	return has_changed, fold_offset and folding and folding:get_fold_below(fold_offset) or nil
end

-- Returns the y coordinate and height of the lines that a press would fold, or nil.
function TextEditor:get_hovered_foldable_area(first_line_index, last_line_index)
	--: is(first_line_index, Number); is(last_line_index, Number)
	--: returns(Optional(Number), Optional(Number))
	local folding, fold_offset, lines = self.folding, self.hovered_fold_offset, self.layout.lines
	local last_line = lines[last_line_index]
	if not folding or not fold_offset or not last_line or folding:get_fold_below(fold_offset) or not folding:can_fold(fold_offset) then return nil, nil end
	local foldable_range, top, bottom = folding:get_foldable_range(fold_offset, last_line.start_byte), nil, 0 --: is(top, Optional(Number))
	if not foldable_range then return nil, nil end
	for line_index = first_line_index, last_line_index do
		local line = lines[line_index]
		if line and line.start_byte >= foldable_range.start_byte and line.start_byte < foldable_range.end_byte then top, bottom = top or line.top, line.top + line.height end
	end
	return top, top and bottom - top
end

-- Returns the start of the unchanged lines that a press at this height displays, or nil.
local function get_unchanged_run_at(self, y)
	--: is(self, TextEditor); is(y, Number)
	--: returns(Optional(Number))
	local virtualized_layout = self.virtualized_layout
	if not self.comparison or not virtualized_layout then return nil end
	for _, placed_row in ipairs(virtualized_layout:list_rows_between(y, y + 1)) do if placed_row.row.end_byte > placed_row.row.start_byte then return placed_row.row.start_byte end end
	return nil
end

-- Returns whether a press at this point folds, unfolds or displays lines, rather than changing the selection.
function TextEditor:is_control_at(x, y)
	--: is(x, Number); is(y, Number)
	--: returns(Boolean)
	return get_unchanged_run_at(self, y) ~= nil or not self:is_in_base_column(x) and get_fold_control_at(self, x, y) ~= nil
end

-- Displays the differences from another version (text.comparison): removed lines in rows between the lines, and unchanged parts folded into
-- a row each.
-- nil: Displays none.
function TextEditor:set_comparison(comparison)
	--: is(comparison, Optional(comparisons.Comparison))
	--: returns()
	if self.comparison == comparison then return end
	self.comparison, self.removed_text_layouts, self.displayed_revision = comparison, {}, -1
	local virtualized_layout = self.virtualized_layout
	if virtualized_layout and not comparison then virtualized_layout:set_rows({}) end
	self.displayed_revision = -1
end

-- The height of the row for folded lines.
local FOLD_ROW_LINES = 1.5

local function get_region_name(region)
	--: is(region, difference.Region)
	--: returns(String)
	return ("%d %d"):format(region.before_start_byte, region.before_end_byte)
end

-- Returns how much higher the removed lines of a region are than those that replaced them, or 0.
local function get_gap_height(self, virtualized_layout, region)
	--: is(self, TextEditor); is(virtualized_layout, virtualized_layouts.VirtualizedLayout); is(region, difference.Region)
	--: returns(Number)
	local removed_text_layout = self.removed_text_layouts[get_region_name(region)]
	if not removed_text_layout then return 0 end
	local start_byte, end_byte = region.after_start_byte, region.after_end_byte
	local added_height = end_byte > start_byte and virtualized_layout:get_paragraph_y(end_byte) - virtualized_layout:get_paragraph_y(start_byte) or 0
	-- At the end of a text without a line break there, there is no row above.
	if end_byte > start_byte and not self:is_end_without_line_break(end_byte) then added_height = added_height - virtualized_layout:get_rows_height_above(end_byte) end
	return max(0, removed_text_layout:get_height() - added_height)
end

-- Returns whether the text ends here without a line break. There can't be a row below then.
function TextEditor:is_end_without_line_break(byte_offset)
	--: is(byte_offset, Number)
	--: returns(Boolean)
	local content = self.edited_text.content
	return byte_offset > 0 and byte_offset == content.byte_count and not piece_trees.get_text_range(content, byte_offset - 1, byte_offset):find("[\r\n]")
end

-- Displays the base of the comparison next to the text, rather than removed lines between those of the text. base_offset_x: How far to the
-- left of the text the base is. base_edge_distance: How far to the left of the text its column ends.
function TextEditor:set_base_beside_text(is_base_beside_text, base_offset_x, base_edge_distance)
	--: is(is_base_beside_text, Boolean); is(base_offset_x, Number); is(base_edge_distance, Number)
	--: returns()
	self.base_offset_x, self.base_edge_distance = base_offset_x, base_edge_distance
	if self.is_base_beside_text == is_base_beside_text then return end
	self.is_base_beside_text, self.displayed_revision, self.base_selection = is_base_beside_text, -1, nil
end

-- Returns whether an x coordinate is in the column of the base.
function TextEditor:is_in_base_column(x)
	--: is(x, Number)
	--: returns(Boolean)
	return self.is_base_beside_text and self.comparison ~= nil and x < -self.base_edge_distance
end

-- Returns how much further the text after a region is in the base. nil stands for the text before all regions.
local function get_base_byte_delta(region)
	--: is(region, Optional(difference.Region))
	--: returns(Number)
	return region and region.before_end_byte - region.after_end_byte or 0
end

-- Returns the position in the base at a point in its column, and the start and end of the unit there.
local function get_base_position_at(self, x, y, selection_unit)
	--: is(self, TextEditor); is(x, Number); is(y, Number); is(selection_unit, String)
	--: returns(Number, Number, Number)
	local comparison, virtualized_layout = self.comparison, self.virtualized_layout
	if not comparison or not virtualized_layout then return 0, 0, 0 end
	local displayed_text, y_in_displayed_text, base_byte_delta = virtualized_layout, y, 0
	local removed_block = self:list_removed_blocks_between(y, y + 0.01)[1]
	if removed_block then
		displayed_text, y_in_displayed_text, base_byte_delta = removed_block.removed_text_layout, y - removed_block.y, removed_block.region.before_start_byte
	else
		local line = virtualized_layout:get_line_at_y(y)
		local region_index = comparison:get_first_region_index(line.start_byte)
		local region = comparison.regions[region_index]
		-- Next to added lines, the base column is empty.
		if region and region.after_start_byte <= line.start_byte and region.after_end_byte > line.start_byte then return region.before_end_byte, region.before_end_byte, region.before_end_byte end
		if region and region.after_end_byte == line.start_byte then region_index = region_index + 1 end
		base_byte_delta = get_base_byte_delta(comparison.regions[region_index - 1])
	end
	local byte_offset = displayed_text:find_caret_position(x, y_in_displayed_text)
	local start_byte, end_byte = byte_offset, byte_offset
	if selection_unit == "word" then start_byte, end_byte = displayed_text:get_word_range(byte_offset) elseif selection_unit ~= "char" then start_byte, end_byte = displayed_text:get_paragraph_content_range(byte_offset) end
	return byte_offset + base_byte_delta, start_byte + base_byte_delta, end_byte + base_byte_delta
end

local function start_base_selection(self, x, y, selection_unit, should_extend)
	--: is(self, TextEditor); is(x, Number); is(y, Number); is(selection_unit, String); is(should_extend, Boolean)
	--: returns()
	local comparison, edited_text, previous_selection = self.comparison, self.edited_text, self:get_base_selection()
	if not comparison then return end
	self:drop_preedit()
	edited_text:select(edited_text.caret, edited_text.caret)
	local _, start_byte, end_byte = get_base_position_at(self, x + self.base_offset_x, y, selection_unit)
	if should_extend and previous_selection then start_byte, end_byte = min(previous_selection.start_byte, start_byte), max(previous_selection.end_byte, end_byte) end
	local base_selection = { start_byte = start_byte, end_byte = end_byte, pressed_start_byte = start_byte, pressed_end_byte = end_byte, selection_unit = selection_unit, text_selections = edited_text.selected, comparison_revision = comparison.revision } --: is(base_selection, BaseSelection)
	self.base_selection = base_selection
end

-- Returns the selection in the base, or nil. It ends when something is selected or changed in the text.
function TextEditor:get_base_selection()
	--: returns(Optional(BaseSelection))
	local base_selection, comparison = self.base_selection, self.comparison
	if base_selection and comparison and base_selection.text_selections == self.edited_text.selected and base_selection.comparison_revision == comparison.revision then return base_selection end
	return nil
end

-- Returns the selected text or nil, and whether it is in the base.
function TextEditor:get_selected_text()
	--: returns(Optional(String), Boolean)
	local base_selection, comparison = self:get_base_selection(), self.comparison
	if base_selection and comparison and base_selection.start_byte < base_selection.end_byte then return piece_trees.get_text_range(comparison.base, base_selection.start_byte, base_selection.end_byte), true end
	return self.edited_text:selected_text(), false
end

-- Updates the rows of the comparison if it has changed. The names of the rows:
--   "fold", the number of lines, and their start: Folded unchanged lines.
--   The range of a region in the base: Its removed lines.
--   "gap" and this range: The room that they need below the added lines if the base is next to the text.
function TextEditor:update_comparison_rows(virtualized_layout)
	--: is(virtualized_layout, virtualized_layouts.VirtualizedLayout)
	--: returns()
	local comparison, caret = self.comparison, self.edited_text.caret
	if not comparison or self.displayed_revision == comparison.revision and not virtualized_layout:is_hidden(caret) then return end
	self.displayed_revision = comparison.revision
	local rows, unchanged_runs, next_run_index, previous_layouts = {}, comparison:list_unchanged_runs(), 1, self.removed_text_layouts
	--: is(rows, List(virtualized_layouts.BlockRow))
	local function add_unchanged_runs(end_byte)
		--: is(end_byte, Number)
		--: returns()
		local unchanged_run = unchanged_runs[next_run_index]
		while unchanged_run and unchanged_run.start_byte < end_byte do
			rows[#rows + 1] = { start_byte = unchanged_run.start_byte, end_byte = unchanged_run.end_byte, height = virtualized_layout.line_height * FOLD_ROW_LINES, name = ("fold %d %d"):format(unchanged_run.hidden_line_count, unchanged_run.start_byte) }
			next_run_index = next_run_index + 1
			unchanged_run = unchanged_runs[next_run_index]
		end
	end
	self.removed_text_layouts, self.height_below_text = {}, 0
	for _, region in ipairs(comparison.regions) do
		if region.before_end_byte > region.before_start_byte then
			add_unchanged_runs(region.after_start_byte)
			local region_name = get_region_name(region)
			local removed_text_layout = previous_layouts[region_name] or virtualized_layouts.create_virtualized_layout(piece_trees.from_text(comparison:get_base_text(region)), virtualized_layout.style, nil)
			removed_text_layout:set_width(self.width)
			self.removed_text_layouts[region_name] = removed_text_layout
			if self.is_base_beside_text then
				local gap_height = get_gap_height(self, virtualized_layout, region)
				if self:is_end_without_line_break(region.after_end_byte) then self.height_below_text = gap_height
				elseif gap_height > 0 then rows[#rows + 1] = { start_byte = region.after_end_byte, end_byte = region.after_end_byte, height = gap_height, name = "gap " .. region_name } end
			elseif self:is_end_without_line_break(region.after_start_byte) then self.height_below_text = removed_text_layout:get_height()
			else
				rows[#rows + 1] = { start_byte = region.after_start_byte, end_byte = region.after_start_byte, height = removed_text_layout:get_height(), name = region_name }
			end
		end
	end
	add_unchanged_runs(math.huge)
	virtualized_layout:set_rows(rows)
end

--: RemovedBlock = { region = difference.Region, removed_text_layout = virtualized_layouts.VirtualizedLayout, y = Number, height = Number }

-- Returns the regions that are visible between two y coordinates.
function TextEditor:list_regions_between(top, bottom)
	--: is(top, Number); is(bottom, Number)
	--: returns(List(difference.Region))
	local regions, comparison, virtualized_layout = {}, self.comparison, self.virtualized_layout
	--: is(regions, List(difference.Region))
	if not comparison or not virtualized_layout then return regions end
	local start_byte, end_byte = virtualized_layout:get_line_at_y(top).start_byte, virtualized_layout:get_line_at_y(bottom).end_byte
	-- Lines that were removed directly above the first line belong to a region that ends there.
	local region_index = max(1, comparison:get_first_region_index(start_byte) - 1)
	local region = comparison.regions[region_index]
	while region and region.after_start_byte <= end_byte do
		regions[#regions + 1] = region
		region_index = region_index + 1
		region = comparison.regions[region_index]
	end
	return regions
end

-- Returns the removed lines that are visible between two y coordinates.
function TextEditor:list_removed_blocks_between(top, bottom)
	--: is(top, Number); is(bottom, Number)
	--: returns(List(RemovedBlock))
	local removed_blocks, virtualized_layout = {}, self.virtualized_layout
	--: is(removed_blocks, List(RemovedBlock))
	if not virtualized_layout then return removed_blocks end
	for _, region in ipairs(self:list_regions_between(top, bottom)) do
		local removed_text_layout = self.removed_text_layouts[get_region_name(region)]
		if removed_text_layout then
			local height = removed_text_layout:get_height()
			local y = virtualized_layout:get_paragraph_y(region.after_start_byte)
			if not self.is_base_beside_text or region.after_end_byte == region.after_start_byte and not self:is_end_without_line_break(region.after_end_byte) then y = y - virtualized_layout:get_rows_height_above(region.after_start_byte) end
			if y < bottom and y + height > top and height > 0 then removed_blocks[#removed_blocks + 1] = { region = region, removed_text_layout = removed_text_layout, y = y, height = height } end
		end
	end
	return removed_blocks
end

-- Lays out the removed lines between two y coordinates, and returns whether the height of a row has changed.
function TextEditor:lay_out_removed_text(virtualized_layout, top, bottom)
	--: is(virtualized_layout, virtualized_layouts.VirtualizedLayout); is(top, Number); is(bottom, Number)
	--: returns(Boolean)
	local range_height, has_changed = bottom - top, false
	for _, removed_block in ipairs(self:list_removed_blocks_between(top - range_height, bottom + range_height)) do
		local removed_text_layout, region = removed_block.removed_text_layout, removed_block.region
		removed_text_layout:show_range(max(0, top - removed_block.y), min(removed_block.height, bottom - removed_block.y))
		if self.is_base_beside_text then
			local gap_height = get_gap_height(self, virtualized_layout, region)
			local displayed_gap_height = self:is_end_without_line_break(region.after_end_byte) and self.height_below_text or virtualized_layout:get_rows_height_above(region.after_end_byte)
			has_changed = has_changed or math.abs(gap_height - displayed_gap_height) > 0.01
		else
			has_changed = has_changed or removed_text_layout:get_height() ~= removed_block.height
		end
	end
	return has_changed
end

-- base_start_byte, line_number: The first line in the base.
--: RemovedLines = { discriminator = "removed", base_start_byte = Number, line_number = Number, y = Number, height = Number, removed_text_layout = virtualized_layouts.VirtualizedLayout, removed_word_rectangles = List(layouts.LineRectangle), first_line_index = Number, last_line_index = Number }
--: FoldedLines = { discriminator = "fold", y = Number, height = Number, line_count = Number, start_byte = Number }
--: ComparisonRow = OneOf(RemovedLines, FoldedLines)
--: VerticalRange = { y = Number, height = Number }
-- An unchanged line, for the base next to the text. base_line_number: Its number in the base. base_byte_delta: How much further it is
-- there.
--: SameLine = { base_line_number = Number, base_byte_delta = Number }
-- base_selection_rectangles: Relative to the column of the base. unchanged_lines_by_index: Only if the base is next to the text.
--: DisplayedChanges = { base_selection_rectangles = List(layouts.LineRectangle), comparison_rows = List(ComparisonRow), added_line_ranges = List(VerticalRange), added_word_rectangles = List(layouts.LineRectangle), unchanged_lines_by_index = Optional(Map(Number, SameLine)) }

-- How many bytes of the base are highlighted at once. Visible parts of it can be far apart, because unchanged lines are folded.
local MAX_HIGHLIGHTED_BASE_BYTES = 262144

-- Returns what to draw for the comparison between two y coordinates, or nil. first_line_index, last_line_index: The lines there.
function TextEditor:get_displayed_changes(top, bottom, first_line_index, last_line_index)
	--: is(top, Number); is(bottom, Number); is(first_line_index, Number); is(last_line_index, Number)
	--: returns(Optional(DisplayedChanges))
	local comparison, virtualized_layout, lines = self.comparison, self.virtualized_layout, self.layout.lines
	if not comparison or not virtualized_layout then return nil end
	local displayed_changes = { base_selection_rectangles = {}, comparison_rows = {}, added_line_ranges = {}, added_word_rectangles = {}, unchanged_lines_by_index = nil } --: is(displayed_changes, DisplayedChanges)
	local first_line, last_line = lines[first_line_index], lines[last_line_index]
	if not first_line or not last_line then return displayed_changes end
	local region_index = comparison:get_first_region_index(first_line.start_byte)
	local changed_region = comparison.regions[region_index]
	while changed_region and changed_region.after_start_byte <= last_line.end_byte do
		if changed_region.after_end_byte > changed_region.after_start_byte then
			local _, word_ranges = comparison:get_changed_words(changed_region)
			for _, word_range in ipairs(word_ranges or {}) do
				for _, rectangle in ipairs(virtualized_layout:list_selection_rectangles(changed_region.after_start_byte + word_range.from_byte, changed_region.after_start_byte + word_range.to_byte, first_line_index, last_line_index)) do displayed_changes.added_word_rectangles[#displayed_changes.added_word_rectangles + 1] = rectangle end
			end
		end
		region_index = region_index + 1
		changed_region = comparison.regions[region_index]
	end
	region_index = comparison:get_first_region_index(first_line.start_byte)
	changed_region = comparison.regions[region_index]
	local function get_line_number(content, byte_offset)
		--: is(content, piece_trees.PieceTree); is(byte_offset, Number)
		--: returns(Number)
		return (piece_trees.get_measured_values_before(content, byte_offset, piece_trees.line_and_utf16_measure)[1] or 0) + 1
	end
	-- Returns how much higher the number of an unchanged line is in the base.
	local function get_line_number_delta(region)
		--: is(region, Optional(difference.Region))
		--: returns(Number)
		return region and get_line_number(comparison.base, region.before_end_byte) - get_line_number(comparison.compared_content, region.after_end_byte) or 0
	end
	local unchanged_lines = {} --: is(unchanged_lines, Map(Number, SameLine))
	local base_start_byte, base_end_byte = math.huge, 0
	local line_number_delta, base_byte_delta = get_line_number_delta(comparison.regions[region_index - 1]), get_base_byte_delta(comparison.regions[region_index - 1])
	local base_selection, selection_rectangles = self:get_base_selection(), displayed_changes.base_selection_rectangles
	for line_index = first_line_index, last_line_index do
		local line = lines[line_index]
		while line and changed_region and changed_region.after_end_byte <= line.start_byte do
			line_number_delta, base_byte_delta = get_line_number_delta(changed_region), get_base_byte_delta(changed_region)
			region_index = region_index + 1
			changed_region = comparison.regions[region_index]
		end
		if line then
			if changed_region and line.start_byte >= changed_region.after_start_byte and changed_region.after_end_byte > changed_region.after_start_byte then displayed_changes.added_line_ranges[#displayed_changes.added_line_ranges + 1] = { y = line.top, height = line.height }
			elseif self.is_base_beside_text then
				unchanged_lines[line_index] = { base_line_number = virtualized_layout:get_line_number(line.start_byte) + line_number_delta, base_byte_delta = base_byte_delta }
				base_start_byte, base_end_byte = min(base_start_byte, line.start_byte + base_byte_delta), max(base_end_byte, line.end_byte + base_byte_delta)
				local start_byte, end_byte = max(line.start_byte, (base_selection and base_selection.start_byte or 0) - base_byte_delta), min(line.end_byte, (base_selection and base_selection.end_byte or 0) - base_byte_delta)
				if base_selection and start_byte < end_byte then for _, rectangle in ipairs(virtualized_layout:list_selection_rectangles(start_byte, end_byte, line_index, line_index)) do selection_rectangles[#selection_rectangles + 1] = rectangle end end
			end
		end
	end
	if self.is_base_beside_text then displayed_changes.unchanged_lines_by_index = unchanged_lines end
	for _, removed_block in ipairs(self:list_removed_blocks_between(top, bottom)) do
		local removed_text_layout, y, height, block_base_start = removed_block.removed_text_layout, removed_block.y, removed_block.height, removed_block.region.before_start_byte
		removed_text_layout:show_range(max(0, top - y), min(height, bottom - y))
		local removed_lines = removed_text_layout.viewport_layout.lines
		local first_removed_index, last_removed_index = removed_text_layout:get_line_at_y(max(0, top - y)).index, removed_text_layout:get_line_at_y(min(height, bottom - y)).index
		local word_rectangles = {} --: is(word_rectangles, List(layouts.LineRectangle))
		if #removed_lines > 0 then
			for _, word_range in ipairs((comparison:get_changed_words(removed_block.region)) or {}) do for _, rectangle in ipairs(removed_text_layout:list_selection_rectangles(word_range.from_byte, word_range.to_byte, first_removed_index, last_removed_index)) do word_rectangles[#word_rectangles + 1] = rectangle end end
		end
		if base_selection and #removed_lines > 0 then
			local start_byte, end_byte = max(0, base_selection.start_byte - block_base_start), min(removed_text_layout.content.byte_count, base_selection.end_byte - block_base_start)
			if start_byte < end_byte then for _, rectangle in ipairs(removed_text_layout:list_selection_rectangles(start_byte, end_byte, first_removed_index, last_removed_index)) do selection_rectangles[#selection_rectangles + 1] = { x = rectangle.x, y = rectangle.y + y, width = rectangle.width, height = rectangle.height, line_index = rectangle.line_index } end end
		end
		local first_removed_line, last_removed_line = removed_lines[first_removed_index], removed_lines[last_removed_index]
		if first_removed_line and last_removed_line then base_start_byte, base_end_byte = min(base_start_byte, block_base_start + first_removed_line.start_byte), max(base_end_byte, block_base_start + last_removed_line.end_byte) end
		displayed_changes.comparison_rows[#displayed_changes.comparison_rows + 1] = { discriminator = "removed", base_start_byte = block_base_start, line_number = get_line_number(comparison.base, block_base_start), y = y, height = height, removed_text_layout = removed_text_layout, removed_word_rectangles = word_rectangles, first_line_index = first_removed_index, last_line_index = last_removed_index }
	end
	for _, placed_row in ipairs(virtualized_layout:list_rows_between(top, bottom)) do
		local hidden_line_count = placed_row.row.name:match("^fold (%d+)")
		if hidden_line_count then displayed_changes.comparison_rows[#displayed_changes.comparison_rows + 1] = { discriminator = "fold", y = placed_row.y, height = placed_row.row.height, line_count = tonumber(hidden_line_count) or 0, start_byte = placed_row.row.start_byte } end
	end
	table.sort(displayed_changes.comparison_rows, function(a, b) return a.y < b.y end)
	local highlighting = comparison.coloring
	if highlighting and base_start_byte < base_end_byte then highlighting:request_range(base_start_byte, min(base_end_byte, base_start_byte + MAX_HIGHLIGHTED_BASE_BYTES)) end
	return displayed_changes
end

--: ChangeMark = { change_category = String, y = Number, height = Number }
-- Returns marks for the differences of marked_comparison in these lines. change_category: "added", "changed" or "removed", which has the
-- height 0.
function TextEditor:list_change_marks(first_line_index, last_line_index)
	--: is(first_line_index, Number); is(last_line_index, Number)
	--: returns(List(ChangeMark))
	local change_marks, comparison, lines = {}, self.marked_comparison, self.layout.lines --: is(change_marks, List(ChangeMark))
	-- A displayed comparison already shows the differences.
	if not comparison or self.comparison or #comparison.regions == 0 then return change_marks end
	local previous_region, previous_category = nil, "" --: is(previous_region, Optional(difference.Region))
	for line_index = first_line_index, last_line_index do
		local line, next_line = lines[line_index], lines[line_index + 1]
		local start_byte, end_byte = line and line.start_byte or 0, next_line and next_line.start_byte or self.edited_text.content.byte_count + 1
		local region_index = comparison:get_first_region_index(start_byte)
		local region, change_category = comparison.regions[region_index], ""
		if line and region and region.after_start_byte < end_byte then
			local next_region = comparison.regions[region_index + 1]
			if region.after_end_byte == region.after_start_byte then change_category = "removed" elseif region.before_end_byte == region.before_start_byte then change_category = "added" else change_category = "changed" end
			-- Folded lines after this one differ too, or lines are missing next to the added ones.
			if next_region and next_region.after_start_byte < end_byte and next_region.after_end_byte > next_region.after_start_byte then change_category = "changed" end
			local previous_mark = change_marks[#change_marks]
			if change_category == "removed" then change_marks[#change_marks + 1] = { change_category = change_category, y = region.after_start_byte > start_byte and line.top + line.height or line.top, height = 0 }
			elseif previous_mark and previous_region == region and previous_category == change_category then previous_mark.height = line.top + line.height - previous_mark.y
			else change_marks[#change_marks + 1] = { change_category = change_category, y = line.top, height = line.height } end
		end
		previous_region, previous_category = region, change_category
	end
	return change_marks
end

function TextEditor:get_height()
	--: returns(Number)
	local virtualized_layout = self.virtualized_layout
	if virtualized_layout then return virtualized_layout:get_height() + (self.comparison and self.height_below_text or 0) end
	return self.layout.height
end

function TextEditor:get_displayed_text()
	--: returns(String)
	local virtualized_layout = self.virtualized_layout
	if virtualized_layout then return piece_trees.get_text(virtualized_layout.content) end
	return self.layout.text
end

-- Returns whether the caret is near the viewport. Its y coordinate is only estimated otherwise.
function TextEditor:is_caret_laid_out()
	--: returns(Boolean)
	local virtualized_layout = self.virtualized_layout
	return not virtualized_layout or virtualized_layout:is_laid_out(self.edited_text.caret)
end

-- Wraps lines at this width. nil: Doesn't wrap lines.
function TextEditor:set_width(width)
	--: is(width, Optional(Number))
	--: returns()
	-- Removed lines are wrapped at the same width.
	if width ~= self.width then self.displayed_revision = -1 end
	self.width = width
	self.displayed_text:set_width(width)
end

--: VisibleContent = { first_line_index = Number, last_line_index = Number, selection_rectangles = List(layouts.LineRectangle), underline_rectangles = List(layouts.LineRectangle), highlight_rectangles = List(layouts.LineRectangle), bracket_rectangles = List(layouts.LineRectangle), displayed_changes = Optional(DisplayedChanges) }

-- Returns what to draw between two y coordinates. underline_rectangles: Of the preedit. highlight_rectangles: Of the part of it that is
-- being converted.
-- bracket_rectangles: Of the bracket at the caret and its partner.
function TextEditor:get_visible_content(top, bottom)
	--: is(top, Number); is(bottom, Number)
	--: returns(VisibleContent)
	local displayed_text = self.displayed_text
	-- This can lay out more lines.
	local first_line_index = displayed_text:get_line_at_y(top).index
	local lines, last_line_index = self.layout.lines, first_line_index
	local next_line = lines[last_line_index + 1]
	while next_line and next_line.top < bottom do
		last_line_index = last_line_index + 1
		next_line = lines[last_line_index + 1]
	end
	local selection_start = self.edited_text:selection()
	local underline_rectangles, highlight_rectangles = {}, {}
	--: is(underline_rectangles, List(layouts.LineRectangle))
	--: is(highlight_rectangles, List(layouts.LineRectangle))
	local preedit = self.preedit
	if preedit then
		underline_rectangles = displayed_text:list_selection_rectangles(selection_start, selection_start + #preedit.text, first_line_index, last_line_index)
		for _, preedit_segment in ipairs(preedit.segments) do
			if preedit_segment.style == "highlight" then
				for _, rectangle in ipairs(displayed_text:list_selection_rectangles(selection_start + preedit_segment.start_byte, selection_start + preedit_segment.end_byte, first_line_index, last_line_index)) do
					highlight_rectangles[#highlight_rectangles + 1] = rectangle
				end
			end
		end
	end
	local selection_rectangles, first_line, last_line = {}, lines[first_line_index], lines[last_line_index]
	--: is(selection_rectangles, List(layouts.LineRectangle))
	for _, selected_range in ipairs(self.edited_text.selected) do
		local start_byte, end_byte = min(selected_range.anchor, selected_range.caret), max(selected_range.anchor, selected_range.caret)
		if start_byte < end_byte and (#self.edited_text.selected == 1 or first_line and last_line and start_byte < last_line.end_byte and end_byte > first_line.start_byte) then
			for _, rectangle in ipairs(displayed_text:list_selection_rectangles(start_byte, end_byte, first_line_index, last_line_index)) do selection_rectangles[#selection_rectangles + 1] = rectangle end
		end
	end
	return { first_line_index = first_line_index, last_line_index = last_line_index, selection_rectangles = selection_rectangles, underline_rectangles = underline_rectangles, highlight_rectangles = highlight_rectangles, bracket_rectangles = self:list_bracket_rectangles(first_line_index, last_line_index), displayed_changes = self:get_displayed_changes(top, bottom, first_line_index, last_line_index) }
end

-- Returns the rectangles of the search matches in these lines.
function TextEditor:list_search_match_rectangles(first_line_index, last_line_index)
	--: is(first_line_index, Number); is(last_line_index, Number)
	--: returns(List(layouts.LineRectangle))
	local rectangles, search_match_provider, lines = {}, self.search_match_provider, self.layout.lines --: is(rectangles, List(layouts.LineRectangle))
	local first_line, last_line = lines[first_line_index], lines[last_line_index]
	if not search_match_provider or not first_line or not last_line or self.preedit then return rectangles end
	for _, search_match in ipairs(search_match_provider.list_matches_in_range(first_line.start_byte, last_line.end_byte)) do
		if not self.virtualized_layout or self.virtualized_layout:is_laid_out(search_match.start_byte) then
			for _, rectangle in ipairs(self.displayed_text:list_selection_rectangles(search_match.start_byte, search_match.end_byte, first_line_index, last_line_index)) do rectangles[#rectangles + 1] = rectangle end
		end
	end
	return rectangles
end

-- Returns the rectangles of the tokens in these lines, and those of their names.
function TextEditor:list_token_rectangles(first_line_index, last_line_index)
	--: is(first_line_index, Number); is(last_line_index, Number)
	--: returns(List(layouts.LineRectangle), List(layouts.LineRectangle))
	local token_rectangles, name_rectangles, token_provider, lines = {}, {}, self.token_provider, self.layout.lines --: is(token_rectangles, List(layouts.LineRectangle)); is(name_rectangles, List(layouts.LineRectangle))
	local first_line, last_line = lines[first_line_index], lines[last_line_index]
	if not token_provider or not first_line or not last_line or self.preedit then return token_rectangles, name_rectangles end
	for _, token in ipairs(token_provider.list_tokens_in_range(first_line.start_byte, last_line.end_byte)) do
		for _, rectangle in ipairs(self.displayed_text:list_selection_rectangles(token.start_byte, token.end_byte, first_line_index, last_line_index)) do token_rectangles[#token_rectangles + 1] = rectangle end
		for _, rectangle in ipairs(self.displayed_text:list_selection_rectangles(token.start_byte, token.name_end_byte, first_line_index, last_line_index)) do name_rectangles[#name_rectangles + 1] = rectangle end
	end
	return token_rectangles, name_rectangles
end

-- Other occurrences of selected text are marked if it is on one line and has at most this many bytes. If it is a whole word, only whole
-- words are.
local MAX_REPEATED_TEXT_BYTES = 200
local function is_word_byte(byte)
	--: is(byte, Optional(Number))
	--: returns(Boolean)
	return byte ~= nil and (byte >= 128 or byte == 95 or byte >= 48 and byte <= 57 or byte >= 65 and byte <= 90 or byte >= 97 and byte <= 122)
end

function TextEditor:list_repeated_text_rectangles(first_line_index, last_line_index)
	--: is(first_line_index, Number); is(last_line_index, Number)
	--: returns(List(layouts.LineRectangle))
	local rectangles, edited_text, lines = {}, self.edited_text, self.layout.lines --: is(rectangles, List(layouts.LineRectangle))
	local first_line, last_line = lines[first_line_index], lines[last_line_index]
	local selection_start, selection_end = edited_text:selection()
	if not first_line or not last_line or self.preedit or #edited_text.selected ~= 1 or selection_end <= selection_start or selection_end - selection_start > MAX_REPEATED_TEXT_BYTES then return rectangles end
	local selected_text = piece_trees.get_text_range(edited_text.content, selection_start, selection_end)
	if not selected_text:find("%S") or selected_text:find("[\r\n]") then return rectangles end
	local searched_start = max(0, first_line.start_byte - 1)
	local searched_text = piece_trees.get_text_range(edited_text.content, searched_start, min(edited_text.content.byte_count, last_line.end_byte + 1))
	local function is_whole_word(first_position, last_position)
		--: is(first_position, Number); is(last_position, Number)
		--: returns(Boolean)
		return (not is_word_byte(searched_text:byte(first_position)) or not is_word_byte(searched_text:byte(first_position - 1))) and (not is_word_byte(searched_text:byte(last_position)) or not is_word_byte(searched_text:byte(last_position + 1)))
	end
	local surrounding_text = piece_trees.get_text_range(edited_text.content, max(0, selection_start - 1), min(edited_text.content.byte_count, selection_end + 1))
	local preceding_byte_count = selection_start > 0 and 1 or 0
	local is_selection_whole_word = not selected_text:find("[^%w_\128-\255]") and not is_word_byte(selection_start > 0 and surrounding_text:byte(1) or nil) and not is_word_byte(surrounding_text:byte(preceding_byte_count + #selected_text + 1))
	local position = 1
	while true do
		local match_start, match_end = searched_text:find(selected_text, position, true)
		if not match_start or not match_end then return rectangles end
		local match_offset = searched_start + match_start - 1
		if match_offset ~= selection_start and (not is_selection_whole_word or is_whole_word(match_start, match_end)) and (not self.virtualized_layout or self.virtualized_layout:is_laid_out(match_offset)) then
			for _, rectangle in ipairs(self.displayed_text:list_selection_rectangles(match_offset, match_offset + #selected_text, first_line_index, last_line_index)) do rectangles[#rectangles + 1] = rectangle end
		end
		position = match_end + 1
	end
end

-- Longer indentation is ignored.
local MAX_INDENTATION_BYTES = 200
-- Returns vertical lines for the levels of indentation. An empty line has those of its neighbor with fewer levels.
function TextEditor:list_indentation_guides(first_line_index, last_line_index)
	--: is(first_line_index, Number); is(last_line_index, Number)
	--: returns(List(layouts.LineRectangle))
	-- The indentation unit is computed from the start of the text, so it is only updated after an edit.
	if self.indentation_unit_content ~= self.edited_text.content then self.indentation_unit, self.indentation_unit_content = line_edits.detect_indentation_unit(self.edited_text.content) or "    ", self.edited_text.content end
	local indentation_unit = self.indentation_unit
	local lines, rectangles, guide_positions_by_line, is_blank_by_line = self.layout.lines, {}, {}, {} --: is(rectangles, List(layouts.LineRectangle)); is(guide_positions_by_line, List(List(Number))); is(is_blank_by_line, List(Boolean))
	local space_count, previous_paragraph, no_positions = indentation_unit == "\t" and 0 or #indentation_unit, nil, {} --: is(previous_paragraph, Optional(layouts.Paragraph)); is(no_positions, List(Number)); is(space_count, Number)
	for line_index = first_line_index, last_line_index do
		local line, index = lines[line_index], line_index - first_line_index + 1
		guide_positions_by_line[index], is_blank_by_line[index] = no_positions, false
		if not line then continue end
		if line.paragraph == previous_paragraph or line.start_in_paragraph > 0 or line.paragraph.is_continued then
			-- A wrapped line has the same lines as its paragraph.
			guide_positions_by_line[index], is_blank_by_line[index] = guide_positions_by_line[index - 1] or no_positions, is_blank_by_line[index - 1] or false
			previous_paragraph = line.paragraph
			continue
		end
		previous_paragraph = line.paragraph
		local text = piece_trees.get_text_range(self.edited_text.content, line.start_byte, min(line.content_end_byte, line.start_byte + MAX_INDENTATION_BYTES))
		local indentation, guide_positions, column_count = text:match("^[ \t]*") or "", {}, 0 --: is(guide_positions, List(Number)); is(column_count, Number)
		if indentation == text then
			is_blank_by_line[index] = true
			continue
		end
		for position = 1, #indentation do
			local is_tab = indentation:byte(position) == 9
			if is_tab or space_count > 0 and column_count % space_count == 0 then
				local x = self.displayed_text:get_caret_rectangle(line.start_byte + position - 1, "down")
				guide_positions[#guide_positions + 1] = x
			end
			column_count = is_tab and 0 or column_count + 1
		end
		guide_positions_by_line[index] = guide_positions
	end
	local line_count = last_line_index - first_line_index + 1
	for index = 1, line_count do
		if not is_blank_by_line[index] then continue end
		local previous_index, next_index = index - 1, index + 1
		while next_index <= line_count and is_blank_by_line[next_index] do next_index = next_index + 1 end
		local previous_positions, next_positions = guide_positions_by_line[previous_index] or no_positions, guide_positions_by_line[next_index] or no_positions
		guide_positions_by_line[index], is_blank_by_line[index] = #previous_positions < #next_positions and previous_positions or next_positions, false
	end
	for index = 1, line_count do
		local line = lines[first_line_index + index - 1]
		if line then for _, x in ipairs(guide_positions_by_line[index] or no_positions) do rectangles[#rectangles + 1] = { x = x, y = line.top, width = 1, height = line.height, line_index = first_line_index + index - 1 } end end
	end
	return rectangles
end

-- A space or a tab.
--: WhitespaceMark = { x = Number, y = Number, width = Number, height = Number, is_tab = Boolean }
function TextEditor:list_whitespace_marks(first_line_index, last_line_index)
	--: is(first_line_index, Number); is(last_line_index, Number)
	--: returns(List(WhitespaceMark))
	local whitespace_marks, lines = {}, self.layout.lines --: is(whitespace_marks, List(WhitespaceMark))
	if self.preedit then return whitespace_marks end
	for line_index = first_line_index, last_line_index do
		local line = lines[line_index]
		if not line then continue end
		local text = piece_trees.get_text_range(self.edited_text.content, line.start_byte, line.end_byte)
		local position = 1
		while true do
			local found_position = text:find("[ \t]", position)
			if not found_position then break end
			for _, rectangle in ipairs(self.displayed_text:list_selection_rectangles(line.start_byte + found_position - 1, line.start_byte + found_position, line_index, line_index)) do whitespace_marks[#whitespace_marks + 1] = { x = rectangle.x, y = rectangle.y, width = rectangle.width, height = rectangle.height, is_tab = text:byte(found_position) == 9 } end
			position = found_position + 1
		end
	end
	return whitespace_marks
end

--: TextRectangle = { x = Number, y = Number, width = Number, height = Number }
--: ProblemMark = { problem_severity = String, text_rectangles = List(TextRectangle) }
-- Returns what to mark for the problems in these lines.
function TextEditor:list_problem_marks(first_line_index, last_line_index)
	--: is(first_line_index, Number); is(last_line_index, Number)
	--: returns(List(ProblemMark))
	local problem_marks, problem_provider, lines = {}, self.problem_provider, self.layout.lines --: is(problem_marks, List(ProblemMark))
	local first_line, last_line = lines[first_line_index], lines[last_line_index]
	if not problem_provider or not first_line or not last_line or self.preedit then return problem_marks end
	for _, located_problem in ipairs(problem_provider:list_problems_in_range(first_line.start_byte, last_line.end_byte)) do
		-- The mark for folded lines is on the line that stays visible.
		if located_problem.marked_end_byte >= first_line.start_byte and (not self.virtualized_layout or self.virtualized_layout:is_laid_out(located_problem.start_byte)) then
			local text_rectangles = {} --: is(text_rectangles, List(TextRectangle))
			for i, rectangle in ipairs(self.displayed_text:list_selection_rectangles(located_problem.start_byte, max(located_problem.marked_end_byte, located_problem.start_byte), first_line_index, last_line_index)) do text_rectangles[i] = { x = rectangle.x, y = rectangle.y, width = rectangle.width, height = rectangle.height } end
			if located_problem.marked_end_byte <= located_problem.start_byte then
				local x, y, _, height = self.displayed_text:get_caret_rectangle(located_problem.start_byte, "down")
				text_rectangles[1] = { x = x, y = y, width = 0, height = height }
			end
			problem_marks[#problem_marks + 1] = { problem_severity = located_problem.problem.diagnostic_severity, text_rectangles = text_rectangles }
		end
	end
	return problem_marks
end

--: FoldedProblem = { fold_mark = FoldMark, problem_severity = String }
-- Returns the fold marks whose hidden lines contain problems, with the highest severity of these.
function TextEditor:list_folded_problems(first_line_index, last_line_index)
	--: is(first_line_index, Number); is(last_line_index, Number)
	--: returns(List(FoldedProblem))
	local folded_problems, problem_provider, folding = {}, self.problem_provider, self.folding --: is(folded_problems, List(FoldedProblem))
	if not problem_provider or not folding or #folding.folds == 0 or self.comparison then return folded_problems end
	local folds = folding:list_outermost_folds()
	for _, fold_mark in ipairs(self:list_fold_marks(first_line_index, last_line_index)) do
		if not fold_mark.is_folded then continue end
		for _, fold in ipairs(folds) do
			if fold.start_byte <= fold_mark.line_start_byte then continue end
			local worst_severity = nil --: is(worst_severity, Optional(String))
			for _, located_problem in ipairs(problem_provider:list_problems_in_range(fold.start_byte, fold.end_byte - 1)) do
				local severity = located_problem.problem.diagnostic_severity
				if severity == "mistake" or not worst_severity or worst_severity == "hint" then worst_severity = severity end
			end
			if worst_severity then folded_problems[#folded_problems + 1] = { fold_mark = fold_mark, problem_severity = worst_severity } end
			break
		end
	end
	return folded_problems
end

-- The partner of a bracket is searched within this distance each time the caret moves.
local MAX_BRACKET_DISTANCE_BYTES = 65536

-- Returns the rectangles of the bracket at the caret and its partner, as far as they are in these lines.
function TextEditor:list_bracket_rectangles(first_line_index, last_line_index)
	--: is(first_line_index, Number)
	--: is(last_line_index, Number)
	--: returns(List(layouts.LineRectangle))
	local rectangles, edited_text, lines = {}, self.edited_text, self.layout.lines
	--: is(rectangles, List(layouts.LineRectangle))
	local first_line, last_line = lines[first_line_index], lines[last_line_index]
	if not self.highlights_brackets or self.preedit or edited_text.anchor ~= edited_text.caret or not first_line or not last_line then return rectangles end
	local bracket_offset = brackets.find_adjacent_bracket(edited_text.content, edited_text.caret)
	local partner_offset = bracket_offset and brackets.find_partner(edited_text.content, bracket_offset, self.highlighting, MAX_BRACKET_DISTANCE_BYTES)
	if not bracket_offset or not partner_offset then return rectangles end
	for _, offset in ipairs({ bracket_offset, partner_offset }) do
		if offset >= first_line.start_byte and offset < last_line.end_byte then
			for _, rectangle in ipairs(self.displayed_text:list_selection_rectangles(offset, offset + 1, first_line_index, last_line_index)) do rectangles[#rectangles + 1] = rectangle end
		end
	end
	return rectangles
end

local function get_displayed_caret(self)
	--: is(self, TextEditor)
	--: returns(Number, Number, Number)
	local preedit = self.preedit
	local byte_offset = preedit and self.edited_text.caret + (preedit.cursor_byte or #preedit.text) or self.edited_text.caret
	local x, y, _, height = self.displayed_text:get_caret_rectangle(byte_offset, preedit and "down" or self.edited_text.affinity)
	return x, y, height
end

-- Returns x, y and height, or nil while the input method hides the caret.
function TextEditor:get_caret_rectangle()
	--: returns(Number, Number, Number)
	--: returns(Nil, Nil, Nil)
	if self.preedit and not self.preedit.cursor_byte then return nil end
	return get_displayed_caret(self)
end

--: CaretRectangle = { x = Number, y = Number, height = Number }
-- Returns the carets of all selections near the viewport, the main one last. Returns none while the input method hides the caret.
function TextEditor:list_caret_rectangles()
	--: returns(List(CaretRectangle))
	local caret_rectangles, virtualized_layout = {}, self.virtualized_layout
	--: is(caret_rectangles, List(CaretRectangle))
	if not self.preedit then
		for selection_index, selection in ipairs(self.edited_text.selected) do
			if selection_index < #self.edited_text.selected and (not virtualized_layout or virtualized_layout:is_laid_out(selection.caret)) then
				local x, y, _, height = self.displayed_text:get_caret_rectangle(selection.caret, selection.affinity or "down")
				caret_rectangles[#caret_rectangles + 1] = { x = x, y = y, height = height }
			end
		end
	end
	local x, y, height = self:get_caret_rectangle()
	if x and y and height and self:is_caret_laid_out() then caret_rectangles[#caret_rectangles + 1] = { x = x, y = y, height = height } end
	return caret_rectangles
end

-- What input methods are told. caret_rectangle: In device pixels.
--: DeviceRectangle = { x = Number, y = Number, width = Number, height = Number }
--: InputMethodContext = { text = String, cursor_byte = Number, anchor_byte = Number, caret_rectangle = DeviceRectangle, multiline = Optional(Boolean), purpose = Optional(OneOf("normal", "password")) }
-- origin_x, origin_y: Where the layout begins, in device pixels.
function TextEditor:get_text_input_state(origin_x, origin_y, scale)
	--: is(origin_x, Number); is(origin_y, Number); is(scale, Number)
	--: returns(InputMethodContext)
	local x, y, height = get_displayed_caret(self)
	local caret_rectangle = { x = origin_x + x * scale, y = origin_y + y * scale, width = scale, height = height * scale }
	--: is(caret_rectangle, DeviceRectangle)
	if self.edited_text.password then return { text = "", cursor_byte = 0, anchor_byte = 0, caret_rectangle = caret_rectangle, purpose = "password" } end
	local content = self.edited_text.content
	local start_byte = get_code_point_boundary_before(content, self.edited_text.caret - MAX_SURROUNDING_BYTES / 2)
	local end_byte = get_code_point_boundary_before(content, start_byte + MAX_SURROUNDING_BYTES)
	return { text = self.edited_text:get_text_range(start_byte, end_byte), cursor_byte = self.edited_text.caret - start_byte, anchor_byte = min(max(self.edited_text.anchor, start_byte), end_byte) - start_byte, caret_rectangle = caret_rectangle,
		multiline = self.edited_text.multiline }
end

-- Moving and selecting ----------------------------------------------------------

-- Moves the caret of each selection to get_new_position(selection). should_extend: The anchors stay where they are.
local function move_carets(self, should_extend, get_new_position)
	--: is(self, TextEditor)
	--: is(should_extend, Optional(Boolean))
	--: is(get_new_position, Function({ edits.Selection }, { Number, String }))
	--: returns()
	self:drop_preedit()
	local new_selections = {}
	--: is(new_selections, List(edits.Selection))
	for i, selection in ipairs(self.edited_text.selected) do
		local byte_offset, affinity = get_new_position(selection)
		new_selections[i] = { anchor = should_extend and selection.anchor or byte_offset, caret = byte_offset, affinity = affinity }
	end
	self.edited_text:select_ranges(new_selections)
end

-- Selects a range in addition to the selections from before the pointer was pressed.
local function select_beside_others(self, other_selections, anchor, caret, affinity)
	--: is(self, TextEditor)
	--: is(other_selections, List(edits.Selection))
	--: is(anchor, Number)
	--: is(caret, Number)
	--: is(affinity, Optional(String))
	--: returns()
	local new_selections = {}
	--: is(new_selections, List(edits.Selection))
	for i, selection in ipairs(other_selections) do new_selections[i] = selection end
	new_selections[#new_selections + 1] = { anchor = anchor, caret = caret, affinity = affinity }
	self.edited_text:select_ranges(new_selections)
end

-- Returns the nearest position and its affinity.
function TextEditor:get_position_at(x, y)
	--: is(x, Number); is(y, Number)
	--: returns(Number, String)
	local byte_offset, affinity = self.displayed_text:find_caret_position(x, y)
	local preedit = self.preedit
	if preedit and byte_offset > self.edited_text.caret then byte_offset = max(self.edited_text.caret, byte_offset - #preedit.text) end
	return byte_offset, affinity
end

-- Returns the start of the character at this point, or nil if there is none.
function TextEditor:get_character_offset_at(x, y)
	--: is(x, Number); is(y, Number)
	--: returns(Optional(Number))
	if y < 0 or y > self:get_height() then return nil end
	local font_size = 0
	local line = self.displayed_text:get_line_at_y(y)
	if self.virtualized_layout then font_size = self.virtualized_layout.style.size end
	if x < line.x - font_size / 2 or x > line.x + line.width + font_size / 2 then return nil end
	return (self:get_position_at(x, y))
end

-- Returns x, y and height of a caret at this position, or nil if it is folded.
function TextEditor:get_laid_out_caret(byte_offset)
	--: is(byte_offset, Number)
	--: returns(Optional(Number), Optional(Number), Optional(Number))
	local virtualized_layout = self.virtualized_layout
	if virtualized_layout and not virtualized_layout:is_laid_out(byte_offset) then return nil, nil, nil end
	local x, y, _, height = self.displayed_text:get_caret_rectangle(byte_offset, "down")
	return x, y, height
end

local function get_unit_range(self, byte_offset, selection_unit)
	--: is(self, TextEditor)
	if selection_unit == "word" then return self.displayed_text:get_word_range(byte_offset) end
	return self.displayed_text:get_paragraph_content_range(byte_offset)
end

-- Handles a press of the pointer: folds or unfolds lines, displays unchanged lines, or selects. selection_unit: "char", "word" or
-- "paragraph". should_extend: The anchor stays where it is. should_keep_others: Keeps the other selections, and removes one that is at this
-- point.
function TextEditor:start_pointer_selection(x, y, selection_unit, should_extend, should_keep_others)
	--: is(x, Number); is(y, Number)
	--: is(selection_unit, String)
	--: is(should_extend, Optional(Boolean))
	--: is(should_keep_others, Optional(Boolean))
	--: returns()
	local comparison, unchanged_run_start = self.comparison, get_unchanged_run_at(self, y)
	if comparison and unchanged_run_start then
		self.pointer_selection = nil
		return comparison:show_unchanged_run(unchanged_run_start)
	end
	if self:is_in_base_column(x) then
		self.pointer_selection = nil
		return start_base_selection(self, x, y, selection_unit, should_extend == true)
	end
	self.base_selection = nil
	local folding, fold_offset = self.folding, selection_unit == "char" and not should_extend and not should_keep_others and get_fold_control_at(self, x, y)
	if folding and fold_offset and folding:toggle(fold_offset) then
		self.pointer_selection = nil
		return
	end
	local byte_offset, affinity = self:get_position_at(x, y)
	self:drop_preedit()
	local other_selections, start_byte, end_byte = {}, byte_offset, byte_offset
	--: is(other_selections, List(edits.Selection))
	-- The first press of a double click has already added a selection.
	if should_keep_others then for i, selection in ipairs(self.edited_text.selected) do if selection_unit == "char" or i < #self.edited_text.selected then other_selections[#other_selections + 1] = selection end end end
	if selection_unit == "char" then
		local remaining_selections = {}
		--: is(remaining_selections, List(edits.Selection))
		for _, selection in ipairs(other_selections) do
			if byte_offset < min(selection.anchor, selection.caret) or byte_offset > max(selection.anchor, selection.caret) then remaining_selections[#remaining_selections + 1] = selection end
		end
		if #remaining_selections > 0 and #remaining_selections < #other_selections then
			self.edited_text:select_ranges(remaining_selections)
			self.pointer_selection = nil
			return
		end
		select_beside_others(self, other_selections, should_extend and self.edited_text.anchor or byte_offset, byte_offset, affinity)
	else
		start_byte, end_byte = get_unit_range(self, byte_offset, selection_unit)
		if should_extend then start_byte, end_byte = min(start_byte, self.edited_text.anchor), max(end_byte, self.edited_text.anchor) end
		select_beside_others(self, other_selections, start_byte, end_byte)
	end
	self.pointer_selection = { selection_unit = selection_unit, pressed_start_byte = start_byte, pressed_end_byte = end_byte, other_selections = other_selections }
end

-- Handles a movement of the pointer after start_pointer_selection.
function TextEditor:extend_pointer_selection(x, y)
	--: is(x, Number); is(y, Number)
	--: returns()
	local pointer_selection, base_selection = self.pointer_selection, self:get_base_selection()
	if base_selection then
		local _, start_byte, end_byte = get_base_position_at(self, x + self.base_offset_x, y, base_selection.selection_unit)
		base_selection.start_byte, base_selection.end_byte = min(base_selection.pressed_start_byte, start_byte), max(base_selection.pressed_end_byte, end_byte)
		return
	end
	if not pointer_selection then return end
	local byte_offset, affinity = self:get_position_at(x, y)
	if pointer_selection.selection_unit == "char" then return select_beside_others(self, pointer_selection.other_selections, self.edited_text.anchor, byte_offset, affinity) end
	local start_byte, end_byte = get_unit_range(self, byte_offset, pointer_selection.selection_unit)
	if start_byte < pointer_selection.pressed_start_byte then
		select_beside_others(self, pointer_selection.other_selections, pointer_selection.pressed_end_byte, start_byte)
	else
		select_beside_others(self, pointer_selection.other_selections, pointer_selection.pressed_start_byte, max(end_byte, pointer_selection.pressed_end_byte))
	end
end

local function is_in_right_to_left_line(self, selection)
	--: is(self, TextEditor)
	--: is(selection, edits.Selection)
	return self.displayed_text:get_line_direction(self.displayed_text:get_line_at(selection.caret, selection.affinity or "down")) == "rtl"
end

-- Moves to the next grapheme on the screen. Without should_extend, moves to the end of the selection if there is one.
local function move_by_grapheme(self, direction, should_extend)
	--: is(self, TextEditor)
	--: is(direction, Number)
	--: is(should_extend, Optional(Boolean))
	move_carets(self, should_extend, function(selection)
		if selection.anchor ~= selection.caret and not should_extend then
			return ((direction > 0) ~= is_in_right_to_left_line(self, selection) and max or min)(selection.anchor, selection.caret), "down"
		end
		return self.displayed_text:find_visually_adjacent_position(selection.caret, selection.affinity or "down", direction)
	end)
end

function TextEditor:move_left(should_extend)
	--: is(should_extend, Optional(Boolean))
	--: returns()
	move_by_grapheme(self, -1, should_extend)
end

function TextEditor:move_right(should_extend)
	--: is(should_extend, Optional(Boolean))
	--: returns()
	move_by_grapheme(self, 1, should_extend)
end

-- Moves to the start of the previous word or the end of the next one in logical order. In a right-to-left line, the next one is to the
-- left.
local function move_by_word(self, direction, should_extend)
	--: is(self, TextEditor)
	--: is(should_extend, Optional(Boolean))
	move_carets(self, should_extend, function(selection) return self.displayed_text:find_word_boundary(selection.caret, is_in_right_to_left_line(self, selection) and -direction or direction, "end"), "down" end)
end

function TextEditor:move_word_left(should_extend)
	--: is(should_extend, Optional(Boolean))
	--: returns()
	move_by_word(self, -1, should_extend)
end

function TextEditor:move_word_right(should_extend)
	--: is(should_extend, Optional(Boolean))
	--: returns()
	move_by_word(self, 1, should_extend)
end

-- line_offset: 1 for the next line, negative for lines above. The caret keeps its x coordinate over consecutive moves. Beyond the first or
-- last line, it goes to the start or end of the text.
function TextEditor:move_lines(line_offset, should_extend)
	--: is(line_offset, Number)
	--: is(should_extend, Optional(Boolean))
	--: returns()
	self:drop_preedit()
	local new_selections = {}
	--: is(new_selections, List(edits.Selection))
	for i, selection in ipairs(self.edited_text.selected) do
		local byte_offset, affinity, preferred_x = self:find_position_in_other_line(selection, line_offset)
		if not byte_offset then byte_offset = line_offset < 0 and 0 or self.edited_text:length() end
		new_selections[i] = { anchor = should_extend and selection.anchor or byte_offset, caret = byte_offset, affinity = affinity, preferred_x = preferred_x }
	end
	self.edited_text:select_ranges(new_selections)
end

-- Returns the position at the same x coordinate in another line, its affinity, and the x coordinate to keep. The position is nil if there
-- is no such line.
-- line_offset: 1 for the next line, negative for lines above.
function TextEditor:find_position_in_other_line(selection, line_offset)
	--: is(selection, edits.Selection)
	--: is(line_offset, Number)
	--: returns(Optional(Number), String, Number)
	local displayed_text, affinity = self.displayed_text, selection.affinity or "down"
	local preferred_x = selection.preferred_x or (displayed_text:get_caret_rectangle(selection.caret, affinity))
	local line = displayed_text:get_line_relative_to(selection.caret, affinity, line_offset)
	if not line then return nil, "down", preferred_x end
	local byte_offset, new_affinity = displayed_text:find_caret_position_in_line(line, preferred_x)
	return byte_offset, new_affinity, preferred_x
end

function TextEditor:move_line_start(should_extend)
	--: is(should_extend, Optional(Boolean))
	--: returns()
	move_carets(self, should_extend, function(selection)
		local byte_offset, affinity = self.displayed_text:get_line_bounds(selection.caret, selection.affinity or "down")
		return byte_offset, affinity
	end)
end

function TextEditor:move_line_end(should_extend)
	--: is(should_extend, Optional(Boolean))
	--: returns()
	move_carets(self, should_extend, function(selection)
		local _, _, byte_offset, affinity = self.displayed_text:get_line_bounds(selection.caret, selection.affinity or "down")
		return byte_offset, affinity
	end)
end

function TextEditor:move_text_start(should_extend)
	--: is(should_extend, Optional(Boolean))
	--: returns()
	move_carets(self, should_extend, function() return 0, "down" end)
end

function TextEditor:move_text_end(should_extend)
	--: is(should_extend, Optional(Boolean))
	--: returns()
	move_carets(self, should_extend, function() return self.edited_text:length(), "down" end)
end

-- Adds a caret on the line above the first one (direction -1) or below the last one (1), at the same x coordinate.
function TextEditor:add_caret(direction)
	--: is(direction, Number)
	--: returns()
	if not self.edited_text.multiline then return end
	self:drop_preedit()
	local ordered_selections = self.edited_text:list_selections_in_order()
	local outermost_selection = direction < 0 and ordered_selections[1] or ordered_selections[#ordered_selections]
	if not outermost_selection then return end
	local byte_offset, affinity, preferred_x = self:find_position_in_other_line(outermost_selection, direction)
	if not byte_offset then return end
	local new_selections = {}
	--: is(new_selections, List(edits.Selection))
	for i, selection in ipairs(self.edited_text.selected) do new_selections[i] = selection end
	new_selections[#new_selections + 1] = { anchor = byte_offset, caret = byte_offset, affinity = affinity, preferred_x = preferred_x }
	self.edited_text:select_ranges(new_selections)
end

-- Returns the offset of the next occurrence of the text, or nil. must_be_whole_word: Skips occurrences within longer words.
local function find_next_occurrence(content, text, start_byte, must_be_whole_word)
	--: is(content, piece_trees.PieceTree); is(text, String); is(start_byte, Number); is(must_be_whole_word, Boolean)
	--: returns(Optional(Number))
	local match_offset = piece_trees.search(content, text, start_byte)
	while match_offset and must_be_whole_word and (piece_trees.get_text_range(content, match_offset - 1, match_offset) .. " " .. piece_trees.get_text_range(content, match_offset + #text, match_offset + #text + 1)):find("[%w_\128-\255]") do
		match_offset = piece_trees.search(content, text, match_offset + #text)
	end
	return match_offset
end

-- Selects the word at each caret. If something is selected already, adds the next occurrence of the main selection; only of whole words if
-- this method has selected the word. Returns whether the selection has changed.
function TextEditor:add_next_occurrence()
	--: returns(Boolean)
	self:drop_preedit()
	local edited_text = self.edited_text
	if edited_text.password then return false end
	local new_selections, has_selected_word = {}, false
	--: is(new_selections, List(edits.Selection))
	for i, selection in ipairs(edited_text.selected) do
		new_selections[i] = selection
		if selection.anchor == selection.caret then
			local word_start, word_end = self.displayed_text:get_word_range(selection.caret)
			if word_start < word_end then new_selections[i], has_selected_word = { anchor = word_start, caret = word_end }, true end
		end
	end
	if has_selected_word then
		edited_text:select_ranges(new_selections)
		self.selected_whole_words = edited_text.selected
		return true
	end
	local must_be_whole_word = self.selected_whole_words == edited_text.selected
	local main_selection = edited_text.selected[#edited_text.selected]
	if not main_selection or main_selection.anchor == main_selection.caret then return false end
	local text, selection_end = edited_text:get_text_range(min(main_selection.anchor, main_selection.caret), max(main_selection.anchor, main_selection.caret)), max(main_selection.anchor, main_selection.caret)
	local is_offset_selected = {}
	--: is(is_offset_selected, Set(Number))
	for _, selection in ipairs(edited_text.selected) do is_offset_selected[min(selection.anchor, selection.caret)] = true end
	-- Searches from the main selection to the end, and then from the start.
	local match_offset = find_next_occurrence(edited_text.content, text, selection_end, must_be_whole_word)
	while match_offset and is_offset_selected[match_offset] do match_offset = find_next_occurrence(edited_text.content, text, match_offset + #text, must_be_whole_word) end
	if not match_offset then
		match_offset = find_next_occurrence(edited_text.content, text, 0, must_be_whole_word)
		while match_offset and is_offset_selected[match_offset] do match_offset = find_next_occurrence(edited_text.content, text, match_offset + #text, must_be_whole_word) end
	end
	if not match_offset then return false end
	new_selections[#new_selections + 1] = { anchor = match_offset, caret = match_offset + #text }
	edited_text:select_ranges(new_selections)
	if must_be_whole_word then self.selected_whole_words = edited_text.selected end
	return true
end

-- Selects all occurrences of the main selection, or of the word at its caret as a whole word.
function TextEditor:select_all_occurrences()
	--: returns()
	self:drop_preedit()
	local edited_text = self.edited_text
	local start_byte, end_byte = edited_text:selection()
	if edited_text.password then return end
	local must_be_whole_word = start_byte == end_byte or self.selected_whole_words == edited_text.selected
	if start_byte == end_byte then start_byte, end_byte = self.displayed_text:get_word_range(edited_text.caret) end
	if start_byte == end_byte then return end
	local text, new_selections = edited_text:get_text_range(start_byte, end_byte), {}
	--: is(new_selections, List(edits.Selection))
	local match_offset = find_next_occurrence(edited_text.content, text, 0, must_be_whole_word)
	while match_offset do
		if match_offset ~= start_byte then new_selections[#new_selections + 1] = { anchor = match_offset, caret = match_offset + #text } end
		match_offset = find_next_occurrence(edited_text.content, text, match_offset + #text, must_be_whole_word)
	end
	new_selections[#new_selections + 1] = { anchor = start_byte, caret = end_byte }
	edited_text:select_ranges(new_selections)
end

-- Editing ---------------------------------------------------------------------

-- Deletes the selections. If all are empty, deletes one unit ("char" or "word") before (direction -1) or after (1) each caret.
function TextEditor:delete_text(direction, deleted_unit)
	--: is(deleted_unit, String)
	--: is(direction, Number)
	--: returns()
	if not self.edited_text.can_change then return end
	self:drop_preedit()
	local edited_text = self.edited_text
	for _, selection in ipairs(edited_text.selected) do if selection.anchor ~= selection.caret then return edited_text:replace_selections({ "" }, "delete") end end
	local replacements, selections_after, deleted_byte_count, main_caret = {}, {}, 0, edited_text.caret
	--: is(replacements, List(edits.TextReplacement))
	--: is(selections_after, List(edits.Selection))
	local last_end_byte, main_index = 0, 1
	for _, selection in ipairs(edited_text:list_selections_in_order()) do
		local new_offset = deleted_unit == "word" and self.displayed_text:find_word_boundary(selection.caret, direction, "end") or self.displayed_text:find_next_grapheme_offset(selection.caret, direction)
		-- Text that two carets would delete is deleted once.
		local start_byte, end_byte = max(last_end_byte, min(new_offset, selection.caret)), max(new_offset, selection.caret)
		if start_byte < end_byte then replacements[#replacements + 1] = { pos = start_byte, removed = edited_text:get_text_range(start_byte, end_byte), inserted = "" } end
		selections_after[#selections_after + 1] = { anchor = start_byte - deleted_byte_count, caret = start_byte - deleted_byte_count }
		if selection.caret == main_caret then main_index = #selections_after end
		deleted_byte_count, last_end_byte = deleted_byte_count + max(0, end_byte - start_byte), max(last_end_byte, end_byte)
	end
	local main_selection = selections_after[main_index]
	if #replacements == 0 or not main_selection then return end
	table.remove(selections_after, main_index)
	selections_after[#selections_after + 1] = main_selection
	edited_text:replace_ranges(replacements, direction < 0 and "delete_before" or "delete_after", selections_after)
end

-- Input methods -----------------------------------------------------------------

-- Removes the preedit, such as when the focus is lost.
function TextEditor:drop_preedit()
	--: returns()
	local preedit = self.preedit
	if not preedit then return end
	self.preedit = nil
	self.displayed_text:replace_text_range(self.edited_text.caret, self.edited_text.caret + #preedit.text, "")
end

-- Applies an event of an input method.
function TextEditor:handle_input_method_update(update)
	--: is(update, input_methods.InputMethodUpdate)
	--: returns()
	if not self.edited_text.can_change then return end
	self:drop_preedit()
	local deletion, new_preedit = update.surrounding_deletion, update.preedit
	if deletion then
		local selection_start, selection_end = self.edited_text:selection()
		local start_byte = get_code_point_boundary_before(self.edited_text.content, selection_start - deletion.before_length_bytes)
		local end_byte = get_code_point_boundary_after(self.edited_text.content, selection_end + deletion.after_length_bytes)
		if start_byte < selection_start or end_byte > selection_end then
			local byte_count_change = start_byte - selection_start
			self.edited_text:replace(start_byte, end_byte, self.edited_text:get_text_range(selection_start, selection_end), "ime", self.edited_text.anchor + byte_count_change, self.edited_text.caret + byte_count_change)
		end
	end
	if update.committed_text and update.committed_text ~= "" then self.edited_text:compose(update.committed_text) end
	if new_preedit and new_preedit.text ~= "" then
		self.edited_text:compose("")
		-- Returns the preedit up to this offset, as it is displayed.
		local function get_displayed_prefix(byte_offset)
			local prefix = new_preedit.text:sub(1, get_code_point_boundary_before(piece_trees.from_text(new_preedit.text), byte_offset))
			return self.edited_text.multiline and prefix or one_line(prefix)
		end
		local segments = {}
		--: is(segments, List(PreeditSegment))
		for i, preedit_segment in ipairs(new_preedit.segments or {}) do
			segments[i] = { start_byte = #get_displayed_prefix(preedit_segment.start_byte), end_byte = #get_displayed_prefix(preedit_segment.end_byte), style = preedit_segment.style }
		end
		local displayed_preedit, cursor = get_displayed_prefix(#new_preedit.text), new_preedit.cursor_start_byte
		self.preedit = { text = displayed_preedit, cursor_byte = cursor and #get_displayed_prefix(cursor), segments = segments }
		self.displayed_text:replace_text_range(self.edited_text.caret, self.edited_text.caret, displayed_preedit)
	end
end

M.SearchMatchProvider = SearchMatchProvider
M.TokenProvider = TokenProvider

return M
