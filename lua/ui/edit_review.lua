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
local changes = require("object_store.change_tracking")
local choices = require("ui.choice")
local colorers = require("writing.syntax_highlighter")
local controls = require("ui.control")
local edit_set = require("text.edit_set")
local edits = require("text.edit")
local fields = require("ui.text_field")
local keeping = require("ui.persistent_state")
local lays = require("ui.lays")
local lists = require("ui.list")
local looks = require("ui.style_sheets")
local pieces = require("text.piece_tree")
local things = require("ui.page_description")

local M = {}

-- How much of a line is shown in the list, and how much of it before the edit, in bytes.
local MOST, MOST_BEFORE = 200, 60

--: Options = {
--:   set = edit_set.EditSet, now_ms = Function({}, { Number }), ui_state = keeping.UiState, name = Function({ String }, { String }),
--:   colors = Function({ Number, Function({}, { String }) }, { Optional(colorers.HighlightingSession) }),
--:   code = Function({ Number }, { Optional(fields.Code) }), proposes = Optional(Boolean), open = Optional(Function({ Number }, {})),
--: }
-- text: its index. at, count: which one it is of how many on its level. entry: nil for the row of the text itself. part: the first one of the entry in that text.
--: Row = { text = Number, entry = Optional(Number), part = Optional(edit_set.EditPart), at = Number, count = Number }

local Review = {}
Review.__index = Review

