-- The window with the indexed folders: how far each is, how much space it takes, and whether folders are indexed by themselves.
--
--   indexed_window.open(options, pending) -> nil, or why there's no window. pending: a folder that is to be indexed, which somebody has to agree to first; nil: none
--     folders: pdog.indexed_folders'. shown(path): as people read it. bytes(count): as people read it. open_settings(): the file with the settings
local bindings = require("ui.input_bindings")
local window_borders = require("ui.window_border")
local elements = require("ui.elements")
local indexed_folders = require("pdog.indexed_folders")
local keeping = require("ui.persistent_state")
local seens = require("pdog.theme")
local shown = require("ui.window_renderer")
local things = require("ui.page_description")
local ui_windows = require("ui.window")

local M = {}

--: Options = { folders = indexed_folders.IndexedFolders, shown = Function({ String }, { String }), bytes = Function({ Number }, { String }), open_settings = Function({}, {}), seen = Function({}, { seens.Theme }), bindings = bindings.BindingIndex, windows = ui_windows.Windows, person = elements.UserPreferences, log = Function({ String }, {}) }
--: is_data_type(Options)

local WIDE, HIGH = 560, 480

function M.open(o, pending)
	--: is(o, Options); is(pending, Optional(String))
	--: returns(Optional(String))
	local folders, kept, trouble, opened, is_over = o.folders, keeping.new(nil), nil, nil, false
	--: is(trouble, Optional(String)); is(opened, Optional(ui_windows.WindowContentHandle)); is(is_over, Boolean)
	local noted = folders.changes
	local function page()
		--: returns(things.Page)
		noted:record_read("folders")
		local look = o.seen().sharing
		local children = { { discriminator = "heading", key = "title", style_rule = look.heading, text = "Indexed folders" },
			{ discriminator = "text", key = "about", style_rule = look.about, text = "An index makes searching a folder's text fast. It's a copy of the text that only you can read." } } --: is(children, List(things.PageElement))
		local function button(key, text, press)
			--: is(key, String); is(text, String); is(press, Function({}, {}))
			--: returns(things.PageElement)
			return { discriminator = "button", key = key, style_rule = look.button, text = text, press = press }
		end
		local asked = pending
		local offer = asked and folders.offer(asked)
		if asked and offer then
			children[#children + 1] = { discriminator = "group", key = "pending", style_rule = look.device, children = {
				{ discriminator = "text", key = "name", text = "Index “" .. o.shown(asked) .. "”?" },
				{ discriminator = "text", key = "why", style_rule = look.about, text = offer.why or "" },
				{ discriminator = "group", key = "actions", style_rule = look.actions, children = { button("add", "Index", function()
					pending, trouble = nil, folders.add(asked, true)
					noted:record_change("folders")
				end), button("cancel", "Cancel", function()
					pending = nil
					noted:record_change("folders")
				end) } },
			} }
		end
		local problem = trouble or folders.problem()
		if problem then children[#children + 1] = { discriminator = "text", key = "problem", text = problem, live_region_politeness = "alert" } end
		local all = folders.list()
		for _, one in ipairs(all) do
			local path = one.path
			local own = { { discriminator = "text", key = "name", text = o.shown(path) }, { discriminator = "text", key = "state", style_rule = look.about, text = one.said .. (one.bytes > 0 and " · " .. o.bytes(one.bytes) or ""), live_region_politeness = "status" } } --: is(own, List(things.PageElement))
			if one.private > 0 then
				own[#own + 1] = { discriminator = "text", key = "private", style_rule = look.about, text = one.private == 1 and "1 file that may contain a password or key isn't indexed. It's read on each search." or one.private .. " files that may contain passwords or keys aren't indexed. They're read on each search." }
			end
			if #one.replaced > 0 then
				local names = {} --: is(names, List(String))
				for i, inner in ipairs(one.replaced) do names[i] = "“" .. inner:sub(path == "/" and 2 or #path + 2) .. "”" end
				own[#own + 1] = { discriminator = "text", key = "replaced", style_rule = look.about, text = "Includes " .. table.concat(names, ", ") .. ", which " .. (#names == 1 and "was" or "were") .. " indexed separately before. “Remove” also removes " .. (#names == 1 and "it" or "them") .. " from the index." }
			end
			local actions = {} --: is(actions, List(things.PageElement))
			-- With the same key, so that the focus stays on it.
			if one.is_paused then actions[1] = button("pause", "Resume", function() folders.pause(path, false) end)
			elseif not one.is_done then actions[1] = button("pause", "Pause", function() folders.pause(path, true) end) end
			actions[#actions + 1] = button("remove", "Remove", function() folders.remove(path) end)
			own[#own + 1] = { discriminator = "group", key = "actions", style_rule = look.actions, children = actions }
			children[#children + 1] = { discriminator = "group", key = "folder " .. path, style_rule = look.device, children = own }
		end
		if #all == 0 and not offer then children[#children + 1] = { discriminator = "text", key = "none", text = "No indexed folders. To add one, open it and choose “Index this folder”." } end
		children[#children + 1] = { discriminator = "check", key = "automatic", text = "Index a folder after the first search in its files", checked_state = folders.is_automatic() and "true" or "false", set_checked = folders.set_automatic }
		children[#children + 1] = { discriminator = "group", key = "more", style_rule = look.actions, children = { button("settings", "Settings file", o.open_settings) } }
		return { title = "Indexed folders", style_sheet = look, header_elements = {}, main_element = { discriminator = "group", key = "all", style_rule = look.everything, children = children } }
	end
	local function finish()
		--: returns()
		if opened and not is_over then opened.close() end
		is_over = true
	end
	local window, why = o.windows:open_window({ title = "Indexed folders", user_preferences = o.person, ui_state = kept, is_undecorated = true, prefers_floating = true, compute_size = function() return WIDE, HIGH end, min_width = 320, min_height = 240,
		wrap_in_border = window_borders.create_border_wrapper(function()
			local seen = o.seen()
			return seen.line, seen.corner_radii_px.window
		end), wrap_in_frame = function(root) return root end, on_focus_lost = function() end, log = o.log, create_root_element = shown.new({ user_preferences = o.person, ui_state = kept, get_page = page }),
		create_extension = function()
			return { handle_event = function(e)
				if e.discriminator ~= "key" then return false end
				local pressed = bindings.input_from_key_event({ key_name = e.key_name, text = e.text, is_shift_pressed = e.is_shift_pressed, is_ctrl_pressed = e.is_ctrl_pressed, is_alt_pressed = e.is_alt_pressed, is_super_pressed = e.is_super_pressed, is_repeat = e.is_repeat or false, time_ms = e.time_ms })
				return pressed ~= nil and bindings.run_bound_command(o.bindings, { ["palette close"] = bindings.command_from_function(finish) }, "palette", pressed, true, { pointer_x = nil, pointer_y = nil, is_button_pressed = false, control_id = nil })
			end, on_unhandled_event = function() end, draw_if_changed = function() end, is_drawn = function() return true end, get_ms_until_next_event = function() return nil end, close = function() end, get_focused_text_field = function() return nil, 0, 0, nil end }
		end, on_closed = function() is_over = true end })
	if not window then return why or "there is no window" end
	opened = window
	return nil
end

return M
