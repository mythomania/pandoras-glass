-- In which order the things in a folder are, which of them are shown, and what is said about each. It doesn't draw anything.
--
-- `all` is a listed.Listed, and i the number of something in it.
--
--   Order: value(all, i): what it's sorted by, a text (compared byte by byte) or a number; nil: unknown, and such things come last in both directions. What has equal values is sorted by name.
--   Part: something that is known about a thing, such as its size. Another one is one more entry in arranging.parts, with labels in shipped.people as "sort_by_" and "show_" and its id: then it can be a
--     column of the list, a line below the names of the tiles, and what a folder is sorted by. It has to be in the listing of the folder already, as nothing is read for it
--     name: as properties are called, with the unit at the end. value(all, i). sorts(all, i): what it's sorted by, if that's something else. wide: its column, in heights of the text
--   arranging.orders: by name, and by each part
--   Layout: a map: as: "tiles" or "list"; tiles, list: the ids of the parts that each shows, separated by spaces. preview: whether what is chosen is shown beside them, "true" or "false"; preview_wide: how wide that is (logical pixels). What isn't said is as in arranging.LAYOUT
--   arranging.shown(layout) -> the parts that it shows, in the order of arranging.parts
--   arranging.text(part, all, i, written, count) -> for people; "": unknown. written: ui words, as everything.words' of; nil: as it is. count: how many items a folder has, if known
--   arranging.by_name(name, is_plain) -> the value for names. Digits count as numbers, so that "2" comes before "10", and a name comes before the same with more behind it, whatever its ending is.
--     is_plain: lexicographic instead, byte by byte
--   Sort: a map: by: the id of an order; direction: "ascending" or "descending"; names: "natural" or "plain"; folders: "mixed" or "first". What isn't said is as in arranging.SORT
--   Filter: a map as well: text: words that have to be in the name; kinds: ids of files.kinds, separated by spaces, one of which it has to be; modified: an id of arranging.TIMES; size: one of
--     arranging.SIZES. {} lets everything through
--   arranging.sorter(sort) -> a function(all, numbers) that sorts the numbers in place
--   arranging.conditions(filter, clock) -> conditions for finding.property, as the search has them; arranging.properties(all, i) -> what they apply to
--     clock: now and the start of today, in Unix seconds
--   arranging.says(filter) -> for people, such as: Images, Last 7 days, “sea”. "": it says nothing
local kinds = require("files.kinds")
local json = require("web.json")
local listed = require("everything.listed")
local property = require("finding.property")
local texts = require("unicode.texts")

local M = {}

--: local Json = json.Json
--: local Listed = listed.Listed
--: Value = OneOf(String, Number)
--: Order = { id = String, begins_down = Boolean, value = Function({ Listed, Number, Boolean }, { Optional(Value) }) }
--: Part = { id = String, name = String, label = String, wide = Number, begins_down = Boolean, value = Function({ Listed, Number }, { Optional(Value) }), sorts = Optional(Function({ Listed, Number }, { Optional(Value) })) }
--: Written = Function({ String, Optional(Json) }, { Optional(String) })
-- What the look of a folder says of this.
--: Arranged = { sort = Optional(Map(String, String)), filter = Optional(Map(String, String)), layout = Optional(Map(String, String)) }
--: Clock = { now = Number, midnight = Number }
-- days: from so many days before today. to_days: until before that. from_bytes, to_bytes: both inclusive
--: Time = { id = String, label = String, days = Optional(Number), to_days = Optional(Number) }
--: Size = { id = String, label = String, from_bytes = Optional(Number), to_bytes = Optional(Number) }

M.SORT = { by = "name", direction = "ascending", names = "natural", folders = "mixed" }
--: is(M.SORT, Map(String, String))
M.LAYOUT = { as = "tiles", tiles = "size", list = "size date type", preview = "false", preview_wide = "320" }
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

local function kind_of(all, i) return all.is_folder(i) and "folder" or kinds.of(all.names[i] or "") end
--: is_function(kind_of, { Listed, Number }, { String })
M.kind_of = kind_of

