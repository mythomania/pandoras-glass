-- Opens the clipboard of the desktop for programs without the focus (clipboard.system_clipboard), through Wayland or X11.
local descriptors = require("linux.descriptors")
local file_system = require("files.file_system")
local focused_window = require("wayland.focused_window")
local libc = require("c.libc")
local linux_connections = require("linux.connections")
local memories = require("bind.memory")
local program_names = require("linux.program_names")
local socket_event_loops = require("linux.socket_event_loop")
local system_clipboard = require("clipboard.system_clipboard")
local wayland_connection = require("wayland.connection")
local wayland_data_exchange = require("wayland.data_exchange")
local window_positions = require("wayland.window_positions")
local x11_clipboard = require("x11.clipboard")

--: extends(linux_connections.SocketConnection, x11_clipboard.Stream)
-- app_id: Of this program. other_desktop: May know which window has the focus. connect_to_wayland: Returns a connection of its own, which
-- is served by the event loop, or nil and an error message.
--: ClipboardDependencies = {
--:   c = libc.Library,
--:   memory = memories.Memory,
--:   socket_event_loop = socket_event_loops.SocketEventLoop,
--:   now_ms = Function({}, { Number }),
--:   log = Function({ String }, {}),
--:   getenv = Function({ String }, { Optional(String) }),
--:   files = file_system.FileSystem,
--:   app_id = String,
--:   other_desktop = Optional(window_positions.DesktopAdapter),
--:   connect_to_wayland = Function({}, { Optional(wayland_connection.Connection), Optional(String) }),
--:   descriptor_functions = descriptors.DescriptorFunctions,
--: }
--: is_data_type(ClipboardDependencies)

local M = {}

function M.create_system_clipboards(dependencies)
	--: is(dependencies, ClipboardDependencies)
	--: returns(system_clipboard.Clipboards)
	local getenv, files, socket_event_loop = dependencies.getenv, dependencies.files, dependencies.socket_event_loop

	local function open_wayland_clipboard()
		--: returns(Optional(system_clipboard.SystemClipboard))
		local connection = dependencies.connect_to_wayland()
		if not connection then return nil end
		connection:wait_until_ready()
		local seat = connection:find_global("wl_seat")
		local seat_id = seat and connection:bind(seat, 1)
		local get_focused_app_id = focused_window.watch_focused_app_id(connection)
		local clipboard = seat_id and wayland_data_exchange.create_system_clipboard(connection, seat_id, dependencies.descriptor_functions, function(callback) socket_event_loop.schedule(callback, dependencies.now_ms()) end, function()
			-- Read now, because a password manager can hide its window directly after copying.
			local focused_app_id = get_focused_app_id and get_focused_app_id()
			return function(callback)
				local other_desktop = dependencies.other_desktop
				local find_focused_program = other_desktop and other_desktop.read_focused_program
				-- Copies of this program are recognized elsewhere. So if its own window has the focus, a program in the background has
				-- copied.
				if get_focused_app_id or not find_focused_program then return callback(focused_app_id ~= dependencies.app_id and focused_app_id or nil, true) end
				find_focused_program(function(program) callback(program ~= dependencies.app_id and program or nil, true) end)
			end
		end)
		if not clipboard then
			connection:close()
			return nil
		end
		local is_open = true
		connection:keep_open_while(function() return is_open end)
		local close_clipboard = clipboard.close
		clipboard.close = function()
			close_clipboard()
			is_open = false
			if not connection.disconnect_reason then connection:close() end
		end
		return clipboard
	end
	-- Returns the authentication cookie for an X11 display, or "" if there is none.
	local function find_x11_cookie(display_number)
		--: is(display_number, String)
		--: returns(String)
		local authority_paths, runtime_folder_path, home_folder_path = { getenv("XAUTHORITY") }, getenv("XDG_RUNTIME_DIR"), getenv("HOME") --: is(authority_paths, List(String))
		-- Programs started by the systemd of the session can lack the variable.
		if runtime_folder_path then
			for _, entry in ipairs(files.list_directory(runtime_folder_path) or {}) do if entry.name:find("^%.mutter%-Xwaylandauth") then authority_paths[#authority_paths + 1] = runtime_folder_path .. "/" .. entry.name end end
		end
		if home_folder_path then authority_paths[#authority_paths + 1] = home_folder_path .. "/.Xauthority" end
		for _, authority_path in ipairs(authority_paths) do
			local cookie = x11_clipboard.cookie_in(files.read_file(authority_path) or "", display_number)
			if cookie ~= "" then return cookie end
		end
		return ""
	end
	local function open_x11_clipboard()
		--: returns(Optional(system_clipboard.SystemClipboard))
		-- A display with a host name is that of another computer, which has another clipboard.
		local display_number = (getenv("DISPLAY") or ""):match("^:(%d+)")
		local socket = display_number and socket_event_loop.connect_to_path_without_waiting("/tmp/.X11-unix/X" .. display_number)
		local fd = socket and socket.fd
		if not display_number or not fd then return nil end
		return x11_clipboard.new({ stream = linux_connections.create_connection_factory(dependencies.c, dependencies.memory, socket_event_loop)(fd), cookie = find_x11_cookie(display_number), schedule = socket_event_loop.schedule, now_ms = dependencies.now_ms, log = dependencies.log })
	end
	return { open = function(can_start_x11) return open_wayland_clipboard() or can_start_x11 and open_x11_clipboard() or nil end, get_app_name = program_names.create_program_name_finder({ getenv = getenv, read_file = files.read_file }) }
end

return M
