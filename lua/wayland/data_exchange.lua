-- Data exchange between programs: the clipboard, the primary selection (pasted with a middle click), and drag and drop. All work the same
-- way: one program offers something in several types, and another reads one of them, through pipes that are served while the window's
-- connection waits.
local connections = require("wayland.connection")
local data_exchange = require("window.data_exchange")
local descriptors = require("linux.descriptors")
local system_clipboard = require("clipboard.system_clipboard")
local windows = require("window.window")
local wire = require("wayland.wire_format")

local u32, read_u32, read_fixed, read_string = wire.u32, wire.read_u32, wire.read_fixed, wire.read_string

--: local DataSource = data_exchange.DataSource
--: local DataOffer = data_exchange.DataOffer
--: local PressedModifiers = data_exchange.PressedModifiers

-- The opcodes of a protocol for selections.
-- has_serial: Whether set_selection needs the serial of the input event that caused it.
-- primary_selection_event: nil if the protocol has none. Its offers are destroyed at once.
-- enter_event: nil if the protocol has no drag and drop.
--: SelectionProtocol = {
--:   manager_interface = String, max_version = Number, has_serial = Boolean, primary_selection_event = Optional(Number),
--:   set_selection_request = Number, receive_request = Number, destroy_offer_request = Number, send_event = Number,
--:   cancelled_event = Number, selection_event = Number, enter_event = Optional(Number),
--: }
-- version: Of the manager.
-- offered_types: The MIME types of each offer, by its id.
-- offer_id: The current selection.
-- source_id, data_source: Set while the selection is from this program.
-- on_changed: Called when the selection is replaced.
--: Selection = {
--:   protocol = SelectionProtocol, manager_id = Number, version = Number, device_id = Number,
--:   offered_types = Map(Number, Map(String, Boolean)), offer_id = Optional(Number), source_id = Optional(Number),
--:   data_source = Optional(DataSource), on_changed = Optional(Function({}, {})),
--: }
-- What is being dragged over a surface of this program.
-- is_accepted: Whether a type was accepted.
-- action: Chosen by the compositor. 0: none.
-- pressed_modifiers: Those at the drop.
--: DropTarget = {
--:   offer_id = Number, surface_id = Number, x = Number, y = Number, data_offer = DataOffer, is_accepted = Boolean, action = Number,
--:   is_dropped = Boolean, pressed_modifiers = Optional(PressedModifiers),
--: }
-- Receives the phase, the data, the id of the wl_surface, and x and y in it in logical pixels. After "drop", the receiver has to call
-- finish_reading of the data once.
--: DragHandler = Function({ windows.DragPhase, DataOffer, Number, Number, Number }, {})
-- Calls the callback with whether the pointer is on this wl_surface.
--: DropTargetCheck = Function({ Number, Function({ Boolean }, {}) }, {})

local M = {}
local Selections = {}
Selections.__index = Selections

local SELECTION_PROTOCOLS = {
	clipboard = { manager_interface = "wl_data_device_manager", max_version = 3, has_serial = true, primary_selection_event = nil,
		set_selection_request = 1, receive_request = 1, destroy_offer_request = 2, send_event = 1, cancelled_event = 2, selection_event = 5,
		enter_event = 1 },
	primary = { manager_interface = "zwp_primary_selection_device_manager_v1", max_version = 1, has_serial = true,
		primary_selection_event = nil, set_selection_request = 0, receive_request = 0, destroy_offer_request = 1, send_event = 0,
		cancelled_event = 1, selection_event = 1, enter_event = nil },
}
--: is(SELECTION_PROTOCOLS, Map(String, SelectionProtocol))

-- Data control: the clipboard for programs without focus.
local function create_data_control_protocol(manager_interface)
	--: is(manager_interface, String)
	--: returns(SelectionProtocol)
	return { manager_interface = manager_interface, max_version = 1, has_serial = false, primary_selection_event = 3,
		set_selection_request = 0, receive_request = 0, destroy_offer_request = 1, send_event = 0, cancelled_event = 1, selection_event = 1,
		enter_event = nil }
