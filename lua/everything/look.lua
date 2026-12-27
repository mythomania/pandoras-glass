-- The appearance settings: the defaults (shipped.look), overridden by the person's (everything.settings). The format is described in docs/settings.md, and read by everything.look_layers.
--
--   look.new({ first, settings, usual_font, told }) -> Looks
--     first: a Layers with a value for everything. settings: everything.settings'. told(why): something couldn't be changed
--     usual_font(is_code) -> the name of the font that text has without a setting
--   Looks:
--     own(): the user's settings
--     seen(type, key, least) -> everything.seen's Seen for a thing of that type at that path; nil: for things that don't belong to one. least: how opaque the window is at least; nil: as set. Whoever calls it while drawing is notified when it changes
--     blurs(whether), by_desktop(is_dark): the desktop's capabilities and theme. redress(): something else that the looks depend on has changed, such as the setting `still`
--     is_dark() -> whether the dark colors are used. by(which): "dark", "light", or nil for the desktop's theme. said(): the current setting
--     change(key, f) -> a Step, or nil and why. f changes the Partial of that thing
--     clearer(type, key, by): changes the transparency of windows for that type of thing, for everything without its own opacity
--     set_editor(type, key, name, so): changes one of the settings of "editor", where it's set already, or for everything
--     for_type(type, key), for_all(key): applies the settings of this thing to its type, or to everything
--     change_all(f): as change, for everything. for_folders(key, what): what "sort", "filter" or "layout" says for this folder applies to all folders, replacing their own settings
--     usual(key): removes the thing's own settings. has_own(key). moved(f): f(address) -> its new address, or nil
--     view(format): how files of that format (data.languages, "csv", "tsv" or "markdown") should open, as look_layers has it, or nil: not set
--     schemas() -> data.schema_settings' Settings. set_schema(pattern, address): address nil: removes the setting. change_web_access(f): f(everything.web_rules' Settings) changes them. Both return why it isn't possible, or nil. follow(f) -> stop: calls f() after any change
--     holds(names) -> what counts for a setting of the file that isn't there, as data.description's; nil: not known, or it isn't one of these. note(names, said): the same for data.description's note
--   Step: a change that was made. back(), forth(): undo and redo. kept(text): serializes it, with a label. again_from(kept): restores it after a restart; nil: it isn't one
local effects = require("backdrop.effects")
local layered = require("everything.look_layers")
local look_settings = require("everything.look_settings")
local notations = require("colors.notation")
local own_settings = require("everything.settings")
local schema_settings = require("data.schema_settings")
local web_rules = require("everything.web_rules")
local json = require("web.json")
local seens = require("everything.seen")
local settings_before = require("everything.settings_before")
local values = require("web.values")

local M = {}

--: local Json = json.Json
--: local Partial = layered.Partial
--: local Layers = layered.Layers
--: Options = { first = Layers, settings = own_settings.Settings, told = Function({ String }, {}), usual_font = Optional(Function({ Boolean }, { Optional(String) })) }
-- back, forth: return why it couldn't be written, or nil.
--: Step = { back = Function({}, { Optional(String) }), forth = Function({}, { Optional(String) }), kept = Function({ String }, { Json }) }

local ALL, none, empty, lay, read_partial, written_partial = layered.TOGETHER, layered.none, layered.empty, layered.lay, layered.read_partial, layered.written_partial
M.none = none

local function object(fields)
	--: is(fields, Map(String, Json))
	return { is = "object", fields = fields }
end
--: is_function(object, { Map(String, Json) }, { Json })

local function copy_of(one)
	--: is(one, Optional(Partial))
	return one and read_partial(object(written_partial(one)), "", {}) or none()
end
--: is_function(copy_of, { Optional(Partial) }, { Partial })

-- Looks ------------------------------------------------------------------------------------------------------

