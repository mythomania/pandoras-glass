-- The window's frames: a few shared-memory buffers (XRGB8888). Each keeps
-- the damage presented since it was last drawn; when it is taken for a
-- frame, those rectangles are copied in from the buffer presented last, so
-- it holds the current picture and the frame only draws what changed.
--
--   buffers(conn, shm, shared_memory, copy, on_release) -> pool
--     conn: window.connection; shm: its wl_shm
--     shared_memory(size) -> { fd, px, size, free() }, or nil and why
--     copy(dst, src, bytes)
--     on_release(): called when the compositor lets go of a buffer
local region = require("draw.region")
local wire = require("window.wire")

local u32 = wire.u32

--: Connection = { new_id = Method({}, { Number }), adopt = Method({ Number, Function({ Number }, {}) }, {}), send = Method({ Number, Number, String, Optional(List(Number)) }, {}), destroy = Method({ Number, Number }, {}) }
--: Pixels = Map(Number, Number)
--: Memory = { fd = Number, px = Pixels, size = Number, free = Function({}, {}) }
-- stale: what changed since it was last drawn.
--: Buffer = { id = Number, w = Number, h = Number, memory = Memory, px = Pixels, busy = Boolean, stale = List(region.Rect) }

local Pool = {}
Pool.__index = Pool

-- One shown, one the compositor may still read, one to draw into.
local MAX_BUFFERS = 3

-- Whether take would give a buffer.
function Pool:available(w, h)
	if #self.list < MAX_BUFFERS then return true end
	for _, b in ipairs(self.list) do
		if not b.busy or b.w ~= w or b.h ~= h then return true end
	end
	return false
end

-- The protocol allows destroying a buffer the compositor still reads as
-- long as its memory isn't written again.
function Pool:drop(b)
	--: is(b, Buffer)
	self.conn:destroy(b.id, 0)
	b.memory.free()
	if self.front == b then self.front = nil end
end

function Pool:add(w, h)
	local memory, err = self.shared_memory(w * h * 4)
	if not memory then error(err, 0) end
	local conn = self.conn
	local pool, id = conn:new_id(), conn:new_id()
	local b = { id = id, w = w, h = h, memory = memory, px = memory.px, busy = false, stale = { { 0, 0, w, h } } }
	--: is(b, Buffer)
	conn:adopt(id, function(opcode)
		if opcode == 0 then
			b.busy = false
			self.on_release()
		end
	end)
	conn:send(self.shm, 0, u32(pool) .. u32(memory.size), { memory.fd }) -- create_pool
	conn:send(pool, 0, u32(id) .. u32(0) .. u32(w) .. u32(h) .. u32(w * 4) .. u32(1)) -- create_buffer XRGB8888
	conn:destroy(pool, 1)
	self.list[#self.list + 1] = b
	return b
end

-- A buffer of w x h pixels to draw the next frame into, { id, px, w, h },
-- holding the picture last presented if that had the same size; nil while
-- the compositor has them all.
function Pool:take(w, h)
	local fitting = {}
	for _, b in ipairs(self.list) do
		if b.w == w and b.h == h then
			fitting[#fitting + 1] = b
		else
			self:drop(b)
		end
	end
	self.list = fitting
	local pick = nil
	for _, b in ipairs(self.list) do
		if not b.busy and (not pick or #b.stale < #pick.stale) then pick = b end
	end
	if not pick and #self.list < MAX_BUFFERS then pick = self:add(w, h) end
	if not pick then return nil end
	local front = self.front
	if front and front ~= pick then
		for _, r in ipairs(pick.stale) do
			for y = r[2], r[4] - 1 do
				local o = y * w + r[1]
				self.copy(pick.px + o, front.px + o, (r[3] - r[1]) * 4)
			end
		end
	end
	pick.stale = {}
	return pick
end

-- Buffer b, changed in rects since the last, is given to the compositor.
function Pool:presented(b, rects)
	--: is(b, Buffer)
	--: is(rects, List(region.Rect))
	b.busy = true
	for _, other in ipairs(self.list) do
		if other ~= b then region.add_all(other.stale, rects) end
	end
	self.front = b
end

function Pool:close()
	for _, b in ipairs(self.list) do self:drop(b) end
	self.list = {}
end

return function(conn, shm, shared_memory, copy, on_release)
	--: is(conn, Connection)
	--: is(shared_memory, Function({ Number }, { Optional(Memory), Optional(String) }))
	--: is(copy, Function({ Pixels, Pixels, Number }, {}))
	return setmetatable({ conn = conn, shm = shm, shared_memory = shared_memory, copy = copy, on_release = on_release,
		list = {}, front = nil }, Pool)
end
