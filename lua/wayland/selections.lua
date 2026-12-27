-- Data exchange between programs: the clipboard, the primary selection (pasted with a middle click), and drag and drop. All work the
-- same way: one program offers something in several types, and another reads one of them, through pipes that are served while the
-- window's connection waits.
--
--   selections(conn, seat, pipes, later) -> selections
--     conn: wayland.connection; seat: its wl_seat
--     pipes: linux.descriptors' pipe, close, read_all and write_all
--     later(fn): runs fn from within the window's poll
--   selections:offer(which, offered, serial): as "clipboard" or "primary", until another program replaces it; nil withdraws it. serial: of
--     the input event that caused it
--   selections:is_owner() -> whether something offered here is still a selection. The connection has to stay open that long
--   selections:given(which) -> the current content, including our own, or nil
--   selections:set(which, text, serial), selections:get(which, fn): the same for text. fn(text or nil), from within poll
--   selections:drag(offered, serial, from, icon, keys) -> whether it started. from: the wl_surface that was pressed; icon: a wl_surface to show
--     at the pointer, or nil; keys: the modifiers held. Calls offered.ended at the end
--   selections.of_desktop(conn, seat, pipes, later, in_front) -> clipboard.system_clipboard's SystemClipboard, through data control, or nil if the compositor doesn't have that. The connection has to
--     be one of its own, which stays. in_front() -> the find_program of a Change; called as soon as something is copied
--   selections:keys_changed(): the modifiers are others now; what is dragged is told as moved, as it can depend on them
--   selections:hear(on_drag, keys): keys() -> the modifiers held, or nil if this window doesn't get them now. on_drag(what, given, on, x, y) is called when something is dragged over our surfaces, by any program. what: "enter",
--     "move", "leave", "drop"; on: the wl_surface; x, y: in it. After "drop", given.done() has to be called once
--   selections:check_drops(is_meant): is_meant(on, told) is asked at each drop: told(whether the pointer is on that surface). For Hyprland, where a drop on nothing comes to the surface that
--     the pointer left last. If it isn't, "leave" is told instead of "drop", and a drag from this program ends with offered.ended(false, true)
local descriptors = require("linux.descriptors")
local latin1 = require("window.latin1")
local libc = require("c.libc")
local selections = require("window.selections")
local system_clipboard = require("clipboard.system_clipboard")
local wire = require("wayland.wire")

local u32, read_u32, read_fixed, read_string = wire.u32, wire.read_u32, wire.read_fixed, wire.read_string

--: local Descriptor = libc.Descriptor
--: Handler = Function({ Number, String, Optional(Descriptor) }, {})
--: Connection = { new_id = Method({ Optional(Handler), Optional(Map(Number, Boolean)) }, { Number }), adopt = Method({ Number, Handler }, {}), send = Method({ Number, Number, String, Optional(List(Descriptor)) }, {}), destroy = Method({ Number, Number }, {}), global = Method({ String }, { Optional(wire.Global) }), bind = Method({ wire.Global, Number, Optional(Handler) }, { Number, Number }) }

--: local Offered = selections.Offered
--: local Given = selections.Given
--: local Keys = selections.Keys


-- ev_primary: the primary selection, which nobody here wants. has_serial: whether set_selection needs the input event that caused it.
--: Kind = { global = String, version = Number, has_serial = Boolean, ev_primary = Optional(Number), set_selection = Number, receive = Number, offer_destroy = Number, ev_send = Number, ev_cancelled = Number, ev_selection = Number, ev_enter = Optional(Number) }
-- offers: the MIME types of each. offer: the current selection.
-- source, ours: set while we own the selection. version: of the manager. changed(): called when the selection is a different one
--: Selection = { kind = Kind, manager = Number, version = Number, device = Number, offers = Map(Number, Map(String, Boolean)), offer = Optional(Number), source = Optional(Number), ours = Optional(Offered), changed = Optional(Function({}, {})) }
-- serial: of its "enter". taken: whether a type was accepted. action: chosen by the compositor, 0 for none. keys: held at the drop
--: Over = { offer = Number, serial = Number, on = Number, x = Number, y = Number, given = Given, taken = Boolean, action = Number, is_dropped = Boolean, keys = Optional(Keys) }

