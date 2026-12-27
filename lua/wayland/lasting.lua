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
local lists = require("draw.list")
local placed = require("window.placed")
local places = require("window.places")
local popups = require("window.popup")
local region = require("draw.region")
local selections = require("window.selections")
local wayland = require("wayland.window")
local windows = require("window.window")

--: local Inner = wayland.Window
--: local Options = windows.Options
--: local Event = windows.Event
--: local Where = places.Where
--: local Connection = connection.Connection
--: Open = Function({ Connection, Options, Optional(Where), Boolean }, { Optional(Inner), Optional(String) })
--: System = { connect = Function({}, { Optional(Connection), Optional(String) }), open = Open, now_ms = Function({}, { Number }), wait = Function({ Number }, { Boolean }) }

-- How long to try reconnecting, and the interval between attempts (ms). After a logout, a program that isn't ended otherwise goes on running for this long.
local LONGEST, EACH = 10000, 250
-- If the compositor ends again this soon after a reconnect (ms), this window may be what crashes it, so it doesn't try again.
local TOO_SOON = 5000

-- name: the session's id, as the compositor gave it. place: where the window was last, for compositors that have no sessions.
--: Named = { name = Optional(String), place = Optional(placed.Place) }

-- opts for opening the window again with its current size, title and session.
local function remembering(opts, w, h, title, named)
	--: is(opts, Options); is(w, Number); is(h, Number); is(title, String); is(named, Named)
	local session = opts.session
	local like = nil --: is(like, Optional(windows.Session))
	if session then
		local began = function(name)
			--: is(name, String)
			named.name = name
			session.began(name)
		end
		local moved = function(place)
			--: is(place, placed.Place)
			named.place = place
			session.moved(place)
		end
		like = { id = named.name, began = began, place = named.place, spot = not named.place and session.spot or nil, moved = moved, restored = session.restored }
	end
	local again = { title = title, width = w, height = h, min_width = opts.min_width, min_height = opts.min_height, size = nil, fit = opts.fit, session = like, touch = opts.touch,
		bare = opts.bare, floats = opts.floats }
	--: is(again, Options)
	return again
end

local Lasting = {}
Lasting.__index = Lasting

-- Copies the public fields of the current window.
function Lasting:mirror()
	local inner = self.inner
	self.w, self.h, self.scale, self.csd, self.own_edges = inner.w, inner.h, inner.scale, inner.csd, inner.own_edges
	self.constrained, self.can_blur, self.maximized, self.where = inner.constrained, inner.can_blur, inner.maximized, inner.where
	self.tag = inner.tag
	self.is_waiting = inner.is_waiting or self.lost_at ~= nil
end

-- A protocol error is a bug on our side and would only happen again.
local function is_lost(why)
	--: is(why, Optional(String))
	return why ~= nil and not why:find("^Wayland error")
end

function Lasting:lose()
	local inner, now = self.inner, self.system.now_ms()
	self.lost_at, self.look_at = now, now
	self.kept_w, self.kept_h = inner:own_size()
	local events = inner:lose()
	self:mirror()
	return events
end
--: is_function(Lasting.lose, { Lasting }, { List(Event) })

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
	local inner, problem = system.open(conn, remembering(self.opts, self.kept_w, self.kept_h, self.title, self.named), self.where, true)
	if not inner then
		self.why = problem
		return false
	end
	self.inner, self.lost_at, self.back_at = inner, nil, self.system.now_ms()
	local shape, rects = self.shape, self.taking
	if shape then inner:set_cursor(shape) else inner:hide_cursor() end
	if rects then inner:takes(rects) end
	if self.is_edgeless then inner:edgeless(true) end
	if self.keeps_shape then inner:keep_shape(true) end
	self:mirror()
	return true
end

