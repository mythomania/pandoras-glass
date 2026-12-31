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
local connection = require("wayland.connection")
local lists = require("draw.display_list")
local placed = require("window.saved_position")
local places = require("window.window_role")
local popups = require("window.popup")
local region = require("draw.region")
local selections = require("window.data_exchange")
local wayland = require("wayland.window")
local windows = require("window.window")

--: local Inner = wayland.Window
--: local Options = windows.WindowOptions
--: local Event = windows.WindowEvent
--: local Where = places.WindowRole
--: local Connection = connection.Connection
--: OpenWindowFunction = Function({ Connection, Options, Optional(Where), Boolean }, { Optional(Inner), Optional(String) })
--: System = { connect = Function({}, { Optional(Connection), Optional(String) }), open = OpenWindowFunction, now_ms = Function({}, { Number }), wait = Function({ Number }, { Boolean }) }

-- How long to try reconnecting, and the interval between attempts (ms). After a logout, a program that isn't ended otherwise goes on running for this long.
local LONGEST, EACH = 10000, 250
-- If the compositor ends again this soon after a reconnect (ms), this window may be what crashes it, so it doesn't try again.
local TOO_SOON = 5000

-- name: the session's id, as the compositor gave it. place: where the window was last, for compositors that have no sessions.
--: Named = { name = Optional(String), place = Optional(placed.WindowPlacement) }

-- opts for opening the window again with its current size, title and session.
local function remembering(opts, w, h, title, named)
	--: is(opts, Options); is(w, Number); is(h, Number); is(title, String); is(named, Named)
	--: returns(Options)
	local session = opts.session
	local like = nil --: is(like, Optional(windows.WindowSession))
	if session then
		local began = function(name)
			--: is(name, String)
			--: returns()
			named.name = name
			session.on_session_id_received(name)
		end
		local moved = function(place)
			--: is(place, placed.WindowPlacement)
			--: returns()
			named.place = place
			session.on_placement_changed(place)
		end
		like = { desktop_session_id = named.name, on_session_id_received = began, saved_placement = named.place, initial_position = not named.place and session.initial_position or nil, on_placement_changed = moved, on_placement_restored = session.on_placement_restored }
	end
	local again = { title = title, width = w, height = h, min_width = opts.min_width, min_height = opts.min_height, compute_initial_size = nil, constrain_size = opts.constrain_size, session = like, should_report_touch_events = opts.should_report_touch_events,
		is_undecorated_and_transparent = opts.is_undecorated_and_transparent, prefers_floating = opts.prefers_floating }
	--: is(again, Options)
	return again
end

local Lasting = {}
Lasting.__index = Lasting

-- Copies the public fields of the current window.
function Lasting:mirror()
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

function Lasting:lose()
	--: returns(List(Event))
	local inner, now = self.inner, self.system.now_ms()
	self.lost_at, self.look_at = now, now
	self.kept_w, self.kept_h = inner:get_unconstrained_size()
	local events = inner:lose()
	self:mirror()
	return events
end

-- Tries to reconnect. Returns whether it worked.
function Lasting:come_back()
	local system, conn, why = self.system, self.conn, nil
	--: is(why, Optional(String))
	if not conn then
		conn, why = system.connect()
		self.conn = conn
	end
	self.look_at = system.now_ms() + EACH
	if conn and not conn.dead and not conn.is_ready then conn:dispatch(0) end
	if not conn then
		self.why = why
		return false
	elseif conn.dead then
		self.why = conn.dead
		conn:close()
		self.conn = nil
		return false
	elseif not conn.is_ready then return false end
	self.conn = nil
	local inner, problem = system.open(conn, remembering(self.opts, self.kept_w, self.kept_h, self.title, self.named), self.window_role, true)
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
	self:mirror()
	return true
end

