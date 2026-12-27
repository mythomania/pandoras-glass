-- What people change of the appearance with actions, and how that is undone. It's the same for the settings of the program (everything.look) and for those that a browser keeps (in_page.look_here).
--
--   look_changes.new({ look, again, fields, write }) -> Changing
--     look: everything.look_layers' Look. again(): the settings may have changed. fields(): the settings that are changed, as they are now. write(changes) -> why they can't be, or nil
--   Changing:
--     by(which): "dark", "light", or nil for the desktop's. said(): what is set, or nil
--     change(key, f) -> a Step, or nil and why. f(layer) -> data.declared's Changes, made with the settings of the thing's own layer. change_all(f): the same for everything
--     clearer(type, key, by): changes the transparency of windows for that type of thing, for everything without its own opacity
--     set_editor(type, key, f): f(settings) -> whether a layer of text_editor has the setting, and the Change of it. It's changed in the most specific layer that has it, or for everything
--     for_type(type, key), for_all(key): applies the settings of this thing to its type, or to everything
--     for_folders(key, what): what "sort", "filter" or "layout" says for this folder applies to all folders, replacing their own settings. arrange(key, arranged): sets those that aren't nil for this one
--     usual(key): removes the thing's own settings. has_own(key). moved(f) -> why not, or nil. f(address) -> its new address, or nil
--     again_from(kept) -> the Step
--   Step: a change that was made. back(), forth(): undo and redo; they return why it isn't possible, or nil. kept(text): serializes it, with a label
local arranging = require("everything.arranging")
local declared = require("data.declared")
local declared_settings = require("everything.declared_settings")
local json = require("web.json")
local look_layers = require("everything.look_layers")
local values = require("web.values")

local M = {}

--: local Json = json.Json
--: local Change = declared.Change
--: local Fields = declared.Fields
--: local Layer = declared_settings.Layer
--: Options = { look = look_layers.Look, again = Function({}, {}), fields = Function({}, { Fields }), write = Function({ List(Change) }, { Optional(String) }) }
--: Step = { back = Function({}, { Optional(String) }), forth = Function({}, { Optional(String) }), kept = Function({ String }, { Json }) }
--: Part = { names = List(String), before = Optional(Json), after = Optional(Json) }
--: Changing = {
--:     by = Function({ Optional(String) }, { Optional(Step), String }),
--:     said = Function({}, { Optional(String) }),
--:     change = Function({ String, Function({ Layer }, { List(Change) }) }, { Optional(Step), String }),
--:     change_all = Function({ Function({ Layer }, { List(Change) }) }, { Optional(Step), String }),
--:     clearer = Function({ String, String, Number }, { Optional(Step), String }),
--:     set_editor = Function({ String, String, Function({ declared_settings.TextEditor }, { Boolean, Change }) }, { Optional(Step), String }),
--:     for_type = Function({ String, String }, { Optional(Step), String }),
--:     for_all = Function({ String }, { Optional(Step), String }),
--:     for_folders = Function({ String, OneOf("sort", "filter", "layout") }, { Optional(Step), String }),
--:     arrange = Function({ String, arranging.Arranged }, { Optional(Step), String }),
--:     usual = Function({ String }, { Optional(Step), String }),
--:     has_own = Function({ String }, { Boolean }),
--:     moved = Function({ Function({ String }, { Optional(String) }) }, { Optional(String) }),
--:     again_from = Function({ Json }, { Optional(Step) }),
--: }

local RULES = declared.rules(declared_settings.read_layer)
local APPEARANCE = declared_settings.NONE.appearance

local function object(fields)
	--: is(fields, Fields)
	return { is = "object", fields = fields }
end
--: is_function(object, { Fields }, { Json })

local function begins(names, with)
	--: is(names, List(String)); is(with, List(String))
	for i, one in ipairs(with) do if names[i] ~= one then return false end end
	return true
end
--: is_function(begins, { List(String), List(String) }, { Boolean })

