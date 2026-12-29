-- From lua/everything/text_colors.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")

local own = {
	["everything.text_colors.What"] = { is = "record",
		fields = {
			{ name = "language", kind = { is = "text", holds = "nothing private" } },
			{ name = "around", kind = { is = "optional", of = { is = "text", holds = "nothing private" } } },
			{ name = "text", kind = { is = "text", holds = "content" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.text_colors.Colors"] = { is = "record",
		fields = {
			{ name = "names", kind = { is = "list", of = { is = "text", holds = "nothing private" } } },
			{ name = "places", kind = { is = "list", of = { is = "number" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.text_colors.TextColors"] = { is = "record",
		fields = {},
		functions = {
			{ name = "read", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "everything.text_colors.What" }, gives = { is = "type", name = "everything.text_colors.Colors" }, is_optional = false },
			{ name = "outline", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "everything.text_colors.What" }, gives = { is = "type", name = "everything.text_colors.Colors" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.with(own, {  })
