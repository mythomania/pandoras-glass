-- From lua/audio_io/sound_devices.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local sound_devices = require("audio_io.sound_devices")
local results = require("results")
local call_observer = require("call_observer")

--: Plug_choose = { does = "sound_devices.Plug.choose", on = sound_devices.Plug, result = Optional(results.Result(results.NoValue)) }
--: Levels_find_level = { does = "sound_devices.Levels.find_level", on = sound_devices.Levels, result = Optional(results.Result(sound_devices.Level)) }
--: Levels_change_volume = { does = "sound_devices.Levels.change_volume", on = sound_devices.Levels, given = Number, result = Optional(results.Result(results.NoValue)) }
--: Levels_change_is_muted = { does = "sound_devices.Levels.change_is_muted", on = sound_devices.Levels, given = Boolean, result = Optional(results.Result(results.NoValue)) }
--: SoundDevice_make_usual = { does = "sound_devices.SoundDevice.make_usual", on = sound_devices.SoundDevice, result = Optional(results.Result(results.NoValue)) }
--: Playing_move_to = { does = "sound_devices.Playing.move_to", on = sound_devices.Playing, given = sound_devices.SoundDevice, result = Optional(results.Result(results.NoValue)) }
--: Recording_stop = { does = "sound_devices.Recording.stop", on = sound_devices.Recording, result = Optional(results.Result(results.NoValue)) }
--: SoundDevices_list_outputs = { does = "sound_devices.SoundDevices.list_outputs", on = sound_devices.SoundDevices, result = Optional(results.Result(List(sound_devices.SoundDevice))) }
--: SoundDevices_list_inputs = { does = "sound_devices.SoundDevices.list_inputs", on = sound_devices.SoundDevices, result = Optional(results.Result(List(sound_devices.SoundDevice))) }
--: SoundDevices_list_playing = { does = "sound_devices.SoundDevices.list_playing", on = sound_devices.SoundDevices, result = Optional(results.Result(List(sound_devices.Playing))) }
--: SoundDevices_list_recording = { does = "sound_devices.SoundDevices.list_recording", on = sound_devices.SoundDevices, result = Optional(results.Result(call_observer.ObservedWithDataLosses(List(sound_devices.Recording)))) }
--: SoundDevices_follow = { does = "sound_devices.SoundDevices.follow", on = sound_devices.SoundDevices, heard = Optional(call_observer.SubscriptionEvent(sound_devices.SomethingChanged)) }
--: Call = OneOf(Plug_choose, Levels_find_level, Levels_change_volume, Levels_change_is_muted, SoundDevice_make_usual, Playing_move_to, Recording_stop, SoundDevices_list_outputs, SoundDevices_list_inputs, SoundDevices_list_playing, SoundDevices_list_recording, SoundDevices_follow)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { Plug = Optional(Function({ sound_devices.Plug }, {})), Levels = Optional(Function({ sound_devices.Levels }, {})), SoundDevice = Optional(Function({ sound_devices.SoundDevice }, {})), Playing = Optional(Function({ sound_devices.Playing }, {})), Recording = Optional(Function({ sound_devices.Recording }, {})), SoundDevices = Optional(Function({ sound_devices.SoundDevices }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Plug_originals = weak_map() --: is(Plug_originals, Map(sound_devices.Plug, sound_devices.Plug))
local Levels_originals = weak_map() --: is(Levels_originals, Map(sound_devices.Levels, sound_devices.Levels))
local SoundDevice_originals = weak_map() --: is(SoundDevice_originals, Map(sound_devices.SoundDevice, sound_devices.SoundDevice))
local Playing_originals = weak_map() --: is(Playing_originals, Map(sound_devices.Playing, sound_devices.Playing))
local Recording_originals = weak_map() --: is(Recording_originals, Map(sound_devices.Recording, sound_devices.Recording))
local SoundDevices_originals = weak_map() --: is(SoundDevices_originals, Map(sound_devices.SoundDevices, sound_devices.SoundDevices))

function kinds.Level(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(sound_devices.Level, sound_devices.Level))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Level(value)
	--: is(value, sound_devices.Level)
	--: returns(String)
	return call_observer.format_record("Level", call_observer.format_field("volume", call_observer.text_from_number(value.volume)) .. call_observer.format_field("is_muted", call_observer.text_from_boolean(value.is_muted)))
end

function kinds.Plug(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sound_devices.Plug, sound_devices.Plug))
	local function unwrap(value)
		--: is(value, sound_devices.Plug)
		--: returns(sound_devices.Plug)
		return Plug_originals[value] or value
	end
	local function wrap(value)
		--: is(value, sound_devices.Plug)
		--: returns(sound_devices.Plug)
		local own_choose = value.choose
		local kept = {} --: is(kept, List(sound_devices.Plug))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			is_plugged_in = value.is_plugged_in,
			is_used = value.is_used,
			choose = call_observer.wrap_async_function(own_choose, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "sound_devices.Plug.choose", on = on(), result = result } --: is(call, Plug_choose)
				return call
			end),
		} --: is(wrapped, sound_devices.Plug)
		kept[1] = wrapped
		Plug_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Plug(value)
	--: is(value, sound_devices.Plug)
	--: returns(String)
	return call_observer.format_record("Plug", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("is_plugged_in", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_plugged_in)) .. call_observer.format_field("is_used", call_observer.text_from_boolean(value.is_used)))
