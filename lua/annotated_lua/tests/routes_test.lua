-- routes_test.lua <seed> <programs> [show]: the programs of routes.lua. show: prints the ones with another outcome
local outside = ...
local run = require("annotated_lua.tests.runner")(outside)
local routes = require("annotated_lua.tests.routes")

local seed, count = tonumber(outside.arguments[1]), tonumber(outside.arguments[2])
local lost, refused, failures, by_step = 0, 0, 0, {}
local shown_program_count = 0
local function show(title, number, sources, outcome)
	shown_program_count = shown_program_count + 1
	if outside.arguments[3] == "show" or shown_program_count <= 5 then
		outside.print("== " .. title .. " " .. number .. ": " .. (outcome.broken or outcome.crash or outcome.text or ""))
		for name, source in pairs(sources) do
			outside.print("-- " .. name .. "\n" .. source)
		end
	end
end
for number = seed, seed + count - 1 do
	local right, wrong, steps = routes(outside.random(number))
	local outcome = run(right)
	if outcome.broken or #outcome.errors == 0 and (outcome.crash or outcome.failed) then
		failures = failures + 1
		show("FAIL", number, right, outcome)
	elseif #outcome.errors > 0 then
		refused = refused + 1
		show("refused", number, right, outcome)
		for _, step in ipairs(steps) do
			by_step[step] = (by_step[step] or 0) + 1
		end
	end
	outcome = run(wrong)
	if outcome.broken or #outcome.errors == 0 then
		lost = lost + 1
		show("LOST", number, wrong, outcome)
	end
end
outside.print(("%d programs: %d wrong ones accepted, %d right ones refused, %d failures"):format(count, lost, refused, failures))
return lost + refused + failures == 0
