-- A text field: its text (text.edit) and its state, such as colors, comparisons and folded lines. ui.text_field_renderer displays it, and
-- ui.persistent_state keeps it.
--
-- All positions are byte offsets, also in web pages. Code that changes `edited_text` directly must call record_change() after that.
local change_tracking = require("object_store.change_tracking")
local syntax_highlighter = require("writing.syntax_highlighter")
local live_highlighting = require("writing.live_highlighting")
local text_comparisons = require("text.comparison")
local difference = require("text.difference")
local editor = require("text.editor")
local text_edit = require("text.edit")
local field_help = require("ui.field_help")
local text_folding = require("text.folding")
local text_layout = require("text.layout")
local line_edits = require("text.line_edits")
local virtualized_layout = require("text.virtualized_layout")
local piece_tree = require("text.piece_tree")

local M = {}

-- MIN_LINE_DIFF_BYTES: replacements that are longer are compared line by line. COMPARED_LINES_PER_STEP: how many lines are compared at
-- once. MAX_REPLACEMENT_COUNT: if there are more differences, use a single replacement.
local MIN_LINE_DIFF_BYTES, COMPARED_LINES_PER_STEP, MAX_REPLACEMENT_COUNT = 4096, 100000, 10000
local EXACT_DIFFERENCE_OPTIONS = { ignores_space = false } --: is(EXACT_DIFFERENCE_OPTIONS, difference.DifferenceOptions)

-- A snapshot of a text. It shares memory with the text where possible, so comparing the two is fast. Other modules must not depend on how
-- it's represented.
--: local Version = piece_tree.PieceTree

-- As in text.edit.
--: SavedFieldState = {
--:   content = piece_tree.PieceTree, anchor = Number, caret = Number, affinity = String, undo_stack = List(text_edit.Edit),
--:   redo_stack = List(text_edit.Edit),
--: }
-- on_text_changed(get_text): called after each change of the text. get_text() is slow for long texts.
--: TextFieldOptions = {
--:   text = Optional(String), content = Optional(Version), is_password = Optional(Boolean), is_multiline = Optional(Boolean),
--:   is_editable = Optional(Boolean), now_ms = Function({}, { Number }),
--:   on_text_changed = Optional(Function({ Function({}, { String }) }, {})),
--: }

-- line_comment_marker: what starts a line comment. block_comment_markers: the start and end of block comments, as in writing.languages.
-- block_words: as in text.line_edits.
-- default_indentation: one level of indentation for a text that isn't indented yet. nil: a tab.
--: CodeOptions = {
--:   line_comment_marker = Optional(String), block_comment_markers = Optional(List(String)), default_indentation = Optional(String),
--:   block_words = Optional(line_edits.Blocks),
--: }

-- Why the user stopped editing a field: "enter" (only in a single-line field), "escape", or "left" if the focus moved elsewhere.
--: EditingEndReason = OneOf("enter", "escape", "left")
-- What the search bar (ui.search) does: "find" matches, "replace" them, or go to a "line".
--: SearchMode = OneOf("find", "replace", "line")
-- How ui.text_field_renderer displays a field.
--: StyledEditor = { text_style = text_layout.TextStyle, editor = editor.Editor }
-- text: the text that was in this range when the range was recorded.
--: QuotedTextRange = { from_byte = Number, to_byte = Number, text = String }
-- line_number: counted from 1.
--: LocatedTextRange = { text_range = QuotedTextRange, line_number = Number }

-- Reads the outline of the current text, as writing.outlines does.
--: ReadOutlineFunction = Function({ Function({ List(syntax_highlighter.HighlightedRange) }, {}) }, { Optional(Function({}, {})) })
local Field = {}
Field.__index = Field

