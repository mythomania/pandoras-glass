-- The beginning of the first table that there is somewhere, for a small look: a table in memory, so that nothing holds the file any longer.
--
--   first.read(tools, tables, told) -> Running: tells a Table with the first rows and columns of the one that is shown first, with their widths. Nothing else is read, so count_rows only counts these
local results = require("results")
local tables = require("tables.table")
local walked = require("tables.walked")

local M = {}

-- As much as a small look has room for, and a little more: columns can be narrow, and rows can be hidden. Of a long text only so many bytes are kept.
local ROWS, COLUMNS, LONG, MOST_TRIED = 14, 10, 120, 5

local function short(value)
	--: is(value, tables.Value)
	if type(value) == "string" then
		if #value > LONG then return (value:sub(1, LONG):gsub("[\192-\255]?[\128-\191]*$", "")) end
	end
	return value
end
--: is_function(short, { tables.Value }, { tables.Value })

-- Which one somebody sees first.
function M.of(listing)
	--: is(listing, tables.Listing)
	local first = listing.tables[1]
	for i = #listing.tables, 1, -1 do
		local one = listing.tables[i]
		if one and not one.is_hidden then first = one end
	end
	return listing.at_first or first and first.name
end
--: is_function(M.of, { tables.Listing }, { Optional(String) })

local function in_memory(tools, from, rows, shape)
	--: is(tools, results.Tools); is(from, tables.Table); is(rows, List(tables.Row)); is(shape, Optional(tables.Shape))
	local columns, at = {}, {}
	--: is(columns, List(tables.Column)); is(at, Map(String, Number))
	for i = 1, math.min(#from.columns, COLUMNS) do columns[i] = from.columns[i] end
	for i, row in ipairs(rows) do
		at[row.key] = i
		for k, value in ipairs(row.values) do row.values[k] = short(value) end
	end
	local blocks = { size = math.max(1, #rows), guess = function() return #rows, true end, index_of = function(key) return at[key] end, count = function(told) return results.later(tools, told, results.done(#rows)) end, read = function(i, told)
		--: is(i, Number); is(told, results.Told(Optional(List(tables.Row))))
		if i > 1 then return results.later(tools, told, results.done(nil)) end
		return results.later(tools, told, results.done(rows))
	end } --: is(blocks, walked.Blocks)
	local own = walked.new({ tools = tools, columns = columns, blocks = blocks })
	local known = shape
	return { name = from.name, columns = columns, kinds = {}, removes = false, read_rows = own.read_rows, count_rows = own.count_rows, read_shape = known and function(told) return results.later(tools, told, results.done(known)) end or nil }
end
--: is_function(in_memory, { results.Tools, tables.Table, List(tables.Row), Optional(tables.Shape) }, { tables.Table })

function M.read(tools, all, told)
	--: is(tools, results.Tools); is(all, tables.Tables); is(told, results.Told(tables.Table))
	local steps = results.steps()
	steps.now(all.list(function(listed)
		if listed.is ~= "done" then return told(listed) end
		local first = M.of(listed.value)
		if not first then return told(results.failed("There is no table.")) end
		-- An empty one says little about a file that has others.
		local names = { first }
		--: is(names, List(String))
		for _, one in ipairs(listed.value.tables) do if #names < MOST_TRIED and one.name ~= first and not one.is_hidden then names[#names + 1] = one.name end end
		local function try(i)
			--: is(i, Number)
			steps.now(all.open(names[i] or first, function(opened)
				if opened.is ~= "done" then return told(opened) end
				local table_ = opened.value
				local function read(shape)
					--: is(shape, Optional(tables.Shape))
					steps.now(table_.read_rows({ conditions = {}, order = {}, place = { is = "first" }, count = ROWS, from_column = 1, to_column = math.min(#table_.columns, COLUMNS) }, function(rows)
						if rows.is ~= "done" then return told(rows) end
						local all_rows, begins = rows.value.rows, {}
						--: is(begins, List(tables.Row))
						if #all_rows == 0 and i < #names then return try(i + 1) end
						for k = 1, math.min(ROWS, #all_rows) do begins[k] = all_rows[k] end
						told(results.done(in_memory(tools, table_, begins, shape)))
					end))
				end
				--: is_function(read, { Optional(tables.Shape) }, {})
				local read_shape = table_.read_shape
				if not read_shape then return read(nil) end
				steps.now(read_shape(function(shape)
					if shape.is == "stopped" then return told(shape) end
					read(shape.is == "done" and shape.value or nil)
				end))
			end))
		end
		--: is_function(try, { Number }, {})
		try(1)
	end))
	return steps.running
end
--: is_function(M.read, { results.Tools, tables.Tables, results.Told(tables.Table) }, { results.Running })

return M
