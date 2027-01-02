-- What people change of the appearance with actions, and how that is undone. It's the same for the settings of the program (pdog.appearance) and for those that a browser keeps (browser_client.browser_appearance).
--
--   look_changes.new({ look, again, fields, write }) -> Changing
--     look: pdog.appearance_layers' Look. again(): the settings may have changed. fields(): the settings that are changed, as they are now. write(changes) -> why they can't be, or nil
--   Changing:
--     by(which): "dark", "light", or nil for the desktop's. said(): what is set, or nil
--     change(key, f) -> a Step, or nil and why. f(layer) -> data.declared's Changes, made with the settings of the thing's own layer. change_all(f): the same for everything
--     clearer(type, key, by): changes the transparency of windows for that type of thing, for everything without its own opacity
--     set_editor(type, key, f): f(settings) -> whether a layer of text_editor has the setting, and the Change of it. It's changed in the most specific layer that has it, or for everything
--     for_type(type, key), for_all(key): applies the settings of this thing to its type, or to everything
--     arrange(key, kind, arranged): sets the sort, filter and layout of this list, those that aren't nil. kind: the id of its kind (pdog.list_types), which is also the type that its look is asked by
--     arrange_all(key, kind, what): what "sort", "filter" or "layout" says for this list applies to all lists of its kind, replacing their own settings
--     usual(key): removes the thing's own settings. has_own(key). moved(f) -> why not, or nil. f(address) -> its new address, or nil
--     again_from(kept) -> the Step
--   Step: a change that was made. back(), forth(): undo and redo; they return why it isn't possible, or nil. kept(text): serializes it, with a label
local arranging = require("pdog.list_sorting")
local declared = require("data.declared")
local declared_settings = require("pdog.settings_schema")
local json = require("web.json")
local look_layers = require("pdog.appearance_layers")
local values = require("web.json_validation")

local M = {}

--: local Json = json.Json
--: local Change = declared.Change
--: local Fields = declared.Fields
--: local Layer = declared_settings.Layer
--: Options = { appearance_layers = look_layers.AppearanceLayers, refresh_settings = Function({}, {}), fields = Function({}, { Fields }), write = Function({ List(Change) }, { Optional(String) }) }
--: is_data_type(Options)
--: Step = { back = Function({}, { Optional(String) }), forth = Function({}, { Optional(String) }), kept = Function({ String }, { Json }) }
--: Part = { names = List(String), before = Optional(Json), after = Optional(Json) }
--: AppearanceEditor = {
--:     by = Function({ Optional(String) }, { Optional(Step), String }),
--:     said = Function({}, { Optional(String) }),
--:     change = Function({ String, Function({ Layer }, { List(Change) }) }, { Optional(Step), String }),
--:     change_all = Function({ Function({ Layer }, { List(Change) }) }, { Optional(Step), String }),
--:     clearer = Function({ String, String, Number }, { Optional(Step), String }),
--:     set_editor = Function({ String, String, Function({ declared_settings.TextEditor }, { Boolean, Change }) }, { Optional(Step), String }),
--:     for_type = Function({ String, String }, { Optional(Step), String }),
--:     for_all = Function({ String }, { Optional(Step), String }),
--:     arrange = Function({ String, String, arranging.Arranged }, { Optional(Step), String }),
--:     arrange_all = Function({ String, String, OneOf("sort", "filter", "layout") }, { Optional(Step), String }),
--:     usual = Function({ String }, { Optional(Step), String }),
--:     has_own = Function({ String }, { Boolean }),
--:     update_moved_addresses = Function({ Function({ String }, { Optional(String) }) }, { Optional(String) }),
--:     again_from = Function({ Json }, { Optional(Step) }),
--: }

local RULES = declared.rules(declared_settings.read_layer)
local APPEARANCE = declared_settings.NONE.appearance

local function object(fields)
	--: is(fields, Fields)
	--: returns(Json)
	return { discriminator = "object", fields = fields }
end

