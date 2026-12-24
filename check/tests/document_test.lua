-- document_test.lua: checks each program in the examples of docs/types.md. Under "Passes" there are no errors, and under
-- "Refused" exactly what the document shows is printed. A program there has the name that its error begins with.
local outside = ...
local checker = require("names")
local provided = require("tests.provided")(outside)
local repository = require("repository")
local source_file = require("source_file")
local typecheck = require("typecheck")

local config = setmetatable({ provided = provided }, { __index = repository })

local function printed(path, source)
	local check = typecheck(checker(config, provided, { path }), function()
		return source
	end)
	local _, errors = check(path)
	return source_file.show_all(errors, function()
		return source
	end)
end

local document = outside.read(outside.directory .. "/../docs/types.md")
local examples = document:match("\n## 12%. Examples\n(.-)\n## ")
local passes, refused = examples:match("\n### Passes\n(.-)\n### Refused\n(.*)")

local programs, failures = 0, 0
local function expect(path, source, wanted)
	programs = programs + 1
	local found = printed(path, source)
	if found ~= wanted then
		failures = failures + 1
		outside.print(("FAIL %s: expected\n%s\nbut this is printed:\n%s"):format(path, wanted, found))
	end
end
for source in passes:gmatch("```lua\n(.-)```\n") do
	expect("passes.lua", source, "")
end
local shown = 0
for source, wanted in refused:gmatch("```lua\n(.-)```\n```\n(.-)\n```") do
	local path = wanted:match("^([%w_]+%.lua):")
	if path then
		expect(path, source, wanted)
	end
	shown = shown + 1
end
outside.print(("%d examples of the document, %d failures"):format(programs, failures))
-- All but the one that fails at runtime.
return failures == 0 and programs > shown and select(2, refused:gsub("```lua\n", "")) == shown
