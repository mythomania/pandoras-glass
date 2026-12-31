-- jack_connections(tools, bus) -> the connections.Connections of JACK, by the program that looks after its server on a bus of D-Bus (jackdbus). A server that was started without it isn't seen.
-- It is never started by this.
--
-- JACK counts ports from 1 again after a restart, so a number alone could mean another port.
local bus_outcomes = require("services.bus_outcomes")
local connecting = require("audio_io.port_connections_from_snapshots")
local connections = require("audio_io.port_connections")
local control = require("dbus.made.org_jackaudio_JackControl")
local patchbay = require("dbus.made.org_jackaudio_JackPatchbay")
local results = require("results")
local services = require("dbus.service")

local OPTIONS = { timeout_ms = bus_outcomes.WITHIN_MS, no_start = true }
--: is(OPTIONS, services.CallOptions)
-- jack/types.h: JackPortIsInput; the number of the sort is jackdbus' (patchbay.c)
local TAKES, MIDI = 1, 1
local TOGETHER_MS = 30

return function(tools, bus)
	--: is(tools, results.EventLoop)
	--: is(bus, services.Bus)
	local service = bus.service("org.jackaudio.service")
	local object = service.object("/org/jackaudio/Controller")

	local function look(steps, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ connecting.Graph }, {}))
		--: returns()
		bus_outcomes.ask(steps, false, function(done) return control.call.IsStarted(object, OPTIONS, done) end, fail, function(answer)
			if not answer.started then return fail({ discriminator = "not now", error_message = "JACK isn't running", retry_after_ms = nil }) end
			bus_outcomes.ask(steps, false, function(done) return patchbay.call.GetGraph(object, 0, OPTIONS, done) end, fail, function(found)
				local graph = { ports = {}, links = {} } --: is(graph, connecting.Graph)
				for _, client in ipairs(found.clients_and_ports) do
					for _, one in ipairs(client.item3) do
						graph.ports[#graph.ports + 1] = { key = ("%s:%s:%s"):format(one.item1, client.item2, one.item2), number = tonumber(one.item1) or 0, owner_name = client.item2, name = one.item2,
							kind = one.item4 == MIDI and "midi" or "sound", direction = one.item3 % 2 == TAKES and "takes" or "gives" }
					end
				end
				for i, one in ipairs(found.connections) do graph.links[i] = { from = tonumber(one.item3) or 0, to = tonumber(one.item7) or 0 } end
				next_(graph)
			end)
		end)
	end

	local function change(steps, from, to, is_wanted, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(from, connecting.End)
		--: is(to, connecting.End)
		--: is(is_wanted, Boolean)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		local act = is_wanted and patchbay.call.ConnectPortsByID or patchbay.call.DisconnectPortsByID
		bus_outcomes.ask(steps, true, function(done) return act(object, from.number, to.number, OPTIONS, done) end, fail, function() next_() end)
	end

	local function follow(follower)
		--: is(follower, results.EventListener(connections.SomethingChanged))
		--: returns(results.Operation)
		local steady, has_been, is_running, is_stopped = results.create_order_enforcing_listener(follower), false, false, false
		local function tell() if is_running then steady.on_event({}) end end
		local function runs(now)
			--: is(now, Boolean)
			--: returns()
			if is_stopped or now == is_running then return end
			is_running = now
			if not now then return steady.on_interrupted("JACK isn't running") end
			steady.on_started({ can_have_missed_events = has_been })
			has_been = true
		end
		local stops = {
			patchbay.hear.GraphChanged(object, function(signal) if signal then tools.schedule(tell, tools.now_ms() + TOGETHER_MS) end end),
			control.hear.ServerStarted(object, function(signal) if signal then runs(true) end end),
			control.hear.ServerStopped(object, function(signal) if signal then runs(false) end end),
			service.subscribe_to_availability(function(is_there_now)
				if not is_there_now then
					if not has_been and not is_running and not is_stopped then steady.on_interrupted("JACK isn't running") end
					return runs(false)
				end
				control.call.IsStarted(object, OPTIONS, function(answer)
					if answer and answer.started then runs(true) elseif not is_running and not is_stopped then steady.on_interrupted("JACK isn't running") end
				end)
			end) }
		return { cancel = function()
			is_stopped, is_running = true, false
			tools.schedule(tell, nil)
			for _, stop in ipairs(stops) do stop() end
		end }
	end

	return connecting.connections(tools, look, change, follow)
end
