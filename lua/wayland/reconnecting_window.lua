-- A window that survives a compositor restart: when the connection ends without
-- a protocol error, it reconnects and opens the window again. The program keeps
-- the same Window object and only sees events.
--
--   lasting(system, opts, where) -> a Window (window.window), or nil and why
--     system: { connect, open, now_ms, wait }
--       connect() -> wayland.connection, or nil and why. It can still be connecting
--       open(conn, opts, where, again) -> a window (wayland.window), or nil and why. again: whether the compositor has restarted since the last call
--       wait(ms): as in linux.sockets, whole numbers
--     opts, where: as window.window has them
--
-- While disconnected, ready() is false and there are no events. Size, title,
-- cursor, input region and session are set again after reconnecting. Popups are
-- closed, and clipboard contents offered by this window are lost. If the
-- compositor isn't back in time, the window gets a "close" event, with the reason
-- in `dead`.
--
-- KWin's wrapper process keeps the socket open while KWin restarts
-- (kwin/src/helpers/wayland_wrapper), so connecting works at once, and the answer
-- comes when KWin runs again. The window waits for it in poll() without blocking,
-- and without a time limit: when KWin gives up, the connection ends.
local connections = require("wayland.connection")
local display_lists = require("draw.display_list")
local saved_positions = require("window.saved_position")
local window_roles = require("window.window_role")
local popups = require("window.popup")
local region = require("draw.region")
local data_exchange = require("window.data_exchange")
local wayland = require("wayland.window")
local windows = require("window.window")

--: local Inner = wayland.Window
--: local Options = windows.WindowOptions
--: local Event = windows.WindowEvent
--: local Where = window_roles.WindowRole
--: local Connection = connections.Connection
--: OpenWindowFunction = Function({ Connection, Options, Optional(Where), Boolean }, { Optional(Inner), Optional(String) })
--: System = { connect = Function({}, { Optional(Connection), Optional(String) }), open = OpenWindowFunction, now_ms = Function({}, { Number }), wait = Function({ Number }, { Boolean }) }

-- How long to try reconnecting, and the interval between attempts (ms). After a logout, a program that isn't ended otherwise goes on running for this long.
local RECONNECT_TIMEOUT_MS, RECONNECT_INTERVAL_MS = 10000, 250
-- If the compositor ends again this soon after a reconnect (ms), this window may be what crashes it, so it doesn't try again.
local MIN_CONNECTED_MS = 5000

-- name: the session's id, as the compositor gave it. place: where the window was last, for compositors that have no sessions.
--: SessionState = { desktop_session_id = Optional(String), placement = Optional(saved_positions.WindowPlacement) }

-- opts for opening the window again with its current size, title and session.
local function create_reopen_options(options, width, height, title, session_state)
	--: is(options, Options); is(width, Number); is(height, Number); is(title, String); is(session_state, SessionState)
	--: returns(Options)
	local session = options.session
	local like = nil --: is(like, Optional(windows.WindowSession))
	if session then
		local began = function(name)
			--: is(name, String)
			--: returns()
			session_state.desktop_session_id = name
			session.on_session_id_received(name)
		end
		local moved = function(place)
			--: is(place, saved_positions.WindowPlacement)
			--: returns()
			session_state.placement = place
			session.on_placement_changed(place)
		end
		like = { desktop_session_id = session_state.desktop_session_id, on_session_id_received = began, saved_placement = session_state.placement, initial_position = not session_state.placement and session.initial_position or nil, on_placement_changed = moved, on_placement_restored = session.on_placement_restored }
	end
	local again = { title = title, width = width, height = height, min_width = options.min_width, min_height = options.min_height, compute_initial_size = nil, constrain_size = options.constrain_size, session = like, should_report_touch_events = options.should_report_touch_events,
		is_undecorated_and_transparent = options.is_undecorated_and_transparent, prefers_floating = options.prefers_floating }
	--: is(again, Options)
	return again
end

local ReconnectingWindow = {}
ReconnectingWindow.__index = ReconnectingWindow

-- Copies the public fields of the current window.
function ReconnectingWindow:copy_public_fields()
	local inner = self.inner
	self.device_width, self.device_height, self.scale, self.uses_client_side_decorations, self.needs_client_side_resize_edges = inner.device_width, inner.device_height, inner.scale, inner.uses_client_side_decorations, inner.needs_client_side_resize_edges
	self.is_size_determined_by_desktop, self.can_blur, self.is_maximized, self.window_role = inner.is_size_determined_by_desktop, inner.can_blur, inner.is_maximized, inner.window_role
	self.tag = inner.tag
	self.is_waiting_for_screen = inner.is_waiting_for_screen or self.lost_at ~= nil
