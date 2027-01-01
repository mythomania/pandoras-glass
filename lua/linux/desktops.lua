-- The desktops that a program can ask about its windows beside Wayland, and how to reach them.
--
--   desktops({ c, memory, socket, getenv, files, is_alive, now_ms, bus, scripts, log }) -> Desktops. bus(): a new connection to the bus of the session. scripts: the directory with what runs inside of desktops
--     hyprland(again) -> wayland.hyprland_ipc, or nil. again: the compositor has been restarted
--     other() -> another one, by wayland.window_positions, or nil
--     stands() -> window.desktop_window_positions' DesktopWindowService of the one that runs, or nil
--     set_hidden(is_hidden, done): as window.desktop_window_positions' set_hidden, on every desktop that has a way: Hyprland, sway, KWin, and GNOME with the extension. done(false, why) where there is none; why: for a person,
--       as the end of "Can't hide windows: "; nil: it's possible here and failed
--     windows(told): told(the windows of all programs, as wayland.other_windows has them), or told(nil) where the desktop doesn't say them: only sway and Hyprland do
local connections = require("linux.connections")
local path = require("path")
local gnome_desktop = require("linux.gnome_desktop")
local hyprland = require("wayland.hyprland_ipc")
local kwin_desktop = require("linux.kwin_desktop")
local libc = require("c.libc")
local memories = require("bind.memory")
local other_windows = require("wayland.other_windows")
local placing = require("wayland.window_positions")
local scripted = require("wayland.desktop_script_positions")
local services = require("dbus.service")
local sockets = require("linux.sockets")
local streams = require("net.streams")
local stands = require("window.desktop_window_positions")
local sway = require("wayland.sway")
local wire = require("wayland.wire_format")

--: extends(connections.Connection, streams.Stream); extends(Files, kwin_desktop.Files)
--: Files = { replace_file = Function({ String, String, Optional(Boolean) }, { Optional(Boolean), Optional(String) }), remove = Function({ String }, { Optional(Boolean), Optional(String) }), read_file = Function({ String }, { Optional(String), Optional(String) }), list = Function({ String }, { Optional(List(path.DirectoryEntry)), Optional(String) }) }
--: Options = { c = libc.Library, memory = memories.Memory, socket = sockets.M, getenv = Function({ String }, { Optional(String) }), files = Files, is_alive = Function({ Number }, { Boolean }), now_ms = Function({}, { Number }), bus = Function({}, { services.Bus }), scripts = String, log = Function({ String }, {}) }
--: Desktops = { hyprland = Function({ Boolean }, { Optional(hyprland.HyprlandClient) }), other = Function({}, { Optional(placing.DesktopAdapter) }), windows = Function({ Function({ Optional(List(other_windows.WindowIdentity)) }, {}) }, {}), stands = Function({}, { Optional(stands.DesktopWindowService) }), set_hidden = Function({ Boolean, Function({ Boolean, Optional(String) }, {}) }, {}) }

-- What is read of an answer at most.
local MOST = 4 * 1024 * 1024
-- See sway-ipc(7).
local SWAY_MAGIC, SWAY_HEADER = "i3-ipc", 14
-- The type of the message GET_TREE.
local SWAY_TREE = 4

-- Events of Hyprland that say nothing about where windows are.
local QUIET = { windowtitle = true, windowtitlev2 = true, activelayout = true, submap = true, urgent = true, bell = true, screencast = true, openlayer = true, closelayer = true, configreloaded = true } --: is(QUIET, Set(String))

