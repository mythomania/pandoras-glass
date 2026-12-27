-- In which order the things in a list are, which of them are shown, and what is said about each: as data for each kind of list, and what makes of it what everything.arranged files by. It doesn't draw anything.
--
--   Kind: what can be shown, sorted and filtered in one kind of list, such as folders (arranging.FOLDER). Nothing in it is a function
--     parts, groups, sort, layout: below. has_folders: some of its things contain others, which can come first. words_in: the property that the words of the filter have to be in; nil: any
--   Part: something that is known about a thing, such as its size. It can be a column of the list, a line below the names of the tiles, and what the list is sorted by; "sort_by_" and "show_" with its id are
--     the actions for it (shipped.people). name: as properties are called, with the unit at the end. wide: its column, in heights of the text.
--     begins_down: people expect the newest and the largest first, but names from A
--   Group: choices of the filter, of which one or several can be on. id: what the filter calls it. name: the property that they are about
--     is: "text": the property is one of the chosen. Each choice is shown with how many things have it, and those that none has aren't shown.
--       "time": it's from `days` days before today on, and before `to_days`. "number": it's from `from` to `to`, both inclusive. Of these, one choice is on at most
--   Supply: what a list has, by key, for all of this. keys(), mark(key): as everything.arranged's Contents. name(key): what people call it. is_folder(key)
--     value(key, part): what it has for the part with this id; nil: unknown. sorts(key, part): what it's sorted by. said(key, name): the text property with this name, for counting
--     properties(key): what the filter compares. text(key, part, count): for people, where it isn't what `written` makes of the value; nil: it is. count: as in arranging.text
--   arranging.supply(listed) -> the Supply of what is in a folder (everything.listed), with its names as keys
--   arranging.orders(kind) -> the ids it can be sorted by: "name", and each part
--   Layout: a map: as: "tiles" or "list"; tiles, list: the ids of the parts that each shows, separated by spaces. preview: whether what is chosen is shown beside them, "true" or "false"; preview_wide: how wide that is (logical pixels). What isn't said is as in the kind's layout
--   arranging.shown(kind, layout) -> the parts that it shows, in the order of the kind's
--   arranging.text(part, supply, key, written, count) -> for people; "": unknown. written: ui words, as everything.words' of; nil: as it is. count: how many items a folder has, if known
--   arranging.by_name(name, is_plain) -> the value for names. Digits count as numbers, so that "2" comes before "10", and a name comes before the same with more behind it, whatever its ending is.
--     is_plain: lexicographic instead, byte by byte
--   Sort: a map: by: the id of an order; direction: "ascending" or "descending"; names: "natural" or "plain"; folders: "mixed" or "first". What isn't said is as in the kind's sort.
--     Unknown values come last in both directions. What has equal values is sorted by name.
--   Filter: a map as well: text: words that have to be in the name; and for each group its id: the ids of the choices that are on, separated by spaces. {} lets everything through
--   arranging.filing(kind, supply, sort, filter, clock) -> an arranged.Filing. supply(): the one of now, each time. clock: now and the start of today, in Unix seconds
--   arranging.conditions(kind, filter, clock) -> conditions for finding.property, as the search has them
--   arranging.says(kind, filter) -> for people, such as: Images, Last 7 days, “sea”. "": it says nothing
local arranged = require("everything.arranged")
local kinds = require("files.kinds")
local json = require("web.json")
local listed = require("everything.listed")
local property = require("finding.property")
local texts = require("unicode.texts")

local M = {}

--: local Json = json.Json
--: local Listed = listed.Listed
--: local Value = arranged.Value
--: Part = {
--:   id = String,
--:   name = String,
--:   label = String,
--:   wide = Number,
--:   begins_down = Boolean,
--: }
--: Choice = {
--:   id = String,
--:   label = String,
--:   days = Optional(Number),
--:   to_days = Optional(Number),
--:   from = Optional(Number),
--:   to = Optional(Number),
--: }
--: Group = {
--:   id = String,
--:   label = String,
--:   name = String,
--:   is = OneOf("text", "time", "number"),
--:   choices = List(Choice),
--: }
--: Kind = {
--:   id = String,
--:   parts = List(Part),
--:   groups = List(Group),
--:   sort = Map(String, String),
--:   layout = Map(String, String),
--:   has_folders = Boolean,
--:   words_in = Optional(String),
--: }
--: Supply = {
--:   keys = Function({}, { List(String) }),
--:   mark = Function({ String }, { Optional(String) }),
--:   name = Function({ String }, { String }),
--:   is_folder = Function({ String }, { Boolean }),
--:   value = Function({ String, String }, { Optional(Value) }),
--:   sorts = Function({ String, String }, { Optional(Value) }),
--:   said = Function({ String, String }, { Optional(String) }),
--:   properties = Function({ String }, { List(property.Property) }),
--:   text = Function({ String, String, Optional(Number) }, { Optional(String) }),
--: }
--: extends(Supply, arranged.Contents)
--: Written = Function({ String, Optional(Json) }, { Optional(String) })
-- What the look of a folder says of this.
--: Arranged = {
--:   sort = Optional(Map(String, String)),
--:   filter = Optional(Map(String, String)),
--:   layout = Optional(Map(String, String)),
--: }
--: Clock = {
--:   now = Number,
--:   midnight = Number,
--: }

