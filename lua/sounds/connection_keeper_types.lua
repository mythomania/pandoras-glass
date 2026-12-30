-- From lua/sounds/connection_keeper.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local sound_graph_types = require("sounds.sound_graph_types")

local own = {
	["sounds.connection_keeper.Identity"] = { is = "record",
		fields = {
			{ name = "is_source", data_type = { is = "yes or no" } },
			{ name = "endpoint_type", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "application", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "stream_description", data_type = { is = "optional", value_type = { is = "text", sensitivity = "nothing private" } } },
			{ name = "program_file", data_type = { is = "optional", value_type = { is = "text", sensitivity = "nothing private" } } },
			{ name = "icon_name", data_type = { is = "optional", value_type = { is = "text", sensitivity = "nothing private" } } },
			{ name = "last_stream_description", data_type = { is = "optional", value_type = { is = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["sounds.connection_keeper.SavedConnection"] = { is = "record",
		fields = {
			{ name = "source", data_type = { is = "type", name = "sounds.connection_keeper.Identity" } },
			{ name = "destination", data_type = { is = "type", name = "sounds.connection_keeper.Identity" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["sounds.connection_keeper.MatchedConnection"] = { is = "record",
		fields = {
			{ name = "source", data_type = { is = "type", name = "sounds.connection_keeper.Identity" } },
			{ name = "destination", data_type = { is = "type", name = "sounds.connection_keeper.Identity" } },
			{ name = "from_keys", data_type = { is = "list", element_type = { is = "text", sensitivity = "nothing private" } } },
			{ name = "to_keys", data_type = { is = "list", element_type = { is = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["sounds.connection_keeper.Looked"] = { is = "record",
		fields = {
			{ name = "remembered", data_type = { is = "list", element_type = { is = "type", name = "sounds.connection_keeper.MatchedConnection" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["sounds.connection_keeper.Remembering"] = { is = "record",
		fields = {
			{ name = "kept", data_type = { is = "type", name = "sounds.connection_keeper.SavedConnection" } },
			{ name = "is_new", data_type = { is = "yes or no" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["sounds.connection_keeper.Changed"] = { is = "record",
		fields = {},
		functions = {},
		key = nil, counts_as = {  } },
	["sounds.connection_keeper.ConnectionStore"] = { is = "record",
		fields = {
			{ name = "graph", data_type = { is = "type", name = "sounds.sound_graph.SoundGraph" } },
		},
		functions = {
			{ name = "read_connections", side_effects = "reads", destroys = false, response_type = "called", parameter_type = nil, result_type = { is = "type", name = "sounds.connection_keeper.Looked" }, is_optional = false },
			{ name = "follow", side_effects = "reads", destroys = false, response_type = "followed", parameter_type = nil, result_type = { is = "type", name = "sounds.connection_keeper.Changed" }, is_optional = false },
			{ name = "remember", side_effects = "can repeat", destroys = false, response_type = "called", parameter_type = { is = "type", name = "sounds.sound_graph.Pair" }, result_type = { is = "type", name = "sounds.connection_keeper.Remembering" }, is_optional = false },
			{ name = "add_connection", side_effects = "can repeat", destroys = false, response_type = "called", parameter_type = { is = "type", name = "sounds.connection_keeper.SavedConnection" }, result_type = { is = "nothing" }, is_optional = false },
			{ name = "forget", side_effects = "can repeat", destroys = false, response_type = "called", parameter_type = { is = "type", name = "sounds.connection_keeper.SavedConnection" }, result_type = { is = "nothing" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.merge(own, { sound_graph_types })
