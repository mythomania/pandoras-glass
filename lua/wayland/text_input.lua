-- Input methods through the compositor (text-input-unstable-v3).
local connections = require("wayland.connection")
local input_methods = require("input.input_method")
local text_input = require("window.text_input")
local wire = require("wayland.wire_format")

local u32, read_u32, read_i32, read_string = wire.u32, wire.read_u32, wire.read_i32, wire.read_string

--: local TextInputState = text_input.TextInputState
--: local InputMethodEvent = text_input.InputMethodEvent

-- get_surface_position: Receives the id of a wl_surface. Returns the position of its top left corner relative to the window in logical
-- pixels, or nil if it's neither the window nor one of its popups.
-- emit: Receives the window's input method events.
--: TextInputOptions = {
--:   connection = connections.Connection, seat_id = Number,
--:   get_surface_position = Function({ Number }, { Optional(Number), Optional(Number) }), emit = Function({ InputMethodEvent }, {}),
--: }
--: is_data_type(TextInputOptions)
-- What was sent to the compositor last. The strings are payloads of requests. nil: Nothing was sent since the last enter or enable.
--: SentTextInputState = {
--:   is_enabled = Optional(Boolean), surrounding_text = Optional(String), content_type = Optional(String),
--:   cursor_rectangle = Optional(String),
--: }

local TextInput = {}
TextInput.__index = TextInput

-- zwp_text_input_v3.content_purpose, content_hint and change_cause.
local PURPOSE_NORMAL, PURPOSE_PASSWORD = 0, 8
local HINT_MULTILINE, HINT_HIDDEN, HINT_SENSITIVE = 0x200, 0x40, 0x80
local CAUSE_INPUT_METHOD, CAUSE_OTHER = 0, 1
-- The limit for set_surrounding_text, given by the maximum size of a Wayland message.
local MAX_SURROUNDING_BYTES = 4000

