-- From lua/screens/screens.lua. Made by tools/watched/write.lua: don't change it here.
local screens = require("screens.screens")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local Screens_originals = weak_map() --: is(Screens_originals, Map(screens.Screens, screens.Screens))
local Trial_originals = weak_map() --: is(Trial_originals, Map(screens.Trial, screens.Trial))

function kinds.Turn(watcher)
	--: is(watcher, Watcher)
	return { describe = function(value)
		--: is(value, screens.Turn)
		return ('%q'):format(value)
	end, wrap = function(value)
		--: is(value, screens.Turn)
		return value
	end, unwrap = function(value)
		--: is(value, screens.Turn)
		return value
	end }
end
--: is_function(kinds.Turn, { Watcher }, { watching.Kind(screens.Turn) })

function kinds.Mode(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, screens.Mode)
		return "Mode { width_pixels = " .. watching.number.describe(value.width_pixels) .. ", height_pixels = " .. watching.number.describe(value.height_pixels) .. ", refreshes_per_second = " .. watching.number.describe(value.refreshes_per_second) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Mode, { Watcher }, { watching.Kind(screens.Mode) })

function kinds.Shown(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, screens.Shown)
		return "Shown { mode = " .. kinds.Mode(watcher).describe(value.mode) .. ", x = " .. watching.number.describe(value.x) .. ", y = " .. watching.number.describe(value.y) .. ", scale = " .. watching.number.describe(value.scale) .. ", turned = " .. kinds.Turn(watcher).describe(value.turned) .. ", is_mirrored = " .. watching.boolean.describe(value.is_mirrored) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Shown, { Watcher }, { watching.Kind(screens.Shown) })

function kinds.Screen(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, screens.Screen)
		return "Screen { name = " .. watching.text(watcher, "Screen.name").describe(value.name) .. ", model = " .. watching.optional(watching.text(watcher, "Screen.model")).describe(value.model) .. ", width_mm = " .. watching.optional(watching.number).describe(value.width_mm) .. ", height_mm = " .. watching.optional(watching.number).describe(value.height_mm) .. ", modes = " .. watching.list(kinds.Mode(watcher)).describe(value.modes) .. ", shown = " .. watching.optional(kinds.Shown(watcher)).describe(value.shown) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Screen, { Watcher }, { watching.Kind(screens.Screen) })

function kinds.Placement(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, screens.Placement)
		return "Placement { screen = " .. kinds.Screen(watcher).describe(value.screen) .. ", shown = " .. watching.optional(kinds.Shown(watcher)).describe(value.shown) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Placement, { Watcher }, { watching.Kind(screens.Placement) })

function kinds.Screens(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Screens"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, screens.Screens)
		return Screens_originals[value] or value
	end, wrap = function(value)
		--: is(value, screens.Screens)
		local function on() return describe() end
		local wrapped = {
			list = watching.called(watcher, on, "list", value.list, watching.list(kinds.Screen(watcher))),
			arrange = watching.called_with(watcher, on, "arrange", value.arrange, watching.list(kinds.Placement(watcher)), watching.nothing),
			check = value.check and watching.called_with(watcher, on, "check", value.check, watching.list(kinds.Placement(watcher)), watching.nothing) or nil,
			follow = value.follow and watching.following(watcher, on, "follow", value.follow, watching.list(kinds.Screen(watcher))) or nil,
		} --: is(wrapped, screens.Screens)
		Screens_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Screens, { Watcher }, { watching.Kind(screens.Screens) })

function kinds.Trial(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Trial"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, screens.Trial)
		return Trial_originals[value] or value
	end, wrap = function(value)
		--: is(value, screens.Trial)
		local function on() return describe() end
		local wrapped = {
			keep = watching.called(watcher, on, "keep", value.keep, watching.nothing),
			put_back = watching.called(watcher, on, "put_back", value.put_back, watching.nothing),
		} --: is(wrapped, screens.Trial)
		Trial_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Trial, { Watcher }, { watching.Kind(screens.Trial) })

function M.Screens(value, watcher)
	--: is(value, screens.Screens)
	--: is(watcher, Watcher)
	return kinds.Screens(watcher).wrap(value)
end
--: is_function(M.Screens, { screens.Screens, Watcher }, { screens.Screens })

function M.Trial(value, watcher)
	--: is(value, screens.Trial)
	--: is(watcher, Watcher)
	return kinds.Trial(watcher).wrap(value)
end
--: is_function(M.Trial, { screens.Trial, Watcher }, { screens.Trial })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M