--: Looks = { own = Function({}, { Layers }), schemas = Function({}, { schema_settings.Settings }), set_schema = Function({ String, Optional(String) }, { Optional(String) }), change_web_access = Function({ Function({ web_rules.Settings }, {}) }, { Optional(String) }), follow = Function({ Function({}, {}) }, { Function({}, {}) }), view = Function({ String }, { Optional(String) }), seen = Function({ Optional(String), Optional(String), Optional(Number) }, { seens.Seen }), is_dark = Function({}, { Boolean }), blurs = Function({ Boolean }, {}), by_desktop = Function({ Boolean }, {}), redress = Function({}, {}), by = Function({ Optional(String) }, { Optional(Step), String }), again_from = Function({ Json }, { Optional(Step) }), clearer = Function({ String, String, Number }, { Optional(Step), String }), set_editor = Optional(Function({ String, String, String, Boolean }, { Optional(Step), String })), has_own = Function({ String }, { Boolean }), said = Function({}, { Optional(String) }), change = Function({ String, Function({ Partial }, {}) }, { Optional(Step), String }), for_type = Function({ String, String }, { Optional(Step), String }), for_all = Function({ String }, { Optional(Step), String }), usual = Function({ String }, { Optional(Step), String }), change_all = Function({ Function({ Partial }, {}) }, { Optional(Step), String }), for_folders = Function({ String, OneOf("sort", "filter", "layout") }, { Optional(Step), String }), moved = Function({ Function({ String }, { Optional(String) }) }, {}), holds = Function({ List(String) }, { Optional(String) }), note = Function({ List(String), String }, { Optional(String) }) }
--: Place = { which = String, name = String }

