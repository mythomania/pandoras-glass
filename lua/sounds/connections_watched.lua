-- From lua/sounds/connections.lua. Made by lua/watching_from_annotations/write.lua: don't change it here.
local connections = require("sounds.connections")
local results = require("results")
local watching = require("watching")

--: Port_list_connected = { does = "connections.Port.list_connected", on = connections.Port, result = Optional(results.Result(List(connections.Port))) }
--: Port_connect = { does = "connections.Port.connect", on = connections.Port, given = connections.Port, result = Optional(results.Result(results.Nothing)) }
--: Port_disconnect = { does = "connections.Port.disconnect", on = connections.Port, given = connections.Port, result = Optional(results.Result(results.Nothing)) }
--: Connections_list_ports = { does = "connections.Connections.list_ports", on = connections.Connections, result = Optional(results.Result(List(connections.Port))) }
--: Connections_follow = { does = "connections.Connections.follow", on = connections.Connections, heard = Optional(watching.Heard(connections.SomethingChanged)) }
--: Call = OneOf(Port_list_connected, Port_connect, Port_disconnect, Connections_list_ports, Connections_follow)
--: Watcher = { began = watching.Began(Call) }
--: Visitor = { Port = Optional(Function({ connections.Port }, {})), Connections = Optional(Function({ connections.Connections }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- What each wrapped one was, for when it's given back.
local Port_originals = weak_map() --: is(Port_originals, Map(connections.Port, connections.Port))
local Connections_originals = weak_map() --: is(Connections_originals, Map(connections.Connections, connections.Connections))

function kinds.Kind(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Kind, { Watcher }, { watching.Kind(connections.Kind, connections.Kind) })
function texts.Kind(value)
	--: is(value, connections.Kind)
	return watching.quoted(value)
end

function kinds.Direction(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.Direction, { Watcher }, { watching.Kind(connections.Direction, connections.Direction) })
function texts.Direction(value)
	--: is(value, connections.Direction)
	return watching.quoted(value)
end

function kinds.Port(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, connections.Port)
		return Port_originals[value] or value
	end
	--: is_function(unwrap, { connections.Port }, { connections.Port })
	local function wrap(value)
		--: is(value, connections.Port)
		local own_list_connected = value.list_connected
		local own_connect = value.connect
		local own_disconnect = value.disconnect
		local kept = {} --: is(kept, List(connections.Port))
		local function on() return kept[1] or value end
		local wrapped = {
			owner_name = value.owner_name,
			name = value.name,
			kind = value.kind,
			direction = value.direction,
			list_connected = watching.called(own_list_connected, watching.list(kinds.Port(watcher)), watcher.began, function(result)
				local call = { does = "connections.Port.list_connected", on = on(), result = result } --: is(call, Port_list_connected)
				return call
			end),
			connect = function(given, told)
			local given_noted = kinds.Port(watcher).note(given)
			return watching.called(function(own_told) return own_connect(kinds.Port(watcher).unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "connections.Port.connect", on = on(), given = given_noted, result = result } --: is(call, Port_connect)
				return call
			end)(told)
		end,
			disconnect = function(given, told)
			local given_noted = kinds.Port(watcher).note(given)
			return watching.called(function(own_told) return own_disconnect(kinds.Port(watcher).unwrap(given), own_told) end, watching.nothing, watcher.began, function(result)
				local call = { does = "connections.Port.disconnect", on = on(), given = given_noted, result = result } --: is(call, Port_disconnect)
				return call
			end)(told)
		end,
		} --: is(wrapped, connections.Port)
		kept[1] = wrapped
		Port_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { connections.Port }, { connections.Port })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Port, { Watcher }, { watching.Kind(connections.Port, connections.Port) })
function texts.Port(value)
	--: is(value, connections.Port)
	return watching.fields("Port", watching.field("owner_name", watching.quoted(value.owner_name)) .. watching.field("name", watching.quoted(value.name)) .. watching.field("kind", texts.Kind(value.kind)) .. watching.field("direction", texts.Direction(value.direction)))
end
function walks.Port(value, visitor)
	--: is(value, connections.Port)
	--: is(visitor, Visitor)
	local take = visitor.Port
	if take then take(value) end
end

function kinds.SomethingChanged(_)
	return { wrap = function(value) return value end, unwrap = function(value) return value end, note = function(value) return value end }
end
--: is_function(kinds.SomethingChanged, { Watcher }, { watching.Kind(connections.SomethingChanged, connections.SomethingChanged) })
function texts.SomethingChanged(_)
	--: is(_, connections.SomethingChanged)
	return "SomethingChanged"
end

function kinds.Connections(watcher)
	--: is(watcher, Watcher)
	local function unwrap(value)
		--: is(value, connections.Connections)
		return Connections_originals[value] or value
	end
	--: is_function(unwrap, { connections.Connections }, { connections.Connections })
	local function wrap(value)
		--: is(value, connections.Connections)
		local own_list_ports = value.list_ports
		local own_follow = value.follow
		local kept = {} --: is(kept, List(connections.Connections))
		local function on() return kept[1] or value end
		local wrapped = {
			list_ports = watching.called(own_list_ports, watching.list(kinds.Port(watcher)), watcher.began, function(result)
				local call = { does = "connections.Connections.list_ports", on = on(), result = result } --: is(call, Connections_list_ports)
				return call
			end),
			follow = watching.followed(own_follow, kinds.SomethingChanged(watcher), watcher.began, function(heard)
				local call = { does = "connections.Connections.follow", on = on(), heard = heard } --: is(call, Connections_follow)
				return call
			end),
		} --: is(wrapped, connections.Connections)
		kept[1] = wrapped
		Connections_originals[wrapped] = value
		return wrapped
	end
	--: is_function(wrap, { connections.Connections }, { connections.Connections })
	return { wrap = wrap, unwrap = unwrap, note = function(value) return value end }
end
--: is_function(kinds.Connections, { Watcher }, { watching.Kind(connections.Connections, connections.Connections) })
function texts.Connections(_)
	--: is(_, connections.Connections)
	return "Connections"
end
function walks.Connections(value, visitor)
	--: is(value, connections.Connections)
	--: is(visitor, Visitor)
	local take = visitor.Connections
	if take then take(value) end
end

function M.Port(value, watcher)
	--: is(value, connections.Port)
	--: is(watcher, Watcher)
	return kinds.Port(watcher).wrap(value)
end
--: is_function(M.Port, { connections.Port, Watcher }, { connections.Port })

function M.Connections(value, watcher)
	--: is(value, connections.Connections)
	--: is(watcher, Watcher)
	return kinds.Connections(watcher).wrap(value)
end
--: is_function(M.Connections, { connections.Connections, Watcher }, { connections.Connections })

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	if call.does == "connections.Port.list_connected" then
		walks.Port(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.Port))(call.result, visitor)
	elseif call.does == "connections.Port.connect" then
		walks.Port(call.on, visitor)
		walks.Port(call.given, visitor)
	elseif call.does == "connections.Port.disconnect" then
		walks.Port(call.on, visitor)
		walks.Port(call.given, visitor)
	elseif call.does == "connections.Connections.list_ports" then
		walks.Connections(call.on, visitor)
		watching.walk_result(watching.walk_list(walks.Port))(call.result, visitor)
	else
		walks.Connections(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	if call.does == "connections.Port.list_connected" then
		return texts.Port(call.on) .. ": list_connected()" .. watching.result_text(watching.list_text(texts.Port))(call.result)
	elseif call.does == "connections.Port.connect" then
		return texts.Port(call.on) .. ": connect(" .. texts.Port(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "connections.Port.disconnect" then
		return texts.Port(call.on) .. ": disconnect(" .. texts.Port(call.given) .. ")" .. watching.result_text(watching.nothing_text)(call.result)
	elseif call.does == "connections.Connections.list_ports" then
		return texts.Connections(call.on) .. ": list_ports()" .. watching.result_text(watching.list_text(texts.Port))(call.result)
	else
		return texts.Connections(call.on) .. ": follow()" .. watching.heard_text(texts.SomethingChanged)(call.heard)
	end
end
--: is_function(M.to_text, { Call }, { String })

-- For the wrappers of interfaces that have these types in them.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
