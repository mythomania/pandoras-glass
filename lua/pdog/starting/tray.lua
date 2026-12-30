-- The app's icon in the tray, if the setting desktop.tray_icon says so, and its menu: actions that need no window. Each is in the search window, too, as many desktops show no tray.
--
--   tray(desktop_tray, settings, title, items, pressed, chosen) -> TrayStart
--     items(): its menu now. pressed, chosen: as icon_pressed and item_chosen in tray.tray
--   TrayStart: begin_showing(): once the app can do what the menu says. menu_changed(). shade_changed(is_dark): whether the desktop is dark, once it's known. icon_switch: for pdog.program
local declared_settings = require("pdog.declared_settings")
local own_settings = require("pdog.settings")
local switches = require("pdog.switches")
local tray_picture = require("pdog.tray_picture")
local trays = require("tray.tray")

--: TrayStart = { begin_showing = Function({}, {}), menu_changed = Function({}, {}), shade_changed = Function({ Boolean }, {}), icon_switch = switches.ActionSwitch }

-- Those of usual bars, at densities of 1, 1.5 and 2. Whoever draws it takes the nearest.
local SIZES = { 16, 22, 24, 32, 48 }
-- Nobody says what color the bar has. It's mostly as dark as the desktop is; where that isn't known, a gray that can be seen on both.
local ON_DARK, ON_LIGHT, ON_ANY = 240, 40, 128

return function(desktop_tray, settings, title, items, pressed, chosen)
	--: is(desktop_tray, trays.DesktopTray); is(settings, own_settings.Settings); is(title, String); is(items, Function({}, { List(trays.TrayItem) })); is(pressed, Function({ Optional(String) }, {})); is(chosen, Function({ String, Optional(String) }, {}))
	--: returns(TrayStart)
	local has_begun, is_wanted, ink, icon = false, false, ON_ANY, nil --: is(icon, Optional(trays.ShownIcon))
	local function settle()
		--: returns()
		if not has_begun then return end
		local shown = icon
		if is_wanted and not shown then
			icon = desktop_tray.show_icon({ icon_title = title, menu_items = items, icon_pressed = pressed, item_chosen = chosen, icon_pictures = function()
				local all = {} --: is(all, List(trays.TrayPicture))
				for i, size in ipairs(SIZES) do all[i] = { picture_side = size, argb_pixels = tray_picture(size, ink, ink, ink) } end
				return all
			end })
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
	end, menu_changed = function() if icon then icon.items_changed() end end, shade_changed = function(is_dark)
		local new = is_dark and ON_DARK or ON_LIGHT
		if new == ink then return end
		ink = new
		if icon then icon.picture_changed() end
	end, icon_switch = { turns_on = "show_tray_icon", turns_off = "hide_tray_icon", is_turned_on = function() return is_wanted end, change_to = function(is_on)
		local why = settings.change({ declared_settings.NONE.desktop.tray_icon.to(is_on) })
		return why or (is_on and "Tray icon turned on. Some desktops show none; GNOME needs an extension for it." or "Tray icon turned off. To turn it on: “Show tray icon”.")
	end } }
end
