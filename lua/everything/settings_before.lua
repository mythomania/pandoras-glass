-- The settings as they were before there was one file for them: look.json, clipboard.json, sharing.json, indexing.json and notebooks.json beside it, and some choices in the program's own open.json. They're taken over once, when there is no
-- settings.toml yet, and stay where they are. Nothing else knows their names, except for messages about an old name in the new file (everything.look_settings, M.TABLES).
--
--   settings_before.all(files, shipped_rules, usual, faults) -> the fields of settings.toml. files: the values of these files, by name without the ending; what isn't there is nil. shipped_rules: the clipboard's, as in settings.toml, which aren't taken over. usual(names) -> as settings_described.holds. faults: gets what isn't taken over
--   settings_before.look(fields, faults) -> the same for look.json alone. settings_before.partial(value, faults, where) -> one Partial of it
--   settings_before.now(where, name) -> what an old name is called now, or nil. where: the table of settings.toml that somebody has written it in, or ""
local json = require("web.json")
local look_settings = require("everything.look_settings")
local look_layers = require("everything.look_layers")

local M = {}

--: local Json = json.Json
--: Fields = Map(String, Json)

M.TABLES = { views = "default_view", schemas = "json_schemas", as = "appearance.color_scheme", all = "appearance.default", light = "appearance.light", dark = "appearance.dark", types = "appearance.by_type", things = "appearance.by_path", preview_drops_mb = "max_drag_preview_megabytes", jpeg_quality = "edited_jpeg_quality" }
--: is(M.TABLES, Map(String, String))
local CLIPBOARD = { on = "enabled", other_programs = "record_other_programs", largest_format_mib = "max_format_mebibytes", all_mib = "max_total_mebibytes" } --: is(CLIPBOARD, Map(String, String))
local WHEN = { format = "mime_type", encrypted = "encrypted_disk", removable = "removable_disk" } --: is(WHEN, Map(String, String))
local SHARING = { on = "enabled", listen = "listen_addresses", port = "port", addresses = "public_addresses", changes_without_encryption = "allow_changes_without_encryption", keep_previous_versions = "keep_previous_versions" } --: is(SHARING, Map(String, String))
local DESKTOP = { key_anywhere = "global_search_shortcut", stays = "keep_running_without_windows", drops = "accept_drops_on_desktop" } --: is(DESKTOP, Map(String, String))

-- By where they are now. "": the outermost names.
local INSIDE = { [""] = M.TABLES, clipboard_history = CLIPBOARD, sharing = SHARING, desktop = DESKTOP, search_index = { after_first_search = "index_after_first_search", never_index = "excluded_file_names" } } --: is(INSIDE, Map(String, Map(String, String)))
function M.now(where, name)
	--: is(where, String); is(name, String)
	local names = INSIDE[where]
	if where == "" and (name == "keys" or name == "pointer") then return name == "keys" and "key_bindings" or "pointer_bindings" end
	return names and names[name]
end
--: is_function(M.now, { String, String }, { Optional(String) })

local function object(fields)
	--: is(fields, Fields)
	return { is = "object", fields = fields }
end
--: is_function(object, { Fields }, { Json })
local function fields_of(value)
	--: is(value, Optional(Json))
	return type(value) == "table" and value.is == "object" and value.fields or {}
end
--: is_function(fields_of, { Optional(Json) }, { Fields })
local function items_of(value)
	--: is(value, Optional(Json))
	return type(value) == "table" and value.is == "list" and value.items or {}
end
--: is_function(items_of, { Optional(Json) }, { List(Json) })
local function put(into, name, own)
	--: is(into, Fields); is(name, String); is(own, Fields)
	if next(own) then into[name] = object(own) end
