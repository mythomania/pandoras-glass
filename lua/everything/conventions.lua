-- What names.lua and checker.lua are handed for this repository, and what check/all checks.
return {
	provided = require("annotated_lua.luajit"),

	-- The names that only annotations may use, besides those they declare.
	annotation_names = {
		is = true, is_whole = true, extends = true, is_function = true,
		Function = true, Optional = true, String = true, List = true, Number = true, Boolean = true,
		Map = true, Set = true, OneOf = true, Method = true, Rest = true,
	},

	-- Which files find their modules in which directories.
	module_roots = {
		{ "lua/", "lua/" },
		{ "lua/everything_tests/", "lua/", "lua/everything_tests/" },
		{ "page/", "lua/" },
		{ "vscode/", "lua/" },
		{ "tools/dbus/", "lua/" },
		{ "tools/card/", "lua/" },
	},

	-- The folders with Lua files of others, which stay as they came (tools/vendored.lua): nothing here checks, formats or compiles them.
	foreign = { "bin/lua" },

	outside = {
		["lua/annotated_lua/cache.lua"] = true,

		["lua/annotated_lua/start.lua"] = true,
		["lua/computer.lua"] = true,
		["lua/linux.lua"] = true,
		["lua/card.lua"] = true,
		["lua/gpu/start.lua"] = true,
		["tools/card/excerpt.lua"] = true,
		["tools/card/write.lua"] = true,
		["tools/card/rules.lua"] = true,
		["tools/card/shaders.lua"] = true,
		["lua/windows.lua"] = true,
		["lua/everything/start.lua"] = true,
		["lua/sandbox.lua"] = true,
		["lua/everything_tests/run.lua"] = true,
		["lua/everything_tests/all.lua"] = true,
		["lua/everything_tests/bind/building.lua"] = true,
		["lua/everything_tests/bind/one.lua"] = true,
		["lua/everything_tests/bind/plant.lua"] = true,
		["lua/everything_tests/bind/run.lua"] = true,
		["lua/everything_tests/late_language_server.lua"] = true,
		["lua/everything_tests/locked/calls.lua"] = true,
		["lua/everything_tests/page/run_computer.lua"] = true,
		["lua/everything_tests/store/run.lua"] = true,
		["tools/claims/keep.lua"] = true,
		["tools/claims/write.lua"] = true,
		["tools/dbus/write.lua"] = true,
		["tools/commands/describe.lua"] = true,
		["tools/commands/record.lua"] = true,
		["tools/commands/typed.lua"] = true,
		["tools/net/extract.lua"] = true,
		["tools/net/keep.lua"] = true,
		["tools/schemas.lua"] = true,
		["tools/programs.lua"] = true,
		["tools/native.lua"] = true,
		["tools/luajit.lua"] = true,
		["tools/vendored.lua"] = true,
		["tools/films.lua"] = true,
		["tools/pictures.lua"] = true,
		["tools/apart.lua"] = true,
		["tools/character_names.lua"] = true,
		["tools/cldr.lua"] = true,
		["tools/compose_data.lua"] = true,
		["tools/compose_tables.lua"] = true,
		["tools/html_data.lua"] = true,
		["tools/keysyms.lua"] = true,
		["tools/ucd.lua"] = true,
		["tools/unicode.lua"] = true,
		["tools/net/module.lua"] = true,
		["tools/watched/write.lua"] = true,
		["tools/carried/write.lua"] = true,
		["lua/locked/start.lua"] = true,
		["lua/things/helping_start.lua"] = true,
		["lua/files/disk_start.lua"] = true,
		["lua/everything/page_start.lua"] = true,
		["lua/everything/index_start.lua"] = true,
		["lua/everything/starting/askpass.lua"] = true,
		["page/build.lua"] = true,
		["lua/finding/filing_start.lua"] = true,
		["lua/files/saving_start.lua"] = true,
		["lua/writing/unpacking_start.lua"] = true,
		["lua/writing/language_server_start.lua"] = true,
		["vscode/build.lua"] = true,
		["lua/linux/terminal_keeper_start.lua"] = true,
		["lua/apart/start.lua"] = true,
		["tools/inline.lua"] = true,
		["tools/formatted.lua"] = true,
		["tools/windows/shut.lua"] = true,
		["tools/windows/icon.lua"] = true,
		["tools/windows/package.lua"] = true,
		["tools/windows/shut_inside.lua"] = true,
		["tools/kernel/facts.lua"] = true,
	},

	-- How the code is written. style: the module of lua/ that returns it, a value of lua/formatting/style.lua
	--   writes: format.lua changes the files; false: it only says which it would change, and fails if there are any
	--   is_on: check/all formats all files, and the generators in tools/ what they write. False until all files were formatted in a commit of its own;
	--     true belongs into that commit
	formatting = { style = "formatting.repository", writes = true, is_on = false },

	-- The files with the rules of form (lua/annotated_lua/form/rules.lua), which lua/annotated_lua/form.lua checks: one set.
	forms = {},

	-- Our own conventions for what we declare. They are no rules of Lua or of the type checker, and hold for no other code. conventions.lua says what the fields are, and
	-- declared.lua what is known of a declaration and when two of them are explicitly the same. The lists have what broke them when they began: nothing is added there.
	conventions = {
		{
			id = "a type name is declared once", each = "type", except = "data/conventions/repeated_types.txt",
			refuse = function(declaration) return declaration.other end,
			instead = "name the type for what it is, or use the other one: --: local Name = module.Name",
		},
		{
			id = "a member name is declared once", each = "member", except = "data/conventions/repeated_members.txt",
			refuse = function(declaration) return declaration.other end,
			instead = "name it for what it is, or say that it is the same field: --: extends(ThisType, OtherType)",
		},
	},
	-- Where the conventions don't hold, as the names aren't ours: files whose first line says that a program in tools/ made them, and these, each with the reason.
	made = { "^[^\n]*[Mm]ade by tools/", "^[^\n]*[Gg]enerated by tools/" },
	named_by_others = {
		["lua/web/browser.lua"] = "has what browsers have, under their names",
		["lua/in_vscode/vscode.lua"] = "has what VS Code hands to extensions, under its names",
		["lua/in_vscode/node.lua"] = "has what Node has, under its names",
		["lua/in_vscode/child_process.lua"] = "has what Node has, under its names",
	},

	-- Whose types check/all checks: all files in these directories, except those that can't be, each with the reason.
	typed = { "lua/", "lua/annotated_lua/javascript/tests/page/" },
	-- Folders in those whose files have no types yet. Of two folders that a file is in, the longer one decides.
	not_yet_typed = { "lua/annotated_lua/", "lua/everything_tests/" },
	untyped = {
		["lua/everything/conventions.lua"] = "has no types yet",
		["lua/bind/raw.lua"] = "calls C, whose values have no types",
		["lua/bind/raw_linux.lua"] = "calls C, whose values have no types",
		["lua/bind/raw_windows.lua"] = "calls C, whose values have no types",
		["lua/computer.lua"] = "takes the garbage collector and dofile from LuaJIT",
		["lua/linux.lua"] = "takes the FFI, files and the environment from LuaJIT",
		["lua/card.lua"] = "takes the FFI and a file from LuaJIT",
		["lua/gpu/start.lua"] = "starts a program, with the FFI, io and dofile",
		["lua/windows.lua"] = "takes the FFI, files and the environment from LuaJIT",
		["lua/everything/start.lua"] = "starts a program: hands it arg, io, os, xpcall and dofile",
		["lua/sandbox.lua"] = "loads the files of the program, with load",
		["lua/locked/start.lua"] = "starts a program, with jit and dofile",
		["lua/things/helping_start.lua"] = "starts a program, with dofile",
		["lua/files/disk_start.lua"] = "starts a program, with dofile",
		["lua/everything/index_start.lua"] = "starts a program, with dofile",
		["lua/everything/starting/askpass.lua"] = "starts a program, with arg, io, os and dofile",
		["lua/everything/page_start.lua"] = "starts a program, with dofile, loadfile and pcall",
		["lua/finding/filing_start.lua"] = "starts a program, with dofile",
		["lua/files/saving_start.lua"] = "starts a program, with dofile",
		["lua/writing/language_server_start.lua"] = "starts a program, with arg, io, os, dofile and loadfile",
		["lua/writing/unpacking_start.lua"] = "starts a program, with dofile",
		["lua/linux/terminal_keeper_start.lua"] = "starts a program, with dofile and pcall",
		["lua/apart/start.lua"] = "starts a program, with the FFI, dofile and loadfile",
		["lua/apart/inside.lua"] = "takes the FFI, in the process of a library",
		["lua/apart/lock.lua"] = "takes the FFI, in the process of a library",
		["lua/apart/archives.lua"] = "calls C, whose values have no types, in the process of a library",
		["lua/apart/database.lua"] = "calls C, whose values have no types, in the process of a library",
		["lua/apart/gir.lua"] = "calls C, whose values have no types, in the process of a library",
		["lua/apart/headers.lua"] = "calls C, whose values have no types, in the process of a library",
		["lua/apart/alsa.lua"] = "calls C, whose values have no types, in the process of a library",
	},
}
