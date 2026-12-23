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
	self.conn:destroy(b.id, 0)
	b.memory.free()
	if self.front == b then self.front = nil end
end

function Pool:add(w, h)
	local memory, err = self.shared_memory(w * h * 4)
	if not memory then error(err, 0) end
	local conn = self.conn
	local b = { w = w, h = h, memory = memory, px = memory.px, busy = false, stale = { { 0, 0, w, h } } }
	local pool = conn:new_id()
	conn:send(self.shm, 0, u32(pool) .. u32(memory.size), { memory.fd }) -- create_pool
	b.id = conn:new_id(function(opcode)
		if opcode == 0 then
			b.busy = false
			self.on_release()
		end
	end)
	conn:send(pool, 0, u32(b.id) .. u32(0) .. u32(w) .. u32(h) .. u32(w * 4) .. u32(1)) -- create_buffer XRGB8888
	conn:destroy(pool, 1)
	self.list[#self.list + 1] = b
	return b
end

-- A buffer of w x h pixels to draw the next frame into, { id, px, w, h },
-- holding the picture last presented if that had the same size; nil while
-- the compositor has them all.
function Pool:take(w, h)
	for i = #self.list, 1, -1 do
		local b = self.list[i]
		if b.w ~= w or b.h ~= h then
			table.remove(self.list, i)
			self:drop(b)
		end
	end
	local pick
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
	return setmetatable({ conn = conn, shm = shm, shared_memory = shared_memory, copy = copy, on_release = on_release,
		list = {} }, Pool)
end
