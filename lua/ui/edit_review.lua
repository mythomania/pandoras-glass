-- Edits that are proposed for one or several texts (text.edit_set), looked at before they are made: a list of them by text, each with a checkbox, and the text of the selected one as it would become, compared with
-- what it is now. As parts of a page, which its owner puts together. Nothing is changed here: applying is up to the owner.
--
--   edit_review.new(options) -> own. options:
--     set; now_ms; kept: from ui.persistent_state
--     name(address) -> how a text is called in the list
--     colors(index, read) -> the text that read() returns in a writing.syntax_highlighter, as the text of that index in the set; or nil
--     code(index) -> what its lines are written with (fields.Code), or nil if it isn't code
--     open(entry): Enter or a double press on the row of that entry; nil: nothing
--   own:active() -> the entry whose row is active, or nil
--     proposes: false: only the places are shown, without checkboxes, and in the text as it is. nil: true
--   own:propose(so): changes that. own.set; own:chosen() -> which entries are chosen (edit_set.Chosen); at first all of them
--   own:choose(entries, so): the entries of these indices are chosen from now on, or not
--   own:show(row): selects a row of the list, by its key
--   own:replace(set, left_out): the same proposal for texts that have changed, as edit_set.moved returns it
--   own:add(texts, entries): more of them, after those that are there, which stay as they are. In the entries, 1 is the first of all texts of the set. They're chosen
--   own:changed(): the replacements or labels of entries of own.set were changed, and nothing else
--   own:status() -> such as "3 of 5 changes in 2 files"; own:trouble() -> why what is chosen can't be applied, or nil
--   own:main(), own:side() -> for things.Page; own:side(row_look): row_look: of the rows of the list (things.Table); nil if there are no edits, as a page has nothing beside a main that is only a line
--   own:close()
--   edit_review.line(content, from, to, replacement) -> how the line with these bytes is called if they become that
-- The page's look needs a rule "box", since without one a checkbox that isn't checked shows nothing.
local change_tracking = require("object_store.change_tracking")
local list_selections = require("ui.choice")
local syntax_highlighter = require("writing.syntax_highlighter")
local controls = require("ui.control")
local edit_sets = require("text.edit_set")
local text_edit = require("text.edit")
local text_fields = require("ui.text_field")
local persistent_state = require("ui.persistent_state")
local layout_styles = require("ui.lays")
local list_boxes = require("ui.list")
local style_sheets = require("ui.style_sheets")
local piece_tree = require("text.piece_tree")
local page_description = require("ui.page_description")

local M = {}

-- How much of a line is shown in the list, and how much of it before the edit, in bytes.
local MAX_LINE_BYTES, MAX_BYTES_BEFORE_EDIT = 200, 60

--: EditReviewOptions = {
--:   edit_set = edit_sets.EditSet, now_ms = Function({}, { Number }), ui_state = persistent_state.UiState, get_text_name = Function({ String }, { String }),
--:   create_highlighting_session = Function({ Number, Function({}, { String }) }, { Optional(syntax_highlighter.HighlightingSession) }),
--:   get_code_options = Function({ Number }, { Optional(text_fields.CodeOptions) }), is_proposal = Optional(Boolean), open_entry = Optional(Function({ Number }, {})),
--: }
-- text: its index. at, count: which one it is of how many on its level. entry: nil for the row of the text itself. part: the first one of the entry in that text.
--: ReviewRow = { text_index = Number, entry_index = Optional(Number), edit_part = Optional(edit_sets.EditPart), sibling_index = Number, sibling_count = Number }

local EditReview = {}
EditReview.__index = EditReview

