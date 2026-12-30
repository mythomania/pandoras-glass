-- From lua/sounds/connection_keeper.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local sound_graph_types = require("sounds.sound_graph_types")

local own = {
	["sounds.connection_keeper.Identity"] = { is = "record",
		fields = {
			{ name = "gives", data_type = { is = "yes or no" } },
			{ name = "kind", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "application", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "about", data_type = { is = "optional", value_type = { is = "text", sensitivity = "nothing private" } } },
			{ name = "program_file", data_type = { is = "optional", value_type = { is = "text", sensitivity = "nothing private" } } },
			{ name = "icon_name", data_type = { is = "optional", value_type = { is = "text", sensitivity = "nothing private" } } },
			{ name = "said", data_type = { is = "optional", value_type = { is = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["sounds.connection_keeper.Remembered"] = { is = "record",
		fields = {
			{ name = "from", data_type = { is = "type", name = "sounds.connection_keeper.Identity" } },
			{ name = "to", data_type = { is = "type", name = "sounds.connection_keeper.Identity" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["sounds.connection_keeper.Fitting"] = { is = "record",
		fields = {
			{ name = "from", data_type = { is = "type", name = "sounds.connection_keeper.Identity" } },
			{ name = "to", data_type = { is = "type", name = "sounds.connection_keeper.Identity" } },
			{ name = "from_keys", data_type = { is = "list", element_type = { is = "text", sensitivity = "nothing private" } } },
			{ name = "to_keys", data_type = { is = "list", element_type = { is = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["sounds.connection_keeper.Looked"] = { is = "record",
		fields = {
			{ name = "remembered", data_type = { is = "list", element_type = { is = "type", name = "sounds.connection_keeper.Fitting" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["sounds.connection_keeper.Remembering"] = { is = "record",
		fields = {
			{ name = "kept", data_type = { is = "type", name = "sounds.connection_keeper.Remembered" } },
			{ name = "is_new", data_type = { is = "yes or no" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["sounds.connection_keeper.Changed"] = { is = "record",
		fields = {},
		functions = {},
		key = nil, counts_as = {  } },
	["sounds.connection_keeper.Keeper"] = { is = "record",
		fields = {
			{ name = "graph", data_type = { is = "type", name = "sounds.sound_graph.SoundGraph" } },
		},
		functions = {
			{ name = "look", side_effects = "reads", destroys = false, response_type = "called", parameter_type = nil, result_type = { is = "type", name = "sounds.connection_keeper.Looked" }, is_optional = false },
			{ name = "follow", side_effects = "reads", destroys = false, response_type = "followed", parameter_type = nil, result_type = { is = "type", name = "sounds.connection_keeper.Changed" }, is_optional = false },
			{ name = "remember", side_effects = "can repeat", destroys = false, response_type = "called", parameter_type = { is = "type", name = "sounds.sound_graph.Pair" }, result_type = { is = "type", name = "sounds.connection_keeper.Remembering" }, is_optional = false },
			{ name = "add", side_effects = "can repeat", destroys = false, response_type = "called", parameter_type = { is = "type", name = "sounds.connection_keeper.Remembered" }, result_type = { is = "nothing" }, is_optional = false },
			{ name = "forget", side_effects = "can repeat", destroys = false, response_type = "called", parameter_type = { is = "type", name = "sounds.connection_keeper.Remembered" }, result_type = { is = "nothing" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.merge(own, { sound_graph_types })
