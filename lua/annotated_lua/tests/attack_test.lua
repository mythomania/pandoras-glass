-- attack_test.lua [fill]: the programs of attacks.lua. Those that are accepted also run. attacks.txt has the errors of the
-- others, see expected.lua.
local outside = ...
local run = require("annotated_lua.tests.runner")(outside)
local check = require("annotated_lua.tests.expected")(outside, "attacks.txt")

local failures, holes, cases = 0, 0, require("annotated_lua.tests.attacks")
for _, case in ipairs(cases) do
	local name, wanted, sources = case[1], case[2], type(case[3]) == "table" and case[3] or { main = case[3] }
	local outcome = run(sources)
	local found = outcome.broken or (#outcome.errors > 0 and "refused" or outcome.crash and "hole" or "passes")
	local is_expected, errors = check(name, outcome, sources)
	holes = holes + (found == "hole" and 1 or 0)
	if found ~= wanted or not is_expected then
		failures = failures + 1
		outside.print(("%s: expected %s%s\nbut %s %s\n%s"):format(name, wanted, errors, found,
			outcome.crash or outcome.failed or "", outcome.text or ""))
	end
end
if outside.arguments[1] ~= "fill" then
	outside.print(("%d programs, %d failures, %d known holes"):format(#cases, failures, holes))
end
return failures == 0