end
-- They only differ in their names. The newer one comes first.
local DATA_CONTROL_PROTOCOLS = {
	create_data_control_protocol("ext_data_control_manager_v1"), create_data_control_protocol("zwlr_data_control_manager_v1"),
}

-- wl_data_device_manager.dnd_action. As a target, this program only ever answers COPY, even if it moves the files itself: after MOVE, the
-- source may delete them. As a source, it offers MOVE only for files and if Shift is pressed at the start, because file managers prefer
-- moving if it's offered. It never deletes anything afterward.
local COPY, MOVE = 1, 2
-- The actions that the source of each offer allows (wl_data_offer.source_actions), by the offer's types.
local source_actions = weak_map() --: is(source_actions, Map(Map(String, Boolean), Number))
-- The modifiers that were pressed when the current drag from this program began. Some compositors, such as sway, report none to any window
-- during a drag.
local own_drag_modifiers = nil --: is(own_drag_modifiers, Optional(PressedModifiers))
-- Ends the current drag from this program as dropped outside. It's shared by all windows, because each has its own connection, and the drop
-- can arrive at another one's.
local end_own_drag_outside = nil --: is(end_own_drag_outside, Optional(Function({}, {})))

local function ignore()
	--: returns()
end
local ignore_drag = function() end --: is(ignore_drag, DragHandler)

-- Reads one type of an offer. Returns a function that stops reading.
local function read_offer(self, selection, offer_id, media_type, callback, max_bytes)
	--: is(self, Selections); is(selection, Selection); is(offer_id, Number); is(media_type, String)
	--: is(callback, Function({ Optional(String) }, {})); is(max_bytes, Optional(Number))
	--: returns(Function({}, {}))
	local is_stopped, close_pipe = false, ignore --: is(close_pipe, Function({}, {}))
	local function stop()
		--: returns()
		is_stopped = true
		close_pipe()
	end
	local function deliver(data)
		--: is(data, Optional(String))
		--: returns()
		self.schedule(function() if not is_stopped then callback(data) end end)
	end
	local types = selection.offered_types[offer_id]
	if not types or not types[media_type] then
		deliver(nil)
		return stop
	end
	local pipe = self.descriptors.create_pipe()
	if not pipe then
		deliver(nil)
		return stop
	end
	self.connection:send(offer_id, selection.protocol.receive_request, wire.string(media_type), { pipe.write_end })
	self.descriptors.close(pipe.write_end)
	close_pipe = self.descriptors.read_all_and_close(pipe.read_end, deliver, max_bytes)
	return stop
end

-- on_drag: Called when any program drags something over the surfaces of this connection.
-- get_pressed_modifiers: Returns nil if the window doesn't receive the modifiers now.
function Selections:set_drag_handler(on_drag, get_pressed_modifiers)
	--: is(on_drag, DragHandler); is(get_pressed_modifiers, Function({}, { Optional(PressedModifiers) }))
	--: returns()
	self.on_drag, self.get_pressed_modifiers = on_drag, get_pressed_modifiers
end

-- Sets a check for each drop. This is for Hyprland, where a drop outside of any surface arrives at the surface that the pointer left last.
-- If the pointer isn't on the surface, on_drag receives "leave" instead of "drop", and a drag from this program ends as "dropped outside".
function Selections:set_drop_target_check(check_drop_target)
	--: is(check_drop_target, DropTargetCheck)
	--: returns()
	self.check_drop_target = check_drop_target
end

-- Reports a "move", because the effect of a drag can depend on the modifiers.
function Selections:on_modifiers_changed()
	--: returns()
	self:report_drag("move")
end

function Selections:report_drag(drag_phase)
	--: is(drag_phase, windows.DragPhase)
	--: returns()
	local target = self.drop_target
	if target then self.on_drag(drag_phase, target.data_offer, target.surface_id, target.x, target.y) end
