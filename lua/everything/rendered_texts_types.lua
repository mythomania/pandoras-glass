-- From lua/everything/rendered_texts.lua. Made by tools/carried/write.lua: don't change it here.
local described = require("web.described")

local own = {
	["everything.rendered_texts.What"] = { is = "record",
		fields = {
			{ name = "text", kind = { is = "text", holds = "content" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.rendered_texts.Rendered"] = { is = "record",
		fields = {
			{ name = "html", kind = { is = "text", holds = "content" } },
			{ name = "css", kind = { is = "text", holds = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.rendered_texts.RenderedTexts"] = { is = "record",
		fields = {},
		functions = {
			{ name = "read", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "everything.rendered_texts.What" }, gives = { is = "type", name = "everything.rendered_texts.Rendered" }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.with(own, {  })
