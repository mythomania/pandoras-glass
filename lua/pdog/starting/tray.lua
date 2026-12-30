-- The app's icon in the tray, if the setting desktop.tray_icon says so, and its menu: actions that need no window. Each is in the search window, too, as many desktops show no tray.
--
--   tray(desktop_tray, settings, title, read_icon, log, items, pressed, chosen) -> TrayStart
--     read_icon(): the bytes of the icon file (pdog.icon_file), or nil and why not. Without them there is no icon in the tray, and the log says why
--     items(): its menu now. pressed, chosen: as icon_pressed and item_chosen in tray.tray
--   TrayStart: begin_showing(): once the app can do what the menu says. menu_changed(). icon_switch: for pdog.program
local declared_settings = require("pdog.declared_settings")
local icon_file = require("pdog.icon_file")
local own_settings = require("pdog.settings")
local switches = require("pdog.switches")
local trays = require("tray.tray")

--: TrayStart = { begin_showing = Function({}, {}), menu_changed = Function({}, {}), icon_switch = switches.ActionSwitch }

return function(desktop_tray, settings, title, read_icon, log, items, pressed, chosen)
	--: is(desktop_tray, trays.DesktopTray); is(settings, own_settings.Settings); is(title, String); is(read_icon, Function({}, { Optional(String), Optional(String) })); is(log, Function({ String }, {})); is(items, Function({}, { List(trays.TrayItem) })); is(pressed, Function({ Optional(String) }, {})); is(chosen, Function({ String, Optional(String) }, {}))
	--: returns(TrayStart)
	local has_begun, is_wanted, icon, trouble = false, false, nil, nil --: is(icon, Optional(trays.ShownIcon)); is(trouble, Optional(String))
	local function settle()
		--: returns()
		if not has_begun then return end
		local shown = icon
		if is_wanted and not shown then
			local bytes, why = read_icon()
			local pictures = nil --: is(pictures, Optional(List(trays.TrayPicture)))
			if bytes then pictures, why = icon_file(bytes) end
			if not pictures then
				trouble = "Can't show the tray icon: " .. (why or "its file can't be read")
				return log(trouble)
			end
			trouble = nil
			icon = desktop_tray.show_icon({ icon_title = title, menu_items = items, icon_pressed = pressed, item_chosen = chosen, icon_pictures = pictures })
		elseif shown and not is_wanted then
			icon = nil
			shown.remove_icon()
		end
	end
	settings.follow(function(now)
		is_wanted = now.desktop.tray_icon.value
		settle()
		return {}
	end)
	return { begin_showing = function()
		has_begun = true
		settle()
	end, menu_changed = function() if icon then icon.items_changed() end end, icon_switch = { turns_on = "show_tray_icon", turns_off = "hide_tray_icon", is_turned_on = function() return is_wanted end, change_to = function(is_on)
		local why = settings.change({ declared_settings.NONE.desktop.tray_icon.create_change(is_on) })
		return why or is_on and trouble or (is_on and "Tray icon turned on. Some desktops show none; GNOME needs an extension for it." or "Tray icon turned off. To turn it on: “Show tray icon”.")
	end } }
end
