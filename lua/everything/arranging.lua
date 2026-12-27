-- In which order the things in a list are, which of them are shown, and what is said about each: as data for each kind of list, and what makes of it what everything.arranged files by. It doesn't draw anything.
--
--   Kind: what can be shown, sorted and filtered in one kind of list, such as folders (arranging.FOLDER). Nothing in it is a function
--     label: what such lists are called, as a plural. parts, groups, sort, layout: below. has_folders: some of its things contain others, which can come first. words_in: the property that the words of the filter have to be in; nil: any
--     squares_by: the id of the part, a number, that is the area of each thing in the layout "squares" (everything.squares); nil: the kind has no such layout
--   Part: something that is known about a thing, such as its size. It can be a column of the list, a line below the names of the tiles, and what the list is sorted by; "sort_by_" and "show_" with its id are
--     the actions for it (shipped.people). name: as properties are called, with the unit at the end. wide: its column, in heights of the text.
--     begins_down: people expect the newest and the largest first, but names from A
--     of: it's inside the files of these kinds (files.kinds' ids, separated by spaces), so it's only known once a file was read (files.read_values); nil: the list says it of each.
--       An entry with a dot is an ending instead (".gguf"), for files that have no kind of their own.
--     is_count: a count that can be large, written short: "7.24 B", "495 M"
--       It's offered where there are such files. with: another property that is said with it, as "1920 × 1080"; it's then sorted by the product of both
--     measured: it's the thing with all that it contains, so it's only known once that was measured, which begins when somebody shows the part or sorts by it (everything.measuring)
--     summed: of several things it's said as their sum (arranging.summed); else as what all of them have, or from the least to the most
--     offered: the supply says whether it has it at all (its `offers`), as only a folder in a repository has a status there; nil: every list of the kind has it
--     whole: of a summed part: the id of the measured part that is the same with all that a thing contains. A sum takes that where it's known, and is "at least" where a thing
--       that contains others has none
--     set: it's a property that people set (finding.settable). Such a part comes from a More; it's read when somebody looks at it, sorts by it or filters by it (Supply's want)
--   Group: choices of the filter, of which one or several can be on. id: what the filter calls it. name: the property that they are about
--     is: "text": the property is one of the chosen. Each choice is shown with how many things have it, and those that none has aren't shown.
--       "time": it's from `days` days before today on, and before `to_days`. "number": it's from `from` to `to`, both inclusive. Of these, one choice is on at most
--     of: as a Part's: the property is inside the files of these kinds. The group is offered where there are such files, each choice with how many have it, once all of them are read
--       While one of its choices is on, a file of these kinds that wasn't read yet is hidden, as nobody knows whether it fits
--     A choice with has = false: the files of these kinds that were read and don't have the property
--     one, many: of a choice of a "text" group: what one thing and several things with it are called after their count, as "image" and "images"; nil: they aren't counted (arranging.summed)
--   Supply: what a list has, by key, for all of this. keys(), mark(key): as everything.arranged's Contents. name(key): what people call it. is_folder(key)
--     value(key, part): what it has for the part with this id; nil: unknown. sorts(key, part): what it's sorted by. said(key, name): the text property with this name, for counting
--     properties(key): what the filter compares. text(key, part, count): for people, where it isn't what `written` makes of the value; nil: it is. count: as in arranging.text
--     want(key, part): somebody looks at this part of it, so if it has to be read, it's read before others. there(kinds): whether it has things of one of these kinds
--     reading: of what has to be read. left(kinds) -> how many things of these kinds aren't read yet. all(kinds): reads them all. stop(): no more are read
--     is_read(key): what is inside it is known
--     want, there, reading, is_read: nil: nothing has to be read
--     is_least(key, part): what value(key, part) says is a lower bound, as of a folder with parts that can't be read; nil: never
--     offers(part): whether it has the part with this id, for a part that is `offered`; nil: none of them
--     pieces(text): the pieces of the filter's text (TypedPiece), if the supply knows some of them as more than words, such as "rating:>3" for a part that people set
--       (everything.set_parts); nil: it's words with blanks between them
--     suggest(text, caret): how the piece of the filter's text at this byte could go on (a Suggestion), where `pieces` knows names; nil: nothing is offered
--   More: parts that the kind doesn't say, as somebody else has them of the things of a list: the properties that people set (everything.set_parts)
--     kind(base) -> the Kind with them, for one list. label(id): what the action "sort_by_" or "show_" with the id of such a part is called; nil: it isn't one
--     open(kind, thing_of, came) -> an Opened, for a list that is shown. thing_of(key): the thing with this key of the list, or nil. came(key): what it has is known now
--     Opened: supply(inner) -> the Supply that also has these parts. again(keys): these may have others now; nil: all. close()
--   Read: what was read of the things of one list: known(key), want(key, is_first), stop(): as files.read_values has them, by the list's keys
--   arranging.supply(listed, read) -> the Supply of what is in a folder (everything.listed), with its names as keys. read: a Read; nil: nothing is read
--   arranging.offered(kind, supply) -> the parts that it has something for
--   arranging.read_names(kind) -> the names of the properties that have to be read from inside files for its parts and groups
--   arranging.read_kinds(kind, sort, filter) -> the kinds of files that have to be read to sort and filter like this, separated by spaces; "": none
--   arranging.counts(group, supply) -> for a group with `of`: by the id of each choice, how many things that were read have it
--   arranging.orders(kind, supply) -> the ids it can be sorted by: "name", and each offered part; without a supply, each part
--   Layout: a map: as: "tiles", "list", or "squares" for a kind with squares_by; tiles, list: the ids of the parts that each shows, separated by spaces. preview: whether what is chosen is shown beside them, "true" or "false"; preview_wide: how wide that is (logical pixels). What isn't said is as in the kind's layout
--   arranging.shown(kind, layout) -> the parts that it shows, in the order of the kind's
--   arranging.text(part, supply, key, written, count) -> for people; "": unknown. written: ui words, as everything.words' of; nil: as it is. count: how many items a folder has, if known
--   arranging.summed(kind, supply, keys, written) -> a Summed: what the things with these keys have together, from what the supply knows now; nothing is read or measured for it
--     kinds: how many there are of each choice of the kind's "text" groups, such as "9 images, 4 videos, 1 folder"; "": the kind has none that are counted
--     lines: one for each part that says something of them: label, and text, such as "at least 4.2 GB" or "Mar 3 – Dec 27"
--     unread: the keys of those that have a part which isn't read yet, so that a line can say more once they are (supply.want)
--   arranging.by_name(name, is_plain) -> the value for names. Digits count as numbers, so that "2" comes before "10", and a name comes before the same with more behind it, whatever its ending is.
--     is_plain: lexicographic instead, byte by byte
--   Sort: a map: by: the id of an order; direction: "ascending" or "descending"; names: "natural" or "plain"; folders: "mixed" or "first". What isn't said is as in the kind's sort.
--     Unknown values come last in both directions. What has equal values is sorted by name.
--   Filter: a map as well: text: words that have to be in the name; and for each group its id: the ids of the choices that are on, separated by spaces. {} lets everything through
--   arranging.filing(kind, supply, sort, filter, clock) -> an arranged.Filing. supply(): the one of now, each time. clock: now and the start of today, in Unix seconds
--   arranging.conditions(kind, filter, clock, pieces) -> conditions for finding.property, as the search has them. pieces: a Supply's, or nil

--   arranging.says(kind, filter) -> for people, such as: Images, Last 7 days, “sea”. "": it says nothing
local arranged = require("everything.arranged")
local kinds = require("files.kinds")
local json = require("web.json")
local listed = require("everything.listed")
local property = require("finding.property")
local texts = require("unicode.texts")
local thing = require("everything.thing")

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
--:   of = Optional(String),
--:   with = Optional(String),
--:   is_count = Optional(Boolean),
--:   measured = Optional(Boolean),
--:   bar = Optional(Boolean),
--:   summed = Optional(Boolean),
--:   whole = Optional(String),
--:   set = Optional(Boolean),
--:   offered = Optional(Boolean),
--: }
--: Choice = {
--:   id = String,
--:   label = String,
--:   days = Optional(Number),
--:   to_days = Optional(Number),
--:   from = Optional(Number),
--:   to = Optional(Number),
--:   has = Optional(Boolean),
--:   one = Optional(String),
--:   many = Optional(String),
--: }
--: Group = {
--:   id = String,
--:   label = String,
--:   name = String,
--:   is = OneOf("text", "time", "number"),
--:   choices = List(Choice),
--:   of = Optional(String),
--: }
--: Kind = {
--:   id = String,
--:   label = String,
--:   parts = List(Part),
--:   groups = List(Group),
--:   sort = Map(String, String),
--:   layout = Map(String, String),
--:   has_folders = Boolean,
--:   words_in = Optional(String),
--:   squares_by = Optional(String),
--: }
-- A piece of a filter's text. from, to: the first byte and the one after its last, as string.sub counts. conditions: what it compares, if the supply knows it as more than a
-- word; colon: then, the byte after the colon behind its name. word: as it is typed.
--: TypedPiece = {
--:   from = Number,
--:   to = Number,
--:   colon = Optional(Number),
--:   conditions = Optional(List(property.Condition)),
--:   word = String,
--: }
-- How a piece that is being typed could go on. label: what the piece would be. note: what that is, or nil. from_byte, to_byte, text: `text` would stand in place of
-- these bytes of the typed text, from 0. is_value: a value for a name that is typed, and not a name for a word that may be meant as a word.
--: Suggestion = {
--:   label = String,
--:   note = Optional(String),
--:   from_byte = Number,
--:   to_byte = Number,
--:   text = String,
--:   is_value = Boolean,
--: }
--: Reading = {
--:   left = Function({ String }, { Number }),
--:   all = Function({ String }, {}),
--:   stop = Function({}, {}),
--: }
--: Read = {
--:   known = Function({ String }, { Optional(List(property.Property)) }),
--:   want = Function({ String, Boolean }, {}),
--:   stop = Function({}, {}),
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
--:   want = Optional(Function({ String, String }, {})),
--:   there = Optional(Function({ String }, { Boolean })),
--:   reading = Optional(Reading),
--:   is_read = Optional(Function({ String }, { Boolean })),
--:   is_least = Optional(Function({ String, String }, { Boolean })),
--:   pieces = Optional(Function({ String }, { List(TypedPiece) })),
--:   suggest = Optional(Function({ String, Number }, { List(Suggestion) })),
--:   offers = Optional(Function({ String }, { Boolean })),
--: }
--: extends(Supply, arranged.Contents)
--: Line = {
--:   label = String,
--:   text = String,
--: }
--: Summed = {
--:   kinds = String,
--:   lines = List(Line),
--:   unread = List(String),
--: }
--: Opened = {
--:   supply = Function({ Supply }, { Supply }),
--:   again = Function({ Optional(List(String)) }, {}),
--:   close = Function({}, {}),
--: }
--: More = {
--:   kind = Function({ Kind }, { Kind }),
--:   label = Function({ String }, { Optional(String) }),
--:   open = Function({ Kind, Function({ String }, { Optional(thing.Thing) }), Function({ String }, {}) }, { Opened }),
--: }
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

