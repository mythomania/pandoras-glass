-- In which order the things in a folder are, which of them are shown, and what is said about each. It doesn't draw anything.
--
--   Order: value(thing): what it's sorted by, a text (compared byte by byte) or a number; nil: unknown, and such things come last in both directions. What has equal values is sorted by name.
--   Part: something that is known about a thing, such as its size. Another one is one more entry in arranging.parts, with labels in shipped.people as "sort_by_" and "show_" and its id: then it can be a
--     column of the list, a line below the names of the tiles, and what a folder is sorted by. It has to be in the listing of the folder already, as nothing is read for it
--     name: as properties are called, with the unit at the end. value(thing). sorts(thing): what it's sorted by, if that's something else. wide: its column, in heights of the text
--   arranging.orders: by name, and by each part
--   Layout: a map, as in look.json: as: "tiles" or "list"; tiles, list: the ids of the parts that each shows, separated by spaces. What isn't said is as in arranging.LAYOUT
--   arranging.shown(layout) -> the parts that it shows, in the order of arranging.parts
--   arranging.text(part, thing, written, count) -> for people; "": unknown. written: ui words, as everything.words' of; nil: as it is. count: how many items a folder has, if known
--   arranging.by_name(name, is_plain) -> the value for names. Digits count as numbers, so that "2" comes before "10", and a name comes before the same with more behind it, whatever its ending is.
--     is_plain: lexicographic instead, byte by byte
--   Sort: a map, as in look.json: by: the id of an order; direction: "ascending" or "descending"; names: "natural" or "plain"; folders: "mixed" or "first". What isn't said is as in arranging.SORT
--   Filter: a map as well: text: words that have to be in the name; kinds: ids of files.kinds, separated by spaces, one of which it has to be; modified: an id of arranging.TIMES; size: one of
--     arranging.SIZES. {} lets everything through
--   arranging.sorter(sort) -> a function that sorts a list of things in place. It remembers the values, so it's to be kept until the sort is another
--   arranging.conditions(filter, clock) -> conditions for finding.property, as the search has them; arranging.properties(thing) -> what they apply to
--     clock: now and the start of today, in Unix seconds
--   arranging.says(filter) -> for people, such as: Images, Last 7 days, “sea”. "": it says nothing
local kinds = require("files.kinds")
local json = require("web.json")
local property = require("finding.property")
local texts = require("unicode.texts")
local thing = require("everything.thing")

local M = {}

--: local Json = json.Json
--: local Thing = thing.Thing
--: Value = OneOf(String, Number)
--: Order = { id = String, begins_down = Boolean, value = Function({ Thing, Boolean }, { Optional(Value) }) }
--: Part = { id = String, name = String, label = String, wide = Number, begins_down = Boolean, value = Function({ Thing }, { Optional(Value) }), sorts = Optional(Function({ Thing }, { Optional(Value) })) }
--: Written = Function({ String, Optional(Json) }, { Optional(String) })
-- What the look of a folder says of this.
--: Arranged = { sort = Optional(Map(String, String)), filter = Optional(Map(String, String)), layout = Optional(Map(String, String)) }
--: Compared = { thing = thing.Thing, name = String, value = Optional(Value) }
--: Clock = { now = Number, midnight = Number }
-- days: from so many days before today. to_days: until before that. from_bytes, to_bytes: both inclusive
--: Time = { id = String, label = String, days = Optional(Number), to_days = Optional(Number) }
--: Size = { id = String, label = String, from_bytes = Optional(Number), to_bytes = Optional(Number) }

M.SORT = { by = "name", direction = "ascending", names = "natural", folders = "mixed" }
--: is(M.SORT, Map(String, String))
M.LAYOUT = { as = "tiles", tiles = "size", list = "size date type" }
--: is(M.LAYOUT, Map(String, String))

M.TIMES = {
	{ id = "today", label = "Today", days = 0, to_days = nil },
	{ id = "week", label = "Last 7 days", days = 6, to_days = nil },
	{ id = "month", label = "Last 30 days", days = 29, to_days = nil },
	{ id = "year", label = "Last 12 months", days = 364, to_days = nil },
	{ id = "older", label = "Older than 12 months", days = nil, to_days = 364 },
}
--: is(M.TIMES, List(Time))
M.TIME_IDS = {} --: is(M.TIME_IDS, List(String))
for i, one in ipairs(M.TIMES) do M.TIME_IDS[i] = one.id end

