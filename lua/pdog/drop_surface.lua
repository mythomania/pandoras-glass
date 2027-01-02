-- Takes what is dropped where no window is, with a transparent surface on each screen, below all windows.
--
--   drop_surface.new(options) -> { open, close }. options:
--     windows: ui.window's. stands(): window.desktop_window_positions' DesktopWindowService, for the screens, or nil: one surface, on the screen that the desktop chooses
--     seen(): the look, for the line around the screen while something is held over it. takes(given), take(given, spot): as pdog.program's
--     problem(why): it can't be opened; also called later
--   open(), close()
-- Wayland has one input region for the pointer and for drags, so a surface that takes drops takes clicks as well: those on empty space no longer reach what the desktop shows there. Nor is a program told that a drag has
-- begun elsewhere, so that it could take them only then.
local changes = require("object_store.change_tracking")
local window_borders = require("ui.window_border")
local elements = require("ui.elements")
local keeping = require("ui.persistent_state")
local places = require("window.window_role")
local presentations = require("pdog.presentation")
local seens = require("pdog.theme")
local selections = require("window.data_exchange")
local stands = require("window.desktop_window_positions")
local ui_windows = require("ui.window")

local M = {}

--: Options = { windows = ui_windows.Windows, person = elements.UserPreferences, stands = Function({}, { Optional(stands.DesktopWindowService) }), seen = Function({}, { seens.Theme }), takes = Function({ selections.DataOffer }, { Optional(String) }), take = Function({ selections.DataOffer, Optional(presentations.Spot) }, {}), problem = Function({ String }, {}), log = Function({ String }, {}), now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}) }
--: is_data_type(Options)
--: DropSurface = { open = Function({}, {}), close = Function({}, {}) }

-- How often it's checked whether a screen was added (ms).
local AGAIN_MS = 10000

local EMPTY = { discriminator = "drawing", width = 0, height = 0, draw = function() end, draw_arguments = {} } --: is(EMPTY, elements.Element)

function M.new(o)
	--: is(o, Options)
	--: returns(DropSurface)
	local is_open, all = false, {} --: is(all, Map(String, ui_windows.WindowContentHandle))

	-- name: of the screen; "": the desktop chooses.
	local function open_on(name)
		--: is(name, String)
		--: returns()
		local is_over, noted = false, changes.create_change_log()
		local line = window_borders.create_border_wrapper(function()
			noted:record_read("over")
			return is_over and o.seen().line or nil, 0
		end)
		local where = { discriminator = "pinned", level = "behind windows", edges = { top = true, right = true, bottom = true, left = true }, reserved_space_mode = { discriminator = "ignores" }, screen = name ~= "" and name or nil, keyboard_focus_mode = "never" } --: is(where, places.PinnedWindow)
		local window, why = o.windows:open_window({ title = "Drop on the desktop", user_preferences = o.person, ui_state = keeping.new(nil), is_undecorated = true, compute_size = function() return 1, 1 end, min_width = 1, min_height = 1,
			wrap_in_frame = function(root) return root end, on_focus_lost = function() end, log = o.log, create_root_element = function() return line(EMPTY, { can_blur = false, draws_own_corners = false, has_no_desktop_border = true }) end,
			data_transfer_callbacks = { find_draggable_content = function() return nil, nil end, create_clipboard_data_source = function() return nil end, find_accepted_media_type = function(given) return o.takes(given) end, on_drag_over_changed = function(now)
				if now == is_over then return end
				is_over = now
				noted:record_change("over")
			end, on_drop_or_paste = function(given, x, y) o.take(given, x and y and name ~= "" and { monitor_connector_name = name, x = x, y = y } or nil) end },
			on_closed = function() all[name] = nil end }, where)
		if not window then
			is_open = false
			return o.problem(why or "this desktop doesn't allow it")
		end
		all[name] = window
	end

	local look = function() end --: is(look, Function({}, {}))
	look = function()
		local desktop = o.stands()
		if not is_open then return end
		if not desktop then
			if not all[""] then open_on("") end
			return
		end
		desktop.read_desktop_snapshot(function(standing)
			for _, screen in ipairs(standing and standing.screens or {}) do if is_open and not all[screen.name] then open_on(screen.name) end end
			if is_open then o.wake(look, o.now_ms() + AGAIN_MS) end
		end)
	end
	return { open = function()
		is_open = true
		look()
	end, close = function()
		is_open = false
		o.wake(look, nil)
		local open = {} --: is(open, List(ui_windows.WindowContentHandle))
		for _, one in pairs(all) do open[#open + 1] = one end
		for _, one in ipairs(open) do one.close() end
	end }
end

return M
