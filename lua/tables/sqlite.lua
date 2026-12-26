-- The tables of an SQLite database, by its program sqlite3 (3.38 or later).
--
--   sqlite.tables({ tools, program, place, database }) -> a table.Tables. program: sqlite3. place: where it runs. database: the place of the file: one that isn't there is made when something is added
--
-- A part of a table is found by its key, so any place in it is as near as the first one. For a condition, or an order other than that of the keys, the keys of all rows that are meant are asked for once, and kept as long as the Table is.
-- Each request is one run, and what changes something is one transaction. A database from a stranger can say what is to be done when something changes (a trigger): the program is told to do nothing outside of the file then.
-- Each column can hold any kind of value here, whatever type it was given, and what a column with a type makes of a value counts: "1" becomes 1 in a column of whole numbers. A change fails then.
-- What a view shows can be read, but not changed. Only one program at a time can write: another one that does means "not now".
local commands = require("commands.running")
local made = require("commands.made.sqlite3")
local places = require("commands.places")
local fold = require("unicode.folding")
local property = require("finding.property")
local results = require("results")
local running = require("repositories.running")
local tables = require("tables.table")
local walked = require("tables.walked")

local M = {}

--: local Value = tables.Value
--: Options = { tools = results.Tools, program = commands.Program, place = places.Place, database = places.Place }
-- What is known of a table. has_number: whether SQLite counts its rows, and the key is that number. keys: the columns that say which row it is: a hidden one for most. A view has none, and is_view is also so of the rare table whose rows nothing tells apart: they are counted, and can't be changed. can_change: not what is calculated
--: Shape = { name = String, columns = List(String), can_change = List(Boolean), keys = List(String), has_number = Boolean, is_view = Boolean }

local sqlite = made.itself
-- What the count of a view's rows is called, and how many questions are kept.
local COUNTED, QUESTIONS = '"which row of it"', 3
local EXACT = 2 ^ 53
M.KINDS = { "text", "number", "nothing", "bytes", "integer" } --: is(M.KINDS, List(tables.Kind))

local function hex(text) return (text:gsub(".", function(one) return ("%02X"):format(one:byte() or 0) end)) end
--: is_function(hex, { String }, { String })
local function unhex(text) return (text:gsub("%x%x", function(two) return string.char(tonumber(two, 16) or 0) end)) end
--: is_function(unhex, { String }, { String })
local function named(name) return '"' .. name:gsub('"', '""') .. '"' end
--: is_function(named, { String }, { String })

local function literal(value)
	--: is(value, Value)
	if type(value) == "string" then return value == "" and "''" or "CAST(X'" .. hex(value) .. "' AS TEXT)"
	elseif type(value) == "number" then
		if value % 1 == 0 and math.abs(value) < EXACT then return ("%.0f"):format(value) end
		-- A number with a point stays one.
		local text = ("%.17g"):format(value)
		return text:find("[.e]") and text or text .. ".0"
	elseif type(value) == "boolean" then return "NULL"
	elseif value.is == "bytes" then return "X'" .. hex(value.bytes) .. "'"
	elseif value.is == "integer" then return value.digits
	else return "NULL" end
end
--: is_function(literal, { Value }, { String })

local function problem_of(shape, values)
	--: is(shape, Shape); is(values, List(Value))
	for _, value in ipairs(values) do
		if type(value) == "table" then
			if value.is == "integer" then
				if not value.digits:find("^%-?%d+$") or tables.compare(value, { is = "integer", digits = "9223372036854775807" }) > 0 or tables.compare(value, { is = "integer", digits = "-9223372036854775808" }) < 0 then return "a whole number doesn't fit into 64 bits" end
			else continue end
		end
	end
	return tables.problem_of(shape.name, M.KINDS, values)
end
--: is_function(problem_of, { Shape, List(Value) }, { Optional(String) })

-- A value with its kind before it, in digits that nothing in it can be mistaken for.
local function selected(expression)
	--: is(expression, String)
	return ("substr(typeof(%s),1,1)||hex(CASE typeof(%s) WHEN 'real' THEN format('%%!.17g',%s) ELSE CAST(%s AS BLOB) END)"):format(expression, expression, expression, expression)
