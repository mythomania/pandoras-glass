-- From lua/audio_io/pcm_stream.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local pcm_stream = require("audio_io.pcm_stream")
local results = require("results")
local call_observer = require("call_observer")

--: PcmStream_set_delay = { does = "pcm_stream.PcmStream.set_delay", on = pcm_stream.PcmStream, given = Number, result = Optional(results.Result(results.NoValue)) }
--: PcmStream_close = { does = "pcm_stream.PcmStream.close", on = pcm_stream.PcmStream }
--: PlaybackStream_subscribe = { does = "pcm_stream.PlaybackStream.subscribe", on = pcm_stream.PlaybackStream, heard = Optional(call_observer.SubscriptionEvent(pcm_stream.PlaybackEvent)) }
--: PlaybackStream_set_delay = { does = "pcm_stream.PlaybackStream.set_delay", on = pcm_stream.PlaybackStream, given = Number, result = Optional(results.Result(results.NoValue)) }
--: PlaybackStream_close = { does = "pcm_stream.PlaybackStream.close", on = pcm_stream.PlaybackStream }
--: CaptureStream_subscribe = { does = "pcm_stream.CaptureStream.subscribe", on = pcm_stream.CaptureStream, heard = Optional(call_observer.SubscriptionEvent(pcm_stream.CaptureEvent)) }
--: CaptureStream_set_delay = { does = "pcm_stream.CaptureStream.set_delay", on = pcm_stream.CaptureStream, given = Number, result = Optional(results.Result(results.NoValue)) }
--: CaptureStream_close = { does = "pcm_stream.CaptureStream.close", on = pcm_stream.CaptureStream }
--: PlaybackDevice_open_stream = { does = "pcm_stream.PlaybackDevice.open_stream", on = pcm_stream.PlaybackDevice, given = pcm_stream.PcmStreamOptions, result = Optional(results.Result(pcm_stream.PlaybackStream)) }
--: CaptureDevice_open_stream = { does = "pcm_stream.CaptureDevice.open_stream", on = pcm_stream.CaptureDevice, given = pcm_stream.PcmStreamOptions, result = Optional(results.Result(pcm_stream.CaptureStream)) }
--: Call = OneOf(PcmStream_set_delay, PcmStream_close, PlaybackStream_subscribe, PlaybackStream_set_delay, PlaybackStream_close, CaptureStream_subscribe, CaptureStream_set_delay, CaptureStream_close, PlaybackDevice_open_stream, CaptureDevice_open_stream)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { PcmStream = Optional(Function({ pcm_stream.PcmStream }, {})), PlaybackStream = Optional(Function({ pcm_stream.PlaybackStream }, {})), CaptureStream = Optional(Function({ pcm_stream.CaptureStream }, {})), PlaybackDevice = Optional(Function({ pcm_stream.PlaybackDevice }, {})), CaptureDevice = Optional(Function({ pcm_stream.CaptureDevice }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local PcmStream_originals = weak_map() --: is(PcmStream_originals, Map(pcm_stream.PcmStream, pcm_stream.PcmStream))
local PlaybackStream_originals = weak_map() --: is(PlaybackStream_originals, Map(pcm_stream.PlaybackStream, pcm_stream.PlaybackStream))
local CaptureStream_originals = weak_map() --: is(CaptureStream_originals, Map(pcm_stream.CaptureStream, pcm_stream.CaptureStream))
local PlaybackDevice_originals = weak_map() --: is(PlaybackDevice_originals, Map(pcm_stream.PlaybackDevice, pcm_stream.PlaybackDevice))
local CaptureDevice_originals = weak_map() --: is(CaptureDevice_originals, Map(pcm_stream.CaptureDevice, pcm_stream.CaptureDevice))

function kinds.PcmStreamOptions(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(pcm_stream.PcmStreamOptions, pcm_stream.PcmStreamOptions))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PcmStreamOptions(value)
	--: is(value, pcm_stream.PcmStreamOptions)
	--: returns(String)
	return call_observer.format_record("PcmStreamOptions", call_observer.format_field("channels", call_observer.text_from_number(value.channels)) .. call_observer.format_field("max_delay_ms", call_observer.text_from_number(value.max_delay_ms)))
end

function kinds.PcmStream(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(pcm_stream.PcmStream, pcm_stream.PcmStream))
	local function unwrap(value)
		--: is(value, pcm_stream.PcmStream)
		--: returns(pcm_stream.PcmStream)
		return PcmStream_originals[value] or value
	end
	local function wrap(value)
		--: is(value, pcm_stream.PcmStream)
		--: returns(pcm_stream.PcmStream)
		local own_set_delay = value.set_delay
		local own_close = value.close
		local kept = {} --: is(kept, List(pcm_stream.PcmStream))
		local function on() return kept[1] or value end
		local wrapped = {
			samples_per_second = value.samples_per_second,
			channels = value.channels,
			has_exclusive_access = value.has_exclusive_access,
			get_delay_samples = value.get_delay_samples,
			is_delay_complete = value.is_delay_complete,
			set_delay = own_set_delay and function(given, told)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_set_delay(call_observer.number_wrapper.unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "pcm_stream.PcmStream.set_delay", on = on(), given = given_noted, result = result } --: is(call, PcmStream_set_delay)
				return call
			end)(told)
		end or nil,
			close = function()
			local call = { does = "pcm_stream.PcmStream.close", on = on() } --: is(call, PcmStream_close)
			watcher.began(call)
			own_close()
		end,
		} --: is(wrapped, pcm_stream.PcmStream)
		kept[1] = wrapped
		PcmStream_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.PcmStream(value)
	--: is(value, pcm_stream.PcmStream)
	--: returns(String)
	return call_observer.format_record("PcmStream", call_observer.format_field("samples_per_second", call_observer.text_from_number(value.samples_per_second)) .. call_observer.format_field("channels", call_observer.text_from_number(value.channels)) .. call_observer.format_field("has_exclusive_access", call_observer.text_from_boolean(value.has_exclusive_access)))
end
function walks.PcmStream(value, visitor)
	--: is(value, pcm_stream.PcmStream)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.PcmStream
	if take then take(value) end
end

function kinds.Writable(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(pcm_stream.Writable, pcm_stream.Writable))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Writable(value)
	--: is(value, pcm_stream.Writable)
	--: returns(String)
	return call_observer.format_record("Writable", call_observer.format_field("writable_samples", call_observer.text_from_number(value.writable_samples)))
end

function kinds.Underrun(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(pcm_stream.Underrun, pcm_stream.Underrun))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Underrun(value)
	--: is(value, pcm_stream.Underrun)
	--: returns(String)
	return call_observer.format_record("Underrun", call_observer.format_field("lost_samples", call_observer.create_optional_formatter(call_observer.text_from_number)(value.lost_samples)))
end

function kinds.PlaybackEvent(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(pcm_stream.PlaybackEvent, pcm_stream.PlaybackEvent))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PlaybackEvent(value)
	--: is(value, pcm_stream.PlaybackEvent)
	--: returns(String)
		if value.discriminator == "writable" then return texts.Writable(value)
		else return texts.Underrun(value) end
end

function kinds.PlaybackStream(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(pcm_stream.PlaybackStream, pcm_stream.PlaybackStream))
	local function unwrap(value)
		--: is(value, pcm_stream.PlaybackStream)
		--: returns(pcm_stream.PlaybackStream)
		return PlaybackStream_originals[value] or value
	end
	local function wrap(value)
		--: is(value, pcm_stream.PlaybackStream)
		--: returns(pcm_stream.PlaybackStream)
		local own_subscribe = value.subscribe
		local own_set_delay = value.set_delay
		local own_close = value.close
		local kept = {} --: is(kept, List(pcm_stream.PlaybackStream))
		local function on() return kept[1] or value end
		local wrapped = {
			samples_per_second = value.samples_per_second,
			channels = value.channels,
			has_exclusive_access = value.has_exclusive_access,
			subscribe = call_observer.wrap_subscription_selectively(own_subscribe, kinds.PlaybackEvent(watcher), watcher.began, function(heard)
				local call = { does = "pcm_stream.PlaybackStream.subscribe", on = on(), heard = heard } --: is(call, PlaybackStream_subscribe)
				return call
			end, function(value) return value.discriminator ~= "writable" end),
			write = value.write,
			mark_samples_complete = value.mark_samples_complete,
			get_delay_samples = value.get_delay_samples,
			is_delay_complete = value.is_delay_complete,
			set_delay = own_set_delay and function(given, told)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_set_delay(call_observer.number_wrapper.unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "pcm_stream.PlaybackStream.set_delay", on = on(), given = given_noted, result = result } --: is(call, PlaybackStream_set_delay)
				return call
			end)(told)
		end or nil,
			close = function()
			local call = { does = "pcm_stream.PlaybackStream.close", on = on() } --: is(call, PlaybackStream_close)
			watcher.began(call)
			own_close()
		end,
		} --: is(wrapped, pcm_stream.PlaybackStream)
		kept[1] = wrapped
		PlaybackStream_originals[wrapped] = value
		PcmStream_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.PlaybackStream(value)
	--: is(value, pcm_stream.PlaybackStream)
	--: returns(String)
	return call_observer.format_record("PlaybackStream", call_observer.format_field("samples_per_second", call_observer.text_from_number(value.samples_per_second)) .. call_observer.format_field("channels", call_observer.text_from_number(value.channels)) .. call_observer.format_field("has_exclusive_access", call_observer.text_from_boolean(value.has_exclusive_access)))
end
function walks.PlaybackStream(value, visitor)
	--: is(value, pcm_stream.PlaybackStream)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.PlaybackStream
	if take then take(value) end
end

function kinds.CapturedSamples(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(pcm_stream.CapturedSamples, pcm_stream.CapturedSamples))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.CapturedSamples(value)
	--: is(value, pcm_stream.CapturedSamples)
	--: returns(String)
	return call_observer.format_record("CapturedSamples", call_observer.format_field("sample_count", call_observer.text_from_number(value.sample_count)))
end

function kinds.Overrun(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(pcm_stream.Overrun, pcm_stream.Overrun))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Overrun(value)
	--: is(value, pcm_stream.Overrun)
	--: returns(String)
	return call_observer.format_record("Overrun", call_observer.format_field("lost_samples", call_observer.create_optional_formatter(call_observer.text_from_number)(value.lost_samples)))
end

function kinds.CaptureEvent(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(pcm_stream.CaptureEvent, pcm_stream.CaptureEvent))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.CaptureEvent(value)
	--: is(value, pcm_stream.CaptureEvent)
	--: returns(String)
		if value.discriminator == "samples" then return texts.CapturedSamples(value)
		else return texts.Overrun(value) end
end

function kinds.CaptureStream(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(pcm_stream.CaptureStream, pcm_stream.CaptureStream))
	local function unwrap(value)
		--: is(value, pcm_stream.CaptureStream)
		--: returns(pcm_stream.CaptureStream)
		return CaptureStream_originals[value] or value
	end
	local function wrap(value)
		--: is(value, pcm_stream.CaptureStream)
		--: returns(pcm_stream.CaptureStream)
		local own_subscribe = value.subscribe
		local own_set_delay = value.set_delay
		local own_close = value.close
		local kept = {} --: is(kept, List(pcm_stream.CaptureStream))
		local function on() return kept[1] or value end
		local wrapped = {
			samples_per_second = value.samples_per_second,
			channels = value.channels,
			has_exclusive_access = value.has_exclusive_access,
			subscribe = call_observer.wrap_subscription_selectively(own_subscribe, kinds.CaptureEvent(watcher), watcher.began, function(heard)
				local call = { does = "pcm_stream.CaptureStream.subscribe", on = on(), heard = heard } --: is(call, CaptureStream_subscribe)
				return call
			end, function(value) return value.discriminator ~= "samples" end),
			get_delay_samples = value.get_delay_samples,
			is_delay_complete = value.is_delay_complete,
			set_delay = own_set_delay and function(given, told)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_set_delay(call_observer.number_wrapper.unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "pcm_stream.CaptureStream.set_delay", on = on(), given = given_noted, result = result } --: is(call, CaptureStream_set_delay)
				return call
			end)(told)
		end or nil,
			close = function()
			local call = { does = "pcm_stream.CaptureStream.close", on = on() } --: is(call, CaptureStream_close)
			watcher.began(call)
			own_close()
		end,
		} --: is(wrapped, pcm_stream.CaptureStream)
		kept[1] = wrapped
		CaptureStream_originals[wrapped] = value
		PcmStream_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.CaptureStream(value)
	--: is(value, pcm_stream.CaptureStream)
	--: returns(String)
	return call_observer.format_record("CaptureStream", call_observer.format_field("samples_per_second", call_observer.text_from_number(value.samples_per_second)) .. call_observer.format_field("channels", call_observer.text_from_number(value.channels)) .. call_observer.format_field("has_exclusive_access", call_observer.text_from_boolean(value.has_exclusive_access)))