M.SORT = { by = "name", direction = "ascending", names = "natural", folders = "mixed" }
--: is(M.SORT, Map(String, String))
M.LAYOUT = { as = "tiles", tiles = "size", list = "size date type", preview = "false", preview_wide = "320" }
--: is(M.LAYOUT, Map(String, String))

M.TIMES = {
	{ id = "today", label = "Today", days = 0, to_days = nil, from = nil, to = nil },
	{ id = "week", label = "Last 7 days", days = 6, to_days = nil, from = nil, to = nil },
	{ id = "month", label = "Last 30 days", days = 29, to_days = nil, from = nil, to = nil },
	{ id = "year", label = "Last 12 months", days = 364, to_days = nil, from = nil, to = nil },
	{ id = "older", label = "Older than 12 months", days = nil, to_days = 364, from = nil, to = nil },
}
--: is(M.TIMES, List(Choice))
M.TIME_IDS = {} --: is(M.TIME_IDS, List(String))
for i, one in ipairs(M.TIMES) do M.TIME_IDS[i] = one.id end

-- Bytes.
M.SIZES = {
	{ id = "small", label = "Under 1 MB", days = nil, to_days = nil, from = nil, to = 1e6 - 1 },
	{ id = "medium", label = "1 to 100 MB", days = nil, to_days = nil, from = 1e6, to = 1e8 },
	{ id = "large", label = "Over 100 MB", days = nil, to_days = nil, from = 1e8 + 1, to = nil },
}
--: is(M.SIZES, List(Choice))
M.SIZE_IDS = {} --: is(M.SIZE_IDS, List(String))
for i, one in ipairs(M.SIZES) do M.SIZE_IDS[i] = one.id end

local file_kinds = {} --: is(file_kinds, List(Choice))
for i, one in ipairs(kinds.all) do file_kinds[i] = { id = one.id, label = one.label, days = nil, to_days = nil, from = nil, to = nil } end

M.parts = {
	{ id = "size", name = "size_bytes", label = "Size", wide = 5.5, begins_down = true },
	{ id = "date", name = "changed_at_unix_seconds", label = "Date modified", wide = 10, begins_down = true },
	{ id = "type", name = "kind", label = "Type", wide = 8.5, begins_down = false },
}
--: is(M.parts, List(Part))

M.FOLDER = { id = "folder", parts = M.parts, sort = M.SORT, layout = M.LAYOUT, has_folders = true, words_in = property.names.title, groups = {
	{ id = "kinds", label = "Type", name = "kind", is = "text", choices = file_kinds },
	{ id = "modified", label = "Date modified", name = "changed_at", is = "time", choices = M.TIMES },
	{ id = "size", label = "Size", name = "size_bytes", is = "number", choices = M.SIZES },
} }
--: is(M.FOLDER, Kind)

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

local places = {} --: is(places, Map(String, Number))
for i, one in ipairs(kinds.all) do places[one.id] = i end

