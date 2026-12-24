-- try.lua <file>...: checks programs, runs them in LuaJIT and in the interpreter of the core, and prints what came out
local outside = ...
local both = require("tests.both")(outside)
local good = true
for _, path in ipairs(outside.arguments) do
	local outcome = both({ main = outside.read(path) })
	good = good and not outcome.difference
	outside.print(path .. ": " .. (outcome.difference and "DISAGREE: " .. outcome.difference .. (outcome.crash and " ("
		.. outcome.crash .. ")" or "") or outcome.passed and "passes" .. (outcome.failed and ", fails with: " .. outcome.failed
		or outcome.skipped and ", not compared: " .. outcome.skipped or "")
		or "refused at " .. outcome.text .. (outcome.core and " (by the core)" or "")))
end
return good
