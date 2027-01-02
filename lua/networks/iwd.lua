-- iwd_networks(tools, bus) -> the networks.network.Networks of iwd. bus: a connection to the system bus of its own, as iwd asks for passwords over it
--
-- iwd asks an agent for the password while it joins, and keeps it only if it was right. When joining fails with a password that was just given, it doesn't say why: that is taken for a
-- wrong one. What "joined" means to it is the radio's part: addresses come from it only if its main.conf says so (EnableNetworkConfiguration).
-- Networks with an account need a file that iwd reads (iwd.network(5)); without it, joining fails and says so.
local agents = require("dbus.made.net_connman_iwd_AgentManager")
local bus_objects = require("services.bus_objects")
local results_from_bus_calls = require("services.results_from_bus_calls")
local calls = require("dbus.calls")
local connections = require("dbus.connection")
local device_made = require("dbus.made.net_connman_iwd_Device")
local known_made = require("dbus.made.net_connman_iwd_KnownNetwork")
local state_subscriptions = require("services.state_subscriptions")
local network_made = require("dbus.made.net_connman_iwd_Network")
local networks = require("networks.network")
local problems = require("dbus.call_errors")
local results = require("results")
local services = require("dbus.service")
local station_made = require("dbus.made.net_connman_iwd_Station")

