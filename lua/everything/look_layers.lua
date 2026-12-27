-- What the table `appearance` of the settings means for a thing: its layers, put over each other. docs/settings.md has their order.
--
--   look_layers.new(first) -> Look. first: such a table with what is usual for a color scheme or a type of file (everything.shipped)
--   Look:
--     set(tables): the person's own ones; what is in a later one counts more. own() -> the same
--     seen(type, key, least) -> everything.seen's Seen for a thing of that type at that path; nil: for things that don't belong to one. least: how opaque the window is at least; nil: as set
--     seen_in(type, key, least, states, is_paper) -> the same for a thing in a window. states: those the window is in, of declared_settings.STATES; the tables of each are put over all others, in that
--       order. is_paper: its view shows text that has to be read, unless the settings say (`stacking`); then a window that is over another one is more opaque
--     placed(names) -> what the person's tables say in that layer, such as { "by_type", "picture" }
--     holds(names) -> what counts for a setting there that isn't set, as data.description's; nil: that isn't known
--     is_dark(), scheme(): "dark", "light" or "system". by_desktop(is_dark), blurs(can), can_blur(): what the desktop says. redress(): something else that the looks depend on has changed
--   look_layers.choice_of(font) -> a text.font_choice
local changes = require("things.changes")
local choices = require("text.font_choice")
local declared = require("data.declared")
local declared_settings = require("everything.declared_settings")
local seens = require("everything.seen")

local M = {}

--: local Fields = declared.Fields
--: local Layer = declared_settings.Layer
--: Look = {
--:     set = Function({ List(Fields) }, {}),
--:     own = Function({}, { List(Fields) }),
--:     placed = Function({ List(String) }, { Layer }),
--:     holds = Function({ List(String) }, { Optional(String) }),
--:     seen = Function({ Optional(String), Optional(String), Optional(Number) }, { seens.Seen }),
--:     seen_in = Function({ Optional(String), Optional(String), Optional(Number), List(String), Boolean }, { seens.Seen }),
--:     scheme = Function({}, { String }),
--:     is_dark = Function({}, { Boolean }),
--:     blurs = Function({ Boolean }, {}),
--:     can_blur = Function({}, { Boolean }),
--:     by_desktop = Function({ Boolean }, {}),
--:     redress = Function({}, {}),
--: }

local function read(layers, names, said)
	--: is(layers, List(Fields)); is(names, List(String)); is(said, Optional(Map(String, String)))
	return declared.read(declared_settings.read_layer, layers, names, nil, said)
end
--: is_function(read, { List(Fields), List(String), Optional(Map(String, String)) }, { Layer })

function M.choice_of(font)
	--: is(font, declared_settings.Font)
	return { family = font.family.own, fallback = font.fallback_families.own, size = font.size_scale.own, weight = font.weight.own, features = font.opentype_features.value, axes = font.variation_axes.value }
end
--: is_function(M.choice_of, { declared_settings.Font }, { choices.Choice })

