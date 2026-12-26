-- What holds for every impl of lua/schedules/task.lua: for tests/schedules_test.lua and tests/vm/schedules_test.lua.
--
-- An impl gives { tasks, nightly: the name of one that runs each night at 3 in UTC, did_run(): whether that has run }
local surroundings = require("surroundings")

local CHECKS = {}

local function called(world, own, name)
	for _, one in ipairs(world.value(own.tasks.list)) do if one.name == name then return one end end
	error("there is no " .. name)
end

function CHECKS.when_a_task_is_due(world, own, eq)
	local nightly = called(world, own, own.nightly)
	assert(#nightly.times > 0)
	local function due(from, to)
		local list = world.value(function(told) return nightly.list_due({ from_unix_seconds = from, to_unix_seconds = to }, told) end)
		return table.concat(list, " ")
	end
	-- 2026-01-03 03:00:00
	local at = 1767409200
	eq(due(at, at + 2 * 86400), ("%d %d %d"):format(at, at + 86400, at + 2 * 86400))
	eq(due(at + 1, at + 86400), ("%d"):format(at + 86400))
	eq(due(at - 7200, at - 1), "")
	eq(#world.value(function(told) return nightly.list_due({ from_unix_seconds = at, to_unix_seconds = at + 5000 * 86400 }, told) end), 1000)
end

function CHECKS.running_a_task_now(world, own, eq)
	eq(own.did_run(), false)
	world.value(called(world, own, own.nightly).run_now)
	surroundings.wait(world, own.did_run)
end

function CHECKS.holding_a_task(world, own, eq)
	local nightly = called(world, own, own.nightly)
	eq(nightly.holding.is_held, false)
	world.value(nightly.holding.hold)
	nightly = called(world, own, own.nightly)
	eq(nightly.holding.is_held, true)
	world.value(nightly.holding.hold)
	world.value(nightly.holding.let_go)
	nightly = called(world, own, own.nightly)
	eq(nightly.holding.is_held, false)
	world.value(nightly.holding.let_go)
	eq(called(world, own, own.nightly).holding.is_held, false)
end

return CHECKS
