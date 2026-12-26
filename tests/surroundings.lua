-- What the tests of the computer's interfaces need besides a world (tests/neighbors.lua): buses, and programs that aren't servers.
--
--   surroundings.bus(world, support, service_directory) -> a bus of its own: { bus: a dbus.service Bus on it, address, connect() -> another connection to it as a Bus }. Never the one of whoever runs this. service_directory: with programs that it may start, or nil
--   surroundings.system_bus(world, support) -> the same for the system's. Only in the virtual computer (tests/in_vm); an error anywhere else
--   surroundings.start(world, path, arguments, environment, is_ready) -> { said(), write(bytes), finish_input(), stop(), is_running() }: once is_ready(said) is true. said: all that it wrote. It ends with the world
--   surroundings.desktop(world, support, count) -> a hidden desktop: see there
--   surroundings.wait(world, look): until look() gives something, which it returns; while the world goes on
local connections = require("dbus.connection")
local notes = require("dbus.notes")
local services = require("dbus.service")
local words = require("commands.words")

local M = {}

function M.start(world, path, arguments, environment, is_ready)
	local said, ended = "", nil
	local program = assert(world.commands.open(path))
	local list = {}
	for i, one in ipairs(arguments) do list[i] = words.raw(one) end
	local function hear(bytes) said = (said .. bytes):sub(-100000) end
	local run = assert(program:run(words.call(program.name, {}, list), { directory = world.commands.place(world.home, "write"), environment = environment, input = true },
		{ output = hear, said = hear, ended = function(ending) ended = ending end }))
	local own = { process = run.pid, said = function() return said end, is_running = function() return not ended end, write = function(bytes) run:write(bytes) end, finish_input = function() run:finish_input() end, stop = function()
		if ended then return end
		run:stop()
		world.run(function() return ended end)
	end }
	world.also_close(own.stop)
	world.run(function()
		if ended and not (is_ready and is_ready(said)) then error(program.name .. " ended: " .. said) end
		return not is_ready or is_ready(said)
	end, function() return said end)
	return own
end

local function connector(world, support, address)
	return function()
		local connect = connections({ sockets = world.sockets, now_ms = support.now_ms, uid = require("linux.processes")(support.libc).uid(), memory = support.memory,
			close = function(fd) support.libc.close(fd) end, log = function(why) error(why, 0) end })
		local connection = connect(address)
		local bus = services(connection, notes)
		-- For stand-ins, which say something by themselves.
		bus.connection = connection
		world.also_close(bus.close)
		return bus
	end
end

function M.bus(world, support, service_directory)
	local directory = world.directory()
	directory.write("config", [[<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN" "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig><type>session</type><listen>unix:path=]] .. directory.path .. [[/bus</listen>]] .. (service_directory and "<servicedir>" .. service_directory .. "</servicedir>" or "") .. [[<policy context="default">
<allow send_destination="*" eavesdrop="true"/><allow receive_sender="*"/><allow own="*"/><allow user="*"/></policy></busconfig>]])
	M.start(world, world.need("dbus-daemon", "DBUS_DAEMON"), { "--config-file=" .. directory.path .. "/config", "--nofork", "--print-address" }, {}, function(said) return said:find("unix:", 1, true) end)
	local address = "unix:path=" .. directory.path .. "/bus"
	local connect = connector(world, support, address)
	return { bus = connect(), address = address, connect = connect }
end

function M.system_bus(world, support)
	assert(support.setting("TESTS_IN_VM", 0) == 1 and support.files.stat("/outcome"), "this is somebody's computer")
	local connect = connector(world, support, "unix:path=/run/dbus/system_bus_socket")
	return { bus = connect(), connect = connect }
end

-- A desktop of its own that nobody sees, with `count` screens and drawn by the processor: Sway. -> { runtime: its XDG_RUNTIME_DIR, socket: the path of its Wayland socket, environment: for programs on it }
function M.desktop(world, support, count)
	local own = world.directory()
	own.write("config", "xwayland disable\n")
	-- Without the address of a bus, a wrapper starts one.
	local environment = { "DBUS_SESSION_BUS_ADDRESS=unix:path=/nonexistent", "XDG_RUNTIME_DIR=" .. own.path, "WLR_BACKENDS=headless", "WLR_RENDERER=pixman", "WLR_LIBINPUT_NO_DEVICES=1", "WLR_HEADLESS_OUTPUTS=" .. count }
	local found
	local function there()
		for _, entry in ipairs(support.files.list(own.path) or {}) do if entry.name:find("^wayland%-%d+$") then found = entry.name end end
		return found
	end
	local program = M.start(world, world.need("sway", "SWAY"), { "-c", own.path .. "/config" }, environment, there)
	return { runtime = own.path, socket = own.path .. "/" .. found, environment = { "XDG_RUNTIME_DIR=" .. own.path, "WAYLAND_DISPLAY=" .. found }, stop = program.stop }
end

function M.wait(world, look)
	local found
	world.run(function()
		found = look()
		return found
	end)
	return found
end

return M
