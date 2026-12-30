-- From lua/pdog/search.lua. Made by lua/web/carried_from_annotations/write.lua: don't change it here.
local described = require("web.described")

local own = {
	["pdog.search.Match"] = { is = "record",
		fields = {
			{ name = "address", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "name", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "is_folder", data_type = { is = "yes or no" } },
			{ name = "parent_folder_names", data_type = { is = "list", element_type = { is = "text", sensitivity = "nothing private" } } },
			{ name = "line", data_type = { is = "optional", value_type = { is = "text", sensitivity = "nothing private" } } },
			{ name = "rank", data_type = { is = "number" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.search.Wanted"] = { is = "record",
		fields = {
			{ name = "query", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "content_search_mode", data_type = { is = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.search.Asked"] = { is = "record",
		fields = {
			{ name = "source", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "query", data_type = { is = "text", sensitivity = "nothing private" } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.search.Row"] = { is = "record",
		fields = {
			{ name = "key", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "label", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "secondary_text", data_type = { is = "text", sensitivity = "nothing private" } },
			{ name = "is_first", data_type = { is = "yes or no" } },
			{ name = "fit", data_type = { is = "optional", value_type = { is = "number" } } },
			{ name = "address_to_open", data_type = { is = "optional", value_type = { is = "text", sensitivity = "nothing private" } } },
			{ name = "copies", data_type = { is = "optional", value_type = { is = "text", sensitivity = "nothing private" } } },
		},
		functions = {},
		key = nil, counts_as = {  } },
	["pdog.search.Search"] = { is = "record",
		fields = {
			{ name = "sources", data_type = { is = "list", element_type = { is = "text", sensitivity = "nothing private" } } },
		},
		functions = {
			{ name = "ask", side_effects = "reads", destroys = false, response_type = "listed", parameter_type = { is = "type", name = "pdog.search.Asked" }, result_type = { is = "part", element_type = { is = "type", name = "pdog.search.Row" } }, is_optional = false },
			{ name = "search_files", side_effects = "reads", destroys = false, response_type = "listed", parameter_type = { is = "type", name = "pdog.search.Wanted" }, result_type = { is = "part", element_type = { is = "type", name = "pdog.search.Match" } }, is_optional = false },
		},
		key = nil, counts_as = {  } },
} --: is(own, described.Types)

return described.merge(own, {  })
