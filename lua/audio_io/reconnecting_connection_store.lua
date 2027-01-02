-- A ConnectionStore that restores its connections whenever both endpoints exist again. Sound servers forget a connection when one of its endpoints ends, which happens each time that a program restarts or stops playing.
--
-- The graph is only observed while connections are remembered. Each pair of endpoints is connected at most once: if a user disconnects it, it stays disconnected until one of the endpoints is new.
local results = require("results")
local connection_store = require("audio_io.connection_store")
local sound_graph = require("audio_io.sound_graph")

--: local SoundEndpoint = sound_graph.SoundEndpoint
--: local EndpointIdentity = connection_store.EndpointIdentity
--: local SavedConnection = connection_store.SavedConnection
--: local StoreChanged = connection_store.StoreChanged
-- save_connections(connections): replaces what read_saved_connections() returns at the next start.
--: Options = {
--:   graph = sound_graph.SoundGraph,
--:   event_loop = results.EventLoop,
--:   read_saved_connections = Function({}, { List(SavedConnection) }),
--:   save_connections = Function({ List(SavedConnection) }, {}),
--: }
--: is_data_type(Options)

local M = {}

local function find_identifier(endpoint)
	--: is(endpoint, SoundEndpoint)
	--: returns(String)
	-- The executable is the last choice, because many programs can have the same one, such as an interpreter or Wine.
	return endpoint.endpoint_type == "program" and (endpoint.app_id or endpoint.name == "" and endpoint.executable_name) or endpoint.name
end

function M.identify_endpoint(endpoint, graph)
	--: is(endpoint, SoundEndpoint); is(graph, sound_graph.Graph)
	--: returns(EndpointIdentity)
	local identifier, has_similar_endpoints = find_identifier(endpoint), false
	for _, other in ipairs(graph.endpoints) do
		if other.key ~= endpoint.key and other.is_source == endpoint.is_source and other.endpoint_type == endpoint.endpoint_type and find_identifier(other) == identifier then has_similar_endpoints = true end
	end
	return { is_source = endpoint.is_source, endpoint_type = endpoint.endpoint_type, identifier = identifier, required_stream_description = has_similar_endpoints and endpoint.stream_description or nil,
		executable_name = endpoint.executable_name, icon_name = endpoint.icon_name, last_stream_description = endpoint.stream_description }
end

function M.matches_identity(identity, endpoint)
	--: is(identity, EndpointIdentity); is(endpoint, SoundEndpoint)
	--: returns(Boolean)
	return endpoint.is_source == identity.is_source and endpoint.endpoint_type == identity.endpoint_type and find_identifier(endpoint) == identity.identifier
		and (identity.required_stream_description == nil or identity.required_stream_description == endpoint.stream_description)
end

local function is_same_identity(identity, other)
	--: is(identity, EndpointIdentity); is(other, EndpointIdentity)
	--: returns(Boolean)
	return identity.is_source == other.is_source and identity.endpoint_type == other.endpoint_type and identity.identifier == other.identifier and identity.required_stream_description == other.required_stream_description
end
local function is_same_connection(connection, other)
	--: is(connection, SavedConnection); is(other, SavedConnection)
	--: returns(Boolean)
	return is_same_identity(connection.source, other.source) and is_same_identity(connection.destination, other.destination)
end

