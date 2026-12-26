-- How everything looks, as the person has it: what ships (shipped.look), and over it their file, which is read again whenever it changes.
--
--   look.new({ first, read, write, told }) -> Looks. first: a Layers that says everything. read() -> the bytes of the file, or nil. write(bytes) -> whether, and why not. told(why): the file can't
--     be read, and what held before still does, or there is something in it that doesn't count, while all the rest does. As long as that is so, the file isn't written, since that would drop it
--     A Step was done already: back() and forth() take it back and do it again. kept(text): what says it, and that text with it; again_from(kept): that Step in a later run of the program; nil: it was none
--     Looks: seen(type, key) -> everything.seen's Seen of a thing of that type at that place, or with nil of what belongs to no thing; whoever asks while drawing is told when it's another one
--       again(): the file has perhaps changed. blurs(whether), by_desktop(is_dark): what the desktop does and has
--       is_dark() -> whether the colors are the dark ones; by(which): "dark", "light", or nil: as the desktop; said(): which of them that is
--       change(key, f) -> a Step, or nil and why: f changes the Partial of that thing. clearer(type, key, by): how much of what is behind is seen through what a thing of that type shows, for
--       everything that has no opacity of its own. for_type(type, key), for_all(key): what was changed for that thing holds for its type, or for
--       everything; usual(key): it's as others are; has_own(key). moved(f): f(place) -> where that is now, or nil. text() -> the file, or what it could say
--   In the file (JSON): { "as": "dark" or "light", "all": Partial, "light": Partial, "dark": Partial, "types": { "picture": Partial, … }, "things": { a path: Partial } }, all of it optional. What comes
--     later here holds over what comes before. Partial: "colors": { "paper": "#ffffff", "ink", "pale", "line", "accent" }; "opacity": a number from 0 to 1 for all of them, or { "window", "finder", "menu", "small", "line" }: small: what lies on a sheet in a
--     folder; as the window, if it isn't said later than that. line: edges; "blur": whether what is behind is blurred where the desktop can: without a word, unless nothing is behind the letters; "contrast": { "plain", "blurred" }: below which an edge is around letters by itself;
--     "letters", "round", "space": how many times as large; "outline": that of the edge around letters, 0: none; "behind": "nothing", "color" or "checkerboard"
local changes = require("things.changes")
local json = require("web.json")
local looks = require("ui.looks")
local seens = require("everything.seen")
local values = require("web.values")

local M = {}