-- Shortens the text to at most max_bytes around the cursor, at code point boundaries, with as much of the selection as fits. Returns the
-- text, the cursor and the anchor.
local function truncate_surrounding_text(text, cursor_byte, anchor_byte, max_bytes)
	--: is(text, String); is(cursor_byte, Number); is(anchor_byte, Number); is(max_bytes, Number)
	--: returns(String, Number, Number)
	if #text <= max_bytes then return text, cursor_byte, anchor_byte end
	local selection_start, selection_end = math.min(cursor_byte, anchor_byte), math.max(cursor_byte, anchor_byte)
	if selection_end - selection_start > max_bytes then
		if anchor_byte < cursor_byte then selection_start = cursor_byte - max_bytes else selection_end = cursor_byte + max_bytes end
	end
	local spare = max_bytes - (selection_end - selection_start)
	local first = math.max(0, selection_start - math.floor(spare / 2))
	local last = math.min(#text, first + max_bytes)
	first = math.max(0, last - max_bytes)
	local function is_continuation_byte(offset)
		--: is(offset, Number)
		--: returns(Boolean)
		local byte = text:byte(offset + 1)
		return byte ~= nil and byte >= 0x80 and byte < 0xc0
	end
	while first < #text and is_continuation_byte(first) do first = first + 1 end
	while last > first and is_continuation_byte(last) do last = last - 1 end
	local function clamp(offset)
		--: is(offset, Number)
		--: returns(Number)
		return math.min(math.max(offset, first), last) - first
	end
	return text:sub(first + 1, last), clamp(cursor_byte), clamp(anchor_byte)
end

local function create_empty_input_method_event()
	--: returns(InputMethodEvent)
	return { discriminator = "ime", preedit = nil, committed_text = nil, surrounding_deletion = nil }
end

local function create_unsent_state()
	--: returns(SentTextInputState)
	return { is_enabled = nil, surrounding_text = nil, content_type = nil, cursor_rectangle = nil }
end

-- Call this also before the surface that was entered is destroyed.
function TextInput:handle_leave()
	--: returns()
	self.has_entered, self.sent_state = false, create_unsent_state()
	if self.preedit and self.state then self.options.emit(create_empty_input_method_event()) end
	self.preedit = nil
end

function TextInput:handle_text_input_event(opcode, payload)
	--: is(opcode, Number); is(payload, String)
	--: returns()
	local pending = self.pending_event --: is(pending, InputMethodEvent)
	if opcode == 0 then -- enter
		local surface_id = read_u32(payload, 0)
		if self.options.get_surface_position(surface_id) then
			self.surface_id = surface_id
			self.has_entered, self.is_in_sync, self.sent_state = true, true, create_unsent_state()
			self:send_state()
		end
	elseif opcode == 1 then -- leave
		self:handle_leave()
	elseif opcode == 2 then -- preedit_string
		local text, offset = read_string(payload, 0)
		local cursor_begin, cursor_end = read_i32(payload, offset), read_i32(payload, offset + 4)
		-- A cursor range marks the part that is being converted, which is highlighted.
		local segments = cursor_begin >= 0 and cursor_end >= 0 and cursor_begin ~= cursor_end and { {
			start_byte = math.min(cursor_begin, cursor_end), end_byte = math.max(cursor_begin, cursor_end), style = "highlight" } } or nil
		--: is(segments, Optional(List(input_methods.PreeditSegment)))
		pending.preedit = text ~= "" and { text = text, cursor_start_byte = cursor_begin >= 0 and cursor_begin or nil,
			cursor_end_byte = cursor_end >= 0 and cursor_end or nil, segments = segments } or nil
	elseif opcode == 3 then -- commit_string
		local text = read_string(payload, 0)
		pending.committed_text = text ~= "" and text or nil
	elseif opcode == 4 then -- delete_surrounding_text
		pending.surrounding_deletion = { before_length_bytes = read_u32(payload, 0), after_length_bytes = read_u32(payload, 4) }
	elseif opcode == 5 then -- done
		self.pending_event = create_empty_input_method_event()
		local preedit, old_preedit = pending.preedit, self.preedit
		local is_same_preedit = preedit == old_preedit or preedit and old_preedit and preedit.text == old_preedit.text
			and preedit.cursor_start_byte == old_preedit.cursor_start_byte and preedit.cursor_end_byte == old_preedit.cursor_end_byte
		if self.state and not (is_same_preedit and not pending.committed_text and not pending.surrounding_deletion) then
			self.preedit = preedit
			self.is_changed_by_input_method = true
			self.options.emit(pending)
		end
		-- Changes that were made before the compositor had processed every commit are only sent after the `done` for the last one.
		self.is_in_sync = read_u32(payload, 0) == self.commit_count
		if self.is_in_sync then self:send_state() end
	end
end

-- Sends the parts of the state that have changed, and commits them.
function TextInput:send_state()
	--: returns()
	if not self.has_entered then return end
	local connection, id = self.options.connection, self.id
	local state, sent = self.state, self.sent_state
	local is_changed = false
	if not state then
		if sent.is_enabled ~= false then
			connection:send(id, 2) -- disable
			sent = create_unsent_state()
			sent.is_enabled = false
			self.sent_state = sent
			is_changed = true
		end
	elseif self.is_in_sync or not sent.is_enabled then
		if not sent.is_enabled then
			connection:send(id, 1) -- enable
			sent = create_unsent_state()
			sent.is_enabled = true
			self.sent_state = sent
			is_changed = true
		end
		local text, cursor_byte, anchor_byte = truncate_surrounding_text(state.text, state.cursor_byte, state.anchor_byte, MAX_SURROUNDING_BYTES)
		local surrounding_text = wire.string(text) .. u32(cursor_byte) .. u32(anchor_byte)
		if sent.surrounding_text ~= surrounding_text then
			if sent.surrounding_text then
				connection:send(id, 4, u32(self.is_changed_by_input_method and CAUSE_INPUT_METHOD or CAUSE_OTHER)) -- set_text_change_cause
			end
			connection:send(id, 3, surrounding_text) -- set_surrounding_text
			sent.surrounding_text, is_changed = surrounding_text, true
		end
		local purpose = state.purpose == "password" and PURPOSE_PASSWORD or PURPOSE_NORMAL
		local hint = (state.is_multiline and HINT_MULTILINE or 0) + (purpose == PURPOSE_PASSWORD and HINT_HIDDEN + HINT_SENSITIVE or 0)
		local content_type = u32(hint) .. u32(purpose)
		if sent.content_type ~= content_type then
			connection:send(id, 5, content_type) -- set_content_type
			sent.content_type, is_changed = content_type, true
		end
		-- set_cursor_rectangle expects coordinates of the surface that was entered.
		local caret_rect, surface_x, surface_y = state.caret_rect, self.options.get_surface_position(self.surface_id)
		local x, y = caret_rect.x - (surface_x or 0), caret_rect.y - (surface_y or 0)
		local left, top = math.floor(x), math.floor(y)
		local cursor_rectangle = u32(left) .. u32(top) .. u32(math.ceil(x + caret_rect.width) - left)
			.. u32(math.ceil(y + caret_rect.height) - top)
		if sent.cursor_rectangle ~= cursor_rectangle then
			connection:send(id, 6, cursor_rectangle) -- set_cursor_rectangle
			sent.cursor_rectangle, is_changed = cursor_rectangle, true
		end
	end
	if is_changed then
		connection:send(id, 7) -- commit
		self.commit_count = self.commit_count + 1
		self.is_changed_by_input_method = false
	end
end

-- Sets the focused text field. nil: None has the focus.
function TextInput:set_state(state)
	--: is(state, Optional(TextInputState))
	--: returns()
	if not state then self.preedit = nil end
	self.state = state
	self:send_state()
end

-- Returns nil if the compositor doesn't support text-input-unstable-v3.
return function(options)
	--: is(options, TextInputOptions)
	--: returns(Optional(TextInput))
	local connection = options.connection
	local global = connection:find_global("zwp_text_input_manager_v3")
	if not global then return nil end
	local manager_id, id = connection:bind(global, 1), connection:new_id()
	local self = setmetatable({ options = options, id = id, surface_id = 0, commit_count = 0,
		pending_event = create_empty_input_method_event(), sent_state = create_unsent_state(), state = nil, preedit = nil, has_entered = false, is_in_sync = false,
		is_changed_by_input_method = false }, TextInput)
	--: is(self.state, Optional(TextInputState)); is(self.preedit, Optional(input_methods.InputMethodPreedit))
	--: is(self.pending_event, InputMethodEvent)
	connection:set_event_handler(id, function(opcode, payload) self:handle_text_input_event(opcode, payload) end)
	connection:send(manager_id, 1, u32(id) .. u32(options.seat_id)) -- get_text_input
	return self
end
