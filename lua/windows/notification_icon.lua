-- The tray of Windows: an icon in the notification area (data/c/win/source/tray.c). Windows has a place for one icon with a menu for each program here, so there is one at a time.
--
--   notification_icon(c, memory, turns, now_ms) -> tray.DesktopTray; as windows.system has them
-- Windows keeps an icon under those that aren't always seen until the person drags it out. A press has no token: whoever is pressed may come to the front.
local memories = require("bind.memory")
local tray = require("tray.tray")
local turns_of = require("windows.turns")
local win = require("c.win")

-- Windows scales what isn't the size of small icons at the density of the taskbar's screen: down from this one, which is that of 200 %.
local SIDE = 32

return function(c, memory, turns, now_ms)
	--: is(c, win.Library); is(memory, memories.Memory); is(turns, turns_of.M); is(now_ms, Function({}, { Number }))
	--: returns(tray.DesktopTray)
	local own = { show_icon = function(what)
		local is_over, came = false, c.WIN_TRAY_NOTHING
		-- The ids of the menu that is open, or was last; a line between two items has none.
		local shown = {} --: is(shown, Map(Number, String))
		local function draw()
			--: returns()
			local best = nil --: is(best, Optional(tray.TrayPicture))
			for _, one in ipairs(what.icon_pictures()) do if one.picture_side == SIDE or not best then best = one end end
			if not best then return end
			local size = best.picture_side
			local bytes = memory.Bytes(size * size * 4)
			for i, pixel in ipairs(best.argb_pixels) do
				local at = (i - 1) * 4
				bytes:set(at, pixel % 256)
				bytes:set(at + 1, math.floor(pixel / 256) % 256)
				bytes:set(at + 2, math.floor(pixel / 65536) % 256)
				bytes:set(at + 3, math.floor(pixel / 2 ^ 24) % 256)
			end
			-- Without a taskbar it's added once there is one; nothing else can be done about a failure.
			c.win_tray_show(memory.view(bytes:text(0, size * size * 4)), size, what.icon_title)
		end
		local function open_menu()
			--: returns()
			local parts, number = {}, 0 --: is(parts, List(String))
			shown = {}
			for _, item in ipairs(what.menu_items()) do
				if item.begins_group then parts[#parts + 1], number = "\n", number + 1 end
				shown[number] = item.item_id
				parts[#parts + 1], number = item.item_label:gsub("\n", " ") .. "\n", number + 1
			end
			c.win_tray_menu(table.concat(parts))
		end
		turns.wake(draw, now_ms())
		local stop = turns.watch(function()
			if came == c.WIN_TRAY_NOTHING then came = c.win_tray_next() end
			return came ~= c.WIN_TRAY_NOTHING
		end, function()
			local now = came
			came = c.WIN_TRAY_NOTHING
			if now == c.WIN_TRAY_PRESSED then return what.icon_pressed(nil) end
			if now == c.WIN_TRAY_MENU then return open_menu() end
			local id = shown[now - c.WIN_TRAY_CHOSEN]
			if id then what.item_chosen(id, nil) end
		end)
		return { items_changed = function() end, picture_changed = function() if not is_over then turns.wake(draw, now_ms()) end end, remove_icon = function()
			if is_over then return end
			is_over = true
			stop()
			turns.wake(draw, nil)
			c.win_tray_remove()
		end }
	end } --: is(own, tray.DesktopTray)
	return own
end