end

local function handle_drag_enter(self, selection, payload)
	--: is(self, Selections); is(selection, Selection); is(payload, String)
	--: returns()
	local serial, surface_id, offer_id = read_u32(payload, 0), read_u32(payload, 4), read_u32(payload, 16)
	self.drop_target = nil
	local types = selection.offered_types[offer_id]
	if offer_id == 0 or not types then return end
	local connection = self.connection
	local target = nil --: is(target, Optional(DropTarget))
	local data_offer = {
		media_types = types,
		get_pressed_modifiers = function()
			if target and target.is_dropped then return target.pressed_modifiers end
			return self.get_pressed_modifiers() or own_drag_modifiers
		end,
		is_move_allowed = function() return math.floor((source_actions[types] or 0) / MOVE) % 2 == 1 end,
		read = function(media_type, callback) read_offer(self, selection, offer_id, media_type, callback, nil) end,
		read_with_limit = function(media_type, max_bytes, callback)
			return read_offer(self, selection, offer_id, media_type, callback, max_bytes)
		end,
		set_accepted_type = function(media_type)
			if not target or not selection.offered_types[offer_id] then return end
			target.is_accepted = media_type ~= nil
			connection:send(offer_id, 0, u32(serial) .. (media_type and wire.string(media_type) or u32(0))) -- accept
			if selection.version >= 3 then
				local action = u32(media_type and COPY or 0)
				connection:send(offer_id, 4, action .. action) -- set_actions
			end
		end,
		finish_reading = function()
			-- finish is a protocol error if nothing was accepted.
			if target and selection.offered_types[offer_id] and target.is_accepted and target.action ~= 0 and selection.version >= 3 then
				connection:send(offer_id, 3, "")
			end
			self:destroy_offer(selection, offer_id)
		end,
	}
	--: is(data_offer, DataOffer)
	target = { offer_id = offer_id, surface_id = surface_id, x = read_fixed(payload, 8), y = read_fixed(payload, 12), data_offer = data_offer,
		is_accepted = false, action = 0, is_dropped = false, pressed_modifiers = nil }
	self.drop_target = target
	self:report_drag("enter")
end

local function handle_drop(self, selection, target)
	--: is(self, Selections); is(selection, Selection); is(target, DropTarget)
	--: returns()
	local data_offer = target.data_offer
	target.pressed_modifiers = data_offer.get_pressed_modifiers and data_offer.get_pressed_modifiers()
	target.is_dropped = true
	self.drop_target = nil
	local check_drop_target = self.check_drop_target
	if not check_drop_target then return self.on_drag("drop", data_offer, target.surface_id, target.x, target.y) end
	check_drop_target(target.surface_id, function(is_over_surface)
		if is_over_surface then return self.on_drag("drop", data_offer, target.surface_id, target.x, target.y) end
		self.on_drag("leave", data_offer, target.surface_id, target.x, target.y)
		-- Destroyed without `finish`, because nothing was accepted.
		self:destroy_offer(selection, target.offer_id)
		local end_drag = end_own_drag_outside
		if end_drag then end_drag() end
	end)
end