M.SIZES = {
	{ id = "small", label = "Under 1 MB", from_bytes = nil, to_bytes = 1e6 - 1 },
	{ id = "medium", label = "1 to 100 MB", from_bytes = 1e6, to_bytes = 1e8 },
	{ id = "large", label = "Over 100 MB", from_bytes = 1e8 + 1, to_bytes = nil },
}
--: is(M.SIZES, List(Size))
M.SIZE_IDS = {} --: is(M.SIZE_IDS, List(String))
for i, one in ipairs(M.SIZES) do M.SIZE_IDS[i] = one.id end

local function natural(text)
	--: is(text, String)
	-- The count of digits before them makes longer numbers larger. The zero keeps them where digits are among other characters.
	text = texts.fold(text)
	if not text:find("%d") then return text end
	local out = {} --: is(out, List(String))
	for before, digits in text:gmatch("(%D*)(%d+)") do
		local number = digits:gsub("^0+", "")
		out[#out + 1] = before .. "0" .. tostring(1000 + texts.size(number)) .. number
	end
	out[#out + 1] = text:match("%d(%D+)$") or ""
	return table.concat(out)
end
--: is_function(natural, { String }, { String })

local function by_name(name, is_plain)
	--: is(name, String); is(is_plain, Boolean)
	if is_plain then return name end
	local stem, ending = name:match("^(.+)(%.[^.]*)$")
	return natural(stem or name) .. "\0" .. natural(ending or "") .. "\0" .. name
end
--: is_function(by_name, { String, Boolean }, { String })
M.by_name = by_name

local function is_folder(one) return one.value.is == "folder" end
--: is_function(is_folder, { Thing }, { Boolean })

-- A number that a thing has itself, or its file.
local function number_of(one, name)
	--: is(one, Thing); is(name, String)
	local own, file = one.value[name], one.value.file
	if own == nil and type(file) == "table" then
		if file.is == "object" then own = file.fields[name] else own = nil end
	end
	return type(own) == "number" and own or nil
end
--: is_function(number_of, { Thing, String }, { Optional(Number) })
local function size_of(one) return number_of(one, "size_bytes") end
--: is_function(size_of, { Thing }, { Optional(Number) })
local function changed_at(one) return number_of(one, "changed_at_unix_seconds") end
--: is_function(changed_at, { Thing }, { Optional(Number) })

local function kind_of(one) return is_folder(one) and "folder" or kinds.of(one.name) end
--: is_function(kind_of, { Thing }, { String })
M.kind_of = kind_of

local places = {} --: is(places, Map(String, Number))
for i, one in ipairs(kinds.all) do places[one.id] = i end

-- begins_down: people expect the newest and the largest first, but names from A.
M.parts = {
	{ id = "size", name = "size_bytes", label = "Size", wide = 5.5, begins_down = true, value = size_of, sorts = nil },
	{ id = "date", name = "changed_at_unix_seconds", label = "Date modified", wide = 10, begins_down = true, value = changed_at, sorts = nil },
	{ id = "type", name = "kind", label = "Type", wide = 8.5, begins_down = false, value = function(one) return is_folder(one) and "Folder" or kinds.type_text(one.name) end,
		sorts = function(one) return tostring(10 + (places[kind_of(one)] or 80)) .. " " .. (is_folder(one) and "" or kinds.ending(one.name)) end },
}
--: is(M.parts, List(Part))

M.orders = { { id = "name", begins_down = false, value = function(one, is_plain) return by_name(one.name, is_plain) end } }
--: is(M.orders, List(Order))
for _, part in ipairs(M.parts) do
	local value = part.sorts or part.value --: is(value, Function({ Thing }, { Optional(Value) }))
	M.orders[#M.orders + 1] = { id = part.id, begins_down = part.begins_down, value = function(one, _)
		return value(one)
	end }
end

function M.shown(layout)
	--: is(layout, Map(String, String))
	local as = layout.as or M.LAYOUT.as or ""
	local wanted, out = {}, {} --: is(wanted, Set(String)); is(out, List(Part))
	for id in (layout[as] or M.LAYOUT[as] or ""):gmatch("%S+") do wanted[id] = true end
	for _, one in ipairs(M.parts) do if wanted[one.id] then out[#out + 1] = one end end
	return out
end
--: is_function(M.shown, { Map(String, String) }, { List(Part) })

function M.text(part, one, written, count)
	--: is(part, Part); is(one, Thing); is(written, Optional(Written)); is(count, Optional(Number))
	if part.id == "size" and is_folder(one) then return count and (count == 1 and "1 item" or json.number(count) .. " items") or "" end
	local value = part.value(one)
	if value == nil then return "" end
	return written and written(part.name, value) or tostring(value)
end
--: is_function(M.text, { Part, Thing, Optional(Written), Optional(Number) }, { String })

function M.sorter(sort)
	--: is(sort, Map(String, String))
	local by, is_plain, is_down, first = sort.by or M.SORT.by, sort.names == "plain", sort.direction == "descending", sort.folders == "first"
	local order = M.orders[1] --: is(order, Optional(Order))
	for _, one in ipairs(M.orders) do if one.id == by then order = one end end
	local value_of = order and order.value
	-- By name, of the things in the last list. A thing that has changed is another table.
	local known = {} --: is(known, Map(String, Compared))
	return function(list)
		--: is(list, List(Thing))
		local now = {} --: is(now, Map(String, Compared))
		for _, one in ipairs(list) do
			local own = known[one.name]
			if not own or own.thing ~= one then
				local new = { thing = one, name = by_name(one.name, is_plain), value = value_of and value_of(one, is_plain) } --: is(new, Compared)
				own = new
			end
			now[one.name] = own
		end
		known = now
		table.sort(list, function(a, b)
			if first then
				local one, other = is_folder(a), is_folder(b)
				if one ~= other then return one end
			end
			local first_one, second = now[a.name], now[b.name]
			if not first_one or not second then return false end
			local one, other = first_one.value, second.value
			if one ~= other then
				if one == nil then return false elseif other == nil then return true end
				local is_less = false
				if type(one) == "number" and type(other) == "number" then is_less = one < other
				elseif type(one) == "string" and type(other) == "string" then is_less = one < other end
				return is_less ~= is_down
			end
			return first_one.name < second.name
		end)
	end
end
--: is_function(M.sorter, { Map(String, String) }, { Function({ List(Thing) }, {}) })

function M.properties(one)
	--: is(one, Thing)
	local own, size, changed = { property.title(one.name), { is = "text", name = "kind", text = kind_of(one) } }, size_of(one), changed_at(one)
	--: is(own, List(property.Property))
	if size then own[#own + 1] = { is = "number", name = "size_bytes", number = size } end
	if changed then own[#own + 1] = { is = "time", name = "changed_at", unix_seconds = changed } end
	return own
end
--: is_function(M.properties, { Thing }, { List(property.Property) })

local DAY = 86400
function M.conditions(filter, clock)
	--: is(filter, Map(String, String)); is(clock, Clock)
	local out, any = {}, {} --: is(out, List(property.Condition)); is(any, List(property.Condition))
	for word in (filter.text or ""):gmatch("%S+") do out[#out + 1] = { is = "text has", name = property.names.title, text = word } end
	for id in (filter.kinds or ""):gmatch("%S+") do any[#any + 1] = { is = "text is", name = "kind", text = id } end
	if #any > 0 then out[#out + 1] = { is = "any of", conditions = any } end
	for _, one in ipairs(M.TIMES) do
		if one.id ~= filter.modified then continue end
		local from, to = one.days, one.to_days
		out[#out + 1] = { is = "time from before", name = "changed_at", from_unix_seconds = from and clock.midnight - from * DAY or nil, before_unix_seconds = to and clock.midnight - to * DAY or nil }
	end
	for _, one in ipairs(M.SIZES) do
		if one.id == filter.size then out[#out + 1] = { is = "number from to", name = "size_bytes", from = one.from_bytes, to = one.to_bytes } end
	end
	return property.folded_conditions(out)
end
--: is_function(M.conditions, { Map(String, String), Clock }, { List(property.Condition) })

function M.says(filter)
	--: is(filter, Map(String, String))
	local out, chosen = {}, {} --: is(out, List(String)); is(chosen, Set(String))
	for id in (filter.kinds or ""):gmatch("%S+") do chosen[id] = true end
	for _, one in ipairs(kinds.all) do if chosen[one.id] then out[#out + 1] = one.label end end
	for _, one in ipairs(M.TIMES) do if one.id == filter.modified then out[#out + 1] = one.label end end
	for _, one in ipairs(M.SIZES) do if one.id == filter.size then out[#out + 1] = one.label end end
	local words = (filter.text or ""):match("^%s*(.-)%s*$") or ""
	if words ~= "" then out[#out + 1] = "“" .. words .. "”" end
	return table.concat(out, ", ")
end
--: is_function(M.says, { Map(String, String) }, { String })

return M
