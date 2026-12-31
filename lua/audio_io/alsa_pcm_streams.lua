-- SoundLines by ALSA's library, for whatever it can open: what audio_io/alsa_card_streams.lua, jack_alsa_plugin_streams.lua and pipewire_alsa_plugin_streams.lua have in common. For a server, its plugin does what has a deadline, in C.
--
--   alsa_streams(options) -> a SoundLines. options:
--     alsa: a audio_io.alsa_library.Alsa, whose process has nothing else to do. name: for people. is_recording, tools, memory
--     find_stream(channels) -> { name, definition, ports }: library_process/alsa.lua's "open" has what they are; or nil and why there is none with so many channels
--     is_server: others can use it, too, it decides about the delay, and what can't be opened can be there later. Its process ends with the last line, as what it knows of a server that has ended is worth nothing
--
--     recordings: a audio_io.app_recordings.Recordings that hears of the lines while they record, or nil
--
-- After a missed deadline, playing goes on where the device is by then.
local alsa_library = require("audio_io.alsa_process")
local memories = require("bind.memory")
local own_recordings = require("audio_io.app_recordings")
local results = require("results")
local sound_lines = require("audio_io.pcm_stream")
local values = require("library_process.protocol")

local max, min = math.max, math.min
local number_in = alsa_library.number_in

--: local Floats = memories.Floats
--: Stream = { name = String, definition = String, ports = String }

-- How long a server has to open a line. One that is stuck could need for ever.
local OPEN_MS = 5000
--: Options = { alsa = alsa_library.Alsa, name = String, find_stream = Function({ Number }, { Optional(Stream), Optional(String) }), is_server = Boolean, is_recording = Boolean, tools = results.EventLoop, memory = memories.Memory, recordings = Optional(own_recordings.Recordings) }
-- begun: whether it was told that it hears from now on
--: Hearing = { follower = results.EventListener(sound_lines.SoundLineEvent), is_begun = Boolean }
-- sent: samples given to the process since the beginning. room: what it still takes. delay: how many weren't heard yet, or how old the last one was, at at_ms
--: State = { hearing = List(Hearing), is_over = Boolean, why = String, sent = Number, room = Number, delay = Number, at_ms = Number, is_recording_now = Boolean, knows_delay = Boolean, not_listed = Function({}, {}) }

local function number_of(value)
	--: is(value, Optional(values.Value))
	--: returns(Number)
	return type(value) == "number" and value or 0
end

