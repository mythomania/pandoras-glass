-- Input methods over D-Bus, for Wayland compositors without text-input-v3:
-- fcitx5 (org.fcitx.Fcitx.InputMethod1 / InputContext1 on the session bus)
-- when its service is running, else IBus (org.freedesktop.IBus on its own
-- bus). Interfaces as fcitx5's dbusfrontend and fcitx5-gtk, and ibus's
-- bus/inputcontext.c and client/gtk3, define and use them.
--
--   new(system, callbacks) -> im
--     system: { program (the name input methods know this program by),
--       now_ms(), session_bus() and ibus() -> a connection of dbus.polled_connection to
--       the session bus and to IBus's, or nil }
--     callbacks: { on_ime(event) (the fields of a window's `ime` event:
--       preedit, commit, delete), on_forward(keysym, state, release) (a key
--       the input method sends back to the window as typed) }
--     Nothing connects until a text field is focused.
--   im:set_state(state): the focused text field, or nil: as the window's
--     set_text_input takes it, with rect in surface-local logical pixels,
--     and scale, the device pixels per logical one.
--   im:focus(focused): whether the window has keyboard focus.
--   im:key(k, deliver): k = { keysym, keycode (X keycode, evdev + 8), state
--     (X modifier state), release, time (ms), repeat }. While a text field is
--     focused the key goes to the input method; deliver() runs when it
--     answers that it didn't handle the key. Keys are delivered in the
--     order given, each after every earlier one has been answered.
--   im:deadline() -> ms or nil: when tick must run next.
--   im:tick(now_ms).
--   im:close().
--
-- Every ime event states the whole preedit. Updates that arrive together
-- (in one read from the bus) make one event, so a commit and the preedit
-- change that goes with it apply at once. Updates that arrive while no
-- text field is focused are dropped: they have nowhere to go.
local bit = require("bit")
local dbus = require("dbus.polled_connection")
local display = require("draw.display_list")
local input_methods = require("input.input_method")
local text_inputs = require("window.text_input")
local value = require("dbus.variant_values")

local as_number, as_text, as_flag, as_items = value.as_number, value.as_text, value.as_flag, value.as_items
local as_variant_value = value.as_variant_value
local number, text_value, items = value.number, value.text, value.items

--: local Reply = dbus.IncomingReply
--: OnReply = Function({ Reply }, {})
--: local Match = dbus.SignalMatchRule
--: local Listener = dbus.SignalListener
--: local Bus = dbus.PolledConnection
--: InputMethodDependencies = { program_name = String, now_ms = Function({}, { Number }), connect_session_bus = Function({}, { Optional(Bus) }), connect_ibus = Function({}, { Optional(Bus) }) }

--: local PreeditSegment = input_methods.PreeditSegment
--: local InputMethodPreedit = input_methods.InputMethodPreedit
--: local InputMethodUpdate = input_methods.InputMethodUpdate
--: InputMethodCallbacks = { on_update = Function({ InputMethodUpdate }, {}), on_key_forwarded = Function({ Number, Number, Boolean }, {}) }

-- scale: Device pixels per logical pixel.
--: ScaledTextInputState = { text = String, cursor_byte = Number, anchor_byte = Number, caret_rect = display.LogicalRect, multiline = Optional(Boolean), purpose = Optional(OneOf("normal", "password")), scale = Number }
--: extends(ScaledTextInputState, text_inputs.TextInputState)
--: InputMethodKeyEvent = { keysym = Number, keycode = Number, real_modifier_mask = Number, is_release = Boolean, time_ms = Number, is_repeat = Boolean }
-- A key given and not delivered yet. deadline: until when it waits for an
-- answer.
--: Waiting = { deliver = Function({}, {}), answered = Boolean, handled = Boolean, deadline = Number }
-- The input context. dest, iface: where its methods are. stops: end what it
-- listens to. no_v2: fcitx5 before SetCursorRectV2.
--: Context = { kind = String, conn = Bus, dest = String, iface = String, path = String, stops = List(Function({}, {})), no_v2 = Boolean }
-- What the input context was told last.
--: Told = { focus = Boolean, surrounding = Optional(String), rect = Optional(String) }

local M = {}
local InputMethodClient = {}
InputMethodClient.__index = InputMethodClient

-- An input method that hasn't answered a key by then is taken not to have
-- handled it, so a stuck input method can't swallow typing.
local KEY_ANSWER_MS = 1500

local DBUS_DEST, DBUS_PATH, DBUS_IFACE = "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus"

-- UTF-8 ---------------------------------------------------------------------

local function is_cont(s, i)
	--: is(s, String)
	--: returns(Boolean)
	return s:find("^[\128-\191]", i) ~= nil
end

-- Code points in bytes [0, n) of s.
local function chars_before(s, n)
	--: is(s, String)
	--: returns(Number)
	local count = 0
	for i = 1, math.min(n, #s) do
		if not is_cont(s, i) then count = count + 1 end
	end
	return count
end

-- Byte offset of the code point n code points after byte offset o.
local function advance(s, o, n)
	--: is(s, String)
	--: returns(Number)
	while n > 0 and o < #s do
		o = o + 1
		while is_cont(s, o + 1) do o = o + 1 end
		n = n - 1
	end
	return o
end

local function retreat(s, o, n)
	while n > 0 and o > 0 do
		o = o - 1
		while o > 0 and is_cont(s, o + 1) do o = o - 1 end
		n = n - 1
	end
	return o
end

-- fcitx5 and IBus count in code points.
local function char_offset(s, n) return advance(s, 0, n) end

-- Services ------------------------------------------------------------------

-- fcitx5: capability bits (fcitx-utils/capabilityflags.h), text format
-- flags (textformatflags.h).
local FCITX_PREEDIT, FCITX_FORMATTED, FCITX_SURROUNDING = 2, 16, 64
local FCITX_RELATIVE_RECT, FCITX_REPORT_REPEAT = 2 ^ 24, 2 ^ 38
local FCITX_UNDERLINE, FCITX_HIGHLIGHT = 8, 16
local FCITX_REPEAT_STATE = 2 ^ 31
local FCITX_IM_PATH, FCITX_IM_IFACE = "/org/freedesktop/portal/inputmethod", "org.fcitx.Fcitx.InputMethod1"
local FCITX_IC_IFACE = "org.fcitx.Fcitx.InputContext1"
local FCITX_NAMES = { "org.fcitx.Fcitx5", "org.freedesktop.portal.Fcitx" }

-- IBus: ibustypes.h, ibusattribute.h.
local IBUS_CAP_PREEDIT, IBUS_CAP_FOCUS, IBUS_CAP_SURROUNDING = 1, 8, 32
local IBUS_RELEASE = 2 ^ 30
local IBUS_ATTR_UNDERLINE, IBUS_ATTR_BACKGROUND, IBUS_ATTR_HINT = 1, 3, 4
local IBUS_HINT_SELECTION, IBUS_HINT_NONE = 2, 256
local IBUS_NAME, IBUS_PATH, IBUS_IFACE = "org.freedesktop.IBus", "/org/freedesktop/IBus", "org.freedesktop.IBus"
local IBUS_IC_IFACE = "org.freedesktop.IBus.InputContext"

-- IBusText (ibustext.c): ("IBusText", {}, text, <("IBusAttrList", {}, [<attr>...])>);
-- an attribute is ("IBusAttribute", {}, type, value, start, end).
local function ibus_text(text)
	local attributes = items({ text_value("IBusAttrList"), items({}), items({}) })
	return value.variant("(sa{sv}sv)", items({ text_value("IBusText"), items({}), text_value(text),
		value.variant("(sa{sv}av)", attributes) }))
end

-- The text of an IBusText and the attributes it has, their places in code
-- points; no text for anything else.
local function ibus_unwrap(v)
	--: is(v, Optional(value.Value))
	--: returns(String, List(Attribute))
	local attrs = {}
	--: Attribute = { type = Number, value = Number, start = Number, finish = Number }
	--: is(attrs, List(Attribute))
	local t = as_items(as_variant_value(v)) or {}
	if as_text(t[1]) ~= "IBusText" then return "", attrs end
	local list = as_items(as_variant_value(t[4])) or {}
	for _, a in ipairs(as_items(list[3]) or {}) do
		local f = as_items(as_variant_value(a)) or {}
		local kind, what, start, finish = as_number(f[3]), as_number(f[4]), as_number(f[5]), as_number(f[6])
		if as_text(f[1]) == "IBusAttribute" and kind and what and start and finish then
			attrs[#attrs + 1] = { type = kind, value = what, start = start, finish = finish }
		end
	end
	return as_text(t[3]) or "", attrs
end

-- Connection ----------------------------------------------------------------

local function nothing_told()
	--: returns(Told)
	return { focus = false, surrounding = nil, rect = nil }
end

function M.create_client(system, callbacks)
	--: is(system, InputMethodDependencies)
	--: is(callbacks, InputMethodCallbacks)
	--: returns(InputMethodClient)
	local queue = {}
	--: is(queue, List(Waiting))
	return setmetatable({ system = system, callbacks = callbacks, queue = queue, focused = false, state = nil,
		preedit = nil, hidden = nil, pending = nil, sent = nothing_told(), session = nil, ibus_conn = nil, ic = nil,
		searching = false }, InputMethodClient)
end

function InputMethodClient:active()
	return self.focused and self.state ~= nil
end

function InputMethodClient:watch(conn)
	--: is(conn, Bus)
	--: returns()
	conn:set_readable_callback(function()
		conn:read_and_dispatch(0)
		self:send_pending()
		if conn.disconnect_reason then self:lost(conn) end
	end)
end

-- The input context and connection are gone: keys waiting for an answer
-- count as not handled, and the next focused text field looks again.
function InputMethodClient:lost(conn)
	--: is(conn, Optional(Bus))
	--: returns()
	if conn then
		conn:close()
		if conn == self.session then self.session = nil end
		if conn == self.ibus_conn then self.ibus_conn = nil end
	end
	local ic = self.ic
	if ic and not ic.conn.disconnect_reason then
		for _, stop in ipairs(ic.stops) do stop() end
	end
	self.ic, self.searching = nil, false
	for _, e in ipairs(self.queue) do e.answered = true end
	self:flush()
	self:set_preedit(nil)
	self:send_pending()
end

-- Looks for a service and makes an input context; asynchronous, so keys
-- typed meanwhile go straight to the window.
function InputMethodClient:search()
	if self.ic or self.searching then return end
	self.searching = true
	if not self.session then
		local session = self.system.connect_session_bus()
		self.session = session
		if session then
			self:watch(session)
			-- fcitx5 going away.
			session:subscribe_to_signal({ sender = DBUS_DEST, interface = DBUS_IFACE, member = "NameOwnerChanged" },
				function(body)
					local ic = self.ic
					if ic and ic.kind == "fcitx" and as_text(body[2]) == ic.dest then self:lost(nil) end
				end)
		end
	end
	self:try_fcitx(1)
end

function InputMethodClient:try_ibus()
	if self.ibus_conn then
		self.ibus_conn:close()
		self.ibus_conn = nil
	end
	local conn = self.system.connect_ibus()
	if not conn then
		self.searching = false
		return
	end
	self.ibus_conn = conn
	self:watch(conn)
	conn:call_method(IBUS_NAME, IBUS_PATH, IBUS_IFACE, "CreateInputContext", "s", { text_value(self.system.program_name) },
		function(reply)
			local path = reply.is_success and as_text(reply.body[1])
			if not path then return self:lost(conn) end
			conn:call_method(DBUS_DEST, DBUS_PATH, DBUS_IFACE, "GetNameOwner", "s", { text_value(IBUS_NAME) }, function(owner)
				self:attach_ibus(conn, owner.is_success and as_text(owner.body[1]) or nil, path)
			end)
		end)
end

-- Tries the services of fcitx5 from the i-th on, then IBus.
function InputMethodClient:try_fcitx(i)
	local name, session = FCITX_NAMES[i], self.session
	if not name or not session then return self:try_ibus() end
	session:call_method(DBUS_DEST, DBUS_PATH, DBUS_IFACE, "GetNameOwner", "s", { text_value(name) }, function(owner)
		--: is(owner, Reply)
		local unique = owner.is_success and as_text(owner.body[1])
		if not unique then return self:try_fcitx(i + 1) end
		local hints = items({ items({ text_value("program"), text_value(self.system.program_name) }),
			items({ text_value("display"), text_value("wayland:") }) })
		session:call_method(unique, FCITX_IM_PATH, FCITX_IM_IFACE, "CreateInputContext", "a(ss)", { hints }, function(reply)
			--: is(reply, Reply)
			local path = reply.is_success and as_text(reply.body[1])
			if path then
				self:attach_fcitx(session, unique, path)
			else
				self:try_fcitx(i + 1)
			end
		end)
	end)
end

-- Uses this input context from now on. owner: the unique name whose signals
-- are its, when known.
function InputMethodClient:attach(ic, owner, listeners)
	--: is(ic, Context)
	--: is(owner, Optional(String))
	--: is(listeners, Map(String, Listener))
	--: returns()
	self.ic, self.searching, self.sent = ic, false, nothing_told()
	for member, fn in pairs(listeners) do
		ic.stops[#ic.stops + 1] = ic.conn:subscribe_to_signal({ sender = owner, path = ic.path, interface = ic.iface, member = member },
			function(body) if self.ic == ic then fn(body) end end)
	end
end

function InputMethodClient:attach_fcitx(conn, owner, path)
	--: is(conn, Bus)
	--: returns()
	local ic = { kind = "fcitx", conn = conn, dest = owner, iface = FCITX_IC_IFACE, path = path, stops = {}, no_v2 = false }
	--: is(ic, Context)
	self:attach(ic, owner, {
		CommitString = function(b) self:commit(as_text(b[1])) end,
		UpdateFormattedPreedit = function(b)
			local segments, cursor = as_items(b[1]), as_number(b[2])
			if segments and cursor then self:fcitx_preedit(segments, cursor) end
		end,
		DeleteSurroundingText = function(b) self:delete_chars(as_number(b[1]), as_number(b[2])) end,
		ForwardKey = function(b)
			local keysym, state, release = as_number(b[1]), as_number(b[2]), as_flag(b[3])
			if keysym and state and release ~= nil then self.callbacks.on_key_forwarded(keysym, state, release) end
		end,
	})
	self:ic_call("SetCapability", "t", { number(FCITX_PREEDIT + FCITX_FORMATTED + FCITX_SURROUNDING
		+ FCITX_REPORT_REPEAT + FCITX_RELATIVE_RECT) })
	self:sync()
end

function InputMethodClient:attach_ibus(conn, owner, path)
	--: is(conn, Bus)
	--: is(owner, Optional(String))
	--: returns()
	local ic = { kind = "ibus", conn = conn, dest = IBUS_NAME, iface = IBUS_IC_IFACE, path = path, stops = {}, no_v2 = false }
	--: is(ic, Context)
	local function preedit(b)
		--: is(b, List(value.Value))
		local cursor, visible = as_number(b[2]), as_flag(b[3])
		if cursor and visible ~= nil then self:ibus_preedit(b[1], cursor, visible) end
	end
	--: is(preedit, Listener)
	self:attach(ic, owner, {
		CommitText = function(b) self:commit((ibus_unwrap(b[1]))) end,
		UpdatePreeditText = preedit,
		UpdatePreeditTextWithMode = preedit,
		ShowPreeditText = function() self:set_preedit(self.hidden) end,
		HidePreeditText = function() self:set_preedit(nil) end,
		DeleteSurroundingText = function(b) self:delete_chars(as_number(b[1]), as_number(b[2])) end,
		RequireSurroundingText = function()
			self.sent.surrounding = nil
			self:sync()
		end,
		ForwardKeyEvent = function(b)
			local keysym, state = as_number(b[1]), as_number(b[3])
			if keysym and state then
				self.callbacks.on_key_forwarded(keysym, bit.band(state, IBUS_RELEASE - 1), bit.band(state, IBUS_RELEASE) ~= 0)
			end
		end,
	})
	self:ic_call("SetCapabilities", "u", { number(IBUS_CAP_PREEDIT + IBUS_CAP_FOCUS + IBUS_CAP_SURROUNDING) })
	-- The preedit is the window's to drop: the daemon must not commit it on
	-- focus out or reset.
	conn:call_method(IBUS_NAME, path, "org.freedesktop.DBus.Properties", "Set", "ssv", { text_value(IBUS_IC_IFACE),
		text_value("ClientCommitPreedit"), value.variant("(b)", items({ value.flag(true) })) }, function() end)
	self:sync()
end

-- Calls a method of the input context, if there is one.
function InputMethodClient:ic_call(member, sig, args, on_reply)
	--: is(args, List(value.Value))
	--: is(on_reply, Optional(OnReply))
	--: returns()
	local ic = self.ic
	if ic then ic.conn:call_method(ic.dest, ic.path, ic.iface, member, sig, args, on_reply) end
end

-- State ---------------------------------------------------------------------

-- Sends what changed of focus, surrounding text and caret rectangle.
function InputMethodClient:sync()
	local ic = self.ic
	if not ic then return end
	local sent, st = self.sent, self.state
	if not st or not self.focused then
		if sent.focus then
			if not st then self:ic_call("Reset", "", {}) end
			self:ic_call("FocusOut", "", {})
		end
		self.sent = nothing_told()
		return
	end
	if not sent.focus then
		self:ic_call("FocusIn", "", {})
		sent.focus = true
	end
	local cursor, anchor = chars_before(st.text, st.cursor_byte), chars_before(st.text, st.anchor_byte)
	local surrounding = st.text .. "\0" .. cursor .. "\0" .. anchor
	if sent.surrounding ~= surrounding then
		sent.surrounding = surrounding
		if ic.kind == "fcitx" then
			self:ic_call("SetSurroundingText", "suu", { text_value(st.text), number(cursor), number(anchor) })
		else
			self:ic_call("SetSurroundingText", "vuu", { ibus_text(st.text), number(cursor), number(anchor) })
		end
	end
	local r = st.caret_rect
	local key = table.concat({ r.x, r.y, r.width, r.height, st.scale }, ",")
	if sent.rect ~= key then
		sent.rect = key
		self:send_rect(ic, r, st.scale)
	end
end

function InputMethodClient:send_rect(ic, r, scale)
	--: is(ic, Context)
	--: is(r, display.LogicalRect)
	--: returns()
	local rect = { number(math.floor(r.x)), number(math.floor(r.y)), number(math.ceil(r.width)), number(math.ceil(r.height)) }
	--: is(rect, List(value.Value))
	if ic.kind == "ibus" then
		self:ic_call("SetCursorLocationRelative", "iiii", rect)
	elseif ic.no_v2 then
		self:ic_call("SetCursorRect", "iiii", rect)
	else
		local scaled = { unpack(rect) }
		scaled[#scaled + 1] = number(scale)
		self:ic_call("SetCursorRectV2", "iiiid", scaled, function(reply)
			if not reply.is_success and reply.error_name == "org.freedesktop.DBus.Error.UnknownMethod" and self.ic == ic then
				ic.no_v2 = true
				self:ic_call("SetCursorRect", "iiii", rect)
			end
		end)
	end
end

function InputMethodClient:set_text_input_state(state)
	--: is(state, Optional(ScaledTextInputState))
	--: returns()
	local was = self.state
	self.state = state
	if state and not was then
		self.preedit = nil
		if self.focused then self:search() end
	end
	self:sync()
end

function InputMethodClient:set_window_focused(focused)
	self.focused = focused
	if focused and self.state then self:search() end
	self:sync()
end

-- Input method updates ------------------------------------------------------

-- The event the next updates go into, or nil while no text field is focused.
function InputMethodClient:next_event()
	if not self.state then return nil end
	local p = self.pending
	if not p then
		p = { preedit = nil, committed_text = nil, surrounding_deletion = nil }
		--: is(p, InputMethodUpdate)
		self.pending = p
	end
	return p
end

function InputMethodClient:commit(text)
	--: is(text, Optional(String))
	--: returns()
	if not text then return end
	local p = self:next_event()
	if p then p.committed_text = (p.committed_text or "") .. text end
end

function InputMethodClient:send_pending()
	local p = self.pending
	self.pending = nil
	if p and self.state then
		p.preedit = self.preedit
		self.callbacks.on_update(p)
	end
end

local function preedit_key(p)
	--: is(p, Optional(InputMethodPreedit))
	--: returns(String)
	if not p then return "" end
	local parts = { p.text, tostring(p.cursor_start_byte), tostring(p.cursor_end_byte) }
	for _, seg in ipairs(p.segments or {}) do parts[#parts + 1] = seg.start_byte .. ":" .. seg.end_byte .. seg.style end
	return table.concat(parts, "\0")
end

-- Takes a new preedit; an event follows when it differs from the shown one.
function InputMethodClient:set_preedit(p)
	--: is(p, Optional(InputMethodPreedit))
	--: returns()
	if preedit_key(p) == preedit_key(self.preedit) then return end
	self.preedit = p
	self:next_event()
end

-- A preedit with its caret at byte offset cursor (nil: hidden), or nil for no
-- text.
local function new_preedit(text, cursor, segments)
	--: is(text, String)
	--: is(cursor, Optional(Number))
	--: is(segments, List(PreeditSegment))
	--: returns(Optional(InputMethodPreedit))
	if text == "" then return nil end
	return { text = text, cursor_start_byte = cursor, cursor_end_byte = cursor, segments = #segments > 0 and segments or nil }
end

-- fcitx: segments (text, format flags) and the caret as a byte offset.
function InputMethodClient:fcitx_preedit(segments, cursor)
	--: is(segments, List(value.Value))
	--: returns()
	local text, styled = "", {}
	--: is(styled, List(PreeditSegment))
	for _, seg in ipairs(segments) do
		local parts = as_items(seg) or {}
		local part, flags = as_text(parts[1]) or "", as_number(parts[2]) or 0
		local style = bit.band(flags, FCITX_HIGHLIGHT) ~= 0 and "highlight"
			or bit.band(flags, FCITX_UNDERLINE) ~= 0 and "underline" or nil
		if style and part ~= "" then styled[#styled + 1] = { start_byte = #text, end_byte = #text + #part, style = style } end
		text = text .. part
	end
	self:set_preedit(new_preedit(text, cursor >= 0 and math.min(cursor, #text) or nil, styled))
end

-- Segments that don't overlap, in order: where styled ranges overlap,
-- highlight wins over underline.
local function flatten(ranges)
	--: is(ranges, List(PreeditSegment))
	--: returns(List(PreeditSegment))
	local cuts, seen = {}, {}
	for _, r in ipairs(ranges) do
		for _, o in ipairs({ r.start_byte, r.end_byte }) do
			if not seen[o] then
				seen[o] = true
				cuts[#cuts + 1] = o
			end
		end
	end
	table.sort(cuts)
	local out, a = {}, nil
	--: is(out, List(PreeditSegment))
	for _, b in ipairs(cuts) do
		if a then
			local style = nil
			for _, r in ipairs(ranges) do
				if r.start_byte <= a and r.end_byte >= b and style ~= "highlight" then style = r.style end
			end
			local last = out[#out]
			if style and last and last.style == style and last.end_byte == a then
				last.end_byte = b
			elseif style then
				out[#out + 1] = { start_byte = a, end_byte = b, style = style }
			end
		end
		a = b
	end
	return out
end

-- IBus: an IBusText, the caret in code points, and whether it is shown.
function InputMethodClient:ibus_preedit(v, cursor, visible)
	--: is(v, Optional(value.Value))
	--: returns()
	local text, attrs = ibus_unwrap(v)
	local styled = {}
	--: is(styled, List(PreeditSegment))
	for _, a in ipairs(attrs) do
		local style = nil
		if a.type == IBUS_ATTR_BACKGROUND or (a.type == IBUS_ATTR_HINT and a.value == IBUS_HINT_SELECTION) then
			style = "highlight"
		elseif a.type == IBUS_ATTR_UNDERLINE and a.value ~= 0
			or a.type == IBUS_ATTR_HINT and a.value ~= IBUS_HINT_NONE then
			style = "underline"
		end
		if style and a.finish > a.start then
			styled[#styled + 1] = { start_byte = char_offset(text, a.start), end_byte = char_offset(text, a.finish), style = style }
		end
	end
	self.hidden = new_preedit(text, char_offset(text, cursor), flatten(styled))
	self:set_preedit(visible and self.hidden or nil)
end

-- Deletes size code points starting offset code points from the caret
-- (negative: before it). Only ranges that touch the caret (or selection)
-- can be told to the window; others are dropped rather than deleting the
-- wrong text.
function InputMethodClient:delete_chars(offset, size)
	--: is(offset, Optional(Number))
	--: is(size, Optional(Number))
	--: returns()
	local st = self.state
	if not st or not offset or not size then return end
	-- What is deleted ends at or after the caret, and starts at or before it.
	local rest = size + math.min(offset, 0)
	if offset > 0 or rest < 0 then return end
	local lo, hi = math.min(st.cursor_byte, st.anchor_byte), math.max(st.cursor_byte, st.anchor_byte)
	local before, after = lo - retreat(st.text, lo, -offset), advance(st.text, hi, rest) - hi
	-- An event deletes first, so a deletion after a commit can't join it.
	if self.pending and self.pending.committed_text then self:send_pending() end
	local p = self:next_event()
	if p then
		local d = p.surrounding_deletion or { before_length_bytes = 0, after_length_bytes = 0 }
		p.surrounding_deletion = { before_length_bytes = d.before_length_bytes + before, after_length_bytes = d.after_length_bytes + after }
	end
end

-- Keys ------------------------------------------------------------------------

function InputMethodClient:flush()
	local first = self.queue[1]
	while first and first.answered do
		table.remove(self.queue, 1)
		if not first.handled then
			self:send_pending()
			first.deliver()
		end
		first = self.queue[1]
	end
end

function InputMethodClient:process_key_event(k, deliver)
	--: is(k, InputMethodKeyEvent)
	--: returns()
	local ic = self.ic
	local waits = ic ~= nil and self:active()
	local e = { deliver = deliver, answered = not waits, handled = false, deadline = self.system.now_ms() + KEY_ANSWER_MS }
	--: is(e, Waiting)
	self.queue[#self.queue + 1] = e
	if not ic or not waits then return self:flush() end
	local function answer(reply)
		--: is(reply, Reply)
		if e.answered then return end
		e.answered, e.handled = true, reply.is_success and as_flag(reply.body[1]) == true
		self:flush()
	end
	--: is(answer, OnReply)
	if ic.kind == "fcitx" then
		local state = k.is_repeat and k.real_modifier_mask + FCITX_REPEAT_STATE or k.real_modifier_mask
		self:ic_call("ProcessKeyEvent", "uuubu", { number(k.keysym), number(k.keycode), number(state), value.flag(k.is_release),
			number(k.time_ms % 4294967296) }, answer)
	else
		local state = k.is_release and k.real_modifier_mask + IBUS_RELEASE or k.real_modifier_mask
		self:ic_call("ProcessKeyEvent", "uuu", { number(k.keysym), number(k.keycode - 8), number(state) }, answer)
	end
end

function InputMethodClient:get_answer_deadline_ms()
	local head = self.queue[1]
	return head and not head.answered and head.deadline or nil
end

function InputMethodClient:expire_unanswered_keys(now)
	for _, e in ipairs(self.queue) do
		if not e.answered and now >= e.deadline then e.answered = true end
	end
	self:flush()
end

function InputMethodClient:close()
	local ic = self.ic
	if ic and ic.kind == "fcitx" then
		self:ic_call("DestroyIC", "", {})
	elseif ic then
		ic.conn:call_method(IBUS_NAME, ic.path, "org.freedesktop.IBus.Service", "Destroy", "", {})
	end
	self.ic = nil
	if self.session then self.session:close() end
	if self.ibus_conn then self.ibus_conn:close() end
	self.session, self.ibus_conn = nil, nil
end

return M
