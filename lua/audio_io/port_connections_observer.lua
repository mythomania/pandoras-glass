-- From lua/audio_io/port_connections.lua. Made by lua/watching_from_annotations/write_wrappers.lua: don't change it here.
local port_connections = require("audio_io.port_connections")
local results = require("results")
local call_observer = require("call_observer")

--: Port_list_connected_ports = { does = "port_connections.Port.list_connected_ports", on = port_connections.Port, result = Optional(results.Result(List(port_connections.Port))) }
--: Port_connect = { does = "port_connections.Port.connect", on = port_connections.Port, given = port_connections.Port, result = Optional(results.Result(results.NoValue)) }
--: Port_disconnect = { does = "port_connections.Port.disconnect", on = port_connections.Port, given = port_connections.Port, result = Optional(results.Result(results.NoValue)) }
--: PortConnections_list_ports = { does = "port_connections.PortConnections.list_ports", on = port_connections.PortConnections, result = Optional(results.Result(List(port_connections.Port))) }
--: PortConnections_subscribe_to_changes = { does = "port_connections.PortConnections.subscribe_to_changes", on = port_connections.PortConnections, heard = Optional(call_observer.SubscriptionEvent(port_connections.PortsChanged)) }
--: Call = OneOf(Port_list_connected_ports, Port_connect, Port_disconnect, PortConnections_list_ports, PortConnections_subscribe_to_changes)
--: Watcher = { began = call_observer.CallStartedCallback(Call) }
--: Visitor = { Port = Optional(Function({ port_connections.Port }, {})), PortConnections = Optional(Function({ port_connections.PortConnections }, {})) }

local kinds, texts, walks, M = {}, {}, {}, {}
-- By wrapper, the original object, which unwrap() returns.
local Port_originals = weak_map() --: is(Port_originals, Map(port_connections.Port, port_connections.Port))
local PortConnections_originals = weak_map() --: is(PortConnections_originals, Map(port_connections.PortConnections, port_connections.PortConnections))

function kinds.PortType(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(port_connections.PortType, port_connections.PortType))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PortType(value)
	--: is(value, port_connections.PortType)
	--: returns(String)
	return call_observer.quote_text(value)
end

