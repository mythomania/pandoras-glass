-- Rows and columns, wherever they are: in a file, a spreadsheet or a database. There can be more rows than fit into memory, so they come in parts.
--
--   Tables: list(told): all that are there. add_table(new, told): an empty one. nil where that can't be done
--   Table: name. columns: name: as it's written there, which can be "" or the same as another's. kinds: of values that this table can hold; one of another kind fails, and nothing is changed into another silently
--     list_rows(told): all, in their order, where the table has one
--     find_rows(conditions, told): those that meet all of them, where the program behind it can look for them itself. nil: tables.find_rows does it for every table
--     add_rows(rows, told): at the end, all or none. Each is a list of values, one for each column. nil if the table can only be read
--   Row: values: one for each column, or more or less where the source has more or less. It is as it was when it was told
--     change(values, told): tells the new Row. Only what is another value then is written. Fails if somebody else has changed or removed the row since, so nothing is lost that nobody has seen. nil if that can't be done
--     remove(told): likewise
--     values can be private, also the numbers, which have no type of their own for that: nothing here tells one in a `why`, and a wrapper for logs has to leave `values` out as a whole
--   Value: a String (UTF-8), a Number, a Boolean, or by `is`: "nothing"; "bytes"; "integer": one that a Number can't hold exactly, with its digits; "moment": a date and a time as they are written,
--     "2024-01-31T08:00:00", without a time zone; "formula": source: as it's written there. result: its value when it was calculated last, or nil if nobody has done that since something changed
--   Condition: what is in the column with this number (1 is the first) "is" this value, "is not", is "below" or "above" it, or "contains" this text. All values have an order: nothing, false, true,
--     numbers, moments, texts by their bytes, bytes. A formula counts as its result. A row that has no such column has nothing there
--
-- For any Table:
--   tables.find_rows(table, conditions, told): the same whether the program behind it looks, or all rows are read
--   tables.compare(a, b) -> less than 0, 0 or more: the order of two values
--   tables.meets(values, conditions) -> whether these values do
--   tables.sort(rows, column, is_descending): a list of Rows, in place; those that are the same stay in their order
--   tables.group(table, conditions, by, told): a Group for each value in the column `by`, or one for all if it's nil: how many rows, and the sum, lowest and highest of the numbers of each column
--   tables.text(value) -> how a person would read it. tables.NOTHING
-- For impls:
--   tables.kind(value), tables.problem_of(name, kinds, values) -> why this can't be a row of it, or nil
local results = require("results")

local M = {}

--: local Running = results.Running
--: Nothing = { is = "nothing" }
--: Bytes = { is = "bytes", bytes = results.Content(String) }
--: Integer = { is = "integer", digits = results.Content(String) }
--: Moment = { is = "moment", text = results.Content(String) }
--: Formula = { is = "formula", source = results.Content(String), result = Optional(Value) }
--: Special = OneOf(Nothing, Bytes, Integer, Moment, Formula)
--: Value = OneOf(results.Content(String), Number, Boolean, Special)
--: Kind = OneOf("text", "number", "boolean", "nothing", "bytes", "integer", "moment", "formula")
--: Column = { name = String }
--: Row = { values = List(Value), change = Optional(results.Idempotent(Function({ List(Value), results.Told(Row) }, { Running }))), remove = Optional(results.Idempotent(results.Destructive(Function({ results.Told(results.Nothing) }, { Running })))) }
--: Comparison = OneOf("is", "is not", "below", "above", "contains")
--: Condition = { column = Number, how = Comparison, value = Value }
--: Table = { name = results.Key(String), columns = List(Column), kinds = List(Kind), list_rows = results.ReadOnly(Function({ results.Told(results.Part(Row)) }, { Running })), find_rows = Optional(results.ReadOnly(Function({ List(Condition), results.Told(results.Part(Row)) }, { Running }))), add_rows = Optional(Function({ List(List(Value)), results.Told(results.Nothing) }, { Running })) }
--: NewTable = { name = String, column_names = List(String) }
--: Tables = { list = results.ReadOnly(Function({ results.Told(List(Table)) }, { Running })), add_table = Optional(Function({ NewTable, results.Told(Table) }, { Running })) }
--: Summary = { count_of_numbers = Number, sum = Number, lowest = Optional(Number), highest = Optional(Number) }
--: Group = { value = Value, count_of_rows = Number, columns = List(Summary) }

M.NOTHING = { is = "nothing" } --: is(M.NOTHING, Value)

