-- The saved position of a window, and where to put it on the current monitors in a later run. For desktops that don't restore positions themselves (xdg-session-management), but provide a way to read and set them.
--
--   placed.out(place) -> JSON; placed.read(json) -> Place, or nil if it isn't valid
--   placed.of(box, screens, on, kind) -> Place: for a window with this box that belongs to screen `on`
--   placed.at(spot) -> Place: for a new window with its middle at this point of a screen, or as near to it as all of it is visible. Its size is the window's own
--   placed.sized(place, w, h) -> the same place for a window of this size, if `place` is one of at()
--   placed.on_desktop(place, name) -> the same without values that are specific to a different desktop
--   placed.screen_of(place, screens) -> the screen it was on, or nil if that no longer exists
--   placed.target(place, screens, on) -> Box: the position on that screen. If the screen hasn't changed, the exact previous one. Otherwise inside its usable area, and smaller if necessary
--
-- All in logical pixels.
local json = require("web.json")
local values = require("web.values")

local M = {}

local max, min, floor = math.max, math.min, math.floor

--: local Json = json.Json
--: Box = { x = Number, y = Number, w = Number, h = Number }
-- name: of its connector. about: manufacturer, model and serial number, "" if unknown. work: its area without panels. is_active: the one in use.
--: Screen = { name = String, about = String, x = Number, y = Number, w = Number, h = Number, work = Box, is_active = Boolean }
-- x, y: relative to its screen, whose size is screen_w, screen_h. shows: the visible fraction of its area, 0 to 1. w, h: 0 for a place of at(); x, y are then the window's middle. workspace: in the format of `desktop`. is_sticky: on all workspaces of its screen.
--: Place = { screen = String, about = String, screen_w = Number, screen_h = Number, x = Number, y = Number, w = Number, h = Number, shows = Number, workspace = Optional(String), floats = Boolean, is_sticky = Boolean, desktop = Optional(String) }
-- screen: the name of its connector. x, y: relative to it.
--: Spot = { screen = String, x = Number, y = Number }
--: Kind = { desktop = String, workspace = Optional(String), floats = Boolean, is_sticky = Boolean }

local function shows(box, screens)
	--: is(box, Box); is(screens, List(Screen))
	local area = 0
	for _, s in ipairs(screens) do
		area = area + max(0, min(box.x + box.w, s.x + s.w) - max(box.x, s.x)) * max(0, min(box.y + box.h, s.y + s.h) - max(box.y, s.y))
	end
	return min(1, area / max(1, box.w * box.h))
end
--: is_function(shows, { Box, List(Screen) }, { Number })

function M.of(box, screens, on, kind)
	--: is(box, Box); is(screens, List(Screen)); is(on, Screen); is(kind, Kind)
	return { screen = on.name, about = on.about, screen_w = on.w, screen_h = on.h, x = box.x - on.x, y = box.y - on.y, w = box.w, h = box.h, shows = shows(box, screens), workspace = kind.workspace,
		floats = kind.floats, is_sticky = kind.is_sticky, desktop = kind.desktop }
end
--: is_function(M.of, { Box, List(Screen), Screen, Kind }, { Place })

function M.at(spot)
	--: is(spot, Spot)
	-- No screen has this size, so M.target keeps the window within the usable area.
	return { screen = spot.screen, about = "", screen_w = 0, screen_h = 0, x = spot.x, y = spot.y, w = 0, h = 0, shows = 1, workspace = nil, floats = true, is_sticky = false, desktop = nil }
end
--: is_function(M.at, { Spot }, { Place })

function M.sized(place, w, h)
	--: is(place, Place); is(w, Number); is(h, Number)
	if place.w > 0 then return place end
	return { screen = place.screen, about = place.about, screen_w = place.screen_w, screen_h = place.screen_h, x = floor(place.x - w / 2), y = floor(place.y - h / 2), w = w, h = h, shows = place.shows, workspace = place.workspace,
		floats = place.floats, is_sticky = place.is_sticky, desktop = place.desktop }
