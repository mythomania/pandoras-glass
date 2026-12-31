-- From lua/audio_io/port_connections.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local port_connections = require("audio_io.port_connections")
local results = require("results")
local call_observer = require("call_observer")

--: Port_list_connected = { does = "port_connections.Port.list_connected", on = port_connections.Port, result = Optional(results.Result(List(port_connections.Port))) }
--: Port_connect = { does = "port_connections.Port.connect", on = port_connections.Port, given = port_connections.Port, result = Optional(results.Result(results.NoValue)) }
--: Port_disconnect = { does = "port_connections.Port.disconnect", on = port_connections.Port, given = port_connections.Port, result = Optional(results.Result(results.NoValue)) }
--: Connections_list_ports = { does = "port_connections.Connections.list_ports", on = port_connections.Connections, result = Optional(results.Result(List(port_connections.Port))) }
--: Connections_follow = { does = "port_connections.Connections.follow", on = port_connections.Connections, heard = Optional(call_observer.SubscriptionEvent(port_connections.SomethingChanged)) }
--: Call = OneOf(Port_list_connected, Port_connect, Port_disconnect, Connections_list_ports, Connections_follow)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { Port = Optional(Function({ port_connections.Port }, {})), Connections = Optional(Function({ port_connections.Connections }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Port_originals = weak_map() --: is(Port_originals, Map(port_connections.Port, port_connections.Port))
local Connections_originals = weak_map() --: is(Connections_originals, Map(port_connections.Connections, port_connections.Connections))

function kinds.Kind(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(port_connections.Kind, port_connections.Kind))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Kind(value)
	--: is(value, port_connections.Kind)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Direction(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(port_connections.Direction, port_connections.Direction))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.Direction(value)
	--: is(value, port_connections.Direction)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.Port(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(port_connections.Port, port_connections.Port))
	local function unwrap(value)
		--: is(value, port_connections.Port)
		--: returns(port_connections.Port)
		return Port_originals[value] or value
	end
	local function wrap(value)
		--: is(value, port_connections.Port)
		--: returns(port_connections.Port)
		local own_list_connected = value.list_connected
		local own_connect = value.connect
		local own_disconnect = value.disconnect
		local kept = {} --: is(kept, List(port_connections.Port))
		local function on() return kept[1] or value end
		local wrapped = {
			owner_name = value.owner_name,
			name = value.name,
			kind = value.kind,
			direction = value.direction,
			list_connected = call_observer.wrap_async_function(own_list_connected, call_observer.create_list_wrapper(kinds.Port(watcher)), watcher.began, function(result)
				local call = { does = "port_connections.Port.list_connected", on = on(), result = result } --: is(call, Port_list_connected)
				return call
			end),
			connect = function(given, told)
			local given_noted = kinds.Port(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_connect(kinds.Port(watcher).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "port_connections.Port.connect", on = on(), given = given_noted, result = result } --: is(call, Port_connect)
				return call
			end)(told)
		end,
			disconnect = function(given, told)
			local given_noted = kinds.Port(watcher).create_observed_value(given)
			return call_observer.wrap_async_function(function(own_told) return own_disconnect(kinds.Port(watcher).unwrap(given), own_told) end, call_observer.no_value_wrapper, watcher.began, function(result)
				local call = { does = "port_connections.Port.disconnect", on = on(), given = given_noted, result = result } --: is(call, Port_disconnect)
				return call
			end)(told)
		end,
		} --: is(wrapped, port_connections.Port)
		kept[1] = wrapped
		Port_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Port(value)
	--: is(value, port_connections.Port)
	--: returns(String)
	return call_observer.format_record("Port", call_observer.format_field("owner_name", call_observer.quote_text(value.owner_name)) .. call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("kind", texts.Kind(value.kind)) .. call_observer.format_field("direction", texts.Direction(value.direction)))
end
function walks.Port(value, visitor)
	--: is(value, port_connections.Port)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Port
	if take then take(value) end
end

function kinds.SomethingChanged(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(port_connections.SomethingChanged, port_connections.SomethingChanged))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.SomethingChanged(_)
	--: is(_, port_connections.SomethingChanged)
	--: returns(String)
	return "SomethingChanged"
end

function kinds.Connections(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(port_connections.Connections, port_connections.Connections))
	local function unwrap(value)
		--: is(value, port_connections.Connections)
		--: returns(port_connections.Connections)
		return Connections_originals[value] or value
	end
	local function wrap(value)
		--: is(value, port_connections.Connections)
		--: returns(port_connections.Connections)
		local own_list_ports = value.list_ports
		local own_follow = value.follow
		local kept = {} --: is(kept, List(port_connections.Connections))
		local function on() return kept[1] or value end
		local wrapped = {
			list_ports = call_observer.wrap_async_function(own_list_ports, call_observer.create_list_wrapper(kinds.Port(watcher)), watcher.began, function(result)
				local call = { does = "port_connections.Connections.list_ports", on = on(), result = result } --: is(call, Connections_list_ports)
				return call
			end),
			follow = call_observer.wrap_subscription(own_follow, kinds.SomethingChanged(watcher), watcher.began, function(heard)
				local call = { does = "port_connections.Connections.follow", on = on(), heard = heard } --: is(call, Connections_follow)
				return call
			end),
		} --: is(wrapped, port_connections.Connections)
		kept[1] = wrapped
		Connections_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.Connections(_)
	--: is(_, port_connections.Connections)
	--: returns(String)
	return "Connections"
end
function walks.Connections(value, visitor)
	--: is(value, port_connections.Connections)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Connections
	if take then take(value) end
end

function M.Port(value, watcher)
	--: is(value, port_connections.Port)
	--: is(watcher, Watcher)
	--: returns(port_connections.Port)
	return kinds.Port(watcher).wrap(value)
end

function M.Connections(value, watcher)
	--: is(value, port_connections.Connections)
	--: is(watcher, Watcher)
	--: returns(port_connections.Connections)
	return kinds.Connections(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "port_connections.Port.list_connected" then
		walks.Port(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Port))(call.result, visitor)
	elseif call.does == "port_connections.Port.connect" then
		walks.Port(call.on, visitor)
		walks.Port(call.given, visitor)
	elseif call.does == "port_connections.Port.disconnect" then
		walks.Port(call.on, visitor)
		walks.Port(call.given, visitor)
	elseif call.does == "port_connections.Connections.list_ports" then
		walks.Connections(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Port))(call.result, visitor)
	else
		walks.Connections(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "port_connections.Port.list_connected" then
		return texts.Port(call.on) .. ": list_connected()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Port))(call.result)
	elseif call.does == "port_connections.Port.connect" then
		return texts.Port(call.on) .. ": connect(" .. texts.Port(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "port_connections.Port.disconnect" then
		return texts.Port(call.on) .. ": disconnect(" .. texts.Port(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "port_connections.Connections.list_ports" then
		return texts.Connections(call.on) .. ": list_ports()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Port))(call.result)
	else
		return texts.Connections(call.on) .. ": follow()" .. call_observer.create_subscription_event_formatter(texts.SomethingChanged)(call.heard)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
