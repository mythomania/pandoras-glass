-- file_moves_test.lua: what file_moves.lua moves, rewrites and refuses, with files in memory.
local outside = ...
local new_file_moves = require("annotated_lua.file_moves")
local repository = { provided = require("annotated_lua.luajit"), annotation_names = {}, unrestricted_files = { ["lua/start.lua"] = true }, module_roots = { { "lua/a_tests/", "lua/", "lua/a_tests/" }, { "lua/", "lua/" } } }
local tests, failures = 0, 0

local function expect(name, list, sources, expected)
	tests = tests + 1
	local paths, problems = {}, {}
	for path in pairs(sources) do paths[#paths + 1] = path end
	table.sort(paths)
	local moves = new_file_moves(repository, outside.names, paths)
	local new_path_by_path, error_messages = moves.plan_moves(list)
	if table.concat(error_messages, "\n") ~= (expected.errors or "") then problems[#problems + 1] = "errors: " .. table.concat(error_messages, "\n") end
	local unclear_texts = {}
	for _, path in ipairs(paths) do
		if not expected.errors then
			local source, _, unclear = moves.update_source(path, sources[path], new_path_by_path)
			local new_path = new_path_by_path[path] or path
			if source ~= expected[new_path] then problems[#problems + 1] = new_path .. ":\n" .. source end
			for _, place in ipairs(unclear) do unclear_texts[#unclear_texts + 1] = place.text end
		end
	end
	if table.concat(unclear_texts, " ") ~= (expected.unclear or "") then problems[#problems + 1] = "unclear: " .. table.concat(unclear_texts, " ") end
	if problems[1] then
		failures = failures + 1
		outside.print("FAIL " .. name .. "\n" .. table.concat(problems, "\n"))
	end
end

expect("require, in code and in annotations", "lua/x/old.lua lua/y/new.lua", {
	["lua/x/old.lua"] = "return {}\n", ["lua/user.lua"] = "local x = require(\"x.old\")\n--: local A = require(\"x.old\").A\nreturn x\n",
}, { ["lua/y/new.lua"] = "return {}\n", ["lua/user.lua"] = "local x = require(\"y.new\")\n--: local A = require(\"y.new\").A\nreturn x\n" })
expect("a file outside that loads another with dofile", "lua/x/old.lua lua/x/new.lua", {
	["lua/x/old.lua"] = "return {}\n", ["lua/main.lua"] = "return {}\n", ["lua/start.lua"] = "local root = ...\ndofile(root .. \"/lua/main.lua\")\n",
}, { ["lua/x/new.lua"] = "return {}\n", ["lua/main.lua"] = "return {}\n", ["lua/start.lua"] = "local root = ...\ndofile(root .. \"/lua/main.lua\")\n" })
expect("a module without a folder", "lua/old.lua lua/new.lua", {
	["lua/old.lua"] = "return {}\n", ["lua/user.lua"] = "local old = require('old')\nreturn old.old, \"old\"\n",
}, { ["lua/new.lua"] = "return {}\n", ["lua/user.lua"] = "local old = require('new')\nreturn old.old, \"old\"\n" })
expect("paths from the root, from lua/ and from the folder of the file", "lua/x/old.lua lua/x/new.lua", {
	["lua/x/old.lua"] = "-- old.lua: x\nreturn {}\n", ["lua/x/user.lua"] = "-- see old.lua\nreturn {}\n", ["docs/a.md"] = "`lua/x/old.lua`, x/old.lua. lua/x/older.lua\n",
}, { ["lua/x/new.lua"] = "-- new.lua: x\nreturn {}\n", ["lua/x/user.lua"] = "-- see new.lua\nreturn {}\n", ["docs/a.md"] = "`lua/x/new.lua`, x/new.lua. lua/x/older.lua\n" })
expect("a file in the same folder that moves elsewhere", "lua/x/old.lua lua/y/new.lua", {
	["lua/x/old.lua"] = "return {}\n", ["lua/x/user.lua"] = "-- see old.lua\nreturn {}\n",
}, { ["lua/y/new.lua"] = "return {}\n", ["lua/x/user.lua"] = "-- see lua/y/new.lua\nreturn {}\n" })
expect("module names in strings are rewritten; code is no module name, and a comment is unclear if there is such a local", "lua/x/old.lua lua/x/new.lua", {
	["lua/x/old.lua"] = "return {}\n", ["lua/user.lua"] = "local x = {}\n-- x.old\nreturn x.old, \"start=x.old\"\n",
}, { ["lua/x/new.lua"] = "return {}\n", ["lua/user.lua"] = "local x = {}\n-- x.old\nreturn x.old, \"start=x.new\"\n", unclear = "x.old" })
expect("module names in comments and documents", "lua/x/old.lua lua/x/new.lua", {
	["lua/x/old.lua"] = "return {}\n", ["lua/user.lua"] = "-- as x.old's f does, x.older\nreturn {}\n", ["a.md"] = "`x.old`\n",
}, { ["lua/x/new.lua"] = "return {}\n", ["lua/user.lua"] = "-- as x.new's f does, x.older\nreturn {}\n", ["a.md"] = "`x.new`\n" })
expect("a path in lua/ without its ending, in a string", "lua/x/old.lua lua/x/new.lua", {
	["lua/x/old.lua"] = "return {}\n", ["lua/user.lua"] = "return { [\"x/old\"] = 1, [\"x/older\"] = 2 }\n",
}, { ["lua/x/new.lua"] = "return {}\n", ["lua/user.lua"] = "return { [\"x/new\"] = 1, [\"x/older\"] = 2 }\n" })
expect("a file that dofile runs", "lua/x/old.lua lua/x/new.lua", {
	["lua/x/old.lua"] = "return {}\n", ["lua/x/other.lua"] = "return {}\n", ["lua/start.lua"] = "local ROOT = ...\ndofile(ROOT .. \"/lua/x/other.lua\")\nreturn dofile(ROOT .. \"/lua/x/old.lua\")\n",
}, { ["lua/x/new.lua"] = "return {}\n", ["lua/x/other.lua"] = "return {}\n", ["lua/start.lua"] = "local ROOT = ...\ndofile(ROOT .. \"/lua/x/other.lua\")\nreturn dofile(ROOT .. \"/lua/x/new.lua\")\n" })
expect("a folder, with files that aren't Lua, and its name", "lua/x/ lua/y/", {
	["lua/x/a.lua"] = "return {}\n", ["lua/x/deep/b.lua"] = "return require(\"x.a\")\n", ["lua/x/c.txt"] = "lua/x/ and lua/x/deep/\n",
}, { ["lua/y/a.lua"] = "return {}\n", ["lua/y/deep/b.lua"] = "return require(\"y.a\")\n", ["lua/y/c.txt"] = "lua/y/ and lua/y/deep/\n" })
expect("a file has precedence over its folder", "lua/x/ lua/y/\nlua/x/a.lua lua/z/a.lua", {
	["lua/x/a.lua"] = "return {}\n", ["lua/x/b.lua"] = "return require(\"x.a\") -- lua/x/\n",
}, { ["lua/z/a.lua"] = "return {}\n", ["lua/y/b.lua"] = "return require(\"z.a\") -- lua/x/\n" })
expect("two files exchange their names", "lua/a.lua lua/b.lua\nlua/b.lua lua/a.lua", {
	["lua/a.lua"] = "return require(\"b\")\n", ["lua/b.lua"] = "return {}\n",
}, { ["lua/b.lua"] = "return require(\"a\")\n", ["lua/a.lua"] = "return {}\n" })
expect("a name without its folder is unclear", "lua/x/old.lua lua/x/new.lua", {
	["lua/x/old.lua"] = "return {}\n", ["lua/y/user.lua"] = "-- old.lua\nreturn {}\n",
}, { ["lua/x/new.lua"] = "return {}\n", ["lua/y/user.lua"] = "-- old.lua\nreturn {}\n", unclear = "old.lua" })
expect("a name that is taken, also in another case", "lua/a.lua lua/B.lua", { ["lua/a.lua"] = "return {}\n", ["lua/b.lua"] = "return {}\n" },
	{ errors = "lua/a.lua and lua/b.lua would both be lua/b.lua" })
expect("a file that doesn't exist", "lua/c.lua lua/d.lua", { ["lua/a.lua"] = "return {}\n" }, { errors = "line 1: no such file: lua/c.lua" })

outside.print(("file_moves: %d tests, %d failures"):format(tests, failures))
return failures == 0