local function desktops(o)
	--: is(o, Options)
	--: returns(Desktops)
	local c, socket, env = o.c, o.socket, o.getenv
	local connect_stream = connections(c, o.memory, socket)

	local function connect(at)
		--: is(at, String)
		--: returns(Optional(streams.Stream))
		local own = socket.connect(at, false)
		local fd = own and own.fd
		if not fd then return nil end
		c.fcntl_F_SETFL(fd, c.O_NONBLOCK)
		return connect_stream(fd)
	end

	-- The signature of the running Hyprland that WAYLAND_DISPLAY belongs to, or nil. Its hyprland.lock holds its process id and the name of its Wayland socket (Compositor.cpp, createLockFile).
	local runtime_directory = env("XDG_RUNTIME_DIR")
	local function find_hyprland()
		--: returns(Optional(String))
		local display = env("WAYLAND_DISPLAY")
		if not runtime_directory or not display then return nil end
		local newest, found = -1, nil --: is(found, Optional(String))
		for _, one in ipairs(o.files.list(runtime_directory .. "/hypr") or {}) do
			local pid, name = (o.files.read_file(runtime_directory .. "/hypr/" .. one.name .. "/hyprland.lock") or ""):match("^(%d+)\n([^\n]+)")
			-- {commit}_{when it started, in s}_{random}. A crash leaves the file behind, and its process id may be taken again.
			local number, started = tonumber(pid), tonumber((one.name:match("_(%d+)_%d+$"))) or 0
			if number and name == display:match("[^/]*$") and o.is_alive(number) and started > newest then newest, found = started, one.name end
		end
		return found
	end

	local signature = env("HYPRLAND_INSTANCE_SIGNATURE") --: is(signature, Optional(String))
	-- Hyprland's event socket: a line "name>>data" for each thing that happens, as long as the connection is open (wiki.hypr.land, IPC). Moving or resizing a window isn't one (0.57).
	local events, hearing = nil, {} --: is(events, Optional(streams.Link)); is(hearing, List(Function({}, {})))
	local function listen()
		--: returns()
		if events or #hearing == 0 or not signature or not runtime_directory then return end
		local stream = connect(runtime_directory .. "/hypr/" .. signature .. "/.socket2.sock")
		if not stream then return end
		events = streams.create_link(stream, { on_data = function(data)
			--: is(data, String)
			local is_about_windows = false
			for name in data:gmatch("(%w+)>>[^\n]*") do is_about_windows = is_about_windows or not QUIET[name] end
			if is_about_windows then for _, hear in ipairs(hearing) do hear() end end
		end, on_ended = function() events = nil end })
	end
	local function ask_hyprland(text, told)
		--: is(text, String); is(told, Function({ Optional(String) }, {}))
		local stream = signature and runtime_directory and connect(runtime_directory .. "/hypr/" .. signature .. "/.socket.sock")
		if not stream then return told(nil) end
		local pieces, size = {}, 0 --: is(pieces, List(String))
		-- At once and not when the stream is next served: Hyprland takes the connection and then does nothing else until it has the question or 5 s are over (0.49).
		if stream:write(text) ~= #text then
			stream:close()
			return told(nil)
		end
		streams.create_link(stream, { on_data = function(data)
			size = size + #data
			if size < MOST then pieces[#pieces + 1] = data end
		end, on_ended = function() told(size < MOST and size > 0 and table.concat(pieces) or nil) end })
	end
	--: is(ask_hyprland, hyprland.HyprlandRequestFunction)
	local desktop = runtime_directory and hyprland.create_hyprland_client({ process_id = c.getpid(), log = o.log, send_request = ask_hyprland, subscribe_to_window_changes = function(hear)
		--: is(hear, Function({}, {}))
		hearing[#hearing + 1] = hear
		listen()
	end }) or nil

	-- One connection for each message. The header: SWAY_MAGIC, then the length and the type, 32 bits each.
	local sway_at = env("SWAYSOCK") --: is(sway_at, Optional(String))
	local function ask_sway(kind, text, told)
		--: is(kind, Number); is(text, String); is(told, Function({ Optional(String) }, {}))
		local stream = sway_at and connect(sway_at)
		if not stream then return told(nil) end
		local message = SWAY_MAGIC .. wire.u32(#text) .. wire.u32(kind) .. text
		if stream:write(message) ~= #message then
			stream:close()
			return told(nil)
		end
		local pieces, size, length, link = {}, 0, nil, nil --: is(pieces, List(String)); is(length, Optional(Number)); is(link, Optional(streams.Link))
		local function done(answer)
			--: is(answer, Optional(String))
			--: returns()
			local own = link
			if own then own:close() end
			told(answer)
		end
		link = streams.create_link(stream, { on_data = function(data)
			pieces[#pieces + 1] = data
			size = size + #data
			if not length and size >= SWAY_HEADER then
				local all = table.concat(pieces)
				pieces, length = { all }, wire.read_u32(all, #SWAY_MAGIC)
			end
			local all = length
			if not all then return end
			if all > MOST then return done(nil) end
			if size >= SWAY_HEADER + all then done(table.concat(pieces):sub(SWAY_HEADER + 1, SWAY_HEADER + all)) end
		end, on_ended = function() told(nil) end })
	end
	--: is(ask_sway, sway.SwayRequestFunction)
	local other = sway_at and sway.create_desktop_adapter({ process_id = c.getpid(), log = o.log, send_request = ask_sway }) or nil

	-- Whoever wants to know this asks up to 60 times a second. That is too much for KWin, where each question is a script, and hasn't been tried on GNOME.
	local other_stands = other and placing.create_desktop_window_service(other) or nil

	-- "Desktop Entry Specification", OnlyShowIn: names separated by colons.
	local names = ":" .. (env("XDG_CURRENT_DESKTOP") or "") .. ":"
	if not other and names:find(":KDE:", 1, true) and runtime_directory then
		local script, why = o.files.read_file(o.scripts .. "/kwin/placing.js")
		if script then
			other = scripted.create_desktop_adapter({ name = "KWin", can_report_focused_app = true, has_press_relative_pointer_positions = false, has_popups_above_pinned_windows = false, has_popups_above_all_windows = false, log = o.log, send_request = kwin_desktop({ bus = o.bus(), script = script, files = o.files, directory = runtime_directory, pid = c.getpid(), wake = socket.schedule, now_ms = o.now_ms }) })
		else o.log(why or "") end
	elseif not other and names:find(":GNOME:", 1, true) then
		other = scripted.create_desktop_adapter({ name = "GNOME", can_report_focused_app = false, has_press_relative_pointer_positions = false, has_popups_above_pinned_windows = false, has_popups_above_all_windows = false, log = o.log, send_request = gnome_desktop({ bus = o.bus() }) })
	end

	return { hyprland = function(again)
		-- The environment still names the instance from before. A new one has its lock file before it answers on Wayland.
		if again or not signature then signature = find_hyprland() end
		listen()
		return signature and desktop or nil
	end, other = function() return other end, windows = function(told)
		if signature and runtime_directory then return ask_hyprland("j/clients", function(answer) told(answer and other_windows.parse_hyprland_clients(answer) or nil) end) end
		if sway_at then return ask_sway(SWAY_TREE, "", function(answer) told(answer and other_windows.parse_sway_tree(answer) or nil) end) end
		told(nil)
	end, stands = function()
		if signature and desktop then return desktop.desktop_window_service end
		return other_stands
	end, set_hidden = function(so, done)
		local set = signature and desktop and desktop.desktop_window_service.set_windows_hidden or other and other.set_windows_hidden
		if not set then return done(false, "not supported on this desktop") end
		-- GNOME itself has no way to bring a window back; the extension has.
		local needs = other and other.name == "GNOME" and "needs the app's GNOME Shell extension" or nil
		set(so, function(ok) done(ok, not ok and needs or nil) end)
	end }
end

return desktops