local places = {} --: is(places, Map(String, Number))
for i, one in ipairs(kinds.all) do places[one.id] = i end

-- begins_down: people expect the newest and the largest first, but names from A.
M.parts = {
	{ id = "size", name = "size_bytes", label = "Size", wide = 5.5, begins_down = true, value = function(all, i) return all.size(i) end, sorts = nil },
	{ id = "date", name = "changed_at_unix_seconds", label = "Date modified", wide = 10, begins_down = true, value = function(all, i) return all.changed_at(i) end, sorts = nil },
	{ id = "type", name = "kind", label = "Type", wide = 8.5, begins_down = false, value = function(all, i) return all.is_folder(i) and "Folder" or kinds.type_text(all.names[i] or "") end,
		sorts = function(all, i) return tostring(10 + (places[kind_of(all, i)] or 80)) .. " " .. (all.is_folder(i) and "" or kinds.ending(all.names[i] or "")) end },
}
--: is(M.parts, List(Part))

M.orders = { { id = "name", begins_down = false, value = function(all, i, is_plain) return by_name(all.names[i] or "", is_plain) end } }
--: is(M.orders, List(Order))
for _, part in ipairs(M.parts) do
	local value = part.sorts or part.value --: is(value, Function({ Listed, Number }, { Optional(Value) }))
	M.orders[#M.orders + 1] = { id = part.id, begins_down = part.begins_down, value = function(all, i, _)
		return value(all, i)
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

function M.text(part, all, i, written, count)
	--: is(part, Part); is(all, Listed); is(i, Number); is(written, Optional(Written)); is(count, Optional(Number))
	if part.id == "size" and all.is_folder(i) then return count and (count == 1 and "1 item" or json.number(count) .. " items") or "" end
	local value = part.value(all, i)
	if value == nil then return "" end
	return written and written(part.name, value) or tostring(value)
end
--: is_function(M.text, { Part, Listed, Number, Optional(Written), Optional(Number) }, { String })

function M.sorter(sort)
	--: is(sort, Map(String, String))
	local by, is_plain, is_down, first = sort.by or M.SORT.by, sort.names == "plain", sort.direction == "descending", sort.folders == "first"
	local order = M.orders[1] --: is(order, Optional(Order))
	for _, one in ipairs(M.orders) do if one.id == by then order = one end end
	local value_of = order and order.value
	return function(all, numbers)
		--: is(all, Listed); is(numbers, List(Number))
		local by_names, values = {}, {} --: is(by_names, Map(Number, String)); is(values, Map(Number, Value))
		for _, i in ipairs(numbers) do by_names[i] = by_name(all.names[i] or "", is_plain) end
		if value_of and by ~= "name" then for _, i in ipairs(numbers) do values[i] = value_of(all, i, is_plain) end end
		table.sort(numbers, function(a, b)
			if first then
				local one, other = all.is_folder(a), all.is_folder(b)
				if one ~= other then return one end
			end
			if by == "name" then
				local one, other = by_names[a] or "", by_names[b] or ""
				return is_down and other < one or not is_down and one < other
			end
			local one, other = values[a], values[b]
			if one ~= other then
				if one == nil then return false elseif other == nil then return true end
				local is_less = false
				if type(one) == "number" and type(other) == "number" then is_less = one < other
				elseif type(one) == "string" and type(other) == "string" then is_less = one < other end
				return is_less ~= is_down
			end
			return (by_names[a] or "") < (by_names[b] or "")
		end)
	end
end
--: is_function(M.sorter, { Map(String, String) }, { Function({ Listed, List(Number) }, {}) })

function M.properties(all, i)
	--: is(all, Listed); is(i, Number)
	local own, size, changed = { property.title(all.names[i] or ""), { is = "text", name = "kind", text = kind_of(all, i) } }, all.size(i), all.changed_at(i)
	--: is(own, List(property.Property))
	if size then own[#own + 1] = { is = "number", name = "size_bytes", number = size } end
	if changed then own[#own + 1] = { is = "time", name = "changed_at", unix_seconds = changed } end
	return own
end
--: is_function(M.properties, { Listed, Number }, { List(property.Property) })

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