function M.kind(value)
	--: is(value, Value)
	if type(value) == "string" then return "text"
	elseif type(value) == "number" then return "number"
	elseif type(value) == "boolean" then return "boolean"
	else return value.is end
end
--: is_function(M.kind, { Value }, { Kind })

-- What counts when it's compared: a formula as its result.
local function plain(value)
	--: is(value, Optional(Value))
	if value == nil then return M.NOTHING end
	if type(value) == "table" then
		if value.is == "formula" then return plain(value.result) else return value end
	end
	return value
end
--: is_function(plain, { Optional(Value) }, { Value })
-- The text by which moments and bytes are compared.
local function inside(value)
	--: is(value, Value)
	if type(value) == "string" then return value
	elseif type(value) == "table" then
		if value.is == "bytes" then return value.bytes elseif value.is == "moment" then return value.text else return nil end
	else return nil end
end
--: is_function(inside, { Value }, { Optional(String) })

local RANKS = { nothing = 1, boolean = 2, number = 3, integer = 3, moment = 4, text = 5, bytes = 6, formula = 0 } --: is(RANKS, Map(Kind, Number))

-- Compares numbers by their digits, for those that a Number can't hold.
local function compare_integers(a, b)
	--: is(a, String); is(b, String)
	local is_a_below, is_b_below = a:sub(1, 1) == "-", b:sub(1, 1) == "-"
	if is_a_below ~= is_b_below then return is_a_below and -1 or 1 end
	local first, second = a:gsub("^%-?0*", ""), b:gsub("^%-?0*", "")
	local order = #first ~= #second and #first - #second or first < second and -1 or first > second and 1 or 0
	return is_a_below and -order or order
end
--: is_function(compare_integers, { String, String }, { Number })

local function digits_of(value)
	--: is(value, Value)
	if type(value) == "number" then return value % 1 == 0 and ("%.0f"):format(value) or nil end
	if type(value) == "table" then if value.is == "integer" then return value.digits else return nil end end
	return nil
end
--: is_function(digits_of, { Value }, { Optional(String) })

function M.compare(a, b)
	--: is(a, Value); is(b, Value)
	a, b = plain(a), plain(b)
	local first, second = RANKS[M.kind(a)] or 0, RANKS[M.kind(b)] or 0
	if first ~= second then return first - second end
	local whole, other = digits_of(a), digits_of(b)
	if whole and other then return compare_integers(whole, other) end
	if type(a) == "boolean" and type(b) == "boolean" then return a == b and 0 or a and 1 or -1 end
	local x, y = inside(a), inside(b)
	if x and y then return x == y and 0 or x < y and -1 or 1 end
	local left, right = type(a) == "number" and a or tonumber(whole or "") or 0, type(b) == "number" and b or tonumber(other or "") or 0
	return left < right and -1 or left > right and 1 or 0
end
--: is_function(M.compare, { Value, Value }, { Number })

function M.meets(values, conditions)
	--: is(values, List(Value)); is(conditions, List(Condition))
	for _, one in ipairs(conditions) do
		local value = plain(values[one.column])
		if one.how == "contains" then
			local wanted = one.value
			if type(value) ~= "string" or type(wanted) ~= "string" or not value:find(wanted, 1, true) then return false end
		else
			local order = M.compare(value, one.value)
			local is_met = order > 0
			if one.how == "is" then is_met = order == 0 elseif one.how == "is not" then is_met = order ~= 0 elseif one.how == "below" then is_met = order < 0 else is_met = order > 0 end
			if not is_met then return false end
		end
	end
	return true
end
--: is_function(M.meets, { List(Value), List(Condition) }, { Boolean })

