-- A computer that is turned off, for lua/power/computer.lua: a virtual one of QEMU on this computer. tests/vm/computer_test.lua has the one that the tests themselves run on.
local neighbors = require("neighbors")
local surroundings = require("surroundings")
local support = ...
local M = {}

-- 16 bits for QEMU's "pc": lets the power button be noticed (port 0x602), waits for it (0x600), and then writes this to 0x604. It begins with that it was started, on the serial port.
local function button(then_)
	return "\xba\xf8\x03\xb0\x42\xee" .. "\xba\x02\x06\xb8\x00\x01\xef\xba\x00\x06\xed\xf6\xc4\x01\x74\xf7\xba\x04\x06\xb8\x00" .. then_ .. "\xef\xf4\xeb\xfd"
end
local TURN_OFF, SLEEP = "\x20", "\x24"

local function machine(world, disk)
	if support.architecture ~= "x86_64" then support.skip("this machine is made up for x86_64") end
	local own = world.directory()
	own.write("disk", disk .. ("\0"):rep(510 - #disk) .. "\x55\xaa")
	local program = surroundings.start(world, world.need("qemu-system-x86_64", "QEMU"), { "-M", "pc", "-m", "32", "-display", "none", "-nodefaults", "-no-user-config", "-vga", "none", "-serial", "stdio", "-drive", "file=" .. own.path .. "/disk,format=raw,if=ide",
		"-qmp", "unix:" .. own.path .. "/qmp,server=on,wait=off" }, {})
	local function starts() return select(2, program.said():gsub("B", "")) end
	world.run(function() return starts() == 1 end, program.said)
	local conversation = require("running.qmp")(world.tools, require("linux.socket_files")({ c = support.libc, memory = support.memory, socket = world.sockets, now_ms = support.now_ms })(own.path .. "/qmp"))
	world.also_close(conversation.close)
	local computer = require("power.computer_watched").Computer(require("power.virtual")(world.tools, conversation), world.watcher)
	return computer, program, starts, conversation
end
local function with(f)
	return function()
		local world = neighbors.new(support)
		local ok, why = xpcall(function() f(world) end, function(e) return type(e) == "table" and e or support.traceback(e) end)
		world.close()
		if not ok then error(why, 0) end
	end
end
local function following(world, computer)
	local heard = {}
	computer.follow({ started = function() heard[#heard + 1] = "started" end, heard = function(what) heard[#heard + 1] = what end, interrupted = function() heard[#heard + 1] = "interrupted" end })
	world.run(function() return heard[1] end)
	return heard
end

M.a_virtual_computer_is_turned_off = with(function(world)
	local computer, program = machine(world, button(TURN_OFF))
	local heard = following(world, computer)
	support.eq(computer.sleep, nil)
	world.value(computer.turn_off)
	world.run(function() return not program.is_running() end)
	world.run(function() return heard[#heard] == "interrupted" end, function() return table.concat(heard, ", ") end)
	support.eq(heard[2], "turns off")
	support.eq(world.ask(computer.turn_off).is ~= "done", true)
end)

M.a_virtual_computer_is_restarted = with(function(world)
	local computer, program, starts = machine(world, button(TURN_OFF))
	world.value(computer.restart)
	world.run(function() return starts() == 2 end, program.said)
	support.eq(program.is_running(), true)
	-- It's as before: once it's off, it's gone.
	world.value(computer.turn_off)
	world.run(function() return not program.is_running() end)
end)

M.a_virtual_computer_that_ignores_the_button = with(function(world)
	local computer, program = machine(world, "\xba\xf8\x03\xb0\x42\xee\xeb\xfe")
	local result
	local running = computer.turn_off(function(told) result = told end)
	local last = world.tools.now_ms() + 300
	world.run(function() return world.tools.now_ms() > last end)
	support.eq(result, nil)
	running.stop()
	world.run(function() return result end)
	support.eq(result.is, "unclear")
	support.eq(program.is_running(), true)
end)

M.a_virtual_computer_sleeps_and_wakes_up = with(function(world)
	local computer, _, _, conversation = machine(world, button(SLEEP))
	local heard = following(world, computer)
	-- Here the button means sleep.
	computer.turn_off(function() end)
	world.run(function() return heard[#heard] == "goes to sleep" end, function() return table.concat(heard, ", ") end)
	-- It can be awake before it answers.
	local is_answered = false
	conversation.ask(require("results").steps(), "system_wakeup", {}, true, function(trouble) error(trouble.why) end, function() is_answered = true end)
	world.run(function() return is_answered and heard[#heard] == "woke up" end, function() return table.concat(heard, ", ") end)
end)


-- A stand-in for logind: the virtual computer of tests/in_vm can't really sleep, as its shared folders keep the kernel from it. slept_ms: how long this one says it slept
local function with_a_stand_in(slept_ms, f)
	return with(function(world)
		local bus, uptime, is_offered = surroundings.bus(world, support), 0, false
		local far = bus.connect()
		local function tell(is_start) far.connection:signal("/org/freedesktop/login1", "org.freedesktop.login1.Manager", "PrepareForSleep", "b", function(to) to:b(is_start) end) end
		far.offer("org.freedesktop.login1", function(call)
			local member = call.message.member
			if member == "CanSuspend" then call.answer("s", function(to) to:s("yes") end)
			elseif member == "CanHibernate" then call.answer("s", function(to) to:s("na") end)
			elseif member == "ListInhibitors" then call.answer("a(ssssuu)", function(to) to:array(8, function() end) end)
			elseif member == "Suspend" then
				call.answer("", function() end)
				tell(true)
				uptime = slept_ms
				tell(false)
			else call.refuse("org.freedesktop.DBus.Error.UnknownMethod", member) end
		end, function(problem) is_offered = assert(not problem) end)
		world.run(function() return is_offered end)
		local options = { tools = world.tools, service = bus.bus.service("org.freedesktop.login1"), close = support.libc.close, name = "A test", uptime_ms = function() return world.tools.now_ms() + uptime end }
		f(world, world.value(function(told) return require("power.logind").find(options, told) end))
	end)
end

M.this_computer_sleeps = with_a_stand_in(60000, function(world, computer)
	local heard = following(world, computer)
	world.value(computer.sleep)
	world.run(function() return #heard >= 3 end)
	support.eq(table.concat(heard, ", "), "started, goes to sleep, woke up")
	support.eq(computer.hibernate, nil)
end)

M.this_computer_is_refused_its_rest = with_a_stand_in(0, function(world, computer) support.eq(world.ask(computer.sleep).is, "failed") end)

return M
