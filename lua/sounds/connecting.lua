-- connecting.connections(tools, look, change, follow) -> the connections.Connections of a server that can tell all its ports and links at once. What can be connected is decided here, the same for
-- all of them.
--
--   look(steps, fail, next): next(Graph): as it is now
--   change(steps, from, to, is_wanted, fail, next): connects the Ends or disconnects them; both are there, and it isn't so already
--   follow(follower): as in connections.Connections
--   End: key: the same only for the same port, also after the server was started again. number: how the server calls it for now
--   Link: the numbers of its ends
local connections = require("sounds.connections")
local results = require("results")

--: local Port = connections.Port
--: local Steps = results.Steps
--: End = { key = String, number = Number, owner_name = String, name = String, kind = connections.Kind, direction = connections.Direction }
--: Link = { from = Number, to = Number }
--: Graph = { ports = List(End), links = List(Link) }

local M = {}

local function find(graph, key)
	--: is(graph, Graph)
	--: is(key, String)
	for _, one in ipairs(graph.ports) do if one.key == key then return one end end
	return nil
end
--: is_function(find, { Graph, String }, { Optional(End) })

function M.connections(tools, look, change, follow)
	--: is(tools, results.Tools)
	--: is(look, Function({ Steps, Function({ results.Trouble }, {}), Function({ Graph }, {}) }, {}))
	--: is(change, Function({ Steps, End, End, Boolean, Function({ results.Trouble }, {}), Function({}, {}) }, {}))
	--: is(follow, Function({ results.Follower(connections.SomethingChanged) }, { results.Running }))
	local ends = weak_map()
	--: is(ends, Map(Port, End))
	local port_of

	local function make(own, other, is_wanted, told)
		--: is(own, End)
		--: is(other, Port)
		--: is(is_wanted, Boolean)
		--: is(told, results.Told(results.Nothing))
		local its = ends[other]
		local why = not its and "this port is one of another server" or other.kind ~= own.kind and "one is for sound and the other for MIDI"
			or other.direction == own.direction and (own.direction == "gives" and "both give, and none takes" or "both take, and none gives") or nil
		if why or not its then return results.later(tools, told, results.failed(why or "")) end
		local giver, taker = own.direction == "gives" and own or its, own.direction == "gives" and its or own
		local steps = results.steps()
		look(steps, told, function(graph)
			local from, to = find(graph, giver.key), find(graph, taker.key)
			if not from or not to then return told(results.failed("one of the ports is gone")) end
			local is_connected = false
			for _, one in ipairs(graph.links) do if one.from == from.number and one.to == to.number then is_connected = true end end
			if is_connected == is_wanted then return told(results.nothing) end
			change(steps, from, to, is_wanted, told, function() told(results.nothing) end)
		end)
		return steps.running
	end
	--: is_function(make, { End, Port, Boolean, results.Told(results.Nothing) }, { results.Running })

	port_of = function(own)
		--: is(own, End)
		local port = { owner_name = own.owner_name, name = own.name, kind = own.kind, direction = own.direction, list_connected = function(told)
			--: is(told, results.Told(List(Port)))
			local steps = results.steps()
			look(steps, told, function(graph)
				local now = find(graph, own.key)
				if not now then return told(results.failed("the port is gone")) end
				local others = {} --: is(others, List(Port))
				for _, link in ipairs(graph.links) do
					local number = link.from == now.number and link.to or link.to == now.number and link.from or nil
					for _, one in ipairs(graph.ports) do if one.number == number then others[#others + 1] = port_of(one) end end
				end
				told(results.done(others))
			end)
			return steps.running
		end, connect = function(other, told) return make(own, other, true, told) end, disconnect = function(other, told) return make(own, other, false, told) end }
		--: is(port, Port)
		ends[port] = own
		return port
	end
	--: is_function(port_of, { End }, { Port })

	return { list_ports = function(told)
		--: is(told, results.Told(List(Port)))
		local steps = results.steps()
		look(steps, told, function(graph)
			local all = {} --: is(all, List(Port))
			for i, one in ipairs(graph.ports) do all[i] = port_of(one) end
			told(results.done(all))
		end)
		return steps.running
	end, follow = follow }
end
--: is_function(M.connections, { results.Tools, Function({ Steps, Function({ results.Trouble }, {}), Function({ Graph }, {}) }, {}), Function({ Steps, End, End, Boolean, Function({ results.Trouble }, {}), Function({}, {}) }, {}), Function({ results.Follower(connections.SomethingChanged) }, { results.Running }) }, { connections.Connections })

return M
