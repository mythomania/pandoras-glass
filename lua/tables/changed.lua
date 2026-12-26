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
local copied = require("tables.copied")
local json = require("web.json")
local number_format = require("tables.number_format")
local property = require("finding.property")
local results = require("results")
local tables = require("tables.table")

local M = {}

local to_json, from_json = copied.to_json, copied.from_json

--: local Value = tables.Value
--: What = OneOf("cells", "rows", "table", "said")
--: Options = { tools = results.Tools, tables = tables.Tables, table = tables.Table, is_seen = Function({ What }, {}), saved = Optional(json.Json) }
-- A row that is there. was: what was seen of it, by column; values: what is another one here. others: what is there now instead of what was seen. is_gone: it isn't there any more
--: Entry = { was = Map(Number, Value), values = Map(Number, Value), others = Map(Number, Value), is_removed = Boolean, is_gone = Boolean }
-- A row that isn't there yet.
--: New = { key = String, values = List(Value) }
-- Those that stand before one row, or, for "", at the end. at: that of the row, as it was told last
--: Group = { before = String, at = Number, rows = List(New) }
--: CellPart = { is = "cell", key = String, column = Number, before = Value, after = Value }
-- is_added: by the step; otherwise it removes it. next_key: the row that it stands before, or "".
--: RowPart = { is = "row", key = String, values = List(Value), next_key = String, at = Number, is_added = Boolean }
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
	--: is(self, Changed); is(what, What)
	self.o.is_seen(what)
end
--: is_function(tell, { Changed, What }, {})

