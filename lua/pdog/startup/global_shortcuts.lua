-- What the person can do so that a key opens search, or does an action that needs no window, while another program has the focus.
--
--   can_add_applications_menu_entry(): whether the app could be added to the applications menu and isn't there: without it, GNOME gives it no keys
--   anywhere(connect_global_shortcuts, file_system, app_source_path, is_hyprland, can_add_applications_menu_entry) -> keys: linux.system's, or nil; hint(what, action, preferred) -> what is said where the desktop gives programs no keys
--     what: what the key does, for people. action: the id of the action, nil for search. preferred: the key that is proposed (a keys.global_shortcuts.ShortcutTrigger), or nil
local file_systems = require("files.file_system")
local global_keys = require("keys.global_shortcuts")
local programs = require("pdog.program")

return function(connect_global_shortcuts, file_system, app_source_path, is_hyprland, can_add_applications_menu_entry)
	--: is(connect_global_shortcuts, Optional(Function({}, { global_keys.GlobalShortcuts }))); is(file_system, file_systems.FileSystem); is(app_source_path, String); is(is_hyprland, Boolean); is(can_add_applications_menu_entry, Function({}, { Boolean }))
	-- Starting the program again calls up the search window, and with `do` an action. Every desktop can bind a key to a command. Nothing is written into a desktop's settings from here.
	local command = file_system.realpath(app_source_path .. "/bin/pdog") or app_source_path .. "/bin/pdog"
	local made = { keys = connect_global_shortcuts, hint = function(what, action, preferred)
		--: is(what, String); is(action, Optional(String)); is(preferred, Optional(global_keys.ShortcutTrigger))
		local line = command .. (action and " do " .. action or "")
		local first = "To use “" .. what .. "” from anywhere, "
		-- Hyprland reads hyprland.lua from 0.55, and hyprland.conf no more from 0.57 (hypr.land/news/update55, update57).
		if not is_hyprland or not preferred then return first .. "bind a key to this command in your desktop's keyboard settings: " .. line .. (can_add_applications_menu_entry() and "\nOn GNOME, you can use “Add Pandora's Glass to the applications menu” instead. GNOME then asks you for the key." or "") end
		local held = {}
		for _, one in ipairs({ { preferred.has_super, "SUPER" }, { preferred.has_ctrl, "CTRL" }, { preferred.has_alt, "ALT" }, { preferred.has_shift, "SHIFT" } }) do if one[1] then held[#held + 1] = one[2] end end
		local key = #preferred.key_name == 1 and preferred.key_name:upper() or preferred.key_name == "print" and "Print" or preferred.key_name
		local all = { unpack(held) }
		all[#all + 1] = key
		return first .. "add a line like this to your Hyprland configuration.\nhyprland.lua (Hyprland 0.55 and later): hl.bind(\"" .. table.concat(all, " + ") .. "\", hl.dsp.exec_cmd(\"" .. line .. "\"))\nhyprland.conf (before 0.57): bind = " .. table.concat(held, " ") .. ", " .. key .. ", exec, " .. line
	end } --: is(made, programs.Anywhere)
	return made
end