-- linked_field: a field with the same text. Changes in one of them also appear in the other, and can be undone in both. The selection,
-- scroll position, folded lines and colors are separate.
-- Fields that other modules can set or read:
-- initial_scroll_position: the first visible line when the field is displayed for the first time.
-- try_begin_editing: set if a double click on a read-only field starts editing. Returns whether it did. The caret is at the position of the
-- double click then.
-- open_search: set if the field can be searched where it's displayed. Opens the search bar in a mode.
function M.new(options, saved_state, linked_field)
	--: is(linked_field, Optional(Field))
	--: is(options, TextFieldOptions)
	--: is(saved_state, Optional(SavedFieldState))
	--: returns(Field)
	local before = nil
	--: is(before, Optional(text_edit.SavedTextState))
	if saved_state then
		before = { content = saved_state.content, anchor = saved_state.anchor, caret = saved_state.caret, affinity = saved_state.affinity, undo_stack = saved_state.undo_stack, redo_stack = saved_state.redo_stack }
	end
	local other_field = linked_field
	local on = other_field and other_field.edited_text:twin() or text_edit.new({ text = options.text, content = options.content, password = options.is_password, multiline = options.is_multiline, can_change = options.is_editable, now_ms = options.now_ms, saved_state = before })
	local together = other_field and other_field.linked_fields or {} --: is(together, List(Field))
	local coloring = nil
	--: is(coloring, Optional(live_highlighting.Coloring))
	local code = nil
	--: is(code, Optional(CodeOptions))
	local comparison = nil
	--: is(comparison, Optional(text_comparisons.Comparison))
	local marks, stop_marking = nil, nil --: is(marks, Optional(text_comparisons.Comparison)); is(stop_marking, Optional(Function({}, {})))
	local folding = nil
	--: is(folding, Optional(text_folding.Folding))
	local opens = nil --: is(opens, Optional(Function({}, { Boolean })))
	local worn, finds, begins = nil, nil, nil --: is(begins, Optional(virtualized_layout.Top)); is(worn, Optional(StyledEditor)); is(finds, Optional(Function({ SearchMode }, {})))
	local unfollow = nil
	--: is(unfollow, Optional(Function({}, {})))
	local help = nil
	--: is(help, Optional(field_help.Help))
	local outline = nil
	--: is(outline, Optional(ReadOutlineFunction))
	local tokens = nil --: is(tokens, Optional(editor.Tokens))
	local new = setmetatable({ edited_text = on, linked_fields = together, read_outline = outline, help = help, token_provider = tokens, comparison = comparison, change_marks = marks, cancel_change_marking = stop_marking, code_options = code, folding = folding, edit_revision = 0, live_highlighting = coloring, stop_following_edits = unfollow, highlight_revision = 0, changes = change_tracking.new(), on_text_changed = options.on_text_changed, last_recorded_content = on.content,
		is_focus_requested = false, is_caret_reveal_requested = false, styled_editor = worn, open_search = finds, try_begin_editing = opens, initial_scroll_position = begins }, Field)
	together = new.linked_fields
	if other_field and #together == 0 then together[1] = other_field end
	if other_field then together[#together + 1] = new end
	return new
end

-- Separates the text from that of linked fields. Must be called when a linked field isn't displayed anymore.
function Field:detach()
	--: returns()
	self.edited_text:detach()
	for i, field in ipairs(self.linked_fields) do if field == self then table.remove(self.linked_fields, i) break end end
	local alone = {} --: is(alone, List(Field))
	self.linked_fields = alone
end

-- Returns nil for a password, which must never be exposed.
function Field:create_saved_state()
	--: returns(Optional(SavedFieldState))
	local saved = self.edited_text:create_saved_state()
	return saved and { content = saved.content, anchor = saved.anchor, caret = saved.caret, affinity = saved.affinity, undo_stack = saved.undo_stack, redo_stack = saved.redo_stack } or nil
end

-- Returns the first visible line, or nil if the field hasn't been displayed yet and none was set.
function Field:find_scroll_position()
	--: returns(Optional(virtualized_layout.Top))
	local parts = self.styled_editor and self.styled_editor.editor.virtualized_layout
	if parts then return parts:top() end
	return self.initial_scroll_position
end

function Field:get_text()
	--: returns(String)
	return self.edited_text:text()
end
function Field:get_byte_count()
	--: returns(Number)
	return self.edited_text.content.bytes
end
function Field:is_multiline()
	--: returns(Boolean)
	return self.edited_text.multiline
end

local function is_continuation_byte_at(text, byte_offset)
	--: is(text, String)
	--: is(byte_offset, Number)
	--: returns(Boolean)
	local byte = text:byte(byte_offset + 1)
	return byte ~= nil and byte >= 128 and byte < 192
end

-- Returns whether these positions exist. If one doesn't, the selection stays the same.
function Field:select(anchor, caret)
	--: is(anchor, Number); is(caret, Number)
	--: returns(Boolean)
	local edited_text = self.edited_text
	for _, at in ipairs({ anchor, caret }) do if at < 0 or at > edited_text:length() or at % 1 ~= 0 or is_continuation_byte_at(edited_text:get_text_range(at, at + 1), 0) then return false end end
	self.edited_text:select(anchor, caret)
	return true
end

-- Scrolls to the caret and some of the text around it, even if the field doesn't have the focus. If the field isn't displayed yet, does
-- this as soon as it is.
function Field:reveal_caret()
	--: returns()
	local styled_editor = self.styled_editor
	if styled_editor then styled_editor.editor.wants_sight = true else self.is_caret_reveal_requested = true end
	self:record_change()
end

function Field:get_selection()
	--: returns(Number, Number)
	return self.edited_text.anchor, self.edited_text.caret
end

-- Compares two long texts line by line. Without this, two changed lines far from each other would count as a change of everything between
-- them, which would then be kept for undo. Returns nil if there are too many differences.
local function compute_line_replacements(start_byte, old_text, new_text)
	--: is(start_byte, Number); is(old_text, String); is(new_text, String)
	--: returns(Optional(List(text_edit.TextReplacement)))
	local work = difference.new(piece_tree.from_text(old_text), piece_tree.from_text(new_text), EXACT_DIFFERENCE_OPTIONS)
	while not work:run_next_step(COMPARED_LINES_PER_STEP) do end
	if #work.regions > MAX_REPLACEMENT_COUNT then return nil end
	local out = {} --: is(out, List(text_edit.TextReplacement))
	for i, region in ipairs(work.regions) do out[i] = { pos = start_byte + region.from_before, removed = old_text:sub(region.from_before + 1, region.before_end_byte), inserted = new_text:sub(region.from_after + 1, region.after_end_byte) } end
	return out
end

-- Returns the selected text for the clipboard, or nil. should_cut: also delete it, if the text can be edited.
function Field:copy_selection(should_cut)
	--: is(should_cut, Boolean)
	--: returns(Optional(String))
	local edited_text = self.edited_text
	local text = edited_text:selected_text()
	if text and should_cut and edited_text.can_change then
		edited_text:replace_selections({ "" }, "delete")
		self:record_change()
	end
	return text
end

-- Sets the text by replacing only what is different, so that the caret keeps its position in the rest. This is one undo step.
function Field:update_text(text)
	--: is(text, String)
	--: returns()
	self:update_content(piece_tree.from_text(text))
end

-- Like update_text(), for example for a long text that was read in parts.
function Field:update_content(version)
	--: is(version, Version)
	--: returns()
	local edited_text = self.edited_text
	local from, to, other_to = piece_tree.get_changed_range(edited_text.content, version)
	if from == to and from == other_to then return end
	local removed, inserted = edited_text:get_text_range(from, to), piece_tree.get_text_range(version, from, other_to)
	local parts = #removed > MIN_LINE_DIFF_BYTES and #inserted > MIN_LINE_DIFF_BYTES and compute_line_replacements(from, removed, inserted) or { { pos = from, removed = removed, inserted = inserted } }
	--: is(parts, List(text_edit.TextReplacement))
	local function moved(at)
		--: is(at, Number)
		--: returns(Number)
		local by = 0
		for _, part in ipairs(parts) do
			if at <= part.pos then break end
			if at < part.pos + #part.removed then return part.pos + by end
			by = by + #part.inserted - #part.removed
		end
		return at + by
	end
	local after = { anchor = moved(edited_text.anchor), caret = moved(edited_text.caret) } --: is(after, text_edit.Selection)
	edited_text:change(parts, "set", { after })
	self:record_change()
end

function Field:can_undo_or_redo(is_forth)
	--: is(is_forth, Boolean)
	--: returns(Boolean)
	self.changes:read("")
	return #(is_forth and self.edited_text.redo_stack or self.edited_text.undo_stack) > 0
end

-- Returns whether there was a step to undo or redo.
function Field:undo_or_redo(is_forth)
	--: is(is_forth, Boolean)
	--: returns(Boolean)
	local before = is_forth and #self.edited_text.redo_stack or #self.edited_text.undo_stack
	if is_forth then self.edited_text:redo() else self.edited_text:undo() end
	self:record_change()
	return (is_forth and #self.edited_text.redo_stack or #self.edited_text.undo_stack) < before
end

-- Applies on_text_changed, and is_editable if it's set. The other options only apply to new fields.
function Field:update_options(options)
	--: is(options, TextFieldOptions)
	--: returns()
	self.on_text_changed = options.on_text_changed
	if options.is_editable ~= nil then self:set_editable(options.is_editable) end
end

function Field:is_editable()
	--: returns(Boolean)
	self.changes:read("")
	return self.edited_text.can_change
end

-- In a read-only field, the user can still select and copy text. Keys that would change the text are passed on to the elements around the
-- field.
function Field:set_editable(is_editable)
	--: is(is_editable, Boolean)
	--: returns()
	local edited_text, help, styled_editor = self.edited_text, self.help, self.styled_editor
	if edited_text.can_change == is_editable then return end
	if not is_editable then
		if help then help:close_popup() end
		if styled_editor then styled_editor.editor:drop_preedit() end
	end
	edited_text:let_change(is_editable)
	if is_editable and help then help:prepare_for_editing() end
	-- A read-only field doesn't show its caret, and scrolling doesn't move it. So it could be outside of the visible part.
	local parts = styled_editor and styled_editor.editor.virtualized_layout
	if is_editable and parts and #parts.viewport_layout.pars > 0 then
		local at = parts:top().line_start_byte
		if edited_text.caret < at or not parts:is_laid_out(edited_text.caret) then edited_text:select(at, at) end
	end
	-- record_change() would scroll to the caret.
	self:record_highlight_change()
end

-- Shows the differences from another version, also while the user edits the text. base: nil ends the comparison. difference_options: exact
-- by default. base_highlighting_session: provides the colors of the other version.
function Field:compare_with(base, difference_options, base_highlighting_session)
	--: is(base, Optional(Version)); is(difference_options, Optional(difference.DifferenceOptions)); is(base_highlighting_session, Optional(syntax_highlighter.HighlightingSession))
	--: returns()
	local previous_comparison = self.comparison
	if previous_comparison then previous_comparison:close() end
	local new = base and text_comparisons.new(self.edited_text, base, difference_options or { ignores_space = false }, function() self:record_change() end) or nil
	self.comparison = new
	if new and base_highlighting_session then
		new.coloring = live_highlighting.new(base_highlighting_session, function()
			self.highlight_revision = self.highlight_revision + 1
			self.changes:record_change("")
		end)
	end
	self:record_change()
end

-- Marks the lines that differ from a version, also while the user edits the text. The comparison runs in steps, and the previous marks stay
-- until it's done. base: nil removes the marks. schedule(callback): calls the callback soon.
function Field:mark_changes_since(base, schedule)
	--: is(base, Optional(Version)); is(schedule, Function({ Function({}, {}) }, {}))
	--: returns()
	local previous_change_marks, stop = self.change_marks, self.cancel_change_marking
	if stop then stop() end
	self.cancel_change_marking = nil
	if base then
		self.cancel_change_marking = text_comparisons.slowly(self.edited_text, base, EXACT_DIFFERENCE_OPTIONS, function() end, schedule, function(own)
			local old = self.change_marks
			if old then old:close() end
			self.change_marks, self.cancel_change_marking = own, nil
			self:record_highlight_change()
			-- The user has edited a large changed part, such as in a file that was rewritten.
			local function look()
				if self.change_marks == own and own.is_rough and not self.cancel_change_marking then self:mark_changes_since(base, schedule) end
			end
			local unfollow = self.edited_text:follow(function() if own.is_rough and not self.cancel_change_marking then schedule(look) end end)
			own.on_closed = unfollow
			if own.is_rough then schedule(look) end
		end)
	elseif previous_change_marks then
		previous_change_marks:close()
		self.change_marks = nil
		self:record_highlight_change()
	end
end

function M.create_content_from_text(text)
	--: is(text, String)
	--: returns(Version)
	return piece_tree.from_text(text)
end
-- Returns the text, or nil if it has more bytes than this.
function M.find_text_up_to(version, max_bytes)
	--: is(version, Version); is(max_bytes, Number)
	--: returns(Optional(String))
	return version.bytes <= max_bytes and piece_tree.get_text(version) or nil
end
M.get_version_text, M.is_same, M.share_content = piece_tree.get_text, piece_tree.is_equal, piece_tree.sharing
function Field:set_outline_reader(read_outline)
	--: is(read_outline, ReadOutlineFunction)
	--: returns()
	self.read_outline = read_outline
end

function Field:get_content()
	--: returns(Version)
	return self.edited_text.content
end
function Field:has_content(version)
	--: is(version, Version)
	--: returns(Boolean)
	return piece_tree.is_equal(self.edited_text.content, version)
end

-- Makes the text share memory with a version, so that only their differences are stored separately. Two versions that were created from
-- strings share nothing.
function Field:share_content_with(version)
	--: is(version, Version)
	--: returns()
	local shared = piece_tree.sharing(self.edited_text.content, version)
	self.edited_text:set_content(shared)
	self.last_recorded_content = shared
	for _, field in ipairs(self.linked_fields) do field.last_recorded_content = shared end
	self:retain_content(version)
end

-- Tells the field that a version is kept in memory anyway, so that undo steps can share its content.
function Field:retain_content(version)
	--: is(version, Version)
	--: returns()
	self.edited_text:know(version)
end

-- Moves the caret to the first difference of the comparison.
function Field:select_first_change()
	--: returns()
	local comparison = self.comparison
	local first = comparison and comparison.regions[1]
	if not first then return end
	self.edited_text:select(first.from_after, first.from_after)
	self:record_change()
end

-- Returns the line and the text of each mark, without whitespace at its end.
function Field:list_mark_locations(marks, max_bytes)
	--: is(marks, List(syntax_highlighter.HighlightedRange)); is(max_bytes, Number)
	--: returns(List(LocatedTextRange))
	local content, located_text_ranges = self.edited_text.content, {} --: is(located_text_ranges, List(LocatedTextRange))
	for i, mark in ipairs(marks) do
		local text = piece_tree.get_text_range(content, mark.from_byte, math.min(mark.to_byte, mark.from_byte + max_bytes)):gsub("%s+$", "")
		local place = { from_byte = mark.from_byte, to_byte = mark.from_byte + #text, text = text } --: is(place, QuotedTextRange)
		located_text_ranges[i] = { text_range = place, line_number = (piece_tree.measure_before(content, mark.from_byte, piece_tree.lines)[1] or 0) + 1 }
	end
	return located_text_ranges
end

-- Selects a range and requests the focus. If its text has changed, selects the nearest place with the original text, or moves the caret
-- there if there is none.
function Field:select_quoted_text(quoted_text_range)
	--: is(quoted_text_range, QuotedTextRange)
	--: returns()
	local edited_text, from, to = self.edited_text, quoted_text_range.from_byte, quoted_text_range.to_byte
	if piece_tree.get_text_range(edited_text.content, from, to) ~= quoted_text_range.text then
		local text = edited_text:text()
		local after, before = text:find(quoted_text_range.text, math.min(from, #text) + 1, true), nil --: is(before, Optional(Number))
		local position = text:find(quoted_text_range.text, 1, true)
		while position and position <= from do
			before = position
			position = text:find(quoted_text_range.text, position + 1, true)
		end
		local nearest = before and (not after or from + 1 - before <= after - from - 1) and before or after
		-- The position can now be in the middle of a character.
		from = nearest and nearest - 1 or math.min(from, #text)
		while from > 0 and is_continuation_byte_at(text, from) do from = from - 1 end
		to = nearest and from + #quoted_text_range.text or from
	end
	edited_text:select(from, to)
	self:request_focus()
end

-- Turns on code editing: Tab indents, new lines keep the indentation, matching brackets are highlighted, lines can be commented out and
-- folded. nil: turns it off.
function Field:set_code_options(code_options)
	--: is(code_options, Optional(CodeOptions))
	--: returns()
	self.code_options = code_options
	local folding = self.folding
	if code_options and not folding then
		self.folding = text_folding.new(self.edited_text, function() self:record_change() end)
	elseif folding and not code_options then
		folding:close()
		self.folding = nil
	end
	self:record_change()
end

-- Replaces a range as one undo step and moves the caret to its end, for completions. Returns false if the range doesn't exist or the field
-- is read-only.
function Field:replace_range(start_byte, end_byte, text)
	--: is(start_byte, Number); is(end_byte, Number); is(text, String)
	--: returns(Boolean)
	local edited_text = self.edited_text
	if not edited_text.can_change or start_byte < 0 or end_byte < start_byte or end_byte > edited_text:length() then return false end
	local after = { anchor = start_byte + #text, caret = start_byte + #text } --: is(after, text_edit.Selection)
	edited_text:change({ { pos = start_byte, removed = edited_text:get_text_range(start_byte, end_byte), inserted = text } }, "completion", { after })
	self:record_change()
	return true
end

-- Displays parts of the text as units, such as the conditions of a search query. The text itself doesn't change. read_tokens(text): returns
-- the sorted units. It's called again for each changed text. nil: no units.
function Field:set_token_reader(read_tokens)
	--: is(read_tokens, Optional(Function({ String }, { List(editor.Token) })))
	--: returns()
	local content, known = nil, {} --: is(content, Optional(Version)); is(known, List(editor.Token))
	local tokens = nil --: is(tokens, Optional(editor.Tokens))
	if read_tokens then
		tokens = { list_tokens_in_range = function(from, to)
			local now = self.edited_text.content
			if now ~= content then content, known = now, read_tokens(self.edited_text:text()) end
			local out = {} --: is(out, List(editor.Token))
			for _, token in ipairs(known) do if token.start_byte <= to and token.end_byte >= from then out[#out + 1] = token end end
			return out
		end }
	end
	self.token_provider = tokens
	self:record_highlight_change()
end

-- Sets the source of problems, completions and explanations for the text (ui.field_help), and closes the previous one.
function Field:set_help(help)
	--: is(help, Optional(field_help.Help))
	--: returns()
	local previous_help = self.help
	if previous_help then previous_help:close() end
	self.help = help
	self:record_change()
end

local function record_field_change(self)
	--: is(self, Field)
	--: returns()
	self.edit_revision = self.edit_revision + 1
	self.changes:record_change("")
	local help = self.help
	if help then help:handle_field_change() end
	local content, changed = self.edited_text.content, self.on_text_changed
	if content ~= self.last_recorded_content then
		local is_other = not piece_tree.is_equal(content, self.last_recorded_content)
		self.last_recorded_content = content
		if is_other and changed then changed(function() return self.edited_text:text() end) end
	end
end

-- Must be called after `edited_text` or the selection was changed directly. Also updates linked fields.
function Field:record_change()
	--: returns()
	record_field_change(self)
	local others = {} --: is(others, List(Field))
	for _, field in ipairs(self.linked_fields) do if field ~= self and field.edited_text.content ~= field.last_recorded_content then others[#others + 1] = field end end
	for _, field in ipairs(others) do record_field_change(field) end
end

-- Sets the source of the syntax highlighting, which must have been created for the current text, and closes the previous one. nil: no
-- highlighting.
function Field:set_highlighting_session(highlighting_session)
	--: is(highlighting_session, Optional(syntax_highlighter.HighlightingSession))
	--: returns()
	local previous_live_highlighting = self.live_highlighting
	if previous_live_highlighting then previous_live_highlighting:close() end
	local unfollow = self.stop_following_edits
	if unfollow then unfollow() end
	self.live_highlighting, self.stop_following_edits = nil, nil
	local function told()
		self.highlight_revision = self.highlight_revision + 1
		self.changes:record_change("")
	end
	if highlighting_session then
		local own = live_highlighting.new(highlighting_session, told)
		self.live_highlighting = own
		self.stop_following_edits = self.edited_text:follow(function(from, to, text) own:replaced(from, to, text) end)
	end
	told()
end

-- Returns a number that changes when only the highlighting has changed.
function Field:get_highlight_revision()
	--: returns(Number)
	self.changes:read("")
	return self.highlight_revision
end

-- Must be called when what is drawn with the text has changed, but not the text itself. Doesn't scroll to the caret.
function Field:record_highlight_change()
	--: returns()
	self.highlight_revision = self.highlight_revision + 1
	self.changes:record_change("")
end

-- Returns a number that changes with each edit.
function Field:get_edit_revision()
	--: returns(Number)
	self.changes:read("")
	return self.edit_revision
end

function Field:request_focus()
	--: returns()
	self.is_focus_requested = true
	self:record_change()
end

M.Field = Field

return M
