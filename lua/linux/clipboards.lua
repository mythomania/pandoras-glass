-- Opens the clipboard of the desktop (clipboard.system_clipboard) in the first way that works here.
--
--   clipboards(options) -> open; options: connect() -> a wayland.connection of its own that is served while the program waits, or nil. pipes: linux.descriptors'. wake, now_ms: as in linux.system
--   open() -> a SystemClipboard, or nil if this desktop has none for programs without focus
local connections = require("wayland.connection")
local descriptors = require("linux.descriptors")
local selections = require("wayland.selections")
local system_clipboard = require("clipboard.system_clipboard")

--: extends(connections.Connection, selections.Connection)
--: Options = { connect = Function({}, { Optional(connections.Connection), Optional(String) }), pipes = descriptors.M, wake = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }) }

return function(o)
	--: is(o, Options)
	local function through_wayland()
		local conn = o.connect()
		if not conn then return nil end
		conn:await()
		local seat = conn:global("wl_seat")
		local id = seat and conn:bind(seat, 1)
		local found = id and selections.of_desktop(conn, id, o.pipes, function(fn) o.wake(fn, o.now_ms()) end)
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
	return through_wayland
end
