-- attack_test.lua [name]: the programs of attacks.lua. Those that are accepted also run.
local outside = ...
local run = require("tests.runner")(outside)

local failures, holes, cases = 0, 0, require("tests.attacks")
for _, case in ipairs(cases) do
	local name, wanted, source = case[1], case[2], case[3]
	local outcome = run({ main = source })
	local found = outcome.broken or (#outcome.errors > 0 and "refused" or outcome.crash and "hole" or "passes")
	holes = holes + (found == "hole" and 1 or 0)
	if found ~= wanted or outside.arguments[1] == name then
		failures = failures + 1
		outside.print(("%s: expected %s, but %s %s\n%s"):format(name, wanted, found, outcome.crash or outcome.failed or "",
			outcome.text or ""))
	end
end
outside.print(("%d programs, %d failures, %d known holes"):format(#cases, failures, holes))
return failures == 0
