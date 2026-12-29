-- From lua/everything/text_helping.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")

local own = {
	["everything.text_helping.Kind"] = { is = "choice", of = { "mistake", "doubt", "hint" } },
	["everything.text_helping.NewText"] = { is = "record",
		fields = {
			{ name = "name", kind = { is = "text", holds = "nothing private" } },
			{ name = "text", kind = { is = "text", holds = "content" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.text_helping.Place"] = { is = "record",
		fields = {
			{ name = "name", kind = { is = "text", holds = "nothing private" } },
			{ name = "text", kind = { is = "text", holds = "content" } },
			{ name = "at_byte", kind = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.text_helping.Change"] = { is = "record",
		fields = {
			{ name = "from_byte", kind = { is = "number" } },
			{ name = "to_byte", kind = { is = "number" } },
			{ name = "text", kind = { is = "text", holds = "content" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.text_helping.Run"] = { is = "record",
		fields = {
			{ name = "text", kind = { is = "text", holds = "content" } },
			{ name = "how", kind = { is = "text", holds = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.text_helping.Part"] = { is = "record",
		fields = {
			{ name = "kind", kind = { is = "text", holds = "nothing private" } },
			{ name = "depth", kind = { is = "number" } },
			{ name = "sign", kind = { is = "text", holds = "content" } },
			{ name = "runs", kind = { is = "list", of = { is = "type", name = "everything.text_helping.Run" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.text_helping.Choice"] = { is = "record",
		fields = {
			{ name = "label", kind = { is = "text", holds = "content" } },
			{ name = "about", kind = { is = "list", of = { is = "type", name = "everything.text_helping.Part" } } },
			{ name = "changes", kind = { is = "list", of = { is = "type", name = "everything.text_helping.Change" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.text_helping.Problem"] = { is = "record",
		fields = {
			{ name = "from_byte", kind = { is = "number" } },
			{ name = "to_byte", kind = { is = "number" } },
			{ name = "kind", kind = { is = "type", name = "everything.text_helping.Kind" } },
			{ name = "message", kind = { is = "text", holds = "content" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.text_helping.Problems"] = { is = "record",
		fields = {
			{ name = "problems", kind = { is = "list", of = { is = "type", name = "everything.text_helping.Problem" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.text_helping.Choices"] = { is = "record",
		fields = {
			{ name = "choices", kind = { is = "list", of = { is = "type", name = "everything.text_helping.Choice" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.text_helping.Explanation"] = { is = "record",
		fields = {
			{ name = "about", kind = { is = "list", of = { is = "type", name = "everything.text_helping.Part" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.text_helping.TextHelping"] = { is = "record",
		fields = {},
		functions = {
			{ name = "list_problems", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "everything.text_helping.NewText" }, gives = { is = "type", name = "everything.text_helping.Problems" }, is_optional = false },
			{ name = "list_fixes", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "everything.text_helping.Place" }, gives = { is = "type", name = "everything.text_helping.Choices" }, is_optional = false },
			{ name = "complete", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "everything.text_helping.Place" }, gives = { is = "type", name = "everything.text_helping.Choices" }, is_optional = false },
			{ name = "explain", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "everything.text_helping.Place" }, gives = { is = "type", name = "everything.text_helping.Explanation" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.with(own, {  })