function Selections:handle_device_event(selection, opcode, payload)
	--: is(selection, Selection); is(opcode, Number); is(payload, String)
	--: returns()
	local protocol, target = selection.protocol, self.drop_target
	if opcode == 0 then -- data_offer, whose MIME types follow
		local offer_id, types = read_u32(payload, 0), {} --: is(types, Map(String, Boolean))
		selection.offered_types[offer_id] = types
		self.connection:set_event_handler(offer_id, function(offer_opcode, offer_payload)
			if offer_opcode == 0 then -- offer
				types[(read_string(offer_payload, 0))] = true
			elseif offer_opcode == 1 then -- source_actions
				source_actions[types] = read_u32(offer_payload, 0)
			end
			local current_target = self.drop_target
			if offer_opcode == 2 and current_target and current_target.offer_id == offer_id then -- action
				current_target.action = read_u32(offer_payload, 0)
			end
		end)
	elseif opcode == protocol.selection_event then
		local offer_id, old_offer_id = read_u32(payload, 0), selection.offer_id
		if old_offer_id and old_offer_id ~= offer_id then self:destroy_offer(selection, old_offer_id) end
		selection.offer_id = offer_id ~= 0 and offer_id or nil
		local on_changed = selection.on_changed
		if on_changed then on_changed() end
	elseif opcode == protocol.primary_selection_event then
		self:destroy_offer(selection, read_u32(payload, 0))
	elseif not protocol.enter_event then
		return
	elseif opcode == protocol.enter_event then
		handle_drag_enter(self, selection, payload)
	elseif opcode == 2 and target then -- leave, which also comes after a drop while the data is still being read
		self:report_drag("leave")
		self:destroy_offer(selection, target.offer_id)
		self.drop_target = nil
	elseif opcode == 3 and target then -- motion
		target.x, target.y = read_fixed(payload, 4), read_fixed(payload, 8)
		self:report_drag("move")
	elseif opcode == 4 and target then -- drop
		handle_drop(self, selection, target)
	end
end

-- Does nothing if the offer was already destroyed.
function Selections:destroy_offer(selection, offer_id)
	--: is(selection, Selection); is(offer_id, Number)
	--: returns()
	if selection.offered_types[offer_id] then
		selection.offered_types[offer_id] = nil
		self.connection:destroy(offer_id, selection.protocol.destroy_offer_request)
	end
end

-- Returns the id of a new source object for the data.
-- on_canceled: Receives the id when the source isn't needed anymore.
-- on_source_event: Receives the opcode and the payload of all events except send and cancelled.
local function create_source(self, selection, data_source, on_canceled, on_source_event)
	--: is(self, Selections); is(selection, Selection); is(data_source, DataSource); is(on_canceled, Function({ Number }, {}))
	--: is(on_source_event, Function({ Number, String }, {}))
	--: returns(Number)
	local connection, protocol = self.connection, selection.protocol
	local source_id = connection:new_id(nil, { [protocol.send_event] = true })
	connection:set_event_handler(source_id, function(opcode, payload, descriptor)
		if opcode == protocol.send_event and descriptor then
			local is_answered = false
			data_source.provide_data(read_string(payload, 0), function(bytes)
				if is_answered then return end
				is_answered = true
				if bytes then self.descriptors.write_all_and_close(descriptor, bytes) else self.descriptors.close(descriptor) end
			end)
		elseif opcode == protocol.cancelled_event then
			connection:destroy(source_id, 1)
			on_canceled(source_id)
		else
			on_source_event(opcode, payload)
		end
	end)
	connection:send(selection.manager_id, 0, u32(source_id)) -- create_source
	for _, media_type in ipairs(data_source.media_types) do connection:send(source_id, 0, wire.string(media_type)) end -- offer
	return source_id
end

-- Offers data as a selection until another program replaces it. nil: Withdraws the data of this program.
-- input_serial: Of the input event that caused this.
function Selections:set_data_source(selection_name, data_source, input_serial)
	--: is(selection_name, String); is(data_source, Optional(DataSource)); is(input_serial, Number)
	--: returns()
	local selection = self.selections[selection_name]
	if not selection then return end
	local connection, protocol = self.connection, selection.protocol
	local serial_argument = protocol.has_serial and u32(input_serial) or ""
	local old_source_id = selection.source_id
	if old_source_id then
		connection:destroy(old_source_id, 1)
		local on_offer_ended = selection.data_source and selection.data_source.on_offer_ended
		selection.source_id, selection.data_source = nil, nil
		if on_offer_ended then on_offer_ended("replaced") end
	end
	if not data_source then
		if old_source_id then connection:send(selection.device_id, protocol.set_selection_request, u32(0) .. serial_argument) end
		return
	end
	local source_id = create_source(self, selection, data_source, function(canceled_id)
		if selection.source_id ~= canceled_id then return end
		selection.source_id, selection.data_source = nil, nil
		local on_offer_ended = data_source.on_offer_ended
		if on_offer_ended then on_offer_ended("replaced") end
	end, ignore)
	connection:send(selection.device_id, protocol.set_selection_request, u32(source_id) .. serial_argument)
	selection.source_id, selection.data_source = source_id, data_source
