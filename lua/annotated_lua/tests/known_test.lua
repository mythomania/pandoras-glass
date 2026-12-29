-- known_test.lua [fill]: the programs of known.lua, each with its outcome; what is accepted also runs. known.txt has the
-- errors of the others, see expected.lua.
local outside = ...
local run = require("annotated_lua.tests.runner")(outside)
local check = require("annotated_lua.tests.expected")(outside, "known.txt")

local failures, cases = 0, require("annotated_lua.tests.known")
for _, case in ipairs(cases) do
	local name, wanted, sources = case[1], case[2], { main = case[3] }
	for file, source in pairs(case[4] or {}) do
		sources[file] = source
	end
	local outcome = run(sources)
	local found = outcome.broken or (#outcome.errors > 0 and (wanted == "one error" and #outcome.errors == 1 and wanted or "refused") or outcome.crash and "hole: " .. outcome.crash
		or outcome.failed and "fails: " .. outcome.failed or "passes")
	local is_expected, errors = check(name, outcome, sources)
	if not is_expected or found:sub(1, #wanted) ~= wanted and not (wanted:find("^fails: ") and found:find(wanted:sub(8), 1, true)) then
		failures = failures + 1
		outside.print(("%s: expected %s%s\nbut %s\n%s"):format(name, wanted, errors, found, outcome.text or ""))
	end
end
if outside.arguments[1] ~= "fill" then
	outside.print(("%d programs with a known outcome, %d failures"):format(#cases, failures))
end
return failures == 0
