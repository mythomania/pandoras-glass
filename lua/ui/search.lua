-- Search in the displayed content with Ctrl+F: the search bar as page elements (ui.page_description), and its keys. The content itself
-- implements the search (SearchableContent), so that all of it is searched and not only the visible part. This is neither filtering, which
-- hides items, nor searching for files. ui.window_renderer has one search for all documents of a window.
--
-- As in most browsers and editors, Enter, F3 and Ctrl+G go to the next match, Shift+F3 and Ctrl+Shift+G to the previous one, and Escape
-- closes the bar.
--
-- Pages don't use this module. The whole text of a document is in its frame, so the search of the browser finds it.
local change_tracking = require("object_store.change_tracking")
local text_fields = require("ui.text_field")
local persistent_state = require("ui.persistent_state")
local style_sheets = require("ui.style_sheets")
local page_description = require("ui.page_description")

local M = {}

-- current_match_index: nil if no match is the current one. is_complete: the whole content has been searched. current_match_text: for screen
-- readers. error_message: why this text can't be searched for, such as an error in a regular expression.
--: SearchState = {
--:   match_count = Number, current_match_index = Optional(Number), is_complete = Boolean, current_match_text = String, error_message = Optional(String),
--: }
-- Only for text that can be edited.
-- is_option_enabled: by "case", "word" and "pattern". start_at_caret: search from the caret on. create_caret_restorer: returns a function
-- that moves the caret back to its current position. get_selected_text: returns nil if the selection can't be searched for.
-- replace_current_match(text): replaces it and goes to the next one. replace_all(text): returns the number of replacements.
-- go_to_line(text): returns whether the text is a line number, such as "12", or "12:5" with a column.
local EditableContent = {} --: is_interface(EditableContent)
EditableContent.is_option_enabled = {} --: is_interface_field(EditableContent.is_option_enabled, Map(String, Boolean))
function EditableContent.set_option(option_name, is_enabled)
	--: is(option_name, String); is(is_enabled, Boolean)
	--: returns()
end
function EditableContent.start_at_caret()
	--: returns()
end
function EditableContent.create_caret_restorer()
	--: returns(Function({}, {}))
end
function EditableContent.get_selected_text()
	--: returns(Optional(String))
end
function EditableContent.can_replace()
	--: returns(Boolean)
end
function EditableContent.replace_current_match(replacement_text)
	--: is(replacement_text, String)
	--: returns()
end
function EditableContent.replace_all(replacement_text)
	--: is(replacement_text, String)
	--: returns(Number)
end
function EditableContent.go_to_line(line_text)
	--: is(line_text, String)
	--: returns(Boolean)
end
function EditableContent.count_lines()
	--: returns(Number)
end
-- set_search_text(text): marks all matches and goes to the first one after the position where the search started. "" removes the marks.
-- move_by_matches(count): wraps around at the ends.
-- get_state: code that reads the state is notified of changes (object_store.change_tracking). After a change of the content, the state is
-- that of the new content, without going to another match.
local SearchableContent = {} --: is_interface(SearchableContent)
function SearchableContent.set_search_text(search_text)
	--: is(search_text, String)
	--: returns()
end
function SearchableContent.move_by_matches(match_count)
	--: is(match_count, Number)
	--: returns()
end
function SearchableContent.get_state()
	--: returns(SearchState)
end
SearchableContent.editable_content = {} --: is_interface_field(SearchableContent.editable_content, Optional(EditableContent))

local Search = {}
Search.__index = Search

local DEFAULT_STYLE_SHEET = style_sheets.create_style_sheet({ search = { layout = { discriminator = "across", gap_rem = 0.5 } }, rows = { layout = { discriminator = "down", gap_rem = 0.25 } } })
local SEARCH_OPTIONS = { { id = "case", text = "Match case" }, { id = "word", text = "Whole words" }, { id = "pattern", text = "Regular expression" } }

function M.new(ui_state)
	--: is(ui_state, persistent_state.UiState)
	--: returns(Search)
	local self = setmetatable({ ui_state = ui_state, changes = change_tracking.create_change_log(), content_name = "", searchable_content = nil, previous_focus_path = nil, mode = "find", restore_caret = nil, replacement_message = "" }, Search)
	--: is(self.searchable_content, Optional(SearchableContent)); is(self.mode, text_fields.SearchMode); is(self.previous_focus_path, Optional(String)); is(self.restore_caret, Optional(Function({}, {})))
	return self
end

local function return_zero() return 0 end