-- Seconds. The bounds are those of video sites' own filter: under 4 minutes, 4 to 20, over 20.
M.LENGTHS = {
	{ id = "short", label = "Under 4 min", from = nil, to = 240 - 1e-6 },
	{ id = "medium", label = "4 to 20 min", from = 240, to = 1200 },
	{ id = "long", label = "Over 20 min", from = 1200 + 1e-6, to = nil },
	{ id = "none", label = "No length", has = false },
}
--: is(M.LENGTHS, List(Choice))
-- Megapixels: width times height, as the column of dimensions is sorted, so a portrait and a landscape image of the same size are in the same choice. The bounds are between
-- common sizes: under 1 MP are icons, thumbnails and 720p video; up to 5 MP screenshots and 1080p to 1440p video; up to 20 MP 4K video and phone photos; above that, camera photos.
M.RESOLUTIONS = {
	{ id = "small", label = "Under 1 MP", from = nil, to = 1 - 1e-9 },
	{ id = "medium", label = "1 to 5 MP", from = 1, to = 5 },
	{ id = "large", label = "5 to 20 MP", from = 5 + 1e-9, to = 20 },
	{ id = "huge", label = "Over 20 MP", from = 20 + 1e-9, to = nil },
	{ id = "none", label = "No dimensions", has = false },
}
--: is(M.RESOLUTIONS, List(Choice))

