-- Where IBus's own bus is, as ibus_get_address (ibusshare.c) finds it:
-- $IBUS_ADDRESS, else the address file the running daemon keeps for this
-- display.
--
--   ibus_address(getenv, read_file, alive) -> D-Bus address, or nil
--     alive(pid): whether that process is there
local path = require("system.path")

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

return function(getenv, read_file, alive)
	local function env(name)
		local v = getenv(name)
		return v ~= "" and v or nil
	end
	if env("IBUS_ADDRESS") then return env("IBUS_ADDRESS") end
	local file = env("IBUS_ADDRESS_FILE")
	if not file then
		if not env("WAYLAND_DISPLAY") then return nil end
		local id = trim(read_file("/var/lib/dbus/machine-id") or read_file("/etc/machine-id") or "machine-id")
		local config = env("XDG_CONFIG_HOME") or path.join(env("HOME") or "/", ".config")
		file = path.join(config, "ibus", "bus", id .. "-unix-" .. env("WAYLAND_DISPLAY"))
	end
	local text = read_file(file)
	if not text then return nil end
	local address = text:match("\nIBUS_ADDRESS=([^\n]*)") or text:match("^IBUS_ADDRESS=([^\n]*)")
	local pid = tonumber(text:match("IBUS_DAEMON_PID=(%d+)"))
	return address and pid and alive(pid) and address or nil
end