local function get_search_field(self)
	--: is(self, Search)
	local options = { now_ms = return_zero, on_text_changed = function(text)
		local searched = self.searchable_content
		if searched then
			self.replacement_message = ""
			searched.set_search_text(text())
		end
	end }
	--: is(options, text_fields.TextFieldOptions)
	return self.ui_state:get_text_field("\0search", options)
end

local function get_replacement_field(self)
	--: is(self, Search)
	local options = { now_ms = return_zero } --: is(options, text_fields.TextFieldOptions)
	return self.ui_state:get_text_field("\0replace", options)
end

local function get_line_field(self)
	--: is(self, Search)
	local options = { now_ms = return_zero, on_text_changed = function(text)
		local editing = self.searchable_content and self.searchable_content.editable_content
		if editing and self.mode == "line" and text() ~= "" then editing.go_to_line(text()) end
	end } --: is(options, text_fields.TextFieldOptions)
	return self.ui_state:get_text_field("\0line", options)
end

-- Shows the search bar for the content with this name. If it's already open, selects its text. "replace" and "line" require
-- editable_content. Without it, the mode is "find".
function Search:open(name, searched, mode)
	--: is(name, String); is(searched, SearchableContent); is(mode, text_fields.SearchMode)
	--: returns()
	local previous_content, previous_mode, field, editing = self.searchable_content, self.mode, get_search_field(self), searched.editable_content
	local wanted = editing and mode or "find" --: is(wanted, text_fields.SearchMode)
	self.content_name, self.mode, self.replacement_message = name, wanted, ""
	if previous_content ~= searched then
		if previous_content then previous_content.set_search_text("") else self.previous_focus_path = self.ui_state:get_interaction_state().focused_path end
		self.searchable_content = searched
	end
	self.changes:record_change("")
	if editing and wanted == "line" then
		if previous_content == searched then searched.set_search_text("") end
		self.restore_caret = editing.create_caret_restorer()
		local line = get_line_field(self)
		line.edited_text:set_text("")
		line:record_change()
		line:request_focus()
		return
	end
	local is_new = previous_content ~= searched or previous_mode == "line"
	if editing and is_new then editing.start_at_caret() end
	-- If the user has selected something other than a match that the search went to, search for that.
	local selected = editing and (is_new or searched.get_state().current_match_index == nil) and editing.get_selected_text() or nil
	if selected and selected ~= field:get_text() then
		field.edited_text:set_text(selected)
		field:record_change()
	elseif is_new then searched.set_search_text(field:get_text()) end
	field.edited_text:select_all()
	field:request_focus()
end

-- Closes the bar and moves the focus back to where it was.
function Search:close()
	--: returns()
	local searched = self.searchable_content
	if not searched then return end
	self.searchable_content, self.restore_caret = nil, nil
	searched.set_search_text("")
	local back = self.previous_focus_path
	if back then self.ui_state:get_interaction_state():request_focus(back) end
	self.changes:record_change("")
end

local function format_status(state)
	--: is(state, SearchState)
	--: returns(String)
	local count, current_match_index = state.match_count, state.current_match_index
	local wrong = state.error_message
	if wrong then return wrong end
	if count == 0 then return state.is_complete and "No results" or "Searching…" end
	local count_text = ("%d"):format(count) .. (state.is_complete and "" or "+")
	if not current_match_index then return count_text .. " found" end
	return ("%d of "):format(current_match_index) .. count_text .. (state.current_match_text ~= "" and ": " .. state.current_match_text or "")
end

local function create_line_bar(self, editing, style_sheet)
	--: is(self, Search); is(editing, EditableContent); is(style_sheet, style_sheets.StyleSheet)
	--: returns(page_description.GroupElement)
	local line = get_line_field(self)
	line:get_edit_revision()
	return { discriminator = "group", key = "\0line", accessible_name = "Go to line in " .. self.content_name, style_rule = style_sheet.search_bar or DEFAULT_STYLE_SHEET.search, children = {
		{ discriminator = "field", key = "text", style_rule = style_sheet.search_field, accessible_name = "Line number", text_field = line, on_editing_ended = function(end_reason)
			--: is(end_reason, String)
			if end_reason == "escape" then
				local returns = self.restore_caret
				if returns then returns() end
			end
			if end_reason ~= "left" then self:close() end
		end },
		{ discriminator = "text", key = "lines", style_rule = style_sheet.search_note, text = ("1–%d"):format(editing.count_lines()) },
		{ discriminator = "button", key = "close", style_rule = style_sheet.search_button, text = "Close", shortcuts = { "escape" }, press = function() self:close() end },
	} }
end

