-- How loud things on a sound server are, heard as a volume meter hears them: one stream that records for each, which asks the server for the largest sample of
-- each 1/RATE s and nothing else (PulseAudio's PA_STREAM_PEAK_DETECT, as pavucontrol uses it; PipeWire's server for that protocol has it too).
--
--   levels(opts) -> listen. opts: connect, key, watch, memory, name, id: as audio_io.pulse_sound_output has them
--   listen(taps, follower) -> a Running; the streams exist until it's stopped. heard: a list with one Level. interrupted: the server went away or refused all of
--     them, and nothing comes until it's asked anew
--   Tap: key: what the Level is told with. serial: of the node (PipeWire's object.serial, which its PulseAudio server uses as index). node_name: its node.name.
--     of: "program": what a program plays; "device": a microphone; "monitor": what a device plays
--
-- The streams don't keep a device awake (PA_STREAM_DONT_INHIBIT_AUTO_SUSPEND, "node.passive" in PipeWire), and are marked with MARK so that they can be told
-- from what a person started.
local libc = require("c.libc")
local memories = require("bind.memory")
local pulse = require("audio_io.pulse_protocol")
local results = require("results")
local sockets = require("linux.sockets")
local sound_graph = require("audio_io.sound_graph")

--: Tap = {
--:   key = String,
--:   serial = Number,
--:   node_name = String,
--:   of = OneOf("program", "device", "monitor"),
--: }
--: Options = {
--:   connect = Function({}, { Optional(sockets.Socket), Optional(String) }),
--:   key = Function({}, { Optional(String) }),
--:   watch = Function({ libc.Descriptor, Optional(Function({}, {})), Optional(String) }, {}),
--:   memory = memories.Memory,
--:   name = String,
--:   id = String,
--: }
-- channels: the server's numbers of its streams, by the taps' keys, once it has made them.
--: Listening = {
--:   follower = results.EventListener(List(sound_graph.Level)),
--:   taps = List(Tap),
--:   channels = Map(String, Number),
--:   is_stopped = Boolean,
--: }
-- Whose a stream of the server is.
--: Known = {
--:   key = String,
--:   of = Listening,
--: }

local M = {}

M.MARK = "pdog.level_meter"
local RATE = 25
local ANY = pulse.ANY

-- The number in four bytes of a float, the lowest first.
local function float_at(s, pos)
	--: is(s, String); is(pos, Number)
	--: returns(Number)
	local a, b, c, d = s:byte(pos, pos + 3)
	if not (a and b and c and d) then return 0 end
	local exponent, fraction = (d % 128) * 2 + math.floor(c / 128), (c % 128) * 65536 + b * 256 + a
	if exponent == 0 or exponent == 255 then return 0 end
	return (1 + fraction / 8388608) * 2 ^ (exponent - 127)
end

function M.levels(opts)
	--: is(opts, Options)
	--: returns(Function({ List(Tap), results.EventListener(List(sound_graph.Level)) }, { results.Operation }))
	local conn = nil --: is(conn, Optional(pulse.Connection))
	local is_in, generation = false, 0
	local all = {} --: is(all, Set(Listening))
	local keys = {} --: is(keys, Map(Number, Known))

	local function create(own, listening)
		--: is(own, pulse.Connection); is(listening, Listening)
		--: returns()
		local left = #listening.taps
		for _, tap in ipairs(listening.taps) do
			local flag, number = pulse.flag, pulse.number
			-- protocol-native.c, command_create_record_stream, for the version that audio_io.pulse_protocol asks for.
			local arguments = pulse.format(RATE, 1) .. pulse.encode_channel_map({ 0 }) .. number(tap.of == "device" and tap.serial or ANY) .. pulse.text(tap.of == "monitor" and tap.node_name .. ".monitor" or nil)
				.. number(ANY) .. flag(false) .. number(4)
				.. flag(false) .. flag(false) .. flag(false) .. flag(false) .. flag(false) .. flag(true) .. flag(false)
				.. flag(true) .. flag(true) .. pulse.properties({ { key = "media.name", text = "Level meter" }, { key = M.MARK, text = "true" } }) .. number(tap.of == "program" and tap.serial or ANY)
				.. flag(false) .. flag(true) .. flag(false)
				.. "B\0" .. pulse.volume(1) .. flag(false) .. flag(false) .. flag(false) .. flag(false) .. flag(false)
			own:ask(pulse.COMMANDS.create_recording, arguments, function(answer)
				left = left - 1
				if answer then
					local channel = answer:number()
					if listening.is_stopped then own:ask(pulse.COMMANDS.delete_recording, number(channel), function() end) else
						local known = { key = tap.key, of = listening } --: is(known, Known)
						listening.channels[tap.key] = channel
						keys[channel] = known
					end
				end
				if left == 0 and not next(listening.channels) and not listening.is_stopped and #listening.taps > 0 then listening.follower.on_interrupted("the sound server has no level for these") end
			end)
		end
	end

	local function lose(why)
		--: is(why, String)
		--: returns()
		conn, is_in, keys, generation = nil, false, {}, generation + 1
		local were = all
		all = {}
		for listening in pairs(were) do
			listening.is_stopped = true
			listening.follower.on_interrupted(why)
		end
	end

	local function begin()
		local socket, why = opts.connect()
		if not socket then return lose(why or "no sound server") end
		generation = generation + 1
		local mine = generation
		local own = pulse.connection({ socket = socket, watch = opts.watch, memory = opts.memory, key = opts.key(), name = opts.name, id = opts.id, on_server_message = function() end, on_authenticated = function()
			local now = conn
			if not now or mine ~= generation then return end
			is_in = true
			for listening in pairs(all) do
				listening.follower.on_started({ can_have_missed_events = false })
				create(now, listening)
			end
		end, on_disconnected = function(reason) if mine == generation then lose(reason) end end, recorded = function(channel, samples)
			local known = keys[channel]
			if not known or #samples < 4 then return end
			local peak = 0
			for at = 1, #samples - 3, 4 do peak = math.max(peak, float_at(samples, at)) end
			known.of.follower.on_event({ { key = known.key, peak = math.min(peak, 1) } })
		end })
		if not own.dead then conn = own end
	end

	return function(taps, follower)
		--: is(taps, List(Tap)); is(follower, results.EventListener(List(sound_graph.Level)))
		local listening = { follower = follower, taps = taps, channels = {}, is_stopped = false } --: is(listening, Listening)
		all[listening] = true
		local own = conn
		if own and is_in then
			follower.on_started({ can_have_missed_events = false })
			create(own, listening)
		elseif not own then begin() end
		return { cancel = function()
			if listening.is_stopped then return end
			listening.is_stopped, all[listening] = true, nil
			local now = conn
			if not now then return end
			for _, channel in pairs(listening.channels) do
				keys[channel] = nil
				now:ask(pulse.COMMANDS.delete_recording, pulse.number(channel), function() end)
			end
			if not next(all) then
				now:close()
				conn, is_in, keys, generation = nil, false, {}, generation + 1
			end
		end, subscribe_to_progress = nil }
	end
end

return M
