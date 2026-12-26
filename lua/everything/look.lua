-- How everything looks, as the person has it: what ships (shipped.look), and over it their file, which is read again whenever it changes. What is changed here holds at once, and is written after a pause (SAVE_MS), or once
-- the window with the settings is closed, or saves. It's an edit of the text of the file, so that what it doesn't mean stays.
--
--   look.new({ first, ids, read, write, problem, told, now_ms, wake }) -> Looks. first: a Layers that says everything. ids: those of the Ways. read() -> the bytes of the file, or nil. write(bytes) -> whether, and why not.
--     problem() -> why it can't be written, or nil. told(why): the file can't be read, and what held before still does, or there is something in it that doesn't count, while all the rest does
--     A Step was done already: back() and forth() take it back and do it again. kept(text): what says it, and that text with it; again_from(kept): that Step in a later run of the program; nil: it was none
--     Looks: seen(type, key) -> everything.seen's Seen of a thing of that type at that place, or with nil of what belongs to no thing; whoever asks while drawing is told when it's another one
--       again(): the file has perhaps changed. blurs(whether), by_desktop(is_dark): what the desktop does and has. redress(): something else that looks depend on has changed, such as the person's `still`
--       is_dark() -> whether the colors are the dark ones; by(which): "dark", "light", or nil: as the desktop; said(): which of them that is
--       change(key, f) -> a Step, or nil and why: f changes the Partial of that thing. clearer(type, key, by): how much of what is behind is seen through what a thing of that type shows, for
--       everything that has no opacity of its own. for_type(type, key), for_all(key): what was changed for that thing holds for its type, or for
--       everything; usual(key): it's as others are; has_own(key). moved(f): f(place) -> where that is now, or nil
--       view(format): how the person wants files of that format (data.languages) to open: "tree", "text", or nil: they didn't say
--       applied: for the window that shows the file (everything.way). flush(): writes what isn't written yet; whether nothing is left. out(), restore(kept), changed(f): what isn't written is kept with the program's state;
--       f() is called when it's another
--   In the file (JSON): { "views": { "json": "tree" or "text", "csv": "table" or "text", … }, "as": "dark" or "light", "all": Partial, "light": Partial, "dark": Partial, "types": { "picture": Partial, … }, "things": { a path: Partial } }, all of it optional. What comes
--     later here holds over what comes before. Partial: "colors": { "paper": "#ffffff", "ink", "pale", "line", "accent" }; "opacity": a number from 0 to 1 for all of them, or { "window", "finder", "menu", "small", "line" }: small: what lies on a sheet in a
--     folder; as the window, if it isn't said later than that. line: edges; "blur": whether what is behind is blurred where the desktop can: without a word, unless nothing is behind the letters; "contrast": { "plain", "blurred" }: below which an edge is around letters by itself;
--     "letters", "round", "space": how many times as large; "outline": that of the edge around letters, 0: none; "behind": "nothing", "color" or "checkerboard"
local changes = require("things.changes")
local descriptions = require("data.description")
local languages = require("data.languages")
local look_described = require("everything.look_described")
local parts = require("data.parts")
local settings = require("data.setting")
local json = require("web.json")
local seens = require("everything.seen")
local values = require("web.values")
local way = require("everything.way")

local M = {}

--: local Json = json.Json
--: Partial = { colors = Map(String, Number), opacity = Map(String, Number), contrast = Map(String, Number), sizes = Map(String, Number), behind = Optional(String), blur = Optional(Boolean) }
--: Layers = { views = Map(String, String), as = Optional(String), all = Partial, light = Partial, dark = Partial, types = Map(String, Partial), things = Map(String, Partial) }
--: Options = { first = Layers, ids = List(String), read = Function({}, { Optional(String) }), write = Function({ String }, { Boolean, String }), problem = Function({}, { Optional(String) }), told = Function({ String }, {}), now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}) }
-- back, forth: why it couldn't be written, or nil.
--: Step = { back = Function({}, { Optional(String) }), forth = Function({}, { Optional(String) }), kept = Function({ String }, { Json }) }