end
function walks.Plug(value, visitor)
	--: is(value, sound_devices.Plug)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Plug
	if take then take(value) end
end

function kinds.Levels(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sound_devices.Levels, sound_devices.Levels))
	local function unwrap(value)
		--: is(value, sound_devices.Levels)
		--: returns(sound_devices.Levels)
		return Levels_originals[value] or value
	end
	local function wrap(value)
		--: is(value, sound_devices.Levels)
		--: returns(sound_devices.Levels)
		local own_find_level = value.find_level
		local own_change_volume = value.change_volume
		local own_change_is_muted = value.change_is_muted
		local kept = {} --: is(kept, List(sound_devices.Levels))
		local function on() return kept[1] or value end
		local wrapped = {
			find_level = call_observer.wrap_async_function(own_find_level, kinds.Level(watcher), watcher.began, function(result)
				local call = { does = "sound_devices.Levels.find_level", on = on(), result = result } --: is(call, Levels_find_level)
				return call
			end),
			change_volume = function(given, told)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_change_volume(call_observer.number_wrapper.unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "sound_devices.Levels.change_volume", on = on(), given = given_noted, result = result } --: is(call, Levels_change_volume)
				return call
			end)(told)
		end,
			change_is_muted = own_change_is_muted and function(given, told)
			local given_noted = call_observer.boolean_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_change_is_muted(call_observer.boolean_wrapper.unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "sound_devices.Levels.change_is_muted", on = on(), given = given_noted, result = result } --: is(call, Levels_change_is_muted)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, sound_devices.Levels)
		kept[1] = wrapped
		Levels_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Levels(_)
	--: is(_, sound_devices.Levels)
	--: returns(String)
	return "Levels"
end
function walks.Levels(value, visitor)
	--: is(value, sound_devices.Levels)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Levels
	if take then take(value) end
end

function kinds.SoundDevice(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sound_devices.SoundDevice, sound_devices.SoundDevice))
	local function unwrap(value)
		--: is(value, sound_devices.SoundDevice)
		--: returns(sound_devices.SoundDevice)
		return SoundDevice_originals[value] or value
	end
	local function wrap(value)
		--: is(value, sound_devices.SoundDevice)
		--: returns(sound_devices.SoundDevice)
		local own_make_usual = value.make_usual
		local kept = {} --: is(kept, List(sound_devices.SoundDevice))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			is_usual = value.is_usual,
			plugs = call_observer.create_list_wrapper(kinds.Plug(watcher)).wrap(value.plugs),
			levels = call_observer.create_optional_wrapper(kinds.Levels(watcher)).wrap(value.levels),
			make_usual = own_make_usual and call_observer.wrap_async_function(own_make_usual, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "sound_devices.SoundDevice.make_usual", on = on(), result = result } --: is(call, SoundDevice_make_usual)
				return call
			end) or nil,
		} --: is(wrapped, sound_devices.SoundDevice)
		kept[1] = wrapped
		SoundDevice_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SoundDevice(value)
	--: is(value, sound_devices.SoundDevice)
	--: returns(String)
	return call_observer.format_record("SoundDevice", call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("is_usual", call_observer.text_from_boolean(value.is_usual)) .. call_observer.format_field("plugs", call_observer.create_list_formatter(texts.Plug)(value.plugs)) .. call_observer.format_field("levels", call_observer.create_optional_formatter(texts.Levels)(value.levels)))