-- As repositories.folder_state has them.
M.STATUSES = {
	{ id = "conflicted", label = "Conflicted" },
	{ id = "changed", label = "Changed" },
	{ id = "new", label = "New" },
	{ id = "ignored", label = "Ignored" },
}
--: is(M.STATUSES, List(Choice))

local file_kinds = {} --: is(file_kinds, List(Choice))
for i, one in ipairs(kinds.all) do file_kinds[i] = { id = one.id, label = one.label, days = nil, to_days = nil, from = nil, to = nil, one = one.counted, many = one.counted_many } end

-- Files of model weights (weights.reading), which files.kinds has no kind for.
local WEIGHTS = ".gguf .safetensors"
M.parts = {
	{ id = "size", name = "size_bytes", label = "Size", wide = 5.5, begins_down = true, summed = true, whole = "contained" },
	{ id = "date", name = "changed_at_unix_seconds", label = "Date modified", wide = 10, begins_down = true },
	{ id = "type", name = "kind", label = "Type", wide = 8.5, begins_down = false },
	{ id = "length", name = "length_seconds", label = "Length", wide = 5, begins_down = true, of = "video audio", summed = true },
	{ id = "dimensions", name = "width_px", label = "Dimensions", wide = 7.5, begins_down = true, of = "image video", with = "height_px" },
	{ id = "frame_rate", name = "frames_per_second", label = "Frame rate", wide = 5.5, begins_down = true, of = "video" },
	{ id = "font_family", name = "font_family", label = "Family", wide = 11, begins_down = false, of = "font" },
	{ id = "font_style", name = "font_style", label = "Style", wide = 8, begins_down = false, of = "font" },
	{ id = "architecture", name = "architecture", label = "Architecture", wide = 9, begins_down = false, of = WEIGHTS },
	{ id = "parameters", name = "parameter_count", label = "Parameters", wide = 6.5, begins_down = true, of = WEIGHTS, is_count = true },
	{ id = "quantization", name = "quantization", label = "Quantization", wide = 7.5, begins_down = false, of = WEIGHTS },
	{ id = "context_length", name = "context_length_tokens", label = "Context length", wide = 8, begins_down = true, of = WEIGHTS },
	{ id = "contained", name = "contained_bytes", label = "Size with contents", wide = 9, begins_down = true, measured = true, summed = true },
	-- Of everything.repository_signs.
	{ id = "repository", name = "repository_status", label = "Repository status", wide = 8, begins_down = false, offered = true },
}
--: is(M.parts, List(Part))

