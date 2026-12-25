-- to_js.lua [handed=<file>:<type>] <file>...: prints files, and all that they require, as JavaScript for a page. handed: the
-- type of what the page is handed; then there is also handed.js for it, and "../handed.lua" for the line's other side.
-- docs/javascript.md says how it looks. The standard input lists all files of the repository, each followed by a zero byte. All paths are from its root,
-- which is the current directory. For a Lua file that has a .js of the same path in page/, that one is used.
-- Before each output comes a line "=== <path>". page/build writes them to files.
local outside = ...
local checker = require("checker")
local compile = require("javascript.compile")
local show_all = require("errors").show_all

local known, sources, replaced = {}, {}, {}
for path in outside.input():gmatch("[^%z]+") do
	if path:find("%.lua$") then
		known[#known + 1] = path
	elseif path:find("^page/.*%.js$") then
		replaced["lua/" .. path:match("^page/(.*)%.js$") .. ".lua"] = true
	end
end
local function read(path)
	sources[path] = sources[path] or outside.read(path)
	return sources[path]
end
local repository = require("repository")
local paths, handed = {}, nil
for _, one in ipairs(outside.arguments) do
	local path, name = one:match("^handed=(.*):(.-)$")
	handed = path and { path = path, name = name } or handed
	paths[#paths + 1] = not path and one or nil
end
local outputs, problems, needed_by, module = compile({
	paths = paths, handed = handed, known = known, replaced = replaced, repository = repository, read = read,
	new_check = function() return checker(repository, outside.names, known, read, true) end,
})
if #problems > 0 then
	outside.print_error(show_all(problems, read))
	local is_told = {}
	for _, problem in ipairs(problems) do
		local path = problem.file
		while needed_by[path] and not is_told[path] do
			is_told[path] = true
			outside.print_error(path .. " is needed by " .. needed_by[path])
			path = needed_by[path]
		end
	end
	return false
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
	outside.print("=== ../handed.lua")
	outside.print((module:gsub("\n$", "")))
end
for _, one in ipairs(outputs) do
	outside.print("=== " .. one.name)
	outside.print((one.text:gsub("\n$", "")))
end
return true
