-- fault_test.lua <seed> <programs> [all]: puts one statement that is wrong into random programs that pass. All have to be
-- refused, by the translation and not only by the core. all: also prints what each kind was refused with
local outside = ...
local both = require("tests.both")(outside)
local generics = require("tests.generics")
local programs = require("tests.programs")

local seed, count = tonumber(outside.arguments[1]), tonumber(outside.arguments[2])
local tried, failures, by_core, kinds, kind_count, reasons = 0, 0, 0, {}, 0, {}
for number = seed, seed + count - 1 do
	local random = outside.random(number)
	local sources, _, faults = programs(random)(0, true)
	if #faults > 0 and both(sources, generics).passed then
		for _ = 1, 3 do
			local fault = faults[random(#faults)]
			local function with(text)
				local changed = {}
				for name, source in pairs(sources) do
					changed[name] = source
				end
				local from, to = changed[fault.name]:find(fault.marker, 1, true)
				changed[fault.name] = changed[fault.name]:sub(1, from - 1) .. text .. changed[fault.name]:sub(to + 1)
				return both(changed, generics)
			end
			local outcome = with(fault.text)
			-- Where a variable is `nil` whenever the code is reached, but a test asks for more, it has no type at all.
			if outcome.passed and fault.of and with(("local a, b = %s, %s --: is(a, Number) is(b, String)"):format(fault.of,
				fault.of)).passed then
				outcome = { passed = false, text = "no type" }
			end
			tried = tried + 1
			if not kinds[fault.feature] then
				kinds[fault.feature], kind_count = 0, kind_count + 1
			end
			kinds[fault.feature] = kinds[fault.feature] + 1
			by_core = by_core + (outcome.core and 1 or 0)
			local reason = fault.feature .. ": " .. (outcome.text or "passes"):gsub("^%d+:%d+: ", ""):gsub("%d+", "N")
			reasons[reason] = (reasons[reason] or 0) + 1

			if outcome.passed or outcome.core or outcome.broken then
				failures = failures + 1
				if failures <= 10 then
					outside.print("FAIL " .. number .. " (" .. fault.feature .. ", " .. fault.marker .. "): "
						.. (outcome.passed and "passes" or outcome.text) .. "\n" .. fault.text)
				end
			end
		end
	end
end
if outside.arguments[3] == "all" then
	local list = {}
	for reason, times in pairs(reasons) do
		list[#list + 1] = reason .. " (" .. times .. ")"
	end
	table.sort(list)
	outside.print(table.concat(list, "\n"))
end
outside.print(("%d programs with one of %d kinds of faults, %d failures, %d of them refused only by the core"):format(tried,
	kind_count, failures, by_core))
return failures == 0 and tried > 0
