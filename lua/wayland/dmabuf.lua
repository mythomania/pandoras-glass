-- Buffers in the memory of the graphics card that the compositor can use directly, so that nothing has to be read back (linux-dmabuf-v1). The formats
-- that the compositor supports are tested once with a small picture before they're used.
--
--   dmabuf(conn, take, close) -> a Dmabuf, or nil if the compositor doesn't support
--     them. conn: wayland.connection; take, close: linux.descriptors'
--   prepare(card): tells the card (linux.gpu_process) which one the compositor uses,
--     and tests whether it accepts its pictures. Call it before drawing;
--     it doesn't wait for the answer
--   works(card, w, h): whether pictures of that size can be passed on
--   modifiers: the supported memory layouts, for card:export_image
--   buffer(export, w, h, translucent, on_release) -> a wl_buffer; closes the
--     export's descriptor
--   close(): has to be called before the connection is closed
local cards = require("linux.gpu_process")
local connection = require("wayland.connection")
local libc = require("c.libc")
local wire = require("wayland.wire_format")

local floor = math.floor
local u32, read_u32 = wire.u32, wire.read_u32

--: local Descriptor = libc.Descriptor
--: local Modifier = cards.FormatModifier
--: Trial = { card = cards.GpuProcess, id = Number }

-- DRM_FORMAT_ARGB8888 and DRM_FORMAT_XRGB8888 (drm_fourcc.h): "AR24", "XR24".
local TRANSLUCENT, OPAQUE = 0x34325241, 0x34325258
-- The size of a small window, because drivers may use a different layout for tiny pictures.
local TRIED = 256

local Dmabuf = {}
Dmabuf.__index = Dmabuf

local function key(high, low) return ("%x:%x"):format(high, low) end

-- The modifiers that the compositor supports, by format. Only those supported for both formats are used.
function Dmabuf:offer(format, high, low)
	--: is(format, Number); is(high, Number); is(low, Number)
	--: returns()
	local offered = self.offered[format]
	local modifier = { modifier_hi = high, modifier_lo = low }
	--: is(modifier, Modifier)
	if offered then offered[key(high, low)] = modifier end
end

function Dmabuf:feedback(opcode, m, fd)
	--: is(opcode, Number); is(m, String); is(fd, Optional(Descriptor))
	--: returns()
	if opcode == 0 then -- done
		self.is_known = true
	elseif opcode == 1 and fd then -- format_table: of each format, 4 bytes for it, 4 unused, and 8 for the modifier
		self.formats = self.take(fd, read_u32(m, 0)) or ""
	elseif opcode == 2 then -- main_device: a dev_t, as makedev(3) makes it
		local low, high = read_u32(m, 4), read_u32(m, 8)
		self.major, self.minor = floor(low / 256) % 4096 + floor(high / 4096) * 4096, low % 256 + floor(low / 2 ^ 20) * 256 + high % 4096 * 2 ^ 20
	elseif opcode == 5 then -- tranche_formats: places in the table, of 2 bytes each
		for at = 5, 4 + read_u32(m, 0), 2 do
			local a, b = m:byte(at, at + 1)
			local place = ((a or 0) + (b or 0) * 256) * 16
			if place + 16 <= #self.formats then self:offer(read_u32(self.formats, place), read_u32(self.formats, place + 12), read_u32(self.formats, place + 8)) end
		end
	end
end

