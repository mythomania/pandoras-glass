-- Puts the windows of this program where they were, and tells where they are, on desktops that let a program do that in a way of their own: sway over its socket, KWin and GNOME over D-Bus. Each of these only says how to
-- look and how to move; what follows from it is here. Hyprland is asked for more than that, so wayland.hyprland has the same functions itself.
--
--   placing.mark(n) -> characters that nobody sees, others for each n. A window is found by them at the end of its title, as Wayland has nothing else that both a program and every such desktop know a window by:
--     xdg-toplevel-tag-v1 is newer than what current distributions have
--   placing.stands(desktop) -> window.stands' Stands, from the same look
--   placing.window(desktop, mark, found) -> Placer. found(): the title doesn't have to have it any more
--     placer.place(told): told(place) where it is, by window.placed; nil: it can't be read, or it fills the screen
--     placer.prepare(place): before the window is shown: where it's to go
--     placer.put(done, told): once it's shown: puts it there. told(workspace): it's on one that isn't visible, nil: it is visible
--     placer.reshape(within, cannot): as window.window's; rest(): that's over for now
--     placer.go_to(): makes it visible and gives it the focus
--
-- A desktop never changes which workspace is visible because of put().
local placed = require("window.placed")
local stands = require("window.stands")
local windows = require("window.window")

local M = {}

--: local Place = placed.Place
--: local Screen = placed.Screen
--: local Box = placed.Box
-- One window. id: the desktop's own. tag: of xdg-toplevel-tag-v1. is_own: it belongs to this program. is_visible: its workspace is shown, and it isn't behind a tab. at: the name of its screen; nil: the desktop doesn't say it. is_full: it fills the screen, so its box isn't its own.
--: Shown = { id = String, title = String, tag = Optional(String), is_own = Boolean, is_visible = Boolean, x = Number, y = Number, w = Number, h = Number, at = Optional(String), workspace = Optional(String), floats = Boolean, is_sticky = Boolean, is_full = Boolean }
--: extends(Shown, placed.Box)
-- on: the name of the screen for each workspace there is; nil: they are on all of them. visible: the workspaces that are shown. windows: of all programs; those that are visible lie from back to front.
--: Seen = { screens = List(Screen), on = Optional(Map(String, String)), visible = Set(String), windows = List(Shown) }
-- box: nil: the desktop decides. workspace: nil: it stays on its own. is_new: that one doesn't exist yet, and is to be on screen `on`. floats, is_sticky: nil: as it is
--: To = { box = Optional(Box), workspace = Optional(String), is_new = Boolean, on = Optional(Screen), floats = Optional(Boolean), is_sticky = Optional(Boolean) }
-- name: tells it from other desktops. keeps_press, popups_above: as window.stands has them.
--: Desktop = { name = String, keeps_press = Boolean, popups_above = Boolean, look = Function({ Function({ Optional(Seen) }, {}) }, {}), put = Function({ Shown, To, Function({}, {}) }, {}), focus = Function({ String }, {}) }
--: Placer = { place = Function({ Function({ Optional(Place) }, {}) }, {}), prepare = Function({ Place }, {}), put = Function({ Function({}, {}), Function({ Optional(String) }, {}) }, {}), reshape = Function({ windows.Within, Function({}, {}) }, {}), rest = Function({}, {}), go_to = Function({}, {}) }

-- Zero width space and zero width non-joiner.
local NONE, ONE = "\226\128\139", "\226\128\140"
-- Enough for 65536 windows.
local DIGITS = 16

function M.mark(n)
	--: is(n, Number)
	local out = {}
	for i = 1, DIGITS do
		out[i] = n % 2 == 1 and ONE or NONE
		n = math.floor(n / 2)
	end
	return table.concat(out)
end
--: is_function(M.mark, { Number }, { String })

local function rounded(box)
	--: is(box, Box)
	return { x = math.floor(box.x + 0.5), y = math.floor(box.y + 0.5), w = math.floor(box.w + 0.5), h = math.floor(box.h + 0.5) }
end
--: is_function(rounded, { Box }, { Box })

local function is_on(own, s)
	--: is(own, Shown); is(s, Screen)
	if own.at then return own.at == s.name end
	local x, y = own.x + own.w / 2, own.y + own.h / 2
	return x >= s.x and y >= s.y and x < s.x + s.w and y < s.y + s.h
end
--: is_function(is_on, { Shown, Screen }, { Boolean })

