-- to_js.lua <file>...: prints files, and all that they require, as JavaScript for a page. docs/javascript.md says how it
-- looks. The standard input lists all files of the repository, each followed by a zero byte. All paths are from its root,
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
local outputs, problems, needed_by = compile({
	paths = outside.arguments, known = known, replaced = replaced, repository = repository, read = read,
	new_check = function(on_checked) return checker(repository, outside.names, known, read, on_checked) end,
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
for _, one in ipairs(outputs) do
	outside.print("=== " .. one.name)
	outside.print((one.text:gsub("\n$", "")))
end
return true
