-- kde_connect_devices(tools, service) -> the nearby_devices.nearby_device.NearbyDevices of KDE Connect: phones and other computers in the same network that run it too. service:
-- org.kde.kdeconnect of the session's bus
--
-- Its daemon connects to all that it can reach by itself, so there is nothing to connect or disconnect. When something pairs, the other device asks its person whether the code is the same and
-- decides alone; whoever says here that it isn't takes the request back. It has no radio of its own, and the charge isn't told: that's one of its plugins.
local results_from_bus_calls = require("services.results_from_bus_calls")
local daemon_made = require("dbus.made.org_kde_kdeconnect_daemon")
local device_made = require("dbus.made.org_kde_kdeconnect_device")
local nearby = require("nearby_devices.nearby_device")
local results = require("results")
local services = require("dbus.service")

--: local Nothing = results.NoValue
--: Known = { path = String, own = device_made.Properties }

local ROOT = "/modules/kdeconnect"
local OPTIONS = { timeout_ms = results_from_bus_calls.CALL_TIMEOUT_MS } --: is(OPTIONS, services.CallOptions)
-- PairState (core/pairstate.h). A request ends by itself after 30 s, on both sides (core/pairinghandler.cpp).
local NOT_PAIRED, PAIRED = 0, 3
local AGAIN_MS = 1000
-- Device::type
local WHAT = { smartphone = "phone", phone = "phone", tablet = "tablet", desktop = "computer", laptop = "computer", tv = "screen" }
--: is(WHAT, Map(String, String))