end
function walks.CaptureStream(value, visitor)
	--: is(value, pcm_stream.CaptureStream)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.CaptureStream
	if take then take(value) end
end

function kinds.PlaybackDevice(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(pcm_stream.PlaybackDevice, pcm_stream.PlaybackDevice))
	local function unwrap(value)
		--: is(value, pcm_stream.PlaybackDevice)
		--: returns(pcm_stream.PlaybackDevice)
		return PlaybackDevice_originals[value] or value
	end
	local function wrap(value)
		--: is(value, pcm_stream.PlaybackDevice)
		--: returns(pcm_stream.PlaybackDevice)
		local own_open_stream = value.open_stream
		local kept = {} --: is(kept, List(pcm_stream.PlaybackDevice))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			open_stream = function(given, told)
			local given_noted = kinds.PcmStreamOptions(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_open_stream(kinds.PcmStreamOptions(watcher).unwrap(given), own_told) end, kinds.PlaybackStream(watcher), watcher.began, function(result)
				local call = { does = "pcm_stream.PlaybackDevice.open_stream", on = on(), given = given_noted, result = result } --: is(call, PlaybackDevice_open_stream)
				return call
			end)(told)
		end,
		} --: is(wrapped, pcm_stream.PlaybackDevice)
		kept[1] = wrapped
		PlaybackDevice_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.PlaybackDevice(value)
	--: is(value, pcm_stream.PlaybackDevice)
	--: returns(String)
	return call_observer.format_record("PlaybackDevice", call_observer.format_field("name", call_observer.quote_text(value.name)))
