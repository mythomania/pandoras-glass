-- From lua/everything/search.lua. Made by tools/carried/write.lua: don't change it here.
local described = require("web.described")

local own = {
	["everything.search.Match"] = { is = "record",
		fields = {
			{ name = "at", kind = { is = "text", holds = "nothing private" } },
			{ name = "name", kind = { is = "text", holds = "nothing private" } },
			{ name = "is_folder", kind = { is = "yes or no" } },
			{ name = "places", kind = { is = "list", of = { is = "text", holds = "nothing private" } } },
			{ name = "line", kind = { is = "optional", of = { is = "text", holds = "nothing private" } } },
			{ name = "rank", kind = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.search.Wanted"] = { is = "record",
		fields = {
			{ name = "words", kind = { is = "text", holds = "nothing private" } },
			{ name = "reads", kind = { is = "text", holds = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.search.Search"] = { is = "record",
		fields = {},
		functions = {
			{ name = "find", does = "reads", destroys = false, way = "listed", takes = { is = "type", name = "everything.search.Wanted" }, gives = { is = "part", of = { is = "type", name = "everything.search.Match" } }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.with(own, {  })