function Dmabuf:prepare(card)
	--: is(card, cards.GpuProcess)
	--: returns()
	if not self.is_known then return end
	local major, minor = self.major, self.minor
	if not self.is_told then card:set_compositor_gpu(major, minor) end
	self.is_told = true
	if self.state ~= "untried" or not card:can_share_images(major, minor) then return end
	local both, others = {}, self.offered[OPAQUE] or {}
	--: is(both, List(Modifier))
	for name, one in pairs(self.offered[TRANSLUCENT] or {}) do
		if others[name] then both[#both + 1] = one end
	end
	self.state = "failed"
	if #both == 0 then return end
	self.state = "trying"
	local id = card:allocate_image_id()
	local trial = { card = card, id = id }
	--: is(trial, Trial)
	self.trial = trial
	card:export_image(id, TRIED, TRIED, both, function(export)
		if not export then
			if self.trial then card:release_image_id(id) end
			self.trial, self.state = nil, "untried"
			return
		end
		if not self.trial then return self.close_fd(export.fd) end
		local conn, modifier, most_w, most_h = self.conn, export.modifier, export.max_width_px, export.max_height_px
		local params = self:params(export)
		local function finish(state)
			--: is(state, String)
			--: returns()
			conn:destroy(params, 0)
			self:close()
			self.state, self.modifiers, self.most_w, self.most_h = state, { modifier }, most_w, most_h
		end
		conn:adopt(params, function(opcode, m)
			if opcode == 0 then -- created
				conn:destroy(read_u32(m, 0), 0)
				finish("works")
			else -- failed
				finish("failed")
			end
		end)
		conn:send(params, 2, u32(TRIED) .. u32(TRIED) .. u32(TRANSLUCENT) .. u32(0)) -- create
	end)
end

function Dmabuf:works(card, w, h)
	--: is(card, cards.GpuProcess); is(w, Number); is(h, Number)
	--: returns(Boolean)
	return self.state == "works" and w <= self.most_w and h <= self.most_h and card:can_share_images(self.major, self.minor)
end

function Dmabuf:close()
	local trial = self.trial
	if not trial then return end
	self.trial = nil
	trial.card:release_image(trial.id)
	trial.card:release_image_id(trial.id)
end

function Dmabuf:params(export)
	--: is(export, cards.ExportedImage)
	--: returns(Number)
	local conn, modifier = self.conn, export.modifier
	local params = conn:new_id()
	conn:send(self.id, 1, u32(params)) -- create_params
	conn:send(params, 1, u32(0) .. u32(export.offset) .. u32(export.pitch) .. u32(modifier.modifier_hi) .. u32(modifier.modifier_lo), { export.fd }) -- add
	self.close_fd(export.fd)
	return params
end

function Dmabuf:buffer(export, w, h, translucent, on_release)
	--: is(export, cards.ExportedImage)
	--: is(w, Number); is(h, Number); is(translucent, Boolean)
	--: is(on_release, Function({}, {}))
	--: returns(Number)
	local conn = self.conn
	local params = self:params(export)
	local id = conn:new_id(function(opcode)
		if opcode == 0 then on_release() end
	end)
	-- The compositor accepted a similar buffer before, so don't wait for the answer. If it rejects this one, later pictures are read back.
	conn:adopt(params, function(opcode)
		if opcode == 1 then self.state = "failed" end
	end)
	conn:send(params, 3, u32(id) .. u32(w) .. u32(h) .. u32(translucent and TRANSLUCENT or OPAQUE) .. u32(0)) -- create_immed
	conn:send(params, 0) -- destroy
	return id
end

return function(conn, take, close)
	--: is(conn, connection.Connection)
	--: is(take, Function({ Descriptor, Number }, { Optional(String) }))
	--: is(close, Function({ Descriptor }, {}))
	local global = conn:global("zwp_linux_dmabuf_v1")
	-- Modifiers were added in version 3.
	if not global or global.version < 3 then return nil end
	local id, version = conn:bind(global, 4)
	-- state: "untried", "trying", "works" or "failed". is_known: whether the compositor has sent everything
	local self = setmetatable({ conn = conn, id = id, take = take, close_fd = close, trial = nil, offered = {}, formats = "", major = nil, minor = nil, is_known = version < 4, is_told = false,
		state = "untried", modifiers = {}, most_w = 0, most_h = 0 }, Dmabuf)
	--: is(self.offered, Map(Number, Map(String, Modifier)))
	--: is(self.trial, Optional(Trial))
	--: is(self.major, Optional(Number)); is(self.minor, Optional(Number))
	--: is(self.modifiers, List(Modifier))
	self.offered = { [TRANSLUCENT] = {}, [OPAQUE] = {} }
	if version >= 4 then
		local feedback = conn:new_id(nil, { [1] = true })
		conn:adopt(feedback, function(opcode, m, fd) self:feedback(opcode, m, fd) end)
		conn:send(id, 2, u32(feedback)) -- get_default_feedback
	else
		conn:adopt(id, function(opcode, m)
			if opcode == 1 then self:offer(read_u32(m, 0), read_u32(m, 4), read_u32(m, 8)) end -- modifier
		end)
	end
	return self
end
