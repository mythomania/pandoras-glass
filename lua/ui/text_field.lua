-- An editable text and its state. Get one from ui.persistent_state. It's drawn by ui.text_field_renderer.
--
--   field.on: the text (text.edit). Call field:touched() after changing it directly
--   fields.new(options, saved, beside): beside: another field, whose text this one shows, too: what is done in one is in the other at once, and can be undone in both. Selection, scrolling, folding and colors are its own.
--     field:leave(): this one isn't shown any more
--   field:adopt(options): takes over changed, and can_change if it's set
--   field:can_change(), field:let_change(so): whether the user can edit it. If not, it can still be read, selected and copied, the caret can be moved, and
--     keys that would change the text are passed to the elements around it
--   field:color(colored): sets syntax highlighting, from a writing.syntax_highlighter that was opened with the current text. The previous one is closed. nil: removes it. field.coloring: the colors known so far (writing.live_highlighting), or nil
--   field:colored() -> a number that changes when only the colors have changed
--   field:compare(base, how, colored): shows the differences from another Version of the text, also while it's edited. how: text.difference's, exact by default. colored: the colors of the base, from a writing.syntax_highlighter. nil: ends the comparison
--     field.comparison: the text.comparison, or nil
--   field:mark_changes(base, later): marks the lines that differ from this Version, also while it's edited. It's calculated in slices; until then, what was marked stays. later(f): runs f soon. nil: none
--     field.marks: the text.comparison for that, or nil
--   field:write_as(code): turns on code editing: Tab indents, new lines keep the indentation, matching brackets are highlighted, and lines can be commented out. nil: turns it off. field.code: the current value
--     field.folding: which lines are folded (text.folding); nil if it isn't code
--   field:help_with(help): from ui.field_help, for the same text: problems, suggestions and explanations. The previous one is closed. nil: none. field.help: the current one
--   field:replace(from, to, text) -> whether it could: puts the text in place of these bytes, with the caret behind it, as one step to undo: for what completes a piece of it
--   field:mark_tokens(read): read(text) -> the parts of it that are each one thing, such as a condition of a search (text.editor's Token), sorted. They're drawn as such, and
--     read again for another text; the text itself stays what is typed, pasted and kept. nil: none. field.tokens: between(from, to), or nil
--   field:shown() -> a number that changes with each edit; parts that read it are described again
--   field:ask(): requests the focus; field.asks: true until it has it
--   field:select(anchor, caret) -> whether these positions exist; if not, nothing changes. field:selection() -> anchor, caret. In bytes, also in web pages
--   field:show_caret(): scrolls it into view, with some of what is around it, although the field doesn't have the focus; as soon as the field is shown
--   field:replace_with(text): sets a new text by replacing only the differences, so that the caret keeps its place in the rest
--     field:become(version): the same with a Version, such as of a long text that was read in parts
--   field:can_step(is_forth), field:step(is_forth) -> whether that could be done: undo and redo
--   field:version() -> a snapshot of the text for comparisons (Version); fields.version(text) -> the same for another text. field:is_at(version): whether the text is equal to it. fields.text_of(version), fields.text_within(version, most): nil if it has more bytes; fields.is_same(a, b), fields.sharing(a, b): of versions, as in text.piece_tree. field:go_to_change(): moves the caret to the first difference
--   field:share(version): keeps its text, but no more of it than what differs from this one. Two versions made from strings share nothing
--     field:know(version): this one is in memory anyway, so what undoing brings back shares it
--   field.begins: a Top as from field:top(), of which line is to be the first visible one when it's shown for the first time. field:top() -> that of now, or nil if it isn't known
--   field:show_place(place): selects it and requests the focus. If the text there is another one by now, the nearest place with it, or else only the caret goes there
--   field.opens: set by what shows it, if editing can be begun where it can't be changed: begins it, and returns whether it has. A double click calls it, and the caret is where that was then
--   field.finds: set by what shows it, if it can be searched there: called with "find", "replace" or "line" to open the search bar for it
--   field:outlines_by(read): sets how what its text defines is found (Outline). field.outline: that, or nil
--   field:spots(marks, most) -> for each mark, its line (from 1) and its Place, without whitespace at the end and with at most this many bytes
--   field:recolored(): what is around its letters is drawn again, without scrolling to the caret
--   field:text(); field:has_lines(): whether it can have several lines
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

-- LONG: replacements of more bytes than this are compared line by line. MANY: how many lines are compared per step. MOST_PARTS: with more differences than this, it's a single replacement.
local MIN_LINE_DIFF_BYTES, COMPARED_LINES_PER_STEP, MAX_REPLACEMENT_COUNT = 4096, 100000, 10000
local EXACT_DIFFERENCE_OPTIONS = { ignores_space = false } --: is(EXACT_DIFFERENCE_OPTIONS, difference.DifferenceOptions)

-- A snapshot of a text. It shares its pieces with the text where possible, so comparing them is fast. Opaque for users of this module.
--: local Version = piece_tree.PieceTree

-- The saved state, as in text.edit.
--: SavedFieldState = {
--:   content = piece_tree.PieceTree, anchor = Number, caret = Number, affinity = String, undo_stack = List(text_edit.Edit),
--:   redo_stack = List(text_edit.Edit),
--: }
-- changed(text): called after each change, but not for the initial text. text() -> the text, which is slow for long ones.
--: TextFieldOptions = {
--:   text = Optional(String), content = Optional(Version), is_password = Optional(Boolean), is_multiline = Optional(Boolean),
--:   is_editable = Optional(Boolean), now_ms = Function({}, { Number }),
--:   on_text_changed = Optional(Function({ Function({}, { String }) }, {})),
--: }

-- line: the marker for line comments. around: the markers for block comments (as in writing.languages). blocks: as in text.line_edits. indent: one level of indentation if the text has none yet; a tab by default.
--: CodeOptions = {
--:   line_comment_marker = Optional(String), block_comment_markers = Optional(List(String)), default_indentation = Optional(String),
--:   block_words = Optional(line_edits.Blocks),
--: }

-- How ui.text_field_renderer shows a field.
--: StyledEditor = { text_style = text_layout.TextStyle, editor = editor.Editor }
-- text: what was between these bytes when somebody saw it.
--: QuotedTextRange = { from_byte = Number, to_byte = Number, text = String }
--: LocatedTextRange = { text_range = QuotedTextRange, line_number = Number }

-- As writing.outlines' read for the text as it is now. A field where it's nil has no list of what it defines.
--: ReadOutlineFunction = Function({ Function({ List(syntax_highlighter.HighlightedRange) }, {}) }, { Optional(Function({}, {})) })
local Field = {}
Field.__index = Field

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
	local worn, finds, begins = nil, nil, nil --: is(begins, Optional(virtualized_layout.Top)); is(worn, Optional(StyledEditor)); is(finds, Optional(Function({ String }, {})))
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

function Field:detach()
	self.edited_text:detach()
	for i, field in ipairs(self.linked_fields) do if field == self then table.remove(self.linked_fields, i) break end end
	local alone = {} --: is(alone, List(Field))
	self.linked_fields = alone
end

-- nil for a password, which must never be exposed.
function Field:create_saved_state()
	--: returns(Optional(SavedFieldState))
	local saved = self.edited_text:create_saved_state()
	return saved and { content = saved.content, anchor = saved.anchor, caret = saved.caret, affinity = saved.affinity, undo_stack = saved.undo_stack, redo_stack = saved.redo_stack } or nil
end

function Field:find_scroll_position()
	--: returns(Optional(virtualized_layout.Top))
	local parts = self.styled_editor and self.styled_editor.editor.virtualized_layout
	if parts then return parts:top() end
	return self.initial_scroll_position
end

function Field:get_text() return self.edited_text:text() end
-- In bytes.
function Field:get_byte_count() return self.edited_text.content.bytes end
function Field:is_multiline() return self.edited_text.multiline end

local function is_continuation_byte_at(text, byte_offset)
	--: is(text, String)
	--: is(byte_offset, Number)
	--: returns(Boolean)
	local byte = text:byte(byte_offset + 1)
	return byte ~= nil and byte >= 128 and byte < 192
end

function Field:select(anchor, caret)
	--: is(anchor, Number); is(caret, Number)
	--: returns(Boolean)
	local on = self.edited_text
	for _, at in ipairs({ anchor, caret }) do if at < 0 or at > on:length() or at % 1 ~= 0 or is_continuation_byte_at(on:get_text_range(at, at + 1), 0) then return false end end
	self.edited_text:select(anchor, caret)
	return true
end

function Field:reveal_caret()
	--: returns()
	local worn = self.styled_editor
	if worn then worn.editor.wants_sight = true else self.is_caret_reveal_requested = true end
	self:record_change()
end

function Field:get_selection()
	--: returns(Number, Number)
	return self.edited_text.anchor, self.edited_text.caret
end

-- What differs within a long part: whoever has changed two lines far from each other hasn't changed all between them, which would be kept for undoing and written down. nil: it's no less.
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

-- What is selected, for the clipboard; cut: it's removed from the text if it can be changed.
function Field:copy_selection(should_cut)
	--: is(should_cut, Boolean)
	--: returns(Optional(String))
	local on = self.edited_text
	local text = on:selected_text()
	if text and should_cut and on.can_change then
		on:replace_selections({ "" }, "delete")
		self:record_change()
	end
	return text
end

function Field:update_text(text)
	--: is(text, String)
	--: returns()
	self:update_content(piece_tree.from_text(text))
end

function Field:update_content(version)
	--: is(version, Version)
	--: returns()
	local on = self.edited_text
	local from, to, other_to = piece_tree.get_changed_range(on.content, version)
	if from == to and from == other_to then return end
	local removed, inserted = on:get_text_range(from, to), piece_tree.get_text_range(version, from, other_to)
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
	local after = { anchor = moved(on.anchor), caret = moved(on.caret) } --: is(after, text_edit.Selection)
	on:change(parts, "set", { after })
	self:record_change()
end

function Field:can_undo_or_redo(is_forth)
	--: is(is_forth, Boolean)
	--: returns(Boolean)
	self.changes:read("")
	return #(is_forth and self.edited_text.redo_stack or self.edited_text.undo_stack) > 0
end

function Field:undo_or_redo(is_forth)
	--: is(is_forth, Boolean)
	--: returns(Boolean)
	local before = is_forth and #self.edited_text.redo_stack or #self.edited_text.undo_stack
	if is_forth then self.edited_text:redo() else self.edited_text:undo() end
	self:record_change()
	return (is_forth and #self.edited_text.redo_stack or #self.edited_text.undo_stack) < before
end

function Field:update_options(options)
	--: is(options, TextFieldOptions)
	--: returns()
	self.on_text_changed = options.on_text_changed
	if options.is_editable ~= nil then self:set_editable(options.is_editable) end
end

function Field:is_editable()
	self.changes:read("")
	return self.edited_text.can_change
end

function Field:set_editable(is_editable)
	--: is(is_editable, Boolean)
	--: returns()
	local on, help, worn = self.edited_text, self.help, self.styled_editor
	if on.can_change == is_editable then return end
	if not is_editable then
		if help then help:close_popup() end
		if worn then worn.editor:drop_preedit() end
	end
	on:let_change(is_editable)
	if is_editable and help then help:prepare_for_editing() end
	-- While it was read, no caret was seen, and scrolling didn't move it.
	local parts = worn and worn.editor.virtualized_layout
	if is_editable and parts and #parts.viewport_layout.pars > 0 then
		local at = parts:top().line_start_byte
		if on.caret < at or not parts:is_laid_out(on.caret) then on:select(at, at) end
	end
	-- Not `touched`, which would scroll to the caret.
	self:record_highlight_change()
end

function Field:compare_with(base, difference_options, base_highlighting_session)
	--: is(base, Optional(Version)); is(difference_options, Optional(difference.DifferenceOptions)); is(base_highlighting_session, Optional(syntax_highlighter.HighlightingSession))
	--: returns()
	local before = self.comparison
	if before then before:close() end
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

function Field:mark_changes_since(base, schedule)
	--: is(base, Optional(Version)); is(schedule, Function({ Function({}, {}) }, {}))
	--: returns()
	local before, stop = self.change_marks, self.cancel_change_marking
	if stop then stop() end
	self.cancel_change_marking = nil
	if base then
		self.cancel_change_marking = text_comparisons.slowly(self.edited_text, base, EXACT_DIFFERENCE_OPTIONS, function() end, schedule, function(own)
			local old = self.change_marks
			if old then old:close() end
			self.change_marks, self.cancel_change_marking = own, nil
			self:record_highlight_change()
			-- Edited in a large changed part, such as of a file that was written anew.
			local function look()
				if self.change_marks == own and own.is_rough and not self.cancel_change_marking then self:mark_changes_since(base, schedule) end
			end
			local unfollow = self.edited_text:follow(function() if own.is_rough and not self.cancel_change_marking then schedule(look) end end)
			own.on_closed = unfollow
			if own.is_rough then schedule(look) end
		end)
	elseif before then
		before:close()
		self.change_marks = nil
		self:record_highlight_change()
	end
end

function M.create_content_from_text(text)
	--: is(text, String)
	--: returns(Version)
	return piece_tree.from_text(text)
end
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

function Field:share_content_with(version)
	--: is(version, Version)
	--: returns()
	local shared = piece_tree.sharing(self.edited_text.content, version)
	self.edited_text:set_content(shared)
	self.last_recorded_content = shared
	for _, field in ipairs(self.linked_fields) do field.last_recorded_content = shared end
	self:retain_content(version)
end

function Field:retain_content(version)
	--: is(version, Version)
	--: returns()
	self.edited_text:know(version)
end

function Field:select_first_change()
	local comparison = self.comparison
	local first = comparison and comparison.regions[1]
	if not first then return end
	self.edited_text:select(first.from_after, first.from_after)
	self:record_change()
end

function Field:list_mark_locations(marks, max_bytes)
	--: is(marks, List(syntax_highlighter.HighlightedRange)); is(max_bytes, Number)
	--: returns(List(LocatedTextRange))
	local content, out = self.edited_text.content, {} --: is(out, List(LocatedTextRange))
	for i, mark in ipairs(marks) do
		local text = piece_tree.get_text_range(content, mark.from_byte, math.min(mark.to_byte, mark.from_byte + max_bytes)):gsub("%s+$", "")
		local place = { from_byte = mark.from_byte, to_byte = mark.from_byte + #text, text = text } --: is(place, QuotedTextRange)
		out[i] = { text_range = place, line_number = (piece_tree.measure_before(content, mark.from_byte, piece_tree.lines)[1] or 0) + 1 }
	end
	return out
end

function Field:select_quoted_text(quoted_text_range)
	--: is(quoted_text_range, QuotedTextRange)
	--: returns()
	local on, from, to = self.edited_text, quoted_text_range.from_byte, quoted_text_range.to_byte
	if piece_tree.get_text_range(on.content, from, to) ~= quoted_text_range.text then
		local text = on:text()
		local after, before = text:find(quoted_text_range.text, math.min(from, #text) + 1, true), nil --: is(before, Optional(Number))
		local position = text:find(quoted_text_range.text, 1, true)
		while position and position <= from do
			before = position
			position = text:find(quoted_text_range.text, position + 1, true)
		end
		local nearest = before and (not after or from + 1 - before <= after - from - 1) and before or after
		-- The place can also be in the middle of a character now.
		from = nearest and nearest - 1 or math.min(from, #text)
		while from > 0 and is_continuation_byte_at(text, from) do from = from - 1 end
		to = nearest and from + #quoted_text_range.text or from
	end
	on:select(from, to)
	self:request_focus()
end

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

function Field:replace_range(start_byte, end_byte, text)
	--: is(start_byte, Number); is(end_byte, Number); is(text, String)
	--: returns(Boolean)
	local on = self.edited_text
	if not on.can_change or start_byte < 0 or end_byte < start_byte or end_byte > on:length() then return false end
	local after = { anchor = start_byte + #text, caret = start_byte + #text } --: is(after, text_edit.Selection)
	on:change({ { pos = start_byte, removed = on:get_text_range(start_byte, end_byte), inserted = text } }, "completion", { after })
	self:record_change()
	return true
end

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

function Field:set_help(help)
	--: is(help, Optional(field_help.Help))
	--: returns()
	local before = self.help
	if before then before:close() end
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

function Field:record_change()
	record_field_change(self)
	local others = {} --: is(others, List(Field))
	for _, field in ipairs(self.linked_fields) do if field ~= self and field.edited_text.content ~= field.last_recorded_content then others[#others + 1] = field end end
	for _, field in ipairs(others) do record_field_change(field) end
end

function Field:set_highlighting_session(highlighting_session)
	--: is(highlighting_session, Optional(syntax_highlighter.HighlightingSession))
	--: returns()
	local before = self.live_highlighting
	if before then before:close() end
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

function Field:get_highlight_revision()
	self.changes:read("")
	return self.highlight_revision
end

-- What is around its letters is drawn again, without scrolling to the caret.
function Field:record_highlight_change()
	self.highlight_revision = self.highlight_revision + 1
	self.changes:record_change("")
end

function Field:get_edit_revision()
	self.changes:read("")
	return self.edit_revision
end

function Field:request_focus()
	self.is_focus_requested = true
	self:record_change()
end

M.Field = Field

return M