local function begins(names, with)
	--: is(names, List(String)); is(with, List(String))
	--: returns(Boolean)
	for i, one in ipairs(with) do if names[i] ~= one then return false end end
	return true
end

-- What is undone and done again: whole tables where they weren't there before or are gone afterwards, so that no empty ones are left behind.
local function parts_of(before, after, all)
	--: is(before, Fields); is(after, Fields); is(all, List(Change))
	--: returns(List(Part))
	local out = {} --: is(out, List(Part))
	for _, one in ipairs(all) do
		local names = {} --: is(names, List(String))
		for _, name in ipairs(one.names) do
			names[#names + 1] = name
			if (declared.find_value(before, names) == nil) ~= (declared.find_value(after, names) == nil) then break end
		end
		local is_in = false
		for _, other in ipairs(out) do is_in = is_in or begins(names, other.names) end
		if not is_in then out[#out + 1] = { names = names, before = declared.find_value(before, names), after = declared.find_value(after, names) } end
	end
	return out
end

local function words(text)
	--: is(text, String)
	--: returns(List(String))
	local out = {} --: is(out, List(String))
	for word in text:gmatch("%S+") do out[#out + 1] = word end
	return out
end

-- The Changes that say `own` (as pdog.list_sorting has it) in a layer's table for lists of this kind. below: the filter that the layers under this one say; nil: nobody knows.
-- A filter is said whole, as each line counts by itself over the layers below: a line that is off is taken away where nothing below says it, and said as empty where something does or may.
local function arranged(layer, kind, own, below)
	--: is(layer, Layer); is(kind, String); is(own, arranging.Arranged); is(below, Optional(Map(String, String)))
	--: returns(List(Change))
	local out, to, sort, filter, layout = {}, layer.lists[kind], own.sort, own.filter, own.layout --: is(out, List(Change))
	if not to then return out end
	local function add(change)
		--: is(change, Change)
		--: returns()
		out[#out + 1] = change
	end
	if sort then
		local position = to.folder_position --: is(position, Optional(declared.Setting(String)))
		if sort.by then add(to.sort_by.create_change(sort.by)) end
		if sort.direction then add(to.direction.create_change(sort.direction)) end
		if sort.names then add(to.name_order.create_change(sort.names)) end
		if sort.folders and position then add(position.create_change(sort.folders)) end
	end
	if filter then
		local text, groups = filter.text or "", {} --: is(groups, List(String))
		add(to.filter_words.create_change((text ~= "" or not below or below.text ~= nil) and text or nil))
		for id in pairs(to.filters) do groups[#groups + 1] = id end
		table.sort(groups)
		for _, id in ipairs(groups) do
			local one, chosen = to.filters[id], filter[id] or ""
			if one then add(one.create_change((chosen ~= "" or not below or below[id] ~= nil) and words(chosen) or nil)) end
		end
	end
	if layout then
		local tiles, list = layout.tiles, layout.list
		if layout.as then add(to.view.create_change(layout.as)) end
		if tiles then add(to.tile_details.create_change(words(tiles))) end
		if list then add(to.columns.create_change(words(list))) end
		if layout.preview then add(to.side_preview.create_change(layout.preview == "true")) end
		local wide_text = layout.preview_wide
		local wide = wide_text and json.parse(wide_text)
		if type(wide) == "number" then add(to.side_preview_width_pixels.create_change(wide)) end
	end
	return out
end

-- The Changes that take away the lines of one table for lists that say its sort, filter or layout.
local function unsaid(to, what)
	--: is(to, declared_settings.ListSettings); is(what, OneOf("sort", "filter", "layout"))
	--: returns(List(Change))
	local position = to.folder_position --: is(position, Optional(declared.Setting(String)))
	if what == "sort" then
		local out = { to.sort_by.create_change(nil), to.direction.create_change(nil), to.name_order.create_change(nil) } --: is(out, List(Change))
		if position then out[#out + 1] = position.create_change(nil) end
		return out
	elseif what == "layout" then return { to.view.create_change(nil), to.columns.create_change(nil), to.tile_details.create_change(nil), to.side_preview.create_change(nil), to.side_preview_width_pixels.create_change(nil) } end
	local out = { to.filter_words.create_change(nil) } --: is(out, List(Change))
	for _, one in pairs(to.filters) do out[#out + 1] = one.create_change(nil) end
	return out
end

-- Changes to the lines of one table, without those that take away what isn't there. If the others leave the table without lines, the table goes instead, and the one around it
-- (`lists`) if it has nothing else: an empty table would still count as a setting of the place.
local function tidied(fields, all)
	--: is(fields, Fields); is(all, List(Change))
	--: returns(List(Change))
	local first, out, at, around = all[1], {}, {}, {} --: is(out, List(Change)); is(at, List(String)); is(around, List(String))
	if not first then return out end
	for i = 1, #first.names - 1 do at[i] = first.names[i] or "" end
	for i = 1, #at - 1 do around[i] = at[i] or "" end
	for _, one in ipairs(all) do if one.value ~= nil or declared.find_value(fields, one.names) ~= nil then out[#out + 1] = one end end
	if declared.find_value(fields, at) == nil or next(declared.fields_at(declared.apply_changes(fields, out), at)) ~= nil then return out end
	local has_others = false
	for name in pairs(declared.fields_at(fields, around)) do has_others = has_others or name ~= at[#at] end
	return { { names = has_others and at or around, value = nil } }
end

function M.new(o)
	--: is(o, Options)
	--: returns(AppearanceEditor)
	local look = o.appearance_layers
	-- The layers of the settings that are changed, which aren't all that `look` has.
	local function mine()
		--: returns(declared_settings.Appearance)
		local all = declared.read(declared_settings.read, { o.fields() }, {}, nil, nil) --: is(all, declared_settings.Settings)
		return all.appearance
	end
	local function stepped(parts)
		--: is(parts, List(Part))
		--: returns(Step)
		local function set(is_after)
			--: is(is_after, Boolean)
			--: returns(Optional(String))
			local all = {} --: is(all, List(Change))
			for i, one in ipairs(parts) do
				local value = one.before
				if is_after then value = one.after end
				all[i] = { names = one.names, value = value }
			end
			return o.write(all)
		end
		return { back = function() return set(false) end, forth = function() return set(true) end, kept = function(text)
			--: is(text, String)
			local items = {} --: is(items, List(Json))
			for i, one in ipairs(parts) do
				local names, fields = {}, {} --: is(names, List(Json)); is(fields, Fields)
				for j, name in ipairs(one.names) do names[j] = name end
				fields.names, fields.before, fields.after = { discriminator = "list", items = names }, one.before, one.after
				items[i] = object(fields)
			end
			return object({ is = "settings", text = text, parts = { discriminator = "list", items = items } })
		end }
	end
	local function step(all)
		--: is(all, List(Change))
		--: returns(Optional(Step), String)
		o.refresh_settings()
		local before = o.fields()
		local new = stepped(parts_of(before, declared.apply_changes(before, all), all))
		local why = new.forth()
		if why then return nil, why end
		return new, ""
	end

	local function given_on(key, names)
		--: is(key, String); is(names, List(String))
		--: returns(Optional(Step), String)
		local fields, own = o.fields(), APPEARANCE.by_path.create_remove_change(key)
		local before = declared.fields_at(fields, names)
		local all = {} --: is(all, List(Change))
		for _, one in ipairs(declared.differences(before, declared.merge_layers(before, declared.fields_at(fields, own.names), RULES))) do
			local at = { unpack(names) } --: is(at, List(String))
			for _, name in ipairs(one.names) do at[#at + 1] = name end
			all[#all + 1] = { names = at, value = one.value }
		end
		all[#all + 1] = own
		return step(all)
	end
	-- The most specific layer that says this in any of the tables, as it is in the one that is changed; or else the one for everything.
	local function where(type_name, key, says)
		--: is(type_name, String); is(key, String); is(says, Function({ Layer }, { Boolean }))
		--: returns(Layer)
		local own = mine()
		if says(look.placed({ "by_path", key })) then return own.by_path.get_table(key) end
		if says(look.placed({ "by_type", type_name })) then return own.by_type.get_table(type_name) end
		return own.default
	end

	return { by = function(which)
		local to = APPEARANCE.color_scheme
		-- Where another table says it, it has to be said here that it's as the system has it.
		return step({ to.create_change(which or #look.own() > 1 and "system" or nil) })
	end, said = function()
		local scheme = look.scheme()
		return scheme ~= "system" and scheme or nil
	end, change = function(key, f) return step(f(mine().by_path.get_table(key))) end, change_all = function(f) return step(f(mine().default)) end,
		clearer = function(type_name, key, by)
			local before = look.get_theme(type_name, key).window
			local after = math.floor(math.max(0, math.min(1, before - by)) * 100 + 0.5) / 100
			if math.abs(after - before) < 0.005 then return nil, by > 0 and "The window is already fully transparent." or "The window is already opaque." end
			local to = where(type_name, key, function(layer) return layer.opacity.window.explicit_value ~= nil end).opacity
			return step({ to.window.create_change(after), to.search_window.create_change(after), to.menu.create_change(after) })
		end, set_editor = function(type_name, key, f)
			local _, change = f(where(type_name, key, function(layer) return (f(layer.text_editor)) end).text_editor)
			return step({ change })
		end, for_type = function(type_name, key) return given_on(key, APPEARANCE.by_type.create_remove_change(type_name).names) end, for_all = function(key) return given_on(key, { "appearance", "default" }) end,
		arrange = function(key, kind, own)
			o.refresh_settings()
			local below = look.get_theme(kind, nil).lists[kind]
			return step(tidied(o.fields(), arranged(mine().by_path.get_table(key), kind, own, below and below.filter)))
		end, arrange_all = function(key, kind, what)
			o.refresh_settings()
			local now, own, fields, all = look.get_theme(kind, key).lists[kind], mine(), o.fields(), {} --: is(all, List(Change))
			if not now then return nil, "" end
			for _, name in ipairs(own.by_path.names) do
				local layer = own.by_path.get_table(name) --: is(layer, Layer)
				local there = layer.lists[kind]
				for _, one in ipairs(there and tidied(fields, unsaid(there, what)) or {}) do all[#all + 1] = one end
			end
			local new = { sort = nil, filter = nil, layout = nil } --: is(new, arranging.Arranged)
			if what == "sort" then new.sort = now.sort elseif what == "layout" then new.layout = now.layout else new.filter = now.filter end
			for _, one in ipairs(arranged(own.by_type.get_table(kind), kind, new, nil)) do all[#all + 1] = one end
			return step(all)
		end, usual = function(key) return step({ APPEARANCE.by_path.create_remove_change(key) }) end, has_own = function(key) return next(declared.fields_at(o.fields(), APPEARANCE.by_path.create_remove_change(key).names)) ~= nil end, update_moved_addresses = function(after)
			local fields, all = o.fields(), {} --: is(all, List(Change))
			for _, path in ipairs(mine().by_path.names) do
				local now, from = after(path), APPEARANCE.by_path.create_remove_change(path)
				if now and now ~= path then
					all[#all + 1] = from
					all[#all + 1] = { names = APPEARANCE.by_path.create_remove_change(now).names, value = declared.find_value(fields, from.names) }
				end
			end
			if #all == 0 then return nil end
			return o.write(all)
		end, again_from = function(kept)
			local worked, value = pcall(function()
				local f = values.expect_fields(kept)
				if values.expect_text(f.is) ~= "settings" then return nil end
				local parts = {} --: is(parts, List(Part))
				for i, one in ipairs(values.expect_items(f.parts)) do
					local p, names = values.expect_fields(one), {} --: is(names, List(String))
					for j, name in ipairs(values.expect_items(p.names)) do names[j] = values.expect_text(name) end
					parts[i] = { names = names, before = p.before, after = p.after }
				end
				return stepped(parts)
			end)
			return worked and value or nil
		end }
end

return M
