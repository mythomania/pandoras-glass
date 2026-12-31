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
local changes = require("object_store.change_tracking")
local fields = require("ui.text_field")
local keeping = require("ui.persistent_state")
local looks = require("ui.style_sheets")
local things = require("ui.page_description")

local M = {}

-- wrong: why the text can't be searched for, such as a mistake in a regular expression
--: State = {
--:   count = Number, current_match_index = Optional(Number), is_complete = Boolean, current_match_text = String, wrong = Optional(String),
--: }
-- options: whether each check is on, by "case", "word" and "pattern"
-- What only a text has that can be edited. begins(): the search starts at the caret. leaves() -> a function that goes back to where the caret is now. selected(): what is selected, if it can be searched for
-- replace(by): replaces the current match and goes to the next. replace_all(by) -> how many. go_to_line(text) -> whether it is one: "12", or with a column "12:5"
--: Editing = { options = Map(String, Boolean), check = Function({ String, Boolean }, {}), begins = Function({}, {}), leaves = Function({}, { Function({}, {}) }), selected = Function({}, { Optional(String) }),
--:   can_replace = Function({}, { Boolean }), replace = Function({ String }, {}), replace_all = Function({ String }, { Number }), go_to_line = Function({ String }, { Boolean }), count_lines = Function({}, { Number }) }
--: Searched = {
--:   set_search_text = Function({ String }, {}), move_by_matches = Function({ Number }, {}), state = Function({}, { State }),
--:   editing = Optional(Editing),
--: }

local Search = {}
Search.__index = Search

local LOOK = looks.sheet({ search = { layout = { discriminator = "across", gap_rem = 0.5 } }, rows = { layout = { discriminator = "down", gap_rem = 0.25 } } })
local CHECKS = { { id = "case", text = "Match case" }, { id = "word", text = "Whole words" }, { id = "pattern", text = "Regular expression" } }

function M.new(kept)
	--: is(kept, keeping.UiState)
	--: returns(Search)
	local self = setmetatable({ kept = kept, changes = changes.new(), name = "", searched = nil, back = nil, mode = "find", returns = nil, said = "" }, Search)
	--: is(self.searched, Optional(Searched)); is(self.back, Optional(String)); is(self.returns, Optional(Function({}, {})))
	return self
end

local function clock() return 0 end

local function field_of(self)
	--: is(self, Search)
	local options = { now_ms = clock, on_text_changed = function(text)
		local searched = self.searched
		if searched then
			self.said = ""
			searched.set_search_text(text())
		end
	end }
	--: is(options, fields.Options)
	return self.kept:get_text_field("\0search", options)
end

local function replacement_of(self)
	--: is(self, Search)
	local options = { now_ms = clock } --: is(options, fields.Options)
	return self.kept:get_text_field("\0replace", options)
end

local function line_of(self)
	--: is(self, Search)
	local options = { now_ms = clock, on_text_changed = function(text)
		local editing = self.searched and self.searched.editing
		if editing and self.mode == "line" and text() ~= "" then editing.go_to_line(text()) end
	end } --: is(options, fields.Options)
	return self.kept:get_text_field("\0line", options)
end

function Search:open(name, searched, mode)
	--: is(name, String); is(searched, Searched); is(mode, Optional(String))
	--: returns()
	local before, was, field, editing = self.searched, self.mode, field_of(self), searched.editing
	local wanted = editing and mode or "find"
	self.name, self.mode, self.said = name, wanted, ""
	if before ~= searched then
		if before then before.set_search_text("") else self.back = self.kept:get_interaction_state().focused_path end
		self.searched = searched
	end
	self.changes:record_change("")
	if editing and wanted == "line" then
		if before == searched then searched.set_search_text("") end
		self.returns = editing.leaves()
		local line = line_of(self)
		line.edited_text:set_text("")
		line:touched()
		line:ask()
		return
	end
	local is_new = before ~= searched or was == "line"
	if editing and is_new then editing.begins() end
	-- Where somebody has selected something that isn't a match that the bar went to, that is what to look for.
	local selected = editing and (is_new or searched.state().current_match_index == nil) and editing.selected() or nil
	if selected and selected ~= field:text() then
		field.edited_text:set_text(selected)
		field:touched()
	elseif is_new then searched.set_search_text(field:text()) end
	field.edited_text:select_all()
	field:ask()
end

function Search:close()
	local searched = self.searched
	if not searched then return end
	self.searched, self.returns = nil, nil
	searched.set_search_text("")
	local back = self.back
	if back then self.kept:get_interaction_state():request_focus(back) end
	self.changes:record_change("")
end