--: local Json = json.Json
--: Partial = { colors = Map(String, Number), opacity = Map(String, Number), contrast = Map(String, Number), sizes = Map(String, Number), behind = Optional(String), blur = Optional(Boolean) }
--: Layers = { as = Optional(String), all = Partial, light = Partial, dark = Partial, types = Map(String, Partial), things = Map(String, Partial) }
--: Options = { first = Layers, read = Function({}, { Optional(String) }), write = Function({ String }, { Boolean, String }), told = Function({ String }, {}) }
-- back, forth: why it couldn't be written, or nil.
--: Step = { back = Function({}, { Optional(String) }), forth = Function({}, { Optional(String) }), kept = Function({ String }, { Json }) }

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
		wrong(where .. ": " .. name .. " must be a number from " .. least .. " to " .. most)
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
			elseif digits then out.colors[key] = looks.of_hex(digits)
			else wrong(("%s: the color %s must be written like #1d2127"):format(where, key)) end
		end
	end
	local clear = fields.opacity
	if type(clear) == "number" then
		for _, name in ipairs(ALL) do out.opacity[name] = number(clear, "opacity", 0, 1) end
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
	local out = { as = nil, all = read_partial(fields.all, "all", faults), light = read_partial(fields.light, "light", faults), dark = read_partial(fields.dark, "dark", faults), types = {}, things = {} } --: is(out, Layers)
	local as, types, things = fields.as, fields.types, fields.things
	if type(as) == "string" and (as == "dark" or as == "light") then out.as = as elseif as ~= nil then faults[#faults + 1] = "as must be \"dark\" or \"light\"" end
	if types ~= nil then for name, one in pairs(fields_of(types, "types", faults)) do out.types[name] = read_partial(one, name, faults) end end
	if things ~= nil then for name, one in pairs(fields_of(things, "things", faults)) do out.things[name] = read_partial(one, name, faults) end end
	for name in pairs(fields) do
		if name ~= "as" and name ~= "all" and name ~= "light" and name ~= "dark" and name ~= "types" and name ~= "things" then faults[#faults + 1] = ("unknown setting “%s”"):format(name) end
	end
	table.sort(faults)
	return out
end
--: is_function(read_layers, { String, List(String) }, { Layers })

local function partial_json(one)
	--: is(one, Partial)
	local fields, colors = {}, {} --: is(fields, Map(String, Json)); is(colors, Map(String, Json))
	for name, color in pairs(one.colors) do colors[name] = looks.hex(color % 2 ^ 24 + 0xff000000) end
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
	for _, name in ipairs(names) do
		local one = value.fields[name]
		if one ~= nil then out[#out + 1] = json.text(name) .. ": " .. lines(one, indent .. "  ") end
	end
	if is_flat then return "{ " .. table.concat(out, ", ") .. " }" end
	return "{\n" .. indent .. "  " .. table.concat(out, ",\n" .. indent .. "  ") .. "\n" .. indent .. "}"
end
--: is_function(lines, { Json, String }, { String })

local function write_layers(layers)
	--: is(layers, Layers)
	local fields, as = {}, layers.as --: is(fields, Map(String, Json))
	if as then fields.as = as end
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
	return lines(object(fields), "") .. "\n"
end
--: is_function(write_layers, { Layers }, { String })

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

local function empty() return { as = nil, all = none(), light = none(), dark = none(), types = {}, things = {} } end
--: is_function(empty, {}, { Layers })

--: Looks = { seen = Function({ Optional(String), Optional(String) }, { seens.Seen }), again = Function({}, {}), is_dark = Function({}, { Boolean }), blurs = Function({ Boolean }, {}), by_desktop = Function({ Boolean }, {}), by = Function({ Optional(String) }, { Optional(Step), String }), again_from = Function({ Json }, { Optional(Step) }), clearer = Function({ String, String, Number }, { Optional(Step), String }), has_own = Function({ String }, { Boolean }), said = Function({}, { Optional(String) }), change = Function({ String, Function({ Partial }, {}) }, { Optional(Step), String }), for_type = Function({ String, String }, { Optional(Step), String }), for_all = Function({ String }, { Optional(Step), String }), usual = Function({ String }, { Optional(Step), String }), moved = Function({ Function({ String }, { Optional(String) }) }, {}), text = Function({}, { String }) }
-- which: "things", "types" or "all"; name: which of them.
--: Place = { which = String, name = String }

function M.new(o)
	--: is(o, Options)
	local noted, own, known, is_blurred, wants_dark, bytes = changes.new(), empty(), {}, false, false, nil
	--: is(own, Layers); is(known, Map(String, seens.Seen)); is(bytes, Optional(String))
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
	local function again()
		local text = o.read()
		if text == bytes then return end
		bytes = text
		local faults = {} --: is(faults, List(String))
		local ok, why = attempt(function()
			own = text and text:find("%S") and read_layers(text, faults) or empty()
			return true
		end)
		if not ok then return o.told("Can't read look.json, so the appearance is unchanged: " .. tostring(why)) end
		other()
		if #faults > 0 then o.told("Ignored in look.json: " .. table.concat(faults, "; ")) end
	end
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

	-- Changes the file as it is by now. Returns why it couldn't, or nil.
	local function write(f)
		--: is(f, Function({ Layers }, {}))
		local text, new = o.read(), empty() --: is(new, Layers)
		local faults = {} --: is(faults, List(String))
		local ok, why = attempt(function()
			if text and text:find("%S") then new = read_layers(text, faults) end
			return true
		end)
		-- What can't be read is theirs, and isn't written over.
		if not ok then return "Can't read look.json: " .. tostring(why) end
		if #faults > 0 then return "look.json has invalid settings that saving would delete. Fix them first: " .. table.concat(faults, "; ") end
		f(new)
		local out = write_layers(new)
		local done, trouble = o.write(out)
		if not done then return trouble end
		own, bytes = new, out
		other()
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
		return { back = function() return set(before) end, forth = function() return set(after) end, kept = function(text) 			local fields = { is = "shade", text = text } --: is(fields, Map(String, Json))
			if before then fields.before = before end
			if after then fields.after = after end
			return object(fields)
		end }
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
	again()
	return { clearer = clearer, again_from = function(kept)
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
	end, by_desktop = function(whether)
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
		end, text = function() return bytes and bytes:find("%S") and bytes or write_layers(o.first) end }
end
--: is_function(M.new, { Options }, { Looks })

return M
