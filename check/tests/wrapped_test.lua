-- wrapped_test.lua <seed> <programs>: random programs with each instance wrapped as it is made. All that pass have to do
-- the same in LuaJIT and in the interpreter of the core, and the same as without wrappers, which here only hand on.
local outside = ...
local both = require("tests.both")(outside)
local programs = require("tests.programs")

local seed, count = tonumber(outside.arguments[1]), tonumber(outside.arguments[2])
local CARETAKER = "caretaker(%s, function(name, call, ...) local shown = texts(...) return call(...) end)"
local MEMBRANE = "membrane(%s, function(_, name, call, ...) return call(...) end)"
local WAYS = { MEMBRANE, CARETAKER:format(MEMBRANE), CARETAKER:format(CARETAKER), MEMBRANE:format(MEMBRANE) }

-- The results that aren't objects, as text.
local function shown(outcome)
	local texts = { outcome.failed and "failed" or "" }
	for index, result in ipairs(outcome.results or {}) do
		texts[index + 1] = type(result) == "table" and "?" or tostring(result)
	end
	return table.concat(texts, " | ")
end

local wrapped, refused, compared, failures = 0, 0, 0, 0
local function fail(number, message)
	failures = failures + 1
	outside.print("FAIL seed " .. number .. ": " .. message)
end
for number = seed, seed + count - 1 do
	local sources = programs(outside.random(number))(0)
	local without = both(sources)
	local places, changed = 0, {}
	for name, source in pairs(sources) do
		local times
		changed[name], times = source:gsub("setmetatable%b()", function(made)
			return WAYS[number % #WAYS + 1]:format(made)
		end)
		places = places + times
	end
	if places > 0 and without.passed and not without.difference then
		wrapped = wrapped + 1
		local outcome = both(changed)
		if not outcome.passed then
			refused = refused + 1
			if outcome.core or outcome.broken or outcome.crash then
				fail(number, outcome.text or outcome.broken or outcome.crash)
			end
		elseif outcome.difference then
			fail(number, outcome.difference .. (outcome.crash and ": " .. outcome.crash or ""))
		elseif not outcome.skipped then
			compared = compared + 1
			if shown(without) ~= shown(outcome) then
				fail(number, "without wrappers " .. shown(without) .. ", with them " .. shown(outcome))
			end
		end
	end
end
outside.print(("%d random programs with wrapped instances, %d refused, %d compared, %d failures"):format(wrapped, refused,
	compared, failures))
return failures == 0
