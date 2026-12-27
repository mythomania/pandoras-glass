-- What somebody has changed of the appearance in this browser: colors, opacity, and how folders are sorted, filtered and laid out. It's on top of the computer's settings, which stay as they are, as a
-- phone may need something else, and a device that can only read can have it, too. As settings.toml, but in the browser's storage and as JSON: what is about single things by share, the rest for all of them.
--
--   look_here.new({ browser, look, computer, share, changed, log }) -> the parts of everything.look's Looks that change something, and reset(), has_any()
--     look: everything.look_layers' Look. computer: the Layers of the computer's settings. share: what the shared thing is called. changed(): it looks otherwise now
local browsers = require("web.browser")
local everything_looks = require("everything.look")
local json = require("web.json")
local layered = require("everything.look_layers")
local settings_before = require("everything.settings_before")

local M = {}

--: local Json = json.Json
--: local Layers = layered.Layers
--: local Partial = layered.Partial
--: local Step = everything_looks.Step
--: Options = { browser = browsers.Window, look = layered.Look, computer = Layers, share = String, changed = Function({}, {}), log = Function({ String }, {}) }
--: Look = { by = Function({ Optional(String) }, { Optional(Step), String }), clearer = Function({ String, String, Number }, { Optional(Step), String }), set_editor = Function({ String, String, String, Boolean }, { Optional(Step), String }), has_own = Function({ String }, { Boolean }), said = Function({}, { Optional(String) }), change = Function({ String, Function({ Partial }, {}) }, { Optional(Step), String }), change_all = Function({ Function({ Partial }, {}) }, { Optional(Step), String }),
--:   for_type = Function({ String, String }, { Optional(Step), String }), for_all = Function({ String }, { Optional(Step), String }), usual = Function({ String }, { Optional(Step), String }), for_folders = Function({ String, OneOf("sort", "filter", "layout") }, { Optional(Step), String }), moved = Function({ Function({ String }, { Optional(String) }) }, {}), reset = Function({}, {}), has_any = Function({}, { Boolean }) }
-- Where a Partial is in Layers.
--: Place = { which = OneOf("all", "types", "things"), name = String }

-- What is about single things is kept as this and the name of the share.
local ALL = "settings"
-- As it was called while the computer had look.json, in whose form it was.
local ALL_BEFORE = "look"
local EVERYTHING = { which = "all", name = "" } --: is(EVERYTHING, Place)

local function object(fields)
	--: is(fields, Map(String, Json))
	return { is = "object", fields = fields }
end
--: is_function(object, { Map(String, Json) }, { Json })

local function copy_of(one)
	--: is(one, Optional(Partial))
	local out = layered.none()
	layered.lay(out, one)
	return out
end
--: is_function(copy_of, { Optional(Partial) }, { Partial })

local function thing(key)
	--: is(key, String)
	return { which = "things", name = key }
end
--: is_function(thing, { String }, { Place })
local function type_of(name)
	--: is(name, String)
	return { which = "types", name = name }
end
--: is_function(type_of, { String }, { Place })

local function at(layers, place)
	--: is(layers, Layers); is(place, Place)
	if place.which == "all" then return layers.all elseif place.which == "types" then return layers.types[place.name] end
	return layers.things[place.name]
end
--: is_function(at, { Layers, Place }, { Optional(Partial) })

local function lay_all(under, over)
	--: is(under, Map(String, Partial)); is(over, Map(String, Partial))
	for name, one in pairs(over) do
		local own = under[name] or layered.none()
		layered.lay(own, one)
		under[name] = own
	end
end

local function each_json(all)
	--: is(all, Map(String, Partial))
	local out = {} --: is(out, Map(String, Json))
	for name, one in pairs(all) do out[name] = object(layered.written_partial(one)) end
	return object(out)
end
--: is_function(each_json, { Map(String, Partial) }, { Json })