end
function walks.SoundDevice(value, visitor)
	--: is(value, sound_devices.SoundDevice)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.SoundDevice
	if take then take(value) end
	call_observer.walk_list(walks.Plug)(value.plugs, visitor)
	call_observer.walk_optional(walks.Levels)(value.levels, visitor)
end

function kinds.Playing(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sound_devices.Playing, sound_devices.Playing))
	local function unwrap(value)
		--: is(value, sound_devices.Playing)
		--: returns(sound_devices.Playing)
		return Playing_originals[value] or value
	end
	local function wrap(value)
		--: is(value, sound_devices.Playing)
		--: returns(sound_devices.Playing)
		local own_move_to = value.move_to
		local kept = {} --: is(kept, List(sound_devices.Playing))
		local function on() return kept[1] or value end
		local wrapped = {
			program_name = value.program_name,
			about = value.about,
			levels = call_observer.create_optional_wrapper(kinds.Levels(watcher)).wrap(value.levels),
			move_to = own_move_to and function(given, told)
			local given_noted = kinds.SoundDevice(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_move_to(kinds.SoundDevice(watcher).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "sound_devices.Playing.move_to", on = on(), given = given_noted, result = result } --: is(call, Playing_move_to)
				return call
			end)(told)
		end or nil,
		} --: is(wrapped, sound_devices.Playing)
		kept[1] = wrapped
		Playing_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Playing(value)
	--: is(value, sound_devices.Playing)
	--: returns(String)
	return call_observer.format_record("Playing", call_observer.format_field("program_name", call_observer.create_optional_formatter(call_observer.quote_text)(value.program_name)) .. call_observer.format_field("about", call_observer.create_optional_formatter(call_observer.quote_text)(value.about)) .. call_observer.format_field("levels", call_observer.create_optional_formatter(texts.Levels)(value.levels)))
end
function walks.Playing(value, visitor)
	--: is(value, sound_devices.Playing)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Playing
	if take then take(value) end
	call_observer.walk_optional(walks.Levels)(value.levels, visitor)
end

function kinds.Recording(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sound_devices.Recording, sound_devices.Recording))
	local function unwrap(value)
		--: is(value, sound_devices.Recording)
		--: returns(sound_devices.Recording)
		return Recording_originals[value] or value
	end
	local function wrap(value)
		--: is(value, sound_devices.Recording)
		--: returns(sound_devices.Recording)
		local own_stop = value.stop
		local kept = {} --: is(kept, List(sound_devices.Recording))
		local function on() return kept[1] or value end
		local wrapped = {
			program_name = value.program_name,
			about = value.about,
			from_name = value.from_name,
			is_of_output = value.is_of_output,
			stop = own_stop and call_observer.wrap_async_function(own_stop, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "sound_devices.Recording.stop", on = on(), result = result } --: is(call, Recording_stop)
				return call
			end) or nil,
		} --: is(wrapped, sound_devices.Recording)
		kept[1] = wrapped
		Recording_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Recording(value)
	--: is(value, sound_devices.Recording)
	--: returns(String)
	return call_observer.format_record("Recording", call_observer.format_field("program_name", call_observer.create_optional_formatter(call_observer.quote_text)(value.program_name)) .. call_observer.format_field("about", call_observer.create_optional_formatter(call_observer.quote_text)(value.about)) .. call_observer.format_field("from_name", call_observer.create_optional_formatter(call_observer.quote_text)(value.from_name)) .. call_observer.format_field("is_of_output", call_observer.create_optional_formatter(call_observer.text_from_boolean)(value.is_of_output)))