function Lasting:poll(timeout_ms)
	--: is(timeout_ms, Number)
	local lost_at, now = self.lost_at, self.system.now_ms()
	if not lost_at then
		local events = self.inner:poll(timeout_ms)
		local back_at = self.back_at
		if is_lost(self.inner.dead) and not (back_at and self.system.now_ms() - back_at < TOO_SOON) then
			local left = {}
			--: is(left, List(Event))
			for _, one in ipairs(events) do
				if one.type == "close" then
					-- It's from the lost connection.
				else left[#left + 1] = one end
			end
			for _, one in ipairs(self:lose()) do left[#left + 1] = one end
			return left
		end
		self.dead = self.inner.dead
		self:mirror()
		return events
	end
	local none = {}
	--: is(none, List(Event))
	if now >= self.look_at or self.conn then
		if self:come_back() then
			return { { type = "decoration", csd = self.csd }, { type = "scale", scale = self.scale }, { type = "resize", w = self.w, h = self.h } }
		elseif not self.conn and now - lost_at >= LONGEST then
			self.dead = self.why or "the compositor is gone"
			return { { type = "close" } }
		end
	end
	local left = math.max(0, math.ceil(self.look_at - self.system.now_ms()))
	self.system.wait(timeout_ms < 0 and left or math.min(timeout_ms, left))
	return none
end
--: is_function(Lasting.poll, { Lasting, Number }, { List(Event) })

function Lasting:deadline()
	if self.lost_at then return self.look_at end
	return self.inner:deadline()
end
--: is_function(Lasting.deadline, { Lasting }, { Optional(Number) })

function Lasting:ready() return not self.lost_at and self.inner:ready() end

function Lasting:show(list, changed)
	--: is(list, lists.DisplayList); is(changed, List(region.Rect))
	if not self.lost_at then self.inner:show(list, changed) end
end

function Lasting:close()
	-- lose() has closed it already.
	if not self.lost_at then self.inner:close() end
	if self.conn then self.conn:close() end
end

-- Set again after reconnecting ---------------------------------------------------------------

function Lasting:set_title(title)
	--: is(title, String)
	self.title = title
	if not self.lost_at then self.inner:set_title(title) end
end

function Lasting:set_cursor(shape)
	--: is(shape, String)
	self.shape = shape
	if not self.lost_at then self.inner:set_cursor(shape) end
end

function Lasting:hide_cursor()
	self.shape = nil
	if not self.lost_at then self.inner:hide_cursor() end
end

function Lasting:takes(rects)
	--: is(rects, Optional(List(popups.Rect)))
	self.taking = rects
	if not self.lost_at then self.inner:takes(rects) end
end

function Lasting:edgeless(whether)
	--: is(whether, Boolean)
	self.is_edgeless = whether
	if not self.lost_at then self.inner:edgeless(whether) end
end

function Lasting:keep_shape(whether)
	--: is(whether, Boolean)
	self.keeps_shape = whether
	if not self.lost_at then self.inner:keep_shape(whether) end
end

-- Not kept -------------------------------------------------------------

local GONE = "the compositor is gone"

function Lasting:put(where)
	--: is(where, Where)
	if self.lost_at then return false, GONE end
	local can, why = self.inner:put(where)
	self:mirror()
	return can, why
end
--: is_function(Lasting.put, { Lasting, Where }, { Boolean, Optional(String) })

function Lasting:problem_with(where)
	--: is(where, Where)
	if self.lost_at then return GONE end
	return self.inner:problem_with(where)
end
--: is_function(Lasting.problem_with, { Lasting, Where }, { Optional(String) })

function Lasting:resize(w, h)
	--: is(w, Number); is(h, Number)
	if self.lost_at then return false end
	local did = self.inner:resize(w, h)
	self:mirror()
	return did
end

function Lasting:open_popup(place)
	--: is(place, popups.Place)
	if self.lost_at then return nil, GONE end
	return self.inner:open_popup(place)
end
--: is_function(Lasting.open_popup, { Lasting, popups.Place }, { Optional(popups.Popup), Optional(String) })

function Lasting:ask_to_show()
	if self.lost_at then return nil end
	return self.inner:ask_to_show()
end
--: is_function(Lasting.ask_to_show, { Lasting }, { Optional(String) })

function Lasting:blur(w, h, round)
	--: is(w, Optional(Number)); is(h, Number); is(round, Number)
	return not self.lost_at and self.inner:blur(w, h, round)
end

function Lasting:shift(left, top)
	--: is(left, Number); is(top, Number)
	if not self.lost_at then self.inner:shift(left, top) end
end
function Lasting:popups_shown()
	if self.lost_at then return {} end
	return self.inner:popups_shown()
end
--: is_function(Lasting.popups_shown, { Lasting }, { List(windows.PopupShown) })

function Lasting:begin_move() return not self.lost_at and self.inner:begin_move() end

function Lasting:drag(offered, icon, popup)
	--: is(offered, selections.Offered); is(icon, Optional(windows.Icon)); is(popup, Optional(popups.Popup))
	return not self.lost_at and self.inner:drag(offered, icon, popup)
end

function Lasting:given(which)
	--: is(which, String)
	if self.lost_at then return nil end
	return self.inner:given(which)
end
--: is_function(Lasting.given, { Lasting, String }, { Optional(selections.Given) })

function Lasting:get_clipboard(which, fn)
	--: is(which, String); is(fn, Function({ Optional(String) }, {}))
	if self.lost_at then return fn(nil) end
	self.inner:get_clipboard(which, fn)
end

function Lasting:set_text_input(state)
	--: is(state, Optional(windows.Field))
	if not self.lost_at then self.inner:set_text_input(state) end
end

function Lasting:set_clipboard(which, text)
	--: is(which, String); is(text, Optional(String))
	if not self.lost_at then self.inner:set_clipboard(which, text) end
end

function Lasting:offer(which, offered)
	--: is(which, String); is(offered, Optional(selections.Offered))
	if not self.lost_at then self.inner:offer(which, offered) end
end

function Lasting:room() return self.inner:room() end
--: is_function(Lasting.room, { Lasting }, { Optional(Number), Optional(Number) })
function Lasting:own_size() return self.inner:own_size() end
--: is_function(Lasting.own_size, { Lasting }, { Number, Number })
function Lasting:modifiers() return self.inner:modifiers() end
--: is_function(Lasting.modifiers, { Lasting }, { Boolean, Boolean, Boolean, Boolean })
function Lasting:forget() self.inner:forget() end
function Lasting:tell_place()
	if not self.lost_at then self.inner:tell_place() end
end
function Lasting:reshape(within, cannot)
	--: is(within, windows.Within); is(cannot, Function({}, {}))
	if self.lost_at then return cannot() end
	self.inner:reshape(within, cannot)
end
function Lasting:go_to()
	if not self.lost_at then self.inner:go_to() end
end
function Lasting:come_forward(token)
	--: is(token, String)
	if not self.lost_at then self.inner:come_forward(token) end
end
function Lasting:maximize(whether)
	--: is(whether, Optional(Boolean))
	self.inner:maximize(whether)
end
function Lasting:show_menu(x, y)
	--: is(x, Number); is(y, Number)
	self.inner:show_menu(x, y)
end
function Lasting:begin_resize(edge, shape)
	--: is(edge, String); is(shape, Optional(Number))
	self.inner:begin_resize(edge, shape)
end
--: extends(Lasting, windows.Window)

return function(system, opts, where)
	--: is(system, System)
	--: is(opts, Options)
	--: is(where, Optional(Where))
	local session = opts.session
	local named = { name = session and session.id, place = session and session.place }
	--: is(named, Named)
	local first = remembering(opts, opts.width, opts.height, opts.title, named)
	first.size = opts.size
	local conn, reason = system.connect()
	if not conn then return nil, reason end
	local inner, why = system.open(conn, first, where, false)
	if not inner then return nil, why end
	-- shape: of the cursor, nil: hidden. lost_at: when the connection ended, nil while connected. look_at: when to try next. conn: one that isn't ready yet. back_at: when it last reconnected
	local self = setmetatable({ conn = nil, system = system, opts = opts, inner = inner, title = opts.title, named = named, shape = "default", taking = nil,
		is_edgeless = false, keeps_shape = false, lost_at = nil, back_at = nil, look_at = 0, kept_w = opts.width, kept_h = opts.height, why = nil, dead = nil,
		w = inner.w, h = inner.h, scale = inner.scale, csd = inner.csd, own_edges = inner.own_edges, constrained = inner.constrained, can_blur = inner.can_blur,
		maximized = inner.maximized, where = inner.where, tag = inner.tag, is_waiting = inner.is_waiting }, Lasting)
	--: is(self.shape, Optional(String)); is(self.taking, Optional(List(popups.Rect))); is(self.why, Optional(String)); is(self.dead, Optional(String))
	--: is(self.conn, Optional(Connection)); is(self.lost_at, Optional(Number)); is(self.back_at, Optional(Number))
	return self
end
