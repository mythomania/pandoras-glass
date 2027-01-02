-- What somebody changes in a table, beside it: it lies over what the table tells, and is only written on save. What a file or a database can't do is said by it; this knows nothing of where the rows are.
--
--   changed.new({ tools, tables, table, is_seen, saved }) -> Changed. tables: a tables.Tables; one that has no `change` can't be written. table: of these. saved: what out() gave
--     is_seen(what): "cells": rows that were read have to be renewed; "rows": there are others, or they are called otherwise; "table": changed.table is another one; "said": anything else that is told here
--   changed.table: the table with all of it: a tables.Table to be shown. A removed row stays there until it's saved, and says so; new ones stand before the row that they were put before, or at the end; those also if they don't meet the conditions
--   changed:renew(row) -> the same row as it is now, for one that `table` has told
--   changed:set(what, puts, added), changed:add(what, before, rows), changed:remove(what, rows, next_key); changed:writes() -> all this as tables.Writes, which says more
--   changed:discard(what): everything as it is in the file, as one step. changed:changes(): what save() would write
--   changed:can(is_forth), changed:step(is_forth) -> key, column of the first cell or row that is another one now. changed:last(is_forth) -> what the step is called
--   changed:count() -> in how many rows something isn't saved
--   changed.lost: what else will be gone once it's saved (results.Loss), as far as that is known; is_lost_known: whether it is
--   changed:save(told): all or nothing. Something that is lost and hasn't been told before is told first, by failing; then it's done when asked again. If somebody else has changed one of these rows, nothing is written: it's looked up what is there now, and changed.others counts the rows
--   changed.save(list, told): the same for several tables of one file, all in one step
--   changed:check(told): looks up again whether the rows are as they were, such as when somebody else has written the file
--   changed:settle(keys, is_ours): of these rows what somebody else has written is seen and written over, or what was changed here is given up. keys: nil: all
--   changed:called(key) -> what a row is called now that was called so before the last save, for whoever holds a key; nil: it isn't there any more
--   changed:out() -> what is needed to have it again, as JSON. Steps to undo aren't kept
local copied = require("tables.clipboard_cells")
local json = require("web.json")
local number_format = require("tables.number_format")
local property = require("search.property")
local results = require("results")
local tables = require("tables.table")

local M = {}

local to_json, from_json = copied.to_json, copied.from_json

--: local Value = tables.Value
--: TableEditsChange = OneOf("cells", "rows", "table", "said")
--: Options = { event_loop = results.EventLoop, tables = tables.Tables, table = tables.Table, on_table_edits_changed = Function({ TableEditsChange }, {}), saved_state = Optional(json.Json) }
--: is_data_type(Options)
-- A row that is there. was: what was seen of it, by column; values: what is another one here. others: what is there now instead of what was seen. is_gone: it isn't there any more
--: Entry = { was = Map(Number, Value), values = Map(Number, Value), others = Map(Number, Value), is_removed = Boolean, is_gone = Boolean }
-- A row that isn't there yet.
--: New = { key = String, values = List(Value) }
-- Those that stand before one row, or, for "", at the end. at: that of the row, as it was told last
--: Group = { before = String, at = Number, rows = List(New) }
--: CellPart = { discriminator = "cell", key = String, column = Number, before = Value, after = Value }
-- is_added: by the step; otherwise it removes it. next_key: the row that it stands before, or "".
--: RowPart = { discriminator = "row", key = String, values = List(Value), next_key = String, at = Number, is_added = Boolean }
--: Part = OneOf(CellPart, RowPart)
--: Step = { what = String, parts = List(Part) }

-- What nobody will read as the key of a row: no impl has one with a space.
local NEW, GONE = "new ", "gone "
-- Behind all rows that are there: whole numbers up to here are exact.
local BEHIND = 2 ^ 53 - 2 ^ 40
-- For how long nothing has to be changed before it's asked what will be lost.
local QUIET_MS = 300
local STEPS = 500

local Changed = {}
Changed.__index = Changed

local function tell(self, what)
	--: is(self, Changed); is(what, TableEditsChange)
	--: returns()
	self.o.on_table_edits_changed(what)
end

