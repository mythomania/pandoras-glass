-- What runs (lua/processes/processes.lua), with a kernel that is made up. Real processes are in lua/pdog_tests/by_hand/running_test.lua.
local neighbors = require("pdog_tests.neighbors")
local support = ...
local tests = {}

-- A number that belongs to another process by now.
function tests.never_another_process()
	local world = neighbors.new(support)
	local sent, began, is_dead = {}, 5, false
	local programs = require("processes.processes")({ event_loop = world.tools, read_file = function() return nil end, machine = { processes = function() return is_dead and {} or { 500 } end, process = function()
		if is_dead then return nil, "gone" end
		return { command = "one", arguments = { "one" }, state = "R", fields = { pid = 500, ppid = 1, starttime = began } }
	end }, signal = function(pid, which) sent[#sent + 1] = which .. pid return true end, watch = function() return function() end end })
	local one = world.value(programs.list)[1]
	began = 6
	support.eq(world.value(one.find_state), "ended")
	world.value(one.end_now)
	world.value(one.ask_to_end)
	support.eq(world.ask(one.pausing.go_on).discriminator, "failed")
	support.eq(#sent, 0)
	support.eq(one.is_same_as(world.value(programs.list)[1]), false)
	world.close()
end

return tests
