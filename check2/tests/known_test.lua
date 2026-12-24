-- known_test.lua [name]: the programs of check/tests/type_cases.lua. Prints each that has another outcome than the old
-- checker gives it, and those that pass and then use a value as the wrong kind, which is the only failure.
local outside = ...
local run = require("tests.runner")(outside)
local wanted_name = outside.arguments[1]

local counts, failures = { same = 0, accepted = 0, refused = 0 }, 0
for _, case in ipairs(require("tests.type_cases")) do
	local name, wanted = case[1], case[2]
	if not wanted_name or name == wanted_name then
		local sources = { main = case[3] }
		for file, source in pairs(case[4] or {}) do
			sources[file] = source
		end
		local outcome = run(sources)
		local passes, passed = #outcome.errors == 0, wanted:find("^passes") or wanted:find("^fails")
		if outcome.broken or passes and outcome.crash then
			failures = failures + 1
			outside.print("FAIL " .. name .. ": " .. (outcome.broken or "accepted, but: " .. outcome.crash))
		elseif passes and not passed then
			counts.accepted = counts.accepted + 1
			outside.print("now accepted: " .. name .. "  (" .. wanted .. ")")
		elseif passed and not passes then
			counts.refused = counts.refused + 1
			outside.print("now refused: " .. name)
		else
			counts.same = counts.same + 1
		end
		if (wanted_name or outside.arguments[2]) or passed and not passes then
			outside.print(outcome.text or "")
		end
	end
end
outside.print(("%d as before, %d now accepted, %d now refused, %d failures"):format(counts.same, counts.accepted,
	counts.refused, failures))
return failures == 0