end
function walks.Recording(value, visitor)
	--: is(value, sound_devices.Recording)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Recording
	if take then take(value) end
end

function kinds.SomethingChanged(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(sound_devices.SomethingChanged, sound_devices.SomethingChanged))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.SomethingChanged(_)
	--: is(_, sound_devices.SomethingChanged)
	--: returns(String)
	return "SomethingChanged"
end

function kinds.SoundDevices(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sound_devices.SoundDevices, sound_devices.SoundDevices))
	local function unwrap(value)
		--: is(value, sound_devices.SoundDevices)
		--: returns(sound_devices.SoundDevices)
		return SoundDevices_originals[value] or value
	end
	local function wrap(value)
		--: is(value, sound_devices.SoundDevices)
		--: returns(sound_devices.SoundDevices)
		local own_list_outputs = value.list_outputs
		local own_list_inputs = value.list_inputs
		local own_list_playing = value.list_playing
		local own_list_recording = value.list_recording
		local own_follow = value.follow
		local kept = {} --: is(kept, List(sound_devices.SoundDevices))
		local function on() return kept[1] or value end
		local wrapped = {
			list_outputs = call_observer.wrap_async_function(own_list_outputs, call_observer.create_list_wrapper(kinds.SoundDevice(watcher)), watcher.began, function(result)
				local call = { does = "sound_devices.SoundDevices.list_outputs", on = on(), result = result } --: is(call, SoundDevices_list_outputs)
				return call
			end),
			list_inputs = call_observer.wrap_async_function(own_list_inputs, call_observer.create_list_wrapper(kinds.SoundDevice(watcher)), watcher.began, function(result)
				local call = { does = "sound_devices.SoundDevices.list_inputs", on = on(), result = result } --: is(call, SoundDevices_list_inputs)
				return call
			end),
			list_playing = call_observer.wrap_async_function(own_list_playing, call_observer.create_list_wrapper(kinds.Playing(watcher)), watcher.began, function(result)
				local call = { does = "sound_devices.SoundDevices.list_playing", on = on(), result = result } --: is(call, SoundDevices_list_playing)
				return call
			end),
			list_recording = call_observer.wrap_async_function(own_list_recording, call_observer.create_with_data_losses_wrapper(call_observer.create_list_wrapper(kinds.Recording(watcher))), watcher.began, function(result)
				local call = { does = "sound_devices.SoundDevices.list_recording", on = on(), result = result } --: is(call, SoundDevices_list_recording)
				return call
			end),
			follow = own_follow and call_observer.wrap_subscription(own_follow, kinds.SomethingChanged(watcher), watcher.began, function(heard)
				local call = { does = "sound_devices.SoundDevices.follow", on = on(), heard = heard } --: is(call, SoundDevices_follow)
				return call
			end) or nil,
		} --: is(wrapped, sound_devices.SoundDevices)
		kept[1] = wrapped
		SoundDevices_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SoundDevices(_)
	--: is(_, sound_devices.SoundDevices)
	--: returns(String)
	return "SoundDevices"
end
function walks.SoundDevices(value, visitor)
	--: is(value, sound_devices.SoundDevices)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.SoundDevices
	if take then take(value) end
end

function M.Plug(value, watcher)
	--: is(value, sound_devices.Plug)
	--: is(watcher, Watcher)
	--: returns(sound_devices.Plug)
	return kinds.Plug(watcher).wrap(value)
end

function M.Levels(value, watcher)
	--: is(value, sound_devices.Levels)
	--: is(watcher, Watcher)
	--: returns(sound_devices.Levels)
	return kinds.Levels(watcher).wrap(value)
end

function M.SoundDevice(value, watcher)
	--: is(value, sound_devices.SoundDevice)
	--: is(watcher, Watcher)
	--: returns(sound_devices.SoundDevice)
	return kinds.SoundDevice(watcher).wrap(value)