local function is_new(key)
	--: is(key, String)
	--: returns(Boolean)
	return key:sub(1, #NEW) == NEW
end
M.is_new = is_new

local function group_of(self, before, at)
	--: is(self, Changed); is(before, String); is(at, Number)
	--: returns(Group)
	for _, one in ipairs(self.groups) do if one.before == before then return one end end
	local made = { before = before, at = at, rows = {} } --: is(made, Group)
	self.groups[#self.groups + 1] = made
	return made
end

local function find_new(self, key)
	--: is(self, Changed); is(key, String)
	--: returns(Optional(New), Optional(Group), Optional(Number))
	for _, group in ipairs(self.groups) do for i, one in ipairs(group.rows) do if one.key == key then return one, group, i end end end
	return nil, nil, nil
end

-- Rows as they are seen -------------------------------------------------------------------------------------------------------------

local function look_over(self, look, value, is_changed)
	--: is(self, Changed); is(look, Optional(tables.CellStyle)); is(value, Optional(Value)); is(is_changed, Boolean)
	--: returns(tables.CellStyle)
	local is_old = false
	if not is_changed and self.has_cells and type(value) == "table" then if value.discriminator == "formula" then is_old = value.cached_value ~= nil else is_old = false end end
	if not is_changed and not is_old then return look or {} end
	local text, ink = look and look.text, look and look.ink
	if is_changed then
		local format = look and look.format
		text = nil
		if format and value ~= nil then
			local written, color = number_format.write(format, value)
			text, ink = written, color or ink
		end
	end
	return { text = text, fill = look and look.fill, ink = ink, is_bold = look and look.is_bold, is_slanted = look and look.is_slanted, align = look and look.align, upright = look and look.upright, is_wrapped = look and look.is_wrapped, format = look and look.format, is_outdated = is_old or nil }
end

-- source: as the table told it. first: the column that its values begin with
local function over(self, source, first)
	--: is(self, Changed); is(source, tables.Row); is(first, Number)
	--: returns(tables.Row)
	local entry, has_old = self.entries[source.key], false
	if not entry and self.has_cells then for _, value in ipairs(source.values) do if type(value) == "table" then if value.discriminator == "formula" then has_old = true else has_old = has_old end end end end
	local out = source --: is(out, tables.Row)
	if entry or has_old then
		local values, looks, columns = {}, {}, {}
		--: is(values, List(Value)); is(looks, List(tables.CellStyle)); is(columns, Set(Number))
		local count = #source.values
		if entry then for column in pairs(entry.values) do if column >= first and column <= (self.last_of[source] or first + count - 1) then count = math.max(count, column - first + 1) end end end
		for i = 1, count do
			local column = first + i - 1
			local own = entry and entry.values[column]
			local is_changed = own ~= nil
			local value = tables.value_or_nothing(source.values[i])
			if own ~= nil then value = own end
			values[i], looks[i] = value, look_over(self, source.cell_styles and source.cell_styles[i], value, is_changed)
			if is_changed then columns[column] = true end
		end
		local unsaved = nil
		--: is(unsaved, Optional(tables.Unsaved))
		if entry then unsaved = { discriminator = entry.is_removed and "removed" or "changed", columns = columns, conflicting_values_by_column = entry.others } end
		out = { key = source.key, sort_position = source.sort_position, number = source.number, values = values, cell_styles = looks, is_hidden = source.is_hidden, height_in_default_rows = source.height_in_default_rows, is_high_fixed = source.is_high_fixed, unsaved = unsaved }
	end
	self.sources[out], self.firsts[out] = source, first
	return out
end

local function new_row(self, one, at, first, last)
	--: is(self, Changed); is(one, New); is(at, Number); is(first, Number); is(last, Number)
	--: returns(tables.Row)
	local values = {}
	--: is(values, List(Value))
	for column = first, math.min(last, #one.values) do values[#values + 1] = tables.value_or_nothing(one.values[column]) end
	local row = { key = one.key, sort_position = at, number = nil, values = values, cell_styles = nil, is_hidden = nil, unsaved = { discriminator = "new", columns = {}, conflicting_values_by_column = {} } } --: is(row, tables.Row)
	self.firsts[row], self.last_of[row] = first, last
	return row
end

function Changed:renew(row)
	--: is(row, tables.Row)
	--: returns(tables.Row)
	local first = self.firsts[row] or 1
	if is_new(row.key) then
		local one = find_new(self, row.key)
		return one and new_row(self, one, row.sort_position or 0, first, self.last_of[row] or #self.table.columns) or row
	end
	return over(self, self.sources[row] or row, first)
end

-- The rows of a question, with the new ones among them.
local function read_rows(self, asked, told)
	--: is(self, Changed); is(asked, tables.RowsRequest); is(told, results.ResultCallback(tables.RowPage))
	--: returns(results.Operation)
	local source, place = self.source, asked.row_position
	local first, last = asked.from_column or 1, asked.to_column or #source.columns
	local is_plain = #asked.conditions == 0 and #asked.order == 0
	-- Those before a row, or at the end. In another order than that of the table all of them are at the end.
	local function news_before(key)
		--: is(key, String)
		--: returns(List(New))
		local all = {}
		--: is(all, List(New))
		for _, group in ipairs(self.groups) do
			if is_plain and group.before == key or not is_plain and key == "" then for _, one in ipairs(group.rows) do all[#all + 1] = one end end
		end
		return all
	end
	local from, is_down = place.key, place.discriminator == "before" or place.discriminator == "last"
	-- A new row stands for the row that it's put before.
	local own, group = nil, nil
	--: is(own, Optional(New)); is(group, Optional(Group))
	if from then own, group = find_new(self, from) end
	local instead = place --: is(instead, tables.RowPosition)
	if from and not own and is_new(from) then instead = { discriminator = is_down and "last" or "first" } end
	if own and group then
		if not is_plain or group.before == "" then instead = { discriminator = "last" } elseif is_down then instead = { discriminator = "before", key = group.before } else instead = { discriminator = "from", key = group.before } end
	end
	local count = math.max(1, asked.count)
	return source.read_rows({ conditions = asked.conditions, order = asked.order, row_position = instead, count = count, from_column = asked.from_column, to_column = asked.to_column }, function(heard)
		if heard.discriminator ~= "done" then return told(heard) end
		local rows, all = heard.value, {}
		--: is(all, List(tables.Row))
		local function add_news(key, at, before_at)
			--: is(key, String); is(at, Optional(Number)); is(before_at, Number)
			--: returns()
			local news = news_before(key)
			for i, one in ipairs(news) do all[#all + 1] = new_row(self, one, at and at - 1 + i / (#news + 1) or before_at + i, first, last) end
		end
		for i, row in ipairs(rows.rows) do
			self.last_of[row] = last
			-- What is asked for begins with this one, and those before it aren't behind it.
			local is_start = i == 1 and instead.discriminator == "from" and not own and row.key == from
			if not is_start then add_news(row.key, row.sort_position or 0, 0) end
			local held = is_plain and self.groups_at[row.key] or nil
			if held then held.at = row.sort_position or 0 end
			all[#all + 1] = over(self, row, first)
		end
		local is_first, is_last, start, stop = rows.is_first, rows.is_last, 1, #all
		if #rows.rows > 0 and rows.is_first and instead.discriminator == "from" and not own and #news_before(from or "") > 0 then is_first = false end
		if instead.discriminator == "before" then
			-- Those that stand right before the row that is asked about.
			local held = self.groups_at[instead.key or ""]
			local final = rows.rows[#rows.rows]
			add_news(instead.key or "", held and held.at or final and (final.sort_position or 0) + 1 or 0, 0)
			stop, is_last = #all, false
		elseif is_last then
			add_news("", nil, BEHIND)
			stop = #all
		end
		if own then
			-- It was found by the row that it stands before, so what is on the other side of it goes.
			local own_key = own.key
			for i, row in ipairs(all) do
				if row.key == own_key then
					if place.discriminator == "after" then start, is_first = i + 1, false elseif place.discriminator == "from" then start, is_first = i, is_first and i == 1 else stop, is_last = i - 1, false end
				end
			end
		end
		if stop - start + 1 > count then
			if is_down then start, is_first = stop - count + 1, false else stop, is_last = start + count - 1, false end
		end
		local out = {}
		--: is(out, List(tables.Row))
		for i = start, stop do out[#out + 1] = all[i] end
		local found = { rows = out, start_fraction = rows.start_fraction, end_fraction = rows.end_fraction, is_first = is_first, is_last = is_last } --: is(found, tables.RowPage)
		told(results.success(found))
	end)
end

local function count_new(self)
	--: is(self, Changed)
	--: returns(Number)
	local count = 0
	for _, group in ipairs(self.groups) do count = count + #group.rows end
	return count
end

-- What can be derived from the entries and is asked for each row.
local function note(self)
	--: is(self, Changed)
	--: returns()
	self.has_cells, self.groups_at, self.conflict_count = false, {}, 0
	for key, entry in pairs(self.entries) do
		if next(entry.values) == nil and not entry.is_removed then self.entries[key] = nil
		else
			self.has_cells = true
			if entry.is_gone or next(entry.others) ~= nil then self.conflict_count = self.conflict_count + 1 end
		end
	end
	for i = #self.groups, 1, -1 do
		local group = self.groups[i]
		if group and #group.rows == 0 then table.remove(self.groups, i) elseif group then self.groups_at[group.before], self.has_cells = group, true end
	end
end

local function use(self, source)
	--: is(self, Changed); is(source, tables.Table)
	--: returns()
	self.source = source
	local own = { name = source.name, columns = source.columns, kinds = source.kinds, adds = source.adds, removes = source.removes, are_keys_places = source.are_keys_places, is_first_row_names = source.is_first_row_names, read_shape = source.read_shape, read_extras = source.read_extras,
		read_rows = function(asked, told)
			--: is(asked, tables.RowsRequest); is(told, results.ResultCallback(tables.RowPage))
			return read_rows(self, asked, told)
		end, count_rows = function(conditions, told)
			--: is(conditions, List(property.Condition)); is(told, results.ResultCallback(Number))
			return source.count_rows(conditions, function(counted) told(counted.discriminator == "done" and results.success(counted.value + count_new(self)) or counted) end)
		end } --: is(own, tables.Table)
	self.table = own
end

-- What is to be written -------------------------------------------------------------------------------------------------------------

local function by_number(map)
	--: is(map, Map(Number, Value))
	--: returns(List(Number))
	local out = {}
	--: is(out, List(Number))
	for column in pairs(map) do out[#out + 1] = column end
	table.sort(out)
	return out
end

-- As tables.Tables.change takes it. All that was seen of a row goes with it, so that nothing is written into a row that is another one by now.
local function changes_now(self)
	--: is(self, Changed)
	--: returns(tables.TableChanges)
	local out = { table_name = self.source.name, changed = {}, added = {}, removed = {} } --: is(out, tables.TableChanges)
	local keys = {}
	--: is(keys, List(String))
	for key in pairs(self.entries) do keys[#keys + 1] = key end
	table.sort(keys)
	for _, key in ipairs(keys) do
		local entry = self.entries[key]
		if entry then
			local cells = {}
			--: is(cells, List(tables.CellChange))
			for _, column in ipairs(by_number(entry.was)) do
				local was = tables.value_or_nothing(entry.was[column])
				local value = entry.values[column]
				if value == nil or entry.is_removed then value = was end
				cells[#cells + 1] = { column = column, was = was, value = value }
			end
			local into = entry.is_removed and out.removed or out.changed
			into[#into + 1] = { key = key, cells = cells }
		end
	end
	for _, group in ipairs(self.groups) do
		for _, one in ipairs(group.rows) do out.added[#out.added + 1] = { before = group.before ~= "" and group.before or nil, values = one.values } end
	end
	return out
end

local function ask_what_is_lost(self, done)
	--: is(self, Changed); is(done, results.ResultCallback(List(results.DataLoss)))
	--: returns(Optional(results.Operation))
	local what_is_lost, none = self.o.tables.preview_data_losses, {}
	--: is(none, List(results.DataLoss))
	if what_is_lost then return what_is_lost({ changes_now(self) }, done) end
	done(results.success(none))
	return nil
end

local function same_losses(a, b)
	--: is(a, List(results.DataLoss)); is(b, List(results.DataLoss))
	--: returns(Boolean)
	local known = {}
	--: is(known, Set(String))
	for _, one in ipairs(a) do known[one.lost_item_description .. "\0" .. one.reason] = true end
	for _, one in ipairs(b) do if not known[one.lost_item_description .. "\0" .. one.reason] then return false end end
	return true
end

-- Soon, unless something is changed again until then.
local function find_out(self)
	--: is(self, Changed)
	--: returns()
	self.version, self.is_lost_known = self.version + 1, false
	local version = self.version
	if not self.has_cells then self.data_losses, self.is_lost_known = {}, true return end
	self.o.event_loop.schedule(function()
		if version ~= self.version or self.is_saving then return end
		ask_what_is_lost(self, function(told)
			if version ~= self.version or told.discriminator ~= "done" then return end
			self.data_losses, self.is_lost_known = told.value, true
			tell(self, "said")
		end)
	end, self.o.event_loop.now_ms() + QUIET_MS)
end

-- Steps -----------------------------------------------------------------------------------------------------------------------------

local function entry_of(self, key)
	--: is(self, Changed); is(key, String)
	--: returns(Entry)
	local known = self.entries[key]
	if known then return known end
	local made = { was = {}, values = {}, others = {}, is_removed = false, is_gone = false } --: is(made, Entry)
	self.entries[key] = made
	return made
end

local function rename_steps(self, from, to)
	--: is(self, Changed); is(from, String); is(to, String)
	--: returns()
	for _, steps in ipairs({ self.done, self.undone }) do for _, step in ipairs(steps) do for _, part in ipairs(step.parts) do
		if part.key == from then part.key = to end
		if part.discriminator == "row" then if part.next_key == from then part.next_key = to end else continue end
	end end end
end

local function set_cell(self, key, column, from, to)
	--: is(self, Changed); is(key, String); is(column, Number); is(from, Value); is(to, Value)
	--: returns()
	local one = find_new(self, key)
	if one then
		for i = #one.values + 1, column - 1 do one.values[i] = tables.NOTHING end
		one.values[column] = to
		return
	end
	local entry = entry_of(self, key)
	local was = entry.was[column]
	if was == nil then was = from end
	entry.was[column] = was
	if tables.is_same_value(was, to) then entry.values[column] = nil else entry.values[column] = to end
end

-- Puts a row there, or takes it away.
local function set_row(self, part, is_there)
	--: is(self, Changed); is(part, RowPart); is(is_there, Boolean)
	--: returns()
	if not is_there then
		local one, group, index = find_new(self, part.key)
		if one and group and index then
			part.values = one.values
			table.remove(group.rows, index)
			return
		end
		local entry = entry_of(self, part.key)
		for column, value in ipairs(part.values) do if entry.was[column] == nil then entry.was[column] = value end end
		entry.is_removed = true
		return
	end
	local entry = self.entries[part.key]
	if entry then
		entry.is_removed = false
		return
	end
	-- One that was saved as removed is a new one now.
	if not is_new(part.key) then
		self.last_new = self.last_new + 1
		local new = NEW .. ("%d"):format(self.last_new)
		rename_steps(self, part.key, new)
		part.key = new
	end
	local made = { key = part.key, values = part.values } --: is(made, New)
	local _, group, index = find_new(self, part.next_key)
	if group and index then table.insert(group.rows, index, made) return end
	local before = part.next_key
	if before:sub(1, #GONE) == GONE or is_new(before) or self.source.adds ~= "anywhere" then before = "" end
	local own = group_of(self, before, part.at)
	own.rows[#own.rows + 1] = made
end

local function make(self, step, is_forth)
	--: is(self, Changed); is(step, Step); is(is_forth, Boolean)
	--: returns()
	local has_rows, count = false, #step.parts
	for i = 1, count do
		local part = step.parts[is_forth and i or count + 1 - i]
		if part then
			if part.discriminator == "cell" then set_cell(self, part.key, part.column, is_forth and part.before or part.after, is_forth and part.after or part.before)
			else
				has_rows = has_rows or part.is_added or self.entries[part.key] == nil
				set_row(self, part, part.is_added == is_forth)
			end
		end
	end
	note(self)
	find_out(self)
	tell(self, has_rows and "rows" or "cells")
end

local function do_now(self, what, parts)
	--: is(self, Changed); is(what, String); is(parts, List(Part))
	--: returns()
	local step = { what = what, parts = parts } --: is(step, Step)
	self.done[#self.done + 1], self.undone = step, {}
	if #self.done > STEPS then table.remove(self.done, 1) end
	make(self, step, true)
end

function Changed:why_not()
	--: returns(Optional(String))
	if self.is_saving then return "it's being saved" end
	if not self.o.tables.change then return "this table is read-only" end
	return nil
end

-- Adds to parts what makes these rows, and tells their keys.
local function new_parts(self, before, rows, parts)
	--: is(self, Changed); is(before, Optional(tables.Row)); is(rows, List(List(Value))); is(parts, List(Part))
	--: returns(List(String), Optional(String))
	local keys = {}
	--: is(keys, List(String))
	if not self.source.adds then return keys, "rows can't be added here" end
	if before and self.source.adds ~= "anywhere" and not is_new(before.key) then before = nil end
	for i, values in ipairs(rows) do
		local problem = tables.problem_of(self.source.name, self.source.kinds, values)
		if problem then return keys, problem end
		self.last_new = self.last_new + 1
		keys[i] = NEW .. ("%d"):format(self.last_new)
		parts[#parts + 1] = { discriminator = "row", key = keys[i] or "", values = values, next_key = before and before.key or "", at = before and before.sort_position or 0, is_added = true }
	end
	return keys, nil
end

function Changed:set(what, puts, added)
	--: is(what, String); is(puts, List(tables.CellEdit)); is(added, Optional(List(List(Value))))
	--: returns(Optional(Boolean), Optional(String))
	local problem, parts = self:why_not(), {}
	--: is(parts, List(Part))
	if problem then return nil, problem end
	for _, put in ipairs(puts) do
		local column, row = self.source.columns[put.column], put.row
		if not column then return nil, "there is no such column" end
		if column.is_fixed then return nil, "“" .. column.name .. "” is a calculated column" end
		problem = tables.problem_of(self.source.name, self.source.kinds, { put.value })
		if problem then return nil, problem end
		if row.unsaved and row.unsaved.discriminator == "removed" then return nil, "this row will be removed" end
		local before = tables.value_or_nothing(row.values[put.column - put.first_value_column + 1])
		if not tables.is_same_value(before, put.value) then
			parts[#parts + 1] = { discriminator = "cell", key = row.key, column = put.column, before = before, after = put.value }
			local source = self.sources[row]
			if source and not is_new(row.key) then
				local entry = entry_of(self, row.key)
				for i = 1, math.max(#source.values, (self.last_of[source] or 0) - put.first_value_column + 1) do if entry.was[put.first_value_column + i - 1] == nil then entry.was[put.first_value_column + i - 1] = tables.value_or_nothing(source.values[i]) end end
			end
		end
	end
	if added and #added > 0 then
		local _, why = new_parts(self, nil, added, parts)
		if why then return nil, why end
	end
	if #parts > 0 then do_now(self, what, parts) end
	return true, nil
end

function Changed:add(what, before, rows)
	--: is(what, String); is(before, Optional(tables.Row)); is(rows, List(List(Value)))
	--: returns(Optional(List(String)), Optional(String))
	local problem, parts = self:why_not(), {}
	--: is(parts, List(Part))
	if problem then return nil, problem end
	local keys, why = new_parts(self, before, rows, parts)
	if why then return nil, why end
	if #parts > 0 then do_now(self, what, parts) end
	return keys, nil
end

function Changed:remove(what, rows, next_key)
	--: is(what, String); is(rows, List(tables.Row)); is(next_key, Optional(String))
	--: returns(Optional(Boolean), Optional(String))
	local problem, parts = self:why_not(), {}
	--: is(parts, List(Part))
	if problem then return nil, problem end
	for i, row in ipairs(rows) do
		if row.unsaved and row.unsaved.discriminator == "removed" then continue end
		if not self.source.removes and not is_new(row.key) then return nil, "rows can't be deleted here, only cleared" end
		local following, source = rows[i + 1], self.sources[row]
		parts[#parts + 1] = { discriminator = "row", key = row.key, values = is_new(row.key) and row.values or source and source.values or row.values, next_key = following and following.key or next_key or "", at = row.sort_position or 0, is_added = false }
	end
	if #parts > 0 then do_now(self, what, parts) end
	return true, nil
end

function Changed:find_step_name(is_forth)
	--: is(is_forth, Boolean)
	--: returns(Optional(String))
	local steps = is_forth and self.undone or self.done
	local step = steps[#steps]
	return step and step.what
end
function Changed:can(is_forth)
	--: is(is_forth, Boolean)
	--: returns(Boolean)
	return not self.is_saving and self:find_step_name(is_forth) ~= nil
end
function Changed:undo_or_redo(is_forth)
	--: is(is_forth, Boolean)
	--: returns(Optional(String), Optional(Number))
	if not self:can(is_forth) then return nil, nil end
	local from, to = is_forth and self.undone or self.done, is_forth and self.done or self.undone
	local step = table.remove(from)
	if not step then return nil, nil end
	to[#to + 1] = step
	make(self, step, is_forth)
	local part = step.parts[1]
	if not part then return nil, nil end
	if part.discriminator == "cell" then return part.key, part.column else return part.key, 1 end
end

-- Back to what is in the file, as one step that can be undone.
function Changed:discard(what)
	--: is(what, String)
	--: returns(Optional(Boolean), Optional(String))
	local parts, problem = {}, self:why_not()
	--: is(parts, List(Part))
	if problem then return nil, problem end
	for key, entry in pairs(self.entries) do
		for _, column in ipairs(by_number(entry.values)) do
			local before, after = entry.values[column], entry.was[column]
			if before ~= nil and after ~= nil then parts[#parts + 1] = { discriminator = "cell", key = key, column = column, before = before, after = after } end
		end
		if entry.is_removed then
			local values, last = {}, by_number(entry.was)
			--: is(values, List(Value))
			for column = 1, last[#last] or 0 do values[column] = tables.value_or_nothing(entry.was[column]) end
			parts[#parts + 1] = { discriminator = "row", key = key, values = values, next_key = "", at = 0, is_added = true }
		end
	end
	for _, group in ipairs(self.groups) do
		for i, one in ipairs(group.rows) do
			local following = group.rows[i + 1]
			parts[#parts + 1] = { discriminator = "row", key = one.key, values = one.values, next_key = following and following.key or group.before, at = group.at, is_added = false }
		end
	end
	if #parts > 0 then do_now(self, what, parts) end
	return true, nil
end

-- For whoever writes them somewhere else than into this file.
function Changed:changes()
	--: returns(tables.TableChanges)
	return changes_now(self)
end

function Changed:create_table_editor()
	--: returns(tables.TableEditor)
	return { set = function(what, puts, added) return self:set(what, puts, added) end, insert_rows = function(what, before, rows) return self:add(what, before, rows) end, remove = function(what, rows, next_key) return self:remove(what, rows, next_key) end,
		table = function() return self.table end, renew = function(row) return self:renew(row) end, find_current_key = function(key) return self:called(key) end }
end

function Changed:count()
	--: returns(Number)
	local count = count_new(self)
	for _ in pairs(self.entries) do count = count + 1 end
	return count
end

-- Saving ----------------------------------------------------------------------------------------------------------------------------

-- told(the key of the only row that is as this one was, or nil)
local function find_again(self, fresh, entry, steps, told)
	--: is(self, Changed); is(fresh, tables.Table); is(entry, Entry); is(steps, results.OperationSequence); is(told, Function({ Optional(String) }, {}))
	--: returns()
	local conditions = {}
	--: is(conditions, List(property.Condition))
	for _, column in ipairs(by_number(entry.was)) do
		local was, own = tables.value_or_nothing(entry.was[column]), fresh.columns[column]
		if type(was) == "string" and was ~= "" and #was < 1000 and own and #conditions < 3 then conditions[#conditions + 1] = { discriminator = "text is", name = own.id, text = was } end
	end
	if #conditions == 0 then return told(nil) end
	steps.set_current_operation(fresh.read_rows({ conditions = conditions, order = {}, row_position = { discriminator = "first" }, count = 50 }, function(heard)
		--: is(heard, results.Result(tables.RowPage))
		if heard.discriminator ~= "done" then return told(nil) end
		local found, count = nil, 0
		--: is(found, Optional(String))
		for _, row in ipairs(heard.value.rows) do
			local is_same = true
			for column, was in pairs(entry.was) do is_same = is_same and tables.is_same_value(tables.value_or_nothing(row.values[column]), was) end
			if is_same then found, count = row.key, count + 1 end
		end
		told(count == 1 and heard.value.is_last and found or nil)
	end))
end

function Changed:check_for_conflicts(told)
	--: is(told, results.ResultCallback(Number))
	--: returns(results.Operation)
	local steps, keys = results.create_operation_sequence(), {}
	--: is(keys, List(String))
	for key in pairs(self.entries) do keys[#keys + 1] = key end
	table.sort(keys)
	local function heard_table(opened)
		--: is(opened, results.Result(tables.Table))
		if opened.discriminator ~= "done" then return told(opened) end
		local fresh = opened.value
		if #fresh.columns ~= #self.source.columns then return told(results.failed("the columns of this table have changed")) end
		local function go(i)
			--: is(i, Number)
			--: returns()
			local key = keys[i]
			if not key then
				use(self, fresh)
				note(self)
				tell(self, "table")
				return told(results.success(self.conflict_count))
			end
			steps.set_current_operation(fresh.read_rows({ conditions = {}, order = {}, row_position = { discriminator = "from", key = key }, count = 1 }, function(heard)
				--: is(heard, results.Result(tables.RowPage))
				if heard.discriminator == "stopped" or heard.discriminator == "not now" then return told(heard) end
				local row, entry = heard.discriminator == "done" and heard.value.rows[1] or nil, self.entries[key]
				if entry then
					entry.others, entry.is_gone = {}, not row or row.key ~= key
					local has_same = false
					if row and row.key == key then
						for _, column in ipairs(by_number(entry.was)) do
							local now = tables.value_or_nothing(row.values[column])
							local was = tables.value_or_nothing(entry.was[column])
							if not tables.is_same_value(now, was) then entry.others[column] = now elseif tables.get_value_type(was) ~= "nothing" then has_same = true end
						end
					end
					if fresh.are_keys_places and (entry.is_gone or not has_same) and next(entry.was) ~= nil then
						return find_again(self, fresh, entry, steps, function(found)
							if found and (found == key or not self.entries[found]) then
								entry.others, entry.is_gone = {}, false
								if found ~= key then
									self.entries[key], self.entries[found] = nil, entry
									rename_steps(self, key, found)
									for _, group in ipairs(self.groups) do if group.before == key then group.before = found end end
								end
							end
							go(i + 1)
						end)
					end
				end
				go(i + 1)
			end))
		end
		go(1)
	end
	--: is(heard_table, results.ResultCallback(tables.Table))
	-- What is opened is as it was when it was listed.
	steps.set_current_operation(self.o.tables.list(function(listed)
		--: is(listed, results.Result(tables.Listing))
		if listed.discriminator ~= "done" then return told(listed) end
		steps.set_current_operation(self.o.tables.open(self.source.name, heard_table))
	end))
	return steps.operation
end

function Changed:resolve_conflicts(keys, is_ours)
	--: is(keys, Optional(List(String))); is(is_ours, Boolean)
	--: returns()
	local meant = keys or {}
	--: is(meant, List(String))
	if not keys then for key in pairs(self.entries) do meant[#meant + 1] = key end end
	for _, key in ipairs(meant) do
		local entry = self.entries[key]
		if entry and (entry.is_gone or next(entry.others) ~= nil) then
			if entry.is_gone or not is_ours then self.entries[key] = nil
			else
				for column, value in pairs(entry.others) do entry.was[column] = value end
				entry.others = {}
			end
		end
	end
	-- They say what the values were before, which isn't so any more.
	self.done, self.undone = {}, {}
	note(self)
	find_out(self)
	tell(self, "cells")
end

function Changed:called(key)
	--: is(key, String)
	--: returns(Optional(String))
	local names = self.names
	if not names then return key end
	local other = names.others[key]
	if other then return other end
	if names.removed[key] then return nil end
	local number, by = tonumber(key), 0
	if not number or #names.moved == 0 then return key end
	for _, one in ipairs(names.moved) do if number >= one.from then by = one.by end end
	return ("%d"):format(number + by)
end

-- It's in the file now, so nothing lies over it any more, and the steps to undo are about rows that are called as they are now.
local function is_written(self, written, called)
	--: is(self, Changed); is(written, tables.TableChanges); is(called, Optional(tables.Called))
	--: returns()
	local names = { others = {}, moved = {}, removed = {} } --: is(names, Names)
	if called then for key, other in pairs(called.others) do names.others[key] = other end names.moved = called.moved end
	local number = 0
	for _, group in ipairs(self.groups) do for _, one in ipairs(group.rows) do
		number = number + 1
		names.others[one.key] = called and called.added[number] or nil
	end end
	for _, one in ipairs(written.removed) do names.removed[one.key] = true end
	self.names = names
	local gone = {}
	--: is(gone, Map(String, String))
	local function now_called(key)
		--: is(key, String)
		--: returns(String)
		if key == "" or key:sub(1, #GONE) == GONE then return key end
		local own = self:called(key)
		-- New ones that were taken back before stay what they were.
		if own then return own end
		local known = gone[key]
		if known then return known end
		self.last_new = self.last_new + 1
		local made = GONE .. ("%d"):format(self.last_new)
		gone[key] = made
		return made
	end
	for _, steps in ipairs({ self.done, self.undone }) do for _, step in ipairs(steps) do for _, part in ipairs(step.parts) do
		part.key = now_called(part.key)
		if part.discriminator == "row" then part.next_key = now_called(part.next_key) else continue end
	end end end
	self.entries, self.groups, self.data_losses, self.is_lost_known = {}, {}, {}, true
	note(self)
end

local function save(all, told)
	--: is(all, List(Changed)); is(told, results.ResultCallback(results.NoValue))
	--: returns(results.Operation)
	local meant, steps, first = {}, results.create_operation_sequence(), all[1]
	--: is(meant, List(Changed))
	if not first then error("nothing to save", 0) end
	local options = first.o
	local change = options.tables.change
	for _, one in ipairs(all) do
		local problem = one:why_not()
		if problem then return results.deliver_later(options.event_loop, told, results.failed(problem)) end
		if one.conflict_count > 0 then return results.deliver_later(options.event_loop, told, results.failed("Another app changed some of these rows. Choose which version to keep first.")) end
		if one:count() > 0 then meant[#meant + 1] = one end
	end
	if #meant == 0 or not change then return results.deliver_later(options.event_loop, told, results.success_without_value) end
	for _, one in ipairs(all) do one.is_saving = true end
	local function finish(result)
		--: is(result, results.Result(results.NoValue))
		--: returns()
		for _, one in ipairs(all) do
			one.is_saving = false
			tell(one, "said")
		end
		told(result)
	end
	-- What others have written since is only known after looking at each of them again.
	local function check(i, others, next_)
		--: is(i, Number); is(others, Number); is(next_, Function({ Number }, {}))
		--: returns()
		local one = all[i]
		if not one then return next_(others) end
		steps.set_current_operation(one:check_for_conflicts(function(checked) check(i + 1, others + (checked.discriminator == "done" and checked.value or 0), next_) end))
	end
	local function write()
		--: returns()
		local written = {}
		--: is(written, List(tables.TableChanges))
		for i, one in ipairs(meant) do written[i] = changes_now(one) end
		steps.set_current_operation(change(written, function(changed)
			--: is(changed, results.Result(List(tables.Called)))
			if changed.discriminator ~= "done" then
				if changed.discriminator ~= "failed" then return finish(changed) end
				return check(1, 0, function(others)
					if others > 0 then return finish(results.failed(others == 1 and "Not saved: another app changed 1 of these rows." or ("Not saved: another app changed %d of these rows."):format(others))) end
					finish(changed)
				end)
			end
			for i, one in ipairs(meant) do
				local own = written[i]
				if own then is_written(one, own, changed.value[i]) end
			end
			-- The others were opened before the file was replaced, too.
			local function open(i)
				--: is(i, Number)
				--: returns()
				local one = all[i]
				if not one then return finish(results.success_without_value) end
				steps.set_current_operation(options.tables.open(one.source.name, function(opened)
					--: is(opened, results.Result(tables.Table))
					-- What is seen is out of date then, but all is saved.
					if opened.discriminator == "done" then use(one, opened.value) else one.is_lost_known = true end
					tell(one, "table")
					open(i + 1)
				end))
			end
			open(1)
		end))
	end
	local untold = {}
	--: is(untold, List(results.DataLoss))
	local function look(i)
		--: is(i, Number)
		--: returns()
		local one = meant[i]
		if not one then
			local loss = untold[1]
			if loss then return finish(results.failed("Not saved. Saving removes " .. loss.lost_item_description .. ". Save again to confirm.")) end
			return write()
		end
		if one.is_lost_known then return look(i + 1) end
		local running = ask_what_is_lost(one, function(lost)
			if lost.discriminator ~= "done" then return finish(lost) end
			if not same_losses(one.data_losses, lost.value) then for _, each in ipairs(lost.value) do untold[#untold + 1] = each end end
			one.data_losses, one.is_lost_known = lost.value, true
			look(i + 1)
		end)
		if running then steps.set_current_operation(running) end
	end
	look(1)
	return steps.operation
end

function Changed:save(told)
	--: is(told, results.ResultCallback(results.NoValue))
	--: returns(results.Operation)
	return save({ self }, told)
end

-- Over a new start --------------------------------------------------------------------------------------------------------------------

local function fields_of(value)
	--: is(value, Optional(json.Json))
	--: returns(Map(String, json.Json))
	if type(value) == "table" then if value.discriminator == "object" then return value.fields else return {} end end
	return {}
end
local function items_of(value)
	--: is(value, Optional(json.Json))
	--: returns(List(json.Json))
	if type(value) == "table" then if value.discriminator == "list" then return value.items else return {} end end
	return {}
end

local function map_to_json(map)
	--: is(map, Map(Number, Value))
	--: returns(json.Json)
	local fields = {}
	--: is(fields, Map(String, json.Json))
	for column, value in pairs(map) do fields[("%d"):format(column)] = to_json(value) end
	return { discriminator = "object", fields = fields }
end
local function map_from_json(value)
	--: is(value, Optional(json.Json))
	--: returns(Map(Number, Value))
	local out = {}
	--: is(out, Map(Number, Value))
	for name, one in pairs(fields_of(value)) do
		local column = tonumber(name)
		if column then out[column] = from_json(one) end
	end
	return out
end

function Changed:serialize_state()
	--: returns(Optional(json.Json))
	if self:count() == 0 then return nil end
	local rows, news = {}, {}
	--: is(rows, Map(String, json.Json)); is(news, List(json.Json))
	for key, entry in pairs(self.entries) do rows[key] = { discriminator = "object", fields = { was = map_to_json(entry.was), values = map_to_json(entry.values), removed = entry.is_removed } } end
	for _, group in ipairs(self.groups) do
		for _, one in ipairs(group.rows) do
			local values = {}
			--: is(values, List(json.Json))
			for i, value in ipairs(one.values) do values[i] = to_json(value) end
			news[#news + 1] = { discriminator = "object", fields = { before = group.before, at = group.at, values = { discriminator = "list", items = values } } }
		end
	end
	return { discriminator = "object", fields = { rows = { discriminator = "object", fields = rows }, new = { discriminator = "list", items = news } } }
end

local function take_back(self, saved)
	--: is(self, Changed); is(saved, Optional(json.Json))
	--: returns()
	local all = fields_of(saved)
	for key, one in pairs(fields_of(all.rows)) do
		local fields = fields_of(one)
		self.entries[key] = { was = map_from_json(fields.was), values = map_from_json(fields.values), others = {}, is_removed = fields.removed == true, is_gone = false }
	end
	for _, one in ipairs(items_of(all.new)) do
		local fields, own = fields_of(one), {}
		--: is(own, List(Value))
		for i, value in ipairs(items_of(fields.values)) do own[i] = from_json(value) end
		local before, at = fields.before, fields.at
		local group = group_of(self, type(before) == "string" and before or "", type(at) == "number" and at or 0)
		self.last_new = self.last_new + 1
		group.rows[#group.rows + 1] = { key = NEW .. ("%d"):format(self.last_new), values = own }
	end
	note(self)
	find_out(self)
end

--: Names = { others = Map(String, String), moved = List(tables.Moved), removed = Set(String) }
function M.new(o)
	--: is(o, Options)
	--: returns(Changed)
	local self = setmetatable({ o = o, source = o.table, table = o.table, entries = {}, groups = {}, groups_at = {}, has_cells = false, done = {}, undone = {}, last_new = 0, data_losses = {}, is_lost_known = true, conflict_count = 0, is_saving = false, version = 0, names = nil,
		sources = weak_map(), firsts = weak_map(), last_of = weak_map() }, Changed)
	--: is(self.source, tables.Table); is(self.table, tables.Table); is(self.entries, Map(String, Entry)); is(self.groups, List(Group)); is(self.groups_at, Map(String, Group)); is(self.done, List(Step)); is(self.undone, List(Step)); is(self.data_losses, List(results.DataLoss)); is(self.names, Optional(Names))
	--: is(self.sources, Map(tables.Row, tables.Row)); is(self.firsts, Map(tables.Row, Number)); is(self.last_of, Map(tables.Row, Number))
	use(self, o.table)
	take_back(self, o.saved_state)
	return self
end

M.Changed, M.save = Changed, save

return M