function M.new(first)
	--: is(first, Fields)
	local noted, own, known, held, is_blurred, wants_dark = changes.new(), {}, {}, {}, false, false
	--: is(own, List(Fields)); is(known, Map(String, seens.Seen)); is(held, Map(String, Map(String, String)))
	-- By what counts of what was asked: a state whose tables say nothing gives the same Seen as without it, so that nothing is drawn again when a window gets into it.
	local settled = {} --: is(settled, Map(String, seens.Seen))
	local function other()
		known, held, settled = {}, {}, {}
		noted:wrote("")
	end
	local function scheme()
		noted:read("")
		for i = #own, 1, -1 do
			local one = own[i] or {} --: is(one, Fields)
			local said = one.color_scheme
			if type(said) == "string" and (said == "dark" or said == "light" or said == "system") then return said end
		end
		return "system"
	end
	--: is_function(scheme, {}, { String })
	local function is_dark()
		local said = scheme()
		if said == "system" then return wants_dark end
		return said == "dark"
	end
	--: is_function(is_dark, {}, { Boolean })
	-- The layers of these tables that apply to a thing, the last one counting most. state: only what they say for windows in that state. out: they're added to these.
	local function stack(tables, shade, type_name, key, state, out)
		--: is(tables, List(Fields)); is(shade, Optional(String)); is(type_name, Optional(String)); is(key, Optional(String)); is(state, Optional(String)); is(out, List(Fields))
		local function add(table_, names)
			--: is(table_, Fields); is(names, List(String))
			if state then names[#names + 1] = state end
			local fields = declared.fields_at(table_, names)
			if next(fields) ~= nil then out[#out + 1] = fields end
		end
		for _, one in ipairs(tables) do
			add(one, { "default" })
			if shade then add(one, { shade }) end
			if type_name then add(one, { "by_type", type_name }) end
			if key then add(one, { "by_path", key }) end
		end
		return out
	end
	--: is_function(stack, { List(Fields), Optional(String), Optional(String), Optional(String), Optional(String), List(Fields) }, { List(Fields) })
	-- Only things with their own settings get their own look.
	local function seen(type_name, key, least, states, is_paper)
		--: is(type_name, Optional(String)); is(key, Optional(String)); is(least, Optional(Number)); is(states, List(String)); is(is_paper, Boolean)
		noted:read("")
		local own_key = nil --: is(own_key, Optional(String))
		for _, one in ipairs(own) do if key and next(declared.fields_at(one, { "by_path", key })) ~= nil then own_key = key end end
		local of = (type_name or "") .. "\0" .. (own_key or "")
		local at = of .. (least and "\0" .. least or "") .. (#states > 0 and "\0" .. table.concat(states, " ") or "") .. (is_paper and "\0paper" or "")
		local before = known[at]
		if before then return before end
		local shade, kind, tables = is_dark() and "dark" or "light", type_name or "interface", { first, unpack(own) }
		local layers, counted, is_over = stack(tables, shade, kind, own_key, nil, {}), {}, false --: is(counted, List(String))
		for _, state in ipairs(declared_settings.STATES) do
			local is_in = false
			for _, one in ipairs(states) do is_in = is_in or one == state end
			local count = #layers
			if is_in then stack(tables, shade, kind, own_key, state, layers) end
			if #layers > count then counted[#counted + 1] = state end
			is_over = is_over or is_in and state == "over_window"
		end
		local layer = read(layers, {}, nil)
		local needs, window = layer.stacking.needs_readable_background.value, layer.opacity.window.value
		if needs == nil then needs = is_paper end
		local gain = is_over and needs and layer.stacking.opacity_gain.value or 0
		if gain > 0 and window < 1 then least = math.max(least or 0, window + (1 - window) * gain) end
		local same = of .. "\0" .. (least or "") .. "\0" .. table.concat(counted, " ") .. (needs and "\0readable" or "")
		local new = settled[same]
		if not new then
			local is_opacity_set = read(stack(own, shade, kind, own_key, nil, {}), {}, nil).opacity.window.own ~= nil
			new = seens.new(layer, is_blurred, least, M.choice_of(layer.font), M.choice_of(layer.code_font), is_opacity_set, needs)
			settled[same] = new
		end
		known[at] = new
		return new
	end
	--: is_function(seen, { Optional(String), Optional(String), Optional(Number), List(String), Boolean }, { seens.Seen })
	local NO_STATES = {} --: is(NO_STATES, List(String))
	return { seen_in = seen, set = function(tables)
		own = tables
		other()
	end, own = function()
		noted:read("")
		return own
	end, seen = function(type_name, key, least) return seen(type_name, key, least, NO_STATES, false) end, scheme = scheme, is_dark = is_dark, placed = function(names)
		noted:read("")
		local layers, at = {}, { "appearance" } --: is(layers, List(Fields)); is(at, List(String))
		for _, one in ipairs(own) do
			local fields = declared.fields_at(one, names)
			if next(fields) ~= nil then layers[#layers + 1] = fields end
		end
		for _, name in ipairs(names) do at[#at + 1] = name end
		return read(layers, at, nil)
	end, holds = function(names)
		local which, name = names[2] or "", names[3]
		local is_shade, is_named = which == "light" or which == "dark", which == "by_type" or which == "by_path"
		if not (which == "default" or is_shade or is_named and name) then return nil end
		local at = { "appearance", which } --: is(at, List(String))
		if is_named and name then at[3] = name end
		local path = declared.path(at)
		local said = held[path]
		if not said then
			said = {}
			local shade = nil --: is(shade, Optional(String))
			if is_shade then shade = which elseif is_named then shade = is_dark() and "dark" or "light" end
			read(stack({ first, unpack(own) }, shade, which == "by_type" and name or nil, which == "by_path" and name or nil, nil, {}), at, said)
			held[path] = said
		end
		return said[declared.path(names)]
	end, blurs = function(whether)
		if whether == is_blurred then return end
		is_blurred = whether
		other()
	end, can_blur = function() return is_blurred end, redress = other, by_desktop = function(whether)
		if whether == wants_dark then return end
		wants_dark = whether
		other()
	end }
end
--: is_function(M.new, { Fields }, { Look })

return M
