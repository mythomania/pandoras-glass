-- What names.lua is handed for this repository.
return {
	provided = require("luajit"),

	-- The names that only annotations may use, besides those they declare.
	annotation_names = {
		is = true, extends = true, is_function = true, inline_for_typechecking = true,
		Function = true, Optional = true, String = true, Natural = true, List = true, Number = true, Boolean = true,
		Map = true, OneOf = true, Method = true, Distinct = true, Rest = true,
	},

	-- Which files find their modules in which directories.
	module_roots = {
		{ "lua/", "lua/" },
		{ "examples/", "lua/" },
		{ "tests/", "lua/", "tests/" },
		{ "check/", "check/" },
		{ "check2/", "check2/", "check/" },
	},

	outside = {
		["check/start.lua"] = true,
		["check2/start.lua"] = true,
		["examples/run.lua"] = true,
		["lua/linux.lua"] = true,
		["lua/sandbox.lua"] = true,
		["tests/bind/run.lua"] = true,
		["tests/conformance.lua"] = true,
		["tests/run.lua"] = true,
		["tools/claims/keep.lua"] = true,
		["tools/claims/write.lua"] = true,
	},
}
