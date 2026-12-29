-- From lua/everything/rendered_texts.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")
local file_types = require("files.file_types")

local own = {
	["everything.rendered_texts.What"] = { is = "record",
		fields = {
			{ name = "format", kind = { is = "text", holds = "nothing private" } },
			{ name = "text", kind = { is = "text", holds = "content" } },
			{ name = "file", kind = { is = "optional", of = { is = "type", name = "files.file.File" } } },
			{ name = "is_once", kind = { is = "yes or no" } },
			{ name = "from", kind = { is = "optional", of = { is = "text", holds = "nothing private" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.rendered_texts.Beginning"] = { is = "record",
		fields = {
			{ name = "format", kind = { is = "text", holds = "nothing private" } },
			{ name = "file", kind = { is = "type", name = "files.file.File" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.rendered_texts.Rendered"] = { is = "record",
		fields = {
			{ name = "html", kind = { is = "text", holds = "content" } },
			{ name = "css", kind = { is = "text", holds = "nothing private" } },
			{ name = "next", kind = { is = "optional", of = { is = "text", holds = "nothing private" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.rendered_texts.Block"] = { is = "record",
		fields = {
			{ name = "format", kind = { is = "text", holds = "nothing private" } },
			{ name = "text", kind = { is = "text", holds = "content" } },
			{ name = "number", kind = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.rendered_texts.Picture"] = { is = "record",
		fields = {
			{ name = "format", kind = { is = "text", holds = "nothing private" } },
			{ name = "file", kind = { is = "optional", of = { is = "type", name = "files.file.File" } } },
			{ name = "address", kind = { is = "text", holds = "content" } },
			{ name = "is_once", kind = { is = "yes or no" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["everything.rendered_texts.RenderedTexts"] = { is = "record",
		fields = {},
		functions = {
			{ name = "read", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "everything.rendered_texts.What" }, gives = { is = "type", name = "everything.rendered_texts.Rendered" }, is_optional = false },
			{ name = "read_beginning", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "everything.rendered_texts.Beginning" }, gives = { is = "type", name = "everything.rendered_texts.Rendered" }, is_optional = false },
			{ name = "find_block", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "everything.rendered_texts.Block" }, gives = { is = "optional", of = { is = "number" } }, is_optional = false },
			{ name = "load_picture", does = "reads", destroys = false, way = "called", takes = { is = "type", name = "everything.rendered_texts.Picture" }, gives = { is = "type", name = "files.file.File" }, is_optional = false },
			{ name = "allow_pictures", does = "can repeat", destroys = false, way = "called", takes = { is = "type", name = "files.file.File" }, gives = { is = "nothing" }, is_optional = true },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.with(own, { file_types })
