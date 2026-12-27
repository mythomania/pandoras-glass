-- The sounds.sound_graph.SoundGraph of a PipeWire server, in its own protocol (sounds.pipewire_native). It connects when it's first asked and keeps what the server tells
-- from then on, so a look reads nothing; a server that went away is tried again every AGAIN_MS while somebody follows, and with the next look.
--
--   graph(opts) -> SoundGraph. opts:
--     connect() -> a socket to the server's socket file (linux.sockets), or nil and why
--     watch, memory, close: as sounds.pipewire_native has them. tools: results.Tools. name: this program's, for the server's lists
--     listen(taps, follower): sounds.pulse_levels' listen, or nil: then follow_levels is nil
--
-- A line here is all links between the ports of two nodes. What a session manager (WirePlumber, pipewire-media-session) linked is "system"; it looks at its own links
-- only, so a line that is made here stays when it links anew, and one of its own that is removed here can come back when it next decides.
-- Links made here stay when this program ends ("object.linger"), as a person asked for them and not this program for itself.
local memories = require("bind.memory")
local native = require("sounds.pipewire_native")
local libc = require("c.libc")
local pod = require("sounds.pipewire_pod")
local pulse_levels = require("sounds.pulse_levels")
local results = require("results")
local sockets = require("linux.sockets")
local sound_graph = require("sounds.sound_graph")

--: Kind = OneOf("program", "device", "monitor", "made here")
--: Options = {
--:   connect = Function({}, { Optional(sockets.Socket), Optional(String) }),
--:   watch = Function({ libc.Descriptor, Optional(Function({}, {})), Optional(String) }, {}),
--:   memory = memories.Memory,
--:   close = Function({ libc.Descriptor }, {}),
--:   tools = results.Tools,
--:   name = String,
--:   listen = Optional(Function({ List(pulse_levels.Tap), results.Follower(List(sound_graph.Level)) }, { results.Running })),
--: }
-- state: pw_node_state, of which RUNNING is the one in which samples go through.
--: Node = {
--:   id = Number,
--:   serial = String,
--:   properties = Map(String, String),
--:   state = Number,
--: }
--: Port = {
--:   node = Number,
--:   gives = Boolean,
--:   is_monitor = Boolean,
--:   channel = String,
--:   order = Number,
--: }
--: Link = {
--:   from_node = Number,
--:   from_port = Number,
--:   to_node = Number,
--:   to_port = Number,
--:   client = Optional(Number),
--: }
--: Client = {
--:   name = String,
--:   process_number = Optional(Number),
--: }
-- What the server has, by the numbers that it gives them for as long as they exist.
--: Seen = {
--:   nodes = Map(Number, Node),
--:   ports = Map(Number, Port),
--:   links = Map(Number, Link),
--:   clients = Map(Number, Client),
--: }

local AGAIN_MS, TOGETHER_MS = 2000, 50
local RUNNING = 3
local REGISTRY = { bind = 1, destroy = 2 }
local REGISTRY_EVENTS = { global = 0, global_remove = 1 }
local NODE_INFO, NODE_PROPERTIES_CHANGED = 0, 8
local MANAGERS = { WirePlumber = true, ["pipewire-media-session"] = true }
--: is(MANAGERS, Set(String))
local GIVES, TAKES, MONITOR = "gives", "takes", "monitor"
-- The property that sounds.pulse_levels puts on its listeners.
local MADE_HERE = pulse_levels.MARK

-- Which side of its node a port is; nil: none that is shown. A monitor is what loudspeakers play. The ports of a made-up microphone (a null sink with the class of a
-- source) are marked as monitors too, and are what it gives; those of a program's stream repeat what it takes, and are left out.
local function side_of(node, port)
	--: is(node, Node); is(port, Port)
	if not port.gives then return TAKES end
	if not port.is_monitor then return GIVES end
	local class = node.properties["media.class"] or ""
	return class == "Audio/Sink" and MONITOR or class:find("^Audio/Source") and GIVES or nil
end
--: is_function(side_of, { Node, Port }, { Optional(String) })