function M.new(o)
	--: is(o, Options)
	local look, computer, storage = o.look, o.computer, o.browser.localStorage
	-- `as` can also be "system": as the device has it, whatever the computer's settings say.
	local mine, is_told = layered.empty(), false

	-- Both together, without what only one of them has being lost.
	local function show()
		local own = layered.empty()
		for _, from in ipairs({ computer, mine }) do
			layered.lay(own.all, from.all)
			layered.lay(own.light, from.light)
			layered.lay(own.dark, from.dark)
			lay_all(own.types, from.types)
			lay_all(own.things, from.things)
		end
		local as = mine.as or computer.as
		if as ~= "system" then own.as = as end
		own.views, own.schemas, own.graphics_card, own.color_notation = computer.views, computer.schemas, computer.graphics_card, computer.color_notation
		own.preview_drops_mb, own.jpeg_quality, own.model_limits = computer.preview_drops_mb, computer.jpeg_quality, computer.model_limits
		look.set(own)
		o.changed()
	end
	-- What was kept for all shares, or for this one, and its `as`.
	local function read_from(of)
		--: is(of, String)
		local text = storage.getItem(ALL .. of)
		local old = text or storage.getItem(ALL_BEFORE .. of)
		local value = old and json.read(old)
		if type(value) ~= "table" or value.is ~= "object" then return nil, nil end
		local all = value.fields
		if not text then all = settings_before.look(all, {}) end
		local own = all.appearance
		local as = nil --: is(as, Optional(Json))
		if type(own) == "table" and own.is == "object" then
			as = own.fields.color_scheme
			own.fields.color_scheme = nil
		else end
		local layers, why = attempt(function() return layered.read(all, {}) end)
		if not layers then o.log("Can't read the appearance that was set here. " .. (why or "")) end
		return layers, type(as) == "string" and as or nil
	end
	--: is_function(read_from, { String }, { Optional(Layers), Optional(String) })
	local function read()
		mine = layered.empty()
		local general, as = read_from("")
		if general then mine.all, mine.types, mine.as = general.all, general.types, as end
		local single = read_from(" " .. o.share)
		if single then mine.things = single.things end
	end
	local function keep()
		local general = { default = object(layered.written_partial(mine.all)), by_type = each_json(mine.types) } --: is(general, Map(String, Json))
		if mine.as then general.color_scheme = mine.as end
		local ok, why = attempt(function()
			storage.setItem(ALL, json.write_any(object({ appearance = object(general) })))
			storage.setItem(ALL .. " " .. o.share, json.write_any(object({ appearance = object({ by_path = each_json(mine.things) }) })))
			return true
		end)
		if ok or is_told then return end
		is_told = true
		o.log("This browser can't keep the appearance. " .. (why or ""))
	end
	local function put(place, one)
		--: is(place, Place); is(one, Partial)
		local own = next(layered.written_partial(one)) and one or nil
		if place.which == "all" then mine.all = one elseif place.which == "types" then mine.types[place.name] = own else mine.things[place.name] = own end
	end
	local function step(back, forth)
		--: is(back, Function({}, {})); is(forth, Function({}, {}))
		local function now(f)
			--: is(f, Function({}, {}))
			return function()
				f()
				keep()
				show()
				return nil
			end
		end
		--: is_function(now, { Function({}, {}) }, { Function({}, { Optional(String) }) })
		now(forth)()
		-- The history of a window doesn't survive the page.
		return { back = now(back), forth = now(forth), kept = function() return object({}) end }, ""
	end
	--: is_function(step, { Function({}, {}), Function({}, {}) }, { Optional(Step), String })
	-- f changes the Partials of these places.
	local function change(places, f)
		--: is(places, List(Place)); is(f, Function({ List(Partial) }, {}))
		local before, after = {}, {} --: is(before, List(Partial)); is(after, List(Partial))
		for _, place in ipairs(places) do before[#before + 1], after[#after + 1] = copy_of(at(mine, place)), copy_of(at(mine, place)) end
		f(after)
		local function put_all(all)
			--: is(all, List(Partial))
			for i, place in ipairs(places) do put(place, copy_of(all[i])) end
		end
		return step(function() put_all(before) end, function() put_all(after) end)
	end
	--: is_function(change, { List(Place), Function({ List(Partial) }, {}) }, { Optional(Step), String })
	-- What a thing has goes to its type, or to everything.
	local function given_on(key, to)
		--: is(key, String); is(to, Place)
		return change({ thing(key), to }, function(all)
			local other = all[2]
			if other then layered.lay(other, all[1]) end
			all[1] = layered.none()
		end)
	end
	--: is_function(given_on, { String, Place }, { Optional(Step), String })
	-- The most specific place that says this, or else everywhere, as everything.look has it.
	local function place_of(type_name, key, says)
		--: is(type_name, String); is(key, String); is(says, Function({ Partial }, { Boolean }))
		local own = look.own()
		for _, place in ipairs({ thing(key), type_of(type_name) }) do
			local one = at(own, place)
			if one and says(one) then return place end
		end
		return EVERYTHING
	end
	--: is_function(place_of, { String, String, Function({ Partial }, { Boolean }) }, { Place })

	read()
	show()
	-- Another tab has changed something; nil: everything was removed.
	o.browser.listen.storage(function(e)
		local key = e.key
		if key and key ~= ALL and key ~= ALL .. " " .. o.share then return end
		read()
		show()
	end)
	return { has_own = function(key) return mine.things[key] ~= nil end, said = function() return look.own().as end, by = function(which)
		local before, after = mine.as, which or computer.as and "system" or nil
		return step(function() mine.as = before end, function() mine.as = after end)
	end, change = function(key, f) return change({ thing(key) }, function(all) if all[1] then f(all[1]) end end) end,
		change_all = function(f) return change({ EVERYTHING }, function(all) if all[1] then f(all[1]) end end) end,
		for_type = function(type_name, key) return given_on(key, type_of(type_name)) end, for_all = function(key) return given_on(key, EVERYTHING) end,
		usual = function(key) return change({ thing(key) }, function(all) all[1] = layered.none() end) end, clearer = function(type_name, key, by)
			local before = look.seen(type_name, key).window
			local after = math.floor(math.max(0, math.min(1, before - by)) * 100 + 0.5) / 100
			if math.abs(after - before) < 0.005 then return nil, by > 0 and "The window is already fully transparent." or "The window is already opaque." end
			return change({ place_of(type_name, key, function(one) return one.opacity.window ~= nil end) }, function(all)
				for _, one in ipairs(all) do for _, name in ipairs(layered.TOGETHER) do one.opacity[name] = after end end
			end)
		end, set_editor = function(type_name, key, name, so)
			return change({ place_of(type_name, key, function(one) return one.editor[name] ~= nil end) }, function(all) for _, one in ipairs(all) do one.editor[name] = so end end)
		end, for_folders = function(key, what)
			local function said_by(one)
				--: is(one, Partial)
				if what == "sort" then return one.sort elseif what == "layout" then return one.layout end
				return one.filter
			end
			--: is_function(said_by, { Partial }, { Optional(Map(String, String)) })
			local now, places = look.seen("folder", key), { type_of("folder") } --: is(places, List(Place))
			for name, one in pairs(mine.things) do if said_by(one) then places[#places + 1] = thing(name) end end
			local value = what == "sort" and now.sort or what == "layout" and now.layout or now.filter
			return change(places, function(all)
				for i, one in ipairs(all) do
					local own = i == 1 and value or nil --: is(own, Optional(Map(String, String)))
					if what == "sort" then one.sort = own elseif what == "layout" then one.layout = own else one.filter = own end
				end
			end)
		end,
		-- after(at) -> the new address of what was moved, or nil.
		moved = function(after)
			local all, is_other = {}, false --: is(all, Map(String, Partial))
			for name, one in pairs(mine.things) do
				local now = after(name)
				is_other = is_other or now ~= nil
				all[now or name] = one
			end
			if not is_other then return end
			mine.things = all
			keep()
			show()
		end,
		-- As the computer has it again.
		reset = function()
			mine = layered.empty()
			keep()
			show()
		end, has_any = function() return mine.as ~= nil or next(mine.types) ~= nil or next(mine.things) ~= nil or next(layered.written_partial(mine.all)) ~= nil end }
end
--: is_function(M.new, { Options }, { Look })

return M
