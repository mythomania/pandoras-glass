-- run_test.lua <seed> <programs> [all | shrink]: random programs in LuaJIT and in the interpreter of the core. A
-- program is made from its own number, so `run_test.lua <number> 1` makes one of them again, and prints it. all: also
-- prints what is in them, and what was refused. shrink: prints the smallest program found with the same failure
local outside = ...
local both = require("tests.both")(outside)
local generics = require("tests.generics")
local programs = require("tests.programs")
local shrink = require("tests.shrink")

local seed, count = tonumber(outside.arguments[1]), tonumber(outside.arguments[2])
local WILDNESS = { 0, 0, 0.003, 0.01, 0.03 }

local passed, compared, failed, skipped, refused, failures = 0, 0, 0, {}, {}, 0
local features, examples = {}, {}
for number = seed, seed + count - 1 do
	local generate = programs(outside.random(number))
	local sources, used = generate(WILDNESS[number % #WILDNESS + 1])
	local outcome = both(sources, generics)
	if count == 1 then
		for name, source in pairs(sources) do
			outside.print("---- " .. name .. "\n" .. source)
		end
		outside.print(outcome.passed and "passes" or "refused at " .. tostring(outcome.text))
		for _, problem in ipairs(outcome.errors) do
			outside.print("  " .. problem.file .. ": " .. problem.message)
		end
	end
	if outcome.difference or outcome.core or outcome.broken then
		failures = failures + 1
		if outside.arguments[3] == "shrink" then
			local function kind(one)
				return one.crash and "crash" or one.core or one.broken and "broken" or one.difference
					and one.difference:gsub("[%d.]+", "")
			end
			local wanted = kind(outcome)
			for name, source in pairs(shrink(sources, function(tried)
				return kind(both(tried, generics)) == wanted
			end)) do
				outside.print("---- " .. number .. " " .. name .. "\n" .. source)
			end
		end
		if failures <= 20 then
			outside.print("FAIL " .. number .. ": " .. (outcome.crash and "CRASH: " .. outcome.crash
				or outcome.difference or outcome.core and "refused by the core: " .. outcome.core or outcome.broken))
		end
	end
	if outcome.passed then
		passed = passed + 1
		compared = compared + (outcome.skipped and 0 or 1)
		failed = failed + (outcome.failed and 1 or 0)
		if outcome.skipped then
			skipped[outcome.skipped] = (skipped[outcome.skipped] or 0) + 1
		else
			for feature in pairs(used) do
				features[feature] = (features[feature] or 0) + 1
			end
		end
	else
		local message = (outcome.text or ""):gsub("^%d+:%d+: ", ""):gsub("'.-'", "'_'"):gsub("%u%w*%(.*", "_"):gsub("%d+", "N")
		refused[message] = (refused[message] or 0) + 1
		examples[message] = examples[message] or number .. " at " .. (outcome.text or "")
	end
end

local function sorted(counts)
	local list = {}
	for name in pairs(counts) do
		list[#list + 1] = name
	end
	table.sort(list, function(a, b)
		return counts[a] > counts[b] or counts[a] == counts[b] and a < b
	end)
	for index, name in ipairs(list) do
		list[index] = counts[name] .. " " .. name
	end
	return list
end
outside.print(("%d programs, %d pass, %d compared, %d of those end with an error, %d failures"):format(count, passed, compared,
	failed, failures))
if outside.arguments[3] == "all" then
	outside.print("not compared: " .. table.concat(sorted(skipped), ", "))
	outside.print("in the compared ones: " .. table.concat(sorted(features), ", "))
	outside.print("refused:")
	for _, line in ipairs(sorted(refused)) do
		outside.print("  " .. line .. " (" .. examples[line:match("^%d+ (.*)$")] .. ")")
	end
end
return failures == 0
