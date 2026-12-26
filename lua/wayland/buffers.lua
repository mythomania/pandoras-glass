-- Pictures of a surface that the processor draws (wayland.pictures): one that is
-- drawn into, and a few shared-memory buffers that the compositor reads. Each
-- keeps what changed in the picture since it was last written; when it is
-- shown, only those rows are.
--
--   buffers(conn, shm, new, shared_memory, glyphs, translucent, on_release) -> a Pictures
--     conn: wayland.connection; shm: its wl_shm; new: bind.memory
--     shared_memory(size) -> as linux.descriptors' function of that name
--     glyphs: text.glyphs. translucent: whether what is behind shows where the picture isn't opaque
--     on_release(): called when the compositor lets go of a buffer
local libc = require("c.libc")
local descriptors = require("linux.descriptors")
local frame = require("draw.frame")
local images = require("text.glyphs")
local lists = require("draw.list")
local memory = require("bind.memory")
local pictures = require("wayland.pictures")
local raster = require("draw.raster")
local region = require("draw.region")
local wire = require("wayland.wire")

local u32 = wire.u32

--: local Descriptor = libc.Descriptor
--: local SharedMemory = descriptors.SharedMemory
--: Connection = { new_id = Method({ Optional(Function({ Number, String }, {})), Optional(Map(Number, Boolean)) }, { Number }), adopt = Method({ Number, Function({ Number }, {}) }, {}), send = Method({ Number, Number, String, Optional(List(Descriptor)) }, {}), destroy = Method({ Number, Number }, {}) }
-- stale: what changed in the picture since it was last written.
--: Buffer = { id = Number, w = Number, h = Number, memory = SharedMemory, busy = Boolean, stale = List(region.Rect) }

local Pool = {}
Pool.__index = Pool

-- One shown, one the compositor may still read, one to write.
local MAX_BUFFERS = 3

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
	b.memory:free()
end

function Pool:add(w, h)
	local shared, err = self.shared_memory(w * h * 4)
	if not shared then error(err, 0) end
	local conn = self.conn
	local pool, id = conn:new_id(), conn:new_id()
	local b = { id = id, w = w, h = h, memory = shared, busy = false, stale = { { 0, 0, w, h } } }
	--: is(b, Buffer)
	conn:adopt(id, function(opcode)
		if opcode == 0 then
			b.busy = false
			self.on_release()
		end
	end)
	conn:send(self.shm, 0, u32(pool) .. u32(shared.size), { shared.fd }) -- create_pool
	conn:send(pool, 0, u32(id) .. u32(0) .. u32(w) .. u32(h) .. u32(w * 4) .. u32(self.translucent and 0 or 1)) -- create_buffer ARGB8888, XRGB8888
	conn:destroy(pool, 1)
	self.list[#self.list + 1] = b
	return b
end

-- A buffer of w x h pixels for the next frame, or nil while the compositor has all.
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
	return pick
end

function Pool:draw(list, changed, w, h, scale, done)
	--: is(list, lists.DisplayList)
	--: is(changed, List(region.Rect))
	--: is(done, pictures.Done)
	local b, picture = self:take(w, h), self.picture
	if not b then error("the compositor has all buffers", 0) end
	local rects = region.within(changed, w, h)
	if not picture or picture.w ~= w or picture.h ~= h then
		picture = raster.new(self.new, w, h)
		self.picture = picture
		rects = region.within({ { 0, 0, w, h } }, w, h)
	end
	frame(picture, list, rects, scale, self.glyphs, self.translucent)
	for _, other in ipairs(self.list) do region.add_all(other.stale, rects) end
	local bytes, row = picture.px:bytes(), b.w * 4
	-- Whole rows: what is beside a rectangle is the same in both, and one write
	-- of all rows takes less than one for each part of a row.
	for _, r in ipairs(b.stale) do
		if not b.memory:write(r[2] * row, bytes, r[2] * row, (r[4] - r[2]) * row) then error("cannot write shared memory", 0) end
	end
	b.stale, b.busy = {}, true
	done(b.id, rects)
end

function Pool:close()
	for _, b in ipairs(self.list) do self:drop(b) end
	self.list = {}
end
--: extends(Pool, pictures.Pictures)

return function(conn, shm, new, shared_memory, glyphs, translucent, on_release)
	--: is(conn, Connection)
	--: is(on_release, Function({}, {}))
	--: is(new, memory.Memory)
	--: is(glyphs, images.M)
	--: is(translucent, Boolean)
	--: is(shared_memory, Function({ Number }, { Optional(SharedMemory), Optional(String) }))
	return setmetatable({ conn = conn, shm = shm, new = new, shared_memory = shared_memory, glyphs = glyphs, translucent = translucent, on_release = on_release,
		list = {}, picture = nil }, Pool)
end