end
local function value_of(text)
	--: is(text, String)
	local kind, inside = text:sub(1, 1), unhex(text:sub(2))
	if kind == "t" then return inside
	elseif kind == "r" then return tonumber(inside) or 0
	elseif kind == "i" then
		local number = tonumber(inside) or 0
		if math.abs(number) < EXACT then return number end
		return { is = "integer", digits = inside }
	elseif kind == "b" then return { is = "bytes", bytes = inside } end
	return tables.NOTHING
end
--: is_function(value_of, { String }, { Value })

-- What a condition is in SQL. SQLite knows nothing of folding beyond ASCII, so there are two: whether a row can meet it, and whether it surely does. What is only the first is looked at here.
local function condition_of(shape, ids, one)
	--: is(shape, Shape); is(ids, List(String)); is(one, property.Condition)
	if one.is == "not" then
		local may, must = condition_of(shape, ids, one.condition)
		return "(NOT " .. must .. ")", "(NOT " .. may .. ")"
	end
	local mays, musts = {}, {}
	--: is(mays, List(String)); is(musts, List(String))
	if one.is == "any of" then
		for i, each in ipairs(one.conditions) do mays[i], musts[i] = condition_of(shape, ids, each) end
	else
		for i, id in ipairs(ids) do
			if one.name and one.name ~= id then continue end
			-- Without the plus sign the type of the column would turn a value into another one first.
			local x = "(+" .. named(shape.columns[i] or "") .. ")"
			local may, must = "0", "0"
			if one.is == "has" then
				may = "typeof(" .. x .. ") IN ('text','integer','real')"
				must = may
			elseif one.is == "number from to" then
				may = "(typeof(" .. x .. ") IN ('integer','real')" .. (one.from and " AND " .. x .. ">=" .. literal(one.from) or "") .. (one.to and " AND " .. x .. "<=" .. literal(one.to) or "") .. ")"
				must = may
			elseif one.is == "text has" or one.is == "text is" then
				local wanted, is_part = fold(one.text), one.is == "text has"
				local as = literal(wanted)
				local function fits(text) return is_part and "instr(" .. text .. "," .. as .. ")>0" or text .. "=" .. as end
				--: is_function(fits, { String }, { String })
				local other = "(" .. x .. " GLOB '*[^ -~]*' OR instr(" .. x .. ",'  ')>0)"
				local number, own = "(typeof(" .. x .. ")='integer' AND " .. fits("CAST(" .. x .. " AS TEXT)") .. ")", fits("lower(" .. x .. ")")
				may = "((typeof(" .. x .. ")='text' AND (" .. own .. " OR " .. other .. ")) OR " .. number .. " OR typeof(" .. x .. ")='real')"
				must = "((typeof(" .. x .. ")='text' AND " .. own .. " AND NOT " .. other .. ") OR " .. number .. ")"
			else may = "0" end
			mays[#mays + 1], musts[#musts + 1] = may, must
		end
	end
	if #mays == 0 then return "0", "0" end
	return "(" .. table.concat(mays, " OR ") .. ")", "(" .. table.concat(musts, " OR ") .. ")"
end
--: is_function(condition_of, { Shape, List(String), property.Condition }, { String, String })

-- What a change is in SQL, and the keys that are others by it. It writes a line for each of these, and then for each new row: what they are called now.
--: Changing = { sql = String, renamed = List(String) }
--: Own = { table_ = tables.Table, changing = Function({ tables.Changes }, { Optional(Changing), Optional(String) }) }
-- keys: of the rows that were found, in their order.
--: Found = { sign = String, keys = List(String), index_of = Map(String, Number) }

function M.tables(options)
	--: is(options, Options)
	local tools = options.tools
	local runner = running.new({ tools = tools, program = options.program, place = options.place, environment = {}, is_busy = function(said) return said:find("database is locked", 1, true) ~= nil or said:find("database is busy", 1, true) ~= nil end })
	-- next(the lines that it wrote, each as its values)
	local function ask(steps, sql, is_change, fail, next_)
		--: is(steps, results.Steps); is(sql, String); is(is_change, Boolean); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ List(List(String)) }, {}))
		local call = sqlite.call({ sqlite.noinit(), sqlite.batch(), sqlite.bail(), sqlite.list(), sqlite.noheader(), sqlite.separator("|"), sqlite.cmd(".timeout 2000"), sqlite.safe(), sqlite.path(options.database) })
		running.ask(runner, steps, call, { is_change = is_change, input = sql .. "\n" }, function(trouble)
			-- After the first line comes what it was asked, which has the values in it.
			if trouble.is == "failed" then return fail(results.failed(trouble.why:match("^[^\n]*") or "")) end
			fail(trouble)
		end, function(output)
			local lines = {}
			--: is(lines, List(List(String)))
			for line in output:gmatch("([^\n]*)\n") do
				local own = {}
				--: is(own, List(String))
				for one in (line .. "|"):gmatch("([^|]*)|") do own[#own + 1] = one end
				lines[#lines + 1] = own
			end
			next_(lines)
		end)
	end
	--: is_function(ask, { results.Steps, String, Boolean, Function({ results.Trouble }, {}), Function({ List(List(String)) }, {}) }, {})

	local function table_of(shape)
		--: is(shape, Shape)
		local names, ids, key_count = shape.columns, {}, #shape.keys
		--: is(ids, List(String))
		local columns = tables.columns(names, false)
		for i, column in ipairs(columns) do
			ids[i] = column.id
			column.is_fixed = not shape.can_change[i] or nil
		end
		local from = " FROM main." .. named(shape.name)
		if shape.is_view then from = " FROM (SELECT row_number() OVER () AS " .. COUNTED .. ",*" .. from .. ")" end
		local by_number = shape.has_number or shape.is_view
		local keys_selected = {}
		--: is(keys_selected, List(String))
		for i, key in ipairs(shape.keys) do keys_selected[i] = by_number and key or selected(key) end
		local all_keys, key_order = table.concat(keys_selected, ","), table.concat(shape.keys, ",")

		local function key_values(key)
			--: is(key, String)
			local values = {}
			--: is(values, List(Value))
			if by_number then values[1] = value_of("i" .. hex(key:match("^%-?%d+$") or "")) else for one in (key .. "|"):gmatch("([^|]*)|") do values[#values + 1] = value_of(one) end end
			return values
		end
		--: is_function(key_values, { String }, { List(Value) })
		local function key_literals(key)
			--: is(key, String)
			local out = {}
			--: is(out, List(String))
			for i, value in ipairs(key_values(key)) do out[i] = literal(value) end
			return out
		end
		--: is_function(key_literals, { String }, { List(String) })
		local function where_key(literals)
			--: is(literals, List(String))
			local parts = {}
			--: is(parts, List(String))
			for i, key in ipairs(shape.keys) do parts[i] = key .. " IS " .. (literals[i] or "NULL") end
			return " WHERE " .. table.concat(parts, " AND ")
		end
		--: is_function(where_key, { List(String) }, { String })

		-- Which columns are asked for.
		local function span(asked)
			--: is(asked, tables.Asked)
			return math.max(1, asked.from_column or 1), math.min(#names, asked.to_column or #names)
		end
		--: is_function(span, { tables.Asked }, { Number, Number })
		local function row_of(line, skipped, first, last)
			--: is(line, List(String)); is(skipped, Number); is(first, Number); is(last, Number)
			local parts, values = {}, {}
			--: is(parts, List(String)); is(values, List(Value))
			for i = 1, key_count do parts[i] = line[skipped + i] or "" end
			for i = 1, last - first + 1 do values[i] = value_of(line[skipped + key_count + i] or "") end
			return { key = table.concat(parts, "|"), at = 0, number = nil, values = values, looks = nil, is_hidden = nil }
		end
		--: is_function(row_of, { List(String), Number, Number, Number }, { tables.Row })
		local function selection(first, last)
			--: is(first, Number); is(last, Number)
			local out = { all_keys }
			--: is(out, List(String))
			for i = first, last do out[#out + 1] = selected(named(names[i] or "")) end
			return table.concat(out, ",")
		end
		--: is_function(selection, { Number, Number }, { String })

		-- By the hidden number, which any place among them can be found by.
		local function by_key(asked, steps, done)
			--: is(asked, tables.Asked); is(steps, results.Steps); is(done, results.Told(tables.Rows))
			local place, key, count = asked.place, shape.keys[1] or "", ("%d"):format(math.max(1, asked.count))
			local first, last = span(asked)
			local lowest, highest = "(SELECT min(" .. key .. ")" .. from .. ")", "(SELECT max(" .. key .. ")" .. from .. ")"
			local own, how, is_down = key_literals(place.key or "0")[1] or "0", "", false
			if place.is == "after" then how = " WHERE " .. key .. ">" .. own
			elseif place.is == "from" then how = " WHERE " .. key .. ">=" .. own
			elseif place.is == "before" then how, is_down = " WHERE " .. key .. "<" .. own, true
			elseif place.is == "last" then is_down = true
			elseif place.is == "about" then how = (" WHERE %s>=CAST(%s+(%s-%s)*%.17g AS INTEGER)"):format(key, lowest, highest, lowest, place.part or 0) end
			ask(steps, "SELECT " .. lowest .. "," .. highest .. ";\nSELECT " .. selection(first, last) .. from .. how .. " ORDER BY " .. key .. (is_down and " DESC" or "") .. " LIMIT " .. count .. ";", false, done, function(lines)
				local ends, rows = lines[1] or {}, {}
				--: is(rows, List(tables.Row))
				for i = 2, #lines do
					local line = lines[is_down and #lines + 2 - i or i]
					if line then
						local row = row_of(line, 0, first, last)
						row.at, rows[#rows + 1] = tonumber(row.key), row
					end
				end
				local low, high = tonumber(ends[1] or "") or 0, tonumber(ends[2] or "") or 0
				local function part_of(row, by)
					--: is(row, Optional(tables.Row)); is(by, Number)
					if not row then return (place.is == "after" or place.is == "about") and 1 or 0 end
					return ((tonumber(row.key) or 0) - low + by) / (high - low + 1)
				end
				--: is_function(part_of, { Optional(tables.Row), Number }, { Number })
				local top, bottom = rows[1], rows[#rows]
				local told = { rows = rows, from = part_of(top, 0), to = part_of(bottom, 1), is_first = top and top.key == ends[1] or not top and (ends[1] == "" or place.is == "before"), is_last = bottom and bottom.key == ends[2] or not bottom and (ends[2] == "" or place.is ~= "before") }
				--: is(told, tables.Rows)
				done(results.done(told))
			end)
		end
		--: is_function(by_key, { tables.Asked, results.Steps, results.Told(tables.Rows) }, {})

		local questions = {}
		--: is(questions, List(Found))
		local function find(conditions, order, steps, fail, next_)
			--: is(conditions, List(property.Condition)); is(order, List(tables.Order)); is(steps, results.Steps); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ Found }, {}))
			local sign = walked.sign_of(conditions, order)
			for i, one in ipairs(questions) do
				if one.sign == sign then
					table.remove(questions, i)
					questions[#questions + 1] = one
					return next_(one)
				end
			end
			local sorted, mays, musts, looked_at = {}, {}, {}, {}
			--: is(sorted, List(String)); is(mays, List(String)); is(musts, List(String)); is(looked_at, List(Number))
			for _, one in ipairs(order) do
				local name = nil
				--: is(name, Optional(String))
				for i, id in ipairs(ids) do if id == one.column then name = names[i] end end
				if not name then return fail(results.failed("there is no column " .. one.column)) end
				sorted[#sorted + 1] = "(+" .. named(name) .. ") IS NULL,(+" .. named(name) .. ") COLLATE BINARY" .. (one.is_descending and " DESC" or "")
			end
			sorted[#sorted + 1] = key_order
			for i, one in ipairs(conditions) do mays[i], musts[i] = condition_of(shape, ids, one) end
			local sql = "SELECT " .. all_keys
			if #conditions > 0 then
				-- Of those that aren't sure, what the conditions are about.
				local sure = "(" .. table.concat(musts, " AND ") .. ")"
				sql = sql .. "," .. sure
				for i, id in ipairs(ids) do
					local is_meant = false
					for _, one in ipairs(conditions) do is_meant = is_meant or property.depends_on(one, id) end
					if is_meant then
						looked_at[#looked_at + 1] = i
						sql = sql .. ",iif(" .. sure .. ",''," .. selected(named(names[i] or "")) .. ")"
					end
				end
				sql = sql .. from .. " WHERE " .. table.concat(mays, " AND ")
			else sql = sql .. from end
			ask(steps, sql .. " ORDER BY " .. table.concat(sorted, ",") .. ";", false, fail, function(lines)
				local found = { sign = sign, keys = {}, index_of = {} } --: is(found, Found)
				walked.in_slices(tools, steps, function(at)
					for i = at, math.min(#lines, at + 999) do
						local line = lines[i] or {}
						local is_meant = #conditions == 0 or line[key_count + 1] == "1"
						if not is_meant then
							local values = {}
							--: is(values, List(Value))
							for k = 1, #names do values[k] = tables.NOTHING end
							for k, number in ipairs(looked_at) do values[number] = value_of(line[key_count + 1 + k] or "") end
							is_meant = tables.fits(columns, values, conditions)
						end
						if is_meant then
							local key = key_count == 1 and line[1] or table.concat(line, "|", 1, key_count)
							found.keys[#found.keys + 1] = key
							found.index_of[key] = #found.keys
						end
					end
					return at + 1000 <= #lines and at + 1000 or nil
				end, function()
					if steps.is_stopped() then return fail({ is = "stopped" }) end
					questions[#questions + 1] = found
					if #questions > QUESTIONS then table.remove(questions, 1) end
					next_(found)
				end)
			end)
		end
		--: is_function(find, { List(property.Condition), List(tables.Order), results.Steps, Function({ results.Trouble }, {}), Function({ Found }, {}) }, {})

		local function read_rows(asked, told)
			--: is(asked, tables.Asked); is(told, results.Told(tables.Rows))
			return running.queued(runner, function(steps, done)
				--: is(steps, results.Steps); is(done, results.Told(tables.Rows))
				if shape.has_number and #asked.conditions == 0 and #asked.order == 0 then return by_key(asked, steps, done) end
				find(asked.conditions, asked.order, steps, done, function(found)
					local place, count, all = asked.place, math.max(1, asked.count), #found.keys
					local function tell_from(from_row, to_row)
						--: is(from_row, Number); is(to_row, Number)
						from_row, to_row = math.max(1, from_row), math.min(all, to_row)
						local first, last = span(asked)
						local wanted = {}
						--: is(wanted, List(String))
						for i = from_row, to_row do wanted[#wanted + 1] = "(" .. table.concat(key_literals(found.keys[i] or ""), ",") .. ")" end
						local function tell(lines)
							--: is(lines, List(List(String)))
							local by_name, rows = {}, {}
							--: is(by_name, Map(String, tables.Row)); is(rows, List(tables.Row))
							for _, line in ipairs(lines) do
								local row = row_of(line, 0, first, last)
								by_name[row.key] = row
							end
							-- One that was removed since is left out.
							for i = from_row, to_row do
								local row = by_name[found.keys[i] or ""]
									if row then row.at, rows[#rows + 1] = i, row end
							end
							local part = { rows = rows, from = all > 0 and (from_row - 1) / all or 0, to = all > 0 and to_row / all or 1, is_first = from_row <= 1, is_last = to_row >= all } --: is(part, tables.Rows)
							done(results.done(part))
						end
						--: is_function(tell, { List(List(String)) }, {})
						if #wanted == 0 then return tell({}) end
						ask(steps, "SELECT " .. selection(first, last) .. from .. " WHERE (" .. key_order .. ") IN (VALUES " .. table.concat(wanted, ",") .. ");", false, done, tell)
					end
					--: is_function(tell_from, { Number, Number }, {})
					-- is_it: whether the one at that index is the row, or else the first behind it.
					local function beside(own, is_it)
						--: is(own, Number); is(is_it, Boolean)
						if place.is == "before" then return tell_from(own - count, own - 1) end
						local from_row = place.is == "after" and is_it and own + 1 or own
						tell_from(from_row, from_row + count - 1)
					end
					--: is_function(beside, { Number, Boolean }, {})
					if place.is == "first" then return tell_from(1, count)
					elseif place.is == "last" then return tell_from(all - count + 1, all)
					elseif place.is == "about" then
						local from_row = math.max(1, math.min(math.floor((place.part or 0) * all) + 1, all - count + 1))
						return tell_from(from_row, from_row + count - 1)
					end
					local key = place.key or ""
					local own = found.index_of[key]
					if own then return beside(own, true) end
					if #asked.conditions == 0 then return done(results.failed("this row isn't there any more")) end
					if shape.has_number and #asked.order == 0 then
						local low, high, wanted = 1, all + 1, tonumber(key) or 0
						while low < high do
							local middle = math.floor((low + high) / 2)
							if (tonumber(found.keys[middle] or "") or 0) < wanted then low = middle + 1 else high = middle end
						end
						return beside(low, false)
					end
					find({}, asked.order, steps, done, function(every)
						local at = every.index_of[key]
						if not at then return done(results.failed("this row isn't there any more")) end
						while every.keys[at] and not found.index_of[every.keys[at] or ""] do at = at + 1 end
						beside(found.index_of[every.keys[at] or ""] or all + 1, false)
					end)
				end)
			end, told)
		end
		--: is_function(read_rows, { tables.Asked, results.Told(tables.Rows) }, { results.Running })

		local result = { name = shape.name, columns = columns, kinds = M.KINDS, adds = not shape.is_view and "at the end" or nil, removes = not shape.is_view, read_rows = read_rows, count_rows = function(conditions, told)
			--: is(conditions, List(property.Condition)); is(told, results.Told(Number))
			return running.queued(runner, function(steps, done)
				--: is(steps, results.Steps); is(done, results.Told(Number))
				if #conditions > 0 then return find(conditions, {}, steps, done, function(found) done(results.done(#found.keys)) end) end
				ask(steps, "SELECT count(*)" .. from .. ";", false, done, function(lines)
					local line = lines[1]
					done(results.done(tonumber(line and line[1] or "") or 0))
				end)
			end, told)
		end, read_shape = nil, first_row_as_names = nil, read_column_as = nil } --: is(result, tables.Table)

		-- What changes this table, or why it can't. How many lines it writes: one for each new row, with its key.
		local function changing(changes)
			--: is(changes, tables.Changes)
			if shape.is_view then return nil, shape.name .. " only shows what is in other tables" end
			local out, itself = {}, "main." .. named(shape.name)
			--: is(out, List(String))
			local problem, renamed = nil, {}
			--: is(problem, Optional(String)); is(renamed, List(String))
			local function as_it_was(row)
				--: is(row, tables.ChangedRow)
				local where = where_key(key_literals(row.key))
				-- "quote" has the kind in it, too, so that 1 isn't 1.0.
				for _, cell in ipairs(row.cells) do where = where .. " AND quote(+" .. named(names[cell.column] or "") .. ") IS quote(" .. literal(cell.was) .. ")" end
				return where
			end
			--: is_function(as_it_was, { tables.ChangedRow }, { String })
			for _, row in ipairs(changes.removed) do out[#out + 1] = "DELETE FROM " .. itself .. as_it_was(row) .. ";\nINSERT INTO was SELECT changes();" end
			for _, row in ipairs(changes.changed) do
				local sets, new_key, checks = {}, key_literals(row.key), {}
				--: is(sets, List(String)); is(checks, List(String))
				local is_renamed = false
				for _, cell in ipairs(row.cells) do
					local name = names[cell.column]
					if not name then return nil, "there is no such column" end
					problem = problem or problem_of(shape, { cell.value })
					if not shape.can_change[cell.column] then problem = problem or name .. " is calculated and can't be changed" end
					sets[#sets + 1] = named(name) .. "=" .. literal(cell.value)
					checks[#checks + 1] = " AND quote(+" .. named(name) .. ") IS quote(" .. literal(cell.value) .. ")"
					for k, key in ipairs(shape.keys) do if key == named(name) then new_key[k], is_renamed = literal(cell.value), true end end
				end
				if #sets > 0 then
					out[#out + 1] = "UPDATE " .. itself .. " SET " .. table.concat(sets, ",") .. as_it_was(row) .. ";\nINSERT INTO was SELECT changes();"
					-- What is the hidden key itself changes with it, so the row is found by that.
					out[#out + 1] = "INSERT INTO made SELECT count(*)" .. from .. where_key(new_key) .. table.concat(checks) .. ";"
				end
				if is_renamed then
					renamed[#renamed + 1] = row.key
					out[#out + 1] = "SELECT " .. all_keys .. from .. where_key(new_key) .. ";"
				end
			end
			for _, row in ipairs(changes.added) do
				local given, written, checks = {}, {}, {}
				--: is(given, List(String)); is(written, List(String)); is(checks, List(String))
				if #row.values > #names then problem = problem or ("this table has %d columns, not %d"):format(#names, #row.values) end
				problem = problem or problem_of(shape, row.values)
				for i, value in ipairs(row.values) do
					local name = names[i]
					if name and tables.kind(value) ~= "nothing" then
						if not shape.can_change[i] then problem = problem or name .. " is calculated: it has to be nothing in a new row" end
						given[#given + 1], written[#written + 1] = named(name), literal(value)
						checks[#checks + 1] = " AND quote(+" .. named(name) .. ") IS quote(" .. literal(value) .. ")"
					end
				end
				-- What nothing is said of is what the table has for that, such as the next number.
				out[#out + 1] = "INSERT INTO " .. itself .. (#given > 0 and "(" .. table.concat(given, ",") .. ") VALUES(" .. table.concat(written, ",") .. ")" or " DEFAULT VALUES") .. ";"
				if shape.has_number then
					local own = " WHERE " .. (shape.keys[1] or "") .. "=last_insert_rowid()"
					-- Once the next line has run, it's the number of a row in another table.
					out[#out + 1] = "SELECT last_insert_rowid();"
					out[#out + 1] = "INSERT INTO made SELECT count(*)" .. from .. own .. table.concat(checks) .. ";"
				else
					out[#out + 1] = "INSERT INTO made SELECT count(*)>0" .. from .. " WHERE 1" .. table.concat(checks) .. ";\nSELECT " .. all_keys .. from .. " WHERE 1" .. table.concat(checks) .. " LIMIT 1;"
				end
			end
			if problem then return nil, problem end
			return { sql = table.concat(out, "\n"), renamed = renamed }, nil
		end
		--: is_function(changing, { tables.Changes }, { Optional(Changing), Optional(String) })
		return { table_ = result, changing = changing }
	end
	--: is_function(table_of, { Shape }, { Own })

	local function list_own(steps, done)
		--: is(steps, results.Steps); is(done, results.Told(List(Own)))
		ask(steps, "SELECT hex(t.name),t.type,t.wr,hex(c.name),c.pk,c.hidden,upper(c.type) FROM pragma_table_list AS t JOIN pragma_table_xinfo(t.name) AS c WHERE t.schema='main' AND t.type IN ('table','view','virtual') AND t.name NOT LIKE 'sqlite\\_%' ESCAPE '\\' ORDER BY t.name,c.cid;", false, done, function(lines)
			local shapes, known, marks, numbers = {}, {}, {}, {}
			--: is(shapes, List(Shape)); is(known, Map(String, Shape)); is(marks, Map(Shape, List(String))); is(numbers, Map(Shape, List(String)))
			for _, line in ipairs(lines) do
				local name, column, hidden = unhex(line[1] or ""), unhex(line[4] or ""), line[6]
				local shape = known[name]
				if not shape then
					local new = { name = name, columns = {}, can_change = {}, keys = {}, has_number = false, is_view = line[2] == "view" } --: is(new, Shape)
					shape, known[name], shapes[#shapes + 1], marks[new], numbers[new] = new, new, new, {}, {}
				end
				-- 1: a column that a virtual table hides; 2 and 3: calculated.
				if hidden ~= "1" then shape.columns[#shape.columns + 1], shape.can_change[#shape.can_change + 1] = column, hidden == "0" end
				local place, own, number = tonumber(line[5] or "") or 0, marks[shape], numbers[shape]
				if line[3] == "1" and place > 0 and own then own[#own + 1] = named(column) end
				-- "INTEGER PRIMARY KEY" is another name for the hidden key, unless there are more than one.
				if line[3] == "0" and place > 0 and number then number[#number + 1] = line[7] == "INTEGER" and named(column) or "" end
			end
			local all = {}
			--: is(all, List(Own))
			for i, shape in ipairs(shapes) do
				local own = marks[shape] or {}
				for k = 1, #own do shape.keys[k] = own[k] end
				local number = numbers[shape] or {}
				if #number == 1 and number[1] ~= "" then shape.keys[1] = number[1] end
				if #own == 0 and #shape.keys == 0 and not shape.is_view then
					-- A column can take one of the names of the hidden key, but hardly all three.
					for _, name in ipairs({ "rowid", "_rowid_", "oid" }) do
						local is_taken = false
						for _, column in ipairs(shape.columns) do is_taken = is_taken or column:lower() == name end
						if not is_taken and #shape.keys == 0 then shape.keys[1] = name end
					end
				end
				shape.has_number = #own == 0 and #shape.keys == 1
				if #shape.keys == 0 then shape.is_view, shape.keys[1] = true, COUNTED end
				all[i] = table_of(shape)
			end
			done(results.done(all))
		end)
	end
	--: is_function(list_own, { results.Steps, results.Told(List(Own)) }, {})
	local function list(told)
		--: is(told, results.Told(tables.Listing))
		return running.queued(runner, function(steps, done)
			--: is(steps, results.Steps); is(done, results.Told(tables.Listing))
			list_own(steps, function(listed)
				if listed.is ~= "done" then return done(listed) end
				local all = {}
				--: is(all, List(tables.Named))
				for i, own in ipairs(listed.value) do all[i] = { name = own.table_.name, is_hidden = false } end
				local listing = { tables = all, at_first = nil } --: is(listing, tables.Listing)
				done(results.done(listing))
			end)
		end, told)
	end
	--: is_function(list, { results.Told(tables.Listing) }, { results.Running })
	local function open(name, told)
		--: is(name, String); is(told, results.Told(tables.Table))
		return running.queued(runner, function(steps, done)
			--: is(steps, results.Steps); is(done, results.Told(tables.Table))
			list_own(steps, function(listed)
				if listed.is ~= "done" then return done(listed) end
				for _, own in ipairs(listed.value) do if own.table_.name == name then return done(results.done(own.table_)) end end
				done(results.failed("there is no table " .. name))
			end)
		end, told)
	end
	--: is_function(open, { String, results.Told(tables.Table) }, { results.Running })
	local function change(all, told)
		--: is(all, List(tables.Changes)); is(told, results.Told(List(tables.Called)))
		return running.queued(runner, function(steps, done)
			--: is(steps, results.Steps); is(done, results.Told(List(tables.Called)))
			list_own(steps, function(listed)
				if listed.is ~= "done" then return done(listed) end
				-- What is said of a row that isn't there as it was, or twice, is an error in the transaction, so that nothing of it happens.
				local out, called, renamed = { "CREATE TEMP TABLE was(count INTEGER CONSTRAINT \"as it was\" CHECK (count=1));\nCREATE TEMP TABLE made(count INTEGER CONSTRAINT \"as it is\" CHECK (count=1));\nBEGIN IMMEDIATE;" }, {}, {}
				--: is(out, List(String)); is(called, List(tables.Called)); is(renamed, List(List(String)))
				for i, changes in ipairs(all) do
					local own = nil
					--: is(own, Optional(Own))
					for _, one in ipairs(listed.value) do if one.table_.name == changes.table_name then own = one end end
					if not own then return done(results.failed("there is no table " .. changes.table_name .. " any more")) end
					local changing, why = own.changing(changes)
					if not changing then return done(results.failed(why or "")) end
					out[#out + 1] = changing.sql
					called[i], renamed[i] = { added = {}, moved = {}, others = {} }, changing.renamed
				end
				ask(steps, table.concat(out, "\n") .. "\nCOMMIT;", true, function(trouble)
					if trouble.is == "failed" and trouble.why:find("as it was", 1, true) then return done(results.failed("a row was changed or removed since")) end
					if trouble.is == "failed" and trouble.why:find("as it is", 1, true) then return done(results.failed("the table would make another value of one of these")) end
					done(trouble)
				end, function(lines)
					local at = 0
					for i, changes in ipairs(all) do
						local own = called[i]
						for _, key in ipairs(renamed[i] or {}) do
							at = at + 1
							if own then own.others[key] = table.concat(lines[at] or {}, "|") end
						end
						for k = 1, #changes.added do
							at = at + 1
							if own then own.added[k] = table.concat(lines[at] or {}, "|") end
						end
					end
					done(results.done(called))
				end)
			end)
		end, told)
	end
	--: is_function(change, { List(tables.Changes), results.Told(List(tables.Called)) }, { results.Running })
	return { list = list, open = open, change = change, add_table = function(new, told)
		--: is(new, tables.NewTable); is(told, results.Told(tables.Table))
		local names = {}
		--: is(names, List(String))
		for i, name in ipairs(new.column_names) do names[i] = named(name) end
		if #names == 0 then return results.later(tools, told, results.failed("a table needs a column")) end
		local steps = results.steps()
		steps.now(running.queued(runner, function(own_steps, done)
			--: is(own_steps, results.Steps); is(done, results.Told(results.Nothing))
			ask(own_steps, "CREATE TABLE main." .. named(new.name) .. "(" .. table.concat(names, ",") .. ");", true, done, function() done(results.nothing) end)
		end, function(added)
			if added.is ~= "done" then return told(added) end
			steps.now(open(new.name, told))
		end))
		return steps.running
	end }
end
--: is_function(M.tables, { Options }, { tables.Tables })

return M