local function words(state)
	--: is(state, State)
	--: returns(String)
	local count, at = state.count, state.current_match_index
	local wrong = state.wrong
	if wrong then return wrong end
	if count == 0 then return state.is_complete and "No results" or "Searching…" end
	local all = ("%d"):format(count) .. (state.is_complete and "" or "+")
	if not at then return all .. " found" end
	return ("%d of "):format(at) .. all .. (state.current_match_text ~= "" and ": " .. state.current_match_text or "")
end

local function line_bar(self, editing, own)
	--: is(self, Search); is(editing, Editing); is(own, looks.Sheet)
	--: returns(things.Group)
	local line = line_of(self)
	line:get_edit_revision()
	return { discriminator = "group", key = "\0line", label = "Go to line in " .. self.name, style_rule = own.search_bar or LOOK.search, children = {
		{ discriminator = "field", key = "text", style_rule = own.search_field, label = "Line number", field = line, on_editing_ended = function(how)
			--: is(how, String)
			if how == "escape" then
				local returns = self.returns
				if returns then returns() end
			end
			if how ~= "left" then self:close() end
		end },
		{ discriminator = "text", key = "lines", style_rule = own.search_note, text = ("1–%d"):format(editing.count_lines()) },
		{ discriminator = "button", key = "close", style_rule = own.search_button, text = "Close", keys = { "escape" }, press = function() self:close() end },
	} }
end

function Search:bar(own)
	--: is(own, looks.Sheet)
	--: returns(Optional(things.Group))
	self.changes:read("")
	local searched = self.searched
	if not searched then return nil end
	local field = field_of(self)
	field:get_edit_revision()
	local text, none, editing = field:text(), false, searched.editing
	if editing and self.mode == "line" then return line_bar(self, editing, own) end
	local state = searched.state()
	none = state.count == 0
	local find = { discriminator = "group", key = "\0search", label = "Find in " .. self.name, style_rule = own.search_bar or LOOK.search, children = {
		{ discriminator = "field", key = "text", style_rule = own.search_field, label = "Find in " .. self.name, field = field, search = true, on_editing_ended = function(how)
			--: is(how, String)
			if how == "enter" then searched.move_by_matches(1) elseif how == "escape" then self:close() end
		end },
		{ discriminator = "button", key = "back", style_rule = own.search_button, text = "Previous", is_disabled = none, keys = { "shift+f3", "ctrl+shift+g" }, press = function() searched.move_by_matches(-1) end },
		{ discriminator = "button", key = "on", style_rule = own.search_button, text = "Next", is_disabled = none, keys = { "f3", "ctrl+g" }, press = function() searched.move_by_matches(1) end },
		{ discriminator = "button", key = "close", style_rule = own.search_button, text = "Close", keys = { "escape" }, press = function() self:close() end },
		{ discriminator = "text", key = "found", style_rule = own.search_note, text = self.said ~= "" and self.said or text ~= "" and words(state) or "", live = "status" },
	} } --: is(find, things.Group)
	if not editing then return find end
	local rows, options = { find }, {} --: is(rows, List(things.PageElement)); is(options, List(things.PageElement))
	if self.mode == "replace" and editing.can_replace() then
		local by = replacement_of(self)
		local function replace_all()
			local count = editing.replace_all(by:text())
			self.said = count == 1 and "Replaced 1 match" or ("Replaced %d matches"):format(count)
			self.changes:record_change("")
		end
		rows[2] = { discriminator = "group", key = "replace", style_rule = own.search_bar or LOOK.search, children = {
			{ discriminator = "field", key = "by", style_rule = own.search_field, label = "Replace with", field = by, on_editing_ended = function(how)
				--: is(how, String)
				if how == "enter" then editing.replace(by:text()) elseif how == "escape" then self:close() end
			end },
			{ discriminator = "button", key = "one", style_rule = own.search_button, text = "Replace", is_disabled = none, press = function() editing.replace(by:text()) end },
			{ discriminator = "button", key = "all", style_rule = own.search_button, text = "Replace all", is_disabled = none or not state.is_complete, keys = { "ctrl+alt+enter" }, press = replace_all },
		} }
	end
	for i, one in ipairs(CHECKS) do
		options[i] = { discriminator = "check", key = one.id, style_rule = own.search_check, text = one.text, checked_state = editing.options[one.id] and "true" or "false", set = function(so) editing.check(one.id, so) end }
	end
	if self.mode ~= "replace" and editing.can_replace() then
		options[#options + 1] = { discriminator = "button", key = "replace", style_rule = own.search_button, text = "Replace…", keys = { "ctrl+h" }, press = function() self:open(self.name, searched, "replace") end }
	end
	rows[#rows + 1] = { discriminator = "group", key = "options", style_rule = LOOK.search, children = options }
	return { discriminator = "group", key = "\0searches", style_rule = LOOK.rows, children = rows }
end

M.Search = Search

return M
