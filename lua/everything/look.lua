-- The appearance settings: the defaults (shipped.look), overridden by the user's file, which is read again whenever it changes. Changes made in the program apply immediately. They're written after a pause (SAVE_MS), or when
-- the window with the settings is saved or closed. Only the affected parts of the file's text are edited. The format is described in everything.look_layers.
--
--   look.new({ first, ids, cards, read, write, problem, told, now_ms, wake }) -> Looks
--     first: a Layers with a value for everything. ids: the ids of the Ways. cards: the PCI ids of the graphics cards. read() -> the file's bytes, or nil. write(bytes, done): done(ok, why); from then on, read() gives these bytes, unless it failed. Before: not
--     usual_font(is_code) -> the name of the font that text has without a setting
--     problem() -> why the file can't be written, or nil. told(why): the file can't be read, so the previous look stays, or it contains invalid values, which are ignored
--   Looks:
--     own(): the user's settings
--     seen(type, key, least) -> everything.seen's Seen for a thing of that type at that path; nil: for things that don't belong to one. least: how opaque the window is at least; nil: as set. Whoever calls it while drawing is notified when it changes
--     again(): the file may have changed. blurs(whether), by_desktop(is_dark): the desktop's capabilities and theme. redress(): something else that the looks depend on has changed, such as the setting `still`
--     is_dark() -> whether the dark colors are used. by(which): "dark", "light", or nil for the desktop's theme. said(): the current setting
--     change(key, f) -> a Step, or nil and why. f changes the Partial of that thing
--     clearer(type, key, by): changes the transparency of windows for that type of thing, for everything without its own opacity
--     set_editor(type, key, name, so): changes one of the settings of "editor", where it's set already, or for everything
--     for_type(type, key), for_all(key): applies the settings of this thing to its type, or to everything
--     change_all(f): as change, for everything. for_folders(key, what): what "sort", "filter" or "layout" says for this folder applies to all folders, replacing their own settings
--     usual(key): removes the thing's own settings. has_own(key). moved(f): f(address) -> its new address, or nil
--     view(format): how files of that format (data.languages) should open: "tree", "text", or nil: not set
--     schemas() -> data.schema_settings' Settings. set_schema(pattern, address): address nil: removes the setting. allow_site(host). Both return why it isn't possible, or nil. follow(f) -> stop: calls f() after any change
--     applied: for the window that shows the file (everything.way)
--     flush(): writes pending changes
--     out(), restore(kept), changed(f): keep pending changes in the program's state. f() is called when they change
--   Step: a change that was made. back(), forth(): undo and redo. kept(text): serializes it, with a label. again_from(kept): restores it after a restart; nil: it isn't one
local effects = require("backdrop.effects")
local descriptions = require("data.description")
local languages = require("data.languages")
local layered = require("everything.look_layers")
local notations = require("colors.notation")
local look_described = require("everything.look_described")
local parts = require("data.parts")
local selections = require("window.selections")
local settings = require("data.setting")
local schema_settings = require("data.schema_settings")
local choices = require("text.font_choice")
local json = require("web.json")
local looks = require("ui.looks")
local seens = require("everything.seen")
local values = require("web.values")
local way = require("everything.way")

local M = {}

--: local Json = json.Json
--: local Partial = layered.Partial
--: local Layers = layered.Layers
--: Options = { first = Layers, ids = List(String), cards = List(String), read = Function({}, { Optional(String) }), write = Function({ String, Function({ Boolean, String }, {}) }, {}), problem = Function({}, { Optional(String) }), told = Function({ String }, {}), now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), usual_font = Optional(Function({ Boolean }, { Optional(String) })) }
-- back, forth: return why it couldn't be written, or nil.
--: Step = { back = Function({}, { Optional(String) }), forth = Function({}, { Optional(String) }), kept = Function({ String }, { Json }) }