function kinds.PortDirection(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(port_connections.PortDirection, port_connections.PortDirection))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PortDirection(value)
	--: is(value, port_connections.PortDirection)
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
		local own_list_connected_ports = value.list_connected_ports
		local own_connect = value.connect
		local own_disconnect = value.disconnect
		local kept = {} --: is(kept, List(port_connections.Port))
		local function on() return kept[1] or value end
		local wrapped = {
			owner_name = value.owner_name,
			name = value.name,
			port_type = value.port_type,
			direction = value.direction,
			list_connected_ports = call_observer.wrap_async_function(own_list_connected_ports, call_observer.create_list_wrapper(kinds.Port(watcher)), watcher.began, function(result)
				local call = { does = "port_connections.Port.list_connected_ports", on = on(), result = result } --: is(call, Port_list_connected_ports)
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
	return call_observer.format_record("Port", call_observer.format_field("owner_name", call_observer.quote_text(value.owner_name)) .. call_observer.format_field("name", call_observer.quote_text(value.name)) .. call_observer.format_field("port_type", texts.PortType(value.port_type)) .. call_observer.format_field("direction", texts.PortDirection(value.direction)))
end
function walks.Port(value, visitor)
	--: is(value, port_connections.Port)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.Port
	if take then take(value) end
end

function kinds.PortsChanged(_)
	--: is(_, Watcher)
	--: returns(call_observer.ValueWrapper(port_connections.PortsChanged, port_connections.PortsChanged))
	return { wrap = function(value) return value end, unwrap = function(value) return value end, create_observed_value = function(value) return value end }
end
function texts.PortsChanged(_)
	--: is(_, port_connections.PortsChanged)
	--: returns(String)
	return "PortsChanged"
end

function kinds.PortConnections(watcher)
	--: is(watcher, Watcher)
	--: returns(call_observer.ValueWrapper(port_connections.PortConnections, port_connections.PortConnections))
	local function unwrap(value)
		--: is(value, port_connections.PortConnections)
		--: returns(port_connections.PortConnections)
		return PortConnections_originals[value] or value
	end
	local function wrap(value)
		--: is(value, port_connections.PortConnections)
		--: returns(port_connections.PortConnections)
		local own_list_ports = value.list_ports
		local own_subscribe_to_changes = value.subscribe_to_changes
		local kept = {} --: is(kept, List(port_connections.PortConnections))
		local function on() return kept[1] or value end
		local wrapped = {
			list_ports = call_observer.wrap_async_function(own_list_ports, call_observer.create_list_wrapper(kinds.Port(watcher)), watcher.began, function(result)
				local call = { does = "port_connections.PortConnections.list_ports", on = on(), result = result } --: is(call, PortConnections_list_ports)
				return call
			end),
			subscribe_to_changes = call_observer.wrap_subscription(own_subscribe_to_changes, kinds.PortsChanged(watcher), watcher.began, function(heard)
				local call = { does = "port_connections.PortConnections.subscribe_to_changes", on = on(), heard = heard } --: is(call, PortConnections_subscribe_to_changes)
				return call
			end),
		} --: is(wrapped, port_connections.PortConnections)
		kept[1] = wrapped
		PortConnections_originals[wrapped] = value
		return wrapped
	end
	return { wrap = wrap, unwrap = unwrap, create_observed_value = function(value) return value end }
end
function texts.PortConnections(_)
	--: is(_, port_connections.PortConnections)
	--: returns(String)
	return "PortConnections"
end
function walks.PortConnections(value, visitor)
	--: is(value, port_connections.PortConnections)
	--: is(visitor, Visitor)
	--: returns()
	local take = visitor.PortConnections
	if take then take(value) end
end

function M.Port(value, watcher)
	--: is(value, port_connections.Port)
	--: is(watcher, Watcher)
	--: returns(port_connections.Port)
	return kinds.Port(watcher).wrap(value)
end

function M.PortConnections(value, watcher)
	--: is(value, port_connections.PortConnections)
	--: is(watcher, Watcher)
	--: returns(port_connections.PortConnections)
	return kinds.PortConnections(watcher).wrap(value)
end

function M.visit(call, visitor)
	--: is(call, Call)
	--: is(visitor, Visitor)
	--: returns()
	if call.does == "port_connections.Port.list_connected_ports" then
		walks.Port(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Port))(call.result, visitor)
	elseif call.does == "port_connections.Port.connect" then
		walks.Port(call.on, visitor)
		walks.Port(call.given, visitor)
	elseif call.does == "port_connections.Port.disconnect" then
		walks.Port(call.on, visitor)
		walks.Port(call.given, visitor)
	elseif call.does == "port_connections.PortConnections.list_ports" then
		walks.PortConnections(call.on, visitor)
		call_observer.walk_result(call_observer.walk_list(walks.Port))(call.result, visitor)
	else
		walks.PortConnections(call.on, visitor)
	end
end

function M.to_text(call)
	--: is(call, Call)
	--: returns(String)
	if call.does == "port_connections.Port.list_connected_ports" then
		return texts.Port(call.on) .. ": list_connected_ports()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Port))(call.result)
	elseif call.does == "port_connections.Port.connect" then
		return texts.Port(call.on) .. ": connect(" .. texts.Port(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "port_connections.Port.disconnect" then
		return texts.Port(call.on) .. ": disconnect(" .. texts.Port(call.given) .. ")" .. call_observer.create_result_formatter(call_observer.text_from_no_value)(call.result)
	elseif call.does == "port_connections.PortConnections.list_ports" then
		return texts.PortConnections(call.on) .. ": list_ports()" .. call_observer.create_result_formatter(call_observer.create_list_formatter(texts.Port))(call.result)
	else
		return texts.PortConnections(call.on) .. ": subscribe_to_changes()" .. call_observer.create_subscription_event_formatter(texts.PortsChanged)(call.heard)
	end
end

-- For the wrapper modules of interfaces that use these types.
M.kinds, M.texts, M.walks = kinds, texts, walks
return M