local M = {}
local Selections = {}
Selections.__index = Selections

-- Opcodes of the two selection protocols: wl_data_device_manager (the
-- clipboard, and drag and drop) and
-- zwp_primary_selection_device_manager_v1.
local KINDS = {
	clipboard = { global = "wl_data_device_manager", version = 3, has_serial = true, ev_primary = nil, set_selection = 1, receive = 1, offer_destroy = 2,
		ev_send = 1, ev_cancelled = 2, ev_selection = 5, ev_enter = 1 },
	primary = { global = "zwp_primary_selection_device_manager_v1", version = 1, has_serial = true, ev_primary = nil, set_selection = 0, receive = 0,
		offer_destroy = 1, ev_send = 0, ev_cancelled = 1, ev_selection = 1, ev_enter = nil },
}
--: is(KINDS, Map(String, Kind))
-- Data control: the clipboard for programs without focus. Both protocols are the same apart from their names; the newer one comes first.
local function data_control(global)
	--: is(global, String)
	return { global = global, version = 1, has_serial = false, ev_primary = 3, set_selection = 0, receive = 0, offer_destroy = 1, ev_send = 0, ev_cancelled = 1, ev_selection = 1, ev_enter = nil }
end
--: is_function(data_control, { String }, { Kind })
local DATA_CONTROLS = { data_control("ext_data_control_manager_v1"), data_control("zwlr_data_control_manager_v1") }
-- wl_data_device_manager.dnd_action. As a target we only ever answer COPY, also if we move the files ourselves: after MOVE, the source may delete them.
-- As a source we offer MOVE only for files and with Shift held at the start, as file managers prefer moving if it's offered. We never delete anything afterwards.
local COPY, MOVE = 1, 2
-- What each offer's source allows (wl_data_offer.source_actions).
local allowed = weak_map() --: is(allowed, Map(Map(String, Boolean), Number))
-- The modifiers held when a drag from this program began, while it lasts. Some compositors (sway) report none to any window during a drag.
local started = nil --: is(started, Optional(Keys))
-- While a drag from this program lasts: ends it as let go where nothing is. For all windows, as each has its own connection and the drop can come to another one's.
local let_go = nil --: is(let_go, Optional(Function({}, {})))

local function nothing() end

-- Reads one type of an offer.
local function read(self, sel, offer, mime, fn, most)
	--: is(most, Optional(Number))
	--: is(self, Selections)
	--: is(sel, Selection)
	--: is(offer, Number)
	--: is(mime, String)
	--: is(fn, Function({ Optional(String) }, {}))
	local is_stopped, close = false, nothing --: is(close, Function({}, {}))
	local function stop()
		is_stopped = true
		close()
	end
	local function answer(data)
		--: is(data, Optional(String))
		self.later(function() if not is_stopped then fn(data) end end)
	end
	--: is_function(answer, { Optional(String) }, {})
	local types = sel.offers[offer]
	if not types or not types[mime] then
		answer(nil)
		return stop
	end
	local pipe = self.pipes.pipe()
	if not pipe then
		answer(nil)
		return stop
	end
	self.conn:send(offer, sel.kind.receive, wire.string(mime), { pipe.write })
	self.pipes.close(pipe.write)
	close = self.pipes.read_all(pipe.read, answer, most)
	return stop
end
--: is_function(read, { Selections, Selection, Number, String, Function({ Optional(String) }, {}), Optional(Number) }, { Function({}, {}) })

function Selections:hear(on_drag, keys)
	--: is(on_drag, Function({ String, Given, Number, Number, Number }, {}))
	--: is(keys, Function({}, { Optional(Keys) }))
	self.on_drag, self.keys = on_drag, keys
end

function Selections:check_drops(is_meant)
	--: is(is_meant, Function({ Number, Function({ Boolean }, {}) }, {}))
	self.is_meant = is_meant
end

function Selections:keys_changed() self:over_here("move") end

function Selections:over_here(what)
	--: is(what, String)
	local over = self.over
	if over then self.on_drag(what, over.given, over.on, over.x, over.y) end
