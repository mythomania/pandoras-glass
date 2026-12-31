-- Searching within the displayed content, with Ctrl+F: the search bar, as things of a page (ui.page_description), and its keyboard behavior. The content implements the search itself (Searched), so all of it is
-- searched, whether visible or not. This is different from filtering, which hides items, and from searching a store.
--
--   search.new(kept) -> Search. ui.window_renderer has one per window, for the documents in it
--   search:open(name, searched, mode): shows the bar next to the thing with this name. If it's already open, selects the text in it. mode: "find"; "replace" and "line" only with searched.editing
--   search:close(): returns the focus to where it was
--   search.searched: what is being searched, or nil. search:bar(sheet) -> the bar, or nil. It uses the rules "search_bar" (around a row), "search_field", "search_button", "search_check" and "search_note" of the sheet, if it has them
--   Keys, as in most browsers and editors: Enter, F3 and Ctrl+G go to the next match, Shift+F3 and Ctrl+Shift+G to the previous one, and Escape closes the bar
--
--   Searched: find(text): marks all matches, and goes to the first one after the position where the search started; "": removes the marks. go(by): moves by this many matches, wrapping around
--     state() -> State: count; at: the index of the current match, nil if none is current; is_done: whether the search is complete; said: the text of the current match, for screen readers
--   Callers of state() inside changes.reading are notified when it changes. After the content changes, it describes the new content, without moving to another match
--
-- Web pages don't use this: a document's complete text is in its frame, so the browser's search finds it.
local change_tracking = require("object_store.change_tracking")
local text_fields = require("ui.text_field")
local persistent_state = require("ui.persistent_state")
local style_sheets = require("ui.style_sheets")
local page_description = require("ui.page_description")

local M = {}

-- wrong: why the text can't be searched for, such as a mistake in a regular expression
--: SearchState = {
--:   match_count = Number, current_match_index = Optional(Number), is_complete = Boolean, current_match_text = String, error_message = Optional(String),
--: }
-- options: whether each check is on, by "case", "word" and "pattern"
-- What only a text has that can be edited. begins(): the search starts at the caret. leaves() -> a function that goes back to where the caret is now. selected(): what is selected, if it can be searched for
-- replace(by): replaces the current match and goes to the next. replace_all(by) -> how many. go_to_line(text) -> whether it is one: "12", or with a column "12:5"
--: EditableContent = { is_option_enabled = Map(String, Boolean), set_option = Function({ String, Boolean }, {}), start_at_caret = Function({}, {}), create_caret_restorer = Function({}, { Function({}, {}) }), get_selected_text = Function({}, { Optional(String) }),
--:   can_replace = Function({}, { Boolean }), replace_current_match = Function({ String }, {}), replace_all = Function({ String }, { Number }), go_to_line = Function({ String }, { Boolean }), count_lines = Function({}, { Number }) }
--: SearchableContent = {
--:   set_search_text = Function({ String }, {}), move_by_matches = Function({ Number }, {}), get_state = Function({}, { SearchState }),
--:   editable_content = Optional(EditableContent),
--: }

local Search = {}
Search.__index = Search

local DEFAULT_STYLE_SHEET = style_sheets.create_style_sheet({ search = { layout = { discriminator = "across", gap_rem = 0.5 } }, rows = { layout = { discriminator = "down", gap_rem = 0.25 } } })
local SEARCH_OPTIONS = { { id = "case", text = "Match case" }, { id = "word", text = "Whole words" }, { id = "pattern", text = "Regular expression" } }

function M.new(kept)
	--: is(kept, persistent_state.UiState)
	--: returns(Search)
	local self = setmetatable({ ui_state = kept, changes = change_tracking.new(), content_name = "", searchable_content = nil, previous_focus_path = nil, mode = "find", restore_caret = nil, replacement_message = "" }, Search)
	--: is(self.searchable_content, Optional(SearchableContent)); is(self.previous_focus_path, Optional(String)); is(self.restore_caret, Optional(Function({}, {})))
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

function Search:open(name, searched, mode)
	--: is(name, String); is(searched, SearchableContent); is(mode, Optional(String))
	--: returns()
	local before, was, field, editing = self.searchable_content, self.mode, get_search_field(self), searched.editable_content
	local wanted = editing and mode or "find"
	self.content_name, self.mode, self.replacement_message = name, wanted, ""
	if before ~= searched then
		if before then before.set_search_text("") else self.previous_focus_path = self.ui_state:get_interaction_state().focused_path end
		self.searchable_content = searched
	end
	self.changes:record_change("")
	if editing and wanted == "line" then
		if before == searched then searched.set_search_text("") end
		self.restore_caret = editing.create_caret_restorer()
		local line = get_line_field(self)
		line.edited_text:set_text("")
		line:record_change()
		line:request_focus()
		return
	end
	local is_new = before ~= searched or was == "line"
	if editing and is_new then editing.start_at_caret() end
	-- Where somebody has selected something that isn't a match that the bar went to, that is what to look for.
	local selected = editing and (is_new or searched.get_state().current_match_index == nil) and editing.get_selected_text() or nil
	if selected and selected ~= field:get_text() then
		field.edited_text:set_text(selected)
		field:record_change()
	elseif is_new then searched.set_search_text(field:get_text()) end
	field.edited_text:select_all()
	field:request_focus()
end

