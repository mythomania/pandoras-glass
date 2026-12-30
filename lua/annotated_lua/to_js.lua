-- to_js.lua [--page] [--check] [handed=<file>:<type>] [entry=<file>:<function>] <file>...: puts out files, and all that they need, as JavaScript for a page.
-- --page: adds the Lua modules that the JavaScript in page/ imports. --check: only reports errors, and adds the *_codec.lua modules. handed: the
-- type of what the page is handed; then there is also handed.js for it, and "../handed.lua" for the line's other side.
-- entry: a function that a program of others calls; then there is entry.js, which imports what it uses (javascript/entry.lua).
-- docs/javascript.md says how it looks. The standard input lists all files of the repository, each followed by a zero byte. All paths are from its root,
-- which is the current directory. For a Lua file that has a .js of the same path in page/, that one is used, and held to the Lua file (javascript/stands_in.lua).
-- Each goes to output(path, text, key), which starting.lua says. fact?(path, name, make): as compile.lua wants it, from one that remembers; without it,
-- everything is made of the sources anew. may_differ?(): told when the compiler itself fails, so that nobody takes that for what follows from the sources.
local outside = ...
local checker = require("annotated_lua.checker")
local compile = require("annotated_lua.javascript.compile")
local show_all = require("annotated_lua.errors").show_all

local known, sources, replaced, page_files = {}, {}, {}, {}
for path in outside.input():gmatch("[^%z]+") do
	if path:find("%.lua$") then
		known[#known + 1] = path
	elseif path:find("^page/.*%.js$") then
		page_files[#page_files + 1] = path
		replaced["lua/" .. path:match("^page/(.*)%.js$") .. ".lua"] = path
	end
end
local function read(path)
	sources[path] = sources[path] or outside.read(path)
	return sources[path]
end
local repository = require("pdog.conventions")
local paths, handed, entry = {}, nil, nil
local is_page, is_check = false, false
for _, one in ipairs(outside.arguments) do
	is_page, is_check = is_page or one == "--page", is_check or one == "--check"
	if one:sub(1, 2) == "--" then continue end
	local path, name = one:match("^handed=(.*):(.-)$")
	handed = path and { path = path, name = name } or handed
	local begins, called = one:match("^entry=(.*):(.-)$")
	entry = begins and { path = begins, name = called } or entry
	paths[#paths + 1] = not path and not begins and one or nil
end
if is_page then
	-- Resolves "." and ".." in a module path.
	local function resolved(path)
		local parts = {}
		for part in path:gmatch("[^/]+") do
			if part == ".." then table.remove(parts) elseif part ~= "." then parts[#parts + 1] = part end
		end
		return table.concat(parts, "/")
	end
	local is_added = {}
	local function add(path)
		if not is_added[path] and not replaced[path] then
			is_added[path], paths[#paths + 1] = true, path
		end
	end
	for _, path in ipairs(page_files) do
		for line in outside.read(path):gmatch("[^\n]+") do
			local name = line:match('^import .* from "(%..*)%.js";$') or line:match('^/%*%* @import .* from "(%..*)%.js" %*/$')
			if name then add("lua/" .. resolved(path:match("^page/(.-)[^/]*$") .. name) .. ".lua") end
		end
	end
	for _, path in ipairs(is_check and known or {}) do if path:find("^lua/[^/]+/[^/]+_codec%.lua$") then add(path) end end
end
local outputs, problems, needed_by, module = compile({
	paths = paths, handed = handed, entry = entry, known = known, replaced = replaced, repository = repository, read = read,
	fact = outside.fact or function(path, _, make) return make(read(path)) end,
	store = outside.cache(), new_check = function() return checker(repository, outside.names, known, read, true) end,
})
if #problems > 0 then
	if is_check then outside.print(("page: %d errors in the modules that a web page uses (docs/javascript.md)"):format(#problems)) end
	outside.print_error(show_all(problems, read))
	local is_told = {}
	for _, problem in ipairs(problems) do
		if problem.is_of_compiler and outside.may_differ then outside.may_differ() end
		local path = problem.file
		while needed_by[path] and not is_told[path] do
			is_told[path] = true
			outside.print_error(path .. " is needed by " .. needed_by[path])
			path = needed_by[path]
		end
	end
	return false
end
if is_check then
	outside.print(("page: %d modules compiled to JavaScript, 0 errors"):format(#outputs))
	return true
end
if module then
	-- It's checked like what somebody writes: a mistake here is one of handed.lua.
	-- Beside its types, as it requires what those can.
	local MODULE = handed.path:match("^%w+/") .. "handed.lua"
	sources[MODULE] = module
	known[#known + 1] = MODULE
	local check = checker(repository, outside.names, known, read)
	check(MODULE)
	if #check.errors() > 0 then
		outside.print_error(show_all(check.errors(), read))
		return false
	end
	outside.output("../handed.lua", module)
end
for _, one in ipairs(outputs) do
	outside.output(one.name, one.text, one.key)
end
return true
