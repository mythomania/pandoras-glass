-- variants_test.lua <seed> <count> [shrink]: programs of attacks.lua and known.lua with random changes, see variants.lua.
-- What is accepted may not use a wrong value when it runs. shrink: prints the smallest program found for each failure
local outside = ...
local run = require("annotated_lua.tests.runner")(outside)
local shrink = require("annotated_lua.tests.shrink")

local seed, count = tonumber(outside.arguments[1]), tonumber(outside.arguments[2])
local next_variant = require("annotated_lua.tests.variants")(outside.random(seed))

local tried, accepted, failures = 0, 0, 0
for number = 1, count do
	local source = next_variant()
	if source then
		tried = tried + 1
		local outcome = run({ main = source })
		accepted = accepted + (#outcome.errors == 0 and 1 or 0)
		if outcome.broken or #outcome.errors == 0 and outcome.crash then
			failures = failures + 1
			if outside.arguments[3] == "shrink" then
				source = shrink({ main = source }, function(tries)
					local again = run(tries)
					return outcome.broken and again.broken ~= nil or not again.broken and #again.errors == 0 and again.crash ~= nil
				end).main
			end
			outside.print(("FAIL seed %d, variant %d: %s\n%s"):format(seed, number, outcome.broken or outcome.crash, source))
		end
	end
end
outside.print(("%d variants, %d accepted, %d failures"):format(tried, accepted, failures))
return failures == 0