function Search:close()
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
	local count, at = state.match_count, state.current_match_index
	local wrong = state.error_message
	if wrong then return wrong end
	if count == 0 then return state.is_complete and "No results" or "Searching…" end
	local all = ("%d"):format(count) .. (state.is_complete and "" or "+")
	if not at then return all .. " found" end
	return ("%d of "):format(at) .. all .. (state.current_match_text ~= "" and ": " .. state.current_match_text or "")
end

local function create_line_bar(self, editing, own)
	--: is(self, Search); is(editing, EditableContent); is(own, style_sheets.StyleSheet)
	--: returns(page_description.GroupElement)
	local line = get_line_field(self)
	line:get_edit_revision()
	return { discriminator = "group", key = "\0line", accessible_name = "Go to line in " .. self.content_name, style_rule = own.search_bar or DEFAULT_STYLE_SHEET.search, children = {
		{ discriminator = "field", key = "text", style_rule = own.search_field, accessible_name = "Line number", text_field = line, on_editing_ended = function(how)
			--: is(how, String)
			if how == "escape" then
				local returns = self.restore_caret
				if returns then returns() end
			end
			if how ~= "left" then self:close() end
		end },
		{ discriminator = "text", key = "lines", style_rule = own.search_note, text = ("1–%d"):format(editing.count_lines()) },
		{ discriminator = "button", key = "close", style_rule = own.search_button, text = "Close", shortcuts = { "escape" }, press = function() self:close() end },
	} }
end

function Search:create_search_bar(own)
	--: is(own, style_sheets.StyleSheet)
	--: returns(Optional(page_description.GroupElement))
	self.changes:read("")
	local searched = self.searchable_content
	if not searched then return nil end
	local field = get_search_field(self)
	field:get_edit_revision()
	local text, none, editing = field:get_text(), false, searched.editable_content
	if editing and self.mode == "line" then return create_line_bar(self, editing, own) end
	local state = searched.get_state()
	none = state.match_count == 0
	local find = { discriminator = "group", key = "\0search", accessible_name = "Find in " .. self.content_name, style_rule = own.search_bar or DEFAULT_STYLE_SHEET.search, children = {
		{ discriminator = "field", key = "text", style_rule = own.search_field, accessible_name = "Find in " .. self.content_name, text_field = field, is_search_field = true, on_editing_ended = function(how)
			--: is(how, String)
			if how == "enter" then searched.move_by_matches(1) elseif how == "escape" then self:close() end
		end },
		{ discriminator = "button", key = "back", style_rule = own.search_button, text = "Previous", is_disabled = none, shortcuts = { "shift+f3", "ctrl+shift+g" }, press = function() searched.move_by_matches(-1) end },
		{ discriminator = "button", key = "on", style_rule = own.search_button, text = "Next", is_disabled = none, shortcuts = { "f3", "ctrl+g" }, press = function() searched.move_by_matches(1) end },
		{ discriminator = "button", key = "close", style_rule = own.search_button, text = "Close", shortcuts = { "escape" }, press = function() self:close() end },
		{ discriminator = "text", key = "found", style_rule = own.search_note, text = self.replacement_message ~= "" and self.replacement_message or text ~= "" and format_status(state) or "", live_region_politeness = "status" },
	} } --: is(find, page_description.GroupElement)
	if not editing then return find end
	local rows, options = { find }, {} --: is(rows, List(page_description.PageElement)); is(options, List(page_description.PageElement))
	if self.mode == "replace" and editing.can_replace() then
		local by = get_replacement_field(self)
		local function replace_all()
			local count = editing.replace_all(by:get_text())
			self.replacement_message = count == 1 and "Replaced 1 match" or ("Replaced %d matches"):format(count)
			self.changes:record_change("")
		end
		rows[2] = { discriminator = "group", key = "replace", style_rule = own.search_bar or DEFAULT_STYLE_SHEET.search, children = {
			{ discriminator = "field", key = "by", style_rule = own.search_field, accessible_name = "Replace with", text_field = by, on_editing_ended = function(how)
				--: is(how, String)
				if how == "enter" then editing.replace_current_match(by:get_text()) elseif how == "escape" then self:close() end
			end },
			{ discriminator = "button", key = "one", style_rule = own.search_button, text = "Replace", is_disabled = none, press = function() editing.replace_current_match(by:get_text()) end },
			{ discriminator = "button", key = "all", style_rule = own.search_button, text = "Replace all", is_disabled = none or not state.is_complete, shortcuts = { "ctrl+alt+enter" }, press = replace_all },
		} }
	end
	for i, one in ipairs(SEARCH_OPTIONS) do
		options[i] = { discriminator = "check", key = one.id, style_rule = own.search_check, text = one.text, checked_state = editing.is_option_enabled[one.id] and "true" or "false", set_checked = function(so) editing.set_option(one.id, so) end }
	end
	if self.mode ~= "replace" and editing.can_replace() then
		options[#options + 1] = { discriminator = "button", key = "replace", style_rule = own.search_button, text = "Replace…", shortcuts = { "ctrl+h" }, press = function() self:open(self.content_name, searched, "replace") end }
	end
	rows[#rows + 1] = { discriminator = "group", key = "options", style_rule = DEFAULT_STYLE_SHEET.search, children = options }
	return { discriminator = "group", key = "\0searches", style_rule = DEFAULT_STYLE_SHEET.rows, children = rows }
end

M.Search = Search

return M