local function index_rows(self)
	--: is(self, EditReview)
	--: returns()
	local keys, rows, index_of, by_text = {}, {}, {}, {}
	--: is(keys, List(String)); is(rows, Map(String, ReviewRow)); is(index_of, Map(String, Number)); is(by_text, List(List(ReviewRow)))
	local texts, heads = 0, {} --: is(heads, List(ReviewRow))
	for i in ipairs(self.edit_set.texts) do by_text[i] = {} end
	for i, entry in ipairs(self.edit_set.entries) do
		local seen = {} --: is(seen, Set(Number))
		for _, part in ipairs(entry.edit_parts) do
			local list = by_text[part.text]
			if list and not seen[part.text] then
				list[#list + 1], seen[part.text] = { text_index = part.text, entry_index = i, edit_part = part, sibling_index = 0, sibling_count = 0 }, true
			end
		end
	end
	for i, list in ipairs(by_text) do
		if #list > 0 then
			table.sort(list, function(a, b)
				--: is(a, ReviewRow); is(b, ReviewRow)
				local x, y = a.edit_part and a.edit_part.from_byte or 0, b.edit_part and b.edit_part.from_byte or 0
				if x ~= y then return x < y end
				return (a.entry_index or 0) < (b.entry_index or 0)
			end)
			local key = ("text %d"):format(i)
			texts = texts + 1
			local own = { text_index = i, entry_index = nil, edit_part = nil, sibling_index = texts, sibling_count = 0 } --: is(own, ReviewRow)
			keys[#keys + 1], rows[key], heads[#heads + 1] = key, own, own
			if not self.collapsed_texts[i] then
				for k, row in ipairs(list) do
					row.sibling_index, row.sibling_count = k, #list
					local own = ("entry %d %d"):format(row.entry_index or 0, i)
					keys[#keys + 1], rows[own] = own, row
				end
			end
		end
	end
	for _, row in ipairs(heads) do row.sibling_count = texts end
	for i, key in ipairs(keys) do index_of[key] = i end
	self.row_keys, self.rows_by_key, self.row_index_by_key, self.rows_by_text = keys, rows, index_of, by_text
end

-- The label beside the checkbox, also where it takes several lines.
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
	local noted, choice, field, shown, reader, previewed, wrong = change_tracking.new(), list_selections.new(nil), nil, nil, nil, nil, nil
	--: is(field, Optional(text_fields.Field)); is(shown, Optional(Number)); is(reader, Optional(change_tracking.ChangeReader))
	--: is(previewed, Optional(String)); is(wrong, Optional(String))
	local self = setmetatable({ options = options, edit_set = options.edit_set, selected_entries = chosen, collapsed_texts = closed, row_keys = keys, rows_by_key = rows, row_index_by_key = index_of, rows_by_text = by_text, is_proposal = options.is_proposal ~= false, previewed_text = "", changes = noted, list_selection = choice, preview_field = field, previewed_text_index = shown, change_reader = reader, previewed_row_key = previewed, error_message = wrong }, EditReview)
	index_rows(self)
	local source = {
		count_items = function() noted:read("rows") return #self.row_keys end,
		find_key_at = function(index) noted:read("rows") return self.row_keys[index] end,
		find_index_of = function(key)
			noted:read("rows")
			local index = self.row_index_by_key[key]
			return index or 1, index ~= nil
		end,
		get_name = function(key) return self:get_row_label(key) end,
	}
	--: is(source, controls.ItemSource)
	local list = nil --: is(list, Optional(list_boxes.ListBox))
	list = list_boxes.new({ name = options.edit_set.title, item_source = source, source_queries = options.ui_state:get_item_query_queue():create_queries_for_source(source), list_selection = choice, open_items = function(open)
		for _, key in ipairs(open) do
			local row = self.rows_by_key[key]
			local entry, open_one = row and row.entry_index, options.open_entry
			if entry and open_one then open_one(entry) else self:toggle_text_row(key) end
		end
	end, on_key_before_list = function(e)
		if self.is_proposal and (e.key_name == "space" or e.text == " ") and not e.is_ctrl_pressed and not e.is_alt_pressed then
			local all = list and list:list_selected_keys() or {}
			if #all == 0 then return false end
			-- What the first one becomes, all of them do.
			local so = self:get_checked_state(all[1] or "") ~= "true"
			for _, key in ipairs(all) do self:set_entries_selected(self:list_entry_indices(key), so) end
			return true
		end
		return false
	end, get_tree_position = function(key)
		noted:read("rows")
		local row = self.rows_by_key[key]
		if not row then return nil, nil end
		local level = { depth = row.entry_index and 2 or 1, sibling_index = row.sibling_index, sibling_count = row.sibling_count } --: is(level, controls.TreePosition)
		if row.entry_index then return level, nil end
		return level, not self.collapsed_texts[row.text_index]
	end })
	self.list = list
	local function row(key)
		--: is(key, String)
		--: returns(List(page_description.TableCell))
		self.changes:read("proposes")
		local own = self.rows_by_key[key]
		local label = self:get_row_label(key)
		if not self.is_proposal then
			local place = { style_rule = PLAIN_STYLE, page_element = { discriminator = "group", key = "in", style_rule = own and own.entry_index and MATCH_STYLE or PLAIN_STYLE, children = { { discriminator = "text", key = "place", text = label } } } } --: is(place, page_description.TableCell)
			return { place }
		end
		-- The label isn't part of it, so that a press there selects the row.
		local check = { discriminator = "check", key = "on", text = "", accessible_name = label, checked_state = self:get_checked_state(key), set_checked = function(so) self:set_entries_selected(self:list_entry_indices(key), so) end } --: is(check, page_description.CheckboxElement)
		local cell = { style_rule = PLAIN_STYLE, page_element = { discriminator = "group", key = "in", style_rule = own and own.entry_index and ENTRY_ROW_STYLE or TEXT_ROW_STYLE, children = { check, { discriminator = "text", key = "label", text = label } } } } --: is(cell, page_description.TableCell)
		return { cell }
	end
	-- Kept, as a table with another function is shown anew.
	self.row = row
	self.change_reader = change_tracking.reader(function() self:preview_active_row() end)
	self:select_row(self.row_keys[2] or self.row_keys[1])
	self:preview_active_row()
	return self
end

-- Shows the text of the row that is active, whenever that is another one.
function EditReview:preview_active_row()
	local reader, choice, active = self.change_reader, self.list_selection, nil --: is(active, Optional(String))
	if not reader then return end
	change_tracking.track_reads(reader, function()
		choice.changes:read("active")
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

function EditReview:list_entry_indices(row_key)
	--: is(row_key, String)
	--: returns(List(Number))
	local row, out = self.rows_by_key[row_key], {} --: is(out, List(Number))
	if not row then return out end
	if row.entry_index then return { row.entry_index } end
	for _, one in ipairs(self.rows_by_text[row.text_index] or {}) do out[#out + 1] = one.entry_index end
	return out
end

-- "true", "false", or "mixed" for a text with only some of its entries.
function EditReview:get_checked_state(row_key)
	--: is(row_key, String)
	--: returns(String)
	self.changes:read("chosen")
	local all, count = self:list_entry_indices(row_key), 0
	for _, index in ipairs(all) do if self.selected_entries[index] then count = count + 1 end end
	return count == 0 and "false" or count == #all and "true" or "mixed"
end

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
	-- The preview is made anew, as it's another kind of text.
	self:close()
	self:update_preview(self.list_selection.active_key)
	self.changes:record_change("proposes")
end

function EditReview:get_active_entry_index()
	--: returns(Optional(Number))
	self.list_selection.changes:read("active")
	local active = self.list_selection.active_key
	local row = active and self.rows_by_key[active]
	return row and row.entry_index
end

function EditReview:get_selected_entries()
	self.changes:read("chosen")
	return self.selected_entries
end

-- What is before and after these bytes in their line. Of a long line, only so much before that they can be seen.
local function get_text_around(content, start_byte, end_byte)
	--: is(content, String); is(start_byte, Number); is(end_byte, Number)
	--: returns(String, String)
	local start = start_byte
	while start > 0 and start_byte - start < MAX_LINE_BYTES and content:byte(start) ~= 10 do start = start - 1 end
	local finish, before = content:find("\n", end_byte + 1, true) or #content + 1, content:sub(start + 1, start_byte):gsub("^%s+", "")
	if #before > MAX_BYTES_BEFORE_EDIT then
		before = before:sub(-MAX_BYTES_BEFORE_EDIT):gsub("^[\128-\191]+", "")
		-- From the beginning of a word, if there is one.
		before = "…" .. (before:match("%s(%S.*)$") or before)
	end
	return before, content:sub(end_byte + 1, math.min(finish - 1, end_byte + MAX_LINE_BYTES))
end
local function format_changed_line(content, start_byte, end_byte, replacement)
	--: is(content, String); is(start_byte, Number); is(end_byte, Number); is(replacement, String)
	--: returns(String)
	local before, after = get_text_around(content, start_byte, end_byte)
	local line = (before .. replacement .. after):gsub("^%s+", ""):gsub("[\r\n].*$", " …")
	if #line > MAX_LINE_BYTES then line = line:sub(1, MAX_LINE_BYTES):gsub("[\192-\255][\128-\191]*$", "") .. "…" end
	return line
end

-- What a row is called: the text, what the entry says about itself, or the line as it would become.
function EditReview:get_row_label(row_key)
	--: is(row_key, String)
	--: returns(String)
	local row = self.rows_by_key[row_key]
	local text = row and self.edit_set.texts[row.text_index]
	if not row or not text then return "" end
	local entry, part = row.entry_index and self.edit_set.entries[row.entry_index], row.edit_part
	if not entry or not part then return self.options.get_text_name(text.address) end
	if entry.label then return entry.label end
	local line = format_changed_line(text.content, part.from_byte, part.to_byte, part.replacement)
	if line == "" then line = "Delete “" .. text.content:sub(part.from_byte + 1, math.min(part.to_byte, part.from_byte + MAX_LINE_BYTES)):gsub("^%s+", ""):gsub("[\r\n].*$", "") .. "”" end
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

-- Shows the text of this row, or the one that is shown already, with the entries that are chosen.
function EditReview:update_preview(row_key)
	--: is(row_key, Optional(String))
	--: returns()
	local row = row_key and self.rows_by_key[row_key]
	local index = row and row.text_index or self.previewed_text_index
	local text = index and self.edit_set.texts[index]
	if not index or not text then return end
	local all, why = nil, nil --: is(all, Optional(List(List(text_edit.TextReplacement)))); is(why, Optional(String))
	if self.is_proposal then all, why = edit_sets.compute_replacements_by_text(self.edit_set, self.selected_entries) end
	local parts = all and all[index] or {}
	local content, position = {}, 0 --: is(content, List(String))
	for _, part in ipairs(parts) do
		content[#content + 1], content[#content + 2] = text.content:sub(position + 1, part.pos), part.inserted
		position = part.pos + #part.removed
	end
	content[#content + 1] = text.content:sub(position + 1)
	local whole = table.concat(content)
	local check = self.edit_set.validate_content
	self.error_message = why or #parts > 0 and check and check(index, whole) or nil
	local field = self.preview_field
	if index ~= self.previewed_text_index or not field then
		self:close()
		local new = text_fields.new({ text = whole, is_multiline = true, is_editable = false, now_ms = self.options.now_ms }, nil)
		self.preview_field, self.previewed_text_index, field = new, index, new
		new:set_code_options(self.options.get_code_options(index))
		new:set_highlighting_session(self.options.create_highlighting_session(index, function() return new:get_text() end))
		if self.is_proposal then new:compare_with(piece_tree.from_text(text.content), nil, self.options.create_highlighting_session(index, function() return text.content end)) end
		new.edited_text:select(0, 0)
	elseif whole ~= self.previewed_text then
		local caret = field.edited_text.caret
		field.edited_text:set_text(whole)
		field.edited_text:select(math.min(caret, #whole), math.min(caret, #whole))
	end
	self.previewed_text = whole
	local part = row and row.edit_part
	if part and self.is_proposal then
		local to = edit_sets.map_position(parts, part.from_byte)
		field.edited_text:select(to, to)
	elseif part then field.edited_text:select(part.from_byte, part.to_byte) end
	if part then field:reveal_caret() else field:record_change() end
	self.changes:record_change("shown")
end

function EditReview:add_entries(texts, entries)
	--: is(texts, List(edit_sets.EditedText)); is(entries, List(edit_sets.EditEntry))
	--: returns()
	local set = self.edit_set
	for _, text in ipairs(texts) do set.texts[#set.texts + 1] = text end
	for _, entry in ipairs(entries) do
		set.entries[#set.entries + 1] = entry
		self.selected_entries[#set.entries] = true
	end
	index_rows(self)
	self.changes:record_change("rows")
	self.changes:record_change("chosen")
	if not self.preview_field then self:select_row(self.row_keys[2] or self.row_keys[1]) end
end

function EditReview:refresh()
	self:update_preview(nil)
	self.changes:record_change("rows")
	self.changes:record_change("chosen")
end

function EditReview:replace_edit_set(new_edit_set, removed_entry_indices)
	--: is(new_edit_set, edit_sets.EditSet); is(removed_entry_indices, List(Number))
	--: returns()
	local gone, picked, index = {}, {}, 0 --: is(gone, Set(Number)); is(picked, edit_sets.SelectedEntryIndices)
	for _, one in ipairs(removed_entry_indices) do gone[one] = true end
	for i in ipairs(self.edit_set.entries) do
		if not gone[i] then
			index = index + 1
			if self.selected_entries[i] then picked[index] = true end
		end
	end
	self.edit_set, self.selected_entries = new_edit_set, picked
	index_rows(self)
	local shown = self.previewed_text_index
	self:close()
	self.previewed_text_index = nil
	self:select_row(shown and self.row_index_by_key[("text %d"):format(shown)] and ("text %d"):format(shown) or self.row_keys[1])
	self.changes:record_change("rows")
	self.changes:record_change("chosen")
end

function EditReview:get_status_text()
	self.changes:read("chosen")
	self.changes:read("rows")
	self.changes:read("proposes")
	local count, all, texts, seen = 0, #self.edit_set.entries, 0, {} --: is(seen, Set(Number))
	for i, entry in ipairs(self.edit_set.entries) do
		if self.selected_entries[i] or not self.is_proposal then
			count = count + 1
			for _, part in ipairs(entry.edit_parts) do
				if not seen[part.text] then seen[part.text], texts = true, texts + 1 end
			end
		end
	end
	if not self.is_proposal then return ("%s in %s"):format(count == 1 and "1 match" or count .. " matches", texts == 1 and "1 file" or texts .. " files") end
	if count == 0 then return "No changes selected" end
	return ("%s in %s"):format(count == all and (all == 1 and "1 change" or all .. " changes") or ("%d of %d changes"):format(count, all), texts == 1 and "1 file" or texts .. " files")
end

function EditReview:find_error_message()
	self.changes:read("shown")
	return self.error_message
end

function EditReview:create_preview_element()
	--: returns(page_description.PageElement)
	self.changes:read("shown")
	local field, index = self.preview_field, self.previewed_text_index
	local text = index and self.edit_set.texts[index]
	if not field or not index or not text then return { discriminator = "text", key = "none", text = "No changes" } end
	local code = self.options.get_code_options(index)
	return { discriminator = "field", key = ("preview %d"):format(index), accessible_name = self.options.get_text_name(text.address), text_field = field, font_family = code and "fixed" or nil, should_indent_wrapped_lines = code ~= nil, has_line_numbers = code ~= nil }
end

-- row_look: as things.Table has it, or nil for the one that the page has for rows.
function EditReview:create_side_panel(row_style_rule)
	--: is(row_style_rule, Optional(style_sheets.StyleRule))
	--: returns(Optional(page_description.GroupElement))
	self.changes:read("shown")
	if not self.preview_field then return nil end
	local table_, list, row = {}, self.list, self.row --: is(table_, List(page_description.PageElement))
	if list and row then table_[1] = { discriminator = "table", key = "list", accessible_name = self.edit_set.title, columns = { { name = "Change" } }, item_source = list.list_options.item_source, create_row_cells = row, row_style_rule = row_style_rule, list_box = list } end
	return { discriminator = "group", key = "changes", accessible_name = self.edit_set.title, children = table_ }
end

-- Ends what the preview needs; own:show begins it again.
function EditReview:close()
	local field = self.preview_field
	if field then
		field:compare_with(nil, nil, nil)
		field:set_highlighting_session(nil)
	end
	self.preview_field = nil
end

M.Review, M.format_changed_line = EditReview, format_changed_line

return M
