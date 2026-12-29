-- From lua/sounds/connection_keeper.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local sound_graph_types = require("sounds.sound_graph_types")

local own = {
	["sounds.connection_keeper.Identity"] = { is = "record",
		fields = {
			{ name = "gives", kind = { is = "yes or no" } },
			{ name = "kind", kind = { is = "text", holds = "nothing private" } },
			{ name = "application", kind = { is = "text", holds = "nothing private" } },
			{ name = "about", kind = { is = "optional", of = { is = "text", holds = "nothing private" } } },
			{ name = "program_file", kind = { is = "optional", of = { is = "text", holds = "nothing private" } } },
			{ name = "icon_name", kind = { is = "optional", of = { is = "text", holds = "nothing private" } } },
			{ name = "said", kind = { is = "optional", of = { is = "text", holds = "nothing private" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["sounds.connection_keeper.Remembered"] = { is = "record",
		fields = {
			{ name = "from", kind = { is = "type", name = "sounds.connection_keeper.Identity" } },
			{ name = "to", kind = { is = "type", name = "sounds.connection_keeper.Identity" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["sounds.connection_keeper.Fitting"] = { is = "record",
		fields = {
			{ name = "from", kind = { is = "type", name = "sounds.connection_keeper.Identity" } },
			{ name = "to", kind = { is = "type", name = "sounds.connection_keeper.Identity" } },
			{ name = "from_keys", kind = { is = "list", of = { is = "text", holds = "nothing private" } } },
			{ name = "to_keys", kind = { is = "list", of = { is = "text", holds = "nothing private" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["sounds.connection_keeper.Looked"] = { is = "record",
		fields = {
			{ name = "remembered", kind = { is = "list", of = { is = "type", name = "sounds.connection_keeper.Fitting" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["sounds.connection_keeper.Remembering"] = { is = "record",
		fields = {
			{ name = "kept", kind = { is = "type", name = "sounds.connection_keeper.Remembered" } },
			{ name = "is_new", kind = { is = "yes or no" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["sounds.connection_keeper.Changed"] = { is = "record",
		fields = {},
		functions = {},
		key = nil, counts_as = {  } },
	["sounds.connection_keeper.Keeper"] = { is = "record",
		fields = {
			{ name = "graph", kind = { is = "type", name = "sounds.sound_graph.SoundGraph" } },
		},
		functions = {
			{ name = "look", does = "reads", destroys = false, way = "called", takes = nil, gives = { is = "type", name = "sounds.connection_keeper.Looked" }, is_optional = false },
			{ name = "follow", does = "reads", destroys = false, way = "followed", takes = nil, gives = { is = "type", name = "sounds.connection_keeper.Changed" }, is_optional = false },
			{ name = "remember", does = "can repeat", destroys = false, way = "called", takes = { is = "type", name = "sounds.sound_graph.Pair" }, gives = { is = "type", name = "sounds.connection_keeper.Remembering" }, is_optional = false },
			{ name = "add", does = "can repeat", destroys = false, way = "called", takes = { is = "type", name = "sounds.connection_keeper.Remembered" }, gives = { is = "nothing" }, is_optional = false },
			{ name = "forget", does = "can repeat", destroys = false, way = "called", takes = { is = "type", name = "sounds.connection_keeper.Remembered" }, gives = { is = "nothing" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.with(own, { sound_graph_types })