-- The pause after the last change (ms), because changes often come in groups.
local SAVE_MS = 3000
local ALL, SIZES, none, empty, lay, read_partial, read_layers = layered.TOGETHER, layered.SIZES, layered.none, layered.empty, layered.lay, layered.read_partial, layered.read
M.none = none

local function object(fields)
	--: is(fields, Map(String, Json))
	return { is = "object", fields = fields }
end
--: is_function(object, { Map(String, Json) }, { Json })

-- Reading and writing -------------------------------------------------------------------------------------

local function font_json(one)
	--: is(one, Optional(choices.Choice))
	if not one then return nil end
	local fields = {} --: is(fields, Map(String, Json))
	fields.family, fields.size, fields.weight = one.family, one.size, one.weight
	local fallback = one.fallback
	if fallback then
		local items = {} --: is(items, List(Json))
		for i, name in ipairs(fallback) do items[i] = name end
		fields.fallback = { is = "list", items = items }
	end
	for name, all in pairs({ features = one.features, axes = one.axes }) do
		local own = {} --: is(own, Map(String, Json))
		for tag, value in pairs(all) do own[tag] = value end
		if next(own) then fields[name] = object(own) end
	end
	return object(fields)
end
--: is_function(font_json, { Optional(choices.Choice) }, { Optional(Json) })

local function insets_json(insets)
	--: is(insets, Optional(List(Number)))
	if not insets then return nil end
	local items = {} --: is(items, List(Json))
	for i, one in ipairs(insets) do items[i] = one end
	return { is = "list", items = items }
end
--: is_function(insets_json, { Optional(List(Number)) }, { Optional(Json) })

local function background_json(one)
	--: is(one, seens.Background)
	local fields = { file = one.file, mode = one.mode } --: is(fields, Map(String, Json))
	if one.scale ~= 1 then fields.scale = one.scale end
	fields.insets = insets_json(one.insets)
	return object(fields)
end
--: is_function(background_json, { seens.Background }, { Json })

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
	if clear.window and clear.window == clear.finder and clear.window == clear.menu and not clear.marking and not clear.small and not clear.line then fields.opacity = clear.window else put("opacity", clear) end
	put("contrast", one.contrast)
	put("crop", one.crop)
	local model = {} --: is(model, Map(String, Json))
	for key, number in pairs(one.model) do
		if key == "file_camera" then model[key] = number == 1 else model[key] = number end
	end
	if next(model) then fields.model = object(model) end
	for name, number in pairs(one.sizes) do fields[name] = number end
	for name, font in pairs({ font = one.font, code_font = one.code_font }) do fields[name] = font_json(font) end
	local backdrop, surfaces = one.backdrop, {} --: is(surfaces, Map(String, Json))
	for name, list in pairs(backdrop) do if name == "" then fields.backdrop = effects.write(list) else surfaces[name] = effects.write(list) end end
	if next(surfaces) then fields.backdrop = object(surfaces) end
	local background = one.background
	fields.behind, fields.blur, fields.through = background and background_json(background) or one.behind, one.blur, one.through
	local picture = {} --: is(picture, Map(String, Json))
	picture.mode, picture.insets = one.picture_mode, insets_json(one.insets)
	if next(picture) then fields.picture = object(picture) end
	for name, words in pairs({ sort = one.sort, filter = one.filter, layout = one.layout }) do
		local all = {} --: is(all, Map(String, Json))
		for key, word in pairs(words) do all[key] = word end
		fields[name] = object(all)
	end
	for name, all in pairs({ help = one.help, editor = one.editor, controls = one.controls }) do
		local out = {} --: is(out, Map(String, Json))
		for key, so in pairs(all) do out[key] = so end
		if next(out) then fields[name] = object(out) end
	end
	return fields
end
--: is_function(partial_json, { Partial }, { Map(String, Json) })