end
-- With other names. names: old to new
local function renamed(from, names, where, faults)
	--: is(from, Fields); is(names, Map(String, String)); is(where, String); is(faults, List(String))
	local out = {} --: is(out, Fields)
	for name, one in pairs(from) do if names[name] then out[names[name] or ""] = one else faults[#faults + 1] = where .. name end end
	return out
end
--: is_function(renamed, { Fields, Map(String, String), String, List(String) }, { Fields })
local function words_of(value)
	--: is(value, Json)
	local items = {} --: is(items, List(Json))
	for word in (type(value) == "string" and value or ""):gmatch("%S+") do items[#items + 1] = word end
	return { is = "list", items = items }
end
--: is_function(words_of, { Json }, { Json })

function M.partial(value, faults, where)
	--: is(value, Json); is(faults, List(String)); is(where, String)
	local out = {} --: is(out, Fields)
	for name, one in pairs(fields_of(value)) do
		local own = {} --: is(own, Fields)
		if name == "opacity" and type(one) == "number" then out.opacity = object({ window = one, search_window = one, menu = one })
		elseif name == "backdrop" then
			if type(one) == "table" and one.is == "list" then own = { window = one, search_window = one, menu = one } else own = renamed(fields_of(one), look_settings.SURFACES, where .. "backdrop.", faults) end
			put(out, "backdrop_effects", own)
		elseif name == "font" or name == "code_font" then put(out, name, renamed(fields_of(one), look_settings.FONT, where .. name .. ".", faults))
		else
			local is_known = false
			for _, setting in ipairs(look_settings.all) do
				if setting.was_section == "" and setting.was == name then out[setting.name], is_known = one, true end
			end
			if is_known then continue end
			local section = look_settings.now("", name)
			if not section then
				faults[#faults + 1] = where .. name
				continue
			end
			for key, each in pairs(fields_of(one)) do
				local now = look_settings.now(section, key)
				local setting = look_settings.of(section, now or key)
				if setting then own[setting.name] = setting.kind == "words" and words_of(each) or each else faults[#faults + 1] = where .. name .. "." .. key end
			end
			-- An empty one of these says something: that the type's doesn't count.
			if next(own) or section == "folder_sort" or section == "folder_filter" or section == "folder_layout" then out[section] = object(own) end
		end
	end
	return object(out)
end
--: is_function(M.partial, { Json, List(String), String }, { Json })

function M.look(from, faults)
	--: is(from, Fields); is(faults, List(String))
	local out, look = {}, {} --: is(out, Fields); is(look, Fields)
	for name, one in pairs(from) do
		if name == "as" then look.color_scheme = one
		elseif name == "all" then look.default = M.partial(one, faults, "all.")
		elseif name == "light" or name == "dark" then look[name] = M.partial(one, faults, name .. ".")
		elseif name == "types" or name == "things" then
			local all = {} --: is(all, Fields)
			for key, each in pairs(fields_of(one)) do all[key] = M.partial(each, faults, name .. "." .. key .. ".") end
			put(look, name == "types" and "by_type" or "by_path", all)
		elseif name == "views" then out.default_view = one
		elseif name == "schemas" then put(out, "json_schemas", renamed(fields_of(one), { on = "enabled", formats = "enabled_by_format", files = "by_file_name", sites = "sites" }, "schemas.", faults))
		elseif name == "web_access" then out.web_access = one
		elseif name == "model_limits" then
			local limits = {} --: is(limits, Fields)
			for key, each in pairs(fields_of(one)) do limits[look_layers.LIMITS_BEFORE[key] or key] = each end
			put(out, "model_limits", limits)
		elseif name == "graphics_card" or name == "color_notation" then out[name] = one
		elseif name == "preview_drops_mb" or name == "jpeg_quality" then out[M.TABLES[name] or name] = one
		else faults[#faults + 1] = name end
	end
	put(out, "appearance", look)
	-- The hosts that schemas were loaded from are rules now, for schemas alone.
	local schemas, web = fields_of(out.json_schemas), fields_of(out.web_access)
	local hosts, rules = {}, items_of(web.allow) --: is(hosts, List(String))
	for host, so in pairs(fields_of(schemas.sites)) do if so == true then hosts[#hosts + 1] = host end end
	table.sort(hosts)
	if #hosts > 0 then
		for _, host in ipairs(hosts) do rules[#rules + 1] = object({ host = host, kind = "schema" }) end
		web.allow = { is = "list", items = rules }
		out.web_access = object(web)
	end
	schemas.sites, out.json_schemas = nil, nil
	put(out, "json_schemas", schemas)
	return out
end
--: is_function(M.look, { Fields, List(String) }, { Fields })

local function clipboard(from, shipped_rules, faults)
	--: is(from, Fields); is(shipped_rules, Optional(Json)); is(faults, List(String))
	local rules = from.rules
	local plain = {} --: is(plain, Fields)
	for name, one in pairs(from) do if name ~= "rules" then plain[name] = one end end
	local out = renamed(plain, CLIPBOARD, "", faults)
	if rules == nil then return out end
	-- The program put each program that is left out before the other rules, for which there is a list now.
	local left, programs = {}, {} --: is(left, List(Json)); is(programs, List(Json))
	for _, one in ipairs(items_of(rules)) do
		local f = fields_of(one)
		local when = fields_of(f.when)
		local program = when.program
		if #left == 0 and f.remember == "no" and type(program) == "string" and next(when, next(when)) == nil then programs[#programs + 1] = program else left[#left + 1] = one end
	end
	if #programs > 0 then out.excluded_programs = { is = "list", items = programs } end
	local items = {} --: is(items, List(Json))
	for i, one in ipairs(left) do
		local f, own = fields_of(one), {} --: is(own, Fields)
		for name, each in pairs(f) do own[name] = each end
		local when = {} --: is(when, Fields)
		for name, each in pairs(fields_of(f.when)) do when[WHEN[name] or name] = each end
		own.when = object(when)
		items[i] = object(own)
	end
	if json.write({ is = "list", items = items }) ~= json.write(shipped_rules or { is = "list", items = {} }) then out.rules = { is = "list", items = items } end
	return out
end
--: is_function(clipboard, { Fields, Optional(Json), List(String) }, { Fields })

-- A list of tables with a path became a table with paths as names.
local function by_path(list, keep)
	--: is(list, Optional(Json)); is(keep, Function({ Fields }, { Fields }))
	local out = {} --: is(out, Fields)
	for _, one in ipairs(items_of(list)) do
		local f = fields_of(one)
		local path = f.path
		if type(path) == "string" then out[path ~= "/" and path:gsub("/+$", "") or path] = object(keep(f)) end
	end
	return out
end
--: is_function(by_path, { Optional(Json), Function({ Fields }, { Fields }) }, { Fields })

-- Those files said everything each time, also what is so anyway.
local function without_usual(fields, usual)
	--: is(fields, Fields); is(usual, Function({ List(String) }, { Optional(String) }))
	for _, area in ipairs({ "clipboard_history", "sharing", "search_index" }) do
		local own = {} --: is(own, Fields)
		for name, one in pairs(fields_of(fields[area])) do if json.write_any(one) ~= usual({ area, name }) then own[name] = one end end
		if next(own) == nil then fields[area] = nil else fields[area] = object(own) end
	end
end
--: is_function(without_usual, { Fields, Function({ List(String) }, { Optional(String) }) }, {})

--: Files = { look = Optional(Json), clipboard = Optional(Json), sharing = Optional(Json), indexing = Optional(Json), notebooks = Optional(Json), open = Optional(Json) }
function M.all(files, shipped_rules, usual, faults)
	--: is(files, Files); is(shipped_rules, Optional(Json)); is(usual, Function({ List(String) }, { Optional(String) })); is(faults, List(String))
	local function within(name)
		--: is(name, String)
		local own = {} --: is(own, List(String))
		return own, function() for _, one in ipairs(own) do faults[#faults + 1] = one .. " (" .. name .. ")" end end
	end
	--: is_function(within, { String }, { List(String), Function({}, {}) })
	local looks, tell_look = within("look.json")
	local out = M.look(fields_of(files.look), looks)
	tell_look()
	local clips, tell_clipboard = within("clipboard.json")
	put(out, "clipboard_history", clipboard(fields_of(files.clipboard), shipped_rules, clips))
	tell_clipboard()
	local shares, tell_sharing = within("sharing.json")
	put(out, "sharing", renamed(fields_of(files.sharing), SHARING, "", shares))
	tell_sharing()
	local indexing, index = fields_of(files.indexing), {} --: is(index, Fields)
	index.index_after_first_search, index.excluded_file_names = indexing.after_first_search, indexing.never_index
	put(index, "folders", by_path(indexing.folders, function(f)
		local one = {} --: is(one, Fields)
		one.allow_readable_copy, one.paused = f.copy_allowed, f.paused
		return one
	end))
	put(out, "search_index", index)
	put(out, "notebooks", by_path(fields_of(files.notebooks).folders, function(f)
		local days = fields_of(f.days)
		local one = { format = f.kind or "obsidian" } --: is(one, Fields)
		one.journal_title_format, one.journal_file_name_format, one.journal_folder = days.title, days.file, days.folder
		return one
	end))
	-- What was never switched on isn't a choice, so only what is true is taken over.
	local open, desktop = fields_of(files.open), {} --: is(desktop, Fields)
	for name, now in pairs(DESKTOP) do if open[name] == true then desktop[now] = true end end
	put(out, "desktop", desktop)
	put(out, "key_bindings", fields_of(open.keys))
	put(out, "pointer_bindings", fields_of(open.pointer))
	without_usual(out, usual)
	return out
end
--: is_function(M.all, { Files, Optional(Json), Function({ List(String) }, { Optional(String) }), List(String) }, { Fields })

return M