-- Also returns a function that stops restoring connections.
function M.create_connection_store(options)
	--: is(options, Options)
	--: returns(connection_store.ConnectionStore, Function({}, {}))
	local graph, saved_connections = options.graph, options.read_saved_connections()
	local graph_subscription = nil --: is(graph_subscription, Optional(results.Operation))
	-- Pairs of keys, as "source>destination", that existed when the graph was last read. They were connected then if they had to be.
	local handled_pairs = {} --: is(handled_pairs, Set(String))
	local is_closed = false

	local function restore_connections(current_graph)
		--: is(current_graph, sound_graph.Graph)
		--: returns()
		local connected_pairs, matching_pairs = {}, {} --: is(connected_pairs, Set(String)); is(matching_pairs, Set(String))
		for _, connection in ipairs(current_graph.connections) do connected_pairs[connection.source_key .. ">" .. connection.destination_key] = true end
		for _, saved_connection in ipairs(saved_connections) do
			for _, source in ipairs(current_graph.endpoints) do
				if not M.matches_identity(saved_connection.source, source) then continue end
				-- Every matching source is connected, but only one destination per process: a program can have several streams for the same recording and mix them, so connecting them all would make the sound louder. For example, Discord has one
				-- "game capture" for each thing that it shares. Endpoints without a process ID count as one process.
				local is_handled_by_process, first_destination_by_process = {}, {} --: is(is_handled_by_process, Map(Number, Boolean)); is(first_destination_by_process, Map(Number, SoundEndpoint))
				for _, destination in ipairs(current_graph.endpoints) do
					if not M.matches_identity(saved_connection.destination, destination) then continue end
					local pair, process_id = source.key .. ">" .. destination.key, destination.process_id or 0
					matching_pairs[pair] = true
					is_handled_by_process[process_id] = is_handled_by_process[process_id] or handled_pairs[pair] == true or connected_pairs[pair] == true
					local first_destination = first_destination_by_process[process_id]
					if not first_destination or destination.key < first_destination.key then first_destination_by_process[process_id] = destination end
				end
				for process_id, destination in pairs(first_destination_by_process) do
					if not is_handled_by_process[process_id] then graph.connect({ source_key = source.key, destination_key = destination.key }, function() end) end
				end
			end
		end
		handled_pairs = matching_pairs
	end
	local function read_graph_and_restore()
		if is_closed or #saved_connections == 0 then return end
		graph.read_graph(function(result)
			-- Without a server, on_started calls this again later.
			if result.discriminator ~= "done" or is_closed then return end
			restore_connections(result.value)
		end)
	end
	local function start_observing_graph()
		if graph_subscription or is_closed or #saved_connections == 0 then return end
		graph_subscription = graph.subscribe_to_changes({ on_started = read_graph_and_restore, on_event = read_graph_and_restore, on_interrupted = function() handled_pairs = {} end })
	end
	local function stop_observing_graph()
		local subscription = graph_subscription
		graph_subscription = nil
		if subscription then subscription.cancel() end
	end
	start_observing_graph()

	local listeners = {} --: is(listeners, Set(results.EventListener(StoreChanged)))
	local function report_change()
		--: returns()
		local current_listeners = {} --: is(current_listeners, List(results.EventListener(StoreChanged)))
		for listener in pairs(listeners) do current_listeners[#current_listeners + 1] = listener end
		for _, listener in ipairs(current_listeners) do if listeners[listener] then listener.on_event({}) end end
	end
	local function is_remembered(connection)
		--: is(connection, SavedConnection)
		--: returns(Boolean)
		for _, saved_connection in ipairs(saved_connections) do if is_same_connection(saved_connection, connection) then return true end end
		return false
	end
	local function append_connection(connection)
		--: is(connection, SavedConnection)
		--: returns()
		saved_connections[#saved_connections + 1] = connection
		options.save_connections(saved_connections)
		start_observing_graph()
		read_graph_and_restore()
		report_change()
	end
	local function match_connections(endpoints)
		--: is(endpoints, List(SoundEndpoint))
		--: returns(connection_store.StoredConnections)
		local matched_connections = {} --: is(matched_connections, List(connection_store.MatchedConnection))
		for index, saved_connection in ipairs(saved_connections) do
			local source_keys, destination_keys = {}, {} --: is(source_keys, List(String)); is(destination_keys, List(String))
			for _, endpoint in ipairs(endpoints) do
				if M.matches_identity(saved_connection.source, endpoint) then source_keys[#source_keys + 1] = endpoint.key end
				if M.matches_identity(saved_connection.destination, endpoint) then destination_keys[#destination_keys + 1] = endpoint.key end
			end
			matched_connections[index] = { source = saved_connection.source, destination = saved_connection.destination, source_keys = source_keys, destination_keys = destination_keys }
		end
		return { connections = matched_connections }
	end

	local function read_connections(callback)
		--: is(callback, results.ResultCallback(connection_store.StoredConnections))
		--: returns(results.Operation)
		return graph.read_graph(function(result) callback(results.success(match_connections(result.discriminator == "done" and result.value.endpoints or {}))) end)
	end
	local function subscribe_to_changes(listener)
		--: is(listener, results.EventListener(StoreChanged))
		--: returns(results.Operation)
		listeners[listener] = true
		options.event_loop.schedule(function() if listeners[listener] then listener.on_started({ can_have_missed_events = false }) end end, options.event_loop.now_ms())
		return { cancel = function() listeners[listener] = nil end, subscribe_to_progress = nil }
	end
	local function remember_connection(connection_keys, callback)
		--: is(connection_keys, sound_graph.ConnectionKeys); is(callback, results.ResultCallback(connection_store.RememberedConnection))
		--: returns(results.Operation)
		return graph.read_graph(function(result)
			if result.discriminator ~= "done" then return callback(results.failed(results.error_message_from_result(result))) end
			local source, destination = nil, nil --: is(source, Optional(SoundEndpoint)); is(destination, Optional(SoundEndpoint))
			for _, endpoint in ipairs(result.value.endpoints) do
				if endpoint.key == connection_keys.source_key then source = endpoint end
				if endpoint.key == connection_keys.destination_key then destination = endpoint end
			end
			if not source or not destination then return callback(results.failed("it is no longer there")) end
			local connection = { source = M.identify_endpoint(source, result.value), destination = M.identify_endpoint(destination, result.value) } --: is(connection, SavedConnection)
			local is_new = not is_remembered(connection)
			if is_new then
				-- The user has just connected or disconnected these two.
				handled_pairs[source.key .. ">" .. destination.key] = true
				append_connection(connection)
			end
			local remembered_connection = { connection = connection, is_new = is_new } --: is(remembered_connection, connection_store.RememberedConnection)
			callback(results.success(remembered_connection))
		end)
	end
	local function add_connection(connection, callback)
		--: is(connection, SavedConnection); is(callback, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		if not is_remembered(connection) then append_connection(connection) end
		return results.deliver_later(options.event_loop, callback, results.success_without_value)
	end
	local function forget_connection(connection, callback)
		--: is(connection, SavedConnection); is(callback, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		for index = #saved_connections, 1, -1 do
			local saved_connection = saved_connections[index]
			if saved_connection and is_same_connection(saved_connection, connection) then table.remove(saved_connections, index) end
		end
		options.save_connections(saved_connections)
		if #saved_connections == 0 then stop_observing_graph() end
		report_change()
		return results.deliver_later(options.event_loop, callback, results.success_without_value)
	end
	local store = { graph = graph, read_connections = read_connections, subscribe_to_changes = subscribe_to_changes, remember_connection = remember_connection, add_connection = add_connection, forget_connection = forget_connection } --: is(store, connection_store.ConnectionStore)
	return store, function()
		is_closed = true
		stop_observing_graph()
	end
end

return M