function Lasting:poll(timeout_ms)
	--: is(timeout_ms, Number)
	--: returns(List(Event))
	local lost_at, now = self.lost_at, self.system.now_ms()
	if not lost_at then
		local events = self.inner:poll(timeout_ms)
		local back_at = self.back_at
		if is_lost(self.inner.disconnect_reason) and not (back_at and self.system.now_ms() - back_at < TOO_SOON) then
			local left = {}
			--: is(left, List(Event))
			for _, one in ipairs(events) do
				if one.discriminator == "close" then
					-- It's from the lost connection.
				else left[#left + 1] = one end
			end
			for _, one in ipairs(self:lose()) do left[#left + 1] = one end
			return left
		end
		self.disconnect_reason = self.inner.disconnect_reason
		self:mirror()
		return events
	end
	local none = {}
	--: is(none, List(Event))
	if now >= self.look_at or self.conn then
		if self:come_back() then
			return { { discriminator = "decoration", uses_client_side_decorations = self.uses_client_side_decorations }, { discriminator = "scale", scale = self.scale }, { discriminator = "resize", device_width = self.device_width, device_height = self.device_height } }
		elseif not self.conn and now - lost_at >= LONGEST then
			self.disconnect_reason = self.why or "the compositor is gone"
			return { { discriminator = "close" } }
		end
	end
	local left = math.max(0, math.ceil(self.look_at - self.system.now_ms()))
	self.system.wait(timeout_ms < 0 and left or math.min(timeout_ms, left))
	return none
end

function Lasting:get_next_poll_deadline_ms()
	--: returns(Optional(Number))
	if self.lost_at then return self.look_at end
	return self.inner:get_next_poll_deadline_ms()
end

function Lasting:can_draw_frame() return not self.lost_at and self.inner:can_draw_frame() end

function Lasting:present_frame(list, changed)
	--: is(list, lists.DisplayList); is(changed, List(region.PixelBounds))
	--: returns()
	if not self.lost_at then self.inner:present_frame(list, changed) end
end

function Lasting:close()
	-- lose() has closed it already.
	if not self.lost_at then self.inner:close() end
	if self.conn then self.conn:close() end
end

-- Set again after reconnecting ---------------------------------------------------------------

function Lasting:set_title(title)
	--: is(title, String)
	--: returns()
	self.title = title
	if not self.lost_at then self.inner:set_title(title) end
end

function Lasting:set_cursor_shape(shape)
	--: is(shape, windows.MouseCursorShape)
	--: returns()
	self.shape = shape
	if not self.lost_at then self.inner:set_cursor_shape(shape) end
end

function Lasting:hide_cursor()
	self.shape = nil
	if not self.lost_at then self.inner:hide_cursor() end
end

function Lasting:set_input_region(rects)
	--: is(rects, List(lists.LogicalRect))
	--: returns()
	self.taking = rects
	if not self.lost_at then self.inner:set_input_region(rects) end
end

function Lasting:reset_input_region()
	--: returns()
	self.taking = nil
	if not self.lost_at then self.inner:reset_input_region() end
end

function Lasting:set_borderless(whether)
	--: is(whether, Boolean)
	--: returns()
	self.is_edgeless = whether
	if not self.lost_at then self.inner:set_borderless(whether) end
end

function Lasting:set_aspect_ratio_lock(whether)
	--: is(whether, Boolean)
	--: returns()
	self.keeps_shape = whether
	if not self.lost_at then self.inner:set_aspect_ratio_lock(whether) end
end

-- Not kept -------------------------------------------------------------

local GONE = "the compositor is gone"

function Lasting:set_window_role(where)
	--: is(where, Where)
	--: returns(Boolean, Optional(String))
	if self.lost_at then return false, GONE end
	local can, why = self.inner:set_window_role(where)
	self:mirror()
	return can, why
end

function Lasting:find_role_error(where)
	--: is(where, Where)
	--: returns(Optional(String))
	if self.lost_at then return GONE end
	return self.inner:find_role_error(where)
end

function Lasting:resize(w, h)
	--: is(w, Number); is(h, Number)
	--: returns(Boolean)
	if self.lost_at then return false end
	local did = self.inner:resize(w, h)
	self:mirror()
	return did
end

function Lasting:open_popup(place)
	--: is(place, popups.PopupPlacement)
	--: returns(Optional(popups.Popup), Optional(String))
	if self.lost_at then return nil, GONE end
	return self.inner:open_popup(place)
end

function Lasting:create_activation_token()
	--: returns(Optional(String))
	if self.lost_at then return nil end
	return self.inner:create_activation_token()
end

function Lasting:set_background_blur(rounded_rects)
	--: is(rounded_rects, List(popups.RoundedRect))
	--: returns(Boolean)
	return not self.lost_at and self.inner:set_background_blur(rounded_rects)
end

function Lasting:set_pinned_gaps(left, top)
	--: is(left, Number); is(top, Number)
	--: returns()
	if not self.lost_at then self.inner:set_pinned_gaps(left, top) end
end
function Lasting:list_visible_popups()
	--: returns(List(windows.VisiblePopup))
	if self.lost_at then return {} end
	return self.inner:list_visible_popups()
end

function Lasting:begin_move() return not self.lost_at and self.inner:begin_move() end

function Lasting:start_drag(offered, icon, popup)
	--: is(offered, selections.DataSource); is(icon, Optional(windows.DragIcon)); is(popup, Optional(popups.Popup))
	--: returns(Boolean)
	return not self.lost_at and self.inner:start_drag(offered, icon, popup)
end

function Lasting:get_data_offer(which)
	--: is(which, selections.SelectionName)
	--: returns(Optional(selections.DataOffer))
	if self.lost_at then return nil end
	return self.inner:get_data_offer(which)
end

function Lasting:read_clipboard_text(which, fn)
	--: is(which, selections.SelectionName); is(fn, Function({ Optional(String) }, {}))
	--: returns()
	if self.lost_at then return fn(nil) end
	self.inner:read_clipboard_text(which, fn)
end

function Lasting:set_focused_text_field(state)
	--: is(state, Optional(windows.FocusedTextField))
	--: returns()
	if not self.lost_at then self.inner:set_focused_text_field(state) end
end

function Lasting:set_data_source(which, offered)
	--: is(which, selections.SelectionName); is(offered, selections.DataSource)
	--: returns()
	if not self.lost_at then self.inner:set_data_source(which, offered) end
end

function Lasting:clear_selection(selection_name)
	--: is(selection_name, selections.SelectionName)
	--: returns()
	if not self.lost_at then self.inner:clear_selection(selection_name) end
end

function Lasting:get_available_size()
	--: returns(Optional(Number), Optional(Number))
	return self.inner:get_available_size()
end
function Lasting:get_available_popup_size(can_span_monitors)
	--: is(can_span_monitors, Boolean)
	--: returns(Optional(Number), Optional(Number))
	return self.inner:get_available_popup_size(can_span_monitors)
end
function Lasting:get_unconstrained_size()
	--: returns(Number, Number)
	return self.inner:get_unconstrained_size()
end
function Lasting:get_pressed_modifiers()
	--: returns(selections.PressedModifiers)
	return self.inner:get_pressed_modifiers()
end
function Lasting:discard_saved_position() self.inner:discard_saved_position() end
function Lasting:report_placement_change()
	if not self.lost_at then self.inner:report_placement_change() end
end
function Lasting:move_and_resize(within, cannot)
	--: is(within, windows.WindowRectCallback); is(cannot, Function({}, {}))
	--: returns()
	if self.lost_at then return cannot() end
	self.inner:move_and_resize(within, cannot)
end
function Lasting:switch_to_window()
	if not self.lost_at then self.inner:switch_to_window() end
end
function Lasting:request_activation(token)
	--: is(token, String)
	--: returns()
	if not self.lost_at then self.inner:request_activation(token) end
end
function Lasting:set_maximized(is_maximized)
	--: is(is_maximized, Boolean)
	--: returns()
	self.inner:set_maximized(is_maximized)
end
function Lasting:toggle_maximized()
	--: returns()
	self.inner:toggle_maximized()
end
function Lasting:show_window_menu(x, y)
	--: is(x, Number); is(y, Number)
	--: returns()
	self.inner:show_window_menu(x, y)
end
function Lasting:begin_resize(edge, shape)
	--: is(edge, windows.ResizeEdge); is(shape, Optional(Number))
	--: returns()
	self.inner:begin_resize(edge, shape)
end
--: extends(Lasting, windows.Window)

return function(system, opts, where)
	--: is(system, System)
	--: is(opts, Options)
	--: is(where, Optional(Where))
	local session = opts.session
	local named = { name = session and session.desktop_session_id, place = session and session.saved_placement }
	--: is(named, Named)
	local first = remembering(opts, opts.width, opts.height, opts.title, named)
	first.compute_initial_size = opts.compute_initial_size
	local conn, reason = system.connect()
	if not conn then return nil, reason end
	local inner, why = system.open(conn, first, where, false)
	if not inner then return nil, why end
	-- shape: of the cursor, nil: hidden. lost_at: when the connection ended, nil while connected. look_at: when to try next. conn: one that isn't ready yet. back_at: when it last reconnected
	local self = setmetatable({ conn = nil, system = system, opts = opts, inner = inner, title = opts.title, named = named, shape = "default", taking = nil,
		is_edgeless = false, keeps_shape = false, lost_at = nil, back_at = nil, look_at = 0, kept_w = opts.width, kept_h = opts.height, why = nil, disconnect_reason = nil,
		device_width = inner.device_width, device_height = inner.device_height, scale = inner.scale, uses_client_side_decorations = inner.uses_client_side_decorations, needs_client_side_resize_edges = inner.needs_client_side_resize_edges, is_size_determined_by_desktop = inner.is_size_determined_by_desktop, can_blur = inner.can_blur,
		is_maximized = inner.is_maximized, window_role = inner.window_role, tag = inner.tag, is_waiting_for_screen = inner.is_waiting_for_screen }, Lasting)
	--: is(self.shape, Optional(windows.MouseCursorShape)); is(self.taking, Optional(List(lists.LogicalRect))); is(self.why, Optional(String)); is(self.disconnect_reason, Optional(String))
	--: is(self.conn, Optional(Connection)); is(self.lost_at, Optional(Number)); is(self.back_at, Optional(Number))
	return self
end
