-- From lua/screens/screen_light.lua. Made by tools/watched/write.lua: don't change it here.
local screen_light = require("screens.screen_light")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local Contrast_originals = weak_map() --: is(Contrast_originals, Map(screen_light.Contrast, screen_light.Contrast))
local ScreenLight_originals = weak_map() --: is(ScreenLight_originals, Map(screen_light.ScreenLight, screen_light.ScreenLight))
local ScreenLights_originals = weak_map() --: is(ScreenLights_originals, Map(screen_light.ScreenLights, screen_light.ScreenLights))

function kinds.Contrast(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "Contrast"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, screen_light.Contrast)
		return Contrast_originals[value] or value
	end, wrap = function(value)
		--: is(value, screen_light.Contrast)
		local function on() return describe() end
		local wrapped = {
			find_share = watching.called(watcher, on, "find_share", value.find_share, watching.number),
			change = watching.called_with(watcher, on, "change", value.change, watching.number, watching.nothing),
		} --: is(wrapped, screen_light.Contrast)
		Contrast_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Contrast, { Watcher }, { watching.Kind(screen_light.Contrast) })

function kinds.ScreenLight(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, screen_light.ScreenLight)
		return "ScreenLight { screen_name = " .. watching.text(watcher, "ScreenLight.screen_name").describe(value.screen_name) .. ", plug_name = " .. watching.optional(watching.text(watcher, "ScreenLight.plug_name")).describe(value.plug_name) .. ", contrast = " .. watching.optional(kinds.Contrast(watcher)).describe(value.contrast) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, screen_light.ScreenLight)
		return ScreenLight_originals[value] or value
	end, wrap = function(value)
		--: is(value, screen_light.ScreenLight)
		local function on() return describe(value) end
		local wrapped = {
			screen_name = value.screen_name,
			plug_name = value.plug_name,
			find_brightness = watching.called(watcher, on, "find_brightness", value.find_brightness, watching.number),
			change_brightness = watching.called_with(watcher, on, "change_brightness", value.change_brightness, watching.number, watching.nothing),
			contrast = watching.optional(kinds.Contrast(watcher)).wrap(value.contrast),
			follow = value.follow and watching.following(watcher, on, "follow", value.follow, watching.number) or nil,
		} --: is(wrapped, screen_light.ScreenLight)
		ScreenLight_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.ScreenLight, { Watcher }, { watching.Kind(screen_light.ScreenLight) })

function kinds.ScreenLights(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "ScreenLights"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, screen_light.ScreenLights)
		return ScreenLights_originals[value] or value
	end, wrap = function(value)
		--: is(value, screen_light.ScreenLights)
		local function on() return describe() end
		local wrapped = {
			list = watching.called(watcher, on, "list", value.list, watching.list(kinds.ScreenLight(watcher))),
		} --: is(wrapped, screen_light.ScreenLights)
		ScreenLights_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.ScreenLights, { Watcher }, { watching.Kind(screen_light.ScreenLights) })

function M.ScreenLights(value, watcher)
	--: is(value, screen_light.ScreenLights)
	--: is(watcher, Watcher)
	return kinds.ScreenLights(watcher).wrap(value)
end
--: is_function(M.ScreenLights, { screen_light.ScreenLights, Watcher }, { screen_light.ScreenLights })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M