local function layers_json(layers)
	--: is(layers, Layers)
	local fields, as = {}, layers.as --: is(fields, Map(String, Json))
	if as then fields.as = as end
	fields.graphics_card, fields.color_notation, fields.preview_drops_mb, fields.jpeg_quality = layers.graphics_card, layers.color_notation, layers.preview_drops_mb, layers.jpeg_quality
	local limits = {} --: is(limits, Map(String, Json))
	for key, number in pairs(layers.model_limits or {}) do limits[key] = number end
	if next(limits) then fields.model_limits = object(limits) end
	local views = {} --: is(views, Map(String, Json))
	for name, one in pairs(layers.views) do views[name] = one end
	if next(views) then fields.views = object(views) end
	local own, formats, files, sites, all = layers.schemas, {}, {}, {}, {} --: is(formats, Map(String, Json)); is(files, Map(String, Json)); is(sites, Map(String, Json)); is(all, Map(String, Json))
	for name in pairs(own.off) do formats[name] = false end
	for _, one in ipairs(own.files) do files[one.pattern] = one.address end
	for name in pairs(own.sites) do sites[name] = true end
	if not own.is_on then all.on = false end
	if next(formats) then all.formats = object(formats) end
	if next(files) then all.files = object(files) end
	if next(sites) then all.sites = object(sites) end
	if next(all) then fields.schemas = object(all) end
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

-- Formatted for people: one line per field, but objects that only contain numbers and strings stay on one line.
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