return function(tools, service)
	--: is(tools, results.EventLoop)
	--: is(service, services.Service)
	local daemon = service.object(ROOT)

	local function pair(path, told)
		--: is(path, String)
		--: is(told, results.ResultCallback(nearby.Pairing))
		--: returns(results.Operation)
		local device, steps, tell, ended = service.object(path), results.create_operation_sequence(), told, nil
		--: is(tell, Optional(results.ResultCallback(nearby.Pairing))); is(ended, Optional(results.Result(nearby.Pairing)))
		local stop_state, stop_failed = function() end, function() end
		local function finish(result)
			--: is(result, results.Result(nearby.Pairing))
			--: returns()
			if ended then return end
			ended = result
			stop_state()
			stop_failed()
			local own = tell
			tell = nil
			if own then own(result) end
		end
		local function give_up(result)
			--: is(result, results.Result(nearby.Pairing))
			--: returns()
			if ended then return end
			device_made.call.cancelPairing(device, OPTIONS, function() end)
			finish(result)
		end
		local stopped = { cancel = function()
			if ended then return end
			steps.operation.cancel()
			give_up({ discriminator = "unclear", error_message = "it was stopped on the way" })
		end } --: is(stopped, results.Operation)
		local function fail(trouble)
			--: is(trouble, results.ErrorResult)
			--: returns()
			finish(trouble)
		end
		stop_state = device_made.hear.pairStateChanged(device, function(signal, problem)
			if not signal then return finish(results_from_bus_calls.error_result_from_problem(problem, true)) end
			if signal.pairState == PAIRED then
				local paired = { discriminator = "paired" } --: is(paired, nearby.Paired)
				return finish(results.success(paired))
			end
			if signal.pairState == NOT_PAIRED then finish(results.failed("the other device didn't agree")) end
		end)
		stop_failed = device_made.hear.pairingFailed(device, function(signal) if signal then finish(results.failed(signal.error)) end end)
		results_from_bus_calls.run_call(steps, true, function(done) return device_made.call.requestPairing(device, OPTIONS, done) end, fail, function()
			results_from_bus_calls.run_call(steps, false, function(done) return device_made.read.verificationKey(device, OPTIONS, done) end, fail, function(code)
				local own = tell
				if ended or not own then return end
				tell = nil
				local step = { discriminator = "compare", code = code, go_on = function(whether, told_again)
					if not whether then give_up(results.failed("it isn't the same")) end
					local result = ended
					if result then return results.deliver_later(tools, told_again, result) end
					tell = told_again
					return stopped
				end }
				--: is(step, nearby.Compare)
				own(results.success(step))
			end)
		end)
		return stopped
	end

	local function device_of(known)
		--: is(known, Known)
		--: returns(nearby.NearbyDevice)
		local own, object = known.own, service.object(known.path)
		local type_, is_paired, is_there = own.type, own.isPaired == true, own.isReachable == true
		return { name = own.name or "", what = type_ and WHAT[type_], belongs_here = is_paired, is_connected = is_paired and is_there, charge = nil,
			pair = not is_paired and is_there and function(told) return pair(known.path, told) end or nil, connect = nil, disconnect = nil,
			forget = is_paired and function(told) return results_from_bus_calls.start_operation_without_value(function(done) return device_made.call.unpair(object, OPTIONS, done) end, told) end or nil }
	end

	local function find(steps, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(Known) }, {}))
		--: returns()
		results_from_bus_calls.run_call(steps, false, function(done) return daemon_made.call.devices(daemon, false, false, OPTIONS, done) end, fail, function(answer)
			local all, at = {}, 0
			--: is(all, List(Known))
			local function next_one()
				--: returns()
				at = at + 1
				local id = answer.item1[at]
				if not id then return next_(all) end
				local path = ROOT .. "/devices/" .. id
				results_from_bus_calls.run_call(steps, false, function(done)
					local own = { stop = function() end }
					local following = device_made.follow(service.object(path), OPTIONS, function(now, problem)
						own.stop()
						done(now, problem)
					end)
					own.stop = following.stop
					return following.stop
				end, function(trouble)
					if trouble.discriminator == "stopped" or trouble.discriminator == "not now" then return fail(trouble) end
					-- It went meanwhile.
					next_one()
				end, function(now)
					all[#all + 1] = { path = path, own = now }
					next_one()
				end)
			end
			next_one()
		end)
	end

	return { list = function(told)
		--: is(told, results.ResultCallback(List(nearby.NearbyDevice)))
		local steps = results.create_operation_sequence()
		find(steps, told, function(found)
			local all = {} --: is(all, List(nearby.NearbyDevice))
			for i, one in ipairs(found) do all[i] = device_of(one) end
			table.sort(all, function(a, b)
				if a.belongs_here ~= b.belongs_here then return a.belongs_here end
				return a.name < b.name
			end)
			told(results.success(all))
		end)
		return steps.operation
	end, look_around = function(follower)
		--: is(follower, results.EventListener(nearby.NearbyDevice))
		local steady, is_first, is_stopped, is_looking, wants_more, known = results.create_order_enforcing_listener(follower), true, false, false, false, {}
		--: is(known, Map(String, String))
		local steps = results.create_operation_sequence()
		local look = function() end
		look = function()
			if is_stopped then return end
			if is_looking then
				wants_more = true
				return
			end
			is_looking, wants_more = true, false
			find(steps, function(trouble)
				is_looking = false
				if is_stopped then return end
				steady.on_interrupted(results.error_message_from_result(trouble))
				tools.schedule(look, tools.now_ms() + AGAIN_MS)
			end, function(found)
				is_looking = false
				if is_stopped then return end
				steady.on_started({ can_have_missed_events = not is_first })
				is_first = false
				for _, one in ipairs(found) do
					local own = device_of(one)
					local now = ("%s %s %s"):format(own.name, tostring(own.belongs_here), tostring(one.own.isReachable))
					if known[one.path] ~= now then
						known[one.path] = now
						if one.own.isReachable and not is_stopped then steady.on_event(own) end
					end
				end
				if wants_more then look() end
			end)
		end
		local function soon() if not is_stopped then tools.schedule(look, tools.now_ms()) end end
		local stops = { daemon_made.hear.deviceListChanged(daemon, soon), daemon_made.hear.deviceVisibilityChanged(daemon, soon) }
		--: is(stops, List(Function({}, {})))
		-- It says once more to the whole network that it's there, which the others answer.
		daemon_made.call.forceOnNetworkChange(daemon, OPTIONS, function() end)
		look()
		return { cancel = function()
			if is_stopped then return end
			is_stopped = true
			for _, stop in ipairs(stops) do stop() end
			tools.schedule(look, nil)
			steps.operation.cancel()
		end }
	end, radio = nil }
end
