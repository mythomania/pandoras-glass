-- Input methods over D-Bus, for Wayland compositors without text-input-v3:
-- fcitx5 (org.fcitx.Fcitx.InputMethod1 / InputContext1 on the session bus)
-- when its service is running, else IBus (org.freedesktop.IBus on its own
-- bus). Interfaces as fcitx5's dbusfrontend and fcitx5-gtk, and ibus's
-- bus/inputcontext.c and client/gtk3, define and use them.
--
--   new(system, callbacks) -> im
--     system: { program (the name input methods know this program by),
--       now_ms(), session_bus() and ibus() -> a connection of input.dbus to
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

local M = {}
local IM = {}
IM.__index = IM

-- An input method that hasn't answered a key by then is taken not to have
-- handled it, so a stuck input method can't swallow typing.
local KEY_ANSWER_MS = 1500

local DBUS_DEST, DBUS_PATH, DBUS_IFACE = "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus"

-- UTF-8 ---------------------------------------------------------------------

local function is_cont(s, i)
	local b = s:byte(i)
	return b and b >= 0x80 and b < 0xc0
end

-- Code points in bytes [0, n) of s.
local function chars_before(s, n)
	local count = 0
	for i = 1, math.min(n, #s) do
		if not is_cont(s, i) then count = count + 1 end
	end
	return count
end

-- Byte offset of the code point n code points after byte offset o.
local function advance(s, o, n)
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
	return { "(sa{sv}sv)", { "IBusText", {}, text, { "(sa{sv}av)", { "IBusAttrList", {}, {} } } } }
end

local function ibus_unwrap(v)
	local t = type(v) == "table" and v[2]
	if type(t) ~= "table" or t[1] ~= "IBusText" then return "", {} end
	local attrs = {}
	local list = type(t[4]) == "table" and t[4][2]
	for _, a in ipairs(type(list) == "table" and list[3] or {}) do
		local f = a[2]
		if type(f) == "table" and f[1] == "IBusAttribute" then
			attrs[#attrs + 1] = { type = f[3], value = f[4], start = f[5], finish = f[6] }
		end
	end
	return t[3] or "", attrs
end

-- Connection ----------------------------------------------------------------

function M.new(system, callbacks)
	return setmetatable({ system = system, callbacks = callbacks, queue = {}, focused = false, preedit = false, sent = {} }, IM)
end

function IM:active()
	return self.focused and self.state ~= nil
end

function IM:watch(conn)
	conn:watch(function()
		conn:pump(0)
		self:send_pending()
		if conn.dead then self:lost(conn) end
	end)
end

-- The input context and connection are gone: keys waiting for an answer
-- count as not handled, and the next focused text field looks again.
function IM:lost(conn)
	if conn then
		conn:close()
		if conn == self.session then self.session = nil end
		if conn == self.ibus_conn then self.ibus_conn = nil end
	end
	if self.ic then
		for _, sub in ipairs(self.ic.subs) do
			if self.ic.conn and not self.ic.conn.dead then self.ic.conn:unsubscribe(sub) end
		end
	end
	self.ic, self.searching = nil, false
	for _, e in ipairs(self.queue) do e.answered = true end
	self:flush()
	self:set_preedit(false)
	self:send_pending()
end

-- Looks for a service and makes an input context; asynchronous, so keys
-- typed meanwhile go straight to the window.
function IM:search()
	if self.ic or self.searching then return end
	self.searching = true
	if not self.session then
		self.session = self.system.session_bus()
		if self.session then
			self:watch(self.session)
			-- fcitx5 going away.
			self.session:subscribe({ sender = DBUS_DEST, interface = DBUS_IFACE, member = "NameOwnerChanged" },
				function(body)
					if self.ic and self.ic.kind == "fcitx" and body[2] == self.ic.owner then self:lost() end
				end)
		end
	end
	local function try_ibus()
		if self.ibus_conn then
			self.ibus_conn:close()
			self.ibus_conn = nil
		end
		local conn = self.system.ibus()
		if not conn then
			self.searching = false
			return
		end
		self.ibus_conn = conn
		self:watch(conn)
		conn:call(IBUS_NAME, IBUS_PATH, IBUS_IFACE, "CreateInputContext", "s", { self.system.program }, function(reply)
			if not reply.ok then return self:lost(conn) end
			conn:call(DBUS_DEST, DBUS_PATH, DBUS_IFACE, "GetNameOwner", "s", { IBUS_NAME }, function(owner)
				self:attach_ibus(conn, owner.ok and owner.body[1] or nil, reply.body[1])
			end)
		end)
	end
	local function try_fcitx(i)
		local name = FCITX_NAMES[i]
		if not name or not self.session then return try_ibus() end
		self.session:call(DBUS_DEST, DBUS_PATH, DBUS_IFACE, "GetNameOwner", "s", { name }, function(owner)
			if not owner.ok then return try_fcitx(i + 1) end
			local unique = owner.body[1]
			local hints = { { "program", self.system.program }, { "display", "wayland:" } }
			self.session:call(unique, FCITX_IM_PATH, FCITX_IM_IFACE, "CreateInputContext", "a(ss)", { hints },
				function(reply)
					if reply.ok then
						self:attach_fcitx(unique, reply.body[1])
					else
						try_fcitx(i + 1)
					end
				end)
		end)
	end
	try_fcitx(1)
end

function IM:attach_fcitx(owner, ic_path)
	local conn = self.session
	local ic = { kind = "fcitx", conn = conn, owner = owner, path = ic_path, subs = {} }
	self.ic, self.searching, self.sent = ic, false, {}
	local function on(member, fn)
		ic.subs[#ic.subs + 1] = conn:subscribe({ sender = owner, path = ic_path, interface = FCITX_IC_IFACE,
			member = member }, function(body) if self.ic == ic then fn(body) end end)
	end
	on("CommitString", function(b) self:emit({ commit = b[1] }) end)
	on("UpdateFormattedPreedit", function(b) self:fcitx_preedit(b[1], b[2]) end)
	on("DeleteSurroundingText", function(b) self:delete_chars(b[1], b[2]) end)
	on("ForwardKey", function(b) self.callbacks.on_forward(b[1], b[2], b[3]) end)
	self:ic_call("SetCapability", "t", { FCITX_PREEDIT + FCITX_FORMATTED + FCITX_SURROUNDING + FCITX_REPORT_REPEAT
		+ FCITX_RELATIVE_RECT })
	self:sync()
end

function IM:attach_ibus(conn, owner, ic_path)
	local ic = { kind = "ibus", conn = conn, owner = owner, path = ic_path, subs = {} }
	self.ic, self.searching, self.sent = ic, false, {}
	local function on(member, fn)
		ic.subs[#ic.subs + 1] = conn:subscribe({ sender = owner, path = ic_path, interface = IBUS_IC_IFACE,
			member = member }, function(body) if self.ic == ic then fn(body) end end)
	end
	on("CommitText", function(b) self:emit({ commit = (ibus_unwrap(b[1])) }) end)
	on("UpdatePreeditText", function(b) self:ibus_preedit(b[1], b[2], b[3]) end)
	on("UpdatePreeditTextWithMode", function(b) self:ibus_preedit(b[1], b[2], b[3]) end)
	on("ShowPreeditText", function() self:ibus_show(true) end)
	on("HidePreeditText", function() self:ibus_show(false) end)
	on("DeleteSurroundingText", function(b) self:delete_chars(b[1], b[2]) end)
	on("RequireSurroundingText", function()
		self.sent.surrounding = nil
		self:sync()
	end)
	on("ForwardKeyEvent", function(b)
		self.callbacks.on_forward(b[1], bit.band(b[3], IBUS_RELEASE - 1), bit.band(b[3], IBUS_RELEASE) ~= 0)
	end)
	self:ic_call("SetCapabilities", "u", { IBUS_CAP_PREEDIT + IBUS_CAP_FOCUS + IBUS_CAP_SURROUNDING })
	-- The preedit is the window's to drop: the daemon must not commit it on
	-- focus out or reset.
	conn:call(IBUS_NAME, ic_path, "org.freedesktop.DBus.Properties", "Set", "ssv",
		{ IBUS_IC_IFACE, "ClientCommitPreedit", { "(b)", { true } } }, function() end)
	self:sync()
end

function IM:ic_call(member, sig, args, on_reply)
	local ic = self.ic
	local dest = ic.kind == "fcitx" and ic.owner or IBUS_NAME
	ic.conn:call(dest, ic.path, ic.kind == "fcitx" and FCITX_IC_IFACE or IBUS_IC_IFACE, member, sig, args, on_reply)
end

-- State ---------------------------------------------------------------------

-- Sends what changed of focus, surrounding text and caret rectangle.
function IM:sync()
	local ic = self.ic
	if not ic then return end
	local sent, active, st = self.sent, self:active(), self.state
	if not active then
		if sent.focus then
			if not st then self:ic_call("Reset", "", {}) end
			self:ic_call("FocusOut", "", {})
		end
		self.sent = {}
		return
	end
	if not sent.focus then
		self:ic_call("FocusIn", "", {})
		sent.focus = true
	end
	local cursor, anchor = chars_before(st.text, st.cursor), chars_before(st.text, st.anchor)
	local surrounding = st.text .. "\0" .. cursor .. "\0" .. anchor
	if sent.surrounding ~= surrounding then
		sent.surrounding = surrounding
		if ic.kind == "fcitx" then
			self:ic_call("SetSurroundingText", "suu", { st.text, cursor, anchor })
		else
			self:ic_call("SetSurroundingText", "vuu", { ibus_text(st.text), cursor, anchor })
		end
	end
	local r = st.rect
	local key = table.concat({ r.x, r.y, r.w, r.h, st.scale }, ",")
	if sent.rect ~= key then
		sent.rect = key
		self:send_rect(r, st.scale)
	end
end

function IM:send_rect(r, scale)
	local x, y, w, h = math.floor(r.x), math.floor(r.y), math.ceil(r.w), math.ceil(r.h)
	local ic = self.ic
	if ic.kind == "fcitx" then
		if not ic.no_v2 then
			self:ic_call("SetCursorRectV2", "iiiid", { x, y, w, h, scale }, function(reply)
				if not reply.ok and reply.error == "org.freedesktop.DBus.Error.UnknownMethod" and self.ic == ic then
					ic.no_v2 = true
					self:ic_call("SetCursorRect", "iiii", { x, y, w, h })
				end
			end)
		else
			self:ic_call("SetCursorRect", "iiii", { x, y, w, h })
		end
	else
		self:ic_call("SetCursorLocationRelative", "iiii", { x, y, w, h })
	end
end

function IM:set_state(state)
	local was = self.state
	self.state = state
	if state and not was then
		self.preedit = false
		if self.focused then self:search() end
	end
	self:sync()
end

function IM:focus(focused)
	self.focused = focused
	if focused and self.state then self:search() end
	self:sync()
end

-- Input method updates ------------------------------------------------------

-- Adds an update (commit, delete) to the pending event; the preedit is
-- self.preedit when it is sent. A deletion after a commit can't join it
-- (an event deletes first).
function IM:emit(e)
	if not self.state then return end
	local p = self.pending
	if p and e.delete and p.commit then
		self:send_pending()
		p = nil
	end
	p = p or {}
	if e.commit then p.commit = (p.commit or "") .. e.commit end
	if e.delete then
		local d = p.delete or { before = 0, after = 0 }
		p.delete = { before = d.before + e.delete.before, after = d.after + e.delete.after }
	end
	self.pending = p
end

function IM:send_pending()
	local p = self.pending
	self.pending = nil
	if p and self.state then
		p.preedit = self.preedit
		self.callbacks.on_ime(p)
	end
end

local function preedit_key(p)
	if not p then return "" end
	local parts = { p.text, tostring(p.cursor_begin), tostring(p.cursor_end) }
	for _, seg in ipairs(p.segments or {}) do parts[#parts + 1] = seg.start .. ":" .. seg.finish .. seg.style end
	return table.concat(parts, "\0")
end

-- Takes a new preedit; an event follows when it differs from the shown one.
function IM:set_preedit(p)
	if preedit_key(p) == preedit_key(self.preedit) then return end
	self.preedit = p
	self:emit({})
end

-- fcitx: segments (text, format flags) and the caret as a byte offset.
function IM:fcitx_preedit(segments, cursor)
	local parts, styled, o = {}, {}, 0
	for _, seg in ipairs(segments) do
		local text, flags = seg[1], seg[2]
		parts[#parts + 1] = text
		local style = bit.band(flags, FCITX_HIGHLIGHT) ~= 0 and "highlight"
			or bit.band(flags, FCITX_UNDERLINE) ~= 0 and "underline" or nil
		if style and #text > 0 then styled[#styled + 1] = { start = o, finish = o + #text, style = style } end
		o = o + #text
	end
	local text = table.concat(parts)
	if text == "" then return self:set_preedit(false) end
	local c = cursor >= 0 and math.min(cursor, #text) or nil
	self:set_preedit({ text = text, cursor_begin = c, cursor_end = c, segments = #styled > 0 and styled or nil })
end

-- Segments that don't overlap, in order: where styled ranges overlap,
-- highlight wins over underline.
local function flatten(ranges)
	local cuts, seen = {}, {}
	for _, r in ipairs(ranges) do
		for _, o in ipairs({ r.start, r.finish }) do
			if not seen[o] then
				seen[o] = true
				cuts[#cuts + 1] = o
			end
		end
	end
	table.sort(cuts)
	local out = {}
	for i = 1, #cuts - 1 do
		local a, b, style = cuts[i], cuts[i + 1], nil
		for _, r in ipairs(ranges) do
			if r.start <= a and r.finish >= b and style ~= "highlight" then style = r.style end
		end
		local last = out[#out]
		if style and last and last.style == style and last.finish == a then
			last.finish = b
		elseif style then
			out[#out + 1] = { start = a, finish = b, style = style }
		end
	end
	return out
end

-- IBus: an IBusText, the caret in code points, and whether it is shown.
function IM:ibus_preedit(v, cursor, visible)
	local text, attrs = ibus_unwrap(v)
	local styled = {}
	for _, a in ipairs(attrs) do
		local style
		if a.type == IBUS_ATTR_BACKGROUND or (a.type == IBUS_ATTR_HINT and a.value == IBUS_HINT_SELECTION) then
			style = "highlight"
		elseif a.type == IBUS_ATTR_UNDERLINE and a.value ~= 0
			or a.type == IBUS_ATTR_HINT and a.value ~= IBUS_HINT_NONE then
			style = "underline"
		end
		if style and a.finish > a.start then
			styled[#styled + 1] = { start = char_offset(text, a.start), finish = char_offset(text, a.finish), style = style }
		end
	end
	styled = flatten(styled)
	local c = char_offset(text, cursor)
	self.ibus_preedit_text = text ~= "" and { text = text, cursor_begin = c, cursor_end = c,
		segments = #styled > 0 and styled or nil } or false
	self:ibus_show(visible)
end

function IM:ibus_show(visible)
	self:set_preedit(visible and self.ibus_preedit_text or false)
end

-- Deletes size code points starting offset code points from the caret
-- (negative: before it). Only ranges that touch the caret (or selection)
-- can be told to the window; others are dropped rather than deleting the
-- wrong text.
function IM:delete_chars(offset, size)
	local st = self.state
	if not st then return end
	local lo, hi = math.min(st.cursor, st.anchor), math.max(st.cursor, st.anchor)
	local before, after = 0, 0
	if offset < 0 then
		local start = retreat(st.text, lo, -offset)
		before = lo - start
		local rest = size + offset
		if rest < 0 then return end
		after = advance(st.text, hi, rest) - hi
	elseif offset == 0 then
		after = advance(st.text, hi, size) - hi
	else
		return
	end
	self:emit({ delete = { before = before, after = after } })
end

-- Keys ------------------------------------------------------------------------

function IM:flush()
	while self.queue[1] and self.queue[1].answered do
		local e = table.remove(self.queue, 1)
		if not e.handled then
			self:send_pending()
			e.deliver()
		end
	end
end

function IM:key(k, deliver)
	local e = { deliver = deliver }
	self.queue[#self.queue + 1] = e
	local ic = self.ic
	if not (ic and self:active()) then
		e.answered = true
		return self:flush()
	end
	e.deadline = self.system.now_ms() + KEY_ANSWER_MS
	local function answer(reply)
		if e.answered then return end
		e.answered, e.handled = true, reply.ok and reply.body[1] == true
		self:flush()
	end
	if ic.kind == "fcitx" then
		local state = k["repeat"] and k.state + FCITX_REPEAT_STATE or k.state
		self:ic_call("ProcessKeyEvent", "uuubu", { k.keysym, k.keycode, state, k.release and true or false,
			(k.time or 0) % 4294967296 }, answer)
	else
		local state = k.release and k.state + IBUS_RELEASE or k.state
		self:ic_call("ProcessKeyEvent", "uuu", { k.keysym, k.keycode - 8, state }, answer)
	end
end

function IM:deadline()
	local head = self.queue[1]
	return head and not head.answered and head.deadline or nil
end

function IM:tick(now)
	for _, e in ipairs(self.queue) do
		if not e.answered and e.deadline and now >= e.deadline then e.answered = true end
	end
	self:flush()
end

function IM:close()
	if self.ic then
		if self.ic.kind == "fcitx" then
			self:ic_call("DestroyIC", "", {})
		else
			self.ic.conn:call(IBUS_NAME, self.ic.path, "org.freedesktop.IBus.Service", "Destroy", "", {})
		end
		self.ic = nil
	end
	for _, conn in ipairs({ self.session, self.ibus_conn }) do
		if conn then
			conn:close()
		end
	end
	self.session, self.ibus_conn = nil, nil
end

return M