function M.find_rows(table_, conditions, told)
	--: is(table_, Table); is(conditions, List(Condition)); is(told, results.Told(results.Part(Row)))
	local find = table_.find_rows
	if find then return find(conditions, told) end
	-- A part with nothing in it isn't told, but the next one is looked at.
	local function look(list, hear)
		--: is(list, Function({ results.Told(results.Part(Row)) }, { Running })); is(hear, results.Told(results.Part(Row)))
		local steps = results.steps()
		local function next_part(from)
			--: is(from, Function({ results.Told(results.Part(Row)) }, { Running }))
			steps.now(from(function(part)
				if part.is ~= "done" then return hear(part) end
				local found, more = {}, part.value.list_more
				--: is(found, List(Row))
				for _, row in ipairs(part.value.items) do if M.meets(row.values, conditions) then found[#found + 1] = row end end
				if #found == 0 and more then return next_part(more) end
				hear(results.part(found, more and function(again) return look(more, again) end or nil))
			end))
		end
		--: is_function(next_part, { Function({ results.Told(results.Part(Row)) }, { Running }) }, {})
		next_part(list)
		return steps.running
	end
	--: is_function(look, { Function({ results.Told(results.Part(Row)) }, { Running }), results.Told(results.Part(Row)) }, { Running })
	return look(table_.list_rows, told)
end
--: is_function(M.find_rows, { Table, List(Condition), results.Told(results.Part(Row)) }, { Running })

function M.sort(rows, column, is_descending)
	--: is(rows, List(Row)); is(column, Number); is(is_descending, Boolean)
	local order = {}
	--: is(order, Map(Row, Number))
	for i, row in ipairs(rows) do order[row] = i end
	table.sort(rows, function(a, b)
		local how = M.compare(a.values[column] or M.NOTHING, b.values[column] or M.NOTHING)
		if how == 0 then return (order[a] or 0) < (order[b] or 0) end
		if is_descending then return how > 0 else return how < 0 end
	end)
end
--: is_function(M.sort, { List(Row), Number, Boolean }, {})

function M.text(value)
	--: is(value, Value)
	if type(value) == "string" then return value
	elseif type(value) == "number" then return value % 1 == 0 and math.abs(value) < 2 ^ 53 and ("%.0f"):format(value) or ("%.15g"):format(value)
	elseif type(value) == "boolean" then return tostring(value)
	elseif value.is == "nothing" then return ""
	elseif value.is == "bytes" then return ("%d bytes"):format(#value.bytes)
	elseif value.is == "integer" then return value.digits
	elseif value.is == "moment" then return (value.text:gsub("T", " "))
	else return M.text(value.result or M.NOTHING) end
end
--: is_function(M.text, { Value }, { String })

function M.group(table_, conditions, by, told)
	--: is(table_, Table); is(conditions, List(Condition)); is(by, Optional(Number)); is(told, results.Told(List(Group)))
	local groups, known, steps = {}, {}, results.steps()
	--: is(groups, List(Group)); is(known, Map(String, Group))
	local function add(row)
		--: is(row, Row)
		local value = M.NOTHING
		if by then value = plain(row.values[by]) end
		local key = M.kind(value) .. "\0" .. (inside(value) or type(value) == "number" and ("%.17g"):format(value) or M.text(value))
		local group = known[key]
		if not group then
			local new = { value = value, count_of_rows = 0, columns = {} } --: is(new, Group)
			group, known[key] = new, new
			groups[#groups + 1] = new
		end
		group.count_of_rows = group.count_of_rows + 1
		for i = 1, math.max(#row.values, #table_.columns) do
			local own = group.columns[i] or { count_of_numbers = 0, sum = 0, lowest = nil, highest = nil }
			--: is(own, Summary)
			group.columns[i] = own
			local number = plain(row.values[i])
			if type(number) == "number" then
				own.count_of_numbers, own.sum = own.count_of_numbers + 1, own.sum + number
				own.lowest, own.highest = math.min(own.lowest or number, number), math.max(own.highest or number, number)
			end
		end
	end
	--: is_function(add, { Row }, {})
	local function hear(part)
		--: is(part, results.Result(results.Part(Row)))
		if part.is ~= "done" then return told(part) end
		for _, row in ipairs(part.value.items) do add(row) end
		local more = part.value.list_more
		if more then return steps.now(more(hear)) end
		table.sort(groups, function(a, b) return M.compare(a.value, b.value) < 0 end)
		told(results.done(groups))
	end
	--: is(hear, results.Told(results.Part(Row)))
	steps.now(M.find_rows(table_, conditions, hear))
	return steps.running
end
--: is_function(M.group, { Table, List(Condition), Optional(Number), results.Told(List(Group)) }, { Running })

function M.problem_of(name, kinds, values)
	--: is(name, String); is(kinds, List(Kind)); is(values, List(Value))
	for _, value in ipairs(values) do
		local kind, is_there = M.kind(value), false
		for _, one in ipairs(kinds) do is_there = is_there or one == kind end
		if not is_there then return ("%s can't hold a value of the kind %s"):format(name, kind) end
		if type(value) == "number" and (value ~= value or value == math.huge or value == -math.huge) then return "this isn't a number that can be written" end
	end
	return nil
end
--: is_function(M.problem_of, { String, List(Kind), List(Value) }, { Optional(String) })

return M
