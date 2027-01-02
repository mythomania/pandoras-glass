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
local markdown_code = require("text.markdown_code_detection")
local results = require("results")
local typed_text_replacers = require("writing.typed_text_replacer")
local typed_text_suggesters = require("writing.typed_text_suggester")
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
--: is_data_type(TextFieldOptions)

-- line_comment_marker: what starts a line comment. block_comment_markers: the start and end of block comments, as in writing.languages.
-- block_words: as in text.line_edits.
-- default_indentation: one level of indentation for a text that isn't indented yet. nil: a tab.
--: CodeOptions = {
--:   line_comment_marker = Optional(String), block_comment_markers = Optional(List(String)), default_indentation = Optional(String),
--:   block_words = Optional(line_edits.BlockWords),
--: }

-- Why the user stopped editing a field: "enter" (only in a single-line field), "escape", or "left" if the focus moved elsewhere.
--: EditingEndReason = OneOf("enter", "escape", "left")
-- What the search bar (ui.search) does: "find" matches, "replace" them, or go to a "line".
--: SearchMode = OneOf("find", "replace", "line")
-- How ui.text_field_renderer displays a field.
--: StyledEditor = { text_style = text_layout.TextStyle, editor = editor.TextEditor }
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
	local saved_text_state = nil
	--: is(saved_text_state, Optional(text_edit.SavedTextState))
	if saved_state then
		saved_text_state = { content = saved_state.content, anchor = saved_state.anchor, caret = saved_state.caret, affinity = saved_state.affinity, undo_stack = saved_state.undo_stack, redo_stack = saved_state.redo_stack }
	end
	local other_field = linked_field
	local edited_text = other_field and other_field.edited_text:create_linked_text() or text_edit.new({ text = options.text, content = options.content, password = options.is_password, multiline = options.is_multiline, can_change = options.is_editable, now_ms = options.now_ms, saved_state = saved_text_state })
	local linked_fields = other_field and other_field.linked_fields or {} --: is(linked_fields, List(Field))
	local coloring = nil
	--: is(coloring, Optional(live_highlighting.LiveHighlighting))
	local code = nil
	--: is(code, Optional(CodeOptions))
	local comparison = nil
	--: is(comparison, Optional(text_comparisons.Comparison))
	local change_marks, cancel_change_marking = nil, nil --: is(change_marks, Optional(text_comparisons.Comparison)); is(cancel_change_marking, Optional(Function({}, {})))
	local folding = nil
	--: is(folding, Optional(text_folding.Folding))
	local try_begin_editing = nil --: is(try_begin_editing, Optional(Function({}, { Boolean })))
	local styled_editor, open_search, initial_scroll_position = nil, nil, nil --: is(initial_scroll_position, Optional(virtualized_layout.ScrollPosition)); is(styled_editor, Optional(StyledEditor)); is(open_search, Optional(Function({ SearchMode }, {})))
	local unfollow = nil
	--: is(unfollow, Optional(Function({}, {})))
	local help = nil
	--: is(help, Optional(field_help.Help))
	local read_outline = nil
	--: is(read_outline, Optional(ReadOutlineFunction))
	local token_provider = nil --: is(token_provider, Optional(editor.TokenProvider))
	local field = setmetatable({ edited_text = edited_text, linked_fields = linked_fields, read_outline = read_outline, help = help, token_provider = token_provider, comparison = comparison, change_marks = change_marks, cancel_change_marking = cancel_change_marking, code_options = code, folding = folding, edit_revision = 0, live_highlighting = coloring, stop_following_edits = unfollow, highlight_revision = 0, changes = change_tracking.create_change_log(), on_text_changed = options.on_text_changed, last_recorded_content = edited_text.content,
		is_focus_requested = false, is_caret_reveal_requested = false, styled_editor = styled_editor, open_search = open_search, try_begin_editing = try_begin_editing, initial_scroll_position = initial_scroll_position }, Field)
	linked_fields = field.linked_fields
	if other_field and #linked_fields == 0 then linked_fields[1] = other_field end
	if other_field then linked_fields[#linked_fields + 1] = field end
	return field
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
	--: returns(Optional(virtualized_layout.ScrollPosition))
	local parts = self.styled_editor and self.styled_editor.editor.virtualized_layout
	if parts then return parts:get_scroll_position() end
	return self.initial_scroll_position
end

function Field:get_text()
	--: returns(String)
	return self.edited_text:text()
end
function Field:get_byte_count()
	--: returns(Number)
	return self.edited_text.content.byte_count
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
	for _, byte_offset in ipairs({ anchor, caret }) do if byte_offset < 0 or byte_offset > edited_text:length() or byte_offset % 1 ~= 0 or is_continuation_byte_at(edited_text:get_text_range(byte_offset, byte_offset + 1), 0) then return false end end
	self.edited_text:select(anchor, caret)
	return true
end

-- Scrolls to the caret and some of the text around it, even if the field doesn't have the focus. If the field isn't displayed yet, does
-- this as soon as it is.
function Field:reveal_caret()
	--: returns()
	local styled_editor = self.styled_editor
	if styled_editor then styled_editor.editor.should_scroll_to_caret = true else self.is_caret_reveal_requested = true end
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
	local line_difference = difference.new(piece_tree.from_text(old_text), piece_tree.from_text(new_text), EXACT_DIFFERENCE_OPTIONS)
	while not line_difference:run_next_step(COMPARED_LINES_PER_STEP) do end
	if #line_difference.regions > MAX_REPLACEMENT_COUNT then return nil end
	local replacements = {} --: is(replacements, List(text_edit.TextReplacement))
	for i, region in ipairs(line_difference.regions) do replacements[i] = { pos = start_byte + region.before_start_byte, removed = old_text:sub(region.before_start_byte + 1, region.before_end_byte), inserted = new_text:sub(region.after_start_byte + 1, region.after_end_byte) } end
	return replacements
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
	local start_byte, old_end, new_end = piece_tree.get_changed_range(edited_text.content, version)
	if start_byte == old_end and start_byte == new_end then return end
	local removed, inserted = edited_text:get_text_range(start_byte, old_end), piece_tree.get_text_range(version, start_byte, new_end)
	local replacements = #removed > MIN_LINE_DIFF_BYTES and #inserted > MIN_LINE_DIFF_BYTES and compute_line_replacements(start_byte, removed, inserted) or { { pos = start_byte, removed = removed, inserted = inserted } }
	--: is(replacements, List(text_edit.TextReplacement))
	local function move_offset(byte_offset)
		--: is(byte_offset, Number)
		--: returns(Number)
		local length_change = 0
		for _, replacement in ipairs(replacements) do
			if byte_offset <= replacement.pos then break end
			if byte_offset < replacement.pos + #replacement.removed then return replacement.pos + length_change end
			length_change = length_change + #replacement.inserted - #replacement.removed
		end
		return byte_offset + length_change
	end
	local selection = { anchor = move_offset(edited_text.anchor), caret = move_offset(edited_text.caret) } --: is(selection, text_edit.Selection)
	edited_text:replace_ranges(replacements, "set", { selection })
	self:record_change()
end

function Field:can_undo_or_redo(is_forth)
	--: is(is_forth, Boolean)
	--: returns(Boolean)
	self.changes:record_read("")
	return #(is_forth and self.edited_text.redo_stack or self.edited_text.undo_stack) > 0
end

-- Returns whether there was a step to undo or redo.
function Field:undo_or_redo(is_forth)
	--: is(is_forth, Boolean)
	--: returns(Boolean)
	local previous_step_count = is_forth and #self.edited_text.redo_stack or #self.edited_text.undo_stack
	if is_forth then self.edited_text:redo() else self.edited_text:undo() end
	self:record_change()
	return (is_forth and #self.edited_text.redo_stack or #self.edited_text.undo_stack) < previous_step_count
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
	self.changes:record_read("")
	return self.edited_text.can_change
end

-- How long one slice of reading the text for is_byte_offset_in_source_code() may take, and how long that may wait for the rest of it.
local SOURCE_CODE_DETECTION_SLICE_MS, MAX_SOURCE_CODE_DETECTION_WAIT_MS = 4, 2

-- Reads the text for is_byte_offset_in_source_code() in slices, between which the program goes on. Reading all of a long text takes seconds.
local function prepare_source_code_detection_in_slices(self)
	--: is(self, Field)
	--: returns()
	local typed_text_assistance = self.typed_text_assistance
	if not typed_text_assistance or self.is_preparing_source_code_detection or self.code_options or self.edited_text.password then return end
	local now_ms, schedule = typed_text_assistance.now_ms, typed_text_assistance.schedule
	local function prepare_source_code_detection_slice()
		self.is_preparing_source_code_detection = not markdown_code.prepare_markdown_fence_summaries_until(self.edited_text.content, now_ms() + SOURCE_CODE_DETECTION_SLICE_MS, now_ms)
		if self.is_preparing_source_code_detection then schedule(prepare_source_code_detection_slice, now_ms()) end
	end
	self.is_preparing_source_code_detection = true
	schedule(prepare_source_code_detection_slice, now_ms())
end

local function prepare_typed_text_assistance(self)
	--: is(self, Field)
	--: returns()
	local typed_text_assistance = self.typed_text_assistance
	if typed_text_assistance and typed_text_assistance.is_typed_text_assistance_wanted() then prepare_source_code_detection_in_slices(self) end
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
	edited_text:set_can_change(is_editable)
	if is_editable and help then help:prepare_for_editing() end
	if is_editable then prepare_typed_text_assistance(self) end
	-- A read-only field doesn't show its caret, and scrolling doesn't move it. So it could be outside of the visible part.
	local editor_layout = styled_editor and styled_editor.editor.virtualized_layout
	if is_editable and editor_layout and #editor_layout.viewport_layout.paragraphs > 0 then
		local line_start = editor_layout:get_scroll_position().line_start_byte
		if edited_text.caret < line_start or not editor_layout:is_laid_out(edited_text.caret) then edited_text:select(line_start, line_start) end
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
	local new_comparison = base and text_comparisons.new(self.edited_text, base, difference_options or { ignores_space = false }, function() self:record_change() end) or nil
	self.comparison = new_comparison
	if new_comparison and base_highlighting_session then
		new_comparison.coloring = live_highlighting.new(base_highlighting_session, function()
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
		self.cancel_change_marking = text_comparisons.compare_in_steps(self.edited_text, base, EXACT_DIFFERENCE_OPTIONS, function() end, schedule, function(new_marks)
			local previous_marks = self.change_marks
			if previous_marks then previous_marks:close() end
			self.change_marks, self.cancel_change_marking = new_marks, nil
			self:record_highlight_change()
			-- The user has edited a large changed part, such as in a file that was rewritten.
			local function compare_again()
				if self.change_marks == new_marks and new_marks.is_rough and not self.cancel_change_marking then self:mark_changes_since(base, schedule) end
			end
			local unfollow = self.edited_text:subscribe_to_changes(function() if new_marks.is_rough and not self.cancel_change_marking then schedule(compare_again) end end)
			new_marks.on_closed = unfollow
			if new_marks.is_rough then schedule(compare_again) end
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
	return version.byte_count <= max_bytes and piece_tree.get_text(version) or nil
end
M.get_version_text, M.is_same, M.share_content = piece_tree.get_text, piece_tree.is_equal, piece_tree.share_pieces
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
	local shared = piece_tree.share_pieces(self.edited_text.content, version)
	self.edited_text:set_content(shared)
	self.last_recorded_content = shared
	for _, field in ipairs(self.linked_fields) do field.last_recorded_content = shared end
	self:retain_content(version)
end

-- Tells the field that a version is kept in memory anyway, so that undo steps can share its content.
function Field:retain_content(version)
	--: is(version, Version)
	--: returns()
	self.edited_text:set_shared_content(version)
end

-- Moves the caret to the first difference of the comparison.
function Field:select_first_change()
	--: returns()
	local comparison = self.comparison
	local first_region = comparison and comparison.regions[1]
	if not first_region then return end
	self.edited_text:select(first_region.after_start_byte, first_region.after_start_byte)
	self:record_change()
end

-- Returns the line and the text of each mark, without whitespace at its end.
function Field:list_mark_locations(highlighted_ranges, max_bytes)
	--: is(highlighted_ranges, List(syntax_highlighter.HighlightedRange)); is(max_bytes, Number)
	--: returns(List(LocatedTextRange))
	local content, located_text_ranges = self.edited_text.content, {} --: is(located_text_ranges, List(LocatedTextRange))
	for i, highlighted_range in ipairs(highlighted_ranges) do
		local text = piece_tree.get_text_range(content, highlighted_range.start_byte, math.min(highlighted_range.end_byte, highlighted_range.start_byte + max_bytes)):gsub("%s+$", "")
		local quoted_text_range = { from_byte = highlighted_range.start_byte, to_byte = highlighted_range.start_byte + #text, text = text } --: is(quoted_text_range, QuotedTextRange)
		located_text_ranges[i] = { text_range = quoted_text_range, line_number = (piece_tree.get_measured_values_before(content, highlighted_range.start_byte, piece_tree.line_and_utf16_measure)[1] or 0) + 1 }
	end
	return located_text_ranges
end

-- Selects a range and requests the focus. If its text has changed, selects the nearest place with the original text, or moves the caret
-- there if there is none.
function Field:select_quoted_text(quoted_text_range)
	--: is(quoted_text_range, QuotedTextRange)
	--: returns()
	local edited_text, start_byte, end_byte = self.edited_text, quoted_text_range.from_byte, quoted_text_range.to_byte
	if piece_tree.get_text_range(edited_text.content, start_byte, end_byte) ~= quoted_text_range.text then
		local text = edited_text:text()
		local next_position, previous_position = text:find(quoted_text_range.text, math.min(start_byte, #text) + 1, true), nil --: is(previous_position, Optional(Number))
		local position = text:find(quoted_text_range.text, 1, true)
		while position and position <= start_byte do
			previous_position = position
			position = text:find(quoted_text_range.text, position + 1, true)
		end
		local nearest = previous_position and (not next_position or start_byte + 1 - previous_position <= next_position - start_byte - 1) and previous_position or next_position
		-- The position can now be in the middle of a character.
		start_byte = nearest and nearest - 1 or math.min(start_byte, #text)
		while start_byte > 0 and is_continuation_byte_at(text, start_byte) do start_byte = start_byte - 1 end
		end_byte = nearest and start_byte + #quoted_text_range.text or start_byte
	end
	edited_text:select(start_byte, end_byte)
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
	local selection = { anchor = start_byte + #text, caret = start_byte + #text } --: is(selection, text_edit.Selection)
	edited_text:replace_ranges({ { pos = start_byte, removed = edited_text:get_text_range(start_byte, end_byte), inserted = text } }, "completion", { selection })
	self:record_change()
	return true
end

-- What helps with text while a person types it. list_typed_text_replacers(): what replaces it (writing.typed_text_replacer), asked each time, so that it can be turned off.
-- typed_text_suggesters: what suggests replacements (writing.typed_text_suggester). is_typed_text_assistance_wanted(): whether either is on; if not, nothing is done in advance.
-- now_ms, schedule: run that work in slices.
--: TypedTextAssistance = {
--:   list_typed_text_replacers = Function({}, { List(typed_text_replacers.TypedTextReplacer) }), typed_text_suggesters = List(typed_text_suggesters.TypedTextSuggester),
--:   is_typed_text_assistance_wanted = Function({}, { Boolean }), now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}),
--: }
--: is_data_type(TypedTextAssistance)
--: extends(TypedTextAssistance, results.EventLoop)
function Field:set_typed_text_assistance(typed_text_assistance)
	--: is(typed_text_assistance, Optional(TypedTextAssistance))
	--: returns()
	self.typed_text_assistance = typed_text_assistance
end

-- Whether the text at this place is code: the field is for code, or what is there is code as Markdown writes it. Also true while a long text hasn't been read far enough to tell.
function Field:is_byte_offset_in_source_code(byte_offset)
	--: is(byte_offset, Number)
	--: returns(Boolean)
	if self.code_options then return true end
	local highlighting = self.live_highlighting
	for _, range in ipairs(highlighting and highlighting:get_ranges_between(byte_offset, byte_offset + 1) or {}) do
		if range.start_byte <= byte_offset and byte_offset < range.end_byte and (range.highlight_name:find("^text%.literal") or range.highlight_name:find("^markup%.raw")) then return true end
	end
	local typed_text_assistance, content = self.typed_text_assistance, self.edited_text.content
	if typed_text_assistance then
		local now_ms = typed_text_assistance.now_ms
		if not markdown_code.prepare_markdown_fence_summaries_until(content, now_ms() + MAX_SOURCE_CODE_DETECTION_WAIT_MS, now_ms) then
			prepare_source_code_detection_in_slices(self)
			return true
		end
	end
	return markdown_code.is_byte_offset_inside_markdown_code(content, byte_offset)
end

-- At least this much of the caret's line is handed to a replacer or suggester, as writing.typed_text_replacer says.
local MIN_LINE_BYTE_COUNT_FOR_TYPED_TEXT_ASSISTANCE = 200

local function get_line_text_before_caret(edited_text, caret)
	--: is(edited_text, text_edit.Text); is(caret, Number)
	--: returns(String)
	local line_text = edited_text:get_text_range(math.max(0, caret - MIN_LINE_BYTE_COUNT_FOR_TYPED_TEXT_ASSISTANCE), caret):match("[^\r\n]*$") or ""
	return (line_text:gsub("^[\128-\191]+", ""))
end

-- Returns what the suggesters suggest at this place, which is the caret: nothing in code, a password or a read-only field.
function Field:list_typed_text_suggestions(caret)
	--: is(caret, Number)
	--: returns(List(typed_text_suggesters.TypedTextSuggestion))
	local typed_text_assistance, edited_text = self.typed_text_assistance, self.edited_text
	local suggestions = {} --: is(suggestions, List(typed_text_suggesters.TypedTextSuggestion))
	if not typed_text_assistance or not edited_text.can_change or edited_text.password or self.code_options then return suggestions end
	local line_text_before_caret = get_line_text_before_caret(edited_text, caret)
	for _, suggester in ipairs(typed_text_assistance.typed_text_suggesters) do
		for _, suggestion in ipairs(suggester.propose_typed_text_suggestions(line_text_before_caret) or {}) do
			local replaced_byte_count = suggestion.typed_text_replacement.replaced_byte_count_before_caret
			if replaced_byte_count <= #line_text_before_caret and not self:is_byte_offset_in_source_code(caret - replaced_byte_count) then suggestions[#suggestions + 1] = suggestion end
		end
	end
	return suggestions
end

-- Must be called after a person has typed text. Replaces what the replacers propose at each caret, as one undo step of its own. Returns whether anything was replaced.
function Field:apply_typed_text_replacers()
	--: returns(Boolean)
	local typed_text_assistance, edited_text = self.typed_text_assistance, self.edited_text
	if not typed_text_assistance or not edited_text.can_change or edited_text.password or self.code_options then return false end
	prepare_typed_text_assistance(self)
	local replacers = typed_text_assistance.list_typed_text_replacers()
	if #replacers == 0 then return false end
	local replacements, selections_after, offset_change, previous_end_byte = {}, {}, 0, 0 --: is(replacements, List(text_edit.TextReplacement)); is(selections_after, List(text_edit.Selection))
	local main_selection, main_index = edited_text.selected[#edited_text.selected], 1
	for i, selection in ipairs(edited_text:list_selections_in_order()) do
		local caret = selection.caret
		if selection.anchor == caret then
			local line_text_before_caret = get_line_text_before_caret(edited_text, caret)
			for _, replacer in ipairs(replacers) do
				local typed_text_replacement = replacer.propose_typed_text_replacement(line_text_before_caret)
				if not typed_text_replacement then continue end
				local start_byte = caret - typed_text_replacement.replaced_byte_count_before_caret
				if start_byte >= previous_end_byte and typed_text_replacement.replaced_byte_count_before_caret <= #line_text_before_caret and not self:is_byte_offset_in_source_code(start_byte) then
					local replacement_text = typed_text_replacement.replacement_for_typed_text
					replacements[#replacements + 1] = { pos = start_byte, removed = edited_text:get_text_range(start_byte, caret), inserted = replacement_text }
					local new_caret = start_byte + offset_change + #replacement_text
					selections_after[i] = { anchor = new_caret, caret = new_caret }
					offset_change = offset_change + #replacement_text - (caret - start_byte)
				end
				break
			end
		end
		selections_after[i] = selections_after[i] or { anchor = selection.anchor + offset_change, caret = caret + offset_change }
		previous_end_byte = math.max(selection.anchor, caret)
		if selection == main_selection then main_index = i end
	end
	local main_selection_after = selections_after[main_index]
	if #replacements == 0 or not main_selection_after then return false end
	table.remove(selections_after, main_index)
	selections_after[#selections_after + 1] = main_selection_after
	local help = self.help
	if help then help:close_popup() end
	-- A kind with a space is what the step is called where undo names it (pdog.open_text).
	edited_text:replace_ranges(replacements, "text replacement while typing", selections_after)
	return true
end

-- Displays parts of the text as units, such as the conditions of a search query. The text itself doesn't change. read_tokens(text): returns
-- the sorted units. It's called again for each changed text. nil: no units.
function Field:set_token_reader(read_tokens)
	--: is(read_tokens, Optional(Function({ String }, { List(editor.TextToken) })))
	--: returns()
	local content, cached_tokens = nil, {} --: is(content, Optional(Version)); is(cached_tokens, List(editor.TextToken))
	local token_provider = nil --: is(token_provider, Optional(editor.TokenProvider))
	if read_tokens then
		token_provider = { list_tokens_in_range = function(start_byte, end_byte)
			local current_content = self.edited_text.content
			if current_content ~= content then content, cached_tokens = current_content, read_tokens(self.edited_text:text()) end
			local tokens = {} --: is(tokens, List(editor.TextToken))
			for _, token in ipairs(cached_tokens) do if token.start_byte <= end_byte and token.end_byte >= start_byte then tokens[#tokens + 1] = token end end
			return tokens
		end }
	end
	self.token_provider = token_provider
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
	local function on_colors_changed()
		self.highlight_revision = self.highlight_revision + 1
		self.changes:record_change("")
	end
	if highlighting_session then
		local new_highlighting = live_highlighting.new(highlighting_session, on_colors_changed)
		self.live_highlighting = new_highlighting
		self.stop_following_edits = self.edited_text:subscribe_to_changes(function(start_byte, end_byte, text) new_highlighting:on_text_replaced(start_byte, end_byte, text) end)
	end
	on_colors_changed()
end

-- Returns a number that changes when only the highlighting has changed.
function Field:get_highlight_revision()
	--: returns(Number)
	self.changes:record_read("")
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
	self.changes:record_read("")
	return self.edit_revision
end

function Field:request_focus()
	--: returns()
	self.is_focus_requested = true
	self:record_change()
end

M.Field = Field

return M