function M.supply(all)
	--: is(all, Listed)
	local function kind_of(key)
		--: is(key, String)
		return all.is_folder(all.index[key] or 0) and "folder" or kinds.of(key)
	end
	--: is_function(kind_of, { String }, { String })
	local function value(key, part)
		--: is(key, String); is(part, String)
		local i = all.index[key] or 0
		if part == "size" then return all.size(i) elseif part == "date" then return all.changed_at(i) elseif part == "type" then return all.is_folder(i) and "Folder" or kinds.type_text(key) end
		return nil
	end
	--: is_function(value, { String, String }, { Optional(Value) })
	local own = { keys = function() return all.names end, mark = function(key)
		local i = all.index[key]
		return i and all.mark(i) or nil
	end, name = function(key) return key end, is_folder = function(key) return all.is_folder(all.index[key] or 0) end, value = value, sorts = function(key, part)
		if part ~= "type" then return value(key, part) end
		return tostring(10 + (places[kind_of(key)] or 80)) .. " " .. (all.is_folder(all.index[key] or 0) and "" or kinds.ending(key))
	end, said = function(key, name) return name == "kind" and kind_of(key) or nil end, properties = function(key)
		local i = all.index[key] or 0
		local out, size, changed = { property.title(key), { is = "text", name = "kind", text = kind_of(key) } }, all.size(i), all.changed_at(i)
		--: is(out, List(property.Property))
		if size then out[#out + 1] = { is = "number", name = "size_bytes", number = size } end
		if changed then out[#out + 1] = { is = "time", name = "changed_at", unix_seconds = changed } end
		return out
	end, text = function(key, part, count)
		if part ~= "size" or not all.is_folder(all.index[key] or 0) then return nil end
		return count and (count == 1 and "1 item" or json.number(count) .. " items") or ""
	end } --: is(own, Supply)
	return own
end
--: is_function(M.supply, { Listed }, { Supply })

function M.orders(kind)
	--: is(kind, Kind)
	local out = { "name" } --: is(out, List(String))
	for _, part in ipairs(kind.parts) do out[#out + 1] = part.id end
	return out
end
--: is_function(M.orders, { Kind }, { List(String) })

function M.shown(kind, layout)
	--: is(kind, Kind); is(layout, Map(String, String))
	local as = layout.as or kind.layout.as or ""
	local wanted, out = {}, {} --: is(wanted, Set(String)); is(out, List(Part))
	for id in (layout[as] or kind.layout[as] or ""):gmatch("%S+") do wanted[id] = true end
	for _, one in ipairs(kind.parts) do if wanted[one.id] then out[#out + 1] = one end end
	return out
end
--: is_function(M.shown, { Kind, Map(String, String) }, { List(Part) })

function M.text(part, supply, key, written, count)
	--: is(part, Part); is(supply, Supply); is(key, String); is(written, Optional(Written)); is(count, Optional(Number))
	local own = supply.text(key, part.id, count)
	if own then return own end
	local value = supply.value(key, part.id)
	if value == nil then return "" end
	return written and written(part.name, value) or tostring(value)
end
--: is_function(M.text, { Part, Supply, String, Optional(Written), Optional(Number) }, { String })

local DAY = 86400
function M.conditions(kind, filter, clock)
	--: is(kind, Kind); is(filter, Map(String, String)); is(clock, Clock)
	local out = {} --: is(out, List(property.Condition))
	for word in (filter.text or ""):gmatch("%S+") do out[#out + 1] = { is = "text has", name = kind.words_in, text = word } end
	for _, group in ipairs(kind.groups) do
		local chosen = filter[group.id] or ""
		if group.is == "text" then
			local any = {} --: is(any, List(property.Condition))
			for id in chosen:gmatch("%S+") do any[#any + 1] = { is = "text is", name = group.name, text = id } end
			if #any > 0 then out[#out + 1] = { is = "any of", conditions = any } end
			continue
		end
		for _, one in ipairs(group.choices) do
			if one.id ~= chosen then continue end
			local from, to = one.days, one.to_days
			if group.is == "time" then out[#out + 1] = { is = "time from before", name = group.name, from_unix_seconds = from and clock.midnight - from * DAY or nil, before_unix_seconds = to and clock.midnight - to * DAY or nil }
			else out[#out + 1] = { is = "number from to", name = group.name, from = one.from, to = one.to } end
		end
	end
	return property.folded_conditions(out)
end
--: is_function(M.conditions, { Kind, Map(String, String), Clock }, { List(property.Condition) })

function M.filing(kind, supply, sort, filter, clock)
	--: is(kind, Kind); is(supply, Function({}, { Supply })); is(sort, Map(String, String)); is(filter, Map(String, String)); is(clock, Clock)
	local by, is_plain, is_first = sort.by or kind.sort.by or "name", sort.names == "plain", kind.has_folders and sort.folders == "first"
	local is_part = false
	for _, part in ipairs(kind.parts) do is_part = is_part or part.id == by end
	local conditions = M.conditions(kind, filter, clock)
	local own = { is_down = sort.direction == "descending", filed_of = function(key)
		local now = supply()
		local name = by_name(now.name(key), is_plain)
		local is_folder = is_first and now.is_folder(key)
		-- The name is the value where it's sorted by, so that it goes the other way round too.
		if not is_part then return is_folder, name, "" end
		return is_folder, now.sorts(key, by), name
	end, fits = function(key) return #conditions == 0 or property.fits_folded(property.folded(supply().properties(key)), conditions) == true end } --: is(own, arranged.Filing)
	return own
end
--: is_function(M.filing, { Kind, Function({}, { Supply }), Map(String, String), Map(String, String), Clock }, { arranged.Filing })

function M.says(kind, filter)
	--: is(kind, Kind); is(filter, Map(String, String))
	local out = {} --: is(out, List(String))
	for _, group in ipairs(kind.groups) do
		local chosen = {} --: is(chosen, Set(String))
		for id in (filter[group.id] or ""):gmatch("%S+") do chosen[id] = true end
		for _, one in ipairs(group.choices) do if chosen[one.id] then out[#out + 1] = one.label end end
	end
	local words = (filter.text or ""):match("^%s*(.-)%s*$") or ""
	if words ~= "" then out[#out + 1] = "“" .. words .. "”" end
	return table.concat(out, ", ")
end
--: is_function(M.says, { Kind, Map(String, String) }, { String })

return M