end

-- Something is being dragged over one of our surfaces.
local function entered(self, sel, payload)
	--: is(self, Selections)
	--: is(sel, Selection)
	local serial, on, id = read_u32(payload, 0), read_u32(payload, 4), read_u32(payload, 16)
	self.over = nil
	local types = sel.offers[id]
	if id == 0 or not types then return end
	local conn = self.conn
	local over = nil
	--: is(over, Optional(Over))
	local given = { types = types, keys = function()
			local now = over
			if now and now.is_dropped then return now.keys end
			return self.keys() or started
		end, can_move = function() return math.floor((allowed[types] or 0) / MOVE) % 2 == 1 end, read = function(mime, fn) read(self, sel, id, mime, fn, nil) end, read_part = function(mime, most, fn) return read(self, sel, id, mime, fn, most) end, take = function(mime)
			local now = over
			if not now or not sel.offers[id] then return end
			now.taken = mime ~= nil
			conn:send(id, 0, u32(serial) .. (mime and wire.string(mime) or u32(0))) -- accept
			if sel.version >= 3 then conn:send(id, 4, u32(mime and COPY or 0) .. u32(mime and COPY or 0)) end -- set_actions
		end, done = function()
			local now = over
			-- finish, which is a protocol error if nothing was accepted.
			if now and sel.offers[id] and now.taken and now.action ~= 0 and sel.version >= 3 then conn:send(id, 3, "") end
			self:drop_offer(sel, id)
		end }
	--: is(given, Given)
	over = { offer = id, serial = serial, on = on, x = read_fixed(payload, 8), y = read_fixed(payload, 12), given = given, taken = false, action = 0, is_dropped = false, keys = nil }
	self.over = over
	self:over_here("enter")
end
--: is_function(entered, { Selections, Selection, String }, {})

function Selections:device_event(sel, opcode, payload)
	--: is(sel, Selection)
	--: is(payload, String)
	local k, over = sel.kind, self.over
	if opcode == 0 then -- data_offer: its mime types follow
		local id, types = read_u32(payload, 0), {}
		--: is(types, Map(String, Boolean))
		sel.offers[id] = types
		self.conn:adopt(id, function(op, m)
			if op == 0 then types[(read_string(m, 0))] = true elseif op == 1 then allowed[types] = read_u32(m, 0) end
			local now = self.over
			if op == 2 and now and now.offer == id then now.action = read_u32(m, 0) end
		end)
	elseif opcode == k.ev_selection then
		local id = read_u32(payload, 0)
		if sel.offer and sel.offer ~= id then self:drop_offer(sel, sel.offer) end
		sel.offer = id ~= 0 and id or nil
		local changed = sel.changed
		if changed then changed() end
	elseif opcode == k.ev_primary then
		self:drop_offer(sel, read_u32(payload, 0))
	elseif not k.ev_enter then
		return
	elseif opcode == k.ev_enter then
		entered(self, sel, payload)
	elseif opcode == 2 and over then -- leave, also after a drop, when it's still being read
		self:over_here("leave")
		self:drop_offer(sel, over.offer)
		self.over = nil
	elseif opcode == 3 and over then
		over.x, over.y = read_fixed(payload, 4), read_fixed(payload, 8)
		self:over_here("move")
	elseif opcode == 4 and over then
		over.keys = over.given.keys and over.given.keys()
		over.is_dropped = true
		self.over = nil
		local is_meant = self.is_meant
		if not is_meant then return self.on_drag("drop", over.given, over.on, over.x, over.y) end
		is_meant(over.on, function(is_so)
			if is_so then return self.on_drag("drop", over.given, over.on, over.x, over.y) end
			self.on_drag("leave", over.given, over.on, over.x, over.y)
			-- Destroyed without "finish": nothing was taken.
			self:drop_offer(sel, over.offer)
			local tell = let_go
			if tell then tell() end
		end)
	end
end

function Selections:drop_offer(sel, id)
	--: is(sel, Selection)
	if sel.offers[id] then
		sel.offers[id] = nil
		self.conn:destroy(id, sel.kind.offer_destroy)
	end
