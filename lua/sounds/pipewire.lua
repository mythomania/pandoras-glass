-- pipewire_devices({ wpctl, cli, dump, metadata }) -> the sounds.sound_devices.SoundDevices of PipeWire with WirePlumber. Each a Runner (repositories.running) of the program with that name; cli is
-- pw-cli, dump pw-dump and metadata pw-metadata. Their environment says which server: "XDG_RUNTIME_DIR=...", and "PIPEWIRE_REMOTE=..." if it has another name
--
-- wpctl makes both sides equally loud when it sets a volume, so that is done with pw-cli: for a device by its route, which keeps it, and otherwise by the node.
-- PipeWire gives a number to something else once what had it is gone, so before each change it is looked at whether it's still the same.
local following = require("sounds.following")
local json = require("web.json")
local metadata_made = require("commands.made.pw_metadata")
local pw_cli = require("commands.made.pw_cli")
local pw_dump = require("commands.made.pw_dump")
local results = require("results")
local running = require("repositories.running")
local schema = require("net.schema")
local sound_devices = require("sounds.sound_devices")
local words = require("commands.words")
local wpctl = require("commands.made.wpctl")

--: local Steps = results.Steps
--: local Fields = schema.Fields
--: Options = { wpctl = running.Runner, cli = running.Runner, dump = running.Runner, metadata = running.Runner }
-- serial: which one it is, for good. number: how the programs call it for now.
--: Node = { number = Number, serial = Number, class = String, properties = Fields, params = Fields }
--: Route = { index = Number, name = String, is_plugged_in = Optional(Boolean), direction = String }
-- from, to: numbers of nodes. PipeWire links each channel, so there can be several between the same two.
--: Link = { from = Number, to = Number }
-- links: those through which something goes now
--: State = { nodes = List(Node), usual = Map(String, String), devices = Map(Number, Fields), links = List(Link) }

local NONE = {} --: is(NONE, Fields)
local OUTPUTS, INPUTS, STREAM, RECORDING = { ["Audio/Sink"] = true, ["Audio/Duplex"] = true }, { ["Audio/Source"] = true, ["Audio/Source/Virtual"] = true, ["Audio/Duplex"] = true }, "Stream/Output/Audio", "Stream/Input/Audio"
--: is(OUTPUTS, Set(String)); is(INPUTS, Set(String))
-- An object with its parameters is deeper than what strangers send.
local DEEPEST = 64

