-- Which programs and devices produce and consume sound, and how they are connected. There is one connection between two endpoints, regardless of their channels. For individual channels, see audio_io.port_connections.
--
-- Remote windows and pages can use a SoundGraph (sound_graph_codec.lua, which lua/web/codecs_from_annotations/write_codecs.lua generates).
local results = require("results")

-- "program": the playback or recording of a program.
-- "device": loudspeakers or headphones if is_source is false, a microphone if it is true.
-- "monitor": what an output device plays, as a source for recording.
-- "internal": what this app created for its own use, such as level meters.
--: EndpointType = OneOf("program", "device", "monitor", "internal")
-- "system": the session manager connected them by its rules, and may do so again.
-- "user": a user connected them, with this or another program.
--: ConnectionCreator = OneOf("system", "user")
-- key: identifies the endpoint while it exists, and isn't reused while the server runs.
-- is_source: whether it produces sound, otherwise it consumes sound. A device can have one endpoint of each.
-- name: of the program or device, for display.
-- stream_description: what the program says that it plays or records, such as a title.
-- icon_name: in the desktop's icon theme.
-- app_id: the name of the program's desktop entry, such as "org.mozilla.firefox". executable_name: such as "firefox". All instances of a program have the same.
-- opposite_endpoint_key: the endpoint of the same program or device for the other direction. Monitors don't count.
-- is_active: whether samples are processed, including silence. False for a paused program.
--: SoundEndpoint = {
--:   key = results.Key(String),
--:   is_source = Boolean,
--:   endpoint_type = EndpointType,
--:   name = String,
--:   stream_description = Optional(String),
--:   icon_name = Optional(String),
--:   process_id = Optional(Number),
--:   app_id = Optional(String),
--:   executable_name = Optional(String),
--:   opposite_endpoint_key = Optional(String),
--:   is_active = Boolean,
--: }
--: Connection = {
--:   source_key = String,
--:   destination_key = String,
--:   is_active = Boolean,
--:   created_by = ConnectionCreator,
--: }
--: Graph = {
--:   endpoints = List(SoundEndpoint),
--:   connections = List(Connection),
--: }
-- peak: the largest absolute sample value since the last measurement, from 0 to 1.
--: PeakLevel = {
--:   endpoint_key = String,
--:   peak = Number,
--: }
-- Endpoints without new samples are left out.
--: LevelsMeasured = {
--:   levels = List(PeakLevel),
--: }
--: GraphChanged = {}
--: ConnectionKeys = {
--:   source_key = String,
--:   destination_key = String,
--: }
--: EndpointKeys = {
--:   endpoint_keys = List(String),
--: }
-- Levels are only measured while there is a subscriber, because each measured endpoint costs the server a recording.
local LevelMeter = {} --: is_interface(LevelMeter)
function LevelMeter.subscribe_to_levels(level_meter_subscribe_to_levels_event_listener)
	--: is(level_meter_subscribe_to_levels_event_listener, results.EventListener(LevelsMeasured))
	--: returns(results.Operation)
end
-- connect(): connects channels with the same position. A single channel is connected to all channels of the other endpoint. Other connections stay. Succeeds if the endpoints are already connected.
-- disconnect(): succeeds if the endpoints aren't connected.
-- create_level_meter(): for sources. nil if levels can't be measured.
local SoundGraph = {} --: is_interface(SoundGraph)
function SoundGraph.read_graph(on_sound_graph_read_graph_result)
	--: is(on_sound_graph_read_graph_result, results.ResultCallback(Graph))
	--: returns(results.Operation)
end
function SoundGraph.subscribe_to_changes(sound_graph_subscribe_to_changes_event_listener)
	--: is(sound_graph_subscribe_to_changes_event_listener, results.EventListener(GraphChanged))
	--: returns(results.Operation)
end
function SoundGraph.connect(sound_connection_keys, on_sound_graph_connect_result)
	--: is(sound_connection_keys, ConnectionKeys)
	--: is(on_sound_graph_connect_result, results.ResultCallback(results.NoValue))
	--: returns(results.Operation)
end
function SoundGraph.disconnect(sound_connection_keys, on_sound_graph_disconnect_result)
	--: is(sound_connection_keys, ConnectionKeys)
	--: is(on_sound_graph_disconnect_result, results.ResultCallback(results.NoValue))
	--: returns(results.Operation)
end
SoundGraph.create_level_meter = {} --: is_interface_field(SoundGraph.create_level_meter, Optional(Function({ EndpointKeys, results.ResultCallback(LevelMeter) }, { results.Operation })))

local sound_graph_interface_function_effects = {
	[LevelMeter.subscribe_to_levels] = { changes_nothing_observable = true },
	[SoundGraph.read_graph] = { changes_nothing_observable = true },
	[SoundGraph.subscribe_to_changes] = { changes_nothing_observable = true },
	[SoundGraph.connect] = { is_safe_to_repeat = true },
	[SoundGraph.disconnect] = { is_safe_to_repeat = true },
	[SoundGraph.create_level_meter] = { changes_nothing_observable = true, always_returns_same_result = true },
}
--: is(sound_graph_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return { LevelMeter = LevelMeter, SoundGraph = SoundGraph, sound_graph_interface_function_effects = sound_graph_interface_function_effects }
