-- pulse_audio_devices(runner, end_recording) -> the sounds.sound_devices.SoundDevices of a server that speaks PulseAudio's protocol, as PipeWire's does too. runner: runs pactl (repositories.running);
-- its environment says which server: "PULSE_SERVER=unix:/...", or "XDG_RUNTIME_DIR=..."
--
-- end_recording: sounds.pulse_audio_ending's, for the same server, or nil if nobody's recording is to be ended
--
-- Its volumes are as people hear them already. A volume that is changed keeps how loud the channels are compared with each other.
local following = require("sounds.following")
local json = require("web.json")
local pactl = require("commands.made.pactl")
local results = require("results")
local running = require("repositories.running")
local schema = require("net.schema")
local sound_devices = require("sounds.sound_devices")
local words = require("commands.words")

--: local Steps = results.Steps
--: local Fields = schema.Fields
-- What pactl calls one kind of thing, in a list and in what is done with one.
--: Words = { list = String, one = String }

local OUTPUT, INPUT, STREAM = { list = "sinks", one = "sink" }, { list = "sources", one = "source" }, { list = "sink-inputs", one = "sink-input" }
local RECORDING = { list = "source-outputs", one = "source-output" }
--: is(OUTPUT, Words); is(INPUT, Words); is(STREAM, Words); is(RECORDING, Words)
local FULL = 65536
local NONE = {} --: is(NONE, Fields)
local NOT_PLUGGED = "not available"