end
function walks.PlaybackDevice(value, visitor)
	--: is(value, pcm_stream.PlaybackDevice)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.PlaybackDevice
	if take then take(value) end
end

function kinds.CaptureDevice(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(pcm_stream.CaptureDevice, pcm_stream.CaptureDevice))
	local function unwrap(value)
		--: is(value, pcm_stream.CaptureDevice)
		--: returns(pcm_stream.CaptureDevice)
		return CaptureDevice_originals[value] or value
	end
	local function wrap(value)
		--: is(value, pcm_stream.CaptureDevice)
		--: returns(pcm_stream.CaptureDevice)
		local own_open_stream = value.open_stream
		local kept = {} --: is(kept, List(pcm_stream.CaptureDevice))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			open_stream = function(given, told)
			local given_noted = kinds.PcmStreamOptions(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_open_stream(kinds.PcmStreamOptions(watcher).unwrap(given), own_told) end, kinds.CaptureStream(watcher), watcher.began, function(result)
				local call = { does = "pcm_stream.CaptureDevice.open_stream", on = on(), given = given_noted, result = result } --: is(call, CaptureDevice_open_stream)
				return call
			end)(told)
		end,
		} --: is(wrapped, pcm_stream.CaptureDevice)
		kept[1] = wrapped
		CaptureDevice_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.CaptureDevice(value)
	--: is(value, pcm_stream.CaptureDevice)
	--: returns(String)
	return call_observer.format_record("CaptureDevice", call_observer.format_field("name", call_observer.quote_text(value.name)))