--: local Nothing = results.NoValue
local NAME, AGENT, AGENT_PATH = "net.connman.iwd", "net.connman.iwd.Agent", "/agent"
local OPTIONS = bus_objects.CALL_OPTIONS
-- To join can take several tries, by themselves.
local JOINING = { timeout_ms = 90000 } --: is(JOINING, services.CallOptions)
-- The "Type" of a network (iwd's doc/network-api.txt).
local PROTECTIONS = { open = "nothing", psk = "password", ["8021x"] = "account", wep = "unsafe", hotspot = "account" }
--: is(PROTECTIONS, Map(String, networks.Protection))

return function(tools, bus)
	--: is(tools, results.EventLoop)
	--: is(bus, services.Bus)
	local service = bus.service(NAME)
	local root = service.object("/")
	-- What the agent answers with, by the path of the network. is_wanted: it was asked for, and there was none.
	local logins, wanted = {}, {}
	--: is(logins, Map(String, results.Credentials)); is(wanted, Set(String))
	bus.set_call_handler(function(call)
		--: is(call, connections.Call)
		local member = call.message.member
		if call.message.interface ~= AGENT then return call.refuse("org.freedesktop.DBus.Error.UnknownMethod", "") end
		if member == "Release" or member == "Cancel" then return call.reply("", calls.write_nothing) end
		local path = call.body:o()
		local login = logins[path]
		if not login then
			wanted[path] = true
			return call.refuse(AGENT .. ".Error.Canceled", "nobody gave one")
		end
		if member == "RequestUserNameAndPassword" then return call.reply("ss", function(to)
			to:s(login.user_name)
			to:s(login.password)
		end) end
		call.reply("s", function(to) to:s(login.password) end)
	end)
	-- Again each time it starts, as it forgets who that was.
	root.subscribe_to_availability(function(is_there)
		if is_there then agents.call.RegisterAgent(service.object("/net/connman/iwd"), AGENT_PATH, OPTIONS, function() end) end
	end)

	local function join(path, protection, is_known, told)
		--: is(path, String)
		--: is(protection, networks.Protection)
		--: is(is_known, Boolean)
		--: is(told, results.ResultCallback(networks.Joined))
		--: returns(results.Operation)
		local object = service.object(path)
		-- login: nil for the first time.
		local function try(login, tell)
			--: is(login, Optional(results.Credentials))
			--: is(tell, results.ResultCallback(networks.Joined))
			--: returns(results.Operation)
			local steps = results.create_operation_sequence()
			local function need(is_first)
				--: is(is_first, Boolean)
				--: returns()
				local needs = { discriminator = "needs password", is_first = is_first, go_on = function(own, told_again) return try(own, told_again) end }
				--: is(needs, networks.NeedsPassword)
				tell(results.success(needs))
			end
			logins[path], wanted[path] = login, nil
			local is_over = false
			local stop = network_made.call.Connect(object, JOINING, function(answer, problem)
				if is_over then return end
				is_over = true
				logins[path] = nil
				if answer then
					local joined = { discriminator = "joined" } --: is(joined, networks.InIt)
					return tell(results.success(joined))
				end
				local name = problem and problem.name or ""
				if wanted[path] then return need(true) end
				if login and (name == NAME .. ".Failed" or name == NAME .. ".InvalidFormat") then return need(false) end
				tell(results_from_bus_calls.error_result_from_problem(problem, true))
			end)
			steps.set_current_operation({ cancel = function()
				if is_over then return end
				is_over = true
				stop()
				logins[path] = nil
				tell({ discriminator = "unclear", error_message = "it was stopped on the way" })
			end })
			return steps.operation
		end
		if protection == "password" and not is_known then
			local needs = { discriminator = "needs password", is_first = true, go_on = function(own, told_again) return try(own, told_again) end }
			--: is(needs, networks.NeedsPassword)
			return results.deliver_later(tools, told, results.success(needs))
		end
		return try(nil, told)
	end

	local function list(told)
		--: is(told, results.ResultCallback(List(networks.Network)))
		--: returns(results.Operation)
		local steps = results.create_operation_sequence()
		bus_objects.get_managed_objects(steps, root, told, function(objects)
			local all, strengths, met = {}, {}, {}
			--: is(all, List(networks.Network)); is(strengths, Map(String, Number)); is(met, Set(String))
			local function forget(path)
				--: is(path, Optional(String))
				--: returns(Optional(Function({ results.ResultCallback(Nothing) }, { results.Operation })))
				if not path then return nil end
				local own = service.object(path)
				return function(tell) return results_from_bus_calls.start_operation_without_value(function(done) return known_made.call.Forget(own, OPTIONS, done) end, tell) end
			end
			local function finish()
				for _, one in ipairs(bus_objects.list_objects_with_interface(objects, network_made.NAME)) do
					local own, station = one.interface_properties, bus_objects.get_text(one.interface_properties, "Device")
					local name, known, protection = bus_objects.get_text(own, "Name"), bus_objects.get_text(own, "KnownNetwork"), PROTECTIONS[bus_objects.get_text(own, "Type") or ""] or "unknown"
					local is_joined = bus_objects.get_boolean(own, "Connected")
					if known then met[known] = true end
					if name then
						local leave = nil --: is(leave, Optional(Function({ results.ResultCallback(Nothing) }, { results.Operation })))
						if is_joined and station then
							local at = service.object(station)
							leave = function(tell) return results_from_bus_calls.start_operation_without_value(function(done) return station_made.call.Disconnect(at, OPTIONS, done) end, tell) end
						end
						all[#all + 1] = { name = name, of_kind = "Wi-Fi", is_joined = is_joined, is_known = known ~= nil, is_in_reach = strengths[one.path] ~= nil or is_joined, strength = strengths[one.path], protection = protection,
							join = function(tell) return join(one.path, protection, known ~= nil, tell) end, leave = leave, forget = forget(known) }
					end
				end
				for _, one in ipairs(bus_objects.list_objects_with_interface(objects, known_made.NAME)) do
					local name = bus_objects.get_text(one.interface_properties, "Name")
					if name and not met[one.path] then
						all[#all + 1] = { name = name, of_kind = "Wi-Fi", is_joined = false, is_known = true, is_in_reach = false, strength = nil, protection = PROTECTIONS[bus_objects.get_text(one.interface_properties, "Type") or ""] or "unknown",
							join = function(tell) return results.deliver_later(tools, tell, { discriminator = "not now", error_message = "it isn't in reach", retry_after_ms = nil }) end, leave = nil, forget = forget(one.path) }
					end
				end
				networks.order(all)
				told(results.success(all))
			end
			local stations = bus_objects.list_objects_with_interface(objects, station_made.NAME)
			local function next_one()
				--: returns()
				local station = table.remove(stations, 1)
				if not station then return finish() end
				results_from_bus_calls.run_call(steps, false, function(done) return station_made.call.GetOrderedNetworks(service.object(station.path), OPTIONS, done) end, told, function(answer)
					-- In 1/100 dBm; -100 is as good as nothing, and more than -50 is no better, as NetworkManager counts it, too.
					for _, one in ipairs(answer.networks) do strengths[one.item1] = math.max(0, math.min(1, (one.item2 / 100 + 100) / 50)) end
					next_one()
				end)
			end
			next_one()
		end)
		return steps.operation
	end

	-- Runs f for the path of each object with this interface, one after the other.
	local function for_each(steps, interface, fail, f, finish)
		--: is(steps, results.OperationSequence)
		--: is(interface, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(f, Function({ services.ObjectProxy, bus_objects.InterfaceProperties, Function({}, {}) }, {}))
		--: is(finish, Function({}, {}))
		--: returns()
		bus_objects.get_managed_objects(steps, root, fail, function(objects)
			local left = bus_objects.list_objects_with_interface(objects, interface)
			if #left == 0 then return fail(results.failed("there is no Wi-Fi here")) end
			local function next_one()
				--: returns()
				local one = table.remove(left, 1)
				if not one then return finish() end
				f(service.object(one.path), one.interface_properties, next_one)
			end
			next_one()
		end)
	end

	local function look_around(told)
		--: is(told, results.ResultCallback(Nothing))
		--: returns(results.Operation)
		local steps = results.create_operation_sequence()
		for_each(steps, station_made.NAME, told, function(station, _, next_)
			results_from_bus_calls.run_call(steps, false, function(done) return station_made.call.Scan(station, OPTIONS, done) end, told, function()
				results_from_bus_calls.run_call(steps, false, function(done)
					local own, has_begun = { stop = function() end }, false
					local following = station_made.follow(station, OPTIONS, function(now, problem)
						if now and now.Scanning then has_begun = true end
						if now and (now.Scanning or not has_begun) then return end
						own.stop()
						done(now, problem)
					end)
					own.stop = following.stop
					return following.stop
				end, told, function() next_() end)
			end)
		end, function() told(results.success_without_value) end)
		return steps.operation
	end

	return { list = list, look_around = look_around, radio = { find_whether_on = function(told)
		local steps, is_on = results.create_operation_sequence(), false
		for_each(steps, device_made.NAME, told, function(_, own, next_)
			is_on = is_on or bus_objects.get_boolean(own, "Powered")
			next_()
		end, function() told(results.success(is_on)) end)
		return steps.operation
	end, change = function(whether, told)
		local steps = results.create_operation_sequence()
		for_each(steps, device_made.NAME, told, function(device, _, next_)
			results_from_bus_calls.run_call(steps, true, function(done) return device_made.write.Powered(device, whether, OPTIONS, done) end, told, function() next_() end)
		end, function() told(results.success_without_value) end)
		return steps.operation
	end }, follow = function(follower) return state_subscriptions.subscribe_to_state(tools, list, bus_objects.create_change_subscriber(root), networks.serialize_visible_state, follower) end }
end
