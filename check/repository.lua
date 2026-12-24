-- What names.lua is handed for this repository.
return {
	provided = require("luajit"),

	-- The names that only annotations may use, besides those they declare.
	annotation_names = {
		is = true, extends = true, is_function = true, inline_for_typechecking = true,
		Function = true, Optional = true, String = true, Natural = true, List = true,
	},

	-- Which files find their modules in which directories.
	module_roots = {
		{ "lua/", "lua/" },
		{ "examples/", "lua/" },
		{ "tests/", "lua/", "tests/" },
		{ "check/", "check/" },
	},

	grants = {
		["lua/linux.lua"] = { "ffi", "jit.arch", "jit.off", "os.getenv" },

		["examples/window.lua"] = { "arg", "io.stderr", "os.getenv", "package.path" },

		["tests/draw_test.lua"] = { "os.clock" },
		["tests/keymap_conformance.lua"] = { "arg", "io.open", "io.popen", "os.exit", "package.path", "print" },
		["tests/png_test.lua"] = { "ffi.string" },
		["tests/run.lua"] = {
			"_G", "arg", "bit", "debug.traceback", "dofile", "io.open", "io.popen", "io.stdout", "loadfile", "os.exit",
			"package.loaders", "package.path", "setfenv",
		},
		["tests/support.lua"] = { "arg", "ffi", "jit.arch", "jit.off" },
		["tests/system_test.lua"] = {
			"ffi", "io.popen", "jit.util.funcbc", "jit.util.funck", "loadfile", "loadstring", "package.loaders",
		},
		["tests/unicode_conformance.lua"] = { "arg", "io.open", "os.exit", "package.path", "print" },

		["check/check.lua"] = { "io.stderr", "io.stdin", "os.exit", "print" },
		["check/parse.lua"] = { "arg", "io.stderr", "os.exit", "print" },
		["check/source_file.lua"] = { "io.open" },
		["check/tests/bench.lua"] = { "arg", "dofile", "io.open", "os.clock", "print" },
		["check/tests/compare.lua"] = { "loadstring", "print" },
		["check/tests/corpus_test.lua"] = { "arg", "os.exit", "print" },
		["check/tests/generated_test.lua"] = { "arg", "os.exit", "print" },
		["check/tests/names_test.lua"] = {
			"_G", "arg", "ffi", "jit.profile", "jit.util", "os.exit", "package.preload", "print", "string.buffer",
		},
		["check/tests/syntax_test.lua"] = { "loadstring", "os.clock", "os.exit", "print" },
		["check/tests/tree.lua"] = { "loadstring" },
	},
}
