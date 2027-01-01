-- Implements tray.tray with the notification area of Windows (data/c/win/source/tray.c, which supports one icon per program). Until the
-- user drags the icon out, Windows only shows it in the overflow area. Presses have no activation token, because Windows lets the program
-- of a pressed icon activate its windows.
local memories = require("bind.memory")
local tray = require("tray.tray")
local event_loops = require("windows.event_loop")
local win = require("c.win")

-- The size of small icons at a scale of 200 %. Windows scales it down if the monitor of the taskbar has a smaller scale.
local PREFERRED_SIDE_PX = 32

-- Only the icon that was shown last is visible.
return function(c, memory, event_loop, now_ms)
	--: is(c, win.Library); is(memory, memories.Memory); is(event_loop, event_loops.WindowsEventLoop); is(now_ms, Function({}, { Number }))
	--: returns(tray.DesktopTray)
	local desktop_tray = { show_icon = function(icon_to_show)
		local is_removed, tray_event = false, c.WIN_TRAY_NOTHING
		-- For the menu that was opened last. Separators have a position, but no id.
		local item_id_by_position = {} --: is(item_id_by_position, Map(Number, String))
		local function show_icon_image()
			--: returns()
			local best_picture = nil --: is(best_picture, Optional(tray.TrayPicture))
			for _, icon_picture in ipairs(icon_to_show.icon_pictures) do if icon_picture.picture_side == PREFERRED_SIDE_PX or not best_picture then best_picture = icon_picture end end
			if not best_picture then return end
			local side_px = best_picture.picture_side
			local bgra_pixels = memory.Bytes(side_px * side_px * 4)
			for pixel_index, argb_pixel in ipairs(best_picture.unmultiplied_argb_pixels) do
				local offset = (pixel_index - 1) * 4
				bgra_pixels:set(offset, argb_pixel % 256)
				bgra_pixels:set(offset + 1, math.floor(argb_pixel / 256) % 256)
				bgra_pixels:set(offset + 2, math.floor(argb_pixel / 65536) % 256)
				bgra_pixels:set(offset + 3, math.floor(argb_pixel / 2 ^ 24) % 256)
			end
			-- Ignore failures: without a taskbar, win.dll adds the icon as soon as there is one.
			c.win_tray_show(memory.view(bgra_pixels:text(0, side_px * side_px * 4)), side_px, icon_to_show.icon_title)
		end
		local function open_menu()
			--: returns()
			local parts, item_position = {}, 0 --: is(parts, List(String))
			item_id_by_position = {}
			for _, item in ipairs(icon_to_show.menu_items()) do
				if item.begins_group then parts[#parts + 1], item_position = "\n", item_position + 1 end
				item_id_by_position[item_position] = item.item_id
				parts[#parts + 1], item_position = item.item_label:gsub("\n", " ") .. "\n", item_position + 1
			end
			c.win_tray_menu(table.concat(parts))
		end
		event_loop.schedule(show_icon_image, now_ms())
		local stop_watching = event_loop.watch(function()
			if tray_event == c.WIN_TRAY_NOTHING then tray_event = c.win_tray_next() end
			return tray_event ~= c.WIN_TRAY_NOTHING
		end, function()
			local received_event = tray_event
			tray_event = c.WIN_TRAY_NOTHING
			if received_event == c.WIN_TRAY_PRESSED then return icon_to_show.icon_pressed(nil) end
			if received_event == c.WIN_TRAY_MENU then return open_menu() end
			local item_id = item_id_by_position[received_event - c.WIN_TRAY_CHOSEN]
			if item_id then icon_to_show.item_chosen(item_id, nil) end
		end)
		return { items_changed = function() end, remove_icon = function()
			if is_removed then return end
			is_removed = true
			stop_watching()
			event_loop.schedule(show_icon_image, nil)
			c.win_tray_remove()
		end }
	end } --: is(desktop_tray, tray.DesktopTray)
	return desktop_tray
end
