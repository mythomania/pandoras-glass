-- What runs: lua/pdog_tests/running_checks.lua with real processes, which the test starts. It takes long where many others run, as each look goes through all of them.
local neighbors = require("pdog_tests.neighbors")
local words = require("commands.argument_list")
local support = ...
local IMPLS, CHECKS = {}, require("pdog_tests.running_checks")

local function processes(world)
	local kernel_info = require("linux.proc_and_sys").create_kernel_info({ c = support.libc, memory = support.memory, documentation_facts = support.read(support.root .. "/data/kernel/facts.tsv") })
	return require("processes.processes")({ event_loop = world.tools, machine = { processes = kernel_info.list_process_ids, process = kernel_info.read_process },
		read_file = function(path) return (support.files.read_file(path)) end, watch = require("linux.watcher").create_watcher({ c = support.libc, memory = support.memory, socket_event_loop = world.sockets }).watch_process,
		signal = require("processes.signals")(support.libc), ancestor_pid = support.libc.getpid() })
end
local function named(name)
	return function(list)
		for _, one in ipairs(list) do if one.name == name then return one end end
	end
end
local function busy(world, before)
	local program = assert(world.commands.open(world.need("bash", "BASH_PROGRAM")))
	local said, is_ended = "", false
	local function hear(bytes) said = said .. bytes end
	local run = assert(program:run(words.create_call(program.name, {}, { words.create_raw_argument("-c"), words.create_raw_argument(before .. "(while kill -0 $$; do :; done) > /dev/null 2>&1 & while :; do :; done") }),
		{ process_working_directory = world.commands.create_path_capability(world.home, "write"), environment = {} }, { on_output = hear, on_stderr = hear, on_exit = function() is_ended = true end }))
	world.also_close(function()
		if is_ended then return end
		run:stop()
		world.run(function() return is_ended end)
	end)
	return { programs = processes(world), find = named("bash"), said = function() return said end }
end
function IMPLS.processes(world) return busy(world, "") end
function IMPLS.processes_that_ignore_it(world)
	local own = busy(world, "trap '' TERM; echo ready; ")
	own.stubborn = true
	world.run(function() return own.said():find("ready") end)
	return own
end
function IMPLS.processes_watched(world)
	local own = busy(world, "")
	own.programs = require("processes.running_program_observer").RunningPrograms(own.programs, world.watcher)
	return own
end

return neighbors.each(support, IMPLS, CHECKS)
