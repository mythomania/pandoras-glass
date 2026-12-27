-- The layers of appearance settings, each overriding the previous ones, and the resulting look for each thing (everything.seen).
--
--   layers.read(fields, faults) -> Layers. fields: those of settings.toml (docs/settings.md), or a part of them. Invalid values are added to faults and ignored. layers.read_partial(value, where, faults): reads a single Partial
--   layers.written(layers), layers.written_partial(partial) -> the fields that read back as these. layers.value_of(partial, setting) -> the value of an everything.look_settings' Setting, or nil
--   layers.none(), layers.empty(): without any settings. layers.lay(under, over): merges two. layers.TOGETHER: the parts of `opacity` that are changed together
--   layers.new(first) -> Look. first: a Layers with a value for everything
--     set(layers), own(): the user's layers. blurs(whether), by_desktop(is_dark): the desktop's capabilities and theme. redress(): something else that the looks depend on has changed, such as the setting `still`. is_dark() -> whether the dark colors are used
--     seen(type, key) -> everything.seen's Seen for a thing of that type at that path; nil: for things that don't belong to one. Whoever calls it while drawing is notified when it changes
--
-- A Partial has the settings of everything.look_settings, by the names that the program has for them; what isn't there isn't set. Those that aren't obvious:
--   opacity: marking: the marking menu, by default like menus, but at least 0.9. panel: what opens over a window's content, by default like the marking menu. small: items in a folder, by default like the window
--   backdrop: what is done to what lies behind a surface, by backdrop.effects.SURFACES. docs/backdrop.md. blur: true: a usual blur for windows, search and menus, false: nothing; `backdrop` beside it counts more. Default for both: windows are blurred if the desktop can, unless letters have no background
--   sort, filter, layout: as everything.arranging has them. An empty one says something: no filter, where the type has one
-- What doesn't belong to a thing, such as search and menus, has the type "interface".
local changes = require("things.changes")
local choices = require("text.font_choice")
local effects = require("backdrop.effects")
local json = require("web.json")
local kinds = require("backdrop.kind")
local look_settings = require("everything.look_settings")
local looks = require("ui.looks")
local schema_settings = require("data.schema_settings")
local web_rules = require("everything.web_rules")
local notations = require("colors.notation")
local seens = require("everything.seen")

local M = {}

-- The most that preview_drops_mb can be: this much is held in memory while something is dragged.
local MOST_PREVIEW_MB = 512
-- The least and the most that each of model_limits can be.
local MODEL_LIMITS = { max_reader_memory_mebibytes = { 16, 16384 }, max_read_seconds = { 1, 3600 }, max_geometry_mebibytes = { 1, 16384 }, max_draw_seconds_per_frame = { 1, 600 }, max_texture_size_pixels = { 1, 8192 }, max_texture_memory_mebibytes = { 1, 16384 },
	max_web_page_geometry_mebibytes = { 1, 16384 }, max_web_page_texture_memory_mebibytes = { 1, 16384 } } --: is(MODEL_LIMITS, Map(String, List(Number)))

-- What these were called before they got the usual terms.
local LIMITS_BEFORE = { memory_mb = "max_reader_memory_mebibytes", read_seconds = "max_read_seconds", geometry_mb = "max_geometry_mebibytes", draw_seconds = "max_draw_seconds_per_frame", texture_side = "max_texture_size_pixels", textures_mb = "max_texture_memory_mebibytes" } --: is(LIMITS_BEFORE, Map(String, String))
M.LIMITS_BEFORE = LIMITS_BEFORE

