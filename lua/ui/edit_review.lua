-- Lets the user review proposed edits of one or several texts (text.edit_set) before they are applied: a list of the edits by text, each
-- with a checkbox, and a preview that compares the text of the selected row with the result. It creates parts of a page and doesn't apply
-- anything itself.
--
-- The style sheet of the page needs a rule for "box". Without it, unchecked checkboxes would be invisible.
local change_tracking = require("object_store.change_tracking")
local list_selections = require("ui.choice")
local syntax_highlighter = require("writing.syntax_highlighter")
local controls = require("ui.control")
local edit_sets = require("text.edit_set")
local text_edit = require("text.edit")
local text_fields = require("ui.text_field")
local persistent_state = require("ui.persistent_state")
local layout_styles = require("ui.layout_styles")
local list_boxes = require("ui.list")
local style_sheets = require("ui.style_sheets")
local piece_tree = require("text.piece_tree")
local page_description = require("ui.page_description")

local M = {}

-- In bytes: how much of a line the list shows, and how much of that is before the edit.
local MAX_LINE_BYTES, MAX_BYTES_BEFORE_EDIT = 200, 60

-- get_text_name(address): returns what a text is called in the list. create_highlighting_session(text_index, get_text): returns the syntax
-- highlighting for a text, or nil. get_code_options(text_index): returns nil if the text isn't code.
-- open_entry(entry_index): called for Enter or a double press on a row. nil: nothing happens.
-- is_proposal: if false, only the places are shown, in the current text and without checkboxes. true by default.
--: EditReviewOptions = {
--:   edit_set = edit_sets.EditSet, now_ms = Function({}, { Number }), ui_state = persistent_state.UiState, get_text_name = Function({ String }, { String }),
--:   create_highlighting_session = Function({ Number, Function({}, { String }) }, { Optional(syntax_highlighter.HighlightingSession) }),
--:   get_code_options = Function({ Number }, { Optional(text_fields.CodeOptions) }), is_proposal = Optional(Boolean), open_entry = Optional(Function({ Number }, {})),
--: }
--: is_data_type(EditReviewOptions)
-- entry_index: nil for the row of the text itself. edit_part: the first part of the entry in this text.
--: ReviewRow = { text_index = Number, entry_index = Optional(Number), edit_part = Optional(edit_sets.EditPart), sibling_index = Number, sibling_count = Number }

local EditReview = {}
EditReview.__index = EditReview

