-- Input methods through the compositor (text-input-unstable-v3).
--
--   text_input(conn, seat, surface, emit) -> text_input, or nil when the
--     compositor has none
--     conn: window.connection; seat, surface: its wl_seat and wl_surface
--     emit(event): takes the window's ime events
--   text_input:set(state): the focused text field, or nil; state: as the
--     window's set_text_input takes it, with rect in logical pixels.
local wire = require("window.wire")

local u32, read_u32, read_i32, read_string = wire.u32, wire.read_u32, wire.read_i32, wire.read_string

local TextInput = {}
TextInput.__index = TextInput

-- text-input-v3 content purposes and hints.
local PURPOSE = { normal = 0, password = 8 }
local HINT_MULTILINE, HINT_HIDDEN, HINT_SENSITIVE = 0x200, 0x40, 0x80
local CAUSE_INPUT_METHOD, CAUSE_OTHER = 0, 1
-- set_surrounding_text's limit (a Wayland message's size bounds it).
local SURROUNDING_MAX = 4000

-- The largest piece of text around the cursor (and as much of the
-- selection as fits) within max bytes, cut at code point boundaries;
-- returns text, cursor, anchor.
local function clip_surrounding(text, cursor, anchor, max)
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

function TextInput:event(opcode, payload)
	local pending = self.pending
	if opcode == 0 then -- enter
		if read_u32(payload, 0) == self.surface then
			self.entered, self.in_sync, self.sent = true, true, {}
			self:update()
		end
	elseif opcode == 1 then -- leave
		self.entered, self.sent = false, {}
		if self.preedit and self.state then self.emit({ type = "ime", preedit = false }) end
		self.preedit = false
	elseif opcode == 2 then
		local text, o = read_string(payload, 0)
		local b, e = read_i32(payload, o), read_i32(payload, o + 4)
		-- A cursor range is the part being converted, shown highlighted
		-- (text-input-v3, preedit_string).
		local segments = b >= 0 and e >= 0 and b ~= e and { { start = math.min(b, e), finish = math.max(b, e),
			style = "highlight" } } or nil
		pending.preedit = text ~= "" and { text = text, cursor_begin = b >= 0 and b or nil,
			cursor_end = e >= 0 and e or nil, segments = segments } or false
	elseif opcode == 3 then
		local text = read_string(payload, 0)
		pending.commit = text ~= "" and text or nil
	elseif opcode == 4 then
		pending.delete = { before = read_u32(payload, 0), after = read_u32(payload, 4) }
	elseif opcode == 5 then -- done
		self.pending = {}
		local preedit, shown = pending.preedit or false, self.preedit
		local same = preedit == shown or preedit and shown and preedit.text == shown.text
			and preedit.cursor_begin == shown.cursor_begin and preedit.cursor_end == shown.cursor_end
		if self.state and not (same and not pending.commit and not pending.delete) then
			self.preedit = preedit
			self.since_ime = true
			self.emit({ type = "ime", preedit = preedit, commit = pending.commit, delete = pending.delete })
		end
		-- State changes made while the compositor had not yet seen every
		-- commit wait for a done that has (text-input-v3, done).
		self.in_sync = read_u32(payload, 0) == self.commits
		if self.in_sync then self:update() end
	end
end

-- Sends what changed of the state, then commits.
function TextInput:update()
	if not self.entered then return end
	local conn, id = self.conn, self.id
	local st, sent = self.state, self.sent
	local changed = false
	if not st then
		if sent.enabled ~= false then
			conn:send(id, 2) -- disable
			self.sent = { enabled = false }
			changed = true
		end
	elseif self.in_sync or not sent.enabled then
		if not sent.enabled then
			conn:send(id, 1) -- enable
			sent = { enabled = true }
			self.sent = sent
			changed = true
		end
		local text, cursor, anchor = clip_surrounding(st.text, st.cursor, st.anchor, SURROUNDING_MAX)
		local surrounding = wire.string(text) .. u32(cursor) .. u32(anchor)
		if sent.surrounding ~= surrounding then
			if sent.surrounding then
				conn:send(id, 4, u32(self.since_ime and CAUSE_INPUT_METHOD or CAUSE_OTHER)) -- set_text_change_cause
			end
			conn:send(id, 3, surrounding) -- set_surrounding_text
			sent.surrounding, changed = surrounding, true
		end
		local purpose = PURPOSE[st.purpose or "normal"]
		local hint = (st.multiline and HINT_MULTILINE or 0)
			+ (purpose == PURPOSE.password and HINT_HIDDEN + HINT_SENSITIVE or 0)
		local content = u32(hint) .. u32(purpose)
		if sent.content ~= content then
			conn:send(id, 5, content) -- set_content_type
			sent.content, changed = content, true
		end
		local r = st.rect
		local x0, y0 = math.floor(r.x), math.floor(r.y)
		local rect = u32(x0) .. u32(y0) .. u32(math.ceil(r.x + r.w) - x0) .. u32(math.ceil(r.y + r.h) - y0)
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
	if not state then self.preedit = false end
	self.state = state
	self:update()
end

return function(conn, seat, surface, emit)
	local global = conn:global("zwp_text_input_manager_v3")
	if not global then return nil end
	local self = setmetatable({ conn = conn, surface = surface, emit = emit, commits = 0, pending = {}, sent = {},
		preedit = false }, TextInput)
	local manager = conn:bind(global, 1)
	self.id = conn:new_id(function(opcode, payload) self:event(opcode, payload) end)
	conn:send(manager, 1, u32(self.id) .. u32(seat)) -- get_text_input
	return self
end
