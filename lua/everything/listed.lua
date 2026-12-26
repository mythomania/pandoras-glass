-- A list as a table that can be shown: what of it is here by now, the next part when it's scrolled to, and by what it's sorted.
--
--   listed.new({ types, kind, name, kept, words, order, open, read_more }) -> Listed
--     kind: of one of them; name: what the list is called; kept: ui.kept's, for this list alone. order() -> the name of a column by which it's sorted, or nil: as it was told
--     open(items): what was chosen and opened. read_more(at, told): the next part, as the JSON of a results.Part
--   Listed:
--     put(items, losses, more): what is there now, in place of what was. more: the address of the next part, or nil
--     sort(): order() says something else
--     columns() -> those that say something. table(key, number, menu) -> to be shown; number: another one for another list at the same place, so that this one doesn't pass for it; chosen() -> the items that are chosen; items(); count(); losses(); trouble(): why there is no more
local changes = require("things.changes")
local columns_of = require("everything.columns")
local controls = require("ui.control")
local described = require("web.described")
local fold = require("unicode.folding")
local json = require("web.json")
local keeping = require("ui.kept")
local lists = require("ui.list")
local look = require("everything.look")
local results = require("results")
local things = require("ui.things")
local values = require("web.values")
local words = require("everything.words")

local M = {}

--: local Json = json.Json
--: Options = { types = described.Types, kind = described.Kind, name = String, kept = keeping.Kept, words = words.Words, order = Function({}, { Optional(String) }), open = Function({ Json, Number }, {}), read_more = Function({ String, results.Told(Json) }, {}) }
--: Listed = { put = Function({ List(Json), List(Json), Optional(String) }, {}), sort = Function({}, {}), columns = Function({}, { List(columns_of.Column) }), table = Function({ String, Number, Function({}, { List(things.Item) }) }, { things.Thing }), chosen = Function({}, { List(Json) }), count = Function({}, { Number }), losses = Function({}, { List(Json) }), trouble = Function({}, { Optional(String) }), ask = Function({}, {}), items = Function({}, { List(Json) }), name = String, kind = described.Kind }

-- How far from the end the next part is asked for.
local AHEAD = 60