end

-- A protocol error is a bug on our side and would only happen again.
local function is_lost(why)
	--: is(why, Optional(String))
	--: returns(Boolean)
	return why ~= nil and not why:find("^Wayland error")
end

function ReconnectingWindow:handle_disconnect()
	--: returns(List(Event))
	local inner, now = self.inner, self.system.now_ms()
	self.lost_at, self.look_at = now, now
	self.kept_w, self.kept_h = inner:get_unconstrained_size()
	local events = inner:close_after_disconnect()
	self:copy_public_fields()
	return events
end

-- Tries to reconnect. Returns whether it worked.
function ReconnectingWindow:try_reconnect()
	local system, connection, why = self.system, self.connection, nil
	--: is(why, Optional(String))
	if not connection then
		connection, why = system.connect()
		self.connection = connection
	end
	self.look_at = system.now_ms() + RECONNECT_INTERVAL_MS
	if connection and not connection.disconnect_reason and not connection.is_ready then connection:dispatch_events(0) end
	if not connection then
		self.why = why
		return false
	elseif connection.disconnect_reason then
		self.why = connection.disconnect_reason
		connection:close()
		self.connection = nil
		return false
	elseif not connection.is_ready then return false end
	self.connection = nil
	local inner, problem = system.open(connection, create_reopen_options(self.opts, self.kept_w, self.kept_h, self.title, self.named), self.window_role, true)
	if not inner then
		self.why = problem
		return false
	end
	self.inner, self.lost_at, self.back_at = inner, nil, self.system.now_ms()
	local shape, rects = self.shape, self.taking
	if shape then inner:set_cursor_shape(shape) else inner:hide_cursor() end
	if rects then inner:set_input_region(rects) end
	if self.is_edgeless then inner:set_borderless(true) end
	if self.keeps_shape then inner:set_aspect_ratio_lock(true) end
	self:copy_public_fields()
	return true
end