-- What a line is that was opened: `about` is what library_process/alsa.lua's "open" gives.
local function line_of(options, state, hearer, about, channels, forget, end_it)
	--: is(options, Options)
	--: is(state, State)
	--: is(hearer, values.CallbackReference)
	--: is(about, values.Fields)
	--: is(channels, Number)
	--: is(forget, Function({}, {}))
	--: is(end_it, Function({}, {}))
	--: returns(sound_lines.Line)
	local alsa, tools = options.alsa, options.tools
	local number, rate = number_in(about, "number"), number_in(about, "rate")
	local function nobody_asks() end --: is(nobody_asks, results.ResultCallback(List(values.Value)))

	local function find_delay()
		--: returns(Number)
		local since = (tools.now_ms() - state.at_ms) * rate / 1000
		if options.is_recording then return state.is_recording_now and state.delay + max(since, 0) or 0 end
		return max(state.delay - max(since, 0), 0)
	end

	local write = nil --: is(write, Optional(Function({ Floats, Number }, { Number })))
	if not options.is_recording then
		write = function(samples, count)
			--: is(samples, Floats); is(count, Number)
			--: returns(Number)
			local taken = state.is_over and 0 or max(min(count, state.room), 0)
			if taken == 0 then return 0 end
			state.delay, state.at_ms = find_delay() + taken, tools.now_ms()
			state.sent, state.room = state.sent + taken, state.room - taken
			alsa.ask("write", { number, samples:subarray(0, taken * channels):bytes():text(0, taken * channels * 4) }, true, nobody_asks)
			return taken
		end
	end
	local rest = nil --: is(rest, Optional(Function({}, {})))
	if not options.is_recording then
		rest = function() if not state.is_over then alsa.ask("be_silent", { number }, true, nobody_asks) end end
	end
	local function choose_delay(ms, told)
		--: is(ms, Number); is(told, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		if not (ms > 0) then return results.deliver_later(tools, told, results.failed("a delay is more than 0 ms")) end
		return alsa.ask("set_delay", { number, ms }, true, function(result)
			if result.discriminator == "done" then told(results.success_without_value) else told(result) end
		end)
	end
	local function follow(follower)
		--: is(follower, results.EventListener(sound_lines.SoundLineEvent))
		--: returns(results.Operation)
		local own = { follower = follower, is_begun = false } --: is(own, Hearing)
		local is_stopped = false
		local function begin()
			if is_stopped or own.is_begun then return end
			if state.is_over then return follower.on_interrupted(state.why) end
			own.is_begun = true
			state.hearing[#state.hearing + 1] = own
			follower.on_started({ can_have_missed_events = false })
			if state.room > 0 and not options.is_recording and not is_stopped then follower.on_event({ discriminator = "room", samples = state.room }) end
		end
		local function stop()
			if is_stopped then return end
			is_stopped = true
			for i, one in ipairs(state.hearing) do if one == own then table.remove(state.hearing, i) break end end
			if options.is_recording and #state.hearing == 0 and not state.is_over then
				state.is_recording_now = false
				state.not_listed()
				alsa.ask("rest", { number }, true, nobody_asks)
			end
		end
		if options.is_recording and not state.is_over then
			alsa.ask("begin", { number }, true, function(result)
				if result.discriminator == "done" then
					if not is_stopped and not state.is_recording_now then
						state.is_recording_now, state.delay, state.at_ms = true, 0, tools.now_ms()
						local recordings = options.recordings
						if recordings then
							state.not_listed = recordings.begun({ process = number_in(about, "process"), place = options.name, end_it = function()
								end_it()
								alsa.ask("close", { number }, true, nobody_asks)
							end })
						end
					end
					return begin()
				end
				if not is_stopped then follower.on_interrupted(results.error_message_from_result(result)) end
			end)
		else tools.schedule(begin, tools.now_ms()) end
		return { cancel = stop }
	end
	local function close()
		if state.is_over then return end
		state.is_over, state.why, state.hearing = true, "it was closed", {}
		state.not_listed()
		alsa.forget(hearer)
		alsa.ask("close", { number }, true, nobody_asks)
		forget()
	end
	return { samples_per_second = rate, channels = channels, has_exclusive_access = not options.is_server and number_in(about, "subdevices") <= 1, follow = follow, write = write, mark_samples_complete = rest, find_delay_samples = find_delay, knows_delay = function() return state.knows_delay end, choose_delay = not options.is_server and choose_delay or nil, close = close }
end

return function(options)
	--: is(options, Options)
	local alsa, tools = options.alsa, options.tools
	-- opening: how many are on their way
	local open, opening = {}, 0 --: is(open, Map(State, Boolean))
	local function end_process() if opening == 0 and not next(open) then alsa.close() end end

	local function tell(state, happening)
		--: is(state, State); is(happening, sound_lines.SoundLineEvent)
		--: returns()
		local all = {} --: is(all, List(Hearing))
		for i, one in ipairs(state.hearing) do all[i] = one end
		for _, one in ipairs(all) do one.follower.on_event(happening) end
	end
	local function forget(state)
		--: is(state, State)
		--: returns()
		open[state] = nil
		if options.is_server and not next(open) then tools.schedule(end_process, tools.now_ms()) end
	end
	local function finish(state, why)
		--: is(state, State); is(why, String)
		--: returns()
		if state.is_over then return end
		local all = state.hearing
		state.is_over, state.why, state.hearing = true, why, {}
		state.not_listed()
		forget(state)
		for _, one in ipairs(all) do one.follower.on_interrupted(why) end
	end
	alsa.on_gone(function(why)
		local all = {} --: is(all, List(State))
		for state in pairs(open) do all[#all + 1] = state end
		for _, state in ipairs(all) do finish(state, why) end
	end)

	local function open_line(wanted, told)
		--: is(wanted, sound_lines.SoundLineOptions); is(told, results.ResultCallback(sound_lines.Line))
		--: returns(results.Operation)
		local channels = wanted.channels
		if channels ~= 1 and channels ~= 2 and channels ~= 6 and channels ~= 8 then return results.deliver_later(tools, told, results.failed("a line has 1, 2, 6 or 8 channels, not " .. channels)) end
		if not (wanted.delay_ms > 0) then return results.deliver_later(tools, told, results.failed("a delay is more than 0 ms")) end
		local stream, no_stream = options.find_stream(channels)
		if not stream then return results.deliver_later(tools, told, results.failed(no_stream or "there is no such stream")) end
		local state = { hearing = {}, is_over = false, why = "", sent = 0, room = 0, delay = 0, at_ms = tools.now_ms(), is_recording_now = false, knows_delay = false, not_listed = function() end } --: is(state, State)
		local floats, is_stopped = nil, false
		--: is(floats, Optional(Floats))
		local hearer = alsa.hearer(function(list)
			local word = list[1]
			if state.is_over then return end
			if word == "room" then
				-- What was sent since then is on its way there.
				local under_way = state.sent - number_of(list[5])
				state.room, state.delay, state.at_ms = number_of(list[2]) - under_way, number_of(list[3]) + under_way, number_of(list[4])
				state.knows_delay = list[6] == true
				if state.room > 0 then tell(state, { discriminator = "room", samples = state.room }) end
			elseif word == "samples" then
				local bytes, count = list[2], number_of(list[3])
				if type(bytes) ~= "string" or #bytes ~= count * channels * 4 then return end
				local room = floats
				if not room or room:size() < count * channels then
					room = options.memory.Floats(count * channels)
					floats = room
				end
				room:bytes():write_string(0, bytes)
				state.delay, state.at_ms, state.knows_delay = number_of(list[4]), number_of(list[5]), list[6] == true
				tell(state, { discriminator = "samples", samples = room, count = count })
			elseif word == "missed" then
				local lost = list[2]
				tell(state, { discriminator = "missed", lost_samples = type(lost) == "number" and lost or nil })
			elseif word == "over" then finish(state, tostring(list[2])) end
		end)
		opening = opening + 1
		local is_answered, is_too_late = false, false
		local function give_up()
			if is_answered then return end
			-- Its process waits, too, with all that it has.
			is_too_late = true
			alsa.close()
		end
		if options.is_server then tools.schedule(give_up, tools.now_ms() + OPEN_MS) end
		alsa.ask("open", { stream.name, stream.definition, options.is_recording, channels, wanted.delay_ms, hearer, stream.ports }, true, function(result)
			opening, is_answered = opening - 1, true
			tools.schedule(give_up, nil)
			if result.discriminator ~= "done" then
				if options.is_server then tools.schedule(end_process, tools.now_ms()) end
				alsa.forget(hearer)
				if is_stopped then return told({ discriminator = "stopped" }) end
				if is_too_late then return told({ discriminator = "not now", error_message = "the sound server doesn't answer" }) end
				if options.is_server and result.discriminator == "failed" then return told({ discriminator = "not now", error_message = result.error_message }) end
				return told(result)
			end
			open[state] = true
			local line = line_of(options, state, hearer, alsa_library.fields_of(result.value[1]), channels, function() forget(state) end, function() finish(state, "the recording was ended") end)
			if is_stopped then
				line.close()
				return told({ discriminator = "stopped" })
			end
			told(results.success(line))
		end)
		return { cancel = function() is_stopped = true end }
	end
	local lines = { name = options.name, open = open_line } --: is(lines, sound_lines.SoundLines)
	return lines
end