function M.stands(desktop)
	--: is(desktop, Desktop)
	-- The windows of this program at the last look, by tag.
	local ids = {} --: is(ids, Map(String, String))
	return { pointer = nil, keeps_press = desktop.keeps_press, popups_above = desktop.popups_above, animates_gaps = false, look = function(told)
		desktop.look(function(seen)
			--: is(seen, Optional(Seen))
			if not seen then return told(nil) end
			local standing = { screens = {}, windows = {} } --: is(standing, stands.Standing)
			ids = {}
			for _, s in ipairs(seen.screens) do standing.screens[#standing.screens + 1] = { name = s.name, x = s.x, y = s.y, w = s.w, h = s.h } end
			for _, one in ipairs(seen.windows) do
				local tag = one.is_own and one.tag or nil
				if tag then ids[tag] = one.id end
				if one.is_visible then standing.windows[#standing.windows + 1] = { tag = tag, x = one.x, y = one.y, w = one.w, h = one.h } end
			end
			told(standing)
		end)
	end, focus = function(tag)
		local id = ids[tag]
		if id then desktop.focus(id) end
	end }
end
--: is_function(M.stands, { Desktop }, { stands.Stands })

function M.window(desktop, mark, found)
	--: is(desktop, Desktop); is(mark, String); is(found, Function({}, {}))
	local id, wanted = nil, nil --: is(id, Optional(String)); is(wanted, Optional(Place))

	-- told(nil): it isn't there, or it can't be told which one it is.
	local function look(told)
		--: is(told, Function({ Optional(Shown), Optional(Seen) }, {}))
		desktop.look(function(seen)
			--: is(seen, Optional(Seen))
			local own = nil --: is(own, Optional(Shown))
			for _, one in ipairs(seen and seen.windows or {}) do
				if one.is_own and (id and one.id == id or not id and one.title:sub(-#mark) == mark) then own = one end
			end
			if not id then
				if own then id = own.id end
				found()
			end
			told(own, seen)
		end)
	end
	--: is_function(look, { Function({ Optional(Shown), Optional(Seen) }, {}) }, {})

	local function put(done, told)
		--: is(done, Function({}, {})); is(told, Function({ Optional(String) }, {}))
		local to = wanted
		if not to then return done() end
		look(function(own, seen)
			--: is(own, Optional(Shown)); is(seen, Optional(Seen))
			if not own or not seen then return done() end
			local workspace, on, active, is_there = to.workspace, nil, nil, seen.on == nil
			--: is(on, Optional(Screen)); is(active, Optional(Screen))
			for _, s in ipairs(seen.screens) do
				if workspace and seen.on and seen.on[workspace] == s.name then on, is_there = s, true end
				if s.is_active then active = s end
			end
			local screen = on or placed.screen_of(to, seen.screens) or active or seen.screens[1]
			if not screen then return done() end
			local new = { box = to.floats and rounded(placed.target(to, seen.screens, screen)) or nil, workspace = workspace ~= own.workspace and workspace or nil, is_new = not is_there, on = screen,
				floats = to.floats, is_sticky = to.is_sticky } --: is(new, To)
			desktop.put(own, new, function()
				done()
				told(workspace and not seen.visible[workspace] and workspace or nil)
			end)
		end)
	end
	--: is_function(put, { Function({}, {}), Function({ Optional(String) }, {}) }, {})

	return { place = function(told)
		look(function(own, seen)
			--: is(own, Optional(Shown)); is(seen, Optional(Seen))
			if not own or not seen or own.is_full then return told(nil) end
			for _, s in ipairs(seen.screens) do
				if is_on(own, s) then return told(placed.of(own, seen.screens, s, { desktop = desktop.name, workspace = own.workspace, floats = own.floats, is_sticky = own.is_sticky })) end
			end
			told(nil)
		end)
	end, prepare = function(to) wanted = placed.on_desktop(to, desktop.name) end, put = put, reshape = function(within, cannot)
		look(function(own, seen)
			--: is(own, Optional(Shown)); is(seen, Optional(Seen))
			if not own or not seen or not own.floats or own.is_full then return cannot() end
			for _, s in ipairs(seen.screens) do
				if is_on(own, s) then
					local work = s.work
					local box = within({ x = work.x - own.x, y = work.y - own.y, w = work.w, h = work.h })
					if not box then return end
					local new = { box = rounded({ x = own.x + box.x, y = own.y + box.y, w = box.w, h = box.h }), workspace = nil, is_new = false, on = nil, floats = nil, is_sticky = nil } --: is(new, To)
					return desktop.put(own, new, function() end)
				end
			end
			cannot()
		end)
	end, rest = function() end, go_to = function()
		look(function(own)
			--: is(own, Optional(Shown))
			if own then desktop.focus(own.id) end
		end)
	end }
end
--: is_function(M.window, { Desktop, String, Function({}, {}) }, { Placer })

return M
