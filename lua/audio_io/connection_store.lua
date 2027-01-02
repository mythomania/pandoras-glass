-- Remembers connections between sound endpoints that a user made, so that they can be restored. It identifies endpoints by program or device, because endpoint keys change whenever a program restarts.
--
-- Remote windows and pages can use a ConnectionStore (connection_store_codec.lua, which lua/web/codecs_from_annotations/write_codecs.lua generates).
local results = require("results")
local sound_graph = require("audio_io.sound_graph")

-- is_source, endpoint_type: as in sound_graph.SoundEndpoint.
-- identifier: for a program its app ID, or if it has none its name, or if that is empty its executable name. For a device its name.
-- required_stream_description: only set if the program had several endpoints with the same direction, so that only the one with this stream_description matches. nil matches all of the program's endpoints.
-- executable_name, icon_name, last_stream_description: for displaying the endpoint while it doesn't exist. They are ignored when identities are compared.
--: EndpointIdentity = {
--:   is_source = Boolean,
--:   endpoint_type = String,
--:   identifier = String,
--:   required_stream_description = Optional(String),
--:   executable_name = Optional(String),
--:   icon_name = Optional(String),
--:   last_stream_description = Optional(String),
--: }
--: SavedConnection = {
--:   source = EndpointIdentity,
--:   destination = EndpointIdentity,
--: }
-- source_keys, destination_keys: the existing endpoints that match. Empty if there are none, or if the graph can't be read.
--: MatchedConnection = {
--:   source = EndpointIdentity,
--:   destination = EndpointIdentity,
--:   source_keys = List(String),
--:   destination_keys = List(String),
--: }
--: extends(MatchedConnection, SavedConnection)
--: StoredConnections = {
--:   connections = List(MatchedConnection),
--: }
-- is_new: false if the connection was already remembered.
--: RememberedConnection = {
--:   connection = SavedConnection,
--:   is_new = Boolean,
--: }
--: StoreChanged = {}
-- graph: the graph whose connections are remembered.
-- subscribe_to_changes(): reports changes of the stored connections. Matching endpoints change with the graph, which has its own events.
-- remember_connection(): remembers the connection between two existing endpoints.
-- add_connection(): remembers a connection again, for example one that was forgotten. Does nothing if it is already remembered. Endpoints that already exist aren't connected.
-- forget_connection(): doesn't disconnect the endpoints.
local ConnectionStore = {} --: is_interface(ConnectionStore)
ConnectionStore.graph = {} --: is_interface_field(ConnectionStore.graph, sound_graph.SoundGraph)
function ConnectionStore.read_connections(on_connection_store_read_connections_result)
	--: is(on_connection_store_read_connections_result, results.ResultCallback(StoredConnections))
	--: returns(results.Operation)
end
function ConnectionStore.subscribe_to_changes(connection_store_subscribe_to_changes_event_listener)
	--: is(connection_store_subscribe_to_changes_event_listener, results.EventListener(StoreChanged))
	--: returns(results.Operation)
end
function ConnectionStore.remember_connection(remembered_connection_keys, on_connection_store_remember_connection_result)
	--: is(remembered_connection_keys, sound_graph.ConnectionKeys)
	--: is(on_connection_store_remember_connection_result, results.ResultCallback(RememberedConnection))
	--: returns(results.Operation)
end
function ConnectionStore.add_connection(added_saved_connection, on_connection_store_add_connection_result)
	--: is(added_saved_connection, SavedConnection)
	--: is(on_connection_store_add_connection_result, results.ResultCallback(results.NoValue))
	--: returns(results.Operation)
end
function ConnectionStore.forget_connection(forgotten_saved_connection, on_connection_store_forget_connection_result)
	--: is(forgotten_saved_connection, SavedConnection)
	--: is(on_connection_store_forget_connection_result, results.ResultCallback(results.NoValue))
	--: returns(results.Operation)
end

local connection_store_interface_function_effects = {
	[ConnectionStore.read_connections] = { changes_nothing_observable = true },
	[ConnectionStore.subscribe_to_changes] = { changes_nothing_observable = true },
	[ConnectionStore.remember_connection] = { is_safe_to_repeat = true },
	[ConnectionStore.add_connection] = { is_safe_to_repeat = true },
	[ConnectionStore.forget_connection] = { is_safe_to_repeat = true },
}
--: is(connection_store_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { ConnectionStore = ConnectionStore, connection_store_interface_function_effects = connection_store_interface_function_effects }