-- Returns the search bar, or nil if nothing is being searched. Uses the rules "search_bar" (for each row), "search_field", "search_button",
-- "search_check" and "search_note" of the style sheet if they exist.
function Search:create_search_bar(style_sheet)
	--: is(style_sheet, style_sheets.StyleSheet)
	--: returns(Optional(page_description.GroupElement))
	self.changes:record_read("")
	local searched = self.searchable_content
	if not searched then return nil end
	local field = get_search_field(self)
	field:get_edit_revision()
	local text, has_no_matches, editing = field:get_text(), false, searched.editable_content
	if editing and self.mode == "line" then return create_line_bar(self, editing, style_sheet) end
	local state = searched.get_state()
	has_no_matches = state.match_count == 0
	local find = { discriminator = "group", key = "\0search", accessible_name = "Find in " .. self.content_name, style_rule = style_sheet.search_bar or DEFAULT_STYLE_SHEET.search, children = {
		{ discriminator = "field", key = "text", style_rule = style_sheet.search_field, accessible_name = "Find in " .. self.content_name, text_field = field, is_search_field = true, on_editing_ended = function(end_reason)
			--: is(end_reason, String)
			if end_reason == "enter" then searched.move_by_matches(1) elseif end_reason == "escape" then self:close() end
		end },
		{ discriminator = "button", key = "back", style_rule = style_sheet.search_button, text = "Previous", is_disabled = has_no_matches, shortcuts = { "shift+f3", "ctrl+shift+g" }, press = function() searched.move_by_matches(-1) end },
		{ discriminator = "button", key = "on", style_rule = style_sheet.search_button, text = "Next", is_disabled = has_no_matches, shortcuts = { "f3", "ctrl+g" }, press = function() searched.move_by_matches(1) end },
		{ discriminator = "button", key = "close", style_rule = style_sheet.search_button, text = "Close", shortcuts = { "escape" }, press = function() self:close() end },
		{ discriminator = "text", key = "found", style_rule = style_sheet.search_note, text = self.replacement_message ~= "" and self.replacement_message or text ~= "" and format_status(state) or "", live_region_politeness = "status" },
	} } --: is(find, page_description.GroupElement)
	if not editing then return find end
	local rows, options = { find }, {} --: is(rows, List(page_description.PageElement)); is(options, List(page_description.PageElement))
	if self.mode == "replace" and editing.can_replace() then
		local replacement_field = get_replacement_field(self)
		local function replace_all()
			local count = editing.replace_all(replacement_field:get_text())
			self.replacement_message = count == 1 and "Replaced 1 match" or ("Replaced %d matches"):format(count)
			self.changes:record_change("")
		end
		rows[2] = { discriminator = "group", key = "replace", style_rule = style_sheet.search_bar or DEFAULT_STYLE_SHEET.search, children = {
			{ discriminator = "field", key = "by", style_rule = style_sheet.search_field, accessible_name = "Replace with", text_field = replacement_field, on_editing_ended = function(end_reason)
				--: is(end_reason, String)
				if end_reason == "enter" then editing.replace_current_match(replacement_field:get_text()) elseif end_reason == "escape" then self:close() end
			end },
			{ discriminator = "button", key = "one", style_rule = style_sheet.search_button, text = "Replace", is_disabled = has_no_matches, press = function() editing.replace_current_match(replacement_field:get_text()) end },
			{ discriminator = "button", key = "all", style_rule = style_sheet.search_button, text = "Replace all", is_disabled = has_no_matches or not state.is_complete, shortcuts = { "ctrl+alt+enter" }, press = replace_all },
		} }
	end
	for i, search_option in ipairs(SEARCH_OPTIONS) do
		options[i] = { discriminator = "check", key = search_option.id, style_rule = style_sheet.search_check, text = search_option.text, checked_state = editing.is_option_enabled[search_option.id] and "true" or "false", set_checked = function(is_enabled) editing.set_option(search_option.id, is_enabled) end }
	end
	if self.mode ~= "replace" and editing.can_replace() then
		options[#options + 1] = { discriminator = "button", key = "replace", style_rule = style_sheet.search_button, text = "Replace…", shortcuts = { "ctrl+h" }, press = function() self:open(self.content_name, searched, "replace") end }
	end
	rows[#rows + 1] = { discriminator = "group", key = "options", style_rule = DEFAULT_STYLE_SHEET.search, children = options }
	return { discriminator = "group", key = "\0searches", style_rule = DEFAULT_STYLE_SHEET.rows, children = rows }
end

M.Search = Search

M.EditableContent = EditableContent
M.SearchableContent = SearchableContent

return M