-- So long after the last change (ms), since one is seldom the last.
local SAVE_MS = 3000
local COLORS = { paper = true, ink = true, pale = true, line = true, accent = true } --: is(COLORS, Set(String))
local PLACES = { window = true, finder = true, menu = true, small = true, line = true } --: is(PLACES, Set(String))
-- Those that one number says.
local ALL = { "window", "finder", "menu" } --: is(ALL, List(String))
local SURE = { plain = true, blurred = true } --: is(SURE, Set(String))
-- How small and how large each can be.
local SIZES = { letters = { 0.5, 4 }, round = { 0, 4 }, space = { 0, 4 }, outline = { 0, 4 } } --: is(SIZES, Map(String, List(Number)))
local BEHIND = { nothing = true, color = true, checkerboard = true } --: is(BEHIND, Set(String))

local function none() return { colors = {}, opacity = {}, contrast = {}, sizes = {}, behind = nil, blur = nil } end
--: is_function(none, {}, { Partial })
M.none = none

local function object(fields)
	--: is(fields, Map(String, Json))
	return { is = "object", fields = fields }
end
--: is_function(object, { Map(String, Json) }, { Json })

-- Reading and writing -------------------------------------------------------------------------------------

local function fields_of(value, where, faults)
	--: is(value, Json); is(where, String); is(faults, List(String))
	if type(value) == "table" and value.is == "object" then return value.fields end
	faults[#faults + 1] = where .. " must be an object in braces"
	return {}
end
--: is_function(fields_of, { Json, String, List(String) }, { Map(String, Json) })

-- What can't be used is said in faults, and the rest counts.
local function read_partial(value, where, faults)
	--: is(value, Optional(Json)); is(where, String); is(faults, List(String))
	local out = none()
	if value == nil then return out end
	local fields = fields_of(value, where, faults)
	local function wrong(what)
		--: is(what, String)
		faults[#faults + 1] = what
	end
	local function number(one, name, least, most)
		--: is(one, Optional(Json)); is(name, String); is(least, Number); is(most, Number)
		if type(one) == "number" and one >= least and one <= most then return one end
		wrong(("%s: %s must be a number from %g to %g"):format(where, name, least, most))
		return nil
	end
	--: is_function(number, { Optional(Json), String, Number, Number }, { Optional(Number) })
	local function each(name, known, into, least, most)
		--: is(name, String); is(known, Set(String)); is(into, Map(String, Number)); is(least, Number); is(most, Number)
		local given = fields[name]
		if given == nil then return end
		for key, one in pairs(fields_of(given, where .. ": " .. name, faults)) do
			if known[key] then into[key] = number(one, name .. " of " .. key, least, most) else wrong(("%s: unknown name in %s: “%s”"):format(where, name, key)) end
		end
	end
	local colors = fields.colors
	if colors ~= nil then
		for key, one in pairs(fields_of(colors, where .. ": colors", faults)) do
			local digits = type(one) == "string" and one:match("^#(%x%x%x%x%x%x)$")
			if not COLORS[key] then wrong(("%s: unknown color “%s”"):format(where, key))
			elseif digits then out.colors[key] = 0xff000000 + (tonumber(digits, 16) or 0)
			else wrong(("%s: the color %s must be written like #1d2127"):format(where, key)) end
		end
	end
	local clear = fields.opacity
	if type(clear) == "number" then
		local one = number(clear, "opacity", 0, 1)
		for _, name in ipairs(ALL) do out.opacity[name] = one end
	else each("opacity", PLACES, out.opacity, 0, 1) end
	each("contrast", SURE, out.contrast, 1, 21)
	local blur = fields.blur
	if blur ~= nil then
		if type(blur) == "boolean" then out.blur = blur else wrong(where .. ": blur must be true or false") end
	end
	local behind = fields.behind
	if type(behind) == "string" and BEHIND[behind] then out.behind = behind elseif behind ~= nil then wrong(where .. ": behind must be \"nothing\", \"color\" or \"checkerboard\"") end
	for name, one in pairs(fields) do
		local size = SIZES[name]
		if size then out.sizes[name] = number(one, name, size[1] or 0, size[2] or 0)
		elseif name ~= "colors" and name ~= "opacity" and name ~= "contrast" and name ~= "behind" and name ~= "blur" then wrong(("%s: unknown setting “%s”"):format(where, name)) end
	end
	return out
end
--: is_function(read_partial, { Optional(Json), String, List(String) }, { Partial })

-- An error, if it can't be read at all.
local function read_layers(text, faults)
	--: is(text, String); is(faults, List(String))
	if not json.is_utf8(text) then error("it isn't valid UTF-8", 0) end
	local value, why = json.read(text)
	if value == nil then error(why or "it isn't valid JSON", 0) end
	local fields = fields_of(value, "look.json", faults)
	local out = { views = {}, as = nil, all = read_partial(fields.all, "all", faults), light = read_partial(fields.light, "light", faults), dark = read_partial(fields.dark, "dark", faults), types = {}, things = {} } --: is(out, Layers)
	local as, types, things, views = fields.as, fields.types, fields.things, fields.views
	if views ~= nil then for name, one in pairs(fields_of(views, "views", faults)) do
		local usual = (name == "csv" or name == "tsv") and "table" or "tree"
		if type(one) == "string" and (one == usual or one == "text") then out.views[name] = one else faults[#faults + 1] = ("views: %s must be \"%s\" or \"text\""):format(name, usual) end
	end end
	if type(as) == "string" and (as == "dark" or as == "light") then out.as = as elseif as ~= nil then faults[#faults + 1] = "as must be \"dark\" or \"light\"" end
	if types ~= nil then for name, one in pairs(fields_of(types, "types", faults)) do out.types[name] = read_partial(one, name, faults) end end
	if things ~= nil then for name, one in pairs(fields_of(things, "things", faults)) do out.things[name] = read_partial(one, name, faults) end end
	for name in pairs(fields) do
		if name ~= "views" and name ~= "as" and name ~= "all" and name ~= "light" and name ~= "dark" and name ~= "types" and name ~= "things" then faults[#faults + 1] = ("unknown setting “%s”"):format(name) end
	end
	table.sort(faults)
	return out
end
--: is_function(read_layers, { String, List(String) }, { Layers })

local function partial_json(one)
	--: is(one, Partial)
	local fields, colors = {}, {} --: is(fields, Map(String, Json)); is(colors, Map(String, Json))
	for name, color in pairs(one.colors) do colors[name] = ("#%06x"):format(color % 2 ^ 24) end
	if next(colors) then fields.colors = object(colors) end
	local function put(name, all)
		--: is(name, String); is(all, Map(String, Number))
		local out = {} --: is(out, Map(String, Json))
		for key, number in pairs(all) do out[key] = number end
		if next(out) then fields[name] = object(out) end
	end
	local clear = one.opacity
	if clear.window and clear.window == clear.finder and clear.window == clear.menu and not clear.small and not clear.line then fields.opacity = clear.window else put("opacity", clear) end
	put("contrast", one.contrast)
	for name, number in pairs(one.sizes) do fields[name] = number end
	fields.behind, fields.blur = one.behind, one.blur
	return fields
end
--: is_function(partial_json, { Partial }, { Map(String, Json) })

local function layers_json(layers)
	--: is(layers, Layers)
	local fields, views = { as = layers.as }, {} --: is(fields, Map(String, Json)); is(views, Map(String, Json))
	for name, one in pairs(layers.views) do views[name] = one end
	if next(views) then fields.views = object(views) end
	local function put(name, one)
		--: is(name, String); is(one, Partial)
		local own = partial_json(one)
		if next(own) then fields[name] = object(own) end
	end
	put("all", layers.all)
	put("light", layers.light)
	put("dark", layers.dark)
	local function put_all(name, all)
		--: is(name, String); is(all, Map(String, Partial))
		local out = {} --: is(out, Map(String, Json))
		for key, one in pairs(all) do
			local own = partial_json(one)
			if next(own) then out[key] = object(own) end
		end
		if next(out) then fields[name] = object(out) end
	end
	put_all("types", layers.types)
	put_all("things", layers.things)
	return fields
end
--: is_function(layers_json, { Layers }, { Map(String, Json) })

-- For people to read and change: a line for each field, but what has only numbers and words in it is one line.
local function lines(value, indent)
	--: is(value, Json); is(indent, String)
	if type(value) ~= "table" or value.is ~= "object" then return json.write(value) end
	local names, out, is_flat = {}, {}, true --: is(names, List(String)); is(out, List(String))
	for name, one in pairs(value.fields) do
		names[#names + 1] = name
		is_flat = is_flat and type(one) ~= "table"
	end
	table.sort(names)
	if #names == 0 then return "{}" end
	for i, name in ipairs(names) do
		local one = value.fields[name]
		if one ~= nil then out[i] = json.text(name) .. ": " .. lines(one, indent .. "  ") end
	end
	if is_flat then return "{ " .. table.concat(out, ", ") .. " }" end
	return "{\n" .. indent .. "  " .. table.concat(out, ",\n" .. indent .. "  ") .. "\n" .. indent .. "}"
end
--: is_function(lines, { Json, String }, { String })

local function in_a_line(value)
	--: is(value, Json)
	if type(value) ~= "table" or value.is ~= "object" then return json.write(value) end
	local out = {} --: is(out, List(String))
	for name, one in pairs(value.fields) do out[#out + 1] = json.text(name) .. ": " .. in_a_line(one) end
	table.sort(out)
	return #out == 0 and "{}" or "{ " .. table.concat(out, ", ") .. " }"
end
--: is_function(in_a_line, { Json }, { String })

-- What to do so that one says what the other does. A record that isn't there any more is emptied, so that what isn't known in it stays.
--: Change = { names = List(String), value = Optional(Json) }
local function changes_between(before, after, names, out)
	--: is(before, Map(String, Json)); is(after, Map(String, Json)); is(names, List(String)); is(out, List(Change))
	local all = {} --: is(all, List(String))
	for name in pairs(before) do all[#all + 1] = name end
	for name in pairs(after) do if before[name] == nil then all[#all + 1] = name end end
	table.sort(all)
	for _, name in ipairs(all) do
		local own, one, other = { unpack(names) }, before[name], after[name] --: is(own, List(String))
		own[#own + 1] = name
		local from = type(one) == "table" and one.is == "object" and one.fields or nil
		local to = type(other) == "table" and other.is == "object" and other.fields or nil
		if from and (to or other == nil) then changes_between(from, to or {}, own, out)
		elseif one ~= other then out[#out + 1] = { names = own, value = other } end
	end
end
--: is_function(changes_between, { Map(String, Json), Map(String, Json), List(String), List(Change) }, {})

local function lay(under, over)
	--: is(under, Partial); is(over, Optional(Partial))
	if not over then return end
	for name, one in pairs(over.colors) do under.colors[name] = one end
	if over.opacity.window then under.opacity.small = nil end
	for name, one in pairs(over.opacity) do under.opacity[name] = one end
	for name, one in pairs(over.contrast) do under.contrast[name] = one end
	for name, one in pairs(over.sizes) do under.sizes[name] = one end
	under.behind = over.behind or under.behind
	if over.blur ~= nil then under.blur = over.blur end
end
--: is_function(lay, { Partial, Optional(Partial) }, {})

local function copy_of(one)
	--: is(one, Optional(Partial))
	local out = none()
	lay(out, one)
	return out
end
--: is_function(copy_of, { Optional(Partial) }, { Partial })

-- All of it --------------------------------------------------------------------------------------------------

local function empty() return { views = {}, as = nil, all = none(), light = none(), dark = none(), types = {}, things = {} } end
--: is_function(empty, {}, { Layers })

--: Looks = { view = Function({ String }, { Optional(String) }), seen = Function({ Optional(String), Optional(String) }, { seens.Seen }), again = Function({}, {}), is_dark = Function({}, { Boolean }), blurs = Function({ Boolean }, {}), by_desktop = Function({ Boolean }, {}), redress = Function({}, {}), by = Function({ Optional(String) }, { Optional(Step), String }), again_from = Function({ Json }, { Optional(Step) }), clearer = Function({ String, String, Number }, { Optional(Step), String }), has_own = Function({ String }, { Boolean }), said = Function({}, { Optional(String) }), change = Function({ String, Function({ Partial }, {}) }, { Optional(Step), String }), for_type = Function({ String, String }, { Optional(Step), String }), for_all = Function({ String }, { Optional(Step), String }), usual = Function({ String }, { Optional(Step), String }), moved = Function({ Function({ String }, { Optional(String) }) }, {}), applied = way.Applied, flush = Function({}, { Boolean }), out = Function({}, { Optional(Json) }), restore = Function({ Json }, {}), changed = Function({ Function({}, {}) }, {}) }
-- which: "things", "types" or "all"; name: which of them.
--: Place = { which = String, name = String }

function M.new(o)
	--: is(o, Options)
	local noted, own, known, is_blurred, wants_dark = changes.new(), empty(), {}, false, false
	--: is(own, Layers); is(known, Map(String, seens.Seen))
	-- given: what is in the file, "" if there is none. held: what holds instead and isn't in it yet. shown: the window that shows the file, whose text holds as long as it's there.
	local given, held, shown, changed = nil, nil, nil, nil
	--: is(given, Optional(String)); is(held, Optional(String)); is(shown, Optional(way.Shown)); is(changed, Optional(Function({}, {})))
	local spoken = assert(languages.of("look.json")).language
	local function is_dark()
		noted:read("")
		local as = own.as or o.first.as
		if as then return as == "dark" end
		return wants_dark
	end
	--: is_function(is_dark, {}, { Boolean })
	local function other()
		known = {}
		noted:wrote("")
	end
	local function text_now() return shown and shown.text() or held or given or "" end
	--: is_function(text_now, {}, { String })
	-- is_told: that something is wrong with it is news to the person.
	local function apply(is_told)
		--: is(is_told, Boolean)
		local text, new, faults = text_now(), empty(), {} --: is(new, Layers); is(faults, List(String))
		local ok, why = attempt(function()
			if text:find("%S") then new = read_layers(text, faults) end
			return true
		end)
		if ok then
			own = new
			other()
			if is_told and #faults > 0 then o.told("Ignored in look.json: " .. table.concat(faults, "; ")) end
		elseif is_told then o.told("Can't read look.json, so the appearance is unchanged: " .. tostring(why)) end
	end
	--: is_function(apply, { Boolean }, {})
	local function is_readable(text)
		--: is(text, String)
		return not text:find("%S") or settings.differences(spoken, text, text) ~= nil
	end
	local function tell() if changed then changed() end end
	-- base: the last that could be read of what was in the file, so that a mistake there doesn't end what is held.
	local base, is_said = "", false
	local function again()
		local text = o.read() or ""
		if text == given then return end
		given = text
		-- A window that shows it says so there.
		if not is_readable(text) then return apply(not shown) end
		local before, mine = base, held
		base = text
		if mine and not shown then
			local joined, both = settings.join(spoken, before, mine, text)
			if joined then held = joined ~= text and joined or nil end
			local first = both[1]
			if first then o.told("look.json was also changed by another program. Your change to “" .. table.concat(first.names, ".") .. "” is kept.") end
			tell()
		end
		apply(not shown)
	end
	-- Whether nothing is left to be written.
	local function flush()
		if not held or shown then return true end
		again()
		local text = held
		if not text then return true end
		local ok, why = false, "Can't read look.json, so your changes aren't saved."
		if is_readable(given or "") then ok, why = o.write(text) end
		if ok then given, base, held, is_said = text, text, nil, false
		elseif not is_said then
			is_said = true
			o.told(why)
		end
		tell()
		return ok
	end
	--: is_function(flush, {}, { Boolean })
	local function flush_later() flush() end
	local function hold(text)
		--: is(text, String)
		local window = shown
		if window then return window.set(text) end
		held = text ~= given and text or nil
		apply(false)
		tell()
		o.wake(flush_later, o.now_ms() + SAVE_MS)
	end
	--: is_function(hold, { String }, {})
	-- Only the places that say something of their own have a look of their own.
	local function seen(type_name, key)
		--: is(type_name, Optional(String)); is(key, Optional(String))
		noted:read("")
		local at = (type_name or "") .. "\0" .. (key and own.things[key] and key or "")
		local before = known[at]
		if before then return before end
		local all, shade = none(), is_dark()
		for _, layers in ipairs({ o.first, own }) do
			lay(all, layers.all)
			lay(all, shade and layers.dark or layers.light)
			lay(all, layers.types[type_name or ""])
			lay(all, layers.things[key or ""])
		end
		local new = seens.new({ colors = all.colors, opacity = all.opacity, contrast = all.contrast, sizes = all.sizes, behind = all.behind or "color", blur = all.blur }, is_blurred)
		known[at] = new
		return new
	end
	--: is_function(seen, { Optional(String), Optional(String) }, { seens.Seen })

	-- Changes what holds. Returns why it couldn't, or nil.
	local function write(f)
		--: is(f, Function({ Layers }, {}))
		local text, new = text_now(), empty() --: is(new, Layers)
		local ok, why = attempt(function()
			if text:find("%S") then new = read_layers(text, {}) end
			return true
		end)
		if not ok then return "Can't read look.json: " .. tostring(why) end
		local before, all = layers_json(new), {} --: is(all, List(Change))
		f(new)
		changes_between(before, layers_json(new), {}, all)
		for _, one in ipairs(all) do
			local value = one.value
			local now, no
			if value ~= nil then now, no = settings.put(spoken, text, one.names, "{ \"value\": " .. in_a_line(value) .. " }") else now, no = settings.drop(spoken, text, one.names) end
			if not now then return no or parts.FAILED end
			text = now
		end
		hold(text)
		return nil
	end
	--: is_function(write, { Function({ Layers }, {}) }, { Optional(String) })
	local function at(place)
		--: is(place, Place)
		if place.which == "all" then return own.all end
		if place.which == "types" then return own.types[place.name] end
		return own.things[place.name]
	end
	--: is_function(at, { Place }, { Optional(Partial) })
	local function put(layers, place, one)
		--: is(layers, Layers); is(place, Place); is(one, Partial)
		if place.which == "all" then layers.all = one elseif place.which == "types" then layers.types[place.name] = one else layers.things[place.name] = next(partial_json(one)) and one or nil end
	end
	--: is_function(put, { Layers, Place, Partial }, {})
	local function stepped(places, before, after)
		--: is(places, List(Place)); is(before, List(Partial)); is(after, List(Partial))
		local function set(all)
			--: is(all, List(Partial))
			return write(function(layers) for i, place in ipairs(places) do put(layers, place, copy_of(all[i])) end end)
		end
		--: is_function(set, { List(Partial) }, { Optional(String) })
		return { back = function() return set(before) end, forth = function() return set(after) end, kept = function(text)
			--: is(text, String)
			local items = {} --: is(items, List(Json))
			for i, place in ipairs(places) do
				items[i] = object({ which = place.which, name = place.name, before = object(partial_json(copy_of(before[i]))), after = object(partial_json(copy_of(after[i]))) })
			end
			return object({ is = "look", text = text, places = { is = "list", items = items } })
		end }
	end
	--: is_function(stepped, { List(Place), List(Partial), List(Partial) }, { Step })
	local function step(places, f)
		--: is(places, List(Place)); is(f, Function({ List(Partial) }, {}))
		again()
		local before, after = {}, {} --: is(before, List(Partial)); is(after, List(Partial))
		for i, place in ipairs(places) do before[i], after[i] = copy_of(at(place)), copy_of(at(place)) end
		f(after)
		local new = stepped(places, before, after)
		local why = new.forth()
		if why then return nil, why end
		return new, ""
	end
	--: is_function(step, { List(Place), Function({ List(Partial) }, {}) }, { Optional(Step), String })
	local function given_on(key, to)
		--: is(key, String); is(to, Place)
		return step({ { which = "things", name = key }, to }, function(all)
			local theirs = all[2]
			if theirs then lay(theirs, all[1]) end
			all[1] = none()
		end)
	end
	--: is_function(given_on, { String, Place }, { Optional(Step), String })
	local function shaded(before, after)
		--: is(before, Optional(String)); is(after, Optional(String))
		local function set(as)
			--: is(as, Optional(String))
			return write(function(layers) layers.as = as end)
		end
		--: is_function(set, { Optional(String) }, { Optional(String) })
		return { back = function() return set(before) end, forth = function() return set(after) end, kept = function(text) return object({ is = "shade", text = text, before = before, after = after }) end }
	end
	--: is_function(shaded, { Optional(String), Optional(String) }, { Step })
	local function clearer(type_name, key, by)
		--: is(type_name, String); is(key, String); is(by, Number)
		again()
		local places = { { which = "things", name = key }, { which = "types", name = type_name }, { which = "all", name = "" } } --: is(places, List(Place))
		local place = places[3] --: is(place, Optional(Place))
		for i = 2, 1, -1 do
			local one = places[i]
			local there = one and at(one)
			if there and there.opacity.window then place = one end
		end
		local now = seen(type_name, key)
		local before = now.window
		local next_ = math.floor(math.max(0, math.min(1, before - by)) * 100 + 0.5) / 100
		if not place or math.abs(next_ - before) < 0.005 then return nil, by > 0 and "The window is already fully transparent." or "The window is already opaque." end
		return step({ place }, function(all) for _, one in ipairs(all) do for _, name in ipairs(ALL) do one.opacity[name] = next_ end end end)
	end
	--: is_function(clearer, { String, String, Number }, { Optional(Step), String })
	-- What holds at a place where nothing is said.
	local function holds(names)
		--: is(names, List(String))
		local first, name = names[1] or "", names[2] or ""
		if first == "as" then return "system" elseif first == "views" then return (name == "csv" or name == "tsv") and "table" or "by size" end
		local all, at_ = none(), (first == "all" or first == "light" or first == "dark") and 2 or 3
		for _, layers in ipairs({ o.first, own }) do
			lay(all, layers.all)
			if first == "light" or first == "dark" then
				lay(all, first == "dark" and layers.dark or layers.light)
				continue
			end
			lay(all, is_dark() and layers.dark or layers.light)
			if first == "types" then lay(all, layers.types[name]) end
		end
		local key, part = names[at_] or "", names[at_ + 1]
		if key == "opacity" and not part then
			local one = all.opacity.window
			return one and one == all.opacity.finder and one == all.opacity.menu and ("%g"):format(one) or nil
		elseif key == "colors" and part then
			local color = all.colors[part]
			return color and ("#%06x"):format(color % 2 ^ 24)
		elseif key == "behind" then return all.behind or "color"
		elseif key == "blur" then return all.blur ~= nil and tostring(all.blur) or nil end
		local number = nil --: is(number, Optional(Number))
		if key == "opacity" then number = all.opacity[part or ""] elseif key == "contrast" then number = all.contrast[part or ""] elseif SIZES[key] then number = all.sizes[key] or 1 end
		return number and ("%g"):format(number)
	end
	--: is_function(holds, { List(String) }, { Optional(String) })
	local applied = { description = { type = look_described(o.ids), holds = holds, opens = { "all" } }, problem = o.problem, open = function(window)
		--: is(window, way.Shown)
		local before = held
		shown, held = window, nil
		tell()
		return { held = before, changed = function() if shown == window then apply(false) end end, save = function(text)
			--: is(text, String)
			local ok, why = o.write(text)
			if ok then
				given = text
				if is_readable(text) then base = text end
			end
			return ok, why
		end, close = function(is_handed)
			--: is(is_handed, Boolean)
			if shown ~= window then return false end
			local text = window.text()
			shown = nil
			is_handed = is_handed and is_readable(text)
			if is_handed and text ~= given then
				held = text
				flush()
			end
			apply(false)
			return is_handed
		end }
	end, copied = function(from, to)
		--: is(from, String); is(to, String)
		local a, b = json.read(from:find("%S") and from or "{}"), json.read(to:find("%S") and to or "{}")
		if type(a) ~= "table" or a.is ~= "object" or type(b) ~= "table" or b.is ~= "object" then return nil, {} end
		local all, top, gone = {}, {}, {} --: is(all, List(Change)); is(top, Map(String, Json)); is(gone, List(String))
		changes_between(a.fields, b.fields, {}, all)
		for _, one in ipairs(all) do
			local value, fields = one.value, top
			if value == nil then
				gone[#gone + 1] = table.concat(one.names, ".")
				continue
			end
			for i, name in ipairs(one.names) do
				if i == #one.names then
					fields[name] = value
					break
				end
				local there = fields[name]
				local inner = type(there) == "table" and there.is == "object" and there.fields or {} --: is(inner, Map(String, Json))
				fields[name] = object(inner)
				fields = inner
			end
		end
		return lines(object(top), "") .. "\n", gone
	end } --: is(applied, way.Applied)
	again()
	return { view = function(format) return own.views[format] end, applied = applied, flush = flush, changed = function(f) changed = f end, out = function()
		return held and object({ held = held, base = base }) or nil
	end, restore = function(kept)
		attempt(function()
			local f = values.fields(kept)
			held, base, given = values.text(f.held), values.text(f.base), nil
			return true
		end)
		again()
		if held then o.wake(flush_later, o.now_ms() + SAVE_MS) end
	end, clearer = clearer, again_from = function(kept)
		return (attempt(function()
			local f = values.fields(kept)
			local kind = values.text(f.is)
			local function shade(value)
				--: is(value, Optional(Json))
				if value == nil then return nil end
				return values.text(value)
			end
			--: is_function(shade, { Optional(Json) }, { Optional(String) })
			if kind == "shade" then return shaded(shade(f.before), shade(f.after)) end
			if kind ~= "look" then return nil end
			local places, before, after = {}, {}, {} --: is(places, List(Place)); is(before, List(Partial)); is(after, List(Partial))
			for i, one in ipairs(values.items(f.places)) do
				local p = values.fields(one)
				places[i], before[i], after[i] = { which = values.text(p.which), name = values.text(p.name) }, read_partial(p.before, "before", {}), read_partial(p.after, "after", {})
			end
			return stepped(places, before, after)
		end))
	end, seen = seen, again = again, is_dark = is_dark, blurs = function(whether)
		if whether == is_blurred then return end
		is_blurred = whether
		other()
	end, redress = other, by_desktop = function(whether)
		if whether == wants_dark then return end
		wants_dark = whether
		other()
	end, by = function(which)
		again()
		local new = shaded(own.as, which)
		local why = new.forth()
		if why then return nil, why end
		return new, ""
	end, said = function()
		noted:read("")
		return own.as
	end, has_own = function(key)
		noted:read("")
		return own.things[key] ~= nil
	end, change = function(key, f) return step({ { which = "things", name = key } }, function(all) if all[1] then f(all[1]) end end) end,
		for_type = function(type_name, key) return given_on(key, { which = "types", name = type_name }) end,
		for_all = function(key) return given_on(key, { which = "all", name = "" }) end,
		usual = function(key) return step({ { which = "things", name = key } }, function(all) all[1] = none() end) end,
		moved = function(after)
			local new = {} --: is(new, Map(String, String))
			for path in pairs(own.things) do
				local now = after(path)
				if now and now ~= path then new[path] = now end
			end
			if next(new) == nil then return end
			local why = write(function(layers) for from, to in pairs(new) do
				local one = layers.things[from]
				if one then layers.things[from], layers.things[to] = nil, one end
			end end)
			if why then o.told(why) end
		end }
end
--: is_function(M.new, { Options }, { Looks })

return M
