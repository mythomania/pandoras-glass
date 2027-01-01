-- bluez_devices(tools, bus, radio) -> the nearby_devices.nearby_device.NearbyDevices of one Bluetooth radio, as BlueZ has them. bus: a connection to the system bus of its own, as BlueZ asks for codes
-- over it. radio: its name, such as "hci0"
--
-- A device that was paired is trusted, too: it can connect by itself later, as people expect of headphones. BlueZ forgets devices that were only found, some time after nobody looks around
-- any more, so one of them can be gone when it's to be paired.
local adapter_made = require("dbus.made.org_bluez_Adapter1")
local agents = require("dbus.made.org_bluez_AgentManager1")
local battery_made = require("dbus.made.org_bluez_Battery1")
local bus_objects = require("services.bus_objects")
local results_from_bus_calls = require("services.results_from_bus_calls")
local calls = require("dbus.calls")
local connections = require("dbus.connection")
local device_made = require("dbus.made.org_bluez_Device1")
local live = require("dbus.mirrored_objects")
local nearby = require("nearby_devices.nearby_device")
local results = require("results")
local services = require("dbus.service")

--: local Nothing = results.NoValue
-- A pairing that goes on. tell: who waits for the next step, if anybody does. ended: what became of it, if nobody did then
--: Going = { tell = Optional(Function({ results.Result(nearby.Pairing) }, {})), ended = Optional(results.Result(nearby.Pairing)), stop = Function({}, {}) }

local AGENT, AGENT_PATH = "org.bluez.Agent1", "/agent"
local REJECTED = "org.bluez.Error.Rejected"
local OPTIONS = bus_objects.CALL_OPTIONS
-- Somebody has to read a code and type it in. BlueZ and the other device give up before.
local PAIRING = { timeout_ms = 180000 } --: is(PAIRING, services.CallOptions)
local CONNECTING = { timeout_ms = 60000 } --: is(CONNECTING, services.CallOptions)
local AGAIN_MS = 1000
-- Names of icons (src/dbus-common.c, class_to_icon and gap_appearance_to_icon).
local WHAT = { ["audio-headset"] = "headset", ["audio-headphones"] = "headphones", ["audio-card"] = "loudspeaker", ["input-mouse"] = "mouse", ["input-keyboard"] = "keyboard", ["input-gaming"] = "game controller",
	["input-tablet"] = "drawing tablet", phone = "phone", computer = "computer", ["camera-photo"] = "camera", ["camera-video"] = "camera", printer = "printer", ["multimedia-player"] = "player", ["video-display"] = "screen" }
--: is(WHAT, Map(String, String))

