-- Runs a command with folders of its own, and without the screen, the sound and the buses of whoever runs it, so that no test can reach them, whatever it
-- forgets:
--
--   bin/luajit lua/pdog_tests/apart.lua COMMAND [ARGUMENT ...]
--
-- All that starts browsers goes through this: lua/annotated_lua/javascript/tests/all.lua, and data/browsers/driver.js starts none without it. In the command, TESTS_APART is the
-- folder that has the folders. It goes once the command and all that it started have ended. A test that needs another folder sets it itself.
-- Only on Linux. Needs unshare, setpriv and ip for a network of its own; without them, or where that isn't allowed, there is none, and TESTS_OWN_NETWORK isn't set.
local ffi = require("ffi")
local ROOT = arg[0]:match("^(.*)/lua/pdog_tests/[^/]*$") or "."
local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local programs = dofile(ROOT .. "/lua/script_host.lua")(ROOT, modules)

-- What this starts of itself
local AFTER, INSIDE = "--after", "--inside"
local GONE = {}
for name in ([[WAYLAND_DISPLAY WAYLAND_SOCKET DISPLAY XAUTHORITY PULSE_SERVER PULSE_RUNTIME_PATH PIPEWIRE_REMOTE PIPEWIRE_RUNTIME_DIR
	DBUS_SESSION_BUS_ADDRESS AT_SPI_BUS_ADDRESS IBUS_ADDRESS IBUS_ADDRESS_FILE SWAYSOCK I3SOCK HYPRLAND_INSTANCE_SIGNATURE SESSION_MANAGER
	CHROME_CONFIG_HOME CHROME_USER_DATA_DIR MOZ_ENABLE_WAYLAND]]):gmatch("%S+") do GONE[name] = false end

programs.run_main_and_exit("apart.lua", function()
	local command = { unpack(arg) }
	if #command == 0 then programs.fail("bin/luajit lua/pdog_tests/apart.lua COMMAND [ARGUMENT ...]") end
	if command[1] == INSIDE then
		if programs.run({ "ip", "link", "set", "lo", "up" }) ~= 0 then programs.fail("the network can't be used") end
		-- The privileges for "ip" don't reach the command.
		programs.replace_process({ "setpriv", "--ambient-caps=-all", "--inh-caps=-all", unpack(command, 2) })
	end
	ffi.cdef("int mkfifo(const char *path, unsigned int mode); void *signal(int number, void *handler);")
	if command[1] == AFTER then
		-- SIGHUP, SIGINT and SIGTERM are ignored: the folder is removed whatever ends the others.
		for _, number in ipairs({ 1, 2, 15 }) do ffi.C.signal(number, ffi.cast("void *", 1)) end
		assert(io.open(command[2] .. "/open", "rb")):read("*a")
		programs.remove_all(command[2])
		return
	end

	local get = programs.find_environment_variable
	local before = get("TESTS_APART")
	if before and programs.files.find_file_type(before) == "dir" and get("HOME") == before .. "/home" then programs.replace_process(command) end

	local folder = programs.create_temporary_folder()
	local set = { TESTS_APART = folder, TESTS_OWN_NETWORK = false }
	for name, value in pairs(GONE) do set[name] = value end
	for name, below in pairs({ HOME = "home", XDG_STATE_HOME = "state", XDG_CONFIG_HOME = "config", XDG_CACHE_HOME = "cache", XDG_DATA_HOME = "data", XDG_RUNTIME_DIR = "run" }) do
		set[name] = folder .. "/" .. below
		assert(programs.files.create_private_directories(set[name]))
	end
	-- Whoever still has the other end of this open isn't done yet. The command keeps the process id, so what is sent to that reaches it.
	assert(ffi.C.mkfifo(folder .. "/open", 384) == 0, "cannot make a pipe") -- 0600
	local own = programs.root .. "/lua/pdog_tests/apart.lua"
	programs.start_without_waiting(programs.create_luajit_command({ own, AFTER, folder }), { input = "", output = "nothing", stderr = "nothing", working_directory = "/" })
	local open = assert(io.open(folder .. "/open", "wb"))

	-- A network of its own, in which there is only this machine (network_namespaces(7)): a browser fetches things by itself, such as the extensions that a
	-- policy in /etc wants in each new profile.
	local network = { "unshare", "--map-current-user", "--keep-caps", "--net" }
	local function inside(words)
		local all = { unpack(network) }
		for _, word in ipairs(words) do all[#all + 1] = word end
		return all
	end
	if programs.run(inside({ "ip", "link", "set", "lo", "up" }), { stderr = "nothing" }) == 0 then
		set.TESTS_OWN_NETWORK = "1"
		command = inside(programs.create_luajit_command({ own, INSIDE, unpack(command) }))
	end
	programs.replace_process(command, { environment_changes = set })
	open:close()
end)