end

function M.Playing(value, watcher)
	--: is(value, sound_devices.Playing)
	--: is(watcher, Watcher)
	--: returns(sound_devices.Playing)
	return kinds.Playing(watcher).wrap(value)
end

function M.Recording(value, watcher)
	--: is(value, sound_devices.Recording)
	--: is(watcher, Watcher)
	--: returns(sound_devices.Recording)
	return kinds.Recording(watcher).wrap(value)
end

function M.SoundDevices(value, watcher)
	--: is(value, sound_devices.SoundDevices)
	--: is(watcher, Watcher)
	--: returns(sound_devices.SoundDevices)
	return kinds.SoundDevices(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "sound_devices.Plug.choose" then
		walks.Plug(call.on, visitor)
	elseif call.does == "sound_devices.Levels.find_level" then
		walks.Levels(call.on, visitor)
	elseif call.does == "sound_devices.Levels.change_volume" then
		walks.Levels(call.on, visitor)
	elseif call.does == "sound_devices.Levels.change_is_muted" then
		walks.Levels(call.on, visitor)
	elseif call.does == "sound_devices.SoundDevice.make_usual" then
		walks.SoundDevice(call.on, visitor)
	elseif call.does == "sound_devices.Playing.move_to" then
		walks.Playing(call.on, visitor)
		walks.SoundDevice(call.given, visitor)
	elseif call.does == "sound_devices.Recording.stop" then
		walks.Recording(call.on, visitor)
	elseif call.does == "sound_devices.SoundDevices.list_outputs" then
		walks.SoundDevices(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.SoundDevice))(call.result, visitor)
	elseif call.does == "sound_devices.SoundDevices.list_inputs" then
		walks.SoundDevices(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.SoundDevice))(call.result, visitor)
	elseif call.does == "sound_devices.SoundDevices.list_playing" then
		walks.SoundDevices(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Playing))(call.result, visitor)
	elseif call.does == "sound_devices.SoundDevices.list_recording" then
		walks.SoundDevices(call.on, visitor)
		call_observer.walk_result(call_observer.walk_with_data_losses(call_observer.walk_list(walks.Recording)))(call.result, visitor)
	else
		walks.SoundDevices(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "sound_devices.Plug.choose" then
		return texts.Plug(call.on) .. ": choose()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "sound_devices.Levels.find_level" then
		return texts.Levels(call.on) .. ": find_level()" .. call_observer.create_result_formatter(texts.Level)(call.result)
	elseif call.does == "sound_devices.Levels.change_volume" then
		return texts.Levels(call.on) .. ": change_volume(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "sound_devices.Levels.change_is_muted" then
		return texts.Levels(call.on) .. ": change_is_muted(" .. call_observer.text_from_boolean(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "sound_devices.SoundDevice.make_usual" then
		return texts.SoundDevice(call.on) .. ": make_usual()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "sound_devices.Playing.move_to" then
		return texts.Playing(call.on) .. ": move_to(" .. texts.SoundDevice(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "sound_devices.Recording.stop" then
		return texts.Recording(call.on) .. ": stop()" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "sound_devices.SoundDevices.list_outputs" then
		return texts.SoundDevices(call.on) .. ": list_outputs()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.SoundDevice))(call.result)
	elseif call.does == "sound_devices.SoundDevices.list_inputs" then
		return texts.SoundDevices(call.on) .. ": list_inputs()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.SoundDevice))(call.result)
	elseif call.does == "sound_devices.SoundDevices.list_playing" then
		return texts.SoundDevices(call.on) .. ": list_playing()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Playing))(call.result)
	elseif call.does == "sound_devices.SoundDevices.list_recording" then
		return texts.SoundDevices(call.on) .. ": list_recording()" .. call_observer.create_result_formatter(call_observer.create_with_data_losses_formatter(call_observer.create_list_formatter(texts.Recording)))(call.result)
	else
		return texts.SoundDevices(call.on) .. ": follow()" .. call_observer.create_subscription_event_formatter(texts.SomethingChanged)(call.heard)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
