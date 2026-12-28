-- What runs: tests/running_checks.lua with real processes, which the test starts.
local neighbors = require("neighbors")
local words = require("commands.words")
local support = ...
local IMPLS, CHECKS = {}, require("running_checks")

local function processes(world, extra)
	local options = { tools = world.tools, machine = require("linux.machine")({ c = support.libc, memory = support.memory, facts = support.read(support.root .. "/data/kernel/facts.tsv") }),
		read_file = function(path) return (support.files.read_file(path)) end, watch = require("linux.watching")({ c = support.libc, memory = support.memory, socket = world.sockets }).process,
		signal = require("running.signals")(support.libc) }
	for key, value in pairs(extra) do options[key] = value end
	return require("running.processes")(options)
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
	local run = assert(program:run(words.call(program.name, {}, { words.raw("-c"), words.raw(before .. "(while kill -0 $$; do :; done) > /dev/null 2>&1 & while :; do :; done") }),
		{ directory = world.commands.place(world.home, "write"), environment = {} }, { output = hear, said = hear, ended = function() is_ended = true end }))
	world.also_close(function()
		if is_ended then return end
		run:stop()
		world.run(function() return is_ended end)
	end)
	return { programs = processes(world, { below = support.libc.getpid() }), find = named("bash"), said = function() return said end }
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
	own.programs = require("running.running_program_watched").RunningPrograms(own.programs, world.watcher)
	return own
end

local tests = neighbors.each(support, IMPLS, CHECKS)

-- A number that belongs to another process by now.
function tests.never_another_process()
	local world = neighbors.new(support)
	local sent, began, is_dead = {}, 5, false
	local programs = processes(world, { machine = { processes = function() return is_dead and {} or { 500 } end, process = function()
		if is_dead then return nil, "gone" end
		return { command = "one", arguments = { "one" }, state = "R", fields = { pid = 500, ppid = 1, starttime = began } }
	end }, signal = function(pid, which) sent[#sent + 1] = which .. pid return true end, watch = function() return function() end end })
	local one = world.value(programs.list)[1]
	began = 6
	support.eq(world.value(one.find_state), "ended")
	world.value(one.end_now)
	world.value(one.ask_to_end)
	support.eq(world.ask(one.pausing.go_on).is, "failed")
	support.eq(#sent, 0)
	support.eq(one.is_same_as(world.value(programs.list)[1]), false)
	world.close()
end

return tests
