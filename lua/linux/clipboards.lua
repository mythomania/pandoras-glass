-- Opens the clipboard of the desktop (clipboard.system_clipboard) in the first way that works here.
--
--   clipboards(options) -> { open, name_of }; options: connect() -> a wayland.connection of its own that is served while the program waits, or nil. pipes: linux.descriptors'. wake, now_ms: as in linux.system
--     app_id: of this program. desktop: linux.desktops' other(), which may know the window in front
--     c, memory, socket: as linux.connections has them. connect_to(path): a socket that doesn't block, connected to that file, or nil. getenv, read_file, list: as in linux.files. log(message)
--   open(can_start_x11) -> a SystemClipboard, or nil if this desktop has none for programs without focus. GNOME only has one for X11, and starts XWayland for whoever connects to it: only if can_start_x11
--   name_of(id) -> what people call a program that a Change names (linux.program_names)
local connections = require("wayland.connection")
local fronts = require("wayland.front")
local descriptors = require("linux.descriptors")
local libc = require("c.libc")
local memories = require("bind.memory")
local selections = require("wayland.selections")
local path = require("path")
local placing = require("wayland.placing")
local program_names = require("linux.program_names")
local sockets = require("linux.sockets")
local streams = require("linux.connections")
local system_clipboard = require("clipboard.system_clipboard")
local x11 = require("x11.clipboard")

--: extends(connections.Connection, selections.Connection); extends(streams.Connection, x11.Stream)
--: Options = { app_id = String, desktop = Optional(placing.Desktop), connect = Function({}, { Optional(connections.Connection), Optional(String) }), c = libc.Library, memory = memories.Memory, socket = sockets.M, connect_to = Function({ String }, { Optional(sockets.Socket), Optional(String) }), getenv = Function({ String }, { Optional(String) }),
--:   read_file = Function({ String }, { Optional(String), Optional(String) }), list = Function({ String }, { Optional(List(path.Entry)), Optional(String) }), log = Function({ String }, {}), pipes = descriptors.M, wake = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }) }

return function(o)
	--: is(o, Options)
	local function through_wayland()
		local conn = o.connect()
		if not conn then return nil end
		conn:await()
		local seat = conn:global("wl_seat")
		local id = seat and conn:bind(seat, 1)
		local in_front = fronts.new(conn)
		local found = id and selections.of_desktop(conn, id, o.pipes, function(fn) o.wake(fn, o.now_ms()) end, function()
			-- A password manager may hide its window right after copying.
			local now = in_front and in_front()
			return function(told)
				local desktop = o.desktop
				local ask = desktop and desktop.in_front
				-- Our own copies are recognized, so with our window in front it's from a program in the background.
				if in_front or not ask then return told(now ~= o.app_id and now or nil, true) end
				ask(function(program) told(program ~= o.app_id and program or nil, true) end)
			end
		end)
		if not found then
			conn:close()
			return nil
		end
		local is_open = true
		conn:stay(function() return is_open end)
		local close = found.close
		found.close = function()
			close()
			is_open = false
			if not conn.dead then conn:close() end
		end
		return found
	end
	--: is_function(through_wayland, {}, { Optional(system_clipboard.SystemClipboard) })
	local function cookie(display)
		--: is(display, String)
		local places, directory, home = { o.getenv("XAUTHORITY") }, o.getenv("XDG_RUNTIME_DIR"), o.getenv("HOME") --: is(places, List(String))
		-- Programs that the systemd of the session started may not have the variable.
		if directory then
			for _, one in ipairs(o.list(directory) or {}) do if one.name:find("^%.mutter%-Xwaylandauth") then places[#places + 1] = directory .. "/" .. one.name end end
		end
		if home then places[#places + 1] = home .. "/.Xauthority" end
		for _, place in ipairs(places) do
			local found = x11.cookie_in(o.read_file(place) or "", display)
			if found ~= "" then return found end
		end
		return ""
	end
	--: is_function(cookie, { String }, { String })
	local function through_x11()
		-- Another computer's display wouldn't be the clipboard of this one.
		local display = (o.getenv("DISPLAY") or ""):match("^:(%d+)")
		local socket = display and o.connect_to("/tmp/.X11-unix/X" .. display)
		local fd = socket and socket.fd
		if not display or not fd then return nil end
		return x11.new({ stream = streams(o.c, o.memory, o.socket)(fd), cookie = cookie(display), wake = o.wake, now_ms = o.now_ms, log = o.log })
	end
	--: is_function(through_x11, {}, { Optional(system_clipboard.SystemClipboard) })
	local function open(can_start_x11)
		--: is(can_start_x11, Boolean)
		return through_wayland() or can_start_x11 and through_x11() or nil
	end
	--: is_function(open, { Boolean }, { Optional(system_clipboard.SystemClipboard) })
	local own = { open = open, name_of = program_names({ getenv = o.getenv, read_file = o.read_file }) } --: is(own, system_clipboard.Clipboards)
	return own
end
