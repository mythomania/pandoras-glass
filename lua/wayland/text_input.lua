-- Input methods through the compositor (text-input-unstable-v3).
--
--   text_input(conn, seat, place_of, emit) -> text_input, or nil if the
--     compositor doesn't support it
--     conn: wayland.connection; seat: its wl_seat
--     place_of(surface) -> x, y: the top left corner of a wl_surface of the window or
--       its popups, relative to the window in logical pixels; nil for any other
--     emit(event): receives the window's ime events
--   text_input:set(state): the focused text field, or nil. state: as for the
--     window's set_focused_text_field, but with caret_rect in logical pixels relative to the
--     window's top left corner.
local libc = require("c.libc")
local input_methods = require("input.input_method")
local text_input = require("window.text_input")
local wire = require("wayland.wire_format")

local u32, read_u32, read_i32, read_string = wire.u32, wire.read_u32, wire.read_i32, wire.read_string

--: Connection = { new_id = Method({ Optional(Function({ Number, String }, {})), Optional(Map(Number, Boolean)) }, { Number }), adopt = Method({ Number, Function({ Number, String }, {}) }, {}), send = Method({ Number, Number, Optional(String), Optional(List(libc.Descriptor)) }, {}), global = Method({ String }, { Optional(wire.Global) }), bind = Method({ wire.Global, Number, Optional(Function({ Number, String }, {})) }, { Number, Number }) }
--: local State = text_input.TextInputState

--: local Preedit = input_methods.InputMethodPreedit
--: local Deletion = input_methods.SurroundingDeletion
--: local Segment = input_methods.PreeditSegment
--: local Event = text_input.InputMethodEvent

-- The last state that was sent to the compositor.
--: Sent = { enabled = Optional(Boolean), surrounding = Optional(String), content = Optional(String), rect = Optional(String) }

local TextInput = {}
TextInput.__index = TextInput

-- text-input-v3 content purposes and hints.
local PURPOSE_NORMAL, PURPOSE_PASSWORD = 0, 8
local HINT_MULTILINE, HINT_HIDDEN, HINT_SENSITIVE = 0x200, 0x40, 0x80
local CAUSE_INPUT_METHOD, CAUSE_OTHER = 0, 1
-- The limit for set_surrounding_text, given by the maximum size of a Wayland message.
local SURROUNDING_MAX = 4000

