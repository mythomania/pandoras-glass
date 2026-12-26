-- What names.lua and checker.lua are handed for this repository, and what check/all checks.
return {
	provided = require("luajit"),

	-- The names that only annotations may use, besides those they declare.
	annotation_names = {
		is = true, extends = true, is_function = true, inline_for_typechecking = true,
		Function = true, Optional = true, String = true, Natural = true, List = true, Number = true, Boolean = true,
		Map = true, Set = true, OneOf = true, Method = true, Distinct = true, Rest = true,
	},

	-- Which files find their modules in which directories.
	module_roots = {
		{ "lua/", "lua/" },
		{ "examples/", "lua/" },
		{ "tests/", "lua/", "tests/" },
		{ "check/", "check/" },
		{ "tools/dbus/", "lua/" },
	},

	outside = {
		["check/start.lua"] = true,
		["examples/run.lua"] = true,
		["lua/linux.lua"] = true,
		["lua/loose/start.lua"] = true,
		["lua/sandbox.lua"] = true,
		["tests/bind/run.lua"] = true,
		["tests/conformance.lua"] = true,
		["tests/late_language_server.lua"] = true,
		["tests/looks/compare.lua"] = true,
		["tests/page/run_computer.lua"] = true,
		["tests/run.lua"] = true,
		["tests/store/run.lua"] = true,
		["tools/claims/keep.lua"] = true,
		["tools/claims/write.lua"] = true,
		["tools/dbus/write.lua"] = true,
		["tools/commands/describe.lua"] = true,
		["tools/commands/record.lua"] = true,
		["tools/commands/typed.lua"] = true,
		["tools/net/extract.lua"] = true,
		["tools/net/keep.lua"] = true,
		["tools/net/module.lua"] = true,
		["tools/watched/write.lua"] = true,
		["lua/locked/start.lua"] = true,
		["lua/things/helping_start.lua"] = true,
		["lua/linux/disk_start.lua"] = true,
		["lua/apart/start.lua"] = true,
		["tools/inline.lua"] = true,
		["tools/kernel/facts.lua"] = true,
		["tests/locked/calls.lua"] = true,
		["tests/late_language_server.lua"] = true,
		["tests/made_up_models.lua"] = true,
	},

	-- Whose types check/all checks: all files in these directories, except those that can't be, each with the reason.
	-- Of the tests, those that say their types.
	typed = { "lua/", "examples/", "tests/asking_test.lua", "tests/controls_test.lua", "tests/history_test.lua", "tests/late.lua", "tests/page_test.lua",
		"tests/page/arranged.lua", "tests/page/basics.lua", "tests/page/marked.lua", "tests/page/numbers.lua", "tests/page/steps.lua",
		"tests/page/plane.lua", "tests/page/things.lua", "tests/plane_test.lua", "tests/screen_reader_test.lua", "tests/songs_test.lua", "tests/things_test.lua", "tests/ui_test.lua",
		"tests/ui_window_test.lua", "tests/used_test.lua", "tests/web_test.lua" },
	untyped = {
		["examples/run.lua"] = "starts a program, with arg, io, os and dofile",
		["lua/bind/raw.lua"] = "calls C, whose values have no types",
		["lua/linux.lua"] = "takes the FFI, files and the environment from LuaJIT",
		["lua/loose/start.lua"] = "starts a program, with arg, io, os and dofile",
		["lua/sandbox.lua"] = "loads the files of the program, with load",
		["lua/locked/start.lua"] = "starts a program, with jit and dofile",
		["lua/things/helping_start.lua"] = "starts a program, with dofile",
		["lua/linux/disk_start.lua"] = "starts a program, with dofile",
		["lua/apart/start.lua"] = "starts a program, with the FFI, dofile and loadfile",
		["lua/apart/inside.lua"] = "takes the FFI, in the process of a library",
		["lua/apart/lock.lua"] = "takes the FFI, in the process of a library",
		["lua/apart/archives.lua"] = "calls C, whose values have no types, in the process of a library",
		["lua/apart/gir.lua"] = "calls C, whose values have no types, in the process of a library",
		["lua/apart/headers.lua"] = "calls C, whose values have no types, in the process of a library",
		["lua/apart/alsa.lua"] = "calls C, whose values have no types, in the process of a library",
	},
}