local function is_new(key)
	--: is(key, String)
	return key:sub(1, #NEW) == NEW
end
--: is_function(is_new, { String }, { Boolean })
M.is_new = is_new

local function group_of(self, before, at)
	--: is(self, Changed); is(before, String); is(at, Number)
	for _, one in ipairs(self.groups) do if one.before == before then return one end end
	local made = { before = before, at = at, rows = {} } --: is(made, Group)
	self.groups[#self.groups + 1] = made
	return made
end
--: is_function(group_of, { Changed, String, Number }, { Group })

local function find_new(self, key)
	--: is(self, Changed); is(key, String)
	for _, group in ipairs(self.groups) do for i, one in ipairs(group.rows) do if one.key == key then return one, group, i end end end
	return nil, nil, nil
end
--: is_function(find_new, { Changed, String }, { Optional(New), Optional(Group), Optional(Number) })

-- Rows as they are seen -------------------------------------------------------------------------------------------------------------

local function look_over(self, look, value, is_changed)
	--: is(self, Changed); is(look, Optional(tables.Look)); is(value, Optional(Value)); is(is_changed, Boolean)
	local is_old = false
	if not is_changed and self.has_cells and type(value) == "table" then if value.is == "formula" then is_old = value.result ~= nil else is_old = false end end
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
	return { text = text, fill = look and look.fill, ink = ink, is_bold = look and look.is_bold, is_slanted = look and look.is_slanted, align = look and look.align, upright = look and look.upright, is_wrapped = look and look.is_wrapped, format = look and look.format, is_old = is_old or nil }
end
--: is_function(look_over, { Changed, Optional(tables.Look), Optional(Value), Boolean }, { tables.Look })

-- source: as the table told it. first: the column that its values begin with
local function over(self, source, first)
	--: is(self, Changed); is(source, tables.Row); is(first, Number)
	local entry, has_old = self.entries[source.key], false
	if not entry and self.has_cells then for _, value in ipairs(source.values) do if type(value) == "table" then if value.is == "formula" then has_old = true else has_old = has_old end end end end
	local out = source --: is(out, tables.Row)
	if entry or has_old then
		local values, looks, columns = {}, {}, {}
		--: is(values, List(Value)); is(looks, List(tables.Look)); is(columns, Set(Number))
		local count = #source.values
		if entry then for column in pairs(entry.values) do if column >= first and column <= (self.last_of[source] or first + count - 1) then count = math.max(count, column - first + 1) end end end
		for i = 1, count do
			local column = first + i - 1
			local own = entry and entry.values[column]
			local is_changed = own ~= nil
			local value = tables.given(source.values[i])
			if own ~= nil then value = own end
			values[i], looks[i] = value, look_over(self, source.looks and source.looks[i], value, is_changed)
			if is_changed then columns[column] = true end
		end
		local unsaved = nil
		--: is(unsaved, Optional(tables.Unsaved))
		if entry then unsaved = { is = entry.is_removed and "removed" or "changed", columns = columns, others = entry.others } end
		out = { key = source.key, at = source.at, number = source.number, values = values, looks = looks, is_hidden = source.is_hidden, high = source.high, is_high_fixed = source.is_high_fixed, unsaved = unsaved }
	end
	self.sources[out], self.firsts[out] = source, first
	return out
end
--: is_function(over, { Changed, tables.Row, Number }, { tables.Row })

local function new_row(self, one, at, first, last)
	--: is(self, Changed); is(one, New); is(at, Number); is(first, Number); is(last, Number)
	local values = {}
	--: is(values, List(Value))
	for column = first, math.min(last, #one.values) do values[#values + 1] = tables.given(one.values[column]) end
	local row = { key = one.key, at = at, number = nil, values = values, looks = nil, is_hidden = nil, unsaved = { is = "new", columns = {}, others = {} } } --: is(row, tables.Row)
	self.firsts[row], self.last_of[row] = first, last
	return row
end
--: is_function(new_row, { Changed, New, Number, Number, Number }, { tables.Row })

function Changed:renew(row)
	--: is(row, tables.Row)
	local first = self.firsts[row] or 1
	if is_new(row.key) then
		local one = find_new(self, row.key)
		return one and new_row(self, one, row.at or 0, first, self.last_of[row] or #self.table.columns) or row
	end
	return over(self, self.sources[row] or row, first)
end
--: is_function(Changed.renew, { Changed, tables.Row }, { tables.Row })

-- The rows of a question, with the new ones among them.
local function read_rows(self, asked, told)
	--: is(self, Changed); is(asked, tables.Asked); is(told, results.Told(tables.Rows))
	local source, place = self.source, asked.place
	local first, last = asked.from_column or 1, asked.to_column or #source.columns
	local is_plain = #asked.conditions == 0 and #asked.order == 0
	-- Those before a row, or at the end. In another order than that of the table all of them are at the end.
	local function news_before(key)
		--: is(key, String)
		local all = {}
		--: is(all, List(New))
		for _, group in ipairs(self.groups) do
			if is_plain and group.before == key or not is_plain and key == "" then for _, one in ipairs(group.rows) do all[#all + 1] = one end end
		end
		return all
	end
	--: is_function(news_before, { String }, { List(New) })
	local from, is_down = place.key, place.is == "before" or place.is == "last"
	-- A new row stands for the row that it's put before.
	local own, group = nil, nil
	--: is(own, Optional(New)); is(group, Optional(Group))
	if from then own, group = find_new(self, from) end
	local instead = place --: is(instead, tables.Place)
	if from and not own and is_new(from) then instead = { is = is_down and "last" or "first" } end
	if own and group then
		if not is_plain or group.before == "" then instead = { is = "last" } elseif is_down then instead = { is = "before", key = group.before } else instead = { is = "from", key = group.before } end
	end
	local count = math.max(1, asked.count)
	return source.read_rows({ conditions = asked.conditions, order = asked.order, place = instead, count = count, from_column = asked.from_column, to_column = asked.to_column }, function(heard)
		if heard.is ~= "done" then return told(heard) end
		local rows, all = heard.value, {}
		--: is(all, List(tables.Row))
		local function add_news(key, at, before_at)
			--: is(key, String); is(at, Optional(Number)); is(before_at, Number)
			local news = news_before(key)
			for i, one in ipairs(news) do all[#all + 1] = new_row(self, one, at and at - 1 + i / (#news + 1) or before_at + i, first, last) end
		end
		--: is_function(add_news, { String, Optional(Number), Number }, {})
		for i, row in ipairs(rows.rows) do
			self.last_of[row] = last
			-- What is asked for begins with this one, and those before it aren't behind it.
			local is_start = i == 1 and instead.is == "from" and not own and row.key == from
			if not is_start then add_news(row.key, row.at or 0, 0) end
			local held = is_plain and self.groups_at[row.key] or nil
			if held then held.at = row.at or 0 end
			all[#all + 1] = over(self, row, first)
		end
		local is_first, is_last, start, stop = rows.is_first, rows.is_last, 1, #all
		if #rows.rows > 0 and rows.is_first and instead.is == "from" and not own and #news_before(from or "") > 0 then is_first = false end
		if instead.is == "before" then
			-- Those that stand right before the row that is asked about.
			local held = self.groups_at[instead.key or ""]
			local final = rows.rows[#rows.rows]
			add_news(instead.key or "", held and held.at or final and (final.at or 0) + 1 or 0, 0)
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
					if place.is == "after" then start, is_first = i + 1, false elseif place.is == "from" then start, is_first = i, is_first and i == 1 else stop, is_last = i - 1, false end
				end
			end
		end
		if stop - start + 1 > count then
			if is_down then start, is_first = stop - count + 1, false else stop, is_last = start + count - 1, false end
		end
		local out = {}
		--: is(out, List(tables.Row))
		for i = start, stop do out[#out + 1] = all[i] end
		local found = { rows = out, from = rows.from, to = rows.to, is_first = is_first, is_last = is_last } --: is(found, tables.Rows)
		told(results.done(found))
	end)
end
--: is_function(read_rows, { Changed, tables.Asked, results.Told(tables.Rows) }, { results.Running })

local function count_new(self)
	--: is(self, Changed)
	local count = 0
	for _, group in ipairs(self.groups) do count = count + #group.rows end
	return count
end
--: is_function(count_new, { Changed }, { Number })

-- What can be derived from the entries and is asked for each row.
local function note(self)
	--: is(self, Changed)
	self.has_cells, self.groups_at, self.others = false, {}, 0
	for key, entry in pairs(self.entries) do
		if next(entry.values) == nil and not entry.is_removed then self.entries[key] = nil
		else
			self.has_cells = true
			if entry.is_gone or next(entry.others) ~= nil then self.others = self.others + 1 end
		end
	end
	for i = #self.groups, 1, -1 do
		local group = self.groups[i]
		if group and #group.rows == 0 then table.remove(self.groups, i) elseif group then self.groups_at[group.before], self.has_cells = group, true end
	end
end
--: is_function(note, { Changed }, {})

local function use(self, source)
	--: is(self, Changed); is(source, tables.Table)
	self.source = source
	local own = { name = source.name, columns = source.columns, kinds = source.kinds, adds = source.adds, removes = source.removes, are_keys_places = source.are_keys_places, is_first_row_names = source.is_first_row_names, read_shape = source.read_shape, read_extras = source.read_extras,
		read_rows = function(asked, told)
			--: is(asked, tables.Asked); is(told, results.Told(tables.Rows))
			return read_rows(self, asked, told)
		end, count_rows = function(conditions, told)
			--: is(conditions, List(property.Condition)); is(told, results.Told(Number))
			return source.count_rows(conditions, function(counted) told(counted.is == "done" and results.done(counted.value + count_new(self)) or counted) end)
		end } --: is(own, tables.Table)
	self.table = own
end
--: is_function(use, { Changed, tables.Table }, {})

-- What is to be written -------------------------------------------------------------------------------------------------------------

local function by_number(map)
	--: is(map, Map(Number, Value))
	local out = {}
	--: is(out, List(Number))
	for column in pairs(map) do out[#out + 1] = column end
	table.sort(out)
	return out
end
--: is_function(by_number, { Map(Number, Value) }, { List(Number) })

-- As tables.Tables.change takes it. All that was seen of a row goes with it, so that nothing is written into a row that is another one by now.
local function changes_now(self)
	--: is(self, Changed)
	local out = { table_name = self.source.name, changed = {}, added = {}, removed = {} } --: is(out, tables.Changes)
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
				local was = tables.given(entry.was[column])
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
--: is_function(changes_now, { Changed }, { tables.Changes })

local function ask_what_is_lost(self, done)
	--: is(self, Changed); is(done, results.Told(List(results.Loss)))
	local what_is_lost, none = self.o.tables.what_is_lost, {}
	--: is(none, List(results.Loss))
	if what_is_lost then return what_is_lost({ changes_now(self) }, done) end
	done(results.done(none))
	return nil
end
--: is_function(ask_what_is_lost, { Changed, results.Told(List(results.Loss)) }, { Optional(results.Running) })

local function same_losses(a, b)
	--: is(a, List(results.Loss)); is(b, List(results.Loss))
	local known = {}
	--: is(known, Set(String))
	for _, one in ipairs(a) do known[one.what .. "\0" .. one.why] = true end
	for _, one in ipairs(b) do if not known[one.what .. "\0" .. one.why] then return false end end
	return true
end
--: is_function(same_losses, { List(results.Loss), List(results.Loss) }, { Boolean })

-- Soon, unless something is changed again until then.
local function find_out(self)
	--: is(self, Changed)
	self.version, self.is_lost_known = self.version + 1, false
	local version = self.version
	if not self.has_cells then self.lost, self.is_lost_known = {}, true return end
	self.o.tools.wake(function()
		if version ~= self.version or self.is_saving then return end
		ask_what_is_lost(self, function(told)
			if version ~= self.version or told.is ~= "done" then return end
			self.lost, self.is_lost_known = told.value, true
			tell(self, "said")
		end)
	end, self.o.tools.now_ms() + QUIET_MS)
end
--: is_function(find_out, { Changed }, {})

-- Steps -----------------------------------------------------------------------------------------------------------------------------

local function entry_of(self, key)
	--: is(self, Changed); is(key, String)
	local known = self.entries[key]
	if known then return known end
	local made = { was = {}, values = {}, others = {}, is_removed = false, is_gone = false } --: is(made, Entry)
	self.entries[key] = made
	return made
end
--: is_function(entry_of, { Changed, String }, { Entry })

local function rename_steps(self, from, to)
	--: is(self, Changed); is(from, String); is(to, String)
	for _, steps in ipairs({ self.done, self.undone }) do for _, step in ipairs(steps) do for _, part in ipairs(step.parts) do
		if part.key == from then part.key = to end
		if part.is == "row" then if part.next_key == from then part.next_key = to end else continue end
	end end end
end
--: is_function(rename_steps, { Changed, String, String }, {})

local function set_cell(self, key, column, from, to)
	--: is(self, Changed); is(key, String); is(column, Number); is(from, Value); is(to, Value)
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
	if tables.same(was, to) then entry.values[column] = nil else entry.values[column] = to end
end
--: is_function(set_cell, { Changed, String, Number, Value, Value }, {})

-- Puts a row there, or takes it away.
local function set_row(self, part, is_there)
	--: is(self, Changed); is(part, RowPart); is(is_there, Boolean)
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
--: is_function(set_row, { Changed, RowPart, Boolean }, {})

local function make(self, step, is_forth)
	--: is(self, Changed); is(step, Step); is(is_forth, Boolean)
	local has_rows, count = false, #step.parts
	for i = 1, count do
		local part = step.parts[is_forth and i or count + 1 - i]
		if part then
			if part.is == "cell" then set_cell(self, part.key, part.column, is_forth and part.before or part.after, is_forth and part.after or part.before)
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
--: is_function(make, { Changed, Step, Boolean }, {})

local function do_now(self, what, parts)
	--: is(self, Changed); is(what, String); is(parts, List(Part))
	local step = { what = what, parts = parts } --: is(step, Step)
	self.done[#self.done + 1], self.undone = step, {}
	if #self.done > STEPS then table.remove(self.done, 1) end
	make(self, step, true)
end
--: is_function(do_now, { Changed, String, List(Part) }, {})

function Changed:why_not()
	if self.is_saving then return "it's being saved" end
	if not self.o.tables.change then return "this can't be changed here" end
	return nil
end
--: is_function(Changed.why_not, { Changed }, { Optional(String) })

-- Adds to parts what makes these rows, and tells their keys.
local function new_parts(self, before, rows, parts)
	--: is(self, Changed); is(before, Optional(tables.Row)); is(rows, List(List(Value))); is(parts, List(Part))
	local keys = {}
	--: is(keys, List(String))
	if not self.source.adds then return keys, "rows can't be added here" end
	if before and self.source.adds ~= "anywhere" and not is_new(before.key) then before = nil end
	for i, values in ipairs(rows) do
		local problem = tables.problem_of(self.source.name, self.source.kinds, values)
		if problem then return keys, problem end
		self.last_new = self.last_new + 1
		keys[i] = NEW .. ("%d"):format(self.last_new)
		parts[#parts + 1] = { is = "row", key = keys[i] or "", values = values, next_key = before and before.key or "", at = before and before.at or 0, is_added = true }
	end
	return keys, nil
end
--: is_function(new_parts, { Changed, Optional(tables.Row), List(List(Value)), List(Part) }, { List(String), Optional(String) })

function Changed:set(what, puts, added)
	--: is(what, String); is(puts, List(tables.Put)); is(added, Optional(List(List(Value))))
	local problem, parts = self:why_not(), {}
	--: is(parts, List(Part))
	if problem then return nil, problem end
	for _, put in ipairs(puts) do
		local column, row = self.source.columns[put.column], put.row
		if not column then return nil, "there is no such column" end
		if column.is_fixed then return nil, column.name .. " is calculated and can't be changed" end
		problem = tables.problem_of(self.source.name, self.source.kinds, { put.value })
		if problem then return nil, problem end
		if row.unsaved and row.unsaved.is == "removed" then return nil, "this row will be removed" end
		local before = tables.given(row.values[put.column - put.first + 1])
		if not tables.same(before, put.value) then
			parts[#parts + 1] = { is = "cell", key = row.key, column = put.column, before = before, after = put.value }
			local source = self.sources[row]
			if source and not is_new(row.key) then
				local entry = entry_of(self, row.key)
				for i = 1, math.max(#source.values, (self.last_of[source] or 0) - put.first + 1) do if entry.was[put.first + i - 1] == nil then entry.was[put.first + i - 1] = tables.given(source.values[i]) end end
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
--: is_function(Changed.set, { Changed, String, List(tables.Put), Optional(List(List(Value))) }, { Optional(Boolean), Optional(String) })

function Changed:add(what, before, rows)
	--: is(what, String); is(before, Optional(tables.Row)); is(rows, List(List(Value)))
	local problem, parts = self:why_not(), {}
	--: is(parts, List(Part))
	if problem then return nil, problem end
	local keys, why = new_parts(self, before, rows, parts)
	if why then return nil, why end
	if #parts > 0 then do_now(self, what, parts) end
	return keys, nil
end
--: is_function(Changed.add, { Changed, String, Optional(tables.Row), List(List(Value)) }, { Optional(List(String)), Optional(String) })

function Changed:remove(what, rows, next_key)
	--: is(what, String); is(rows, List(tables.Row)); is(next_key, Optional(String))
	local problem, parts = self:why_not(), {}
	--: is(parts, List(Part))
	if problem then return nil, problem end
	for i, row in ipairs(rows) do
		if row.unsaved and row.unsaved.is == "removed" then continue end
		if not self.source.removes and not is_new(row.key) then return nil, "rows can't be removed here, only emptied" end
		local following, source = rows[i + 1], self.sources[row]
		parts[#parts + 1] = { is = "row", key = row.key, values = is_new(row.key) and row.values or source and source.values or row.values, next_key = following and following.key or next_key or "", at = row.at or 0, is_added = false }
	end
	if #parts > 0 then do_now(self, what, parts) end
	return true, nil
end
--: is_function(Changed.remove, { Changed, String, List(tables.Row), Optional(String) }, { Optional(Boolean), Optional(String) })

function Changed:last(is_forth)
	--: is(is_forth, Boolean)
	local steps = is_forth and self.undone or self.done
	local step = steps[#steps]
	return step and step.what
end
--: is_function(Changed.last, { Changed, Boolean }, { Optional(String) })
function Changed:can(is_forth)
	--: is(is_forth, Boolean)
	return not self.is_saving and self:last(is_forth) ~= nil
end
--: is_function(Changed.can, { Changed, Boolean }, { Boolean })
function Changed:step(is_forth)
	--: is(is_forth, Boolean)
	if not self:can(is_forth) then return nil, nil end
	local from, to = is_forth and self.undone or self.done, is_forth and self.done or self.undone
	local step = table.remove(from)
	if not step then return nil, nil end
	to[#to + 1] = step
	make(self, step, is_forth)
	local part = step.parts[1]
	if not part then return nil, nil end
	if part.is == "cell" then return part.key, part.column else return part.key, 1 end
end
--: is_function(Changed.step, { Changed, Boolean }, { Optional(String), Optional(Number) })

-- Back to what is in the file, as one step that can be undone.
function Changed:discard(what)
	--: is(what, String)
	local parts, problem = {}, self:why_not()
	--: is(parts, List(Part))
	if problem then return nil, problem end
	for key, entry in pairs(self.entries) do
		for _, column in ipairs(by_number(entry.values)) do
			local before, after = entry.values[column], entry.was[column]
			if before ~= nil and after ~= nil then parts[#parts + 1] = { is = "cell", key = key, column = column, before = before, after = after } end
		end
		if entry.is_removed then
			local values, last = {}, by_number(entry.was)
			--: is(values, List(Value))
			for column = 1, last[#last] or 0 do values[column] = tables.given(entry.was[column]) end
			parts[#parts + 1] = { is = "row", key = key, values = values, next_key = "", at = 0, is_added = true }
		end
	end
	for _, group in ipairs(self.groups) do
		for i, one in ipairs(group.rows) do
			local following = group.rows[i + 1]
			parts[#parts + 1] = { is = "row", key = one.key, values = one.values, next_key = following and following.key or group.before, at = group.at, is_added = false }
		end
	end
	if #parts > 0 then do_now(self, what, parts) end
	return true, nil
end
--: is_function(Changed.discard, { Changed, String }, { Optional(Boolean), Optional(String) })

-- For whoever writes them somewhere else than into this file.
function Changed:changes() return changes_now(self) end
--: is_function(Changed.changes, { Changed }, { tables.Changes })

function Changed:writes()
	return { set = function(what, puts, added) return self:set(what, puts, added) end, add = function(what, before, rows) return self:add(what, before, rows) end, remove = function(what, rows, next_key) return self:remove(what, rows, next_key) end,
		table = function() return self.table end, renew = function(row) return self:renew(row) end, called = function(key) return self:called(key) end }
end
--: is_function(Changed.writes, { Changed }, { tables.Writes })

function Changed:count()
	local count = count_new(self)
	for _ in pairs(self.entries) do count = count + 1 end
	return count
end
--: is_function(Changed.count, { Changed }, { Number })

-- Saving ----------------------------------------------------------------------------------------------------------------------------

-- told(the key of the only row that is as this one was, or nil)
local function find_again(self, fresh, entry, steps, told)
	--: is(self, Changed); is(fresh, tables.Table); is(entry, Entry); is(steps, results.Steps); is(told, Function({ Optional(String) }, {}))
	local conditions = {}
	--: is(conditions, List(property.Condition))
	for _, column in ipairs(by_number(entry.was)) do
		local was, own = tables.given(entry.was[column]), fresh.columns[column]
		if type(was) == "string" and was ~= "" and #was < 1000 and own and #conditions < 3 then conditions[#conditions + 1] = { is = "text is", name = own.id, text = was } end
	end
	if #conditions == 0 then return told(nil) end
	steps.now(fresh.read_rows({ conditions = conditions, order = {}, place = { is = "first" }, count = 50 }, function(heard)
		--: is(heard, results.Result(tables.Rows))
		if heard.is ~= "done" then return told(nil) end
		local found, count = nil, 0
		--: is(found, Optional(String))
		for _, row in ipairs(heard.value.rows) do
			local is_same = true
			for column, was in pairs(entry.was) do is_same = is_same and tables.same(tables.given(row.values[column]), was) end
			if is_same then found, count = row.key, count + 1 end
		end
		told(count == 1 and heard.value.is_last and found or nil)
	end))
end
--: is_function(find_again, { Changed, tables.Table, Entry, results.Steps, Function({ Optional(String) }, {}) }, {})

function Changed:check(told)
	--: is(told, results.Told(Number))
	local steps, keys = results.steps(), {}
	--: is(keys, List(String))
	for key in pairs(self.entries) do keys[#keys + 1] = key end
	table.sort(keys)
	local function heard_table(opened)
		--: is(opened, results.Result(tables.Table))
		if opened.is ~= "done" then return told(opened) end
		local fresh = opened.value
		if #fresh.columns ~= #self.source.columns then return told(results.failed("the columns of this table are others now")) end
		local function go(i)
			--: is(i, Number)
			local key = keys[i]
			if not key then
				use(self, fresh)
				note(self)
				tell(self, "table")
				return told(results.done(self.others))
			end
			steps.now(fresh.read_rows({ conditions = {}, order = {}, place = { is = "from", key = key }, count = 1 }, function(heard)
				--: is(heard, results.Result(tables.Rows))
				if heard.is == "stopped" or heard.is == "not now" then return told(heard) end
				local row, entry = heard.is == "done" and heard.value.rows[1] or nil, self.entries[key]
				if entry then
					entry.others, entry.is_gone = {}, not row or row.key ~= key
					local has_same = false
					if row and row.key == key then
						for _, column in ipairs(by_number(entry.was)) do
							local now = tables.given(row.values[column])
							local was = tables.given(entry.was[column])
							if not tables.same(now, was) then entry.others[column] = now elseif tables.kind(was) ~= "nothing" then has_same = true end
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
		--: is_function(go, { Number }, {})
		go(1)
	end
	--: is(heard_table, results.Told(tables.Table))
	-- What is opened is as it was when it was listed.
	steps.now(self.o.tables.list(function(listed)
		--: is(listed, results.Result(tables.Listing))
		if listed.is ~= "done" then return told(listed) end
		steps.now(self.o.tables.open(self.source.name, heard_table))
	end))
	return steps.running
end
--: is_function(Changed.check, { Changed, results.Told(Number) }, { results.Running })

function Changed:settle(keys, is_ours)
	--: is(keys, Optional(List(String))); is(is_ours, Boolean)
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
--: is_function(Changed.settle, { Changed, Optional(List(String)), Boolean }, {})

function Changed:called(key)
	--: is(key, String)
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
--: is_function(Changed.called, { Changed, String }, { Optional(String) })

-- It's in the file now, so nothing lies over it any more, and the steps to undo are about rows that are called as they are now.
local function is_written(self, written, called)
	--: is(self, Changed); is(written, tables.Changes); is(called, Optional(tables.Called))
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
	--: is_function(now_called, { String }, { String })
	for _, steps in ipairs({ self.done, self.undone }) do for _, step in ipairs(steps) do for _, part in ipairs(step.parts) do
		part.key = now_called(part.key)
		if part.is == "row" then part.next_key = now_called(part.next_key) else continue end
	end end end
	self.entries, self.groups, self.lost, self.is_lost_known = {}, {}, {}, true
	note(self)
end
--: is_function(is_written, { Changed, tables.Changes, Optional(tables.Called) }, {})

local function save(all, told)
	--: is(all, List(Changed)); is(told, results.Told(results.Nothing))
	local meant, steps, first = {}, results.steps(), all[1]
	--: is(meant, List(Changed))
	if not first then error("nothing to save", 0) end
	local options = first.o
	local change = options.tables.change
	for _, one in ipairs(all) do
		local problem = one:why_not()
		if problem then return results.later(options.tools, told, results.failed(problem)) end
		if one.others > 0 then return results.later(options.tools, told, results.failed("Some of these rows were changed by another program. Choose which version to keep first.")) end
		if one:count() > 0 then meant[#meant + 1] = one end
	end
	if #meant == 0 or not change then return results.later(options.tools, told, results.nothing) end
	for _, one in ipairs(all) do one.is_saving = true end
	local function finish(result)
		--: is(result, results.Result(results.Nothing))
		for _, one in ipairs(all) do
			one.is_saving = false
			tell(one, "said")
		end
		told(result)
	end
	--: is_function(finish, { results.Result(results.Nothing) }, {})
	-- What others have written since is only known after looking at each of them again.
	local function check(i, others, next_)
		--: is(i, Number); is(others, Number); is(next_, Function({ Number }, {}))
		local one = all[i]
		if not one then return next_(others) end
		steps.now(one:check(function(checked) check(i + 1, others + (checked.is == "done" and checked.value or 0), next_) end))
	end
	--: is_function(check, { Number, Number, Function({ Number }, {}) }, {})
	local function write()
		local written = {}
		--: is(written, List(tables.Changes))
		for i, one in ipairs(meant) do written[i] = changes_now(one) end
		steps.now(change(written, function(changed)
			--: is(changed, results.Result(List(tables.Called)))
			if changed.is ~= "done" then
				if changed.is ~= "failed" then return finish(changed) end
				return check(1, 0, function(others)
					if others > 0 then return finish(results.failed(others == 1 and "Not saved: another program has changed one of these rows." or ("Not saved: another program has changed %d of these rows."):format(others))) end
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
				local one = all[i]
				if not one then return finish(results.nothing) end
				steps.now(options.tables.open(one.source.name, function(opened)
					--: is(opened, results.Result(tables.Table))
					-- What is seen is out of date then, but all is saved.
					if opened.is == "done" then use(one, opened.value) else one.is_lost_known = true end
					tell(one, "table")
					open(i + 1)
				end))
			end
			--: is_function(open, { Number }, {})
			open(1)
		end))
	end
	--: is_function(write, {}, {})
	local untold = {}
	--: is(untold, List(results.Loss))
	local function look(i)
		--: is(i, Number)
		local one = meant[i]
		if not one then
			local loss = untold[1]
			if loss then return finish(results.failed("Not saved yet. Saving removes " .. loss.what .. ". Save again to continue.")) end
			return write()
		end
		if one.is_lost_known then return look(i + 1) end
		local running = ask_what_is_lost(one, function(lost)
			if lost.is ~= "done" then return finish(lost) end
			if not same_losses(one.lost, lost.value) then for _, each in ipairs(lost.value) do untold[#untold + 1] = each end end
			one.lost, one.is_lost_known = lost.value, true
			look(i + 1)
		end)
		if running then steps.now(running) end
	end
	--: is_function(look, { Number }, {})
	look(1)
	return steps.running
end
--: is_function(save, { List(Changed), results.Told(results.Nothing) }, { results.Running })

function Changed:save(told) return save({ self }, told) end
--: is_function(Changed.save, { Changed, results.Told(results.Nothing) }, { results.Running })

-- Over a new start --------------------------------------------------------------------------------------------------------------------

local function fields_of(value)
	--: is(value, Optional(json.Json))
	if type(value) == "table" then if value.is == "object" then return value.fields else return {} end end
	return {}
end
--: is_function(fields_of, { Optional(json.Json) }, { Map(String, json.Json) })
local function items_of(value)
	--: is(value, Optional(json.Json))
	if type(value) == "table" then if value.is == "list" then return value.items else return {} end end
	return {}
end
--: is_function(items_of, { Optional(json.Json) }, { List(json.Json) })

local function map_to_json(map)
	--: is(map, Map(Number, Value))
	local fields = {}
	--: is(fields, Map(String, json.Json))
	for column, value in pairs(map) do fields[("%d"):format(column)] = to_json(value) end
	return { is = "object", fields = fields }
end
--: is_function(map_to_json, { Map(Number, Value) }, { json.Json })
local function map_from_json(value)
	--: is(value, Optional(json.Json))
	local out = {}
	--: is(out, Map(Number, Value))
	for name, one in pairs(fields_of(value)) do
		local column = tonumber(name)
		if column then out[column] = from_json(one) end
	end
	return out
end
--: is_function(map_from_json, { Optional(json.Json) }, { Map(Number, Value) })

function Changed:out()
	if self:count() == 0 then return nil end
	local rows, news = {}, {}
	--: is(rows, Map(String, json.Json)); is(news, List(json.Json))
	for key, entry in pairs(self.entries) do rows[key] = { is = "object", fields = { was = map_to_json(entry.was), values = map_to_json(entry.values), removed = entry.is_removed } } end
	for _, group in ipairs(self.groups) do
		for _, one in ipairs(group.rows) do
			local values = {}
			--: is(values, List(json.Json))
			for i, value in ipairs(one.values) do values[i] = to_json(value) end
			news[#news + 1] = { is = "object", fields = { before = group.before, at = group.at, values = { is = "list", items = values } } }
		end
	end
	return { is = "object", fields = { rows = { is = "object", fields = rows }, new = { is = "list", items = news } } }
end
--: is_function(Changed.out, { Changed }, { Optional(json.Json) })

local function take_back(self, saved)
	--: is(self, Changed); is(saved, Optional(json.Json))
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
--: is_function(take_back, { Changed, Optional(json.Json) }, {})

--: Names = { others = Map(String, String), moved = List(tables.Moved), removed = Set(String) }
function M.new(o)
	--: is(o, Options)
	local self = setmetatable({ o = o, source = o.table, table = o.table, entries = {}, groups = {}, groups_at = {}, has_cells = false, done = {}, undone = {}, last_new = 0, lost = {}, is_lost_known = true, others = 0, is_saving = false, version = 0, names = nil,
		sources = weak_map(), firsts = weak_map(), last_of = weak_map() }, Changed)
	--: is(self.source, tables.Table); is(self.table, tables.Table); is(self.entries, Map(String, Entry)); is(self.groups, List(Group)); is(self.groups_at, Map(String, Group)); is(self.done, List(Step)); is(self.undone, List(Step)); is(self.lost, List(results.Loss)); is(self.names, Optional(Names))
	--: is(self.sources, Map(tables.Row, tables.Row)); is(self.firsts, Map(tables.Row, Number)); is(self.last_of, Map(tables.Row, Number))
	use(self, o.table)
	take_back(self, o.saved)
	return self
end
--: is_function(M.new, { Options }, { Changed })

M.Changed, M.save = Changed, save

return M