-- What a node is as a thing that gives (as its monitor, too) and as one that takes, by its class and its ports; nil: it's none.
local function kinds_of(node, has)
	--: is(node, Node); is(has, Map(String, Boolean))
	local class = node.properties["media.class"] or ""
	local gives, takes, monitor = nil, nil, nil --: is(gives, Optional(Kind)); is(takes, Optional(Kind)); is(monitor, Optional(Kind))
	if node.properties[MADE_HERE] then
		if has[GIVES] then gives = "made here" end
		if has[TAKES] then takes = "made here" end
		return gives, takes, monitor
	end
	if class:find("^Video") or class:find("^Midi") then return gives, takes, monitor end
	local is_sink = class == "Audio/Sink"
	-- Otherwise a program's stream, or a JACK program, which has no class. A made-up microphone also takes what programs play into it.
	local kind = class:find("^Audio/") and "device" or "program" --: is(kind, Kind)
	if has[GIVES] and not is_sink then gives = kind end
	if has[TAKES] then takes = kind end
	if has[MONITOR] and is_sink then monitor = "monitor" end
	return gives, takes, monitor
end
--: is_function(kinds_of, { Node, Map(String, Boolean) }, { Optional(Kind), Optional(Kind), Optional(Kind) })

return function(opts)
	--: is(opts, Options)
	local tools = opts.tools
	local seen = { nodes = {}, ports = {}, links = {}, clients = {} } --: is(seen, Seen)
	local conn, registry = nil, 0 --: is(conn, Optional(native.Connection))
	local is_ready, trouble, tried_at = false, nil, nil --: is(trouble, Optional(String)); is(tried_at, Optional(Number))
	local waiting = {} --: is(waiting, List(Function({}, {})))
	local followers = {} --: is(followers, Set(results.Follower(sound_graph.SomethingChanged)))
	local has_been, generation = false, 0

	local function tell()
		for follower in pairs(followers) do follower.heard({}) end
	end
	local function changed()
		if is_ready then tools.wake(tell, tools.now_ms() + TOGETHER_MS) end
	end

	local function hear_node(node)
		--: is(node, Node)
		return function(opcode, r)
			--: is(opcode, Number); is(r, pod.Reader)
			if opcode ~= NODE_INFO then return end
			r:skip()
			r:skip()
			r:skip()
			local mask = r:long()
			r:skip()
			r:skip()
			node.state = r:int()
			r:skip()
			if math.floor(mask / NODE_PROPERTIES_CHANGED) % 2 == 1 then
				for key, text in pairs(r:dict()) do node.properties[key] = text end
			end
			changed()
		end
	end
	--: is_function(hear_node, { Node }, { native.Hear })

	local function hear_registry(own)
		--: is(own, native.Connection)
		return function(opcode, r)
			--: is(opcode, Number); is(r, pod.Reader)
			if opcode == REGISTRY_EVENTS.global_remove then
				local id = r:int()
				seen.nodes[id], seen.ports[id], seen.links[id], seen.clients[id] = nil, nil, nil, nil
				return changed()
			end
			if opcode ~= REGISTRY_EVENTS.global then return end
			local id = r:int()
			r:skip()
			local kind = r:text() or ""
			r:skip()
			local properties = r:dict()
			if kind == "PipeWire:Interface:Node" then
				local node = { id = id, serial = properties["object.serial"] or tostring(id), properties = properties, state = 0 } --: is(node, Node)
				seen.nodes[id] = node
				-- Only its own description has what plays, the program's number and whether it runs.
				own:send(registry, REGISTRY.bind, { pod.int(id), pod.text(kind), pod.int(native.VERSION), pod.int(own:claim(hear_node(node), nil)) })
			elseif kind == "PipeWire:Interface:Port" then
				local node, format = tonumber(properties["node.id"]), properties["format.dsp"] or ""
				if node and format:find("audio", 1, true) then
					seen.ports[id] = { node = node, gives = properties["port.direction"] == "out", is_monitor = properties["port.monitor"] == "true", channel = properties["audio.channel"] or "",
						order = tonumber(properties["port.id"]) or id }
				end
			elseif kind == "PipeWire:Interface:Link" then
				local from_node, from_port = tonumber(properties["link.output.node"]), tonumber(properties["link.output.port"])
				local to_node, to_port = tonumber(properties["link.input.node"]), tonumber(properties["link.input.port"])
				if from_node and from_port and to_node and to_port then
					seen.links[id] = { from_node = from_node, from_port = from_port, to_node = to_node, to_port = to_port, client = tonumber(properties["client.id"]) }
				end
			elseif kind == "PipeWire:Interface:Client" then
				seen.clients[id] = { name = properties["application.name"] or "", process_number = tonumber(properties["pipewire.sec.pid"]) }
			end
			changed()
		end
	end
	--: is_function(hear_registry, { native.Connection }, { native.Hear })

	local again = function() end
	local function answer()
		local all = waiting
		waiting = {}
		for _, one in ipairs(all) do one() end
	end
	local function lose(why)
		--: is(why, String)
		conn, is_ready, trouble, generation = nil, false, why, generation + 1
		seen = { nodes = {}, ports = {}, links = {}, clients = {} }
		tools.wake(tell, nil)
		answer()
		for follower in pairs(followers) do follower.interrupted(why) end
		if next(followers) then tools.wake(again, tools.now_ms() + AGAIN_MS) end
	end
	local function begin()
		if conn then return end
		tried_at = tools.now_ms()
		local socket, why = opts.connect()
		if not socket then return lose(why or "no PipeWire server found") end
		generation = generation + 1
		local mine = generation
		local own = native.connection({ socket = socket, watch = opts.watch, memory = opts.memory, close = opts.close, properties = { ["application.name"] = opts.name }, lost = function(reason)
			if mine == generation then lose(reason) end
		end })
		if own.dead then return end
		conn, trouble = own, nil
		registry = own:claim(hear_registry(own), nil)
		own:send(0, native.CORE.get_registry, { pod.int(native.VERSION), pod.int(registry) })
		-- Once for what there is, and once more for the nodes' own descriptions, which were asked for meanwhile.
		own:sync(function() own:sync(function()
			if mine ~= generation then return end
			is_ready = true
			answer()
			for follower in pairs(followers) do follower.started({ can_have_missed_some = has_been }) end
			has_been = true
		end) end)
	end
	again = function() if next(followers) then begin() end end

	-- next_(): the server's things are known; fail: there is no server.
	local function ready(told, next_)
		--: is(told, Function({ results.Trouble }, {})); is(next_, Function({ native.Connection }, {}))
		local is_stopped = false
		local function go()
			local own = conn
			if is_stopped then return end
			if not own or not is_ready then return told({ is = "not now", why = trouble or "no PipeWire server found", again_in_ms = AGAIN_MS }) end
			next_(own)
		end
		if is_ready then tools.wake(go, tools.now_ms()) else
			waiting[#waiting + 1] = go
			if not conn and (tools.now_ms() - (tried_at or -AGAIN_MS) >= AGAIN_MS or not next(followers)) then begin() elseif not conn then tools.wake(answer, tools.now_ms()) end
		end
		return { stop = function() is_stopped = true end, follow_progress = nil }
	end
	--: is_function(ready, { Function({ results.Trouble }, {}), Function({ native.Connection }, {}) }, { results.Running })

	local function ports_of(node, which)
		--: is(node, Node); is(which, String)
		local all = {} --: is(all, List(Number))
		for id, port in pairs(seen.ports) do
			if port.node == node.id and side_of(node, port) == which then all[#all + 1] = id end
		end
		table.sort(all, function(a, b)
			local one, other = seen.ports[a], seen.ports[b]
			return (one and one.order or a) < (other and other.order or b)
		end)
		return all
	end
	--: is_function(ports_of, { Node, String }, { List(Number) })

	-- The node and which of its sides a key means.
	local function find(key)
		--: is(key, String)
		local serial, which = key:match("^(%d+) (%l+)$")
		if not serial or not which then return nil, "" end
		for _, node in pairs(seen.nodes) do if node.serial == serial then return node, which end end
		return nil, ""
	end
	--: is_function(find, { String }, { Optional(Node), String })

	local function look(told)
		--: is(told, results.Told(sound_graph.Graph))
		return ready(told, function()
			local graph = { things = {}, lines = {} } --: is(graph, sound_graph.Graph)
			local sides = {} --: is(sides, Map(Number, Map(String, Boolean)))
			for _, port in pairs(seen.ports) do
				local has, node = sides[port.node] or {}, seen.nodes[port.node]
				sides[port.node] = has
				local side = node and side_of(node, port)
				if side then has[side] = true end
			end
			local known = {} --: is(known, Set(String))
			for id, node in pairs(seen.nodes) do
				local properties = node.properties
				local gives, takes, monitor = kinds_of(node, sides[id] or {})
				local client = seen.clients[tonumber(properties["client.id"]) or -1]
				-- The server for PulseAudio's protocol connects for each of its programs, so the process at the socket is that server and not the program.
				local is_relayed = properties["client.api"] == "pipewire-pulse"
				local function add(which, kind, other)
					--: is(which, String); is(kind, Optional(Kind)); is(other, Optional(String))
					if not kind then return end
					local name = kind == "program" and properties["application.name"] or properties["node.description"] or properties["node.nick"] or properties["application.name"] or properties["node.name"] or ""
					local about = properties["media.name"]
					local key = node.serial .. " " .. which
					known[key] = true
					graph.things[#graph.things + 1] = { key = key, gives = which ~= TAKES, kind = kind, name = name, about = about ~= name and about ~= "" and about or nil,
						icon_name = properties["application.icon-name"] or properties["application.icon_name"],
						process_number = tonumber(properties["application.process.id"]) or kind == "program" and not is_relayed and client and client.process_number or nil,
						application_id = kind == "program" and (properties["pipewire.access.portal.app_id"] or properties["application.id"]) or nil, program_file = kind == "program" and properties["application.process.binary"] or nil, other_side = other, is_busy = node.state == RUNNING }
				end
				add(GIVES, gives, takes and node.serial .. " " .. TAKES or nil)
				add(TAKES, takes, gives and node.serial .. " " .. GIVES or nil)
				add(MONITOR, monitor, nil)
			end
			local lines = {} --: is(lines, Map(String, sound_graph.Line))
			for _, link in pairs(seen.links) do
				local from, to, port = seen.nodes[link.from_node], seen.nodes[link.to_node], seen.ports[link.from_port]
				if not from or not to or not port then continue end
				local from_key, to_key = from.serial .. " " .. (side_of(from, port) or ""), to.serial .. " " .. TAKES
				if not known[from_key] or not known[to_key] then continue end
				-- A link has its client's number for as long as that client is connected, which a session manager always is. Without one, a program such as pw-link made
				-- it for somebody and left, or this one did before it was started again.
				local maker = seen.clients[link.client or -1]
				local is_system = maker ~= nil and MANAGERS[maker.name] == true
				local line = lines[from_key .. ">" .. to_key]
				if not line then
					local new = { from = from_key, to = to_key, is_busy = from.state == RUNNING and to.state == RUNNING, made_by = "system" } --: is(new, sound_graph.Line)
					line, lines[from_key .. ">" .. to_key], graph.lines[#graph.lines + 1] = new, new, new
				end
				if not is_system then line.made_by = "person" end
			end
			table.sort(graph.things, function(a, b) return a.key < b.key end)
			told(results.done(graph))
		end)
	end

	-- The pairs of ports that a line between these two is: those of the same channel; all with the one of a side that has one alone; else in their order.
	local function pairs_of(from, to)
		--: is(from, List(Number)); is(to, List(Number))
		local all = {} --: is(all, List({ from = Number, to = Number }))
		if #from == 1 or #to == 1 then
			for _, a in ipairs(from) do for _, b in ipairs(to) do all[#all + 1] = { from = a, to = b } end end
			return all
		end
		for _, a in ipairs(from) do
			for _, b in ipairs(to) do
				local one, other = seen.ports[a], seen.ports[b]
				if one and other and one.channel ~= "" and one.channel == other.channel then all[#all + 1] = { from = a, to = b } end
			end
		end
		if #all == 0 then for i = 1, math.min(#from, #to) do all[i] = { from = from[i] ?? 0, to = to[i] ?? 0 } end end
		return all
	end

	local function change(from_key, to_key, is_wanted, told)
		--: is(from_key, String); is(to_key, String); is(is_wanted, Boolean); is(told, results.Told(results.Nothing))
		return ready(told, function(own)
			local from, from_side = find(from_key)
			local to, to_side = find(to_key)
			if not from or not to then return told(results.failed("one of them no longer exists")) end
			if from_side == TAKES or to_side ~= TAKES then return told(results.failed("audio goes from an app or device that plays to one that records or outputs")) end
			local refused = nil --: is(refused, Optional(String))
			local there = {} --: is(there, Map(String, Number))
			for id, link in pairs(seen.links) do there[link.from_port .. ">" .. link.to_port] = id end
			local count = 0
			for _, pair in ipairs(pairs_of(ports_of(from, from_side), ports_of(to, TAKES))) do
				local link = there[pair.from .. ">" .. pair.to]
				count = count + 1
				if is_wanted and not link then
					own:send(0, native.CORE.create_object, { pod.text("link-factory"), pod.text("PipeWire:Interface:Link"), pod.int(native.VERSION), pod.dict({ ["link.output.node"] = tostring(from.id),
						["link.output.port"] = tostring(pair.from), ["link.input.node"] = tostring(to.id), ["link.input.port"] = tostring(pair.to), ["object.linger"] = "true" }),
						pod.int(own:claim(function() end, function(why)
							-- Somebody else linked them meanwhile.
							if not why:find("exist", 1, true) then refused = why end
						end)) })
				elseif not is_wanted and link then own:send(registry, REGISTRY.destroy, { pod.int(link) }) end
			end
			if count == 0 and is_wanted then return told(results.failed("one of them has no audio channels")) end
			own:sync(function()
				local why = refused
				if why then return told(results.failed(why)) end
				told(results.nothing)
			end)
		end)
	end
	--: is_function(change, { String, String, Boolean, results.Told(results.Nothing) }, { results.Running })

	local listen = opts.listen
	local function follow_levels(keys, follower)
		--: is(keys, List(String)); is(follower, results.Follower(sound_graph.Heard))
		local taps = {} --: is(taps, List(pulse_levels.Tap))
		if not listen then return { stop = function() end, follow_progress = nil } end
		for _, key in ipairs(keys) do
			local node, which = find(key)
			local serial = node and tonumber(node.serial)
			if node and serial and which ~= TAKES then
				taps[#taps + 1] = { key = key, serial = serial, node_name = node.properties["node.name"] or "", of = which == MONITOR and "monitor" or (node.properties["media.class"] or ""):find("^Stream") and "program" or "device" }
			end
		end
		return listen(taps, { started = follower.started, interrupted = follower.interrupted, heard = function(levels) follower.heard({ levels = levels }) end })
	end
	--: is_function(follow_levels, { List(String), results.Follower(sound_graph.Heard) }, { results.Running })
	local graph = { look = look, follow = function(follower)
		--: is(follower, results.Follower(sound_graph.SomethingChanged))
		followers[follower] = true
		if is_ready then tools.wake(function() if followers[follower] then follower.started({ can_have_missed_some = false }) end end, tools.now_ms()) else begin() end
		return { stop = function() followers[follower] = nil end, follow_progress = nil }
	end, connect = function(pair, told) return change(pair.from, pair.to, true, told) end, disconnect = function(pair, told) return change(pair.from, pair.to, false, told) end,
		levels = listen and function(given, told)
			--: is(given, sound_graph.Keys); is(told, results.Told(sound_graph.Levels))
			local levels = { follow = function(follower)
				--: is(follower, results.Follower(sound_graph.Heard))
				return follow_levels(given.keys, follower)
			end } --: is(levels, sound_graph.Levels)
			return results.later(tools, told, results.done(levels))
		end or nil } --: is(graph, sound_graph.SoundGraph)
	return graph
end