M.FOLDER = { id = "folder", label = "Folders", parts = M.parts, sort = M.SORT, layout = M.LAYOUT, has_folders = true, words_in = property.names.title, squares_by = "contained", groups = {
	{ id = "kinds", label = "Type", name = "kind", is = "text", choices = file_kinds },
	{ id = "modified", label = "Date modified", name = "changed_at", is = "time", choices = M.TIMES },
	{ id = "size", label = "Size", name = "size_bytes", is = "number", choices = M.SIZES },
	{ id = "length", label = "Length", name = "length_seconds", is = "number", choices = M.LENGTHS, of = "video audio" },
	{ id = "resolution", label = "Resolution", name = "megapixels", is = "number", choices = M.RESOLUTIONS, of = "image video" },
	{ id = "repository", label = "Repository status", name = "repository_status", is = "text", choices = M.STATUSES },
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

-- Whether a word is one of those in a text of words with spaces between.
local function is_among(word, words)
	--: is(word, String); is(words, String)
	return (" " .. words .. " "):find(" " .. word .. " ", 1, true) ~= nil
end
--: is_function(is_among, { String, String }, { Boolean })
-- Whether a thing is one of those that a part's or a group's `of` says: by its kind, or by the ending of its name.
local function is_of(kind, name, of)
	--: is(kind, String); is(name, String); is(of, String)
	return is_among(kind, of) or kind ~= "folder" and of:find(".", 1, true) ~= nil and is_among("." .. kinds.ending(name), of)
end
--: is_function(is_of, { String, String, String }, { Boolean })

local read_parts = {} --: is(read_parts, Map(String, Part))
for _, one in ipairs(M.parts) do if one.of then read_parts[one.id] = one end end

local function read_value(known, name)
	--: is(known, List(property.Property)); is(name, String)
	for _, one in ipairs(known) do
		if one.name == name then
			if one.is == "number" then return one.number elseif one.is == "text" then return one.text elseif one.is == "time" then return one.unix_seconds end
		end
	end
	return nil
end
--: is_function(read_value, { List(property.Property), String }, { Optional(Value) })

function M.supply(all, read)
	--: is(all, Listed); is(read, Optional(Read))
	local function kind_of(key)
		--: is(key, String)
		return all.is_folder(all.index[key] or 0) and "folder" or kinds.of(key)
	end
	--: is_function(kind_of, { String }, { String })
	local function value(key, part)
		--: is(key, String); is(part, String)
		local i = all.index[key] or 0
		if part == "size" then return all.size(i) elseif part == "date" then return all.changed_at(i) elseif part == "type" then return all.is_folder(i) and "Folder" or kinds.type_text(key) end
		local one, known = read_parts[part], read and read.known(key)
		return one and known and read_value(known, one.name) or nil
	end
	--: is_function(value, { String, String }, { Optional(Value) })
	local function has(key, part)
		--: is(key, String); is(part, Part)
		return is_of(kind_of(key), key, part.of or "")
	end
	--: is_function(has, { String, Part }, { Boolean })
	local kinds_there = nil --: is(kinds_there, Optional(Set(String)))
	local reading = read and { left = function(wanted)
		local n = 0
		if not read then return 0 end
		for _, key in ipairs(all.names) do if is_of(kind_of(key), key, wanted) and not read.known(key) then n = n + 1 end end
		return n
	end, all = function(wanted)
		if not read then return end
		for _, key in ipairs(all.names) do if is_of(kind_of(key), key, wanted) then read.want(key, false) end end
	end, stop = read.stop } or nil
	--: is(reading, Optional(Reading))
	local own = { keys = function() return all.names end, mark = function(key)
		local i = all.index[key]
		-- Another mark once it was read, so that it's filed again.
		return i and all.mark(i) .. (read and read.known(key) and "+" or "") or nil
	end, name = function(key) return key end, is_folder = function(key) return all.is_folder(all.index[key] or 0) end, value = value, sorts = function(key, part)
		local one, known = read_parts[part], read and read.known(key)
		local with = one and one.with
		if one and with and known then
			local a, b = read_value(known, one.name), read_value(known, with)
			return type(a) == "number" and type(b) == "number" and a * b or nil
		end
		if part ~= "type" then
			-- A text from inside a file is sorted as it's searched: "bold" beside "Bold".
			local own = value(key, part)
			return one and type(own) == "string" and texts.fold(own) or own
		end
		return tostring(10 + (places[kind_of(key)] or 80)) .. " " .. (all.is_folder(all.index[key] or 0) and "" or kinds.ending(key))
	end, said = function(key, name) return name == "kind" and kind_of(key) or nil end, properties = function(key)
		local i = all.index[key] or 0
		local out, size, changed = { property.title(key), { is = "text", name = "kind", text = kind_of(key) } }, all.size(i), all.changed_at(i)
		--: is(out, List(property.Property))
		if size then out[#out + 1] = { is = "number", name = "size_bytes", number = size } end
		if changed then out[#out + 1] = { is = "time", name = "changed_at", unix_seconds = changed } end
		for _, one in ipairs(read and read.known(key) or {}) do out[#out + 1] = one end
		return out
	end, text = function(key, part, count)
		local one, known = read_parts[part], read and read.known(key)
		local with = one and one.with
		if one and with and known then
			local a, b = read_value(known, one.name), read_value(known, with)
			return a and b and tostring(a) .. " × " .. tostring(b) or ""
		end
		if part ~= "size" or not all.is_folder(all.index[key] or 0) then return nil end
		return count and (count == 1 and "1 item" or json.number(count) .. " items") or ""
	end, want = read and function(key, part)
		local one = read_parts[part]
		if one and read and has(key, one) then read.want(key, true) end
	end or nil, there = function(wanted)
		local there = kinds_there
		if not there then
			there = {}
			for _, key in ipairs(all.names) do
				local kind = kind_of(key)
				there[kind] = true
				if kind ~= "folder" then there["." .. kinds.ending(key)] = true end
			end
			kinds_there = there
		end
		for kind in wanted:gmatch("%S+") do if there[kind] then return true end end
		return false
	end, reading = reading, is_read = read and function(key) return read ~= nil and read.known(key) ~= nil end or nil } --: is(own, Supply)
	return own
end
--: is_function(M.supply, { Listed, Optional(Read) }, { Supply })

function M.read_names(kind)
	--: is(kind, Kind)
	local out, taken = {}, {} --: is(out, List(String)); is(taken, Set(String))
	local function add(name)
		--: is(name, Optional(String))
		if name and not taken[name] then out[#out + 1], taken[name] = name, true end
	end
	--: is_function(add, { Optional(String) }, {})
	for _, part in ipairs(kind.parts) do
		if part.of then
			add(part.name)
			add(part.with)
		end
	end
	for _, group in ipairs(kind.groups) do if group.of then add(group.name) end end
	return out
end
--: is_function(M.read_names, { Kind }, { List(String) })

function M.read_kinds(kind, sort, filter)
	--: is(kind, Kind); is(sort, Map(String, String)); is(filter, Map(String, String))
	local out, by = {}, sort.by or kind.sort.by --: is(out, List(String))
	for _, part in ipairs(kind.parts) do if part.id == by then out[#out + 1] = part.of end end
	for _, group in ipairs(kind.groups) do if (filter[group.id] or "") ~= "" then out[#out + 1] = group.of end end
	return table.concat(out, " ")
end
--: is_function(M.read_kinds, { Kind, Map(String, String), Map(String, String) }, { String })

-- Whether a number is what a choice of a "number" group says.
local function is_within(one, number)
	--: is(one, Choice); is(number, Optional(Number))
	if one.has == false then return number == nil end
	local from, to = one.from, one.to
	return number ~= nil and (not from or number >= from) and (not to or number <= to)
end
--: is_function(is_within, { Choice, Optional(Number) }, { Boolean })

function M.counts(group, supply)
	--: is(group, Group); is(supply, Supply)
	local counts, wanted, is_read = {}, group.of, supply.is_read --: is(counts, Map(String, Number))
	if not wanted or not is_read then return counts end
	for _, key in ipairs(supply.keys()) do
		if not is_of(supply.said(key, "kind") or "", supply.name(key), wanted) or not is_read(key) then continue end
		local value = read_value(supply.properties(key), group.name)
		local number = type(value) == "number" and value or nil
		for _, one in ipairs(group.choices) do if is_within(one, number) then counts[one.id] = (counts[one.id] or 0) + 1 end end
	end
	return counts
end
--: is_function(M.counts, { Group, Supply }, { Map(String, Number) })

function M.offered(kind, supply)
	--: is(kind, Kind); is(supply, Supply)
	local out, there, offers = {}, supply.there, supply.offers --: is(out, List(Part))
	for _, part in ipairs(kind.parts) do
		if part.offered then
			if offers and offers(part.id) then out[#out + 1] = part end
		elseif not part.of or there and there(part.of) then out[#out + 1] = part end
	end
	return out
end
--: is_function(M.offered, { Kind, Supply }, { List(Part) })

function M.orders(kind, supply)
	--: is(kind, Kind); is(supply, Optional(Supply))
	local out = { "name" } --: is(out, List(String))
	for _, part in ipairs(supply and M.offered(kind, supply) or kind.parts) do out[#out + 1] = part.id end
	return out
end
--: is_function(M.orders, { Kind, Optional(Supply) }, { List(String) })

function M.shown(kind, layout)
	--: is(kind, Kind); is(layout, Map(String, String))
	local as = layout.as or kind.layout.as or ""
	local wanted, out = {}, {} --: is(wanted, Set(String)); is(out, List(Part))
	for id in (layout[as] or kind.layout[as] or ""):gmatch("%S+") do wanted[id] = true end
	for _, one in ipairs(kind.parts) do if wanted[one.id] then out[#out + 1] = one end end
	return out
end
--: is_function(M.shown, { Kind, Map(String, String) }, { List(Part) })

-- As weights.tensor writes counts, without zeros at the end: thousands (k), millions (M), billions (B), trillions (T).
local SHORT = { { from = 1e12, letter = "T" }, { from = 1e9, letter = "B" }, { from = 1e6, letter = "M" }, { from = 1e3, letter = "k" } }
-- A value of a part, for people.
local function said(part, value, written)
	--: is(part, Part); is(value, Value); is(written, Optional(Written))
	if part.is_count and type(value) == "number" then
		for _, one in ipairs(SHORT) do
			local n = value / one.from
			if n >= 1 then return json.number(n < 100 and math.floor(n * 100 + 0.5) / 100 or math.floor(n + 0.5)) .. " " .. one.letter end
		end
	end
	return written and written(part.name, value) or tostring(value)
end
--: is_function(said, { Part, Value, Optional(Written) }, { String })
function M.text(part, supply, key, written, count)
	--: is(part, Part); is(supply, Supply); is(key, String); is(written, Optional(Written)); is(count, Optional(Number))
	local own = supply.text(key, part.id, count)
	if own then return own end
	local value = supply.value(key, part.id)
	if value == nil then return "" end
	return said(part, value, written)
end
--: is_function(M.text, { Part, Supply, String, Optional(Written), Optional(Number) }, { String })

function M.summed(kind, supply, keys, written)
	--: is(kind, Kind); is(supply, Supply); is(keys, List(String)); is(written, Optional(Written))
	local counted = {} --: is(counted, List(String))
	for _, group in ipairs(kind.groups) do
		if group.is ~= "text" then continue end
		local counts = {} --: is(counts, Map(String, Number))
		for _, key in ipairs(keys) do
			local text = supply.said(key, group.name)
			if text then counts[text] = (counts[text] or 0) + 1 end
		end
		for _, one in ipairs(group.choices) do
			local count, single, several = counts[one.id] or 0, one.one, one.many
			if count > 0 and single and several then counted[#counted + 1] = json.number(count) .. " " .. (count == 1 and single or several) end
		end
	end
	local wholes = {} --: is(wholes, Set(String))
	for _, part in ipairs(kind.parts) do if part.whole then wholes[part.whole] = true end end
	local lines, unread, is_unread, is_read, is_least = {}, {}, {}, supply.is_read, supply.is_least --: is(lines, List(Line)); is(unread, List(String)); is(is_unread, Set(String))
	for _, part in ipairs(M.offered(kind, supply)) do
		if wholes[part.id] then continue end
		local of, whole = part.of, part.whole
		-- sum, least: of a summed part. first, last: the keys of those with the least and the most, by what they're sorted by.
		local sum, least, known, first, last, low, high = 0, false, 0, nil, nil, nil, nil
		--: is(first, Optional(String)); is(last, Optional(String)); is(low, Optional(Value)); is(high, Optional(Value))
		for _, key in ipairs(keys) do
			if of then
				if not is_of(supply.said(key, "kind") or "", supply.name(key), of) then continue end
				if is_read and not is_read(key) then
					if not is_unread[key] then unread[#unread + 1], is_unread[key] = key, true end
					least = true
					continue
				end
			end
			if part.summed then
				local value = whole and supply.value(key, whole) or nil
				if value ~= nil and whole and is_least and is_least(key, whole) then least = true end
				-- What contains others says nothing of them by itself.
				if value == nil and not (whole and supply.is_folder(key)) then value = supply.value(key, part.id) end
				if type(value) == "number" then sum, known = sum + value, known + 1 else least = least or whole ~= nil end
				continue
			end
			local by = supply.sorts(key, part.id)
			if by == nil then continue end
			known = known + 1
			if type(by) == "number" and (type(low) ~= "number" or by < low) or type(by) == "string" and (type(low) ~= "string" or by < low) then first, low = key, by end
			if type(by) == "number" and (type(high) ~= "number" or by > high) or type(by) == "string" and (type(high) ~= "string" or by > high) then last, high = key, by end
		end
		if known == 0 then continue end
		if part.summed then
			local text = said(part, sum, written)
			lines[#lines + 1] = { label = part.label, text = least and "at least " .. text or text }
		elseif first and last then
			local from, to = M.text(part, supply, first, written, nil), M.text(part, supply, last, written, nil)
			if low == high or from == to then lines[#lines + 1] = { label = part.label, text = from }
			elseif type(low) == "number" then lines[#lines + 1] = { label = part.label, text = from .. " – " .. to } end
		end
	end
	return { kinds = table.concat(counted, ", "), lines = lines, unread = unread }
end
--: is_function(M.summed, { Kind, Supply, List(String), Optional(Written) }, { Summed })

local DAY = 86400
function M.conditions(kind, filter, clock, pieces)
	--: is(kind, Kind); is(filter, Map(String, String)); is(clock, Clock); is(pieces, Optional(Function({ String }, { List(TypedPiece) })))
	local out = {} --: is(out, List(property.Condition))
	if pieces then
		for _, piece in ipairs(pieces(filter.text or "")) do
			local own = piece.conditions
			if own then for _, one in ipairs(own) do out[#out + 1] = one end else out[#out + 1] = { is = "text has", name = kind.words_in, text = piece.word } end
		end
	else for word in (filter.text or ""):gmatch("%S+") do out[#out + 1] = { is = "text has", name = kind.words_in, text = word } end end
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
			elseif one.has == false then
				local any = {} --: is(any, List(property.Condition))
				for word in (group.of or ""):gmatch("%S+") do any[#any + 1] = { is = "text is", name = "kind", text = word } end
				if #any > 0 then out[#out + 1] = { is = "any of", conditions = any } end
				out[#out + 1] = { is = "not", condition = { is = "has", name = group.name } }
			else out[#out + 1] = { is = "number from to", name = group.name, from = one.from, to = one.to } end
		end
	end
	return property.folded_conditions(out)
end
--: is_function(M.conditions, { Kind, Map(String, String), Clock, Optional(Function({ String }, { List(TypedPiece) })) }, { List(property.Condition) })

-- Whether a condition compares the property of this name.
local function is_about(condition, name)
	--: is(condition, property.Condition); is(name, String)
	if condition.is == "not" then return is_about(condition.condition, name) end
	if condition.is == "any of" then
		for _, one in ipairs(condition.conditions) do if is_about(one, name) then return true end end
		return false
	end
	return condition.name == name
end
--: is_function(is_about, { property.Condition, String }, { Boolean })

function M.filing(kind, supply, sort, filter, clock)
	--: is(kind, Kind); is(supply, Function({}, { Supply })); is(sort, Map(String, String)); is(filter, Map(String, String)); is(clock, Clock)
	local by, is_plain, is_first = sort.by or kind.sort.by or "name", sort.names == "plain", kind.has_folders and sort.folders == "first"
	local is_part = false
	for _, part in ipairs(kind.parts) do is_part = is_part or part.id == by end
	local conditions, typed_by = M.conditions(kind, filter, clock, nil), nil --: is(typed_by, Optional(Function({ String }, { List(TypedPiece) })))
	-- The parts that people set which the list is sorted by, and which the filter compares: they're read of each thing that is asked about.
	local set_by, set_in = nil, {} --: is(set_by, Optional(String)); is(set_in, List(String))
	for _, part in ipairs(kind.parts) do if part.set and part.id == by then set_by = part.id end end
	-- What the supply makes of the filter's words is known once it's there, and is another with another supply.
	local function conditions_of(now)
		--: is(now, Supply)
		local typed = now.pieces
		if typed == typed_by then return conditions end
		typed_by, conditions, set_in = typed, M.conditions(kind, filter, clock, typed), {}
		for _, part in ipairs(kind.parts) do
			if not part.set then continue end
			for _, one in ipairs(conditions) do
				if is_about(one, part.name) then
					set_in[#set_in + 1] = part.id
					break
				end
			end
		end
		return conditions
	end
	--: is_function(conditions_of, { Supply }, { List(property.Condition) })
	-- The kinds of files whose insides the filter is about: one that wasn't read yet doesn't fit, whatever is chosen.
	local read_kinds = M.read_kinds(kind, { by = "name" }, filter)
	local function is_known(now, key)
		--: is(now, Supply); is(key, String)
		local is_read = now.is_read
		return read_kinds == "" or not is_read or not is_of(now.said(key, "kind") or "", now.name(key), read_kinds) or is_read(key)
	end
	--: is_function(is_known, { Supply, String }, { Boolean })
	local own = { is_down = sort.direction == "descending", filed_of = function(key)
		local now = supply()
		local name = by_name(now.name(key), is_plain)
		local is_folder = is_first and now.is_folder(key)
		-- The name is the value where it's sorted by, so that it goes the other way round too.
		if not is_part then return is_folder, name, "" end
		local want = now.want
		if want and set_by then want(key, set_by) end
		return is_folder, now.sorts(key, by), name
	end, fits = function(key)
		local now = supply()
		local all, want = conditions_of(now), now.want
		if want then for _, id in ipairs(set_in) do want(key, id) end end
		return #all == 0 or is_known(now, key) and property.fits_folded(property.folded(now.properties(key)), all) == true
	end } --: is(own, arranged.Filing)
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