return function(runner, end_recording)
	--: is(runner, running.Runner)
	--: is(end_recording, Optional(Function({ Number, results.Told(results.Nothing) }, { results.Running })))
	local tools = runner.tools
	local function call(said)
		--: is(said, List(String))
		local arguments = {} --: is(arguments, List(pactl.OfPactl))
		for i, one in ipairs(said) do arguments[i] = pactl.itself.raw(one) end
		return pactl.itself.call(arguments)
	end
	--: is_function(call, { List(String) }, { words.Call })
	local function doing(said)
		--: is(said, List(String))
		return function(told)
			--: is(told, results.Told(results.Nothing))
			local steps = results.steps()
			running.run(runner, steps, call(said), told, function() told(results.nothing) end)
			return steps.running
		end
	end
	--: is_function(doing, { List(String) }, { Function({ results.Told(results.Nothing) }, { results.Running }) })

	local function ask(steps, what, fail, next_)
		--: is(steps, Steps)
		--: is(what, List(String))
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ json.Json }, {}))
		local arguments = { pactl.itself.format("json") } --: is(arguments, List(pactl.OfPactl))
		for _, one in ipairs(what) do arguments[#arguments + 1] = pactl.itself.raw(one) end
		following.look(runner, steps, pactl.itself.call(arguments), fail, function(output)
			local read, why = json.read(output)
			if read == nil then return fail(results.failed("pactl told something else than what there is: " .. (why or ""))) end
			next_(read)
		end)
	end
	--: is_function(ask, { Steps, List(String), Function({ results.Trouble }, {}), Function({ json.Json }, {}) }, {})
	local function list(steps, of, fail, next_)
		--: is(steps, Steps)
		--: is(of, Words)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ List(Fields) }, {}))
		ask(steps, { "list", of.list }, fail, function(read)
			local all = {} --: is(all, List(Fields))
			for _, one in ipairs(schema.items(read) or {}) do all[#all + 1] = schema.fields(one) end
			next_(all)
		end)
	end
	--: is_function(list, { Steps, Words, Function({ results.Trouble }, {}), Function({ List(Fields) }, {}) }, {})

	-- Of each channel, in their order.
	local function volumes(fields)
		--: is(fields, Fields)
		local by_name, all = schema.fields(fields.volume) or NONE, {}
		--: is(all, List(Number))
		for name in (schema.text(fields.channel_map) or ""):gmatch("[^,]+") do
			local own = schema.fields(by_name[name])
			all[#all + 1] = schema.number(own and own.value) or 0
		end
		return all
	end
	--: is_function(volumes, { Fields }, { List(Number) })

	-- What a device and a stream have in common. number: which one it is for as long as it's there, and never another one.
	local function levels_of(of, number)
		--: is(of, Words)
		--: is(number, Number)
		local function look(steps, fail, next_)
			--: is(steps, Steps)
			--: is(fail, Function({ results.Trouble }, {}))
			--: is(next_, Function({ Fields }, {}))
			list(steps, of, fail, function(all)
				for _, one in ipairs(all) do if schema.number(one.index) == number then return next_(one) end end
				fail(results.failed("it isn't there any more"))
			end)
		end
		--: is_function(look, { Steps, Function({ results.Trouble }, {}), Function({ Fields }, {}) }, {})
		local own = { find_level = function(told)
			--: is(told, results.Told(sound_devices.Level))
			local steps = results.steps()
			look(steps, told, function(fields)
				local most = 0
				for _, one in ipairs(volumes(fields)) do most = math.max(most, one) end
				told({ is = "done", value = { volume = most / FULL, is_muted = fields.mute == true } })
			end)
			return steps.running
		end, change_volume = function(volume, told)
			--: is(volume, Number)
			--: is(told, results.Told(results.Nothing))
			if not (volume >= 0) then return results.later(tools, told, results.failed("a volume can't be less than 0")) end
			local steps = results.steps()
			look(steps, told, function(fields)
				local before, most = volumes(fields), 0
				for _, one in ipairs(before) do most = math.max(most, one) end
				local said = { "set-" .. of.one .. "-volume", tostring(number) }
				for _, one in ipairs(before) do said[#said + 1] = ("%d"):format(math.floor(volume * FULL * (most > 0 and one / most or 1) + 0.5)) end
				running.run(runner, steps, call(said), told, function() told(results.nothing) end)
			end)
			return steps.running
		end, change_is_muted = function(whether, told)
			--: is(whether, Boolean)
			--: is(told, results.Told(results.Nothing))
			return doing({ "set-" .. of.one .. "-mute", tostring(number), whether and "1" or "0" })(told)
		end }
		--: is(own, sound_devices.Levels)
		return own
	end
	--: is_function(levels_of, { Words, Number }, { sound_devices.Levels })

	local function is_monitor(source)
		--: is(source, Fields)
		return (schema.fields(source.properties) or NONE)["device.class"] == "monitor" or (schema.text(source.name) or ""):find("%.monitor$") ~= nil
	end
	--: is_function(is_monitor, { Fields }, { Boolean })

	-- Which number the Devices that were given out have, for move_to.
	local numbers = weak_map() --: is(numbers, Map(sound_devices.SoundDevice, Number))
	local function list_devices(of)
		--: is(of, Words)
		return function(told)
			--: is(told, results.Told(List(sound_devices.SoundDevice)))
			local steps = results.steps()
			ask(steps, { "info" }, told, function(info)
				local server = schema.fields(info) or NONE
				local usual = schema.text(server["default_" .. of.one .. "_name"])
				list(steps, of, told, function(all)
					local devices = {} --: is(devices, List(sound_devices.SoundDevice))
					for _, one in ipairs(all) do
						local name, number = schema.text(one.name), schema.number(one.index)
						-- What an output plays can be recorded, too, but that is no microphone.
						if name and number and not (of == INPUT and is_monitor(one)) then
							local levels, plugs, active = levels_of(of, number), {}, schema.text(one.active_port)
							--: is(plugs, List(sound_devices.Plug))
							for _, port in ipairs(schema.items(one.ports) or {}) do
								local fields = schema.fields(port) or NONE
								local own, availability = schema.text(fields.name), schema.text(fields.availability)
								if own then
									local is_in = nil --: is(is_in, Optional(Boolean))
									if availability == "available" then is_in = true elseif availability == NOT_PLUGGED then is_in = false end
									plugs[#plugs + 1] = { name = schema.text(fields.description) or own, is_plugged_in = is_in, is_used = own == active, choose = doing({ "set-" .. of.one .. "-port", tostring(number), own }) }
								end
							end
							local device = { name = schema.text(one.description) or name, is_usual = name == usual, plugs = plugs, levels = levels,
								make_usual = doing({ "set-default-" .. of.one, name }) }
							--: is(device, sound_devices.SoundDevice)
							if of == OUTPUT then numbers[device] = number end
							devices[#devices + 1] = device
						end
					end
					told(results.done(devices))
				end)
			end)
			return steps.running
		end
	end
	--: is_function(list_devices, { Words }, { Function({ results.Told(List(sound_devices.SoundDevice)) }, { results.Running }) })

	local function list_recording(told)
		--: is(told, results.Told(results.WithLosses(List(sound_devices.Recording))))
		local steps = results.steps()
		list(steps, INPUT, told, function(sources)
			list(steps, RECORDING, told, function(all)
				local recording = {} --: is(recording, List(sound_devices.Recording))
				for _, one in ipairs(all) do
					local number, properties, from = schema.number(one.index), schema.fields(one.properties) or NONE, nil
					--: is(from, Optional(Fields))
					for _, source in ipairs(sources) do if schema.number(source.index) == schema.number(one.source) then from = source end end
					-- One that is corked gets nothing until its program goes on.
					if number and one.corked ~= true then
						local is_of_output = nil --: is(is_of_output, Optional(Boolean))
						if from then is_of_output = is_monitor(from) end
						recording[#recording + 1] = { program_name = schema.text(properties["application.name"]), about = schema.text(properties["media.name"]), from_name = from and (schema.text(from.description) or schema.text(from.name)) or nil,
							is_of_output = is_of_output, stop = end_recording and function(done)
								--: is(done, results.Told(results.Nothing))
								return end_recording(number, done)
							end or nil }
					end
				end
				told(results.with_losses(recording, { sound_devices.PAST_THE_SERVER }))
			end)
		end)
		return steps.running
	end
	--: is_function(list_recording, { results.Told(results.WithLosses(List(sound_devices.Recording))) }, { results.Running })

	return { list_recording = list_recording, list_outputs = list_devices(OUTPUT), list_inputs = list_devices(INPUT), list_playing = function(told)
		--: is(told, results.Told(List(sound_devices.Playing)))
		local steps = results.steps()
		list(steps, STREAM, told, function(all)
			local playing = {} --: is(playing, List(sound_devices.Playing))
			for _, one in ipairs(all) do
				local number, properties = schema.number(one.index), schema.fields(one.properties) or NONE
				if number then
					local levels = levels_of(STREAM, number)
					playing[#playing + 1] = { program_name = schema.text(properties["application.name"]), about = schema.text(properties["media.name"]), levels = levels, move_to = function(device, done)
							local to = numbers[device]
							if not to then return results.later(tools, done, results.failed("this isn't an output of the same server")) end
							return doing({ "move-sink-input", tostring(number), tostring(to) })(done)
						end }
				end
			end
			told(results.done(playing))
		end)
		return steps.running
	end, follow = following.changes(runner, call({ "subscribe" }), function(output) return output:find("\n", 1, true) ~= nil end, call({ "info" })) }
end