function M.new(o)
	--: is(o, Options)
	local items, losses, more, trouble, is_reading, noted = {}, {}, nil, nil, false, changes.new()
	--: is(items, List(Json)); is(losses, List(Json)); is(more, Optional(String)); is(trouble, Optional(String))
	local all, shown = columns_of.of(o.types, o.kind), {}
	--: is(shown, List(columns_of.Column))
	-- By key: which one it is in items; and the keys in the order in which they are shown.
	local by_key, order, places = {}, {}, {}
	--: is(by_key, Map(String, Number)); is(order, List(String)); is(places, Map(String, Number))
	local gone = {} --: is(gone, Map(String, Number))

	local function text_of(item, column)
		--: is(item, Json)
		--: is(column, columns_of.Column)
		local value = columns_of.value(item, column)
		if value == nil then return "" end
		local text = o.words.of(column.name, value)
		return text and words.line(text) or ""
	end
	--: is_function(text_of, { Json, columns_of.Column }, { String })

	local function sort()
		local by = o.order()
		order = {}
		local column = nil --: is(column, Optional(columns_of.Column))
		for _, one in ipairs(all) do if by and one.label == by then column = one end end
		local keys = {} --: is(keys, List(String))
		for key in pairs(by_key) do keys[#keys + 1] = key end
		table.sort(keys, function(a, b) return (by_key[a] or 0) < (by_key[b] or 0) end)
		if column then
			local texts, numbers = {}, {}
			--: is(texts, Map(String, String)); is(numbers, Map(String, Number))
			for key, i in pairs(by_key) do
				local item = items[i]
				local value = item ~= nil and columns_of.value(item, column) or nil
				if type(value) == "number" then numbers[key] = value end
				texts[key] = type(value) == "string" and fold(value) or ""
			end
			-- Texts from a on; numbers the largest first, and so times the latest first.
			table.sort(keys, function(a, b)
				local x, y = numbers[a], numbers[b]
				if x and y and x ~= y then return x > y end
				if (x == nil) ~= (y == nil) then return x ~= nil end
				local s, t = texts[a] or "", texts[b] or ""
				if s ~= t then return s < t end
				return (by_key[a] or 0) < (by_key[b] or 0)
			end)
		end
		-- What isn't there any more stands where it was, so that the next one takes its place.
		for key, at in pairs(places) do gone[key] = at end
		order, places = keys, {}
		for i, key in ipairs(keys) do places[key], gone[key] = i, nil end
		noted:wrote("rows")
	end

	local function add(new)
		--: is(new, List(Json))
		for _, item in ipairs(new) do
			items[#items + 1] = item
			local key = columns_of.key(o.types, o.kind, item)
			if not key or by_key[key] then key = ("~%d"):format(#items) end
			by_key[key] = #items
		end
		shown = {}
		for _, column in ipairs(all) do
			for _, item in ipairs(items) do
				if #shown < look.COLUMNS and columns_of.value(item, column) ~= nil then
					shown[#shown + 1] = column
					break
				end
			end
		end
		if #shown == 0 then shown[1] = all[1] end
		sort()
	end

	local function read_on()
		local at = more
		if not at or is_reading then return end
		is_reading = true
		o.read_more(at, function(result)
			is_reading = false
			-- Something else is there by now.
			if more ~= at then return end
			more = nil
			if result.is ~= "done" then
				trouble = results.why(result)
				return noted:wrote("rows")
			end
			local part = values.fields(result.value)
			if not values.is_nil(part.more) then more = values.text(part.more) end
			if not values.is_nil(part.losses) then for _, one in ipairs(values.items(part.losses)) do losses[#losses + 1] = one end end
			add(values.items(part.items))
		end)
	end

	local source = { count = function()
		noted:read("rows")
		return #order
	end, key_at = function(i)
		noted:read("rows")
		if i > #order - AHEAD then read_on() end
		return order[i]
	end, index_of = function(key)
		local at = places[key]
		if at then return at, true end
		return math.max(1, math.min(gone[key] or 1, #order)), false
	end, name = function(key)
		local item, column = items[by_key[key] or 0], shown[1]
		return item ~= nil and column and text_of(item, column) or key
	end } --: is(source, controls.Source)
	local list = lists.new({ name = o.name, source = source, asked = o.kept:asking():of(source), choice = o.kept:choice("chosen"), open = function(keys)
		local number = by_key[keys[1] or ""]
		local item = number and items[number]
		if number and item ~= nil then o.open(item, number) end
	end })

	return { name = o.name, kind = o.kind, items = function() return items end, put = function(new, lost, next_part)
			items, by_key, losses, more, trouble = {}, {}, { unpack(lost) }, next_part, nil
			add(new)
		end, sort = sort, count = function()
			noted:read("rows")
			return #items
		end, losses = function() return losses end, trouble = function() return trouble end, ask = function()
			-- So that one sees where the keys go.
			local choice, first = o.kept:choice("chosen"), order[1]
			if not choice.active and first then choice:activate(first) end
			list:ask()
		end,
		columns = function()
			noted:read("rows")
			return shown
		end,
		chosen = function()
			local out = {} --: is(out, List(Json))
			for _, key in ipairs(list:chosen()) do
				local item = items[by_key[key] or 0]
				if item ~= nil then out[#out + 1] = item end
			end
			return out
		end,
		table = function(key, number, menu)
			noted:read("rows")
			local names = {} --: is(names, List(things.Column))
			for i, one in ipairs(shown) do names[i] = { name = one.label } end
			return { kind = "table", key = key, look = look.sheet.table, row_look = look.of("row" .. #shown), name = o.name, columns = names, source = source, shows = number .. " " .. #shown .. " " .. (o.order() or ""), list = list, menu = menu,
				row = function(row)
					noted:read("rows")
					local item, cells = items[by_key[row] or 0], {}
					--: is(cells, List(things.Cell))
					for i, column in ipairs(shown) do cells[i] = { look = look.of("cell" .. i), text = item ~= nil and text_of(item, column) or "" } end
					return cells
				end }
		end }
end
--: is_function(M.new, { Options }, { Listed })

return M