end

-- Returns whether data of this program is still a selection. The connection has to stay open that long.
function Selections:is_owner()
	--: returns(Boolean)
	for _, selection in pairs(self.selections) do if selection.source_id then return true end end
	return false
end

-- Returns whether data of this program is still on the clipboard. The primary selection doesn't count, because nobody expects a program to
-- keep running for it.
function Selections:owns_clipboard()
	--: returns(Boolean)
	local clipboard = self.selections.clipboard
	return clipboard ~= nil and clipboard.source_id ~= nil
end

-- Starts a drag. Returns false if that's not possible. Calls data_source.on_offer_ended at the end.
-- origin_surface_id: The wl_surface that was pressed.
-- icon_surface_id: A wl_surface to show at the pointer.
function Selections:start_drag(data_source, input_serial, origin_surface_id, icon_surface_id, pressed_modifiers)
	--: is(data_source, DataSource); is(input_serial, Number); is(origin_surface_id, Number); is(icon_surface_id, Optional(Number))
	--: is(pressed_modifiers, PressedModifiers)
	--: returns(Boolean)
	local selection = self.selections.clipboard
	if not selection then return false end
	local connection, is_ended = self.connection, false
	local function end_drag(end_reason)
		--: is(end_reason, data_exchange.OfferEndReason)
		--: returns()
		if is_ended then return end
		is_ended = true
		if own_drag_modifiers == pressed_modifiers then own_drag_modifiers, end_own_drag_outside = nil, nil end
		local on_offer_ended = data_source.on_offer_ended
		if on_offer_ended then on_offer_ended(end_reason) end
	end
	local source_id = nil --: is(source_id, Optional(Number))
	local new_source_id = create_source(self, selection, data_source, function() end_drag("canceled") end, function(opcode)
		if opcode ~= 4 or not source_id then return end -- dnd_finished
		connection:destroy(source_id, 1)
		end_drag("accepted")
	end)
	source_id = new_source_id
	if selection.version >= 3 then
		local actions = data_source.allows_move and pressed_modifiers.is_shift_pressed and COPY + MOVE or COPY
		connection:send(new_source_id, 2, u32(actions)) -- set_actions
	end
	connection:send(selection.device_id, 0, u32(new_source_id) .. u32(origin_surface_id) .. u32(icon_surface_id or 0)
		.. u32(input_serial)) -- start_drag
	own_drag_modifiers, end_own_drag_outside = pressed_modifiers, function() end_drag("dropped outside") end
	return true
end

-- Returns the current content, also if it's from this program, or nil if there is none.
function Selections:get_data_offer(selection_name)
	--: is(selection_name, String)
	--: returns(Optional(DataOffer))
	local selection = self.selections[selection_name]
	if not selection then return nil end
	local data_source, offer_id = selection.data_source, selection.offer_id
	if data_source then return data_exchange.create_local_offer(data_source, self.schedule) end
	if not offer_id then return nil end
	return { media_types = selection.offered_types[offer_id] or {}, set_accepted_type = ignore, finish_reading = ignore,
		read = function(media_type, callback) read_offer(self, selection, offer_id, media_type, callback, nil) end }
end

-- Calls the callback with the text, or nil if there is none, during the window's poll.
function Selections:read_text(selection_name, callback)
	--: is(selection_name, String); is(callback, Function({ Optional(String) }, {}))
	--: returns()
	local data_offer = self:get_data_offer(selection_name)
	if data_offer then return data_exchange.read_text(data_offer, callback) end
	self.schedule(function() callback(nil) end)