--: local Json = json.Json
-- model: open_at_first_file_camera is 1 or 0 here.
-- backdrop: by surface
-- edges: of a nine-patch, "picture" and "background"
--: Partial = { colors = Map(String, Number), opacity = Map(String, Number), contrast = Map(String, Number), sizes = Map(String, Number), behind = Optional(String), picture = Map(String, String), background = Map(String, String), edges = Map(String, List(Number)), backdrop = Map(String, List(kinds.Effect)), blur = Optional(Boolean), through = Optional(Boolean), sort = Optional(Map(String, String)), filter = Optional(Map(String, String)), layout = Optional(Map(String, String)), help = Map(String, Boolean), font = Optional(choices.Choice), code_font = Optional(choices.Choice), editor = Map(String, Boolean), controls = Map(String, Boolean), crop = Map(String, Number), model = Map(String, Number) }
--: Layers = { views = Map(String, String), schemas = schema_settings.Settings, web_access = web_rules.Settings, graphics_card = Optional(String), color_notation = Optional(String), preview_drops_mb = Optional(Number), jpeg_quality = Optional(Number), model_limits = Optional(Map(String, Number)), as = Optional(String), all = Partial, light = Partial, dark = Partial, types = Map(String, Partial), things = Map(String, Partial) }
--: Look = { set = Function({ Layers }, {}), own = Function({}, { Layers }), seen = Function({ Optional(String), Optional(String), Optional(Number) }, { seens.Seen }), is_dark = Function({}, { Boolean }), blurs = Function({ Boolean }, {}), can_blur = Function({}, { Boolean }), by_desktop = Function({ Boolean }, {}), redress = Function({}, {}) }

-- The parts that a single opacity value applies to.
local TOGETHER = { "window", "finder", "menu" } --: is(TOGETHER, List(String))
M.TOGETHER = TOGETHER

local function none() return { colors = {}, opacity = {}, contrast = {}, sizes = {}, behind = nil, backdrop = {}, blur = nil, through = nil, sort = nil, filter = nil, layout = nil, help = {}, font = nil, code_font = nil, editor = {}, controls = {}, crop = {}, picture = {}, background = {}, edges = {}, model = {} } end
--: is_function(none, {}, { Partial })
M.none = none

--: local Setting = look_settings.Setting
local function object(fields)
	--: is(fields, Map(String, Json))
	return { is = "object", fields = fields }
end
--: is_function(object, { Map(String, Json) }, { Json })

local function numbers_in(one, into)
	--: is(one, Partial); is(into, String)
	if into == "colors" then return one.colors elseif into == "opacity" then return one.opacity elseif into == "contrast" then return one.contrast elseif into == "sizes" then return one.sizes elseif into == "crop" then return one.crop elseif into == "model" then return one.model end
	return nil
end
--: is_function(numbers_in, { Partial, String }, { Optional(Map(String, Number)) })
local function switches_in(one, into)
	--: is(one, Partial); is(into, String)
	if into == "help" then return one.help elseif into == "editor" then return one.editor elseif into == "controls" then return one.controls end
	return nil
end
--: is_function(switches_in, { Partial, String }, { Optional(Map(String, Boolean)) })
local function texts_in(one, into)
	--: is(one, Partial); is(into, String)
	if into == "sort" then return one.sort elseif into == "filter" then return one.filter elseif into == "layout" then return one.layout elseif into == "picture" then return one.picture elseif into == "background" then return one.background end
	return nil
end
--: is_function(texts_in, { Partial, String }, { Optional(Map(String, String)) })

