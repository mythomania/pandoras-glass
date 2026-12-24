-- check.lua: checks the codebase whose files are read from the standard input: paths from the root of the repository,
-- which is the current directory, each with a zero byte after it. Prints the errors.
local outside = ...
local checker = require("names")
local repository = require("repository")
local source_file = require("source_file")
local syntax = require("syntax")

local files = {}
for path in outside.input():gmatch("[^%z]+") do
	files[#files + 1] = path
end
local check = checker(repository, outside.names, files)

local failures = 0
for _, path in ipairs(files) do
	local source = outside.read(path)
	-- related?: the byte of something else that the message is about, which `role` tells
	local function report(problem, role, related)
		failures = failures + 1
		related = related and " (" .. role .. " at " .. source_file.place(source, related) .. ")" or ""
		outside.print_error(path .. ":" .. source_file.place(source, problem.from) .. ": " .. problem.message .. related)
	end
	local chunk, problem = syntax.parse(source)
	if chunk then
		local _, errors = check(path, chunk)
		for _, found in ipairs(errors) do
			report(found, "declared", found.declared)
		end
	else
		report(problem, "opened", problem.opener)
	end
end
outside.print(("%d files, %d errors"):format(#files, failures))
return failures == 0 and #files > 0
