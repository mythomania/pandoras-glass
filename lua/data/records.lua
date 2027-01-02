-- A list of records in a file with data, as a table (tables.table): a row for each record, a column for each name in them. What is changed there becomes an edit of the text, so undoing and saving are the text's.
--
--   records.new({ tools, list, language, structure, changed }) -> Records. list: the key of the list; "": the file itself, with a value on each line. structure: of data.data_outline, for the text as it is now.
--     changed(what): the table is another one: "table"; or only what is in it: "cells"
--   Records: is_there(): whether the list still is one of records. table(): as it is now. writes: for ui.grid. entry(key, column) -> what that cell is in the text
--     read_again(): the text was changed by others than `writes`
--   records.is_table(doc, inside) -> whether it's a list of records, by its first ones
--
-- A row's key is that of its record, which begins with its number in the list. What a record doesn't have is "nothing", and null is "null". Numbers are shown and written as they are in the text.
local edits = require("text.edit")
local language = require("data.language")
local parts = require("data.edit_parts")
local pieces = require("text.piece_tree")
local results = require("results")
local tables = require("tables.table")
local walked = require("tables.sequential_table")

local M = {}

--: local Doc = language.Doc
--: local Entry = language.Entry
--: local Inside = language.ContainerContent
--: local Edit = language.Edit
--: local Part = edits.TextReplacement
local Structure = {} --: is_interface(Structure)
function Structure.doc()
	--: returns(Doc)
end
function Structure.entry_of(entry_key)
	--: is(entry_key, String)
	--: returns(Optional(Entry))
end
function Structure.apply_edit_parts(edit_parts, preceding_entry_count, entry_key)
	--: is(edit_parts, List(Part)); is(preceding_entry_count, Number); is(entry_key, String)
	--: returns()
end
--: Options = { event_loop = results.EventLoop, list = String, language = language.Language, structure = Structure, on_table_changed = Function({ OneOf("table", "cells") }, {}), show_message = Function({ String }, {}) }
--: is_data_type(Options)
--: Records = { is_record_list = Function({}, { Boolean }), table = Function({}, { tables.Table }), table_editor = tables.TableEditor, entry = Function({ String, Number }, { Optional(Entry) }), read_again = Function({}, {}) }
-- One of several edits after each other: it's asked for the text that those before it have made.
--: Step = Function({ Doc }, { Optional(Edit), Optional(String) })
-- What was replaced so far: from old_from to old_to in the text as it was, by what is from `from` to `to` now, both counted from the end.
--: Replaced = { old_from = Number, old_to = Number, from = Number, to = Number }

-- By so many of the first ones a list is known as one of records, and so many are looked through for names; others add their names when they are read.
local FIRST, NAMED, BLOCK = 20, 1000, 256
local LONG = 60

function M.is_table(doc, inside)
	--: is(doc, Doc); is(inside, Inside)
	--: returns(Boolean)
	if inside.count == 0 or inside.node_type ~= "list" and not (inside.node_type == "file" and inside.count > 1) then return false end
	local has_names = false
	for i = 1, math.min(FIRST, inside.count) do
		local one = inside.entry(i)
		if not one or one.node_type ~= "record" then return false end
		has_names = has_names or one.count > 0
	end
	return has_names
end

local function short(text)
	--: is(text, String)
	--: returns(String)
	text = text:gsub("%s+", " ")
	return #text > LONG and text:sub(1, LONG):gsub("[\192-\255]?[\128-\191]*$", "") .. "…" or text
end