function M.new(o)
	--: is(o, Options)
	local look = layered.new(o.first)
	local is_dark, seen = look.is_dark, look.seen
	local followers = {} --: is(followers, Set(Function({}, {})))
	o.settings.add(function(fields)
		local faults = {} --: is(faults, List(String))
		look.set(layered.read(fields, faults))
		for f in pairs(followers) do f() end
		return faults
	end)
	-- Applies a change. Returns why it couldn't, or nil.
	local function write(f)
		--: is(f, Function({ Layers }, {}))
		local new = layered.read(o.settings.fields(), {})
		local before = layered.written(new)
		f(new)
		return o.settings.change(before, layered.written(new))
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
		if place.which == "all" then layers.all = one elseif place.which == "types" then layers.types[place.name] = one else layers.things[place.name] = next(written_partial(one)) and one or nil end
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
				items[i] = object({ which = place.which, name = place.name, before = object(written_partial(before[i] or none())), after = object(written_partial(after[i] or none())) })
			end
			return object({ is = "appearance", text = text, places = { is = "list", items = items } })
		end }
	end
	--: is_function(stepped, { List(Place), List(Partial), List(Partial) }, { Step })
	local function step(places, f)
		--: is(places, List(Place)); is(f, Function({ List(Partial) }, {}))
		o.settings.again()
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
		return { back = function() return set(before) end, forth = function() return set(after) end, kept = function(text)
			local fields = { is = "shade", text = text } --: is(fields, Map(String, Json))
			if before then fields.before = before end
			if after then fields.after = after end
			return object(fields)
		end }
	end
	--: is_function(shaded, { Optional(String), Optional(String) }, { Step })
	local function clearer(type_name, key, by)
		--: is(type_name, String); is(key, String); is(by, Number)
		o.settings.again()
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
		o.settings.again()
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
		if first == "graphics_card" then return "none" elseif first == "color_notation" then return notations.by_id(nil).id elseif first == "max_drag_preview_megabytes" then return "16" elseif first == "edited_jpeg_quality" then return "as the file"
		elseif first == "default_view" then return names[2] and ((name == "csv" or name == "tsv") and "table" or "by size") or nil
		elseif first == "json_schemas" then return (name == "enabled" or name == "enabled_by_format" and names[3]) and "true" or nil
		elseif first ~= "appearance" then return nil elseif name == "color_scheme" then return "system" end
		local all, at_ = none(), (name == "default" or name == "light" or name == "dark") and 3 or 4
		for _, layers in ipairs({ o.first, look.own() }) do
			lay(all, layers.all)
			if name == "light" or name == "dark" then
				lay(all, name == "dark" and layers.dark or layers.light)
				continue
			end
			lay(all, is_dark() and layers.dark or layers.light)
			if name == "by_type" then lay(all, layers.types[names[3] or ""]) end
		end
		local key, part = names[at_] or "", names[at_ + 1]
		if key == "font" or key == "code_font" then
			local font, tag = key == "font" and all.font or key == "code_font" and all.code_font or nil, names[at_ + 2]
			if part == "size_scale" then return ("%g"):format(font and font.size or 1)
			elseif part == "weight" then return ("%g"):format(font and font.weight or 400)
			elseif part == "family" then return font and font.family or o.usual_font and o.usual_font(key == "code_font") or nil end
			local tagged = font and (part == "opentype_features" and font.features or part == "variation_axes" and font.axes) or nil
			local value = tagged and tag and tagged[tag]
			return value and ("%g"):format(value) or nil
		elseif key == "backdrop_effects" then
			if names[at_ + 2] then return nil end
			for surface, said in pairs(look_settings.SURFACES) do
				local list = said == part and all.backdrop[surface]
				if list then return json.write(effects.write(list)) end
			end
			return nil
		end
		local setting = look_settings.of(part and key or "", part or key)
		if not setting then return nil end
		local value = layered.value_of(all, setting)
		if value == nil then
			local into, own = setting.into, setting.key
			if into == "help" or into == "controls" then return "true" elseif into == "through" then return "false" elseif into == "behind" then return "color" elseif into == "sizes" then return own == "outline" and nil or "1" end
			if into == "editor" and (own == "wrap" or own == "same_word" or own == "changed_lines") then return "true" elseif into == "editor" and (own == "whitespace" or own == "position_always") then return "false" end
			return nil
		end
		if type(value) == "number" then return ("%g"):format(value) end
		return type(value) == "string" and value or json.write(value)
	end
	--: is_function(holds, { List(String) }, { Optional(String) })
	-- What the desktop or the browser draws behind windows only takes a part of the effects.
	local function note(names, said)
		--: is(names, List(String)); is(said, String)
		local at = 0
		for i, name in ipairs(names) do if name == "backdrop_effects" then at = i break end end
		local surface, last = names[at + 1], names[#names]
		if at == 0 or not surface or surface ~= "window" and surface ~= "search_window" and not surface:find("^%d+$") then return nil end
		local where = surface == "search_window" and "behind the search window" or "behind windows"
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
	end, change_web_access = function(f)
		--: is(f, Function({ web_rules.Settings }, {}))
		return write(function(layers) f(layers.web_access) end)
	end, follow = function(f)
		--: is(f, Function({}, {}))
		followers[f] = true
		return function() followers[f] = nil end
	end, view = function(format) return look.own().views[format] end, own = look.own, holds = holds, note = note, clearer = clearer, set_editor = set_editor, again_from = function(kept)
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
			-- "look": as steps were kept while the settings were in look.json.
			if kind ~= "appearance" and kind ~= "look" then return nil end
			local function partial(value)
				--: is(value, Optional(Json))
				if kind == "look" and value ~= nil then value = settings_before.partial(value, {}, "") end
				return read_partial(value, "", {})
			end
			--: is_function(partial, { Optional(Json) }, { Partial })
			local places, before, after = {}, {}, {} --: is(places, List(Place)); is(before, List(Partial)); is(after, List(Partial))
			for i, one in ipairs(values.items(f.places)) do
				local p = values.fields(one)
				places[i], before[i], after[i] = { which = values.text(p.which), name = values.text(p.name) }, partial(p.before), partial(p.after)
			end
			return stepped(places, before, after)
		end))
	end, seen = seen, is_dark = is_dark, blurs = look.blurs, by_desktop = look.by_desktop, redress = look.redress, by = function(which)
		o.settings.again()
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