-- What is undone and done again: whole tables where they weren't there before or are gone afterwards, so that no empty ones are left behind.
local function parts_of(before, after, all)
	--: is(before, Fields); is(after, Fields); is(all, List(Change))
	local out = {} --: is(out, List(Part))
	for _, one in ipairs(all) do
		local names = {} --: is(names, List(String))
		for _, name in ipairs(one.names) do
			names[#names + 1] = name
			if (declared.at(before, names) == nil) ~= (declared.at(after, names) == nil) then break end
		end
		local is_in = false
		for _, other in ipairs(out) do is_in = is_in or begins(names, other.names) end
		if not is_in then out[#out + 1] = { names = names, before = declared.at(before, names), after = declared.at(after, names) } end
	end
	return out
end
--: is_function(parts_of, { Fields, Fields, List(Change) }, { List(Part) })

local function words(text)
	--: is(text, String)
	local out = {} --: is(out, List(String))
	for word in text:gmatch("%S+") do out[#out + 1] = word end
	return out
end
--: is_function(words, { String }, { List(String) })

-- As everything.arranging has it.
local function arranged(layer, own)
	--: is(layer, Layer); is(own, arranging.Arranged)
	local out, sort, filter, layout = {}, own.sort, own.filter, own.layout --: is(out, List(Change))
	local function add(change)
		--: is(change, Change)
		out[#out + 1] = change
	end
	if sort then
		local to = layer.folder_sort
		add(to.table.to_empty)
		if sort.by then add(to.sort_by.to(sort.by)) end
		if sort.direction then add(to.direction.to(sort.direction)) end
		if sort.names then add(to.name_order.to(sort.names)) end
		if sort.folders then add(to.folder_position.to(sort.folders)) end
	end
	if filter then
		local to = layer.folder_filter
		add(to.table.to_empty)
		if filter.text then add(to.name_contains.to(filter.text)) end
		local kinds = filter.kinds
		if kinds then add(to.file_types.to(words(kinds))) end
		if filter.modified then add(to.date_modified.to(filter.modified)) end
		if filter.size then add(to.file_size.to(filter.size)) end
	end
	if layout then
		local to, tiles, list = layer.folder_layout, layout.tiles, layout.list
		add(to.table.to_empty)
		if layout.as then add(to.view.to(layout.as)) end
		if tiles then add(to.tile_details.to(words(tiles))) end
		if list then add(to.list_columns.to(words(list))) end
		if layout.preview then add(to.side_preview.to(layout.preview == "true")) end
		local wide_text = layout.preview_wide
		local wide = wide_text and json.read(wide_text)
		if type(wide) == "number" then add(to.side_preview_width_pixels.to(wide)) end
	end
	return out
end
--: is_function(arranged, { Layer, arranging.Arranged }, { List(Change) })

function M.new(o)
	--: is(o, Options)
	local look = o.look
	-- The layers of the settings that are changed, which aren't all that `look` has.
	local function mine()
		local all = declared.read(declared_settings.read, { o.fields() }, {}, nil, nil) --: is(all, declared_settings.Settings)
		return all.appearance
	end
	--: is_function(mine, {}, { declared_settings.Appearance })
	local function stepped(parts)
		--: is(parts, List(Part))
		local function set(is_after)
			--: is(is_after, Boolean)
			local all = {} --: is(all, List(Change))
			for i, one in ipairs(parts) do
				local value = one.before
				if is_after then value = one.after end
				all[i] = { names = one.names, value = value }
			end
			return o.write(all)
		end
		--: is_function(set, { Boolean }, { Optional(String) })
		return { back = function() return set(false) end, forth = function() return set(true) end, kept = function(text)
			--: is(text, String)
			local items = {} --: is(items, List(Json))
			for i, one in ipairs(parts) do
				local names, fields = {}, {} --: is(names, List(Json)); is(fields, Fields)
				for j, name in ipairs(one.names) do names[j] = name end
				fields.names, fields.before, fields.after = { is = "list", items = names }, one.before, one.after
				items[i] = object(fields)
			end
			return object({ is = "settings", text = text, parts = { is = "list", items = items } })
		end }
	end
	--: is_function(stepped, { List(Part) }, { Step })
	local function step(all)
		--: is(all, List(Change))
		o.again()
		local before = o.fields()
		local new = stepped(parts_of(before, declared.applied(before, all), all))
		local why = new.forth()
		if why then return nil, why end
		return new, ""
	end
	--: is_function(step, { List(Change) }, { Optional(Step), String })

	local function given_on(key, names)
		--: is(key, String); is(names, List(String))
		local fields, own = o.fields(), APPEARANCE.by_path.drop(key)
		local before = declared.fields_at(fields, names)
		local all = {} --: is(all, List(Change))
		for _, one in ipairs(declared.differences(before, declared.over(before, declared.fields_at(fields, own.names), RULES))) do
			local at = { unpack(names) } --: is(at, List(String))
			for _, name in ipairs(one.names) do at[#at + 1] = name end
			all[#all + 1] = { names = at, value = one.value }
		end
		all[#all + 1] = own
		return step(all)
	end
	--: is_function(given_on, { String, List(String) }, { Optional(Step), String })
	-- The most specific layer that says this in any of the tables, as it is in the one that is changed; or else the one for everything.
	local function where(type_name, key, says)
		--: is(type_name, String); is(key, String); is(says, Function({ Layer }, { Boolean }))
		local own = mine()
		if says(look.placed({ "by_path", key })) then return own.by_path.at(key) end
		if says(look.placed({ "by_type", type_name })) then return own.by_type.at(type_name) end
		return own.default
	end
	--: is_function(where, { String, String, Function({ Layer }, { Boolean }) }, { Layer })

	return { by = function(which)
		local to = APPEARANCE.color_scheme
		-- Where another table says it, it has to be said here that it's as the system has it.
		return step({ to.to(which or #look.own() > 1 and "system" or nil) })
	end, said = function()
		local scheme = look.scheme()
		return scheme ~= "system" and scheme or nil
	end, change = function(key, f) return step(f(mine().by_path.at(key))) end, change_all = function(f) return step(f(mine().default)) end,
		clearer = function(type_name, key, by)
			local before = look.seen(type_name, key).window
			local after = math.floor(math.max(0, math.min(1, before - by)) * 100 + 0.5) / 100
			if math.abs(after - before) < 0.005 then return nil, by > 0 and "The window is already fully transparent." or "The window is already opaque." end
			local to = where(type_name, key, function(layer) return layer.opacity.window.own ~= nil end).opacity
			return step({ to.window.to(after), to.search_window.to(after), to.menu.to(after) })
		end, set_editor = function(type_name, key, f)
			local _, change = f(where(type_name, key, function(layer) return (f(layer.text_editor)) end).text_editor)
			return step({ change })
		end, for_type = function(type_name, key) return given_on(key, APPEARANCE.by_type.drop(type_name).names) end, for_all = function(key) return given_on(key, { "appearance", "default" }) end,
		arrange = function(key, own) return step(arranged(mine().by_path.at(key), own)) end, for_folders = function(key, what)
			local now, own, all = look.seen("folder", key), mine(), {} --: is(all, List(Change))
			for _, name in ipairs(own.by_path.names) do
				local layer = own.by_path.at(name) --: is(layer, Layer)
				local there = layer.folder_filter.table
				if what == "sort" then there = layer.folder_sort.table elseif what == "layout" then there = layer.folder_layout.table end
				if there.is_there then all[#all + 1] = there.drop end
			end
			local new = { sort = nil, filter = nil, layout = nil } --: is(new, arranging.Arranged)
			if what == "sort" then new.sort = now.sort elseif what == "layout" then new.layout = now.layout else new.filter = now.filter end
			for _, one in ipairs(arranged(own.by_type.at("folder"), new)) do all[#all + 1] = one end
			return step(all)
		end, usual = function(key) return step({ APPEARANCE.by_path.drop(key) }) end, has_own = function(key) return next(declared.fields_at(o.fields(), APPEARANCE.by_path.drop(key).names)) ~= nil end, moved = function(after)
			local fields, all = o.fields(), {} --: is(all, List(Change))
			for _, path in ipairs(mine().by_path.names) do
				local now, from = after(path), APPEARANCE.by_path.drop(path)
				if now and now ~= path then
					all[#all + 1] = from
					all[#all + 1] = { names = APPEARANCE.by_path.drop(now).names, value = declared.at(fields, from.names) }
				end
			end
			if #all == 0 then return nil end
			return o.write(all)
		end, again_from = function(kept)
			return (attempt(function()
				local f = values.fields(kept)
				if values.text(f.is) ~= "settings" then return nil end
				local parts = {} --: is(parts, List(Part))
				for i, one in ipairs(values.items(f.parts)) do
					local p, names = values.fields(one), {} --: is(names, List(String))
					for j, name in ipairs(values.items(p.names)) do names[j] = values.text(name) end
					parts[i] = { names = names, before = p.before, after = p.after }
				end
				return stepped(parts)
			end))
		end }
end
--: is_function(M.new, { Options }, { Changing })

return M
