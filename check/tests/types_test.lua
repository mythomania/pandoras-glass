-- types_test.lua: the programs of type_cases.lua, each with its outcome; what passes also runs in both ways.
local outside = ...
local both = require("tests.both")(outside)

local failures, cases = 0, require("tests.type_cases")
for _, case in ipairs(cases) do
	local name, wanted, sources = case[1], case[2], { main = case[3] }
	for file, source in pairs(case[4] or {}) do
		sources[file] = source
	end
	local outcome = both(sources)
	local found = outcome.difference and "disagreement: " .. outcome.difference
		or outcome.failed and "fails: " .. outcome.failed or outcome.passed and "passes"
	local good
	if outcome.passed or outcome.broken then
		good = found and found:find(wanted, 1, true) == 1
	else
		found = "refused"
		for _, problem in ipairs(outcome.errors) do
			found = found .. "\n  " .. problem.message
			good = good or problem.message:find(wanted:match("^refused: (.*)") or wanted:match("^one error: (.*)") or "\0",
				1, true) ~= nil
		end
		good = good and (#outcome.errors == 1 or wanted:find("^refused") ~= nil)
	end
	if not good then
		failures = failures + 1
		outside.print("FAIL " .. name .. ": expected " .. wanted .. "\n  " .. (found or outcome.text))
	end
end
outside.print(("%d programs with a known outcome, %d failures"):format(#cases, failures))
return failures == 0
