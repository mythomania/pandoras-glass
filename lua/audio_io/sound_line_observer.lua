-- From lua/audio_io/sound_line.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local sound_line = require("audio_io.sound_line")
local results = require("results")
local call_observer = require("call_observer")

--: Line_follow = { does = "sound_line.Line.follow", on = sound_line.Line, heard = Optional(call_observer.SubscriptionEvent(sound_line.SoundLineEvent)) }
--: Line_choose_delay = { does = "sound_line.Line.choose_delay", on = sound_line.Line, given = Number, result = Optional(results.Result(results.NoValue)) }
--: Line_close = { does = "sound_line.Line.close", on = sound_line.Line }
--: SoundLines_open = { does = "sound_line.SoundLines.open", on = sound_line.SoundLines, given = sound_line.SoundLineOptions, result = Optional(results.Result(sound_line.Line)) }
--: Call = OneOf(Line_follow, Line_choose_delay, Line_close, SoundLines_open)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { Line = Optional(Function({ sound_line.Line }, {})), SoundLines = Optional(Function({ sound_line.SoundLines }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Line_originals = weak_map() --: is(Line_originals, Map(sound_line.Line, sound_line.Line))
local SoundLines_originals = weak_map() --: is(SoundLines_originals, Map(sound_line.SoundLines, sound_line.SoundLines))

function kinds.SoundLineOptions(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(sound_line.SoundLineOptions, sound_line.SoundLineOptions))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.SoundLineOptions(value)
	--: is(value, sound_line.SoundLineOptions)
	--: returns(String)
	return call_observer.format_record("SoundLineOptions", call_observer.format_field("channels", call_observer.text_from_number(value.channels)) .. call_observer.format_field("delay_ms", call_observer.text_from_number(value.delay_ms)))
end

function kinds.Room(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(sound_line.Room, sound_line.Room))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Room(value)
	--: is(value, sound_line.Room)
	--: returns(String)
	return call_observer.format_record("Room", call_observer.format_field("samples", call_observer.text_from_number(value.samples)))
end

function kinds.Missed(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(sound_line.Missed, sound_line.Missed))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Missed(value)
	--: is(value, sound_line.Missed)
	--: returns(String)
	return call_observer.format_record("Missed", call_observer.format_field("lost_samples", call_observer.create_optional_formatter(call_observer.text_from_number)(value.lost_samples)))
end

function kinds.Recorded(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(sound_line.Recorded, sound_line.Recorded))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Recorded(value)
	--: is(value, sound_line.Recorded)
	--: returns(String)
	return call_observer.format_record("Recorded", call_observer.format_field("count", call_observer.text_from_number(value.count)))
end

function kinds.SoundLineEvent(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(sound_line.SoundLineEvent, sound_line.SoundLineEvent))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.SoundLineEvent(value)
	--: is(value, sound_line.SoundLineEvent)
	--: returns(String)
		if value.discriminator == "room" then return texts.Room(value)
		elseif value.discriminator == "missed" then return texts.Missed(value)
		else return texts.Recorded(value) end
end

function kinds.Line(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sound_line.Line, sound_line.Line))
	local function unwrap(value)
		--: is(value, sound_line.Line)
		--: returns(sound_line.Line)
		return Line_originals[value] or value
	end
	local function wrap(value)
		--: is(value, sound_line.Line)
		--: returns(sound_line.Line)
		local own_follow = value.follow
		local own_choose_delay = value.choose_delay
		local own_close = value.close
		local kept = {} --: is(kept, List(sound_line.Line))
		local function on() return kept[1] or value end
		local wrapped = {
			samples_per_second = value.samples_per_second,
			channels = value.channels,
			has_exclusive_access = value.has_exclusive_access,
			follow = call_observer.observe_subscription_selectively(own_follow, kinds.SoundLineEvent(watcher), watcher.began, function(heard)
				local call = { does = "sound_line.Line.follow", on = on(), heard = heard } --: is(call, Line_follow)
				return call
			end, function(value) return value.discriminator ~= "room" and value.discriminator ~= "samples" end),
			write = value.write,
			mark_samples_complete = value.mark_samples_complete,
			find_delay_samples = value.find_delay_samples,
			knows_delay = value.knows_delay,
			choose_delay = own_choose_delay and function(given, told)
			local given_noted = call_observer.number_wrapper.create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_choose_delay(call_observer.number_wrapper.unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "sound_line.Line.choose_delay", on = on(), given = given_noted, result = result } --: is(call, Line_choose_delay)
				return call
			end)(told)
		end or nil,
			close = function()
			local call = { does = "sound_line.Line.close", on = on() } --: is(call, Line_close)
			watcher.began(call)
			own_close()
		end,
		} --: is(wrapped, sound_line.Line)
		kept[1] = wrapped
		Line_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Line(value)
	--: is(value, sound_line.Line)
	--: returns(String)
	return call_observer.format_record("Line", call_observer.format_field("samples_per_second", call_observer.text_from_number(value.samples_per_second)) .. call_observer.format_field("channels", call_observer.text_from_number(value.channels)) .. call_observer.format_field("has_exclusive_access", call_observer.text_from_boolean(value.has_exclusive_access)))
end
function walks.Line(value, visitor)
	--: is(value, sound_line.Line)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Line
	if take then take(value) end
end

function kinds.SoundLines(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(sound_line.SoundLines, sound_line.SoundLines))
	local function unwrap(value)
		--: is(value, sound_line.SoundLines)
		--: returns(sound_line.SoundLines)
		return SoundLines_originals[value] or value
	end
	local function wrap(value)
		--: is(value, sound_line.SoundLines)
		--: returns(sound_line.SoundLines)
		local own_open = value.open
		local kept = {} --: is(kept, List(sound_line.SoundLines))
		local function on() return kept[1] or value end
		local wrapped = {
			name = value.name,
			open = function(given, told)
			local given_noted = kinds.SoundLineOptions(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_open(kinds.SoundLineOptions(watcher).unwrap(given), own_told) end, kinds.Line(watcher), watcher.began, function(result)
				local call = { does = "sound_line.SoundLines.open", on = on(), given = given_noted, result = result } --: is(call, SoundLines_open)
				return call
			end)(told)
		end,
		} --: is(wrapped, sound_line.SoundLines)
		kept[1] = wrapped
		SoundLines_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.SoundLines(value)
	--: is(value, sound_line.SoundLines)
	--: returns(String)
	return call_observer.format_record("SoundLines", call_observer.format_field("name", call_observer.quote_text(value.name)))
end
function walks.SoundLines(value, visitor)
	--: is(value, sound_line.SoundLines)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.SoundLines
	if take then take(value) end
end

function M.Line(value, watcher)
	--: is(value, sound_line.Line)
	--: is(watcher, Watcher)
	--: returns(sound_line.Line)
	return kinds.Line(watcher).wrap(value)
end

function M.SoundLines(value, watcher)
	--: is(value, sound_line.SoundLines)
	--: is(watcher, Watcher)
	--: returns(sound_line.SoundLines)
	return kinds.SoundLines(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "sound_line.Line.follow" then
		walks.Line(call.on, visitor)
	elseif call.does == "sound_line.Line.choose_delay" then
		walks.Line(call.on, visitor)
	elseif call.does == "sound_line.Line.close" then
		walks.Line(call.on, visitor)
	else
		walks.SoundLines(call.on, visitor)
		call_observer.walk_result(walks.Line)(call.result, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "sound_line.Line.follow" then
		return texts.Line(call.on) .. ": follow()" .. call_observer.create_subscription_event_formatter(texts.SoundLineEvent)(call.heard)
	elseif call.does == "sound_line.Line.choose_delay" then
		return texts.Line(call.on) .. ": choose_delay(" .. call_observer.text_from_number(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "sound_line.Line.close" then
		return texts.Line(call.on) .. ": close" .. "()"
	else
		return texts.SoundLines(call.on) .. ": open(" .. texts.SoundLineOptions(call.given) .. ")" .. call_observer.create_result_formatter(texts.Line)(call.result)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
