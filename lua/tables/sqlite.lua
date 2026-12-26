-- The tables of an SQLite database, by its program sqlite3 (3.38 or later).
--
--   sqlite.tables({ tools, program, place, database }) -> a table.Tables. program: sqlite3. place: where it runs. database: the place of the file: one that isn't there is made when something is added
--
-- Each request is one run, and what changes something is one transaction. A database from a stranger can say what is to be done when something changes (a trigger): the program is told to do nothing outside of the file then.
-- Each column can hold any kind of value here, whatever type it was given, and what a column with a type makes of a value counts: "1" becomes 1 in a column of whole numbers. Row.change and add_rows fail then.
-- What a view shows can be read, but not changed. Only one program at a time can write: another one that does means "not now".
local commands = require("commands.running")
local made = require("commands.made.sqlite3")
local places = require("commands.places")
local results = require("results")
local running = require("repositories.running")
local tables = require("tables.table")

local M = {}

--: local Value = tables.Value
--: Options = { tools = results.Tools, program = commands.Program, place = places.Place, database = places.Place }
-- What is known of a table. has_number: whether SQLite counts its rows, and the key is that number. keys: the columns that say which row it is: a hidden one for most. can_change: not what is calculated
--: Shape = { name = String, columns = List(String), can_change = List(Boolean), keys = List(String), has_number = Boolean, is_view = Boolean }

local sqlite = made.itself
local ROWS_AT_ONCE = 500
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
	local count = #shape.columns
	if #values ~= count then return ("this table has %d columns, not %d"):format(count, #values) end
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

local function condition_of(shape, one)
	--: is(shape, Shape); is(one, tables.Condition)
	local name = shape.columns[one.column]
	-- Without the plus sign the type of the column would turn the value into another one first.
	local column, value = name and "(+" .. named(name) .. ")" or "NULL", literal(one.value)
	local is_nothing = tables.kind(one.value) == "nothing"
	if one.how == "contains" then return ("(typeof(%s)='text' AND %s AND instr(%s,%s)>0)"):format(column, type(one.value) == "string" and "1" or "0", column, value) end
	if one.how == "is" then return ("(%s IS %s COLLATE BINARY)"):format(column, value)
	elseif one.how == "is not" then return ("(%s IS NOT %s COLLATE BINARY)"):format(column, value)
	elseif one.how == "below" then return is_nothing and "0" or ("(%s IS NULL OR %s < %s COLLATE BINARY)"):format(column, column, value)
	else return is_nothing and ("(%s IS NOT NULL)"):format(column) or ("ifnull(%s > %s COLLATE BINARY,0)"):format(column, value) end
