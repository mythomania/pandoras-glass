-- Takes what is dropped where no window is, with a transparent surface on each screen, below all windows.
--
--   drop_surface.new(options) -> { open, close }. options:
--     windows: ui.window's. stands(): window.stands' Stands, for the screens, or nil: one surface, on the screen that the desktop chooses
--     seen(): the look, for the line around the screen while something is held over it. takes(given), take(given, spot): as everything.program's
--     problem(why): it can't be opened; also called later
--   open(), close()
-- Wayland has one input region for the pointer and for drags, so a surface that takes drops takes clicks as well: those on empty space no longer reach what the desktop shows there. Nor is a program told that a drag has
-- begun elsewhere, so that it could take them only then.
local changes = require("things.changes")
local edged = require("ui.edged")
local elements = require("ui.elements")
local keeping = require("ui.kept")
local places = require("window.places")
local presentations = require("everything.presentation")
local seens = require("everything.seen")
local selections = require("window.selections")
local stands = require("window.stands")
local ui_windows = require("ui.window")

local M = {}

--: Options = { windows = ui_windows.Windows, person = elements.Person, stands = Function({}, { Optional(stands.Stands) }), seen = Function({}, { seens.Seen }), takes = Function({ selections.Given }, { Optional(String) }), take = Function({ selections.Given, Optional(presentations.Spot) }, {}), problem = Function({ String }, {}), log = Function({ String }, {}), now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}) }
--: DropSurface = { open = Function({}, {}), close = Function({}, {}) }

-- How often it's checked whether a screen was added (ms).
local AGAIN_MS = 10000

local EMPTY = { kind = "drawing", w = 0, h = 0, draw = function() end, args = {} } --: is(EMPTY, elements.Element)

function M.new(o)
	--: is(o, Options)
	local is_open, all = false, {} --: is(all, Map(String, ui_windows.Opened))

	-- name: of the screen; "": the desktop chooses.
	local function open_on(name)
		--: is(name, String)
		local is_over, noted = false, changes.new()
		local line = edged(function()
			noted:read("over")
			return is_over and o.seen().line or nil, 0
		end)
		local where = { is = "pinned", level = "behind windows", edges = { top = true, right = true, bottom = true, left = true }, room = { is = "ignores" }, screen = name ~= "" and name or nil, keyboard = "never" } --: is(where, places.Pinned)
		local window, why = o.windows:open({ title = "Drop on the desktop", person = o.person, kept = keeping.new(nil), bare = true, size = function() return 1, 1 end, min_w = 1, min_h = 1,
			frame = function(root) return root end, paused = function() end, log = o.log, root = function() return line(EMPTY, false, true) end,
			passing = { lifted = function() return nil, nil end, copied = function() return nil end, takes = function(given) return o.takes(given) end, over = function(now)
				if now == is_over then return end
				is_over = now
				noted:wrote("over")
			end, take = function(given, x, y) o.take(given, x and y and name ~= "" and { screen = name, x = x, y = y } or nil) end },
			closed = function() all[name] = nil end }, where)
		if not window then
			is_open = false
			return o.problem(why or "this desktop doesn't allow it")
		end
		all[name] = window
	end
	--: is_function(open_on, { String }, {})

	local look = function() end --: is(look, Function({}, {}))
	look = function()
		local desktop = o.stands()
		if not is_open then return end
		if not desktop then
			if not all[""] then open_on("") end
			return
		end
		desktop.look(function(standing)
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
		local open = {} --: is(open, List(ui_windows.Opened))
		for _, one in pairs(all) do open[#open + 1] = one end
		for _, one in ipairs(open) do one.close() end
	end }
end
--: is_function(M.new, { Options }, { DropSurface })

return M