return function(tools, bus, radio)
	--: is(tools, results.EventLoop)
	--: is(bus, services.Bus)
	--: is(radio, String)
	local service = bus.service("org.bluez")
	local root, adapter = service.object("/"), service.object("/org/bluez/" .. radio)
	local going = {} --: is(going, Map(String, Going))

	-- Whoever goes on waits for what comes next.
	local function go_on(own, answer, told)
		--: is(own, Going)
		--: is(answer, Function({}, {}))
		--: is(told, results.ResultCallback(nearby.Pairing))
		--: returns(results.Operation)
		local ended = own.ended
		if ended then return results.deliver_later(tools, told, ended) end
		own.tell = told
		answer()
		return { cancel = function() own.stop() end }
	end

	bus.set_call_handler(function(call)
		--: is(call, connections.Call)
		local member, body = call.message.member, call.body
		if call.message.interface ~= AGENT then return call.refuse("org.freedesktop.DBus.Error.UnknownMethod", "") end
		if member == "Release" or member == "Cancel" then return call.reply("", calls.write_nothing) end
		local own = going[body:o()]
		-- Another device wants something, and nobody here asked for that.
		if not own then return call.refuse(REJECTED, "nobody asked for this") end
		local tell, step = own.tell, nil
		--: is(step, Optional(nearby.Pairing))
		if member == "RequestConfirmation" then
			step = { discriminator = "compare", code = ("%06d"):format(body:u()), go_on = function(whether, told)
				return go_on(own, function()
					if whether then call.reply("", calls.write_nothing) else call.refuse(REJECTED, "it isn't the same") end
				end, told)
			end }
		elseif member == "DisplayPasskey" or member == "DisplayPinCode" then
			call.reply("", calls.write_nothing)
			local code = member == "DisplayPasskey" and ("%06d"):format(body:u()) or body:s()
			-- It's called again for each digit that is typed.
			if tell then step = { discriminator = "type there", code = code, go_on = function(told) return go_on(own, function() end, told) end } end
		elseif member == "RequestPasskey" or member == "RequestPinCode" then
			step = { discriminator = "type here", go_on = function(code, told)
				return go_on(own, function()
					local number = tonumber(code)
					if member == "RequestPinCode" then return call.reply("s", function(to) to:s(code) end) end
					if not number or number < 0 or number > 999999 or number % 1 ~= 0 then return call.refuse(REJECTED, "this code has only digits, six at most") end
					call.reply("u", function(to) to:u(number) end)
				end, told)
			end }
		else return call.reply("", calls.write_nothing) end
		own.tell = nil
		if tell and step then tell(results.success(step)) end
	end)
	-- Again each time it starts, as it forgets who that was. Only what is paired from here is asked here: the desktop's own agent stays the one for all else.
	root.subscribe_to_availability(function(is_there)
		if is_there then agents.call.RegisterAgent(service.object("/org/bluez"), AGENT_PATH, "KeyboardDisplay", OPTIONS, function() end) end
	end)

	local function pair(path, told)
		--: is(path, String)
		--: is(told, results.ResultCallback(nearby.Pairing))
		--: returns(results.Operation)
		if going[path] then return results.deliver_later(tools, told, { discriminator = "not now", error_message = "it's being paired already", retry_after_ms = nil }) end
		local device, stop_call = service.object(path), function() end
		local own = { tell = told, ended = nil, stop = function() end } --: is(own, Going)
		local function finish(result)
			--: is(result, results.Result(nearby.Pairing))
			--: returns()
			if own.ended then return end
			own.ended, going[path] = result, nil
			local tell = own.tell
			own.tell = nil
			if tell then tell(result) end
		end
		own.stop = function()
			if own.ended then return end
			stop_call()
			device_made.call.CancelPairing(device, OPTIONS, function() end)
			finish({ discriminator = "unclear", error_message = "it was stopped on the way" })
		end
		going[path] = own
		stop_call = device_made.call.Pair(device, PAIRING, function(answer, problem)
			if not answer then return finish(results_from_bus_calls.error_result_from_problem(problem, true)) end
			device_made.write.Trusted(device, true, OPTIONS, function()
				local paired = { discriminator = "paired" } --: is(paired, nearby.Paired)
				finish(results.success(paired))
			end)
		end)
		return { cancel = function() own.stop() end }
	end

	local function device_of(path, all)
		--: is(path, String)
		--: is(all, Map(String, bus_objects.InterfaceProperties))
		--: returns(nearby.NearbyDevice)
		local own, battery, object = all[device_made.NAME], all[battery_made.NAME], service.object(path)
		local icon, charge = bus_objects.get_text(own, "Icon"), bus_objects.get_number(battery, "Percentage")
		local is_paired, is_connected = bus_objects.get_boolean(own, "Paired"), bus_objects.get_boolean(own, "Connected")
		return { name = bus_objects.get_text(own, "Alias") or bus_objects.get_text(own, "Address") or "", what = icon and WHAT[icon], belongs_here = is_paired, is_connected = is_connected, charge = charge and charge / 100,
			pair = not is_paired and function(told) return pair(path, told) end or nil,
			connect = is_paired and not is_connected and function(told) return results_from_bus_calls.start_operation_without_value(function(done) return device_made.call.Connect(object, CONNECTING, done) end, told) end or nil,
			disconnect = is_connected and function(told) return results_from_bus_calls.start_operation_without_value(function(done) return device_made.call.Disconnect(object, OPTIONS, done) end, told) end or nil,
			forget = is_paired and function(told) return results_from_bus_calls.start_operation_without_value(function(done) return adapter_made.call.RemoveDevice(adapter, path, OPTIONS, done) end, told) end or nil }
	end
	local function is_ours(own)
		--: is(own, bus_objects.InterfaceProperties)
		--: returns(Boolean)
		return bus_objects.get_text(own, "Adapter") == adapter.path
	end

	local function list(told)
		--: is(told, results.ResultCallback(List(nearby.NearbyDevice)))
		--: returns(results.Operation)
		local steps = results.create_operation_sequence()
		bus_objects.get_managed_objects(steps, root, told, function(objects)
			if not objects[adapter.path] then return told(results.failed("there is no Bluetooth radio " .. radio)) end
			local all = {} --: is(all, List(nearby.NearbyDevice))
			for _, one in ipairs(bus_objects.list_objects_with_interface(objects, device_made.NAME)) do if is_ours(one.interface_properties) then all[#all + 1] = device_of(one.path, one.properties_by_interface) end end
			table.sort(all, function(a, b)
				if a.belongs_here ~= b.belongs_here then return a.belongs_here end
				return a.name < b.name
			end)
			told(results.success(all))
		end)
		return steps.operation
	end

	local function look_around(follower)
		--: is(follower, results.EventListener(nearby.NearbyDevice))
		local steady, is_stopped, is_first, is_looking, known = results.create_order_enforcing_listener(follower), false, true, false, {}
		--: is(known, Map(String, String))
		local begin = function() end
		local objects_now = nil --: is(objects_now, Optional(bus_objects.ManagedObjects))
		local function tell_new()
			local objects = objects_now
			if not is_looking or not objects then return end
			for _, one in ipairs(bus_objects.list_objects_with_interface(objects, device_made.NAME)) do
				-- Without a strength, it's only remembered and wasn't heard now.
				if is_ours(one.interface_properties) and (bus_objects.get_number(one.interface_properties, "RSSI") or bus_objects.get_boolean(one.interface_properties, "Connected")) then
					local own = device_of(one.path, one.properties_by_interface)
					-- A name often comes after the device itself. How strong it is changes all the time, and isn't told.
					local now = ("%s %s %s %s"):format(own.name, tostring(own.what), tostring(own.belongs_here), tostring(own.is_connected))
					if known[one.path] ~= now then
						known[one.path] = now
						steady.on_event(own)
					end
				end
			end
		end
		local function fail(why)
			--: is(why, String)
			--: returns()
			if is_stopped then return end
			is_looking = false
			steady.on_interrupted(why)
			tools.schedule(begin, tools.now_ms() + AGAIN_MS)
		end
		begin = function()
			if is_stopped or is_looking then return end
			adapter_made.call.StartDiscovery(adapter, OPTIONS, function(answer, problem)
				if is_stopped then
					if answer then adapter_made.call.StopDiscovery(adapter, OPTIONS, function() end) end
					return
				end
				if not answer then return fail(results.error_message_from_result(results_from_bus_calls.error_result_from_problem(problem, false))) end
				is_looking = true
				steady.on_started({ can_have_missed_events = not is_first })
				is_first = false
				tell_new()
			end)
		end
		local following = live.objects(root, OPTIONS, function(objects, problem)
			objects_now = objects
			if not objects then return fail(problem and problem.text or "BlueZ is gone") end
			local own = (objects[adapter.path] or {})[adapter_made.NAME]
			if is_looking and not (own and bus_objects.get_boolean(own, "Powered")) then return fail("Bluetooth is off") end
			tell_new()
		end)
		begin()
		return { cancel = function()
			if is_stopped then return end
			is_stopped = true
			following.stop()
			tools.schedule(begin, nil)
			if is_looking then adapter_made.call.StopDiscovery(adapter, OPTIONS, function() end) end
		end }
	end

	return { list = list, look_around = look_around, radio = { find_whether_on = function(told)
		return results_from_bus_calls.start_operation(false, function(done) return adapter_made.read.Powered(adapter, OPTIONS, done) end, told)
	end, change = function(whether, told)
		return results_from_bus_calls.start_operation_without_value(function(done) return adapter_made.write.Powered(adapter, whether, OPTIONS, done) end, told)
	end } }
end
