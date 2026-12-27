-- From lua/everything/sound_views.lua. Made by tools/carried/write.lua: don't change it here.
local described = require("web.described")

local own = {
	["everything.sound_views.Thing"] = { is = "record",
		fields = {
			{ name = "key", kind = { is = "text", holds = "nothing private" } },
			{ name = "gives", kind = { is = "yes or no" } },
			{ name = "kind", kind = { is = "text", holds = "nothing private" } },
			{ name = "name", kind = { is = "text", holds = "nothing private" } },
			{ name = "about", kind = { is = "optional", of = { is = "text", holds = "nothing private" } } },
			{ name = "icon_name", kind = { is = "optional", of = { is = "text", holds = "nothing private" } } },
			{ name = "process_number", kind = { is = "optional", of = { is = "number" } } },
			{ name = "is_busy", kind = { is = "yes or no" } },
		},
		functions = {},
		key = "key", counts_as = {  } },
	["everything.sound_views.Line"] = { is = "record",
		fields = {
			{ name = "from", kind = { is = "text", holds = "nothing private" } },
			{ name = "to", kind = { is = "text", holds = "nothing private" } },
			{ name = "is_busy", kind = { is = "yes or no" } },
			{ name = "made_by", kind = { is = "text", holds = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.sound_views.Graph"] = { is = "record",
		fields = {
			{ name = "things", kind = { is = "list", of = { is = "type", name = "everything.sound_views.Thing" } } },
			{ name = "lines", kind = { is = "list", of = { is = "type", name = "everything.sound_views.Line" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.sound_views.Level"] = { is = "record",
		fields = {
			{ name = "key", kind = { is = "text", holds = "nothing private" } },
			{ name = "peak", kind = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.sound_views.Heard"] = { is = "record",
		fields = {
			{ name = "levels", kind = { is = "list", of = { is = "type", name = "everything.sound_views.Level" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.sound_views.SomethingChanged"] = { is = "record",
		fields = {},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.sound_views.Pair"] = { is = "record",
		fields = {
			{ name = "from", kind = { is = "text", holds = "nothing private" } },
			{ name = "to", kind = { is = "text", holds = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.sound_views.Keys"] = { is = "record",
		fields = {
			{ name = "keys", kind = { is = "list", of = { is = "text", holds = "nothing private" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.sound_views.Levels"] = { is = "record",
		fields = {},
		functions = {
			{ name = "follow", does = "reads", destroys = false, way = "followed", takes = nil, gives = { is = "type", name = "everything.sound_views.Heard" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
	["everything.sound_views.SoundViews"] = { is = "record",
		fields = {},
		functions = {
			{ name = "look", does = "reads", destroys = false, way = "called", takes = nil, gives = { is = "type", name = "everything.sound_views.Graph" }, is_optional = false },
			{ name = "follow", does = "reads", destroys = false, way = "followed", takes = nil, gives = { is = "type", name = "everything.sound_views.SomethingChanged" }, is_optional = false },
			{ name = "connect", does = "can repeat", destroys = false, way = "called", takes = { is = "type", name = "everything.sound_views.Pair" }, gives = { is = "nothing" }, is_optional = false },
			{ name = "disconnect", does = "can repeat", destroys = false, way = "called", takes = { is = "type", name = "everything.sound_views.Pair" }, gives = { is = "nothing" }, is_optional = false },
			{ name = "levels", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "everything.sound_views.Keys" }, gives = { is = "type", name = "everything.sound_views.Levels" }, is_optional = true },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.with(own, {  })
