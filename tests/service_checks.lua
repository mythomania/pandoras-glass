-- What holds for every impl of lua/schedules/service.lua: for tests/schedules_test.lua and tests/vm/schedules_test.lua.
--
-- An impl gives { services, good: the name of one that runs until it's stopped, bad: of one that always ends at once and is started again, broken: of one that can't be started, or nil, counts: whether somebody counts how often one ended }
local surroundings = require("surroundings")

local CHECKS = {}

local function called(world, own, name)
	for _, one in ipairs(world.value(own.services.list)) do if one.name == name then return one end end
	error("there is no " .. name)
end
local function until_it_is(world, service, now) return surroundings.wait(world, function()
	local state = world.value(service.find_state)
	return state.is_now == now and state
end) end

function CHECKS.starting_and_stopping(world, own, eq)
	local good = called(world, own, own.good)
	world.value(good.stop)
	eq(world.value(good.find_state).is_now, "stopped")
	world.value(good.stop)
	world.value(good.start)
	local state = world.value(good.find_state)
	eq(state.is_now, "running")
	assert(math.abs(state.since_unix_seconds - world.tools.unix_time()) < 100, state.since_unix_seconds)
	world.value(good.start)
	world.value(good.restart)
	eq(world.value(good.find_state).is_now, "running")
	world.value(good.stop)
	world.value(good.restart)
	eq(world.value(good.find_state).is_now, "running")
end

function CHECKS.one_that_ends_all_the_time(world, own, eq)
	local bad = called(world, own, own.bad)
	bad.start(function() end)
	surroundings.wait(world, function()
		local state = world.value(bad.find_state)
		if state.failures.is == "nobody counts" then return state.is_now == "waits to try again" and state.why end
		return state.failures.count > 2 and state.why
	end)
	-- Whoever looks when it runs has to see, too, whether anybody would know.
	eq(world.value(bad.find_state).failures.is, own.counts and "counted" or "nobody counts")
	world.value(bad.stop)
	until_it_is(world, bad, "stopped")
end

function CHECKS.one_that_cannot_be_started(world, own, eq)
	if not own.broken then return end
	local broken = called(world, own, own.broken)
	local result = world.ask(broken.start)
	eq(result.is, "failed")
	assert(#result.why > 0)
	local state = world.value(broken.find_state)
	eq(state.is_now, "failed")
	eq(state.failures.count, 1)
	assert(state.why)
end

function CHECKS.following_a_service(world, own, eq)
	local good = called(world, own, own.good)
	world.value(good.stop)
	if not good.follow then return end
	local heard = {}
	local running = good.follow({ started = function(gap) heard[#heard + 1] = "started " .. tostring(gap.can_have_missed_some) end, heard = function(state) heard[#heard + 1] = state.is_now end, interrupted = function(why) heard[#heard + 1] = "interrupted " .. why end })
	world.run(function() return heard[2] end)
	eq(heard[1] .. " " .. heard[2], "started false stopped")
	world.value(good.start)
	world.run(function() return heard[#heard] == "running" end, function() return table.concat(heard, ", ") end)
	world.value(good.stop)
	world.run(function() return heard[#heard] == "stopped" end, function() return table.concat(heard, ", ") end)
	running.stop()
end

function CHECKS.at_the_start_of_the_computer(world, own, eq)
	local good = called(world, own, own.good)
	local at_start = assert(good.at_start)
	eq(world.value(at_start.find_whether), false)
	world.value(function(told) return at_start.change(true, told) end)
	eq(world.value(at_start.find_whether), true)
	world.value(function(told) return at_start.change(false, told) end)
	eq(world.value(at_start.find_whether), false)
end

return CHECKS