local function value_of(one, setting)
	--: is(one, Partial); is(setting, Setting)
	local into, key, kind = setting.into, setting.key, setting.kind
	if into == "behind" then return one.behind elseif into == "blur" then return one.blur elseif into == "through" then return one.through end
	if kind == "edges" then
		local edges, items = one.edges[key], {} --: is(items, List(Json))
		for i, edge in ipairs(edges or {}) do items[i] = edge end
		return edges and { is = "list", items = items } or nil
	end
	local switches = switches_in(one, into)
	if switches then return switches[key] end
	local numbers = numbers_in(one, into)
	if numbers then
		local number = numbers[key]
		if not number then return nil end
		if kind == "color" then return looks.hex(number % 2 ^ 24 + 0xff000000) elseif kind == "bit" then return number == 1 end
		return number
	end
	local texts = texts_in(one, into)
	local text = texts and texts[key]
	if text and kind == "switch" then return text == "true" elseif text and kind == "number" then return (json.read(text)) end
	if not text or kind ~= "words" then return text end
	local items = {} --: is(items, List(Json))
	for word in text:gmatch("%S+") do items[#items + 1] = word end
	return { is = "list", items = items }
end
--: is_function(value_of, { Partial, Setting }, { Optional(Json) })

-- nil, or what the value must be.
local function set(one, setting, value)
	--: is(one, Partial); is(setting, Setting); is(value, Json)
	local into, key, kind = setting.into, setting.key, setting.kind
	if kind == "switch" or kind == "bit" then
		if type(value) ~= "boolean" then return "true or false" end
		if into == "blur" then one.blur = value elseif into == "through" then one.through = value end
		local switches, numbers = switches_in(one, into), numbers_in(one, into)
		local texts = texts_in(one, into)
		if texts then texts[key] = tostring(value) elseif switches then switches[key] = value elseif numbers then numbers[key] = value and 1 or 0 end
		return nil
	end
	local numbers = numbers_in(one, into)
	if numbers and kind == "color" then
		local digits = type(value) == "string" and value:match("^#(%x%x%x%x%x%x)$")
		if not digits then return "a color such as #1d2127" end
		numbers[key] = looks.of_hex(digits)
		return nil
	elseif numbers then
		if type(value) ~= "number" or value < setting.least or value > setting.most or kind == "whole" and value % 1 ~= 0 then return ("a %snumber from %s to %s"):format(kind == "whole" and "whole " or "", setting.least, setting.most) end
		numbers[key] = value
		return nil
	end
	if kind == "edges" then
		local edges = {} --: is(edges, List(Number))
		local items = type(value) == "table" and value.is == "list" and value.items or nil
		for _, edge in ipairs(items or {}) do if type(edge) == "number" and edge >= 0 and edge <= look_settings.MOST_EDGE and edge % 1 == 0 then edges[#edges + 1] = edge end end
		if #edges ~= 4 or not items or #items ~= 4 then return "four whole numbers: top, right, bottom, left" end
		one.edges[key] = edges
		return nil
	end
	local text = "" --: is(text, String)
	if kind == "number" then
		if type(value) ~= "number" or value < setting.least or value > setting.most then return ("a number from %s to %s"):format(setting.least, setting.most) end
		text = tostring(value)
	elseif kind == "words" then
		if type(value) ~= "table" or value.is ~= "list" then return "a list of texts" end
		local all = {} --: is(all, List(String))
		for _, word in ipairs(value.items) do if type(word) == "string" and not word:find("%s") then all[#all + 1] = word else return "a list of texts" end end
		text = table.concat(all, " ")
	else
		if type(value) ~= "string" then return "a text" end
		local is_known = #setting.choices == 0
		for _, each in ipairs(setting.choices) do is_known = is_known or each == value end
		if not is_known then return "one of: " .. table.concat(setting.choices, ", ") end
		text = value
	end
	if into == "behind" then one.behind = text end
	local texts = texts_in(one, into)
	if texts then texts[key] = text end
	return nil
end
--: is_function(set, { Partial, Setting, Json }, { Optional(String) })

local function fields_of(value, where, faults)
	--: is(value, Json); is(where, String); is(faults, List(String))
	if type(value) == "table" and value.is == "object" then return value.fields end
	faults[#faults + 1] = where .. " must be a table"
	return {}
end
--: is_function(fields_of, { Json, String, List(String) }, { Map(String, Json) })

local function read_font(value, where, faults)
	--: is(value, Json); is(where, String); is(faults, List(String))
	local out, own, known = choices.none(), fields_of(value, where, faults), {} --: is(known, Set(String))
	for _, name in pairs(look_settings.FONT) do known[name] = true end
	local function wrong(name, what)
		--: is(name, String); is(what, String)
		faults[#faults + 1] = where .. "." .. name .. " must be " .. what
	end
	--: is_function(wrong, { String, String }, {})
	local function number(name, one, least, most)
		--: is(name, String); is(one, Optional(Json)); is(least, Number); is(most, Number)
		if type(one) == "number" and one >= least and one <= most then return one end
		if one ~= nil then wrong(name, "a number from " .. least .. " to " .. most) end
		return nil
	end
	--: is_function(number, { String, Optional(Json), Number, Number }, { Optional(Number) })
	-- Tags of OpenType: four characters each.
	local function tagged(name, least, most)
		--: is(name, String); is(least, Number); is(most, Number)
		local all, given = {}, own[name] --: is(all, Map(String, Number))
		if given == nil then return all end
		for tag, one in pairs(fields_of(given, where .. "." .. name, faults)) do
			if not tag:find("^[ -~][ -~][ -~][ -~]$") then faults[#faults + 1] = ("%s.%s: “%s” must have four letters"):format(where, name, tag)
			elseif type(one) == "boolean" and name == "opentype_features" then all[tag] = one and 1 or 0
			else all[tag] = number(name .. "." .. tag, one, least, most) end
		end
		return all
	end
	--: is_function(tagged, { String, Number, Number }, { Map(String, Number) })
	local family, fallback = own.family, own.fallback_families
	if type(family) == "string" and family ~= "" then out.family = family elseif family ~= nil then wrong("family", "the name of a font or the path of its file") end
	if type(fallback) == "table" and fallback.is == "list" then
		local all = {} --: is(all, List(String))
		for _, one in ipairs(fallback.items) do if type(one) == "string" and one ~= "" then all[#all + 1] = one else wrong("fallback_families", "a list of names or paths") end end
		out.fallback = all
	elseif fallback ~= nil then wrong("fallback_families", "a list of names or paths") end
	out.size, out.weight = number("size_scale", own.size_scale, 0.5, 4), number("weight", own.weight, 1, 1000)
	out.features, out.axes = tagged("opentype_features", 0, 65535), tagged("variation_axes", -32768, 32767)
	for name in pairs(own) do if not known[name] then
		local now = look_settings.now("font", name)
		faults[#faults + 1] = where .. "." .. name .. (now and " is now called " .. now or " is unknown")
	end end
	return not choices.is_none(out) and out or nil
end
--: is_function(read_font, { Json, String, List(String) }, { Optional(choices.Choice) })

-- Invalid values are added to faults and ignored.
local function read_partial(value, where, faults)
	--: is(value, Optional(Json)); is(where, String); is(faults, List(String))
	local out = none()
	if value == nil then return out end
	local function one_of(section, name, one)
		--: is(section, String); is(name, String); is(one, Json)
		local at, setting = where .. "." .. (section ~= "" and section .. "." or "") .. name, look_settings.of(section, name)
		if not setting then
			local now = look_settings.now(section, name)
			faults[#faults + 1] = at .. (now and " is now called " .. now or " is unknown")
			return
		end
		local must = set(out, setting, one)
		if must then faults[#faults + 1] = at .. " must be " .. must end
	end
	--: is_function(one_of, { String, String, Json }, {})
	local sections = {} --: is(sections, Set(String))
	for _, one in ipairs(look_settings.SECTIONS) do sections[one.name] = true end
	for name, one in pairs(fields_of(value, where, faults)) do
		if not sections[name] then
			one_of("", name, one)
			continue
		end
		local inside = where .. "." .. name
		if name == "font" then out.font = read_font(one, inside, faults)
		elseif name == "code_font" then out.code_font = read_font(one, inside, faults)
		elseif name == "backdrop_effects" then
			local own = fields_of(one, inside, faults)
			for surface, said in pairs(look_settings.SURFACES) do
				local list = own[said]
				if list ~= nil then out.backdrop[surface] = effects.read(list, function(why) faults[#faults + 1] = inside .. "." .. said .. ": " .. why end) end
			end
			for each in pairs(own) do
				local is_known, now = false, look_settings.now(name, each)
				for _, said in pairs(look_settings.SURFACES) do is_known = is_known or said == each end
				if not is_known then faults[#faults + 1] = inside .. "." .. each .. (now and " is now called " .. now or " is unknown") end
			end
		else
			if name == "folder_sort" then out.sort = {} elseif name == "folder_filter" then out.filter = {} elseif name == "folder_layout" then out.layout = {} end
			for key, each in pairs(fields_of(one, inside, faults)) do one_of(name, key, each) end
		end
	end
	return out
end
--: is_function(read_partial, { Optional(Json), String, List(String) }, { Partial })

local function written_font(one)
	--: is(one, Optional(choices.Choice))
	if not one then return nil end
	local fields, fallback = {}, one.fallback --: is(fields, Map(String, Json))
	fields.family, fields.size_scale, fields.weight = one.family, one.size, one.weight
	if fallback then
		local items = {} --: is(items, List(Json))
		for i, name in ipairs(fallback) do items[i] = name end
		fields.fallback_families = { is = "list", items = items }
	end
	for name, all in pairs({ opentype_features = one.features, variation_axes = one.axes }) do
		local own = {} --: is(own, Map(String, Json))
		for tag, value in pairs(all) do own[tag] = value end
		if next(own) then fields[name] = object(own) end
	end
	return object(fields)
end
--: is_function(written_font, { Optional(choices.Choice) }, { Optional(Json) })

local function written_partial(one)
	--: is(one, Partial)
	local fields, sections = {}, {} --: is(fields, Map(String, Json)); is(sections, Map(String, Map(String, Json)))
	-- An empty one says something here.
	if one.sort then sections.folder_sort = {} end
	if one.filter then sections.folder_filter = {} end
	if one.layout then sections.folder_layout = {} end
	for _, setting in ipairs(look_settings.all) do
		local value = value_of(one, setting)
		if value == nil then continue end
		if setting.section == "" then
			fields[setting.name] = value
			continue
		end
		local own = sections[setting.section] or {} --: is(own, Map(String, Json))
		own[setting.name], sections[setting.section] = value, own
	end
	for surface, list in pairs(one.backdrop) do
		local own, said = sections.backdrop_effects or {}, look_settings.SURFACES[surface] --: is(own, Map(String, Json))
		if said then own[said], sections.backdrop_effects = effects.write(list), own end
	end
	for name, own in pairs(sections) do fields[name] = object(own) end
	fields.font, fields.code_font = written_font(one.font), written_font(one.code_font)
	return fields
end
--: is_function(written_partial, { Partial }, { Map(String, Json) })

-- The other settings of the file aren't read here, and aren't known here either.
local function read_layers(fields, faults)
	--: is(fields, Map(String, Json)); is(faults, List(String))
	local function wrong(what)
		--: is(what, String)
		faults[#faults + 1] = what
	end
	--: is_function(wrong, { String }, {})
	local function inside(from, name, where)
		--: is(from, Map(String, Json)); is(name, String); is(where, String)
		local one = from[name]
		return one ~= nil and fields_of(one, where .. name, faults) or {}
	end
	--: is_function(inside, { Map(String, Json), String, String }, { Map(String, Json) })
	local function only(from, where, known, before)
		--: is(from, Map(String, Json)); is(where, String); is(known, Set(String)); is(before, Map(String, String))
		for name in pairs(from) do
			local now = before[name]
			if not known[name] then wrong(where .. name .. (now and " is now called " .. now or " is unknown")) end
		end
	end
	--: is_function(only, { Map(String, Json), String, Set(String), Map(String, String) }, {})
	local look = inside(fields, "appearance", "")
	only(look, "appearance.", { color_scheme = true, default = true, light = true, dark = true, by_type = true, by_path = true }, { as = "color_scheme", all = "default", types = "by_type", things = "by_path" })
	local out = { views = {}, web_access = web_rules.none(), schemas = schema_settings.none(), graphics_card = nil, color_notation = nil, as = nil, all = read_partial(look.default, "appearance.default", faults), light = read_partial(look.light, "appearance.light", faults), dark = read_partial(look.dark, "appearance.dark", faults), types = {}, things = {} } --: is(out, Layers)
	for name, one in pairs(inside(look, "by_type", "appearance.")) do out.types[name] = read_partial(one, "appearance.by_type." .. name, faults) end
	for path, one in pairs(inside(look, "by_path", "appearance.")) do out.things[path] = read_partial(one, "appearance.by_path.\"" .. path .. "\"", faults) end
	local as = look.color_scheme
	if type(as) == "string" and (as == "dark" or as == "light") then out.as = as elseif as ~= nil then wrong("appearance.color_scheme must be \"dark\" or \"light\"") end
	for name, one in pairs(inside(fields, "default_view", "")) do
		local usual = (name == "csv" or name == "tsv") and "table" or name == "markdown" and "formatted" or "tree"
		if type(one) == "string" and (one == usual or one == "text") then out.views[name] = one else wrong(("default_view.%s must be \"%s\" or \"text\""):format(name, usual)) end
	end
	local at = "json_schemas."
	local given = inside(fields, "json_schemas", "")
	only(given, at, { enabled = true, enabled_by_format = true, by_file_name = true }, { on = "enabled", formats = "enabled_by_format", files = "by_file_name", sites = "web_access.allow", allowed_hosts = "web_access.allow" })
	local is_on = given.enabled
	if type(is_on) == "boolean" then out.schemas.is_on = is_on elseif is_on ~= nil then wrong(at .. "enabled must be true or false") end
	for key, so in pairs(inside(given, "enabled_by_format", at)) do
		if type(so) ~= "boolean" then wrong(("%senabled_by_format.%s must be true or false"):format(at, key)) else out.schemas.off[key] = not so or nil end
	end
	local web = inside(fields, "web_access", "")
	only(web, "web_access.", { allow = true, block = true }, {})
	out.web_access.allow = web_rules.read_rules(web.allow, function(why) wrong("web_access.allow: " .. why) end)
	out.web_access.block = web_rules.read_rules(web.block, function(why) wrong("web_access.block: " .. why) end)
	for pattern, address in pairs(inside(given, "by_file_name", at)) do
		if type(address) == "string" then out.schemas.files[#out.schemas.files + 1] = { pattern = pattern, address = address } else wrong(("%sby_file_name.\"%s\" must be an address, a path or \"none\""):format(at, pattern)) end
	end
	table.sort(out.schemas.files, function(a, b) return a.pattern < b.pattern end)
	local card = fields.graphics_card
	if type(card) == "string" and (card == "none" or card == "auto" or card:find("^%x%x%x%x:%x%x%x%x$")) then out.graphics_card = card elseif card ~= nil then wrong("graphics_card must be \"none\", \"auto\" or a PCI ID such as \"1002:744c\"") end
	local notation = fields.color_notation
	if type(notation) == "string" and notations.by_id(notation).id == notation then out.color_notation = notation elseif notation ~= nil then
		local ids = {} --: is(ids, List(String))
		for i, one in ipairs(notations.all) do ids[i] = one.id end
		wrong("color_notation must be one of: " .. table.concat(ids, ", "))
	end
	local limits = {} --: is(limits, Map(String, Number))
	for key, one in pairs(inside(fields, "model_limits", "")) do
		local size, now = MODEL_LIMITS[key], LIMITS_BEFORE[key]
		local least, largest = size and size[1] or 0, size and size[2] or 0
		if not size then wrong("model_limits." .. key .. (now and " is now called " .. now or " is unknown"))
		elseif type(one) == "number" and one >= least and one <= largest then limits[key] = one
		else wrong(("model_limits.%s must be a number from %d to %d"):format(key, least, largest)) end
	end
	if next(limits) then out.model_limits = limits end
	local most, quality = fields.max_drag_preview_megabytes, fields.edited_jpeg_quality
	if type(most) == "number" and most >= 0 and most <= MOST_PREVIEW_MB then out.preview_drops_mb = most elseif most ~= nil then wrong("max_drag_preview_megabytes must be between 0 and " .. MOST_PREVIEW_MB) end
	if type(quality) == "number" and quality >= 1 and quality <= 100 and quality % 1 == 0 then out.jpeg_quality = quality elseif quality ~= nil then wrong("edited_jpeg_quality must be a whole number from 1 to 100") end
	table.sort(faults)
	return out
end
--: is_function(read_layers, { Map(String, Json), List(String) }, { Layers })

function M.written(layers)
	--: is(layers, Layers)
	local fields, look = {}, {} --: is(fields, Map(String, Json)); is(look, Map(String, Json))
	-- What is empty isn't there, nor what would only have that in it.
	local function put(into, name, own)
		--: is(into, Map(String, Json)); is(name, String); is(own, Map(String, Json))
		if next(own) then into[name] = object(own) end
	end
	--: is_function(put, { Map(String, Json), String, Map(String, Json) }, {})
	local function each(all)
		--: is(all, Map(String, Partial))
		local out = {} --: is(out, Map(String, Json))
		for key, one in pairs(all) do put(out, key, written_partial(one)) end
		return out
	end
	--: is_function(each, { Map(String, Partial) }, { Map(String, Json) })
	look.color_scheme = layers.as
	put(look, "default", written_partial(layers.all))
	put(look, "light", written_partial(layers.light))
	put(look, "dark", written_partial(layers.dark))
	put(look, "by_type", each(layers.types))
	put(look, "by_path", each(layers.things))
	put(fields, "appearance", look)
	local views, limits = {}, {} --: is(views, Map(String, Json)); is(limits, Map(String, Json))
	for name, one in pairs(layers.views) do views[name] = one end
	for key, number in pairs(layers.model_limits or {}) do limits[key] = number end
	local own, formats, files, schemas, web = layers.schemas, {}, {}, {}, {} --: is(formats, Map(String, Json)); is(files, Map(String, Json)); is(schemas, Map(String, Json)); is(web, Map(String, Json))
	for name in pairs(own.off) do formats[name] = false end
	for _, one in ipairs(own.files) do files[one.pattern] = one.address end
	if #layers.web_access.allow > 0 then web.allow = web_rules.rules_json(layers.web_access.allow) end
	if #layers.web_access.block > 0 then web.block = web_rules.rules_json(layers.web_access.block) end
	if not own.is_on then schemas.enabled = false end
	put(schemas, "enabled_by_format", formats)
	put(schemas, "by_file_name", files)
	put(fields, "default_view", views)
	put(fields, "json_schemas", schemas)
	put(fields, "web_access", web)
	put(fields, "model_limits", limits)
	fields.graphics_card, fields.color_notation, fields.max_drag_preview_megabytes, fields.edited_jpeg_quality = layers.graphics_card, layers.color_notation, layers.preview_drops_mb, layers.jpeg_quality
	return fields
end
--: is_function(M.written, { Layers }, { Map(String, Json) })

local function lay(under, over)
	--: is(under, Partial); is(over, Optional(Partial))
	if not over then return end
	for name, one in pairs(over.colors) do under.colors[name] = one end
	if over.opacity.window then under.opacity.small = nil end
	for name, one in pairs(over.opacity) do under.opacity[name] = one end
	for name, one in pairs(over.contrast) do under.contrast[name] = one end
	for name, one in pairs(over.sizes) do under.sizes[name] = one end
	for name, one in pairs(over.help) do under.help[name] = one end
	for name, one in pairs(over.editor) do under.editor[name] = one end
	for name, one in pairs(over.controls) do under.controls[name] = one end
	for name, one in pairs(over.crop) do under.crop[name] = one end
	for name, one in pairs(over.model) do under.model[name] = one end
	for name, one in pairs(over.picture) do under.picture[name] = one end
	for name, one in pairs(over.background) do under.background[name] = one end
	for name, one in pairs(over.edges) do under.edges[name] = one end
	under.behind = over.behind or under.behind
	-- Afterwards `backdrop` has what `blur` says as well.
	if over.blur ~= nil then
		local whole = over.blur and effects.usual() or {} --: is(whole, List(kinds.Effect))
		under.backdrop = { window = whole, finder = whole, menu = whole }
	end
	for name, one in pairs(over.backdrop) do under.backdrop[name] = one end
	if over.blur ~= nil then under.blur = over.blur end
	if over.through ~= nil then under.through = over.through end
	under.sort, under.filter, under.layout = over.sort or under.sort, over.filter or under.filter, over.layout or under.layout
	under.font, under.code_font = choices.over(under.font, over.font), choices.over(under.code_font, over.code_font)
end
--: is_function(lay, { Partial, Optional(Partial) }, {})

local function empty() return { views = {}, web_access = web_rules.none(), schemas = schema_settings.none(), graphics_card = nil, color_notation = nil, as = nil, all = none(), light = none(), dark = none(), types = {}, things = {} } end
--: is_function(empty, {}, { Layers })

M.empty, M.lay, M.read, M.read_partial, M.written_partial, M.value_of = empty, lay, read_layers, read_partial, written_partial, value_of

function M.new(first)
	--: is(first, Layers)
	local noted, own, known, is_blurred, wants_dark = changes.new(), empty(), {}, false, false
	--: is(own, Layers); is(known, Map(String, seens.Seen))
	local function other()
		known = {}
		noted:wrote("")
	end
	local function is_dark()
		noted:read("")
		local as = own.as or first.as
		if as then return as == "dark" end
		return wants_dark
	end
	--: is_function(is_dark, {}, { Boolean })
	-- Only things with their own settings get their own look.
	local function seen(type_name, key, least)
		--: is(type_name, Optional(String)); is(key, Optional(String)); is(least, Optional(Number))
		noted:read("")
		local at = (type_name or "") .. "\0" .. (key and own.things[key] and key or "") .. (least and "\0" .. least or "")
		local before = known[at]
		if before then return before end
		local all, shade = none(), is_dark()
		for _, layers in ipairs({ first, own }) do
			lay(all, layers.all)
			lay(all, shade and layers.dark or layers.light)
			lay(all, layers.types[type_name or "interface"])
			lay(all, layers.things[key or ""])
		end
		if least and (all.opacity.window or 1) < least then all.opacity.window = least end
		local path = all.background.path
		local background = path and path ~= "" and { file = path, mode = all.background.mode or "cover", scale = all.sizes.background_picture or 1, insets = all.edges.background } or nil --: is(background, Optional(seens.Background))
		local new = seens.new({ background = background, picture_mode = all.picture.mode or "fit", insets = all.edges.picture, colors = all.colors, opacity = all.opacity, contrast = all.contrast, sizes = all.sizes, behind = all.behind or "color", backdrop = all.backdrop, through = all.through == true, sort = all.sort or {}, filter = all.filter or {}, layout = all.layout or {}, help = all.help, font = all.font, code_font = all.code_font, editor = all.editor, controls = all.controls, crop = all.crop, model = all.model }, is_blurred)
		known[at] = new
		return new
	end
	--: is_function(seen, { Optional(String), Optional(String), Optional(Number) }, { seens.Seen })
	return { set = function(layers)
		own = layers
		other()
	end, own = function()
		noted:read("")
		return own
	end, seen = seen, is_dark = is_dark, blurs = function(whether)
		if whether == is_blurred then return end
		is_blurred = whether
		other()
	end, can_blur = function() return is_blurred end, redress = other, by_desktop = function(whether)
		if whether == wants_dark then return end
		wants_dark = whether
		other()
	end }
end
--: is_function(M.new, { Layers }, { Look })

return M