end

-- Returns nil if the compositor doesn't support the protocol.
local function add_selection(self, selection_name, protocol, seat_id)
	--: is(self, Selections); is(selection_name, String); is(protocol, SelectionProtocol); is(seat_id, Number)
	--: returns(Optional(Selection))
	local connection = self.connection
	local global = connection:find_global(protocol.manager_interface)
	if not global then return nil end
	local manager_id, version = connection:bind(global, protocol.max_version)
	local device_id = connection:new_id()
	local selection = { protocol = protocol, manager_id = manager_id, version = version, device_id = device_id, offered_types = {},
		offer_id = nil, source_id = nil, data_source = nil, on_changed = nil }
	--: is(selection, Selection)
	connection:set_event_handler(device_id, function(opcode, payload) self:handle_device_event(selection, opcode, payload) end)
	connection:send(manager_id, 1, u32(device_id) .. u32(seat_id)) -- get_data_device, get_device
	self.selections[selection_name] = selection
	return selection
end

local function create_empty_selections(connection, descriptor_functions, schedule)
	--: is(connection, connections.Connection); is(descriptor_functions, descriptors.DescriptorFunctions); is(schedule, Function({ Function({}, {}) }, {}))
	--: returns(Selections)
	local self = setmetatable({ connection = connection, descriptors = descriptor_functions, schedule = schedule, selections = {},
		drop_target = nil, check_drop_target = nil, on_drag = ignore_drag, get_pressed_modifiers = function() return nil end }, Selections)
	--: is(self.selections, Map(String, Selection)); is(self.drop_target, Optional(DropTarget))
	--: is(self.check_drop_target, Optional(DropTargetCheck)); is(self.on_drag, DragHandler)
	--: is(self.get_pressed_modifiers, Function({}, { Optional(PressedModifiers) }))
	return self
end

-- Creates the selections and the drag and drop of a window.
-- schedule: Calls a function during the window's poll.
function M.create_selections(connection, seat_id, descriptor_functions, schedule)
	--: is(connection, connections.Connection); is(seat_id, Number); is(descriptor_functions, descriptors.DescriptorFunctions)
	--: is(schedule, Function({ Function({}, {}) }, {}))
	--: returns(Selections)
	local self = create_empty_selections(connection, descriptor_functions, schedule)
	for selection_name, protocol in pairs(SELECTION_PROTOCOLS) do add_selection(self, selection_name, protocol, seat_id) end
	return self
end

-- Returns the clipboard for a program without focus, or nil if the compositor doesn't support data control.
-- connection: One that is only used for this, and stays open.
-- request_focused_program: Called as soon as something is copied. Returns find_program of the Change in clipboard.system_clipboard.
function M.create_system_clipboard(connection, seat_id, descriptor_functions, schedule, request_focused_program)
	--: is(connection, connections.Connection); is(seat_id, Number); is(descriptor_functions, descriptors.DescriptorFunctions)
	--: is(schedule, Function({ Function({}, {}) }, {}))
	--: is(request_focused_program, Function({}, { Function({ Function({ Optional(String), Boolean }, {}) }, {}) }))
	--: returns(Optional(system_clipboard.SystemClipboard))
	local self = create_empty_selections(connection, descriptor_functions, schedule)
	local found = nil --: is(found, Optional(Selection))
	for _, protocol in ipairs(DATA_CONTROL_PROTOCOLS) do found = found or add_selection(self, "clipboard", protocol, seat_id) end
	local selection = found
	if not selection then return nil end
	return {
		follow = function(on_change)
			selection.on_changed = function()
				local find_program = request_focused_program()
				schedule(function() on_change({ clipboard_content = self:get_data_offer("clipboard"), find_program = find_program }) end)
			end
		end,
		offer = function(data_source) self:set_data_source("clipboard", data_source, 0) end,
		close = function() selection.on_changed = nil end,
	}
end

M.Selections = Selections

return M
