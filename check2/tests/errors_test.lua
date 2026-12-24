-- errors_test.lua: prints the errors for the examples of docs/types.md, section 12, whose first line differs from the
-- one there, and fails if one under "Passes" is refused.
local outside = ...
local run = require("tests.runner")(outside)

local examples = outside.read("docs/types.md"):match("\n## 12%. Examples\n(.-)\n## ")
local passes, refused = examples:match("\n### Passes\n(.-)\n### Refused\n(.*)")
local failures, same, others = 0, 0, 0
for source in passes:gmatch("```lua\n(.-)```\n") do
	local outcome = run({ main = source }, true)
	-- The document lets `longest(songs)` go without a type; since then a parameter known only by its fields is refused.
	local is_known = outcome.text and outcome.text:find("^[^\n]*what is in 'songs' needs a type") and #outcome.errors == 1
	if outcome.broken or #outcome.errors > 0 and not is_known then
		failures = failures + 1
		outside.print("FAIL: refused\n" .. (outcome.broken or outcome.text) .. "\n")
	end
end
for source, wanted in refused:gmatch("```lua\n(.-)```\n```\n(.-)\n```") do
	if wanted:find("^[%w_]+%.lua:") then
		local outcome = run({ main = source }, true)
		local first = wanted:match("^[^\n]*"):gsub("^[%w_]+%.lua", "main.lua")
		if outcome.text and outcome.text:match("^[^\n]*") == first then
			same = same + 1
		else
			others = others + 1
			outside.print("there: " .. first .. "\n" .. (outcome.broken or outcome.text ~= "" and outcome.text or "accepted") .. "\n")
		end
	end
end
outside.print(("%d failures, %d first lines as in the document, %d different"):format(failures, same, others))
return failures == 0