end
--: is_function(condition_of, { Shape, tables.Condition }, { String })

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
		local out, count, key_count = {}, #shape.columns, #shape.keys
		--: is(out, List(String))
		for _, key in ipairs(shape.keys) do out[#out + 1] = selected(key) end
		for _, name in ipairs(shape.columns) do out[#out + 1] = selected(named(name)) end
		local all_selected, from = table.concat(out, ","), " FROM main." .. named(shape.name)
		-- is_new: what is calculated isn't known yet
		local function matching(keys, values, is_new)
			--: is(keys, List(Value)); is(values, List(Value)); is(is_new, Boolean)
			local parts = {}
			--: is(parts, List(String))
			for i, key in ipairs(shape.keys) do parts[#parts + 1] = key .. " IS " .. literal(keys[i] or tables.NOTHING) end
			-- "quote" has the kind in it, too, so that 1 isn't 1.0.
			for i, name in ipairs(shape.columns) do if shape.can_change[i] or not is_new then parts[#parts + 1] = "quote(+" .. named(name) .. ") IS quote(" .. literal(values[i] or tables.NOTHING) .. ")" end end
			return " WHERE " .. table.concat(parts, " AND ")
		end
		--: is_function(matching, { List(Value), List(Value), Boolean }, { String })
		local row_of = nil
		--: is(row_of, Optional(Function({ List(String) }, { tables.Row })))
		local OLD = "this row was changed or removed since"

		local function change(keys, values, new, told)
			--: is(keys, List(Value)); is(values, List(Value)); is(new, List(Value)); is(told, results.Told(tables.Row))
			local problem, sets, new_keys = problem_of(shape, new), {}, {}
			--: is(sets, List(String)); is(new_keys, List(Value))
			for i, key in ipairs(shape.keys) do new_keys[i] = keys[i] end
			for i, name in ipairs(shape.columns) do
				local old, value = values[i] or tables.NOTHING, new[i] or tables.NOTHING
				if literal(old) ~= literal(value) then
					if not shape.can_change[i] then problem = problem or name .. " is calculated and can't be changed" end
					sets[#sets + 1] = named(name) .. "=" .. literal(value)
				end
				for k, key in ipairs(shape.keys) do if key == named(name) then new_keys[k] = value end end
			end
			if problem then return results.later(tools, told, results.failed(problem)) end
			return running.queued(runner, function(steps, done)
				--: is(steps, results.Steps); is(done, results.Told(tables.Row))
				-- What it says of a row that is there twice or not at all is an error in the transaction, so that nothing of it happens. A column that is the hidden key itself changes with it, so the new one is found by that.
				local where, check = matching(keys, values, false), "CREATE TEMP TABLE one(count INTEGER CHECK (count=1));\n"
				local sql = check .. "BEGIN IMMEDIATE;\n"
				if #sets > 0 then sql = sql .. "UPDATE main." .. named(shape.name) .. " SET " .. table.concat(sets, ",") .. where .. ";\nINSERT INTO one SELECT changes();\n" else sql = sql .. "INSERT INTO one SELECT count(*)" .. from .. where .. ";\n" end
				ask(steps, sql .. "INSERT INTO one SELECT count(*)" .. from .. matching(new_keys, new, true) .. ";\nSELECT " .. all_selected .. from .. matching(new_keys, new, true) .. ";\nCOMMIT;", true, function(trouble)
					if trouble.is == "failed" and trouble.why:find("count=1", 1, true) then return done(results.failed(OLD .. ", or the table makes another value of it")) end
					done(trouble)
				end, function(lines)
					local line, make = lines[1], row_of
					if not line or not make then return done({ is = "unclear", why = "it didn't say what became of it" }) end
					done(results.done(make(line)))
				end)
			end, told)
		end
		--: is_function(change, { List(Value), List(Value), List(Value), results.Told(tables.Row) }, { results.Running })

		row_of = function(line)
			--: is(line, List(String))
			local keys, values = {}, {}
			--: is(keys, List(Value)); is(values, List(Value))
			for i = 1, key_count do keys[i] = value_of(line[i] or "") end
			for i = 1, count do values[i] = value_of(line[key_count + i] or "") end
			if shape.is_view then return { values = values, change = nil, remove = nil } end
			return { values = values, change = function(new, told) return change(keys, values, new, told) end, remove = function(told)
				--: is(told, results.Told(results.Nothing))
				return running.queued(runner, function(steps, done)
					--: is(steps, results.Steps); is(done, results.Told(results.Nothing))
					ask(steps, "CREATE TEMP TABLE one(count INTEGER CHECK (count=1));\nBEGIN IMMEDIATE;\nDELETE" .. from .. matching(keys, values, false) .. ";\nINSERT INTO one SELECT changes();\nCOMMIT;", true, function(trouble)
						if trouble.is == "failed" and trouble.why:find("count=1", 1, true) then return done(results.failed(OLD)) end
						done(trouble)
					end, function() done(results.nothing) end)
				end, told)
			end }
		end
		local function rows_after(conditions, after, offset, told)
			--: is(conditions, List(tables.Condition)); is(after, Optional(List(Value))); is(offset, Number); is(told, results.Told(results.Part(tables.Row)))
			return running.queued(runner, function(steps, done)
				--: is(steps, results.Steps); is(done, results.Told(results.Part(tables.Row)))
				local parts, order = { "1" }, ""
				--: is(parts, List(String))
				for _, one in ipairs(conditions) do parts[#parts + 1] = condition_of(shape, one) end
				if key_count > 0 then
					order = " ORDER BY " .. table.concat(shape.keys, ",")
					if after then
						local last = {}
						--: is(last, List(String))
						for i, value in ipairs(after) do last[i] = literal(value) end
						parts[#parts + 1] = "(" .. table.concat(shape.keys, ",") .. ")>(" .. table.concat(last, ",") .. ")"
					end
				end
				ask(steps, "SELECT " .. all_selected .. from .. " WHERE " .. table.concat(parts, " AND ") .. order .. " LIMIT " .. ROWS_AT_ONCE + 1 .. (key_count == 0 and " OFFSET " .. offset or "") .. ";", false, done, function(lines)
					local rows, last = {}, {}
					--: is(rows, List(tables.Row)); is(last, List(Value))
					for i = 1, math.min(#lines, ROWS_AT_ONCE) do
						local line, make = lines[i], row_of
						if line and make then rows[i] = make(line) end
					end
					local line = lines[ROWS_AT_ONCE]
					for i = 1, line and key_count or 0 do last[i] = value_of(line and line[i] or "") end
					done(results.part(rows, #lines > ROWS_AT_ONCE and function(again) return rows_after(conditions, last, offset + ROWS_AT_ONCE, again) end or nil))
				end)
			end, told)
		end
		--: is_function(rows_after, { List(tables.Condition), Optional(List(Value)), Number, results.Told(results.Part(tables.Row)) }, { results.Running })

		local columns = {}
		--: is(columns, List(tables.Column))
		for i, name in ipairs(shape.columns) do columns[i] = { name = name } end
		local result = { name = shape.name, columns = columns, kinds = M.KINDS, list_rows = function(told) return rows_after({}, nil, 0, told) end, find_rows = function(conditions, told)
			for _, one in ipairs(conditions) do
				-- It has none of these, so nothing is the same; but what is below and above them would have to be said for each kind.
				local kind = tables.kind(one.value)
				if kind == "boolean" or kind == "moment" or kind == "formula" then return results.later(tools, told, results.failed("SQLite has no value of the kind " .. kind)) end
			end
			return rows_after(conditions, nil, 0, told)
		end, add_rows = not shape.is_view and function(rows, told)
			--: is(rows, List(List(Value))); is(told, results.Told(results.Nothing))
			local names, out = {}, {}
			--: is(names, List(String)); is(out, List(String))
			for i, name in ipairs(shape.columns) do if shape.can_change[i] then names[#names + 1] = named(name) end end
			for _, values in ipairs(rows) do
				local problem, own = problem_of(shape, values), {}
				--: is(own, List(String))
				for i, value in ipairs(values) do
					if shape.can_change[i] then own[#own + 1] = literal(value)
					elseif tables.kind(value) ~= "nothing" then problem = problem or (shape.columns[i] or "") .. " is calculated: it has to be nothing in a new row" end
				end
				if problem then return results.later(tools, told, results.failed(problem)) end
				out[#out + 1] = "INSERT INTO main." .. named(shape.name) .. "(" .. table.concat(names, ",") .. ") VALUES(" .. table.concat(own, ",") .. ");"
				-- Whether the table has made something else of it. Nothing where a number is counted up is what the next number is made of.
				local last = shape.has_number and (shape.keys[1] or "") .. "=last_insert_rowid()" or nil
				if last then
					local others = {}
					--: is(others, List(String))
					for i, value in ipairs(values) do if shape.can_change[i] and tables.kind(value) ~= "nothing" then others[#others + 1] = "quote(+" .. named(shape.columns[i] or "") .. ") IS quote(" .. literal(value) .. ")" end end
					if #others > 0 then out[#out + 1] = "INSERT INTO one SELECT count(*)" .. from .. " WHERE " .. last .. " AND " .. table.concat(others, " AND ") .. ";" end
				end
			end
			return running.queued(runner, function(steps, done)
				--: is(steps, results.Steps); is(done, results.Told(results.Nothing))
				ask(steps, "CREATE TEMP TABLE one(count INTEGER CHECK (count=1));\nBEGIN IMMEDIATE;\n" .. table.concat(out, "\n") .. "\nCOMMIT;", true, function(trouble)
					if trouble.is == "failed" and trouble.why:find("count=1", 1, true) then return done(results.failed("the table would make another value of one of these")) end
					done(trouble)
				end, function() done(results.nothing) end)
			end, told)
		end or nil }
		--: is(result, tables.Table)
		return result
	end
	--: is_function(table_of, { Shape }, { tables.Table })

	local function list(told)
		--: is(told, results.Told(List(tables.Table)))
		return running.queued(runner, function(steps, done)
			--: is(steps, results.Steps); is(done, results.Told(List(tables.Table)))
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
				--: is(all, List(tables.Table))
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
					all[i] = table_of(shape)
				end
				done(results.done(all))
			end)
		end, told)
	end
	--: is_function(list, { results.Told(List(tables.Table)) }, { results.Running })
	return { list = list, add_table = function(new, told)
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
			steps.now(list(function(listed)
				if listed.is ~= "done" then return told(listed) end
				for _, one in ipairs(listed.value) do if one.name == new.name then return told(results.done(one)) end end
				told({ is = "unclear", why = "the new table isn't there" })
			end))
		end))
		return steps.running
	end }
end
--: is_function(M.tables, { Options }, { tables.Tables })

return M
