-- What holds for every impl of lua/running/running_program.lua: used by tests/running_test.lua, and by tests/vm/running_test.lua for those that need a computer of their own.
--
-- An impl gives { programs, find(list) -> the one that the test made, which is busy until it ends, stubborn: whether it ignores being asked to end; progress(): a number that grows while it
--   runs, or nil: then what it measures is asked }
local surroundings = require("surroundings")

local CHECKS = {}

local function the_one(world, own)
	return surroundings.wait(world, function() return own.find(world.value(own.programs.list)) end)
end
local function state(world, one) return world.value(one.find_state) end
local function progress(world, own, one) return own.progress and own.progress() or world.value(one.measure).processor_seconds end
local function until_it_runs(world, own, one)
	local before = progress(world, own, one)
	surroundings.wait(world, function() return progress(world, own, one) > before end)
end

function CHECKS.what_runs(world, own, eq)
	local one = the_one(world, own)
	eq(state(world, one), "running")
	eq(one.is_same_as(the_one(world, own)), true)
	local use = world.value(one.measure)
	assert(use.memory_bytes > 0, use.memory_bytes)
	until_it_runs(world, own, one)
	if one.started_at_unix_seconds then assert(math.abs(one.started_at_unix_seconds - world.tools.unix_time()) < 600, one.started_at_unix_seconds) end
end

function CHECKS.pausing(world, own, eq)
	local one = the_one(world, own)
	until_it_runs(world, own, one)
	world.value(one.pausing.pause)
	eq(state(world, one), "paused")
	world.value(one.pausing.pause)
	eq(state(world, the_one(world, own)), "paused")
	local before, last = progress(world, own, one), world.tools.now_ms() + 300
	world.run(function() return world.tools.now_ms() > last end)
	eq(progress(world, own, one), before)
	world.value(one.pausing.go_on)
	eq(state(world, one), "running")
	world.value(one.pausing.go_on)
	until_it_runs(world, own, one)
end

function CHECKS.asking_one_that_is_paused_to_end(world, own, eq)
	local one = the_one(world, own)
	world.value(one.pausing.pause)
	if own.stubborn then
		local result
		local running = one.ask_to_end(function(told) result = told end)
		surroundings.wait(world, function() return state(world, one) == "running" end)
		eq(result, nil)
		running.stop()
		world.run(function() return result end)
		eq(result.is, "unclear")
		return
	end
	world.value(one.ask_to_end)
	eq(state(world, one), "ended")
	world.value(one.ask_to_end)
	eq(world.ask(one.pausing.pause).is, "failed")
	eq(world.ask(one.measure).is, "failed")
	eq(own.find(world.value(own.programs.list)), nil)
end

function CHECKS.ending_now(world, own, eq)
	local one = the_one(world, own)
	world.value(one.end_now)
	eq(state(world, one), "ended")
	world.value(one.end_now)
	eq(own.find(world.value(own.programs.list)), nil)
end

return CHECKS