local function index_rows(self)
	--: is(self, Review)
	--: returns()
	local keys, rows, index_of, by_text = {}, {}, {}, {}
	--: is(keys, List(String)); is(rows, Map(String, Row)); is(index_of, Map(String, Number)); is(by_text, List(List(Row)))
	local texts, heads = 0, {} --: is(heads, List(Row))
	for i in ipairs(self.set.texts) do by_text[i] = {} end
	for i, entry in ipairs(self.set.entries) do
		local seen = {} --: is(seen, Set(Number))
		for _, part in ipairs(entry.edit_parts) do
			local list = by_text[part.text]
			if list and not seen[part.text] then
				list[#list + 1], seen[part.text] = { text = part.text, entry = i, part = part, at = 0, count = 0 }, true
			end
		end
	end
	for i, list in ipairs(by_text) do
		if #list > 0 then
			table.sort(list, function(a, b)
				--: is(a, Row); is(b, Row)
				local x, y = a.part and a.part.from_byte or 0, b.part and b.part.from_byte or 0
				if x ~= y then return x < y end
				return (a.entry or 0) < (b.entry or 0)
			end)
			local key = ("text %d"):format(i)
			texts = texts + 1
			local own = { text = i, entry = nil, part = nil, at = texts, count = 0 } --: is(own, Row)
			keys[#keys + 1], rows[key], heads[#heads + 1] = key, own, own
			if not self.closed[i] then
				for k, row in ipairs(list) do
					row.at, row.count = k, #list
					local own = ("entry %d %d"):format(row.entry or 0, i)
					keys[#keys + 1], rows[own] = own, row
				end
			end
		end
	end
	for _, row in ipairs(heads) do row.count = texts end
	for i, key in ipairs(keys) do index_of[key] = i end
	self.keys, self.rows, self.index_of, self.by_text = keys, rows, index_of, by_text
end

-- The label beside the checkbox, also where it takes several lines.
local BESIDE = { discriminator = "places", gap_rem = 0.375, columns = { { discriminator = "fit" }, { discriminator = "share", flex_factor = 1 } }, area_names_by_row = { { "check", "text" } } } --: is(BESIDE, lays.LayoutStyle)
local ROW = { layout = BESIDE } --: is(ROW, looks.StyleRule)
local INDENTED = { padding_inline_start_rem = 1.25, layout = BESIDE } --: is(INDENTED, looks.StyleRule)
local PLAIN = {} --: is(PLAIN, looks.StyleRule)
local PLACE = { padding_inline_start_rem = 1.25 } --: is(PLACE, looks.StyleRule)

function M.new(o)
	--: is(o, Options)
	--: returns(Review)
	local chosen, closed, keys, rows, index_of, by_text = {}, {}, {}, {}, {}, {}
	--: is(chosen, edit_set.SelectedEntryIndices); is(closed, Set(Number)); is(keys, List(String)); is(rows, Map(String, Row))
	--: is(index_of, Map(String, Number)); is(by_text, List(List(Row)))
	for i in ipairs(o.set.entries) do chosen[i] = true end
	local noted, choice, field, shown, reader, previewed, wrong = changes.new(), choices.new(nil), nil, nil, nil, nil, nil
	--: is(field, Optional(fields.Field)); is(shown, Optional(Number)); is(reader, Optional(changes.ChangeReader))
	--: is(previewed, Optional(String)); is(wrong, Optional(String))
	local self = setmetatable({ o = o, set = o.set, picked = chosen, closed = closed, keys = keys, rows = rows, index_of = index_of, by_text = by_text, proposes = o.proposes ~= false, given = "", noted = noted, choice = choice, field = field, shown = shown, reader = reader, previewed = previewed, wrong = wrong }, Review)
	index_rows(self)
	local source = {
		count_items = function() noted:read("rows") return #self.keys end,
		find_key_at = function(index) noted:read("rows") return self.keys[index] end,
		find_index_of = function(key)
			noted:read("rows")
			local index = self.index_of[key]
			return index or 1, index ~= nil
		end,
		get_name = function(key) return self:label(key) end,
	}
	--: is(source, controls.ItemSource)
	local list = nil --: is(list, Optional(lists.ListBox))
	list = lists.new({ name = o.set.title, item_source = source, source_queries = o.ui_state:get_item_query_queue():create_queries_for_source(source), list_selection = choice, open_items = function(open)
		for _, key in ipairs(open) do
			local row = self.rows[key]
			local entry, open_one = row and row.entry, o.open
			if entry and open_one then open_one(entry) else self:fold(key) end
		end
	end, on_key_before_list = function(e)
		if self.proposes and (e.key_name == "space" or e.text == " ") and not e.is_ctrl_pressed and not e.is_alt_pressed then
			local all = list and list:list_selected_keys() or {}
			if #all == 0 then return false end
			-- What the first one becomes, all of them do.
			local so = self:checked(all[1] or "") ~= "true"
			for _, key in ipairs(all) do self:choose(self:entries_of(key), so) end
			return true
		end
		return false
	end, get_tree_position = function(key)
		noted:read("rows")
		local row = self.rows[key]
		if not row then return nil, nil end
		local level = { depth = row.entry and 2 or 1, sibling_index = row.at, sibling_count = row.count } --: is(level, controls.TreePosition)
		if row.entry then return level, nil end
		return level, not self.closed[row.text]
	end })
	self.list = list
	local function row(key)
		--: is(key, String)
		--: returns(List(things.TableCell))
		self.noted:read("proposes")
		local own = self.rows[key]
		local label = self:label(key)
		if not self.proposes then
			local place = { style_rule = PLAIN, page_element = { discriminator = "group", key = "in", style_rule = own and own.entry and PLACE or PLAIN, children = { { discriminator = "text", key = "place", text = label } } } } --: is(place, things.TableCell)
			return { place }
		end
		-- The label isn't part of it, so that a press there selects the row.
		local check = { discriminator = "check", key = "on", text = "", accessible_name = label, checked_state = self:checked(key), set_checked = function(so) self:choose(self:entries_of(key), so) end } --: is(check, things.CheckboxElement)
		local cell = { style_rule = PLAIN, page_element = { discriminator = "group", key = "in", style_rule = own and own.entry and INDENTED or ROW, children = { check, { discriminator = "text", key = "label", text = label } } } } --: is(cell, things.TableCell)
		return { cell }
	end
	-- Kept, as a table with another function is shown anew.
	self.row = row
	self.reader = changes.reader(function() self:follow() end)
	self:show(self.keys[2] or self.keys[1])
	self:follow()
	return self
end

-- Shows the text of the row that is active, whenever that is another one.
function Review:follow()
	local reader, choice, active = self.reader, self.choice, nil --: is(active, Optional(String))
	if not reader then return end
	changes.track_reads(reader, function()
		choice.changes:read("active")
		active = choice.active_key
	end)
	if active and active ~= self.previewed then
		self.previewed = active
		self:preview(active)
	end
end

-- Opens or closes the row of a text.
function Review:fold(key)
	--: is(key, String)
	--: returns()
	local row = self.rows[key]
	if not row or row.entry then return end
	self.closed[row.text] = not self.closed[row.text] or nil
	index_rows(self)
	self.noted:record_change("rows")
end

function Review:entries_of(key)
	--: is(key, String)
	--: returns(List(Number))
	local row, out = self.rows[key], {} --: is(out, List(Number))
	if not row then return out end
	if row.entry then return { row.entry } end
	for _, one in ipairs(self.by_text[row.text] or {}) do out[#out + 1] = one.entry end
	return out
end

-- "true", "false", or "mixed" for a text with only some of its entries.
function Review:checked(key)
	--: is(key, String)
	--: returns(String)
	self.noted:read("chosen")
	local all, count = self:entries_of(key), 0
	for _, index in ipairs(all) do if self.picked[index] then count = count + 1 end end
	return count == 0 and "false" or count == #all and "true" or "mixed"
end

function Review:choose(entries, so)
	--: is(entries, List(Number)); is(so, Boolean)
	--: returns()
	for _, index in ipairs(entries) do self.picked[index] = so or nil end
	self:preview(nil)
	self.noted:record_change("chosen")
end

function Review:propose(so)
	--: is(so, Boolean)
	--: returns()
	if self.proposes == so then return end
	self.proposes = so
	-- The preview is made anew, as it's another kind of text.
	self:close()
	self:preview(self.choice.active_key)
	self.noted:record_change("proposes")
end

function Review:active()
	--: returns(Optional(Number))
	self.choice.changes:read("active")
	local active = self.choice.active_key
	local row = active and self.rows[active]
	return row and row.entry
end

function Review:get_selected_entries()
	self.noted:read("chosen")
	return self.picked
end

-- What is before and after these bytes in their line. Of a long line, only so much before that they can be seen.
local function line_around(content, from, to)
	--: is(content, String); is(from, Number); is(to, Number)
	--: returns(String, String)
	local start = from
	while start > 0 and from - start < MOST and content:byte(start) ~= 10 do start = start - 1 end
	local finish, before = content:find("\n", to + 1, true) or #content + 1, content:sub(start + 1, from):gsub("^%s+", "")
	if #before > MOST_BEFORE then
		before = before:sub(-MOST_BEFORE):gsub("^[\128-\191]+", "")
		-- From the beginning of a word, if there is one.
		before = "…" .. (before:match("%s(%S.*)$") or before)
	end
	return before, content:sub(to + 1, math.min(finish - 1, to + MOST))
end
local function line_of(content, from, to, replacement)
	--: is(content, String); is(from, Number); is(to, Number); is(replacement, String)
	--: returns(String)
	local before, after = line_around(content, from, to)
	local line = (before .. replacement .. after):gsub("^%s+", ""):gsub("[\r\n].*$", " …")
	if #line > MOST then line = line:sub(1, MOST):gsub("[\192-\255][\128-\191]*$", "") .. "…" end
	return line
end

-- What a row is called: the text, what the entry says about itself, or the line as it would become.
function Review:label(key)
	--: is(key, String)
	--: returns(String)
	local row = self.rows[key]
	local text = row and self.set.texts[row.text]
	if not row or not text then return "" end
	local entry, part = row.entry and self.set.entries[row.entry], row.part
	if not entry or not part then return self.o.name(text.address) end
	if entry.label then return entry.label end
	local line = line_of(text.content, part.from_byte, part.to_byte, part.replacement)
	if line == "" then line = "Delete “" .. text.content:sub(part.from_byte + 1, math.min(part.to_byte, part.from_byte + MOST)):gsub("^%s+", ""):gsub("[\r\n].*$", "") .. "”" end
	return line
end

function Review:show(key)
	--: is(key, Optional(String))
	--: returns()
	if not key or not self.rows[key] then return end
	self.previewed = nil
	self.choice:set_selected_keys({ key })
	self.choice:set_active_key(key)
end

-- Shows the text of this row, or the one that is shown already, with the entries that are chosen.
function Review:preview(key)
	--: is(key, Optional(String))
	--: returns()
	local row = key and self.rows[key]
	local index = row and row.text or self.shown
	local text = index and self.set.texts[index]
	if not index or not text then return end
	local all, why = nil, nil --: is(all, Optional(List(List(edits.TextReplacement)))); is(why, Optional(String))
	if self.proposes then all, why = edit_set.compute_replacements_by_text(self.set, self.picked) end
	local parts = all and all[index] or {}
	local content, position = {}, 0 --: is(content, List(String))
	for _, part in ipairs(parts) do
		content[#content + 1], content[#content + 2] = text.content:sub(position + 1, part.pos), part.inserted
		position = part.pos + #part.removed
	end
	content[#content + 1] = text.content:sub(position + 1)
	local whole = table.concat(content)
	local check = self.set.validate_content
	self.wrong = why or #parts > 0 and check and check(index, whole) or nil
	local field = self.field
	if index ~= self.shown or not field then
		self:close()
		local new = fields.new({ text = whole, multiline = true, can_change = false, now_ms = self.o.now_ms }, nil)
		self.field, self.shown, field = new, index, new
		new:write_as(self.o.code(index))
		new:color(self.o.colors(index, function() return new:text() end))
		if self.proposes then new:compare(pieces.from_text(text.content), nil, self.o.colors(index, function() return text.content end)) end
		new.edited_text:select(0, 0)
	elseif whole ~= self.given then
		local caret = field.edited_text.caret
		field.edited_text:set_text(whole)
		field.edited_text:select(math.min(caret, #whole), math.min(caret, #whole))
	end
	self.given = whole
	local part = row and row.part
	if part and self.proposes then
		local to = edit_set.map_position(parts, part.from_byte)
		field.edited_text:select(to, to)
	elseif part then field.edited_text:select(part.from_byte, part.to_byte) end
	if part then field:show_caret() else field:touched() end
	self.noted:record_change("shown")
end

function Review:add_entries(texts, entries)
	--: is(texts, List(edit_set.EditedText)); is(entries, List(edit_set.EditEntry))
	--: returns()
	local set = self.set
	for _, text in ipairs(texts) do set.texts[#set.texts + 1] = text end
	for _, entry in ipairs(entries) do
		set.entries[#set.entries + 1] = entry
		self.picked[#set.entries] = true
	end
	index_rows(self)
	self.noted:record_change("rows")
	self.noted:record_change("chosen")
	if not self.field then self:show(self.keys[2] or self.keys[1]) end
end

function Review:refresh()
	self:preview(nil)
	self.noted:record_change("rows")
	self.noted:record_change("chosen")
end

function Review:replace(set, left_out)
	--: is(set, edit_set.EditSet); is(left_out, List(Number))
	--: returns()
	local gone, picked, index = {}, {}, 0 --: is(gone, Set(Number)); is(picked, edit_set.SelectedEntryIndices)
	for _, one in ipairs(left_out) do gone[one] = true end
	for i in ipairs(self.set.entries) do
		if not gone[i] then
			index = index + 1
			if self.picked[i] then picked[index] = true end
		end
	end
	self.set, self.picked = set, picked
	index_rows(self)
	local shown = self.shown
	self:close()
	self.shown = nil
	self:show(shown and self.index_of[("text %d"):format(shown)] and ("text %d"):format(shown) or self.keys[1])
	self.noted:record_change("rows")
	self.noted:record_change("chosen")
end

function Review:status()
	self.noted:read("chosen")
	self.noted:read("rows")
	self.noted:read("proposes")
	local count, all, texts, seen = 0, #self.set.entries, 0, {} --: is(seen, Set(Number))
	for i, entry in ipairs(self.set.entries) do
		if self.picked[i] or not self.proposes then
			count = count + 1
			for _, part in ipairs(entry.edit_parts) do
				if not seen[part.text] then seen[part.text], texts = true, texts + 1 end
			end
		end
	end
	if not self.proposes then return ("%s in %s"):format(count == 1 and "1 match" or count .. " matches", texts == 1 and "1 file" or texts .. " files") end
	if count == 0 then return "No changes selected" end
	return ("%s in %s"):format(count == all and (all == 1 and "1 change" or all .. " changes") or ("%d of %d changes"):format(count, all), texts == 1 and "1 file" or texts .. " files")
end

function Review:find_error_message()
	self.noted:read("shown")
	return self.wrong
end

function Review:main()
	--: returns(things.PageElement)
	self.noted:read("shown")
	local field, index = self.field, self.shown
	local text = index and self.set.texts[index]
	if not field or not index or not text then return { discriminator = "text", key = "none", text = "No changes" } end
	local code = self.o.code(index)
	return { discriminator = "field", key = ("preview %d"):format(index), accessible_name = self.o.name(text.address), text_field = field, font_family = code and "fixed" or nil, should_indent_wrapped_lines = code ~= nil, has_line_numbers = code ~= nil }
end

-- row_look: as things.Table has it, or nil for the one that the page has for rows.
function Review:create_side_panel(row_look)
	--: is(row_look, Optional(looks.StyleRule))
	--: returns(Optional(things.GroupElement))
	self.noted:read("shown")
	if not self.field then return nil end
	local table_, list, row = {}, self.list, self.row --: is(table_, List(things.PageElement))
	if list and row then table_[1] = { discriminator = "table", key = "list", accessible_name = self.set.title, columns = { { name = "Change" } }, item_source = list.list_options.item_source, create_row_cells = row, row_style_rule = row_look, list_box = list } end
	return { discriminator = "group", key = "changes", accessible_name = self.set.title, children = table_ }
end

-- Ends what the preview needs; own:show begins it again.
function Review:close()
	local field = self.field
	if field then
		field:compare(nil, nil, nil)
		field:color(nil)
	end
	self.field = nil
end

M.Review, M.line = Review, line_of

return M
