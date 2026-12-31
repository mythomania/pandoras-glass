-- From lua/audio_io/connection_keeper.lua. Made by lua/web/codecs_from_annotations/write_codecs.lua: don't change it here.
local type_descriptions = require("web.type_descriptions")
local sound_graph_types = require("audio_io.sound_graph_types")

local own_types = {
	["audio_io.connection_keeper.Identity"] = { discriminator = "record",
		fields = {
			{ name = "is_source", data_type = { discriminator = "yes or no" } },
			{ name = "endpoint_type", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "application", data_type = { discriminator = "text", sensitivity = "nothing private" } },
			{ name = "stream_description", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "nothing private" } } },
			{ name = "program_file", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "nothing private" } } },
			{ name = "icon_name", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "nothing private" } } },
			{ name = "last_stream_description", data_type = { discriminator = "optional", value_type = { discriminator = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["audio_io.connection_keeper.SavedConnection"] = { discriminator = "record",
		fields = {
			{ name = "source", data_type = { discriminator = "type", name = "audio_io.connection_keeper.Identity" } },
			{ name = "destination", data_type = { discriminator = "type", name = "audio_io.connection_keeper.Identity" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["audio_io.connection_keeper.MatchedConnection"] = { discriminator = "record",
		fields = {
			{ name = "source", data_type = { discriminator = "type", name = "audio_io.connection_keeper.Identity" } },
			{ name = "destination", data_type = { discriminator = "type", name = "audio_io.connection_keeper.Identity" } },
			{ name = "from_keys", data_type = { discriminator = "list", element_type = { discriminator = "text", sensitivity = "nothing private" } } },
			{ name = "to_keys", data_type = { discriminator = "list", element_type = { discriminator = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["audio_io.connection_keeper.Looked"] = { discriminator = "record",
		fields = {
			{ name = "remembered", data_type = { discriminator = "list", element_type = { discriminator = "type", name = "audio_io.connection_keeper.MatchedConnection" } } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["audio_io.connection_keeper.Remembering"] = { discriminator = "record",
		fields = {
			{ name = "kept", data_type = { discriminator = "type", name = "audio_io.connection_keeper.SavedConnection" } },
			{ name = "is_new", data_type = { discriminator = "yes or no" } },
		},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["audio_io.connection_keeper.Changed"] = { discriminator = "record",
		fields = {},
		functions = {},
		key_field_name = nil, extended_type_names = {  } },
	["audio_io.connection_keeper.ConnectionStore"] = { discriminator = "record",
		fields = {
			{ name = "graph", data_type = { discriminator = "type", name = "audio_io.sound_graph.SoundGraph" } },
		},
		functions = {
			{ name = "read_connections", side_effects = "reads", can_destroy_data = false, response_type = "called", parameter_type = nil, result_type = { discriminator = "type", name = "audio_io.connection_keeper.Looked" }, is_optional = false },
			{ name = "follow", side_effects = "reads", can_destroy_data = false, response_type = "followed", parameter_type = nil, result_type = { discriminator = "type", name = "audio_io.connection_keeper.Changed" }, is_optional = false },
			{ name = "remember", side_effects = "can repeat", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "audio_io.sound_graph.Pair" }, result_type = { discriminator = "type", name = "audio_io.connection_keeper.Remembering" }, is_optional = false },
			{ name = "add_connection", side_effects = "can repeat", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "audio_io.connection_keeper.SavedConnection" }, result_type = { discriminator = "nothing" }, is_optional = false },
			{ name = "forget", side_effects = "can repeat", can_destroy_data = false, response_type = "called", parameter_type = { discriminator = "type", name = "audio_io.connection_keeper.SavedConnection" }, result_type = { discriminator = "nothing" }, is_optional = false },
		},
		key_field_name = nil, extended_type_names = {  } },
} --: is(own_types, type_descriptions.TypeDescriptions)

return type_descriptions.merge(own_types, { sound_graph_types })