-- The edits that turn one into the other. Removed objects are emptied instead, so that unknown fields in them are preserved.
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
		elseif one ~= other and not (type(one) == "table" and type(other) == "table" and json.write(one) == json.write(other)) then out[#out + 1] = { names = own, value = other } end
	end
end
--: is_function(changes_between, { Map(String, Json), Map(String, Json), List(String), List(Change) }, {})

local function copy_of(one)
	--: is(one, Optional(Partial))
	local out = none()
	lay(out, one)
	return out
end
--: is_function(copy_of, { Optional(Partial) }, { Partial })

-- Looks ------------------------------------------------------------------------------------------------------

--: Looks = { own = Function({}, { Layers }), schemas = Function({}, { schema_settings.Settings }), set_schema = Function({ String, Optional(String) }, { Optional(String) }), allow_site = Function({ String }, { Optional(String) }), follow = Function({ Function({}, {}) }, { Function({}, {}) }), view = Function({ String }, { Optional(String) }), seen = Function({ Optional(String), Optional(String), Optional(Number) }, { seens.Seen }), again = Function({}, {}), is_dark = Function({}, { Boolean }), blurs = Function({ Boolean }, {}), by_desktop = Function({ Boolean }, {}), redress = Function({}, {}), by = Function({ Optional(String) }, { Optional(Step), String }), again_from = Function({ Json }, { Optional(Step) }), clearer = Function({ String, String, Number }, { Optional(Step), String }), set_editor = Optional(Function({ String, String, String, Boolean }, { Optional(Step), String })), has_own = Function({ String }, { Boolean }), said = Function({}, { Optional(String) }), change = Function({ String, Function({ Partial }, {}) }, { Optional(Step), String }), for_type = Function({ String, String }, { Optional(Step), String }), for_all = Function({ String }, { Optional(Step), String }), usual = Function({ String }, { Optional(Step), String }), change_all = Function({ Function({ Partial }, {}) }, { Optional(Step), String }), for_folders = Function({ String, OneOf("sort", "filter", "layout") }, { Optional(Step), String }), moved = Function({ Function({ String }, { Optional(String) }) }, {}), applied = way.Applied, flush = Function({}, {}), out = Function({}, { Optional(Json) }), restore = Function({ Json }, {}), changed = Function({ Function({}, {}) }, {}) }
--: Place = { which = String, name = String }

function M.new(o)
	--: is(o, Options)
	local look = layered.new(o.first)
	local is_dark, seen = look.is_dark, look.seen
	-- given: the file's content, "" if there is none. held: the newer content that isn't written yet. shown: the window that shows the file, whose text applies while it's open.
	local given, held, shown, changed = nil, nil, nil, nil
	--: is(given, Optional(String)); is(held, Optional(String)); is(shown, Optional(way.Shown)); is(changed, Optional(Function({}, {})))
	local spoken = assert(languages.of("look.json")).language
	local followers = {} --: is(followers, Set(Function({}, {})))
	local function text_now() return shown and shown.text() or held or given or "" end
	--: is_function(text_now, {}, { String })
	-- is_told: whether to tell the user about problems.
	local function apply(is_told)
		--: is(is_told, Boolean)
		local text, new, faults = text_now(), empty(), {} --: is(new, Layers); is(faults, List(String))
		local ok, why = attempt(function()
			if text:find("%S") then new = read_layers(text, faults) end
			return true
		end)
		if ok then
			look.set(new)
			for f in pairs(followers) do f() end
			if is_told and #faults > 0 then o.told("Ignored in look.json: " .. table.concat(faults, "; ")) end
		elseif is_told then o.told("Can't read look.json, so the appearance is unchanged: " .. tostring(why)) end
	end
	--: is_function(apply, { Boolean }, {})
	local function is_readable(text)
		--: is(text, String)
		return not text:find("%S") or settings.differences(spoken, text, text) ~= nil
	end
	local function tell() if changed then changed() end end
	-- base: the last readable content of the file, so that pending changes survive a syntax error in it.
	local base, is_said, is_writing = "", false, false
	local function again()
		local text = o.read() or ""
		if text == given then return end
		given = text
		-- A window that shows the file reports the problem itself.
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
	local function not_saved(why)
		--: is(why, String)
		if not is_said then o.told(why) end
		is_said = true
		tell()
	end
	local flush
	function flush()
		if not held or shown or is_writing then return end
		again()
		local text = held
		if not text then return end
		if not is_readable(given or "") then return not_saved("Can't read look.json, so your changes aren't saved.") end
		is_writing, given, base, held = true, text, text, nil
		o.write(text, function(ok, why)
			is_writing = false
			if ok then
				is_said = false
				if held then o.wake(flush, o.now_ms() + SAVE_MS) end
				return tell()
			end
			given = o.read() or ""
			base, held = given, held or text
			not_saved(why)
		end)
		tell()
	end
	--: is_function(flush, {}, {})
	local function hold(text)
		--: is(text, String)
		local window = shown
		if window then return window.set(text) end
		held = text ~= given and text or nil
		apply(false)
		tell()
		o.wake(flush, o.now_ms() + SAVE_MS)
	end
	--: is_function(hold, { String }, {})
	-- Applies a change. Returns why it couldn't, or nil.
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
		if place.which == "all" then return look.own().all end
		if place.which == "types" then return look.own().types[place.name] end
		return look.own().things[place.name]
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
	-- Where it's set already, the most specific place first, or else everywhere.
	local function set_editor(type_name, key, name, so)
		--: is(type_name, String); is(key, String); is(name, String); is(so, Boolean)
		again()
		local place = { which = "all", name = "" } --: is(place, Place)
		local own = { { which = "types", name = type_name }, { which = "things", name = key } } --: is(own, List(Place))
		for _, one in ipairs(own) do
			local there = at(one)
			if there and there.editor[name] ~= nil then place = one end
		end
		return step({ place }, function(all) for _, one in ipairs(all) do one.editor[name] = so end end)
	end
	--: is_function(set_editor, { String, String, String, Boolean }, { Optional(Step), String })
	-- The values for a thing without its own settings.
	local function holds(names)
		--: is(names, List(String))
		local first, name = names[1] or "", names[2] or ""
		if first == "as" then return "system" elseif first == "graphics_card" then return "none" elseif first == "color_notation" then return notations.by_id(nil).id elseif first == "preview_drops_mb" then return "16" elseif first == "jpeg_quality" then return "as the file" elseif first == "schemas" then return name == "on" and "true" or name == "formats" and names[3] and "true" or nil elseif first == "views" then return (name == "csv" or name == "tsv") and "table" or "by size" end
		local all, at_ = none(), (first == "all" or first == "light" or first == "dark") and 2 or 3
		for _, layers in ipairs({ o.first, look.own() }) do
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
		elseif key == "behind" then
			local background = all.background
			if not background then return not part and (all.behind or "color") or part == "mode" and "cover" or part == "scale" and "1" or nil end
			return part == "file" and background.file or part == "mode" and background.mode or part == "scale" and ("%g"):format(background.scale) or nil
		elseif key == "picture" then return part == "mode" and (all.picture_mode or "fit") or nil
		elseif key == "font" or key == "code_font" then
			local font, tag = key == "font" and all.font or key == "code_font" and all.code_font or nil, names[at_ + 2]
			if part == "size" then return ("%g"):format(font and font.size or 1)
			elseif part == "weight" then return ("%g"):format(font and font.weight or 400)
			elseif part == "family" then return font and font.family or o.usual_font and o.usual_font(key == "code_font") or nil
			elseif part == "fallback" then return nil end
			local tagged = font and (part == "features" and font.features or part == "axes" and font.axes) or nil
			local value = tagged and tag and tagged[tag]
			return value and ("%g"):format(value) or nil
		elseif key == "backdrop" then
			local list = part and not names[at_ + 2] and all.backdrop[part]
			return list and json.write(effects.write(list)) or nil
		elseif key == "through" then return tostring(all.through == true)
		elseif key == "sort" then return all.sort and all.sort[part or ""] or nil
		elseif key == "filter" then return all.filter and all.filter[part or ""] or nil
		elseif key == "help" then return part and tostring(all.help[part] ~= false) or nil
		elseif key == "controls" then return part and tostring(all.controls[part] ~= false) or nil
		elseif key == "editor" then
			local so = all.editor[part or ""]
			if so == nil and (part == "wrap" or part == "same_word" or part == "changed_lines") then so = true elseif so == nil and (part == "whitespace" or part == "position_always") then so = false end
			return so ~= nil and tostring(so) or nil
		elseif key == "layout" then return all.layout and all.layout[part or ""] or nil
		elseif key == "blur" then return all.blur ~= nil and tostring(all.blur) or nil end
		if key == "model" and part == "file_camera" then
			local opens = all.model.file_camera
			return opens and tostring(opens == 1) or nil
		end
		local number = nil --: is(number, Optional(Number))
		if key == "opacity" then number = all.opacity[part or ""] elseif key == "contrast" then number = all.contrast[part or ""] elseif key == "crop" then number = all.crop[part or ""] elseif key == "model" then number = all.model[part or ""] elseif SIZES[key] then number = all.sizes[key] or 1 end
		return number and ("%g"):format(number)
	end
	--: is_function(holds, { List(String) }, { Optional(String) })
	-- What the desktop or the browser draws behind windows only takes a part of the effects.
	local function note(names, said)
		--: is(names, List(String)); is(said, String)
		local at = 0
		for i, name in ipairs(names) do if name == "backdrop" then at = i break end end
		local surface, last = names[at + 1], names[#names]
		if at == 0 or not surface or surface ~= "window" and surface ~= "finder" and not surface:find("^%d+$") then return nil end
		local where = surface == "finder" and "behind the search window" or "behind windows"
		if last == "kind" then
			local kind = effects.kind(said)
			if not kind then return nil end
			if not kind.css and kind.id ~= "noise" then return "Not used " .. where .. "." end
			if kind.id ~= "blur" then return "Only used in web pages when " .. where .. "." end
			return not look.can_blur() and "Not used " .. where .. ": the desktop doesn't support blur for them." or nil
		end
		if last == "radius" then return "Only used in web pages when " .. where .. ": the desktop decides how strong the blur is." end
		return (last == "method" or last == "passes") and "Not used " .. where .. "." or nil
	end
	--: is_function(note, { List(String), String }, { Optional(String) })
	local applied = { description = { type = look_described(o.ids, o.cards), names = {}, holds = holds, note = note, opens = { "all" }, has_all = true }, problem = o.problem, open = function(window)
		--: is(window, way.Shown)
		local before = held
		shown, held = window, nil
		tell()
		return { held = before, changed = function() if shown == window then apply(false) end end, save = function(text, done)
			--: is(text, String); is(done, Function({ Boolean, String }, {}))
			o.write(text, function(ok, why)
				if ok then
					given = text
					if is_readable(text) then base = text end
				end
				done(ok, why)
			end)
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
		return selections.text(lines(object(top), "") .. "\n"), gone
	end } --: is(applied, way.Applied)
	again()
	return { schemas = function() return look.own().schemas end, set_schema = function(pattern, address)
		--: is(pattern, String); is(address, Optional(String))
		return write(function(layers)
			local files = layers.schemas.files
			for i = #files, 1, -1 do
				local one = files[i]
				if one and one.pattern == pattern then table.remove(files, i) end
			end
			if not address then return end
			local new = { pattern = pattern, address = address } --: is(new, schema_settings.Association)
			files[#files + 1] = new
		end)
	end, allow_site = function(host)
		--: is(host, String)
		return write(function(layers) layers.schemas.sites[host] = true end)
	end, follow = function(f)
		--: is(f, Function({}, {}))
		followers[f] = true
		return function() followers[f] = nil end
	end, view = function(format) return look.own().views[format] end, own = look.own, applied = applied, flush = flush, changed = function(f) changed = f end, out = function()
		return held and object({ held = held, base = base }) or nil
	end, restore = function(kept)
		attempt(function()
			local f = values.fields(kept)
			held, base, given = values.text(f.held), values.text(f.base), nil
			return true
		end)
		again()
		if held then o.wake(flush, o.now_ms() + SAVE_MS) end
	end, clearer = clearer, set_editor = set_editor, again_from = function(kept)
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
	end, seen = seen, again = again, is_dark = is_dark, blurs = look.blurs, by_desktop = look.by_desktop, redress = look.redress, by = function(which)
		again()
		local new = shaded(look.own().as, which)
		local why = new.forth()
		if why then return nil, why end
		return new, ""
	end, said = function() return look.own().as end, has_own = function(key) return look.own().things[key] ~= nil end, change = function(key, f) return step({ { which = "things", name = key } }, function(all) if all[1] then f(all[1]) end end) end,
		change_all = function(f) return step({ { which = "all", name = "" } }, function(all) if all[1] then f(all[1]) end end) end,
		for_type = function(type_name, key) return given_on(key, { which = "types", name = type_name }) end,
		for_all = function(key) return given_on(key, { which = "all", name = "" }) end,
		for_folders = function(key, what)
			local function said_by(one)
				--: is(one, Partial)
				if what == "sort" then return one.sort elseif what == "layout" then return one.layout end
				return one.filter
			end
			--: is_function(said_by, { Partial }, { Optional(Map(String, String)) })
			local now, places = seen("folder", key), { { which = "types", name = "folder" }, { which = "things", name = key } } --: is(places, List(Place))
			for name, one in pairs(look.own().things) do if said_by(one) and name ~= key then places[#places + 1] = { which = "things", name = name } end end
			local value = what == "sort" and now.sort or what == "layout" and now.layout or now.filter
			return step(places, function(all)
				for i, one in ipairs(all) do
					local own = i == 1 and value or nil --: is(own, Optional(Map(String, String)))
					if what == "sort" then one.sort = own elseif what == "layout" then one.layout = own else one.filter = own end
				end
			end)
		end,
		usual = function(key) return step({ { which = "things", name = key } }, function(all) all[1] = none() end) end,
		moved = function(after)
			local new = {} --: is(new, Map(String, String))
			for path in pairs(look.own().things) do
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
