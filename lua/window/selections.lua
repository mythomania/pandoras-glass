-- The clipboard and the primary selection (what middle click pastes), as
-- text, through pipes that go on while the window's connection waits.
--
--   selections(conn, seat, pipes, later) -> selections
--     conn: window.connection; seat: its wl_seat
--     pipes: system.descriptors' pipe, close, read_all and write_all
--     later(fn): runs fn from within the window's poll
local latin1 = require("window.latin1")
local wire = require("window.wire")

local u32, read_u32, read_string = wire.u32, wire.read_u32, wire.read_string

--: Handler = Function({ Number, String, Optional(Number) }, {})
--: Global = { name = Number, interface = String, version = Number }
--: Connection = { new_id = Method({ Optional(Handler), Optional(Map(Number, Boolean)) }, { Number }), adopt = Method({ Number, Handler }, {}), send = Method({ Number, Number, String, Optional(List(Number)) }, {}), destroy = Method({ Number, Number }, {}), global = Method({ String }, { Optional(Global) }), bind = Method({ Global, Number }, { Number, Number }) }
-- pipe gives nil and why when it fails.
--: Pipes = { pipe = Function({}, { Optional(Number), OneOf(Number, String) }), close = Function({ Number }, {}), read_all = Function({ Number, Function({ Optional(String) }, {}) }, {}), write_all = Function({ Number, String }, {}) }

--: Kind = { global = String, version = Number, set_selection = Number, receive = Number, offer_destroy = Number, ev_send = Number, ev_cancelled = Number, ev_selection = Number, ev_enter = Optional(Number) }
-- offers: the mime types of each. offer: the one that is the selection now.
-- source, text: ours, while we have the selection.
--: Selection = { kind = Kind, manager = Number, device = Number, offers = Map(Number, Map(String, Boolean)), offer = Optional(Number), source = Optional(Number), text = Optional(String) }

local Selections = {}
Selections.__index = Selections

-- The text types offered and asked for, best first; STRING is Latin-1.
local TEXT_TYPES = { "text/plain;charset=utf-8", "UTF8_STRING", "text/plain", "TEXT", "STRING" }

-- Opcodes of the two selection protocols: wl_data_device_manager (the
-- clipboard; its drag and drop offers are refused) and
-- zwp_primary_selection_device_manager_v1.
local KINDS = {
	clipboard = { global = "wl_data_device_manager", version = 3, set_selection = 1, receive = 1, offer_destroy = 2,
		ev_send = 1, ev_cancelled = 2, ev_selection = 5, ev_enter = 1 },
	primary = { global = "zwp_primary_selection_device_manager_v1", version = 1, set_selection = 0, receive = 0,
		offer_destroy = 1, ev_send = 0, ev_cancelled = 1, ev_selection = 1, ev_enter = nil },
}
--: is(KINDS, Map(String, Kind))

function Selections:device_event(sel, opcode, payload)
	--: is(sel, Selection)
	local k = sel.kind
	if opcode == 0 then -- data_offer: its mime types follow
		local id, types = read_u32(payload, 0), {}
		sel.offers[id] = types
		self.conn:adopt(id, function(op, m)
			if op == 0 then types[(read_string(m, 0))] = true end
		end)
	elseif opcode == k.ev_selection then
		local id = read_u32(payload, 0)
		if sel.offer and sel.offer ~= id then self:drop_offer(sel, sel.offer) end
		sel.offer = id ~= 0 and id or nil
	elseif opcode == k.ev_enter then
		local id = read_u32(payload, 16)
		if id ~= 0 then self:drop_offer(sel, id) end
	end
end

function Selections:drop_offer(sel, id)
	--: is(sel, Selection)
	if sel.offers[id] then
		sel.offers[id] = nil
		self.conn:destroy(id, sel.kind.offer_destroy)
	end
end

-- Offers text as which ("clipboard" or "primary") until another program
-- takes it; nil gives it up. serial: of the input event that caused it.
function Selections:set(which, text, serial)
	--: is(text, Optional(String))
	local sel = self.selections[which]
	if not sel then return end
	local conn, k = self.conn, sel.kind
	local had = sel.source
	if had then
		conn:destroy(had, 1)
		sel.source, sel.text = nil, nil
	end
	if text == nil then
		if had then conn:send(sel.device, k.set_selection, u32(0) .. u32(serial)) end
		return
	end
	local source = conn:new_id(nil, { [k.ev_send] = true })
	conn:adopt(source, function(opcode, payload, fd)
		if opcode == k.ev_send and fd then
			local mime = read_string(payload, 0)
			self.pipes.write_all(fd, mime == "STRING" and latin1.from_utf8(text) or text)
		elseif opcode == k.ev_cancelled then
			if sel.source == source then sel.source, sel.text = nil, nil end
			conn:destroy(source, 1)
		end
	end)
	conn:send(sel.manager, 0, u32(source)) -- create_source
	for _, t in ipairs(TEXT_TYPES) do conn:send(source, 0, wire.string(t)) end
	conn:send(sel.device, k.set_selection, u32(source) .. u32(serial))
	sel.source, sel.text = source, text
end

-- The best text type among an offer's mime types, or nil.
local function text_type(types)
	for _, t in ipairs(TEXT_TYPES) do
		if types[t] then return t end
	end
	return nil
end

-- Calls fn(text or nil) with the selection's text from within poll.
function Selections:get(which, fn)
	--: is(fn, Function({ Optional(String) }, {}))
	local sel = self.selections[which]
	local function answer(text)
		self.later(function() fn(text) end)
	end
	if not sel then return answer(nil) end
	if sel.source then return answer(sel.text) end
	local offer = sel.offer
	local mime = offer and text_type(sel.offers[offer] or {})
	if not offer or not mime then return answer(nil) end
	local r, w = self.pipes.pipe()
	if not r then return answer(nil) end
	self.conn:send(offer, sel.kind.receive, wire.string(mime), { w })
	self.pipes.close(w)
	self.pipes.read_all(r, function(data)
		if data and mime == "STRING" then data = latin1.to_utf8(data) end
		answer(data)
	end)
end

return function(conn, seat, pipes, later)
	--: is(conn, Connection)
	--: is(pipes, Pipes)
	--: is(later, Function({ Function({}, {}) }, {}))
	local self = setmetatable({ conn = conn, pipes = pipes, later = later, selections = {} }, Selections)
	for which, k in pairs(KINDS) do
		local global = conn:global(k.global)
		if global then
			local manager = conn:bind(global, k.version)
			local device = conn:new_id()
			local sel = { kind = k, manager = manager, device = device, offers = {}, offer = nil, source = nil, text = nil }
			--: is(sel, Selection)
			conn:adopt(device, function(opcode, payload) self:device_event(sel, opcode, payload) end)
			conn:send(manager, 1, u32(device) .. u32(seat)) -- get_(data_)device
			self.selections[which] = sel
		end
	end
	return self
end
