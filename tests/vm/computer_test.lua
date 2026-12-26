-- The computer that the tests run on, which is a virtual one: its logind is real. tests/in_vm turning_off: it's turned off, too, which is the end of all tests.
local neighbors = require("neighbors")
local surroundings = require("surroundings")
local support = ...
local M = {}

local BIN = "/run/current-system/sw/bin/"

local function with(f)
	return function()
		local world = neighbors.new(support)
		local ok, why = xpcall(function()
			local system = surroundings.system_bus(world, support)
			local function uptime_ms() return tonumber(support.files.read_file("/proc/uptime"):match("^%S+")) * 1000 end
			local options = { tools = world.tools, service = system.bus.service("org.freedesktop.login1"), close = support.libc.close, name = "A test", uptime_ms = uptime_ms }
			f(world, require("power.computer_watched").Computer(world.value(function(told) return require("power.logind").find(options, told) end), world.watcher))
		end, function(e) return type(e) == "table" and e or support.traceback(e) end)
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
local function kept_by()
	local _, said = support.run(60, "systemd-inhibit", "--list", "--no-pager", "--no-legend")
	return said
end

M.somebody_keeps_the_computer_awake = with(function(world, computer)
	support.eq(computer.hibernate, nil)
	local other = surroundings.start(world, BIN .. "systemd-inhibit", { "--what=sleep:shutdown", "--who=Somebody", "--why=It works", "--mode=block", BIN .. "tail", "-f", "/dev/null" }, {})
	surroundings.wait(world, function() return kept_by():find("Somebody", 1, true) end)
	for _, name in ipairs({ "sleep", "turn_off", "restart" }) do
		local result = world.ask(computer[name])
		support.eq(result.is, "not now")
		support.eq(result.why, "Somebody: It works")
	end
	other.stop()
	surroundings.wait(world, function() return not kept_by():find("Somebody", 1, true) end)
	local hold = world.value(function(told) return computer.keep_awake("Not yet done", told) end)
	assert(kept_by():find("A test.*Not yet done"), kept_by())
	support.eq(world.ask(computer.sleep).why, "A test: Not yet done")
	world.value(hold.let_go)
	surroundings.wait(world, function() return not kept_by():find("A test", 1, true) end)
	world.value(hold.let_go)
end)

-- The kernel refuses, as the folders that this computer shares with the one around it can't sleep. logind doesn't say so.
M.the_kernel_refuses_to_sleep = with(function(world, computer)
	local heard = following(world, computer)
	-- If it ever can, it wakes up again.
	assert(support.run(60, "rtcwake", "-m", "no", "-s", "8"))
	support.eq(world.ask(computer.sleep).is, "failed")
	support.eq(table.concat(heard, ", "), "started, goes to sleep, woke up")
end)

M.turning_off_the_computer = with(function(world, computer)
	if not (support.files.read_file("/outcome/wanted") or ""):find("turning_off", 1, true) then support.skip("it's the end of all tests: tests/in_vm turning_off") end
	-- Holds it back for five seconds, in which what came of this test is written.
	assert(support.run(60, "systemd-run", "--unit=holds-back", BIN .. "systemd-inhibit", "--what=shutdown", "--mode=delay", BIN .. "tail", "-f", "/dev/null"))
	surroundings.wait(world, function() return kept_by():find("delay", 1, true) end)
	local heard = following(world, computer)
	world.value(computer.turn_off)
	world.run(function() return heard[2] end)
	support.eq(heard[2], "turns off")
end)

return M
