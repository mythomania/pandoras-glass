-- From lua/audio_io/connection_store.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local type_descriptions = require("web.type_descriptions")
local sound_graph_types = require("audio_io.sound_graph_types")

local own_types = {
	["audio_io.connection_store.EndpointIdentity"] = { discriminator = "record",
		fields = {
			{ name = "is_source", data_type = { discriminator = "yes or no" } },
			{ name = "endpoint_type", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "identifier", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "required_stream_description", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "nothing private" } } },
			{ name = "executable_name", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "nothing private" } } },
			{ name = "icon_name", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "nothing private" } } },
			{ name = "last_stream_description", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["audio_io.connection_store.SavedConnection"] = { discriminator = "record",
		fields = {
			{ name = "source", data_type = { discriminator = "type", name = "audio_io.connection_store.EndpointIdentity" } },
			{ name = "destination", data_type = { discriminator = "type", name = "audio_io.connection_store.EndpointIdentity" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["audio_io.connection_store.MatchedConnection"] = { discriminator = "record",
		fields = {
			{ name = "source", data_type = { discriminator = "type", name = "audio_io.connection_store.EndpointIdentity" } },
			{ name = "destination", data_type = { discriminator = "type", name = "audio_io.connection_store.EndpointIdentity" } },
			{ name = "source_keys", data_type = { discriminator = "list", element_type = { discriminator = "text", sensitivity = "nothing private" } } },
			{ name = "destination_keys", data_type = { discriminator = "list", element_type = { discriminator = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = { "audio_io.connection_store.SavedConnection" } },
	["audio_io.connection_store.StoredConnections"] = { discriminator = "record",
		fields = {
			{ name = "connections", data_type = { discriminator = "list", element_type = { discriminator = "type", name = "audio_io.connection_store.MatchedConnection" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["audio_io.connection_store.RememberedConnection"] = { discriminator = "record",
		fields = {
			{ name = "connection", data_type = { discriminator = "type", name = "audio_io.connection_store.SavedConnection" } },
			{ name = "is_new", data_type = { discriminator = "yes or no" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["audio_io.connection_store.StoreChanged"] = { discriminator = "record",
		fields = {},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["audio_io.connection_store.ConnectionStore"] = { discriminator = "record",
		fields = {
			{ name = "graph", data_type = { discriminator = "type", name = "audio_io.sound_graph.SoundGraph" } },
		},
		functions = {
			{ name = "read_connections", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = nil, result_type = { discriminator = "type", name = "audio_io.connection_store.StoredConnections" }, is_optional = false },
			{ name = "subscribe_to_changes", side_effects = "reads", can_destroy_data = false, response_type = "followed", parameter_type = nil, result_type = { discriminator = "type", name = "audio_io.connection_store.StoreChanged" }, is_optional = false },
			{ name = "remember_connection", side_effects = "can repeat", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "audio_io.sound_graph.ConnectionKeys" }, result_type = { discriminator = "type", name = "audio_io.connection_store.RememberedConnection" }, is_optional = false },
			{ name = "add_connection", side_effects = "can repeat", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "audio_io.connection_store.SavedConnection" }, result_type = { discriminator = "nothing" }, is_optional = false },
			{ name = "forget_connection", side_effects = "can repeat", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "audio_io.connection_store.SavedConnection" }, result_type = { discriminator = "nothing" }, is_optional = false },
		},
		key_field_name = nil, extended_type_names = {  } },
} --: is(own_types, type_descriptions.TypeDescriptions)

return type_descriptions.merge(own_types, { sound_graph_types })