-- The parts of one edit that does what all of these do one after the other, or nil and why not. The quickest is the last place first.
local function in_one(spoken, doc, steps)
	--: is(spoken, language.Language); is(doc, Doc); is(steps, List(Step))
	--: returns(Optional(List(Part)), Optional(String))
	local now, done = doc, {} --: is(done, List(Replaced))
	for _, step in ipairs(steps) do
		local edit, why = step(now)
		if not edit then
			if why == parts.NO_CHANGE then continue end
			return nil, why
		end
		local content = now.content
		for k = #edit.parts, 1, -1 do
			local one = edit.parts[k]
			if not one then break end
			local length, from, to = content.byte_count, one.pos, one.pos + #one.removed
			local by = #one.inserted - #one.removed
			-- `done` has the last place first.
			local after, before, first, last, off = {}, {}, nil, nil, 0
			--: is(after, List(Replaced)); is(before, List(Replaced)); is(first, Optional(Replaced)); is(last, Optional(Replaced))
			local top = done[#done]
			if top and to >= length - top.from then
				for _, each in ipairs(done) do
					if length - each.from > to then after[#after + 1] = each
					elseif length - each.to < from then
						before[#before + 1] = { old_from = each.old_from, old_to = each.old_to, from = each.from + by, to = each.to + by }
						off = off + (each.from - each.to) - (each.old_to - each.old_from)
					else first, last = each, last or each end
				end
				done = after
			end
			local new = { old_from = from - off, old_to = to - off, from = length - from + by, to = length - to } --: is(new, Replaced)
			if first and last then
				if length - first.from <= from then new.old_from, new.from = first.old_from, first.from + by end
				if length - last.to >= to then new.old_to, new.to = last.old_to, last.to else new.old_to = last.old_to + to - (length - last.to) end
			end
			done[#done + 1] = new
			for _, each in ipairs(before) do done[#done + 1] = each end
			content = pieces.replace_text_range(content, from, to, one.inserted)
		end
		local a, b = edit.parts[1], edit.parts[#edit.parts]
		if a and b then
			local by = content.byte_count - now.content.byte_count
			now = spoken.read(content, { doc = now, from = a.pos, to = b.pos + #b.removed, by = by }, nil)
		end
	end
	local out, length = {}, now.content.byte_count --: is(out, List(Part))
	for i = #done, 1, -1 do
		local one = done[i]
		if one then out[#out + 1] = { pos = one.old_from, removed = doc.get_text_range(one.old_from, one.old_to), inserted = now.get_text_range(length - one.from, length - one.to) } end
	end
	return parts.in_order(out), nil
end
M.in_one = in_one

-- The last one with this name, which is the one that counts.
local function named(inside, name)
	--: is(inside, Inside); is(name, String)
	--: returns(Optional(Entry))
	local found = nil --: is(found, Optional(Entry))
	for _, one in ipairs(language.entries(inside)) do if one.name == name then found = one end end
	return found
end

function M.new(o)
	--: is(o, Options)
	--: returns(Records)
	local spoken, structure = o.language, o.structure
	local has_null = spoken.pieces("null", false) ~= nil
	local names, column_of = {}, {} --: is(names, List(String)); is(column_of, Map(String, Number))
	local columns, has_more = {}, false --: is(columns, List(tables.Column))
	-- What rows are called since the last change that was made here, by their number before.
	local called = nil --: is(called, Optional(Function({ Number }, { Optional(Number) })))

	local function list_in(doc)
		--: is(doc, Doc)
		--: returns(Optional(Inside))
		if o.list == "" then return doc.get_container_content(language.WHOLE, "") end
		local one = structure.entry_of(o.list)
		return one and one.node_type == "list" and doc.get_container_content(one.value_from, one.key) or nil
	end
	local function list_now()
		--: returns(Optional(Inside))
		return list_in(structure.doc())
	end
	-- Names that aren't known yet are columns behind the others.
	local function note(inside)
		--: is(inside, Inside)
		--: returns()
		for _, one in ipairs(language.entries(inside)) do
			local name = one.name
			if name and not column_of[name] then
				names[#names + 1] = name
				column_of[name], has_more = #names, true
			end
		end
	end
	local function look_for_names()
		names, column_of = {}, {}
		local doc, list = structure.doc(), list_now()
		for i = 1, math.min(NAMED, list and list.count or 0) do
			local one = list and list.entry(i)
			if one and one.node_type == "record" then note(doc.get_container_content(one.value_from, one.key)) end
		end
		columns, has_more = tables.columns(names, false), false
	end
	look_for_names()

	local function value_of(doc, one)
		--: is(doc, Doc); is(one, Entry)
		--: returns(tables.Value, Optional(tables.CellStyle))
		if one.node_type == "record" or one.node_type == "list" then return { discriminator = "nested", text = one.count == 0 and (one.node_type == "list" and "[ ]" or "{ }") or short(spoken.glimpse(doc, one)) }, nil end
		if one.node_type == "nothing" then return { discriminator = "null" }, nil end
		local said, is_source, lines = spoken.typed_of(doc, one)
		if one.node_type == "text" then return is_source and lines or said, nil end
		if one.node_type == "yes or no" then return said:lower() == "true", nil end
		if one.node_type == "number" and said:find("^%-?%d+%.?%d*[eE]?[+-]?%d*$") then
			local number = tonumber(said)
			if said:find("^%-?%d+$") and #said > 15 then return { discriminator = "integer", digits = said }, nil end
			if number and math.abs(number) < math.huge then
				if tables.text(number) == said then return number, nil end
				return number, { text = said, typing = said }
			end
		end
		-- Such as a date, or what stands for another value.
		return { discriminator = "nested", text = short(said) }, nil
	end
	local function row_of(doc, one)
		--: is(doc, Doc); is(one, Entry)
		--: returns(tables.Row)
		local row = { key = one.key, sort_position = one.index, number = one.index, values = {} } --: is(row, tables.Row)
		for i = 1, #columns do row.values[i] = tables.NOTHING end
		if one.node_type ~= "record" then
			row.values[1] = { discriminator = "nested", text = short(doc.get_text_range(one.value_from, math.min(one.value_to, one.value_from + 4 * LONG))) }
			return row
		end
		local inside, looks, has_look = doc.get_container_content(one.value_from, one.key), {}, false
		--: is(looks, List(tables.CellStyle))
		note(inside)
		for i = 1, #columns do looks[i] = {} end
		for _, each in ipairs(language.entries(inside)) do
			local column = column_of[each.name or ""]
			if not column or column > #columns then continue end
			local value, look = value_of(doc, each)
			row.values[column] = value
			if look then looks[column], has_look = look, true end
		end
		if has_look then row.cell_styles = looks end
		return row
	end

	local function table_now()
		--: returns(tables.Table)
		if has_more then columns, has_more = tables.columns(names, false), false end
		local is_asked, columns_now = false, columns
		-- The table has more columns than was known.
		local function ask()
			if is_asked or not has_more then return end
			is_asked = true
			o.event_loop.schedule(function() if has_more then o.on_table_changed("table") end end, o.event_loop.now_ms())
		end
		local function count()
			--: returns(Number)
			local list = list_now()
			return list and list.count or 0
		end
		local blocks = { size = BLOCK, guess = function() return count(), true end, count = function(told) return results.deliver_later(o.event_loop, told, results.success(count())) end, find_row_index = function(key)
			local list = list_now()
			local item = list and list.item_of(key)
			local one = list and item and list.item(item)
			return one and one.key == key and one.index or nil
		end, read = function(i, told)
			--: is(i, Number); is(told, results.ResultCallback(Optional(List(tables.Row))))
			local doc, list, rows = structure.doc(), list_now(), {}
			--: is(rows, List(tables.Row))
			if not list or (i - 1) * BLOCK >= list.count then return results.deliver_later(o.event_loop, told, results.success(nil)) end
			for k = (i - 1) * BLOCK + 1, math.min(i * BLOCK, list.count) do
				local one = list.entry(k)
				if one then rows[#rows + 1] = row_of(doc, one) end
			end
			ask()
			return results.deliver_later(o.event_loop, told, results.success(rows))
		end } --: is(blocks, walked.Blocks)
		-- It keeps what it has read, which holds only for the text that it was read from.
		local own, read_from = nil, nil --: is(own, Optional(walked.SequentialTableReader)); is(read_from, Optional(Doc))
		local function walk()
			--: returns(walked.SequentialTableReader)
			local doc, known = structure.doc(), own
			if known and read_from == doc then return known end
			local new = walked.new({ event_loop = o.event_loop, columns = columns_now, blocks = blocks })
			own, read_from = new, doc
			return new
		end
		local kinds = { "text", "number", "integer", "boolean", "nothing" } --: is(kinds, List(tables.ValueType))
		if has_null then kinds[#kinds + 1] = "null" end
		return { name = o.list, columns = columns, kinds = kinds, adds = "anywhere", removes = true, are_keys_places = true, read_rows = function(asked, told) return walk().read_rows(asked, told) end, count_rows = function(conditions, told) return walk().count_rows(conditions, told) end }
	end

	-- How it's written; typed: how somebody wrote it just now. nil: there is nothing.
	local function source_of(value, typed)
		--: is(value, tables.Value); is(typed, Optional(String))
		--: returns(Optional(String), Optional(String))
		local kind = tables.get_value_type(value)
		if type(value) == "string" then return spoken.source_of(value, "text") end
		if kind == "null" then return spoken.source_of("null", "") end
		if kind == "boolean" then return spoken.source_of(value == true and "true" or "false", "") end
		if type(value) == "number" then
			local source = typed and spoken.source_of(typed, "number") or nil
			if source then return source, nil end
			-- As few digits as tell it from all others.
			local said = ("%.15g"):format(value)
			if tonumber(said) ~= value then said = ("%.17g"):format(value) end
			return spoken.source_of(tables.text(value) == said and said or said:gsub("e%+?(%-?)0*", "e%1"), "number")
		end
		if kind == "integer" then return spoken.source_of(tables.text(value), "number") end
		return nil, "This value can't be written here."
	end
	-- A record with these values, as something new.
	local function new_record(values, in_lines, is_tight)
		--: is(values, List(tables.Value)); is(in_lines, Boolean); is(is_tight, Boolean)
		--: returns(Optional(language.New), Optional(String))
		local out = {} --: is(out, List(String))
		for i, value in ipairs(values) do
			local name = names[i]
			if not name or tables.get_value_type(value) == "nothing" then continue end
			local kind = tables.get_value_type(value)
			if kind == "nested" then return nil, "Arrays and objects can't be pasted into a table." end
			local source = tables.text(value)
			if type(value) == "string" then source = parts.quoted(value) elseif type(value) == "number" then source = ("%.17g"):format(value) end
			if type(value) == "number" and tonumber(("%.15g"):format(value)) == value then source = ("%.15g"):format(value) end
			out[#out + 1] = parts.quoted(name) .. (is_tight and ":" or ": ") .. source
		end
		local text = #out == 0 and "{}" or in_lines and "{\n  " .. table.concat(out, ",\n  ") .. "\n}" or is_tight and "{" .. table.concat(out, ",") .. "}" or "{ " .. table.concat(out, ", ") .. " }"
		local made, why = spoken.pieces(text, false)
		local one = made and made[1]
		if not one then return nil, why end
		return one, nil
	end
	local function news(rows, before)
		--: is(rows, List(List(tables.Value))); is(before, Optional(Entry))
		--: returns(Optional(List(language.New)), Optional(String))
		local doc, out = structure.doc(), {} --: is(out, List(language.New))
		local in_lines = before ~= nil and doc.get_text_range(before.value_from, before.value_to):find("\n", 1, true) ~= nil
		-- As JSON without any spaces has it.
		local is_tight = before ~= nil and doc.get_text_range(before.value_from, before.value_to):find('^{"[^"]*":[^%s]') ~= nil
		for i, values in ipairs(rows) do
			local one, why = new_record(values, in_lines, is_tight)
			if not one then return nil, why end
			out[i] = one
		end
		return out, nil
	end

	-- The entry with that number in the same list, in a text that had others changed before.
	local function record_at(doc, at, key, index)
		--: is(doc, Doc); is(at, Number); is(key, String); is(index, Number)
		--: returns(Optional(Entry))
		local one = doc.get_container_content(at, key).entry(index)
		return one and one.node_type == "record" and one or nil
	end
	local function run(steps, what, renamed)
		--: is(steps, List(Step)); is(what, String); is(renamed, Optional(Function({ Number }, { Optional(Number) })))
		--: returns(Optional(Boolean), Optional(String))
		local counted, lost = {}, 0 --: is(counted, List(Step))
		for i, step in ipairs(steps) do
			counted[i] = function(doc)
				--: is(doc, Doc)
				local edit, no = step(doc)
				lost = lost + (edit and edit.lost or 0)
				return edit, no
			end
		end
		local made, why = in_one(spoken, structure.doc(), counted)
		if not made then return nil, why end
		local first = made[1]
		called = renamed
		if first then structure.apply_edit_parts(made, first.pos, what == "typing" and "edit cell" or what:find(" ", 1, true) and what or what .. " cells") end
		if has_more or renamed then o.on_table_changed("table") else o.on_table_changed("cells") end
		if lost > 0 then o.show_message("Also deleted: " .. (lost == 1 and "1 comment" or lost .. " comments")) end
		return true, nil
	end
	-- The number that a row's key has in it.
	local function index_of(key)
		--: is(key, String)
		--: returns(Optional(Number))
		local number = tonumber(key:match("^%d+", #o.list + 2) or "")
		return number and number + 1
	end

	-- Why a change in this one can't be made in a table: what it would change, too, isn't seen there. nil: it can.
	local function shared(doc, at, key)
		--: is(doc, Doc); is(at, Number); is(key, String)
		--: returns(Optional(String))
		if at < 0 or not doc.whole():find("&", 1, true) then return nil end
		for _, one in ipairs(doc.around(at)) do
			local is_around = one.key == key or key:sub(1, #one.key + 1) == one.key .. "/"
			if is_around and one.uses then return "Also used in " .. one.uses .. (one.uses == 1 and " other place" or " other places") .. ", which would change too. Edit it in the tree." end
		end
		return nil
	end

	--: Change = { index = Number, column = Number, value = tables.Value, text = Optional(String) }
	-- What is new in records, then other values, then what goes, each in one edit.
	local function all_at_once(at, key, all, is_new)
		--: is(at, Number); is(key, String); is(all, List(Change)); is(is_new, Map(Change, Boolean))
		--: returns(List(Step))
		local function each_in(doc, run_)
			--: is(doc, Doc); is(run_, Function({ Entry, Inside, Change }, { Optional(String) }))
			--: returns(Optional(String))
			for _, one in ipairs(all) do
				local record = record_at(doc, at, key, one.index)
				if not record then return "This row isn't an object." end
				local why = run_(record, doc.get_container_content(record.value_from, record.key), one)
				if why then return why end
			end
			return nil
		end
		return { function(doc)
			--: is(doc, Doc)
			local places, by_index = {}, {} --: is(places, List(language.Place)); is(by_index, Map(Number, language.Place))
			local why = each_in(doc, function(record, inside, one)
				if not is_new[one] or tables.get_value_type(one.value) == "nothing" then return nil end
				local source, no = source_of(one.value, one.text)
				if not source then return no or "" end
				local known = by_index[one.index]
				local place = known
				if not place then
					place = { at = record.value_from, key = record.key, after = inside.count, new = {} } --: is(place, language.Place)
				end
				place.new[#place.new + 1] = { name = names[one.column], source = source }
				if not known then by_index[one.index], places[#places + 1] = place, place end
				return nil
			end)
			if why then return nil, why end
			return doc.add_all(places)
		end, function(doc)
			--: is(doc, Doc)
			local values = {} --: is(values, List(language.Value))
			local why = each_in(doc, function(_, inside, one)
				local there = named(inside, names[one.column] or "")
				if is_new[one] or not there or tables.get_value_type(one.value) == "nothing" then return nil end
				local source, no = source_of(one.value, one.text)
				if not source then return no or "" end
				if doc.get_text_range(there.value_from, there.value_to) ~= source then values[#values + 1] = { entry = there, source = source } end
				return nil
			end)
			if why then return nil, why end
			return doc.set_all(values)
		end, function(doc)
			--: is(doc, Doc)
			local gone = {} --: is(gone, List(Entry))
			local why = each_in(doc, function(_, inside, one)
				local there = named(inside, names[one.column] or "")
				if there and not is_new[one] and tables.get_value_type(one.value) == "nothing" then gone[#gone + 1] = there end
				return nil
			end)
			if why then return nil, why end
			if #gone == 0 then return nil, parts.NO_CHANGE end
			return doc.remove(gone)
		end }
	end
	local writes = { set = function(what, puts, added)
		--: is(what, String); is(puts, List(tables.CellEdit)); is(added, List(List(tables.Value)))
		local list, steps, all = list_now(), {}, {}
		--: is(steps, List(Step)); is(all, List(Change))
		if not list then return nil, parts.FAILED end
		local at, key, count = list.at, list.key, list.count
		if #added > 0 then
			local no = shared(structure.doc(), at, key)
			if no then return nil, no end
			local new, why = news(added, list.entry(count))
			if not new then return nil, why end
			steps[1] = function(doc) return doc.add(at, key, count, new) end
		end
		for i, put in ipairs(puts) do all[i] = { index = index_of(put.row.key) or 0, column = put.column, value = put.value, text = put.text } end
		-- From the last record on, and in each first what is new, which comes last in it.
		local is_new = {} --: is(is_new, Map(Change, Boolean))
		local doc_now = structure.doc()
		local can_share = doc_now.whole():find("&", 1, true) ~= nil
		for _, one in ipairs(all) do
			local record = record_at(doc_now, at, key, one.index)
			local there = record and named(doc_now.get_container_content(record.value_from, record.key), names[one.column] or "") or nil
			is_new[one] = record ~= nil and not there
			if can_share and names[one.column] == "<<" then return nil, "<< merges another mapping. Edit it as text." end
			local meant = there or record
			local why = can_share and meant and shared(doc_now, meant.value_from, meant.key) or nil
			if why then return nil, why end
		end
		table.sort(all, function(a, b)
			if a.index ~= b.index then return a.index > b.index end
			if is_new[a] ~= is_new[b] then return is_new[a] == true end
			if a.column ~= b.column then return (a.column < b.column) == (is_new[a] == true) end
			return false
		end)
		-- Where that can't be done at once, one after the other says why not.
		local renamed = #added > 0 and function(i) return i end or nil --: is(renamed, Optional(Function({ Number }, { Optional(Number) })))
		local at_once = { unpack(steps) } --: is(at_once, List(Step))
		for _, step in ipairs(all_at_once(at, key, all, is_new)) do at_once[#at_once + 1] = step end
		if run(at_once, what, renamed) then return true, nil end
		for _, one in ipairs(all) do
			local name, is_nothing = names[one.column] or "", tables.get_value_type(one.value) == "nothing"
			if is_new[one] and is_nothing then continue end
			steps[#steps + 1] = function(doc)
				--: is(doc, Doc)
				local record = record_at(doc, at, key, one.index)
				if not record then return nil, "This row isn't an object." end
				local inside = doc.get_container_content(record.value_from, record.key)
				local there = named(inside, name)
				if is_nothing then
					if there then return doc.remove({ there }) end
					return { parts = {}, key = nil, after = 0, lost = 0 }, nil
				end
				local source, why = source_of(one.value, one.text)
				if not source then return nil, why end
				if there then
					if doc.get_text_range(there.value_from, there.value_to) == source then return { parts = {}, key = nil, after = 0, lost = 0 }, nil end
					return doc.set(there, source)
				end
				return doc.add(record.value_from, record.key, inside.count, { { name = name, source = source } })
			end
		end
		return run(steps, what, renamed)
	end, insert_rows = function(what, before, rows)
		--: is(what, String); is(before, Optional(tables.Row)); is(rows, List(List(tables.Value)))
		local list = list_now()
		if not list then return nil, parts.FAILED end
		local at, key = list.at, list.key
		local after = before and (index_of(before.key) or 1) - 1 or list.count
		local shares = shared(structure.doc(), at, key)
		if shares then return nil, shares end
		local new, why = news(rows, list.entry(math.max(1, after)))
		if not new then return nil, why end
		local is_done, no = run({ function(doc) return doc.add(at, key, after, new) end }, what, function(i) return i > after and i + #rows or i end)
		if not is_done then return nil, no end
		local now, keys = list_now(), {} --: is(keys, List(String))
		for i = 1, #rows do
			local one = now and now.entry(after + i)
			if one then keys[i] = one.key end
		end
		return keys, nil
	end, remove = function(what, rows, _)
		--: is(what, String); is(rows, List(tables.Row))
		local list, gone, numbers = list_now(), {}, {}
		--: is(gone, List(Entry)); is(numbers, List(Number))
		if not list then return nil, parts.FAILED end
		for _, row in ipairs(rows) do
			local one = list.entry(index_of(row.key) or 0)
			if one then gone[#gone + 1], numbers[#numbers + 1] = one, one.index end
		end
		table.sort(numbers)
		return run({ function(doc) return doc.remove(gone) end }, what, function(i)
			local less = 0
			for _, number in ipairs(numbers) do if number < i then less = less + 1 end end
			return i - less
		end)
	end, table = table_now, renew = function(row)
		--: is(row, tables.Row)
		local list = list_now()
		local one = list and list.entry(index_of(row.key) or 0)
		return one and row_of(structure.doc(), one) or row
	end, find_current_key = function(key)
		--: is(key, String)
		local list, i, renamed = list_now(), index_of(key), called
		if not list or not i then return nil end
		-- Where a row is gone, the next one is meant, or the last.
		local one = list.entry(math.min(renamed and renamed(i) or i, list.count))
		return one and one.key
	end } --: is(writes, tables.TableEditor)

	return { is_record_list = function()
		local list = list_now()
		return list ~= nil and M.is_table(structure.doc(), list)
	end, table = table_now, table_editor = writes, entry = function(key, column)
		--: is(key, String); is(column, Number)
		local list, doc = list_now(), structure.doc()
		local one = list and list.entry(index_of(key) or 0)
		if not one or one.node_type ~= "record" then return one end
		return named(doc.get_container_content(one.value_from, one.key), names[column] or "") or one
	end, read_again = function()
		called = nil
		look_for_names()
		o.on_table_changed("table")
	end }
end

M.Structure = Structure
return M