local function index_rows(self)
	--: is(self, EditReview)
	--: returns()
	local keys, rows, index_of, by_text = {}, {}, {}, {}
	--: is(keys, List(String)); is(rows, Map(String, ReviewRow)); is(index_of, Map(String, Number)); is(by_text, List(List(ReviewRow)))
	local text_count, text_header_rows = 0, {} --: is(text_header_rows, List(ReviewRow))
	for i in ipairs(self.edit_set.texts) do by_text[i] = {} end
	for i, entry in ipairs(self.edit_set.entries) do
		local has_row = {} --: is(has_row, Set(Number))
		for _, edit_part in ipairs(entry.edit_parts) do
			local text_rows = by_text[edit_part.text]
			if text_rows and not has_row[edit_part.text] then
				text_rows[#text_rows + 1], has_row[edit_part.text] = { text_index = edit_part.text, entry_index = i, edit_part = edit_part, sibling_index = 0, sibling_count = 0 }, true
			end
		end
	end
	for i, text_rows in ipairs(by_text) do
		if #text_rows > 0 then
			table.sort(text_rows, function(a, b)
				--: is(a, ReviewRow); is(b, ReviewRow)
				local x, y = a.edit_part and a.edit_part.from_byte or 0, b.edit_part and b.edit_part.from_byte or 0
				if x ~= y then return x < y end
				return (a.entry_index or 0) < (b.entry_index or 0)
			end)
			local key = ("text %d"):format(i)
			text_count = text_count + 1
			local review_row = { text_index = i, entry_index = nil, edit_part = nil, sibling_index = text_count, sibling_count = 0 } --: is(review_row, ReviewRow)
			keys[#keys + 1], rows[key], text_header_rows[#text_header_rows + 1] = key, review_row, review_row
			if not self.collapsed_texts[i] then
				for j, row in ipairs(text_rows) do
					row.sibling_index, row.sibling_count = j, #text_rows
					local entry_row_key = ("entry %d %d"):format(row.entry_index or 0, i)
					keys[#keys + 1], rows[entry_row_key] = entry_row_key, row
				end
			end
		end
	end
	for _, row in ipairs(text_header_rows) do row.sibling_count = text_count end
	for i, key in ipairs(keys) do index_of[key] = i end
	self.row_keys, self.rows_by_key, self.row_index_by_key, self.rows_by_text = keys, rows, index_of, by_text
end

-- Places the label beside the checkbox, also if it needs several lines.
local CHECKBOX_LAYOUT = { discriminator = "places", gap_rem = 0.375, columns = { { discriminator = "fit" }, { discriminator = "share", flex_factor = 1 } }, area_names_by_row = { { "check", "text" } } } --: is(CHECKBOX_LAYOUT, layout_styles.LayoutStyle)
local TEXT_ROW_STYLE = { layout = CHECKBOX_LAYOUT } --: is(TEXT_ROW_STYLE, style_sheets.StyleRule)
local ENTRY_ROW_STYLE = { padding_inline_start_rem = 1.25, layout = CHECKBOX_LAYOUT } --: is(ENTRY_ROW_STYLE, style_sheets.StyleRule)
local PLAIN_STYLE = {} --: is(PLAIN_STYLE, style_sheets.StyleRule)
local MATCH_STYLE = { padding_inline_start_rem = 1.25 } --: is(MATCH_STYLE, style_sheets.StyleRule)

function M.new(options)
	--: is(options, EditReviewOptions)
	--: returns(EditReview)
	local chosen, closed, keys, rows, index_of, by_text = {}, {}, {}, {}, {}, {}
	--: is(chosen, edit_sets.SelectedEntryIndices); is(closed, Set(Number)); is(keys, List(String)); is(rows, Map(String, ReviewRow))
	--: is(index_of, Map(String, Number)); is(by_text, List(List(ReviewRow)))
	for i in ipairs(options.edit_set.entries) do chosen[i] = true end
	local change_tracker, list_selection, field, previewed_text_index, reader, previewed_text, error_message = change_tracking.create_change_log(), list_selections.new(nil), nil, nil, nil, nil, nil
	--: is(field, Optional(text_fields.Field)); is(previewed_text_index, Optional(Number)); is(reader, Optional(change_tracking.ChangeReader))
	--: is(previewed_text, Optional(String)); is(error_message, Optional(String))
	local self = setmetatable({ options = options, edit_set = options.edit_set, selected_entries = chosen, collapsed_texts = closed, row_keys = keys, rows_by_key = rows, row_index_by_key = index_of, rows_by_text = by_text, is_proposal = options.is_proposal ~= false, previewed_text = "", changes = change_tracker, list_selection = list_selection, preview_field = field, previewed_text_index = previewed_text_index, change_reader = reader, previewed_row_key = previewed_text, error_message = error_message }, EditReview)
	index_rows(self)
	local source = {
		count_items = function() change_tracker:record_read("rows") return #self.row_keys end,
		find_key_at = function(index) change_tracker:record_read("rows") return self.row_keys[index] end,
		find_index_of = function(key)
			change_tracker:record_read("rows")
			local index = self.row_index_by_key[key]
			return index or 1, index ~= nil
		end,
		get_name = function(key) return self:get_row_label(key) end,
	}
	--: is(source, controls.ItemSource)
	local list_box = nil --: is(list_box, Optional(list_boxes.ListBox))
	list_box = list_boxes.new({ name = options.edit_set.title, item_source = source, source_queries = options.ui_state:get_item_query_queue():create_queries_for_source(source), list_selection = list_selection, open_items = function(opened_keys)
		for _, key in ipairs(opened_keys) do
			local row = self.rows_by_key[key]
			local entry, open_one = row and row.entry_index, options.open_entry
			if entry and open_one then open_one(entry) else self:toggle_text_row(key) end
		end
	end, on_key_before_list = function(key_event)
		if self.is_proposal and (key_event.key_name == "space" or key_event.text == " ") and not key_event.is_ctrl_pressed and not key_event.is_alt_pressed then
			local selected_keys = list_box and list_box:list_selected_keys() or {}
			if #selected_keys == 0 then return false end
			-- All of them get the new state of the first one.
			local should_select = self:get_checked_state(selected_keys[1] or "") ~= "true"
			for _, key in ipairs(selected_keys) do self:set_entries_selected(self:list_entry_indices(key), should_select) end
			return true
		end
		return false
	end, get_tree_position = function(key)
		change_tracker:record_read("rows")
		local row = self.rows_by_key[key]
		if not row then return nil, nil end
		local level = { depth = row.entry_index and 2 or 1, sibling_index = row.sibling_index, sibling_count = row.sibling_count } --: is(level, controls.TreePosition)
		if row.entry_index then return level, nil end
		return level, not self.collapsed_texts[row.text_index]
	end })
	self.list = list_box
	local function row(key)
		--: is(key, String)
		--: returns(List(page_description.TableCell))
		self.changes:record_read("proposes")
		local review_row = self.rows_by_key[key]
		local label = self:get_row_label(key)
		if not self.is_proposal then
			local label_cell = { style_rule = PLAIN_STYLE, page_element = { discriminator = "group", key = "in", style_rule = review_row and review_row.entry_index and MATCH_STYLE or PLAIN_STYLE, children = { { discriminator = "text", key = "place", text = label } } } } --: is(label_cell, page_description.TableCell)
			return { label_cell }
		end
		-- The checkbox doesn't include the label, so that a press on the label selects the row.
		local check = { discriminator = "check", key = "on", text = "", accessible_name = label, checked_state = self:get_checked_state(key), set_checked = function(is_checked) self:set_entries_selected(self:list_entry_indices(key), is_checked) end } --: is(check, page_description.CheckboxElement)
		local cell = { style_rule = PLAIN_STYLE, page_element = { discriminator = "group", key = "in", style_rule = review_row and review_row.entry_index and ENTRY_ROW_STYLE or TEXT_ROW_STYLE, children = { check, { discriminator = "text", key = "label", text = label } } } } --: is(cell, page_description.TableCell)
		return { cell }
	end
	-- Keep the function, because the table is created again if its function changes.
	self.row = row
	self.change_reader = change_tracking.create_change_reader(function() self:preview_active_row() end)
	self:select_row(self.row_keys[2] or self.row_keys[1])
	self:preview_active_row()
	return self
end

-- Shows the text of the active row if another row has become active.
function EditReview:preview_active_row()
	--: returns()
	local reader, choice, active = self.change_reader, self.list_selection, nil --: is(active, Optional(String))
	if not reader then return end
	change_tracking.track_reads(reader, function()
		choice.changes:record_read("active")
		active = choice.active_key
	end)
	if active and active ~= self.previewed_row_key then
		self.previewed_row_key = active
		self:update_preview(active)
	end
end

-- Opens or closes the row of a text.
function EditReview:toggle_text_row(row_key)
	--: is(row_key, String)
	--: returns()
	local row = self.rows_by_key[row_key]
	if not row or row.entry_index then return end
	self.collapsed_texts[row.text_index] = not self.collapsed_texts[row.text_index] or nil
	index_rows(self)
	self.changes:record_change("rows")
end

-- Returns the entries that belong to a row.
function EditReview:list_entry_indices(row_key)
	--: is(row_key, String)
	--: returns(List(Number))
	local row, entry_indices = self.rows_by_key[row_key], {} --: is(entry_indices, List(Number))
	if not row then return entry_indices end
	if row.entry_index then return { row.entry_index } end
	for _, review_row in ipairs(self.rows_by_text[row.text_index] or {}) do entry_indices[#entry_indices + 1] = review_row.entry_index end
	return entry_indices
end

-- Returns "true", "false", or "mixed" for a text for which only some entries are selected.
function EditReview:get_checked_state(row_key)
	--: is(row_key, String)
	--: returns(controls.CheckedState)
	self.changes:record_read("chosen")
	local entry_indices, count = self:list_entry_indices(row_key), 0
	for _, index in ipairs(entry_indices) do if self.selected_entries[index] then count = count + 1 end end
	return count == 0 and "false" or count == #entry_indices and "true" or "mixed"
end

-- Selects or deselects the entries with these indices.
function EditReview:set_entries_selected(entry_indices, is_selected)
	--: is(entry_indices, List(Number)); is(is_selected, Boolean)
	--: returns()
	for _, index in ipairs(entry_indices) do self.selected_entries[index] = is_selected or nil end
	self:update_preview(nil)
	self.changes:record_change("chosen")
end

function EditReview:set_proposal(is_proposal)
	--: is(is_proposal, Boolean)
	--: returns()
	if self.is_proposal == is_proposal then return end
	self.is_proposal = is_proposal
	-- The preview has to show a different text, so it's created again.
	self:close()
	self:update_preview(self.list_selection.active_key)
	self.changes:record_change("proposes")
end

-- Returns the entry of the active row, or nil.
function EditReview:get_active_entry_index()
	--: returns(Optional(Number))
	self.list_selection.changes:record_read("active")
	local active = self.list_selection.active_key
	local row = active and self.rows_by_key[active]
	return row and row.entry_index
end

-- Returns the entries that would be applied. At first, these are all.
function EditReview:get_selected_entries()
	--: returns(edit_sets.SelectedEntryIndices)
	self.changes:record_read("chosen")
	return self.selected_entries
end

-- Returns the text before and after a range in its line. If the line is long, only includes so much before it that the range is visible.
local function get_text_around(content, start_byte, end_byte)
	--: is(content, String); is(start_byte, Number); is(end_byte, Number)
	--: returns(String, String)
	local start = start_byte
	while start > 0 and start_byte - start < MAX_LINE_BYTES and content:byte(start) ~= 10 do start = start - 1 end
	local finish, text_before = content:find("\n", end_byte + 1, true) or #content + 1, content:sub(start + 1, start_byte):gsub("^%s+", "")
	if #text_before > MAX_BYTES_BEFORE_EDIT then
		text_before = text_before:sub(-MAX_BYTES_BEFORE_EDIT):gsub("^[\128-\191]+", "")
		-- Start at the beginning of a word if there is one.
		text_before = "…" .. (text_before:match("%s(%S.*)$") or text_before)
	end
	return text_before, content:sub(end_byte + 1, math.min(finish - 1, end_byte + MAX_LINE_BYTES))
end
local function format_changed_line(content, start_byte, end_byte, replacement)
	--: is(content, String); is(start_byte, Number); is(end_byte, Number); is(replacement, String)
	--: returns(String)
	local text_before, text_after = get_text_around(content, start_byte, end_byte)
	local line = (text_before .. replacement .. text_after):gsub("^%s+", ""):gsub("[\r\n].*$", " …")
	if #line > MAX_LINE_BYTES then line = line:sub(1, MAX_LINE_BYTES):gsub("[\192-\255][\128-\191]*$", "") .. "…" end
	return line
end

-- Returns the label of a row: the name of the text, the label of the entry, or the resulting line.
function EditReview:get_row_label(row_key)
	--: is(row_key, String)
	--: returns(String)
	local row = self.rows_by_key[row_key]
	local text = row and self.edit_set.texts[row.text_index]
	if not row or not text then return "" end
	local entry, edit_part = row.entry_index and self.edit_set.entries[row.entry_index], row.edit_part
	if not entry or not edit_part then return self.options.get_text_name(text.address) end
	if entry.label then return entry.label end
	local line = format_changed_line(text.content, edit_part.from_byte, edit_part.to_byte, edit_part.replacement)
	if line == "" then line = "Delete “" .. text.content:sub(edit_part.from_byte + 1, math.min(edit_part.to_byte, edit_part.from_byte + MAX_LINE_BYTES)):gsub("^%s+", ""):gsub("[\r\n].*$", "") .. "”" end
	return line
end

function EditReview:select_row(row_key)
	--: is(row_key, Optional(String))
	--: returns()
	if not row_key or not self.rows_by_key[row_key] then return end
	self.previewed_row_key = nil
	self.list_selection:set_selected_keys({ row_key })
	self.list_selection:set_active_key(row_key)
end

-- Shows the text of a row with the selected entries. row_key: nil for the text that is already shown.
function EditReview:update_preview(row_key)
	--: is(row_key, Optional(String))
	--: returns()
	local row = row_key and self.rows_by_key[row_key]
	local index = row and row.text_index or self.previewed_text_index
	local text = index and self.edit_set.texts[index]
	if not index or not text then return end
	local replacements_by_text, error_message = nil, nil --: is(replacements_by_text, Optional(List(List(text_edit.TextReplacement)))); is(error_message, Optional(String))
	if self.is_proposal then replacements_by_text, error_message = edit_sets.compute_replacements_by_text(self.edit_set, self.selected_entries) end
	local replacements = replacements_by_text and replacements_by_text[index] or {}
	local content, position = {}, 0 --: is(content, List(String))
	for _, replacement in ipairs(replacements) do
		content[#content + 1], content[#content + 2] = text.content:sub(position + 1, replacement.pos), replacement.inserted
		position = replacement.pos + #replacement.removed
	end
	content[#content + 1] = text.content:sub(position + 1)
	local new_text = table.concat(content)
	local validate_content = self.edit_set.validate_content
	self.error_message = error_message or #replacements > 0 and validate_content and validate_content(index, new_text) or nil
	local field = self.preview_field
	if index ~= self.previewed_text_index or not field then
		self:close()
		local new_field = text_fields.new({ text = new_text, is_multiline = true, is_editable = false, now_ms = self.options.now_ms }, nil)
		self.preview_field, self.previewed_text_index, field = new_field, index, new_field
		new_field:set_code_options(self.options.get_code_options(index))
		new_field:set_highlighting_session(self.options.create_highlighting_session(index, function() return new_field:get_text() end))
		if self.is_proposal then new_field:compare_with(piece_tree.from_text(text.content), nil, self.options.create_highlighting_session(index, function() return text.content end)) end
		new_field.edited_text:select(0, 0)
	elseif new_text ~= self.previewed_text then
		local caret = field.edited_text.caret
		field.edited_text:set_text(new_text)
		field.edited_text:select(math.min(caret, #new_text), math.min(caret, #new_text))
	end
	self.previewed_text = new_text
	local edit_part = row and row.edit_part
	if edit_part and self.is_proposal then
		local caret_position = edit_sets.map_position(replacements, edit_part.from_byte)
		field.edited_text:select(caret_position, caret_position)
	elseif edit_part then field.edited_text:select(edit_part.from_byte, edit_part.to_byte) end
	if edit_part then field:reveal_caret() else field:record_change() end
	self.changes:record_change("shown")
end

-- Adds texts and entries after the existing ones, and selects them. In the entries, text 1 is the first text of the whole set.
function EditReview:add_entries(texts, entries)
	--: is(texts, List(edit_sets.EditedText)); is(entries, List(edit_sets.EditEntry))
	--: returns()
	local edit_set = self.edit_set
	for _, text in ipairs(texts) do edit_set.texts[#edit_set.texts + 1] = text end
	for _, entry in ipairs(entries) do
		edit_set.entries[#edit_set.entries + 1] = entry
		self.selected_entries[#edit_set.entries] = true
	end
	index_rows(self)
	self.changes:record_change("rows")
	self.changes:record_change("chosen")
	if not self.preview_field then self:select_row(self.row_keys[2] or self.row_keys[1]) end
end

-- Must be called when the replacements or labels of existing entries have changed. Other changes of the edit set aren't supported.
function EditReview:refresh()
	--: returns()
	self:update_preview(nil)
	self.changes:record_change("rows")
	self.changes:record_change("chosen")
end

-- Shows the same proposal for texts that have changed. The arguments are the results of edit_set.moved().
function EditReview:replace_edit_set(new_edit_set, removed_entry_indices)
	--: is(new_edit_set, edit_sets.EditSet); is(removed_entry_indices, List(Number))
	--: returns()
	local is_removed, selected_entries, index = {}, {}, 0 --: is(is_removed, Set(Number)); is(selected_entries, edit_sets.SelectedEntryIndices)
	for _, removed_entry_index in ipairs(removed_entry_indices) do is_removed[removed_entry_index] = true end
	for i in ipairs(self.edit_set.entries) do
		if not is_removed[i] then
			index = index + 1
			if self.selected_entries[i] then selected_entries[index] = true end
		end
	end
	self.edit_set, self.selected_entries = new_edit_set, selected_entries
	index_rows(self)
	local previewed_text_index = self.previewed_text_index
	self:close()
	self.previewed_text_index = nil
	self:select_row(previewed_text_index and self.row_index_by_key[("text %d"):format(previewed_text_index)] and ("text %d"):format(previewed_text_index) or self.row_keys[1])
	self.changes:record_change("rows")
	self.changes:record_change("chosen")
end

-- Returns a text such as "3 of 5 changes in 2 files".
function EditReview:get_status_text()
	--: returns(String)
	self.changes:record_read("chosen")
	self.changes:record_read("rows")
	self.changes:record_read("proposes")
	local entry_count, total_count, text_count, is_counted = 0, #self.edit_set.entries, 0, {} --: is(is_counted, Set(Number))
	for i, entry in ipairs(self.edit_set.entries) do
		if self.selected_entries[i] or not self.is_proposal then
			entry_count = entry_count + 1
			for _, edit_part in ipairs(entry.edit_parts) do
				if not is_counted[edit_part.text] then is_counted[edit_part.text], text_count = true, text_count + 1 end
			end
		end
	end
	if not self.is_proposal then return ("%s in %s"):format(entry_count == 1 and "1 match" or entry_count .. " matches", text_count == 1 and "1 file" or text_count .. " files") end
	if entry_count == 0 then return "No changes selected" end
	return ("%s in %s"):format(entry_count == total_count and (total_count == 1 and "1 change" or total_count .. " changes") or ("%d of %d changes"):format(entry_count, total_count), text_count == 1 and "1 file" or text_count .. " files")
end

-- Returns why the selected entries can't be applied, or nil.
function EditReview:find_error_message()
	--: returns(Optional(String))
	self.changes:record_read("shown")
	return self.error_message
end

function EditReview:create_preview_element()
	--: returns(page_description.PageElement)
	self.changes:record_read("shown")
	local field, index = self.preview_field, self.previewed_text_index
	local text = index and self.edit_set.texts[index]
	if not field or not index or not text then return { discriminator = "text", key = "none", text = "No changes" } end
	local code = self.options.get_code_options(index)
	return { discriminator = "field", key = ("preview %d"):format(index), accessible_name = self.options.get_text_name(text.address), text_field = field, font_family = code and "fixed" or nil, should_indent_wrapped_lines = code ~= nil, has_line_numbers = code ~= nil }
end

-- Returns the sidebar for the page, or nil if there are no edits. row_style_rule: that of the rows, nil for the rule of the page.
function EditReview:create_side_panel(row_style_rule)
	--: is(row_style_rule, Optional(style_sheets.StyleRule))
	--: returns(Optional(page_description.GroupElement))
	self.changes:record_read("shown")
	if not self.preview_field then return nil end
	local child_elements, list_box, row = {}, self.list, self.row --: is(child_elements, List(page_description.PageElement))
	if list_box and row then child_elements[1] = { discriminator = "table", key = "list", accessible_name = self.edit_set.title, columns = { { name = "Change" } }, item_source = list_box.list_options.item_source, create_row_cells = row, row_style_rule = row_style_rule, list_box = list_box } end
	return { discriminator = "group", key = "changes", accessible_name = self.edit_set.title, children = child_elements }
end

-- Releases what the preview uses. select_row() creates it again.
function EditReview:close()
	--: returns()
	local field = self.preview_field
	if field then
		field:compare_with(nil, nil, nil)
		field:set_highlighting_session(nil)
	end
	self.preview_field = nil
end

M.format_changed_line = format_changed_line

return M
