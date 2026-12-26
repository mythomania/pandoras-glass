-- What runs: the same tests (tests/running_checks.lua) for each impl of lua/running/running_program.lua that needs no computer of its own, with real processes, containers and
-- virtual machines, which the test starts.
local neighbors = require("neighbors")
local surroundings = require("surroundings")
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
	local program = surroundings.start(world, world.need("bash", "BASH_PROGRAM"), { "-c", before .. "(while kill -0 $$ 2> /dev/null; do :; done) & while :; do :; done" }, {})
	return { programs = processes(world, { below = support.libc.getpid() }), find = named("bash"), program = program }
end
function IMPLS.processes(world) return busy(world, "") end
function IMPLS.processes_that_ignore_it(world)
	local own = busy(world, "trap '' TERM; echo ready; ")
	own.stubborn = true
	world.run(function() return own.program.said():find("ready") end)
	return own
end
function IMPLS.processes_watched(world)
	local own = busy(world, "")
	own.programs = require("running.running_program_watched").RunningPrograms(own.programs, world.watcher)
	return own
end

local QEMU = "qemu-system-" .. support.architecture
-- What it runs: it lets the power button be noticed, waits for it, and then turns the machine off. In 16 bits: the ports are those of ACPI in QEMU's "pc".
local BUTTON = "\xba\x02\x06\xb8\x00\x01\xef\xba\x00\x06\xed\xf6\xc4\x01\x74\xf7\xba\x04\x06\xb8\x00\x20\xef\xf4\xeb\xfd"
local function machine(world, disk)
	if support.architecture ~= "x86_64" then support.skip("this machine is made up for x86_64") end
	local own = world.directory()
	own.write("disk", disk .. ("\0"):rep(510 - #disk) .. "\x55\xaa")
	surroundings.start(world, world.need(QEMU, "QEMU"), { "-M", "pc", "-m", "32", "-display", "none", "-nodefaults", "-no-user-config", "-vga", "none", "-name", "made up", "-drive", "file=" .. own.path .. "/disk,format=raw,if=ide",
		"-qmp", "unix:" .. own.path .. "/qmp,server=on,wait=off" }, {})
	surroundings.wait(world, function() return support.files.stat(own.path .. "/qmp") end)
	local reach = require("linux.socket_files")({ c = support.libc, memory = support.memory, socket = world.sockets, now_ms = support.now_ms })(own.path .. "/qmp")
	local conversation = require("running.qmp")(world.tools, reach)
	world.also_close(conversation.close)
	local all = processes(world, { below = support.libc.getpid() })
	-- Some systems start it through another program, and the name is that of the other one.
	local process = surroundings.wait(world, function()
		for _, one in ipairs(world.value(all.list)) do if (one.command or ""):find(own.path, 1, true) then return one end end
	end)
	return { programs = require("running.virtual_machine")(world.tools, conversation, process), find = function(list) return list[1] end, conversation = conversation }
end
function IMPLS.virtual_machine(world) return machine(world, BUTTON) end
function IMPLS.virtual_machine_that_ignores_it(world)
	local own = machine(world, "\xeb\xfe")
	own.stubborn = true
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