end

-- Creates a data source for offered. ended(): it isn't needed any more. event(opcode, payload): receives all other events.
local function source_of(self, sel, offered, ended, event)
	--: is(self, Selections)
	--: is(sel, Selection)
	--: is(offered, Offered)
	--: is(ended, Function({ Number }, {}))
	--: is(event, Function({ Number, String }, {}))
	local conn, k = self.conn, sel.kind
	local source = conn:new_id(nil, { [k.ev_send] = true })
	conn:adopt(source, function(opcode, payload, fd)
		if opcode == k.ev_send and fd then
			local is_over = false
			offered.write(read_string(payload, 0), function(bytes)
				if is_over then return end
				is_over = true
				if bytes then self.pipes.write_all(fd, bytes) else self.pipes.close(fd) end
			end)
		elseif opcode == k.ev_cancelled then
			conn:destroy(source, 1)
			ended(source)
		else event(opcode, payload) end
	end)
	conn:send(sel.manager, 0, u32(source)) -- create_source
	for _, mime in ipairs(offered.types) do conn:send(source, 0, wire.string(mime)) end
	return source
end
--: is_function(source_of, { Selections, Selection, Offered, Function({ Number }, {}), Function({ Number, String }, {}) }, { Number })

function Selections:offer(which, offered, serial)
	--: is(which, String)
	--: is(offered, Optional(Offered))
	--: is(serial, Number)
	local sel = self.selections[which]
	if not sel then return end
	local conn, k = self.conn, sel.kind
	local had = sel.source
	if had then
		conn:destroy(had, 1)
		local tell = sel.ours and sel.ours.ended
		sel.source, sel.ours = nil, nil
		if tell then tell(false, false) end
	end
	if not offered then
		if had then conn:send(sel.device, k.set_selection, u32(0) .. (k.has_serial and u32(serial) or "")) end
		return
	end
	local source = source_of(self, sel, offered, function(gone)
		if sel.source ~= gone then return end
		sel.source, sel.ours = nil, nil
		local tell = offered.ended
		if tell then tell(false, false) end
	end, nothing)
	conn:send(sel.device, k.set_selection, u32(source) .. (k.has_serial and u32(serial) or ""))
	sel.source, sel.ours = source, offered
end

function Selections:is_owner()
	for _, sel in pairs(self.selections) do if sel.source then return true end end
	return false
end
--: is_function(Selections.is_owner, { Selections }, { Boolean })

-- Whether what was copied here is still on the clipboard. The primary selection doesn't count: nobody expects a program to go on for that.
function Selections:lends()
	local sel = self.selections.clipboard
	return sel ~= nil and sel.source ~= nil
end
--: is_function(Selections.lends, { Selections }, { Boolean })

function Selections:drag(offered, serial, from, icon, keys)
	--: is(keys, Keys)
	--: is(offered, Offered)
	--: is(serial, Number)
	--: is(from, Number)
	--: is(icon, Optional(Number))
	local sel = self.selections.clipboard
	if not sel then return false end
	local conn, is_over = self.conn, false
	local function ended(is_taken, is_let_go)
		--: is(is_taken, Boolean); is(is_let_go, Boolean)
		if is_over then return end
		is_over = true
		if started == keys then started, let_go = nil, nil end
		local tell = offered.ended
		if tell then tell(is_taken, is_let_go) end
	end
	--: is_function(ended, { Boolean, Boolean }, {})
	local ours = nil
	--: is(ours, Optional(Number))
	local source = source_of(self, sel, offered, function() ended(false, false) end, function(opcode)
		if opcode ~= 4 or not ours then return end -- dnd_finished
		conn:destroy(ours, 1)
		ended(true, false)
	end)
	ours = source
	if sel.version >= 3 then conn:send(source, 2, u32(offered.can_move and keys.shift and COPY + MOVE or COPY)) end -- set_actions
	conn:send(sel.device, 0, u32(source) .. u32(from) .. u32(icon or 0) .. u32(serial)) -- start_drag
	started, let_go = keys, function() ended(false, true) end
	return true
end

