-- Where IBus's own bus is, as ibus_get_address (ibusshare.c) finds it:
-- $IBUS_ADDRESS, else the address file the running daemon keeps for this
-- display.
--
--   ibus_address(getenv, read_file, alive) -> D-Bus address, or nil
--     alive(pid): whether that process is there
local path = require("path")

local function trim(s)
	--: is(s, String)
	--: returns(String)
	return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

return function(getenv, read_file, alive)
	--: is(getenv, Function({ String }, { Optional(String) }))
	--: is(read_file, Function({ String }, { Optional(String), Optional(String) }))
	--: is(alive, Function({ Number }, { Boolean }))
	local function env(name)
		local v = getenv(name)
		return v ~= "" and v or nil
	end
	local given = env("IBUS_ADDRESS")
	if given then return given end
	local file = env("IBUS_ADDRESS_FILE")
	if not file then
		local display = env("WAYLAND_DISPLAY")
		if not display then return nil end
		local id = trim(read_file("/var/lib/dbus/machine-id") or read_file("/etc/machine-id") or "machine-id")
		local config = env("XDG_CONFIG_HOME") or path.join(env("HOME") or "/", ".config")
		file = path.join(config, "ibus", "bus", id .. "-unix-" .. display)
	end
	local text = read_file(file)
	if not text then return nil end
	local address = text:match("\nIBUS_ADDRESS=([^\n]*)") or text:match("^IBUS_ADDRESS=([^\n]*)")
	local pid = tonumber(text:match("IBUS_DAEMON_PID=(%d+)"))
	return address and pid and alive(pid) and address or nil
end