-- Shortens the text around the cursor to at most max bytes, at code point
-- boundaries, with as much of the selection as fits;
-- returns text, cursor, anchor.
local function clip_surrounding(text, cursor, anchor, max)
	--: is(text, String)
	--: returns(String, Number, Number)
	if #text <= max then return text, cursor, anchor end
	local lo, hi = math.min(cursor, anchor), math.max(cursor, anchor)
	if hi - lo > max then
		if anchor < cursor then lo = cursor - max else hi = cursor + max end
	end
	local spare = max - (hi - lo)
	local first = math.max(0, lo - math.floor(spare / 2))
	local last = math.min(#text, first + max)
	first = math.max(0, last - max)
	local function cont(i)
		local b = text:byte(i + 1)
		return b and b >= 0x80 and b < 0xc0
	end
	while first < #text and cont(first) do first = first + 1 end
	while last > first and cont(last) do last = last - 1 end
	local function clamp(v) return math.min(math.max(v, first), last) - first end
	return text:sub(first + 1, last), clamp(cursor), clamp(anchor)
end

local function no_event()
	--: returns(Event)
	return { discriminator = "ime", preedit = nil, committed_text = nil, surrounding_deletion = nil }
end

local function nothing_sent()
	--: returns(Sent)
	return { enabled = nil, surrounding = nil, content = nil, rect = nil }
end

-- Also called when its surface is about to be destroyed.
function TextInput:leave()
	self.entered, self.sent = false, nothing_sent()
	if self.preedit and self.state then self.emit(no_event()) end
	self.preedit = nil
end

function TextInput:event(opcode, payload)
	local pending = self.pending
	--: is(pending, Event)
	if opcode == 0 then -- enter
		local surface = read_u32(payload, 0)
		if self.place_of(surface) then
			self.surface = surface
			self.entered, self.in_sync, self.sent = true, true, nothing_sent()
			self:update()
		end
	elseif opcode == 1 then self:leave()
	elseif opcode == 2 then
		local text, o = read_string(payload, 0)
		local b, e = read_i32(payload, o), read_i32(payload, o + 4)
		-- A cursor range marks the part being converted, which is highlighted
		-- (text-input-v3, preedit_string).
		local segments = b >= 0 and e >= 0 and b ~= e and { { start_byte = math.min(b, e), end_byte = math.max(b, e),
			style = "highlight" } } or nil
		--: is(segments, Optional(List(Segment)))
		pending.preedit = text ~= "" and { text = text, cursor_start_byte = b >= 0 and b or nil,
			cursor_end_byte = e >= 0 and e or nil, segments = segments } or nil
	elseif opcode == 3 then
		local text = read_string(payload, 0)
		pending.committed_text = text ~= "" and text or nil
	elseif opcode == 4 then
		pending.surrounding_deletion = { before_length_bytes = read_u32(payload, 0), after_length_bytes = read_u32(payload, 4) }
	elseif opcode == 5 then -- done
		self.pending = no_event()
		local preedit, shown = pending.preedit, self.preedit
		local same = preedit == shown or preedit and shown and preedit.text == shown.text
			and preedit.cursor_start_byte == shown.cursor_start_byte and preedit.cursor_end_byte == shown.cursor_end_byte
		if self.state and not (same and not pending.committed_text and not pending.surrounding_deletion) then
			self.preedit = preedit
			self.since_ime = true
			self.emit(pending)
		end
		-- Changes that were made before the compositor had processed every commit
		-- are only sent after a `done` for the last one (text-input-v3, done).
		self.in_sync = read_u32(payload, 0) == self.commits
		if self.in_sync then self:update() end
	end
end

-- Sends the parts of the state that have changed, then commits.
function TextInput:update()
	if not self.entered then return end
	local conn, id = self.conn, self.id
	local st, sent = self.state, self.sent
	local changed = false
	if not st then
		if sent.enabled ~= false then
			conn:send(id, 2) -- disable
			self.sent = nothing_sent()
			self.sent.enabled = false
			changed = true
		end
	elseif self.in_sync or not sent.enabled then
		if not sent.enabled then
			conn:send(id, 1) -- enable
			sent = nothing_sent()
			sent.enabled = true
			self.sent = sent
			changed = true
		end
		local text, cursor, anchor = clip_surrounding(st.text, st.cursor_byte, st.anchor_byte, SURROUNDING_MAX)
		local surrounding = wire.string(text) .. u32(cursor) .. u32(anchor)
		if sent.surrounding ~= surrounding then
			if sent.surrounding then
				conn:send(id, 4, u32(self.since_ime and CAUSE_INPUT_METHOD or CAUSE_OTHER)) -- set_text_change_cause
			end
			conn:send(id, 3, surrounding) -- set_surrounding_text
			sent.surrounding, changed = surrounding, true
		end
		local purpose = st.purpose == "password" and PURPOSE_PASSWORD or PURPOSE_NORMAL
		local hint = (st.multiline and HINT_MULTILINE or 0)
			+ (purpose == PURPOSE_PASSWORD and HINT_HIDDEN + HINT_SENSITIVE or 0)
		local content = u32(hint) .. u32(purpose)
		if sent.content ~= content then
			conn:send(id, 5, content) -- set_content_type
			sent.content, changed = content, true
		end
		-- set_cursor_rectangle expects coordinates of the surface that was entered.
		local r, left, top = st.caret_rect, self.place_of(self.surface)
		local x, y = r.x - (left or 0), r.y - (top or 0)
		local x0, y0 = math.floor(x), math.floor(y)
		local rect = u32(x0) .. u32(y0) .. u32(math.ceil(x + r.width) - x0) .. u32(math.ceil(y + r.height) - y0)
		if sent.rect ~= rect then
			conn:send(id, 6, rect) -- set_cursor_rectangle
			sent.rect, changed = rect, true
		end
	end
	if changed then
		conn:send(id, 7) -- commit
		self.commits = self.commits + 1
		self.since_ime = false
	end
end

function TextInput:set(state)
	--: is(state, Optional(State))
	--: returns()
	if not state then self.preedit = nil end
	self.state = state
	self:update()
end

return function(conn, seat, place_of, emit)
	--: is(conn, Connection)
	--: is(place_of, Function({ Number }, { Optional(Number), Optional(Number) }))
	--: is(emit, Function({ Event }, {}))
	local global = conn:global("zwp_text_input_manager_v3")
	if not global then return nil end
	local manager, id = conn:bind(global, 1), conn:new_id()
	local self = setmetatable({ conn = conn, id = id, place_of = place_of, surface = 0, emit = emit, commits = 0, pending = no_event(),
		sent = nothing_sent(), state = nil, preedit = nil, entered = false, in_sync = false, since_ime = false }, TextInput)
	conn:adopt(id, function(opcode, payload) self:event(opcode, payload) end)
	conn:send(manager, 1, u32(id) .. u32(seat)) -- get_text_input
	return self
end