function Selections:given(which)
	--: is(which, String)
	local sel = self.selections[which]
	if not sel then return nil end
	local ours, offer = sel.ours, sel.offer
	if ours then return selections.from_here(ours, self.later) end
	if not offer then return nil end
	return { types = sel.offers[offer] or {}, read = function(mime, fn) read(self, sel, offer, mime, fn, nil) end, take = nothing, done = nothing }
end
--: is_function(Selections.given, { Selections, String }, { Optional(Given) })

function Selections:set(which, text, serial)
	--: is(text, Optional(String))
	self:offer(which, text and selections.text(text) or nil, serial)
end

function Selections:get(which, fn)
	--: is(fn, Function({ Optional(String) }, {}))
	local given = self:given(which)
	if given then return selections.read_text(given, fn) end
	self.later(function() fn(nil) end)
end

-- Adds the selection `which` if the compositor has that kind.
local function add(self, which, k, seat)
	--: is(self, Selections); is(which, String); is(k, Kind); is(seat, Number)
	local conn = self.conn
	local global = conn:global(k.global)
	if not global then return nil end
	local manager, version = conn:bind(global, k.version)
	local device, offers = conn:new_id(), {}
	--: is(offers, Map(Number, Map(String, Boolean)))
	local sel = { kind = k, manager = manager, version = version, device = device, offers = offers, offer = nil, source = nil, ours = nil, changed = nil }
	--: is(sel, Selection)
	conn:adopt(device, function(opcode, payload) self:device_event(sel, opcode, payload) end)
	conn:send(manager, 1, u32(device) .. u32(seat)) -- get_(data_)device
	self.selections[which] = sel
	return sel
end
--: is_function(add, { Selections, String, Kind, Number }, { Optional(Selection) })

function M.new(conn, seat, pipes, later)
	--: is(conn, Connection)
	--: is(pipes, descriptors.M)
	--: is(later, Function({ Function({}, {}) }, {}))
	local all = {}
	--: is(all, Map(String, Selection))
	local self = setmetatable({ conn = conn, pipes = pipes, later = later, selections = all, over = nil, is_meant = nil, on_drag = function() end, keys = function() return nil end }, Selections)
	--: is(self.over, Optional(Over)); is(self.is_meant, Optional(Function({ Number, Function({ Boolean }, {}) }, {})))
	--: is(self.on_drag, Function({ String, Given, Number, Number, Number }, {})); is(self.keys, Function({}, { Optional(Keys) }))
	for which, k in pairs(KINDS) do add(self, which, k, seat) end
	return self
end

function M.of_desktop(conn, seat, pipes, later, in_front)
	--: is(conn, Connection); is(seat, Number); is(pipes, descriptors.M); is(later, Function({ Function({}, {}) }, {})); is(in_front, Function({}, { Function({ Function({ Optional(String), Boolean }, {}) }, {}) }))
	local all = {} --: is(all, Map(String, Selection))
	local self = setmetatable({ conn = conn, pipes = pipes, later = later, selections = all, over = nil, is_meant = nil, on_drag = function() end, keys = function() return nil end }, Selections)
	--: is(self.over, Optional(Over)); is(self.is_meant, Optional(Function({ Number, Function({ Boolean }, {}) }, {}))); is(self.on_drag, Function({ String, Given, Number, Number, Number }, {})); is(self.keys, Function({}, { Optional(Keys) }))
	local sel = nil --: is(sel, Optional(Selection))
	for _, k in ipairs(DATA_CONTROLS) do sel = sel or add(self, "clipboard", k, seat) end
	local own = sel
	if not own then return nil end
	return { follow = function(hear)
		own.changed = function()
			local program = in_front()
			later(function() hear({ given = self:given("clipboard"), find_program = program }) end)
		end
	end, offer = function(offered) self:offer("clipboard", offered, 0) end, close = function() own.changed = nil end }
end
--: is_function(M.of_desktop, { Connection, Number, descriptors.M, Function({ Function({}, {}) }, {}), Function({}, { Function({ Function({ Optional(String), Boolean }, {}) }, {}) }) }, { Optional(system_clipboard.SystemClipboard) })

M.Selections = Selections

return M
