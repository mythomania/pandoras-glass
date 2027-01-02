-- tests/plant.lua [<count> | all | unnoticed] [<seed>]: plants that many mistakes in the checker, 60 without a count, one process for each, on at most a quarter
-- of the cores, and prints those that no test notices, which fails it. seed: which ones, 1 without it. Those in unnoticed.txt aren't planted, except with
-- "unnoticed", which plants only them: what it doesn't print then is noticed by now.
-- mistakes_test.lua <number> 1 find looks for a program that tells one from the right checker; with "files" after it, one of several files.
local outside = ...
local programs = outside.programs()
local wanted, seed = outside.arguments[1] or "60", outside.arguments[2] or "1"
local TEST, MOST_BYTES = "tests/mistakes_test.lua", 6000000 * 1024

local run_without_mistake_started_at = outside.unix_time()
programs.run_or_fail(programs.create_annotated_lua_command({ TEST, "0" }))
-- A mistake that no test notices takes as long as this run without one. The limit is well above that, as a timeout counts as noticed.
local PLANTED_MISTAKE_TIMEOUT_SECONDS = math.max(120, 4 * (outside.unix_time() - run_without_mistake_started_at))
local jobs = {}
-- A mistake can make it go on forever, with ever more memory: that is noticed, too.
for number in programs.run_or_fail(programs.create_annotated_lua_command({ TEST, "choose", wanted, seed }), { output = "text" }):gmatch("%d+") do
	jobs[#jobs + 1] = { command = programs.create_annotated_lua_command({ TEST, number }), options = { input = "", output = "text", stderr = "output", timeout_seconds = PLANTED_MISTAKE_TIMEOUT_SECONDS, max_memory_bytes = MOST_BYTES } }
end
if programs.limit_address_space then programs.limit_address_space(MOST_BYTES) end
local missed = {}
programs.run_all(jobs, math.floor((programs.count_available_processors() + 3) / 4), function(_, _, text)
	for line in text:gmatch("[^\n]+") do
		if line:find("^%d* lua/annotated_lua/") then missed[#missed + 1] = line end
	end
end)
table.sort(missed, function(a, b)
	local first, second = tonumber(a:match("^%d+")) or 0, tonumber(b:match("^%d+")) or 0
	if first ~= second then return first < second end
	return a < b
end)
for _, line in ipairs(missed) do outside.print(line) end
outside.print(("%d mistakes, %d not noticed"):format(#jobs, #missed))
return #missed == 0 or wanted == "unnoticed"