end
function walks.CaptureDevice(value, visitor)
	--: is(value, pcm_stream.CaptureDevice)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.CaptureDevice
	if take then take(value) end
end

function M.PcmStream(value, watcher)
	--: is(value, pcm_stream.PcmStream)
	--: is(watcher, Watcher)
	--: returns(pcm_stream.PcmStream)
	return kinds.PcmStream(watcher).wrap(value)
end

function M.PlaybackStream(value, watcher)
	--: is(value, pcm_stream.PlaybackStream)
	--: is(watcher, Watcher)
	--: returns(pcm_stream.PlaybackStream)
	return kinds.PlaybackStream(watcher).wrap(value)
end

function M.CaptureStream(value, watcher)
	--: is(value, pcm_stream.CaptureStream)
	--: is(watcher, Watcher)
	--: returns(pcm_stream.CaptureStream)
	return kinds.CaptureStream(watcher).wrap(value)
end

function M.PlaybackDevice(value, watcher)
	--: is(value, pcm_stream.PlaybackDevice)
	--: is(watcher, Watcher)
	--: returns(pcm_stream.PlaybackDevice)
	return kinds.PlaybackDevice(watcher).wrap(value)
end

function M.CaptureDevice(value, watcher)
	--: is(value, pcm_stream.CaptureDevice)
	--: is(watcher, Watcher)
	--: returns(pcm_stream.CaptureDevice)
	return kinds.CaptureDevice(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "pcm_stream.PcmStream.set_delay" then
		walks.PcmStream(call.on, visitor)
	elseif call.does == "pcm_stream.PcmStream.close" then
		walks.PcmStream(call.on, visitor)
	elseif call.does == "pcm_stream.PlaybackStream.subscribe" then
		walks.PlaybackStream(call.on, visitor)
	elseif call.does == "pcm_stream.PlaybackStream.set_delay" then
		walks.PlaybackStream(call.on, visitor)
	elseif call.does == "pcm_stream.PlaybackStream.close" then
		walks.PlaybackStream(call.on, visitor)
	elseif call.does == "pcm_stream.CaptureStream.subscribe" then
		walks.CaptureStream(call.on, visitor)
	elseif call.does == "pcm_stream.CaptureStream.set_delay" then
		walks.CaptureStream(call.on, visitor)
	elseif call.does == "pcm_stream.CaptureStream.close" then
		walks.CaptureStream(call.on, visitor)
	elseif call.does == "pcm_stream.PlaybackDevice.open_stream" then
		walks.PlaybackDevice(call.on, visitor)
		call_observer.walk_result(walks.PlaybackStream)(call.result, visitor)
	else
		walks.CaptureDevice(call.on, visitor)
		call_observer.walk_result(walks.CaptureStream)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "pcm_stream.PcmStream.set_delay" then
		return texts.PcmStream(call.on) .. ": set_delay(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "pcm_stream.PcmStream.close" then
		return texts.PcmStream(call.on) .. ": close" .. "()"
	elseif call.does == "pcm_stream.PlaybackStream.subscribe" then
		return texts.PlaybackStream(call.on) .. ": subscribe()" .. call_observer.create_subscription_event_formatter(texts.PlaybackEvent)(call.heard)
	elseif call.does == "pcm_stream.PlaybackStream.set_delay" then
		return texts.PlaybackStream(call.on) .. ": set_delay(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "pcm_stream.PlaybackStream.close" then
		return texts.PlaybackStream(call.on) .. ": close" .. "()"
	elseif call.does == "pcm_stream.CaptureStream.subscribe" then
		return texts.CaptureStream(call.on) .. ": subscribe()" .. call_observer.create_subscription_event_formatter(texts.CaptureEvent)(call.heard)
	elseif call.does == "pcm_stream.CaptureStream.set_delay" then
		return texts.CaptureStream(call.on) .. ": set_delay(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "pcm_stream.CaptureStream.close" then
		return texts.CaptureStream(call.on) .. ": close" .. "()"
	elseif call.does == "pcm_stream.PlaybackDevice.open_stream" then
		return texts.PlaybackDevice(call.on) .. ": open_stream(" .. texts.PcmStreamOptions(call.given) .. ")" .. call_observer.create_result_formatter(texts.PlaybackStream)(call.result)
	else
		return texts.CaptureDevice(call.on) .. ": open_stream(" .. texts.PcmStreamOptions(call.given) .. ")" .. call_observer.create_result_formatter(texts.CaptureStream)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
