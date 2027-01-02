-- random_test.lua <seed> <programs> [shrink]: the random programs of lua/annotated_lua/tests/programs.lua,
-- each with functions of circles.lua. One that is accepted may not
-- use a value as the wrong kind when it runs, and one with a planted fault may not be accepted. shrink: prints the
-- smallest program found for each failure; missed: prints the planted faults that are accepted; refused: the errors in
-- programs that were made without a mistake
local outside = ...
local run = require("annotated_lua.tests.runner")(outside)
local move = require("annotated_lua.tests.at_the_top")(outside)
local programs = require("annotated_lua.tests.programs")
local circles = require("annotated_lua.tests.circles")
local shrink = require("annotated_lua.tests.shrink")
local written = require("annotated_lua.tests.written")

-- Faults that can be right where they stand: what they use was just assigned or tested there, isn't changed after all, or
-- an argument too many goes to a value, which does no harm. If one is wrong, it shows when it runs. Any other has to be
-- refused wherever it is reached.
local CAN_BE_RIGHT = {}
for _, feature in ipairs({ "field", "index", "match", "pcall" }) do
	for _, use in ipairs({ "", ", in arithmetic", ", tested before", ", with a method", ", called", ", captured",
		", assigned after the test", ", assigned later in a loop", ", used where the test fails", ", after `or` in a test" }) do
		CAN_BE_RIGHT[feature .. use] = true
	end
end
for _, feature in ipairs({ "a value of two types", "a value after a computed key", "a constant after a computed key",
	"a call without results as a value", "a method as a value", "no such field", "a tag assigned", "a case left out",
	"a Boolean in arithmetic", "a String in arithmetic", "a function compared", "false where it can arrive",
	"the second capture", "nil as a key", "an argument too many" }) do
	CAN_BE_RIGHT[feature] = true
end

local function print_sources(sources)
	local names = {}
	for name in pairs(sources) do names[#names + 1] = name end
	table.sort(names)
	for _, name in ipairs(names) do outside.print("-- " .. name .. "\n" .. sources[name]) end
end

local WILDNESS = { 0, 0, 0.003, 0.01, 0.03 }
local seed, count = tonumber(outside.arguments[1]), tonumber(outside.arguments[2])
local accepted, unwritten, failures, planted, missed, reasons = 0, 0, 0, 0, {}, {}
for number = seed, seed + count - 1 do
	local generate = programs(outside.random(number))
	local wildness = WILDNESS[number % #WILDNESS + 1]
	local sources, _, faults = generate(wildness, true)
	-- Functions that use each other are never in those programs.
	local names = 0
	local function name(prefix)
		names = names + 1
		return prefix .. "_circle" .. names
	end
	local source, calls = circles(outside.random(number), name)
	local of_numbers, _, wrong = circles(outside.random(number), name, true)
	local call = calls[#calls]
	sources.main = source .. "\nlocal _ = " .. call:format("1") .. " + 1\nlocal _ = " .. call:format("'a'") .. ":upper()\n"
		.. "--circle\ndo\n--numbers\n" .. of_numbers .. "\nend\n" .. sources.main
	for name, one in pairs(sources) do
		sources[name] = move(one)
	end
	if faults then
		faults[#faults + 1] = { name = "main", marker = "--circle\n", feature = "circle", text = "local _ = " .. call:format("'a'")
			.. " + 1\n" }
		faults[#faults + 1] = wrong and { name = "main", marker = "--numbers\n", feature = "inside a circle", text = wrong
			.. "\nend\ndo\n" } or nil
	end
	local outcome = run(sources)
	if outcome.broken or #outcome.errors == 0 and outcome.crash then
		failures = failures + 1
		outside.print(("FAIL %d: %s"):format(number, outcome.broken or outcome.crash))
		print_sources(sources)
		if outside.arguments[3] == "shrink" then
			for name, source in pairs(shrink(sources, function(tried)
				local again = run(tried)
				return (again.broken ~= nil) == (outcome.broken ~= nil) and #again.errors == 0 and again.crash ~= nil
					or outcome.broken and again.broken ~= nil
			end)) do
				outside.print("---- " .. name .. "\n" .. source)
			end
		end
	elseif #outcome.errors == 0 then
		accepted = accepted + 1
		-- The same without some of the types, and without all.
		for _, share in ipairs({ 0.5, 1 }) do
			local random, left_out = outside.random(number), {}
			for _, one in ipairs(written.find(sources)) do
				left_out[#left_out + 1] = random() < share and one or nil
			end
			local fewer = written.without(sources, left_out)
			local result = run(fewer)
			unwritten = unwritten + (#result.errors == 0 and 1 or 0)
			if result.broken or #result.errors == 0 and result.crash then
				failures = failures + 1
				outside.print(("FAIL %d without types: %s"):format(number, result.broken or result.crash))
				print_sources(fewer)
				if outside.arguments[3] == "shrink" then
					for name, source in pairs(shrink(fewer, function(tried)
						local again = run(tried)
						return result.broken and again.broken ~= nil
							or not again.broken and #again.errors == 0 and again.crash ~= nil
					end)) do
						outside.print("---- " .. name .. "\n" .. source)
					end
				end
			end
		end
		for _, fault in ipairs(faults or {}) do
			planted = planted + 1
			local source, changed = sources[fault.name], {}
			for name, text in pairs(sources) do
				changed[name] = text
			end
			local from, to = source:find(fault.marker, 1, true)
			local function run_with(text)
				changed[fault.name] = source:sub(1, from - 1) .. text .. source:sub(to + 1)
				return run(changed)
			end
			local result = run_with(fault.text)
			if #result.errors == 0 then
				local name = fault.feature .. (result.crash and ", CRASH" or "")
				local is_failure = result.crash
					or not CAN_BE_RIGHT[fault.feature] and run_with("local _ = nil + 1").crash ~= nil
				failures = failures + (is_failure and 1 or 0)
				missed[name] = (missed[name] or 0) + 1
				if is_failure or outside.arguments[3] == "missed" then
					outside.print("== " .. name .. ": " .. number .. " " .. fault.name .. ": " .. fault.text .. "  " .. (result.crash or ""))
					if is_failure then print_sources(changed) end
				end
			end
		end
	elseif wildness == 0 then
		local message = outcome.errors[1].message:gsub("'[^']*'", "X")
		reasons[message] = (reasons[message] or 0) + 1
		if outside.arguments[3] == "refused" then
			outside.print(number .. "\n" .. outcome.text)
		end
	end
end
outside.print(("%d programs, %d accepted, of these %d of %d with fewer types, %d failures, %d planted faults"):format(count,
	accepted, unwritten, accepted * 2, failures, planted))
for _, one in ipairs({ { "missed", missed }, { "refused without a reason to", reasons } }) do
	local list = {}
	for name, times in pairs(one[2]) do
		list[#list + 1] = ("%5d %s: %s"):format(times, one[1], name)
	end
	table.sort(list, function(a, b) return a > b end)
	for index = 1, math.min(#list, 25) do
		outside.print(list[index])
	end
end
return failures == 0