end
--: is_function(M.sized, { Place, Number, Number }, { Place })

function M.on_desktop(place, name)
	--: is(place, Place); is(name, String)
	if (place.desktop or name) == name then return place end
	return { screen = place.screen, about = place.about, screen_w = place.screen_w, screen_h = place.screen_h, x = place.x, y = place.y, w = place.w, h = place.h, shows = place.shows, workspace = nil,
		floats = place.floats, is_sticky = false, desktop = name }
end
--: is_function(M.on_desktop, { Place, String }, { Place })

function M.screen_of(place, screens)
	--: is(place, Place); is(screens, List(Screen))
	local by_name, by_what = nil, nil --: is(by_name, Optional(Screen)); is(by_what, Optional(Screen))
	for _, s in ipairs(screens) do
		local is_it = place.about ~= "" and s.about == place.about
		if s.name == place.screen then
			if is_it then return s end
			by_name = s
		elseif is_it and not by_what then by_what = s end
	end
	-- Prefer the same monitor on another connector to a different monitor on the same one.
	return by_what or by_name
end
--: is_function(M.screen_of, { Place, List(Screen) }, { Optional(Screen) })

function M.target(place, screens, on)
	--: is(place, Place); is(screens, List(Screen)); is(on, Screen)
	local box = { x = on.x + place.x, y = on.y + place.y, w = place.w, h = place.h } --: is(box, Box)
	-- The user may have moved it partly off the screen on purpose, but don't hide more of it than before.
	if on.w == place.screen_w and on.h == place.screen_h and shows(box, screens) >= place.shows - 0.01 then return box end
	local work = on.work
	local by = min(1, work.w / max(1, box.w), work.h / max(1, box.h))
	local w, h = floor(box.w * by), floor(box.h * by)
	return { x = max(work.x, min(box.x, work.x + work.w - w)), y = max(work.y, min(box.y, work.y + work.h - h)), w = w, h = h }
end
--: is_function(M.target, { Place, List(Screen), Screen }, { Box })

function M.is_same(a, b)
	--: is(a, Place); is(b, Optional(Place))
	if not b then return false end
	return a.screen == b.screen and a.about == b.about and a.screen_w == b.screen_w and a.screen_h == b.screen_h and a.x == b.x and a.y == b.y and a.w == b.w and a.h == b.h and a.shows == b.shows
		and a.workspace == b.workspace and a.floats == b.floats and a.is_sticky == b.is_sticky and a.desktop == b.desktop
end
--: is_function(M.is_same, { Place, Optional(Place) }, { Boolean })

function M.out(place)
	--: is(place, Place)
	local fields = { screen = place.screen, about = place.about, screen_w = place.screen_w, screen_h = place.screen_h, x = place.x, y = place.y, w = place.w, h = place.h, shows = place.shows, workspace = place.workspace,
		floats = place.floats, is_sticky = place.is_sticky, desktop = place.desktop } --: is(fields, Map(String, Json))
	return { is = "object", fields = fields }
end
--: is_function(M.out, { Place }, { Json })

function M.read(from)
	--: is(from, Optional(Json))
	if from == nil then return nil end
	local given = from
	return (attempt(function()
		local f = values.fields(given)
		local workspace, desktop = f.workspace, f.desktop
		local place = { screen = values.text(f.screen), about = values.text(f.about), screen_w = values.number(f.screen_w), screen_h = values.number(f.screen_h), x = values.number(f.x), y = values.number(f.y),
			w = values.number(f.w), h = values.number(f.h), shows = values.number(f.shows), workspace = type(workspace) == "string" and workspace or nil, floats = values.boolean(f.floats), is_sticky = values.boolean(f.is_sticky), desktop = type(desktop) == "string" and desktop or nil }
		--: is(place, Place)
		return place
	end))
end
--: is_function(M.read, { Optional(Json) }, { Optional(Place) })

return M
