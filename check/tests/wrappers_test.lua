-- wrappers_test.lua [write]: the programs of wrapper_cases.lua. Each has to do the same in LuaJIT and in the interpreter
-- of the core, and to give what is written there, or that as its first error. A line `-- file: name` starts a file.
-- write: prints what they give now
local outside = ...
local both = require("tests.both")(outside)
local cases = require("tests.wrapper_cases")

local function shown(outcome)
	if #outcome.errors > 0 then
		return "error: " .. outcome.errors[1].message
	elseif outcome.broken or outcome.failed then
		return "broken: " .. (outcome.broken or outcome.failed)
	end
	local texts = {}
	for index, result in ipairs(outcome.results or {}) do
		texts[index] = type(result) == "table" and (result.some ~= nil and tostring(result.some) or "nil") or tostring(result)
	end
	return table.concat(texts, " | ")
end

local failures = 0
for _, case in ipairs(cases) do
	local files = { main = case.source }
	local name
	for line in case.source:gmatch("[^\n]*\n") do
		local starts = line:match("^%-%- file: (%w+)\n")
		if starts then
			name, files[starts] = starts, ""
		elseif name then
			files[name] = files[name] .. line
		end
	end
	local outcome = both(files)
	local text = shown(outcome)
	-- LuaJIT puts the place before the text of an error, and the interpreter doesn't.
	local difference = not case.has_error_text and outcome.difference
	if outside.arguments[1] == "write" then
		outside.print(case.name .. "\t" .. text)
	elseif text ~= case.expected or difference then
		failures = failures + 1
		outside.print("FAIL " .. case.name .. ": " .. text .. "\n  expected " .. case.expected
			.. (difference and "\n  " .. difference or ""))
	end
end
outside.print(("%d programs with wrappers, %d failures"):format(#cases, failures))
return failures == 0