function ReconnectingWindow:poll(timeout_ms)
	--: is(timeout_ms, Number)
	--: returns(List(Event))
	local lost_at, now = self.lost_at, self.system.now_ms()
	if not lost_at then
		local events = self.inner:poll(timeout_ms)
		local back_at = self.back_at
		if is_lost(self.inner.disconnect_reason) and not (back_at and self.system.now_ms() - back_at < MIN_CONNECTED_MS) then
			local left = {}
			--: is(left, List(Event))
			for _, one in ipairs(events) do
				if one.discriminator == "close" then
					-- It's from the lost connection.
				else left[#left + 1] = one end
			end
			for _, one in ipairs(self:handle_disconnect()) do left[#left + 1] = one end
			return left
		end
		self.disconnect_reason = self.inner.disconnect_reason
		self:copy_public_fields()
		return events
	end
	local none = {}
	--: is(none, List(Event))
	if now >= self.look_at or self.connection then
		if self:try_reconnect() then
			return { { discriminator = "decoration", uses_client_side_decorations = self.uses_client_side_decorations }, { discriminator = "scale", scale = self.scale }, { discriminator = "resize", device_width = self.device_width, device_height = self.device_height } }
		elseif not self.connection and now - lost_at >= RECONNECT_TIMEOUT_MS then
			self.disconnect_reason = self.why or "the compositor is gone"
			return { { discriminator = "close" } }
		end
	end
	local left = math.max(0, math.ceil(self.look_at - self.system.now_ms()))
	self.system.wait(timeout_ms < 0 and left or math.min(timeout_ms, left))
	return none
end

function ReconnectingWindow:get_next_poll_deadline_ms()
	--: returns(Optional(Number))
	if self.lost_at then return self.look_at end
	return self.inner:get_next_poll_deadline_ms()
end

function ReconnectingWindow:can_draw_frame() return not self.lost_at and self.inner:can_draw_frame() end

function ReconnectingWindow:present_frame(list, changed)
	--: is(list, display_lists.DisplayList); is(changed, List(region.PixelBounds))
	--: returns()
	if not self.lost_at then self.inner:present_frame(list, changed) end
end

function ReconnectingWindow:close()
	-- lose() has closed it already.
	if not self.lost_at then self.inner:close() end
	if self.connection then self.connection:close() end
end

-- Set again after reconnecting ---------------------------------------------------------------

function ReconnectingWindow:set_title(title)
	--: is(title, String)
	--: returns()
	self.title = title
	if not self.lost_at then self.inner:set_title(title) end
end

function ReconnectingWindow:set_cursor_shape(shape)
	--: is(shape, windows.MouseCursorShape)
	--: returns()
	self.shape = shape
	if not self.lost_at then self.inner:set_cursor_shape(shape) end
end

function ReconnectingWindow:hide_cursor()
	self.shape = nil
	if not self.lost_at then self.inner:hide_cursor() end
end

function ReconnectingWindow:set_input_region(rects)
	--: is(rects, List(display_lists.LogicalRect))
	--: returns()
	self.taking = rects
	if not self.lost_at then self.inner:set_input_region(rects) end
end

function ReconnectingWindow:reset_input_region()
	--: returns()
	self.taking = nil
	if not self.lost_at then self.inner:reset_input_region() end
end

function ReconnectingWindow:set_borderless(whether)
	--: is(whether, Boolean)
	--: returns()
	self.is_edgeless = whether
	if not self.lost_at then self.inner:set_borderless(whether) end
end

function ReconnectingWindow:set_aspect_ratio_lock(whether)
	--: is(whether, Boolean)
	--: returns()
	self.keeps_shape = whether
	if not self.lost_at then self.inner:set_aspect_ratio_lock(whether) end
end

-- Not kept -------------------------------------------------------------

local DISCONNECTED_ERROR = "the compositor is gone"

function ReconnectingWindow:set_window_role(where)
	--: is(where, Where)
	--: returns(Boolean, Optional(String))
	if self.lost_at then return false, DISCONNECTED_ERROR end
	local can, why = self.inner:set_window_role(where)
	self:copy_public_fields()
	return can, why
end

function ReconnectingWindow:find_role_error(where)
	--: is(where, Where)
	--: returns(Optional(String))
	if self.lost_at then return DISCONNECTED_ERROR end
	return self.inner:find_role_error(where)
end

function ReconnectingWindow:resize(w, h)
	--: is(w, Number); is(h, Number)
	--: returns(Boolean)
	if self.lost_at then return false end
	local did = self.inner:resize(w, h)
	self:copy_public_fields()
	return did
end

function ReconnectingWindow:open_popup(place)
	--: is(place, popups.PopupPlacement)
	--: returns(Optional(popups.Popup), Optional(String))
	if self.lost_at then return nil, DISCONNECTED_ERROR end
	return self.inner:open_popup(place)
end

function ReconnectingWindow:create_activation_token()
	--: returns(Optional(String))
	if self.lost_at then return nil end
	return self.inner:create_activation_token()
end

function ReconnectingWindow:set_background_blur(rounded_rects)
	--: is(rounded_rects, List(popups.RoundedRect))
	--: returns(Boolean)
	return not self.lost_at and self.inner:set_background_blur(rounded_rects)
end

function ReconnectingWindow:set_pinned_gaps(left, top)
	--: is(left, Number); is(top, Number)
	--: returns()
	if not self.lost_at then self.inner:set_pinned_gaps(left, top) end
end
function ReconnectingWindow:list_visible_popups()
	--: returns(List(windows.VisiblePopup))
	if self.lost_at then return {} end
	return self.inner:list_visible_popups()
end

function ReconnectingWindow:begin_move() return not self.lost_at and self.inner:begin_move() end

function ReconnectingWindow:start_drag(offered, icon, popup)
	--: is(offered, data_exchange.DataSource); is(icon, Optional(windows.DragIcon)); is(popup, Optional(popups.Popup))
	--: returns(Boolean)
	return not self.lost_at and self.inner:start_drag(offered, icon, popup)
end

function ReconnectingWindow:get_data_offer(which)
	--: is(which, data_exchange.SelectionName)
	--: returns(Optional(data_exchange.DataOffer))
	if self.lost_at then return nil end
	return self.inner:get_data_offer(which)
end

function ReconnectingWindow:read_clipboard_text(which, fn)
	--: is(which, data_exchange.SelectionName); is(fn, Function({ Optional(String) }, {}))
	--: returns()
	if self.lost_at then return fn(nil) end
	self.inner:read_clipboard_text(which, fn)
end

function ReconnectingWindow:set_focused_text_field(state)
	--: is(state, Optional(windows.FocusedTextField))
	--: returns()
	if not self.lost_at then self.inner:set_focused_text_field(state) end
end

function ReconnectingWindow:set_data_source(which, offered)
	--: is(which, data_exchange.SelectionName); is(offered, data_exchange.DataSource)
	--: returns()
	if not self.lost_at then self.inner:set_data_source(which, offered) end
end

function ReconnectingWindow:clear_selection(selection_name)
	--: is(selection_name, data_exchange.SelectionName)
	--: returns()
	if not self.lost_at then self.inner:clear_selection(selection_name) end
end

function ReconnectingWindow:get_available_size()
	--: returns(Optional(Number), Optional(Number))
	return self.inner:get_available_size()
end
function ReconnectingWindow:get_available_popup_size(can_span_monitors)
	--: is(can_span_monitors, Boolean)
	--: returns(Optional(Number), Optional(Number))
	return self.inner:get_available_popup_size(can_span_monitors)
end
function ReconnectingWindow:get_unconstrained_size()
	--: returns(Number, Number)
	return self.inner:get_unconstrained_size()
end
function ReconnectingWindow:get_pressed_modifiers()
	--: returns(data_exchange.PressedModifiers)
	return self.inner:get_pressed_modifiers()
end
function ReconnectingWindow:discard_saved_position() self.inner:discard_saved_position() end
function ReconnectingWindow:report_placement_change()
	if not self.lost_at then self.inner:report_placement_change() end
end
function ReconnectingWindow:move_and_resize(within, cannot)
	--: is(within, windows.WindowRectCallback); is(cannot, Function({}, {}))
	--: returns()
	if self.lost_at then return cannot() end
	self.inner:move_and_resize(within, cannot)
end
function ReconnectingWindow:switch_to_window()
	if not self.lost_at then self.inner:switch_to_window() end
end
function ReconnectingWindow:request_activation(token)
	--: is(token, String)
	--: returns()
	if not self.lost_at then self.inner:request_activation(token) end
end
function ReconnectingWindow:set_maximized(is_maximized)
	--: is(is_maximized, Boolean)
	--: returns()
	self.inner:set_maximized(is_maximized)
end
function ReconnectingWindow:toggle_maximized()
	--: returns()
	self.inner:toggle_maximized()
end
function ReconnectingWindow:show_window_menu(x, y)
	--: is(x, Number); is(y, Number)
	--: returns()
	self.inner:show_window_menu(x, y)
end
function ReconnectingWindow:begin_resize(edge, shape)
	--: is(edge, windows.ResizeEdge); is(shape, Optional(Number))
	--: returns()
	self.inner:begin_resize(edge, shape)
end
--: extends(ReconnectingWindow, windows.Window)

return function(system, opts, where)
	--: is(system, System)
	--: is(opts, Options)
	--: is(where, Optional(Where))
	local session = opts.session
	local named = { desktop_session_id = session and session.desktop_session_id, placement = session and session.saved_placement }
	--: is(named, SessionState)
	local first = create_reopen_options(opts, opts.width, opts.height, opts.title, named)
	first.compute_initial_size = opts.compute_initial_size
	local connection, reason = system.connect()
	if not connection then return nil, reason end
	local inner, why = system.open(connection, first, where, false)
	if not inner then return nil, why end
	-- shape: of the cursor, nil: hidden. lost_at: when the connection ended, nil while connected. look_at: when to try next. conn: one that isn't ready yet. back_at: when it last reconnected
	local self = setmetatable({ connection = nil, system = system, opts = opts, inner = inner, title = opts.title, named = named, shape = "default", taking = nil,
		is_edgeless = false, keeps_shape = false, lost_at = nil, back_at = nil, look_at = 0, kept_w = opts.width, kept_h = opts.height, why = nil, disconnect_reason = nil,
		device_width = inner.device_width, device_height = inner.device_height, scale = inner.scale, uses_client_side_decorations = inner.uses_client_side_decorations, needs_client_side_resize_edges = inner.needs_client_side_resize_edges, is_size_determined_by_desktop = inner.is_size_determined_by_desktop, can_blur = inner.can_blur,
		is_maximized = inner.is_maximized, window_role = inner.window_role, tag = inner.tag, is_waiting_for_screen = inner.is_waiting_for_screen }, ReconnectingWindow)
	--: is(self.shape, Optional(windows.MouseCursorShape)); is(self.taking, Optional(List(display_lists.LogicalRect))); is(self.why, Optional(String)); is(self.disconnect_reason, Optional(String))
	--: is(self.connection, Optional(Connection)); is(self.lost_at, Optional(Number)); is(self.back_at, Optional(Number))
	return self
end
