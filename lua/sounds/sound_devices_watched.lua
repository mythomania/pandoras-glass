-- From lua/sounds/sound_devices.lua. Made by tools/watched/write.lua: don't change it here.
local sound_devices = require("sounds.sound_devices")
local watching = require("watching")

--: local Watcher = watching.Watcher
-- What each wrapped one was, for when it's given back.
local kinds, M = {}, {}
local Plug_originals = weak_map() --: is(Plug_originals, Map(sound_devices.Plug, sound_devices.Plug))
local SoundDevice_originals = weak_map() --: is(SoundDevice_originals, Map(sound_devices.SoundDevice, sound_devices.SoundDevice))
local Playing_originals = weak_map() --: is(Playing_originals, Map(sound_devices.Playing, sound_devices.Playing))
local SoundDevices_originals = weak_map() --: is(SoundDevices_originals, Map(sound_devices.SoundDevices, sound_devices.SoundDevices))

function kinds.Level(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, sound_devices.Level)
		return "Level { volume = " .. watching.number.describe(value.volume) .. ", is_muted = " .. watching.boolean.describe(value.is_muted) .. " }"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.Level, { Watcher }, { watching.Kind(sound_devices.Level) })

function kinds.Plug(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, sound_devices.Plug)
		return "Plug { name = " .. watching.text(watcher, "Plug.name").describe(value.name) .. ", is_plugged_in = " .. watching.optional(watching.boolean).describe(value.is_plugged_in) .. ", is_used = " .. watching.boolean.describe(value.is_used) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, sound_devices.Plug)
		return Plug_originals[value] or value
	end, wrap = function(value)
		--: is(value, sound_devices.Plug)
		local function on() return describe(value) end
		local wrapped = {
			name = value.name,
			is_plugged_in = value.is_plugged_in,
			is_used = value.is_used,
			choose = watching.called(watcher, on, "choose", value.choose, watching.nothing),
		} --: is(wrapped, sound_devices.Plug)
		Plug_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Plug, { Watcher }, { watching.Kind(sound_devices.Plug) })

function kinds.SoundDevice(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, sound_devices.SoundDevice)
		return "SoundDevice { name = " .. watching.text(watcher, "SoundDevice.name").describe(value.name) .. ", is_usual = " .. watching.boolean.describe(value.is_usual) .. ", plugs = " .. watching.list(kinds.Plug(watcher)).describe(value.plugs) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, sound_devices.SoundDevice)
		return SoundDevice_originals[value] or value
	end, wrap = function(value)
		--: is(value, sound_devices.SoundDevice)
		local function on() return describe(value) end
		local wrapped = {
			name = value.name,
			is_usual = value.is_usual,
			plugs = watching.list(kinds.Plug(watcher)).wrap(value.plugs),
			find_level = watching.called(watcher, on, "find_level", value.find_level, kinds.Level(watcher)),
			change_volume = watching.called_with(watcher, on, "change_volume", value.change_volume, watching.number, watching.nothing),
			change_is_muted = watching.called_with(watcher, on, "change_is_muted", value.change_is_muted, watching.boolean, watching.nothing),
			make_usual = watching.called(watcher, on, "make_usual", value.make_usual, watching.nothing),
		} --: is(wrapped, sound_devices.SoundDevice)
		SoundDevice_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.SoundDevice, { Watcher }, { watching.Kind(sound_devices.SoundDevice) })

function kinds.Playing(watcher)
	--: is(watcher, Watcher)
	local function describe(value)
		--: is(value, sound_devices.Playing)
		return "Playing { program_name = " .. watching.optional(watching.text(watcher, "Playing.program_name")).describe(value.program_name) .. ", about = " .. watching.optional(watching.text(watcher, "Playing.about")).describe(value.about) .. " }"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, sound_devices.Playing)
		return Playing_originals[value] or value
	end, wrap = function(value)
		--: is(value, sound_devices.Playing)
		local function on() return describe(value) end
		local wrapped = {
			program_name = value.program_name,
			about = value.about,
			find_level = watching.called(watcher, on, "find_level", value.find_level, kinds.Level(watcher)),
			change_volume = watching.called_with(watcher, on, "change_volume", value.change_volume, watching.number, watching.nothing),
			change_is_muted = watching.called_with(watcher, on, "change_is_muted", value.change_is_muted, watching.boolean, watching.nothing),
			move_to = value.move_to and watching.called_with(watcher, on, "move_to", value.move_to, kinds.SoundDevice(watcher), watching.nothing) or nil,
		} --: is(wrapped, sound_devices.Playing)
		Playing_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.Playing, { Watcher }, { watching.Kind(sound_devices.Playing) })

function kinds.SomethingChanged(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "SomethingChanged"
	end
	return { describe = describe, wrap = function(value) return value end, unwrap = function(value) return value end }
end
--: is_function(kinds.SomethingChanged, { Watcher }, { watching.Kind(sound_devices.SomethingChanged) })

function kinds.SoundDevices(watcher)
	--: is(watcher, Watcher)
	local function describe()
		return "SoundDevices"
	end
	return { describe = describe, unwrap = function(value)
		--: is(value, sound_devices.SoundDevices)
		return SoundDevices_originals[value] or value
	end, wrap = function(value)
		--: is(value, sound_devices.SoundDevices)
		local function on() return describe() end
		local wrapped = {
			list_outputs = watching.called(watcher, on, "list_outputs", value.list_outputs, watching.list(kinds.SoundDevice(watcher))),
			list_inputs = watching.called(watcher, on, "list_inputs", value.list_inputs, watching.list(kinds.SoundDevice(watcher))),
			list_playing = watching.called(watcher, on, "list_playing", value.list_playing, watching.list(kinds.Playing(watcher))),
			follow = value.follow and watching.following(watcher, on, "follow", value.follow, kinds.SomethingChanged(watcher)) or nil,
		} --: is(wrapped, sound_devices.SoundDevices)
		SoundDevices_originals[wrapped] = value
		return wrapped
	end }
end
--: is_function(kinds.SoundDevices, { Watcher }, { watching.Kind(sound_devices.SoundDevices) })

function M.SoundDevices(value, watcher)
	--: is(value, sound_devices.SoundDevices)
	--: is(watcher, Watcher)
	return kinds.SoundDevices(watcher).wrap(value)
end
--: is_function(M.SoundDevices, { sound_devices.SoundDevices, Watcher }, { sound_devices.SoundDevices })

-- For the wrappers of interfaces that have these types in them.
M.kinds = kinds

return M