return function(options)
	--: is(options, Options)
	local tools = options.wpctl.tools
	-- of: the number or the serial of what it's about, as pw-dump takes either; nil: all that there is.
	local function look(steps, of, fail, next_)
		--: is(steps, Steps); is(of, Optional(Number))
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ State }, {}))
		following.look(options.dump, steps, pw_dump.itself.call({ pw_dump.itself.no_colors(), of and pw_dump.itself.raw(("%d"):format(of)) or nil }), fail, function(output)
			-- It says nothing at all if there is no such thing.
			local read, why = json.read(output:find("%S") and output or "[]", DEEPEST)
			if read == nil then return fail(results.failed("pw-dump told something else than what there is: " .. (why or ""))) end
			local state = { nodes = {}, usual = {}, devices = {}, links = {} } --: is(state, State)
			for _, one in ipairs(schema.items(read) or {}) do
				local fields = schema.fields(one) or NONE
				local info, kind, number = schema.fields(fields.info) or NONE, schema.text(fields.type), schema.number(fields.id)
				local properties = schema.fields(info.props) or NONE
				local serial, class = schema.number(properties["object.serial"]), schema.text(properties["media.class"])
				if kind == "PipeWire:Interface:Node" and number and serial then
					state.nodes[#state.nodes + 1] = { number = number, serial = serial, class = class or "", properties = properties, params = schema.fields(info.params) or NONE }
				elseif kind == "PipeWire:Interface:Device" and number then state.devices[number] = schema.fields(info.params) or NONE
				elseif kind == "PipeWire:Interface:Link" and schema.text(info.state) == "active" then
					local from, to = schema.number(info["output-node-id"]), schema.number(info["input-node-id"])
					if from and to then state.links[#state.links + 1] = { from = from, to = to } end
				elseif kind == "PipeWire:Interface:Metadata" and schema.text((schema.fields(fields.props) or NONE)["metadata.name"]) == "default" then
					for _, entry in ipairs(schema.items(fields.metadata) or {}) do
						local own = schema.fields(entry) or NONE
						local key, value = schema.text(own.key), schema.fields(own.value) or NONE
						local name = schema.text(value.name)
						if key and name then state.usual[key] = name end
					end
				end
			end
			next_(state)
		end)
	end
	--: is_function(look, { Steps, Optional(Number), Function({ results.Trouble }, {}), Function({ State }, {}) }, {})
	local function again(steps, serial, fail, next_)
		--: is(steps, Steps)
		--: is(serial, Number)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Node }, {}))
		look(steps, serial, fail, function(state)
			for _, node in ipairs(state.nodes) do if node.serial == serial then return next_(node) end end
			fail(results.failed("it isn't there any more"))
		end)
	end
	--: is_function(again, { Steps, Number, Function({ results.Trouble }, {}), Function({ Node }, {}) }, {})
	-- command(its number for now), for wpctl or this other runner
	local function doing(serial, command, runner)
		--: is(serial, Number)
		--: is(runner, Optional(running.Runner))
		--: is(command, Function({ String }, { words.Call }))
		return function(told)
			--: is(told, results.Told(results.Nothing))
			local steps = results.steps()
			again(steps, serial, told, function(node)
				running.run(runner or options.wpctl, steps, command(tostring(node.number)), told, function() told(results.nothing) end)
			end)
			return steps.running
		end
	end
	--: is_function(doing, { Number, Function({ String }, { words.Call }), Optional(running.Runner) }, { Function({ results.Told(results.Nothing) }, { results.Running }) })

	local function levels_of(serial)
		--: is(serial, Number)
		local own = { find_level = function(told)
			--: is(told, results.Told(sound_devices.Level))
			local steps = results.steps()
			again(steps, serial, told, function(node)
				local props = (schema.items(node.params.Props) or {})[1]
				local fields = schema.fields(props) or NONE
				local most = 0
				for _, one in ipairs(schema.items(fields.channelVolumes) or {}) do most = math.max(most, schema.number(one) or 0) end
				-- What the samples are multiplied by, which WirePlumber's own volumes are the cube root of.
				told({ is = "done", value = { volume = most ^ (1 / 3), is_muted = fields.mute == true } })
			end)
			return steps.running
		end, change_volume = function(volume, told)
			--: is(volume, Number)
			--: is(told, results.Told(results.Nothing))
			if not (volume >= 0) then return results.later(tools, told, results.failed("a volume can't be less than 0")) end
			local steps = results.steps()
			again(steps, serial, told, function(node)
				local device, profile = schema.number(node.properties["device.id"]), schema.number(node.properties["card.profile.device"])
				local function set(state)
					--: is(state, State)
					local fields, most, channels = schema.fields((schema.items(node.params.Props) or {})[1]) or NONE, 0, {}
					--: is(channels, List(String))
					local before = schema.items(fields.channelVolumes) or {}
					for _, one in ipairs(before) do most = math.max(most, schema.number(one) or 0) end
					for i, one in ipairs(before) do channels[i] = ("%.6f"):format(volume ^ 3 * (most > 0 and (schema.number(one) or 0) / most or 1)) end
					local props = "{ channelVolumes = [ " .. table.concat(channels, " ") .. " ] }"
					local to, param, content = node.number, "Props", props
					for _, one in ipairs(schema.items((device and state.devices[device] or NONE).Route) or {}) do
						local route = schema.fields(one) or NONE
						local index = schema.number(route.index)
						if device and profile and index and schema.number(route.device) == profile then
							to, param, content = device, "Route", ("{ index = %d device = %d props = %s save = true }"):format(index, profile, props)
						end
					end
					running.run(options.cli, steps, pw_cli.itself.call({ pw_cli.itself.raw("set-param"), pw_cli.itself.raw(tostring(to)), pw_cli.itself.raw(param), pw_cli.itself.raw(content) }), told,
						function() told(results.nothing) end)
				end
				local none = { nodes = {}, usual = {}, devices = {}, links = {} } --: is(none, State)
				if device then look(steps, device, told, set) else set(none) end
			end)
			return steps.running
		end, change_is_muted = function(whether, told)
			--: is(whether, Boolean)
			--: is(told, results.Told(results.Nothing))
			return doing(serial, function(number) return wpctl.set_mute.call({ wpctl.set_mute.raw(number), wpctl.set_mute.raw(whether and "1" or "0") }) end)(told)
		end }
		--: is(own, sound_devices.Levels)
		return own
	end
	--: is_function(levels_of, { Number }, { sound_devices.Levels })

	-- A device has routes for all of its nodes; those of a node have its direction and its number in the device's profile.
	local function plugs_of(node, state)
		--: is(node, Node)
		--: is(state, State)
		local plugs, params = {}, state.devices[schema.number(node.properties["device.id"]) or -1]
		--: is(plugs, List(sound_devices.Plug))
		local profile = schema.number(node.properties["card.profile.device"])
		if not params or not profile then return plugs end
		local used = {} --: is(used, Set(Number))
		for _, one in ipairs(schema.items(params.Route) or {}) do
			local fields = schema.fields(one) or NONE
			local index = schema.number(fields.index)
			if index and schema.number(fields.device) == profile then used[index] = true end
		end
		for _, one in ipairs(schema.items(params.EnumRoute) or {}) do
			local fields, is_ours = schema.fields(one) or NONE, false
			local index, availability = schema.number(fields.index), schema.text(fields.available)
			for _, own in ipairs(schema.items(fields.devices) or {}) do is_ours = is_ours or schema.number(own) == profile end
			if index and is_ours then
				local is_in = nil --: is(is_in, Optional(Boolean))
				if availability == "yes" then is_in = true elseif availability == "no" then is_in = false end
				plugs[#plugs + 1] = { name = schema.text(fields.description) or schema.text(fields.name) or tostring(index), is_plugged_in = is_in, is_used = used[index] == true,
					choose = doing(node.serial, function(number) return wpctl.set_route.call({ wpctl.set_route.raw(number), wpctl.set_route.raw(tostring(index)) }) end) }
			end
		end
		return plugs
	end
	--: is_function(plugs_of, { Node, State }, { List(sound_devices.Plug) })

	local serials = weak_map() --: is(serials, Map(sound_devices.SoundDevice, Number))
	local function list_devices(classes, key)
		--: is(classes, Set(String))
		--: is(key, String)
		return function(told)
			--: is(told, results.Told(List(sound_devices.SoundDevice)))
			local steps = results.steps()
			look(steps, nil, told, function(state)
				local devices = {} --: is(devices, List(sound_devices.SoundDevice))
				for _, node in ipairs(state.nodes) do
					if classes[node.class] then
						local name = schema.text(node.properties["node.name"]) or ""
						local device = { name = schema.text(node.properties["node.description"]) or name, is_usual = state.usual[key] == name, plugs = plugs_of(node, state), levels = levels_of(node.serial),
							make_usual = doing(node.serial, function(number) return wpctl.set_default.call({ wpctl.set_default.raw(number) }) end) }
						--: is(device, sound_devices.SoundDevice)
						if classes == OUTPUTS then serials[device] = node.serial end
						devices[#devices + 1] = device
					end
				end
				told(results.done(devices))
			end)
			return steps.running
		end
	end
	--: is_function(list_devices, { Set(String), String }, { Function({ results.Told(List(sound_devices.SoundDevice)) }, { results.Running }) })

	local function list_recording(told)
		--: is(told, results.Told(results.WithLosses(List(sound_devices.Recording))))
		local steps = results.steps()
		look(steps, nil, told, function(state)
			local recording, by_number, from_of = {}, {}, {} --: is(recording, List(sound_devices.Recording))
			--: is(by_number, Map(Number, Node)); is(from_of, Map(Number, List(Node)))
			for _, node in ipairs(state.nodes) do by_number[node.number] = node end
			local seen = {} --: is(seen, Set(String))
			for _, link in ipairs(state.links) do
				local from, mark, all = by_number[link.from], link.from .. " " .. link.to, from_of[link.to] or {}
				if from and not seen[mark] then
					from_of[link.to], seen[mark], all[#all + 1] = all, true, from
				end
			end
			for _, node in ipairs(state.nodes) do
				-- Whatever isn't a device itself and gets something from one, as JACK's programs have no class here. A stream for recording can also get what another program plays.
				if not OUTPUTS[node.class] and not INPUTS[node.class] then
					for _, from in ipairs(from_of[node.number] or {}) do
						if OUTPUTS[from.class] or INPUTS[from.class] or node.class == RECORDING then
							local properties = node.properties
							recording[#recording + 1] = { program_name = schema.text(properties["application.name"]) or schema.text(properties["node.name"]), about = schema.text(properties["media.name"]),
								from_name = schema.text(from.properties["node.description"]) or schema.text(from.properties["node.name"]), is_of_output = not INPUTS[from.class],
								stop = doing(node.serial, function(number) return pw_cli.itself.call({ pw_cli.itself.raw("destroy"), pw_cli.itself.raw(number) }) end, options.cli) }
						end
					end
				end
			end
			told(results.with_losses(recording, { sound_devices.PAST_THE_SERVER }))
		end)
		return steps.running
	end
	--: is_function(list_recording, { results.Told(results.WithLosses(List(sound_devices.Recording))) }, { results.Running })

	return { list_recording = list_recording, list_outputs = list_devices(OUTPUTS, "default.audio.sink"), list_inputs = list_devices(INPUTS, "default.audio.source"), list_playing = function(told)
		--: is(told, results.Told(List(sound_devices.Playing)))
		local steps = results.steps()
		look(steps, nil, told, function(state)
			local playing = {} --: is(playing, List(sound_devices.Playing))
			for _, node in ipairs(state.nodes) do
				if node.class == STREAM then
					local properties = node.properties
					playing[#playing + 1] = { program_name = schema.text(properties["application.name"]) or schema.text(properties["node.name"]), about = schema.text(properties["media.name"]), levels = levels_of(node.serial),
						move_to = function(device, done)
							local to = serials[device]
							if not to then return results.later(tools, done, results.failed("this isn't an output of the same server")) end
							local own = results.steps()
							again(own, to, done, function() again(own, node.serial, done, function(from)
								-- WirePlumber goes by it: "target.object" has the serial of where it is to be heard.
								running.run(options.metadata, own, metadata_made.itself.call({ metadata_made.itself.raw(tostring(from.number)), metadata_made.itself.raw("target.object"), metadata_made.itself.raw(tostring(to)),
									metadata_made.itself.raw("Spa:Id") }), done, function() done(results.nothing) end)
							end) end)
							return own.running
						end }
				end
			end
			told(results.done(playing))
		end)
		return steps.running
	end, follow = following.changes(options.dump, pw_dump.itself.call({ pw_dump.itself.monitor(), pw_dump.itself.no_colors() }), function(output)
		-- All that there is comes first, as one list.
		return output:find("\n%]\n") ~= nil
	end, nil) }
end
