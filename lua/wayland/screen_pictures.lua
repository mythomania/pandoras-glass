-- Pictures of what the screens show, with zwlr_screencopy_manager_v1 (https://wayland.app/protocols/wlr-screencopy-unstable-v1). Supported by wlroots-based compositors, Hyprland and niri, but not by Mutter, KWin and COSMIC.
--
--   screen_pictures.take({ conn, shared_memory, memory }, told): conn: a new wayland.connection, which this closes. shared_memory(size): as in linux.descriptors. told(pictures, why) is called once, not
--     before this returns: a picture for each screen by name, without the pointer; or nil and why. With wl_output older than version 4, screens have no names and there's nothing to tell them apart by, so that is an error, too
--
-- A picture is upright, whatever the screen's rotation, and has the pixels that the screen shows, 0xAARRGGBB, all of them opaque.
local connection = require("wayland.connection")
local descriptors = require("linux.descriptors")
local memories = require("bind.memory")
local raster = require("draw.raster")
local wire = require("wayland.wire")

local u32, read_u32 = wire.u32, wire.read_u32
local floor = math.floor

local M = {}

--: Options = { conn = connection.Connection, shared_memory = Function({ Number }, { Optional(descriptors.SharedMemory), Optional(String) }), memory = memories.Memory }
--: Offer = { format = Number, w = Number, h = Number, stride = Number }
--: Output = { id = Number, name = String, turn = Number, offer = Optional(Offer), is_upside_down = Boolean, room = Optional(descriptors.SharedMemory), picture = Optional(raster.Image) }

local MANAGER, OUTPUT, SHM = "zwlr_screencopy_manager_v1", "wl_output", "wl_shm"
-- wl_output: the event `name` came with this version.
local NAMED = 4
-- With this version of the manager, the compositor says when all formats have been offered. Before, there's only one.
local OFFERS_END = 3
-- wl_shm's formats, by how the channels are ordered in a word: how far each has to be moved to the right, and how many bits it has.
--: Channels = { r = Number, g = Number, b = Number, bits = Number }
local ARGB, ABGR, ARGB_10, ABGR_10 = { r = 16, g = 8, b = 0, bits = 8 }, { r = 0, g = 8, b = 16, bits = 8 }, { r = 20, g = 10, b = 0, bits = 10 }, { r = 0, g = 10, b = 20, bits = 10 }
--: is(ARGB, Channels); is(ABGR, Channels); is(ARGB_10, Channels); is(ABGR_10, Channels)
local FORMATS = { [0] = ARGB, [1] = ARGB, [0x34324241] = ABGR, [0x34324258] = ABGR, [0x30335241] = ARGB_10, [0x30335258] = ARGB_10, [0x30334241] = ABGR_10, [0x30334258] = ABGR_10 }
--: is(FORMATS, Map(Number, Channels))

-- Copies the compositor's pixels, upright. turn: wl_output's transform: how the content is turned on the screen's own pixels, counterclockwise in quarters; from 4 on it was mirrored before.
local function upright(new, from, offer, channels, turn, is_upside_down)
	--: is(new, memories.Memory); is(from, memories.UInt32s); is(offer, Offer); is(channels, Channels); is(turn, Number); is(is_upside_down, Boolean)
	local w, h, row = offer.w, offer.h, offer.stride / 4
	local quarters, is_mirrored = turn % 4, turn >= 4
	local out_w, out_h = w, h
	if quarters % 2 == 1 then out_w, out_h = h, w end
	local px = new.UInt32s(out_w * out_h)
	local r_at, g_at, b_at, more = 2 ^ channels.r, 2 ^ channels.g, 2 ^ channels.b, 2 ^ (channels.bits - 8)
	-- The place in the buffer of the first pixel, and the steps to the next one to the right and below.
	local function place(x, y)
		--: is(x, Number); is(y, Number)
		if is_mirrored then x = out_w - 1 - x end
		local u, v = x, y
		if quarters == 1 then u, v = y, h - 1 - x elseif quarters == 2 then u, v = w - 1 - x, h - 1 - y elseif quarters == 3 then u, v = w - 1 - y, x end
		if is_upside_down then v = h - 1 - v end
		return v * row + u
	end
	--: is_function(place, { Number, Number }, { Number })
	local first, right, down = place(0, 0), place(1, 0) - place(0, 0), place(0, 1) - place(0, 0)
	for y = 0, out_h - 1 do
		local at, to = first + y * down, y * out_w
		for x = 0, out_w - 1 do
			local v = from:get(at)
			local r, g, b = floor(v / r_at / more) % 256, floor(v / g_at / more) % 256, floor(v / b_at / more) % 256
			px:set(to + x, 0xff000000 + r * 65536 + g * 256 + b)
			at = at + right
		end
	end
	return { px = px, w = out_w, h = out_h }
end
--: is_function(upright, { memories.Memory, memories.UInt32s, Offer, Channels, Number, Boolean }, { raster.Image })

function M.take(o, told)
	--: is(o, Options); is(told, Function({ Optional(Map(String, raster.Image)), Optional(String) }, {}))
	local conn, outputs, is_over = o.conn, {}, false --: is(outputs, List(Output))
	local function finish(all, why)
		--: is(all, Optional(Map(String, raster.Image))); is(why, Optional(String))
		if is_over then return end
		is_over = true
		for _, one in ipairs(outputs) do if one.room then one.room:free() end end
		told(all, why)
	end
	--: is_function(finish, { Optional(Map(String, raster.Image)), Optional(String) }, {})
	local function look_if_done()
		local all = {} --: is(all, Map(String, raster.Image))
		for _, one in ipairs(outputs) do
			local picture = one.picture
			if not picture then return end
			all[one.name] = picture
		end
		finish(all, nil)
	end

	local function capture(output, manager, version, shm)
		--: is(output, Output); is(manager, Number); is(version, Number); is(shm, Number)
		local frame = conn:new_id()
		local function copy()
			local offer = output.offer
			if not offer then return finish(nil, "the desktop offers no format for pictures of the screen that can be read") end
			local room, why = o.shared_memory(offer.stride * offer.h)
			if not room then return finish(nil, why) end
			output.room = room
			local pool, buffer = conn:new_id(), conn:new_id()
			conn:send(shm, 0, u32(pool) .. u32(room.size), { room.fd }) -- create_pool
			conn:send(pool, 0, u32(buffer) .. u32(0) .. u32(offer.w) .. u32(offer.h) .. u32(offer.stride) .. u32(offer.format)) -- create_buffer
			conn:destroy(pool, 1)
			conn:send(frame, 0, u32(buffer)) -- copy
		end
		conn:adopt(frame, function(event, content)
			if is_over then return end
			if event == 0 then -- buffer
				local offer = { format = read_u32(content, 0), w = read_u32(content, 4), h = read_u32(content, 8), stride = read_u32(content, 12) } --: is(offer, Offer)
				if FORMATS[offer.format] and offer.stride % 4 == 0 then output.offer = offer end
				if version < OFFERS_END then copy() end
			elseif event == 6 then copy() -- buffer_done
			elseif event == 1 then output.is_upside_down = read_u32(content, 0) % 2 == 1 -- flags
			elseif event == 2 then -- ready
				local offer, room = output.offer, output.room
				local channels, px = offer and FORMATS[offer.format], room and room:map()
				if not offer or not channels or not px then return finish(nil, "the picture of the screen can't be read") end
				output.picture = upright(o.memory, px, offer, channels, output.turn, output.is_upside_down)
				look_if_done()
			elseif event == 3 then finish(nil, "the desktop refused a picture of the screen") end -- failed
		end)
		conn:send(manager, 0, u32(frame) .. u32(0) .. u32(output.id)) -- capture_output, without the pointer
	end
	--: is_function(capture, { Output, Number, Number, Number }, {})

	-- After the registry's first answer.
	conn:after_all(function()
		local manager, shm = conn:global(MANAGER), conn:global(SHM)
		if not manager or not shm then return finish(nil, "this desktop has no pictures of the screen for programs") end
		for _, global in ipairs(conn.globals) do if global.interface == OUTPUT then
			if global.version < NAMED then return finish(nil, "this desktop doesn't name its screens") end
			local output = { id = 0, name = "", turn = 0, offer = nil, is_upside_down = false, room = nil, picture = nil } --: is(output, Output)
			output.id = conn:bind(global, NAMED, function(event, content)
				if event == 0 then
					local _, after = wire.read_string(content, 20)
					_, after = wire.read_string(content, after)
					output.turn = read_u32(content, after)
				elseif event == 4 then output.name = wire.read_string(content, 0) end
			end)
			outputs[#outputs + 1] = output
		end end
		if #outputs == 0 then return finish(nil, "there is no screen") end
		local shm_id = conn:bind(shm, 1)
		local manager_id, version = conn:bind(manager, OFFERS_END)
		conn:after_all(function() for _, output in ipairs(outputs) do capture(output, manager_id, version, shm_id) end end)
	end)
	-- It's asked each time something has arrived, and closes the connection.
	conn:stay(function()
		if conn.dead then finish(nil, conn.dead) end
		return not is_over
	end)
end
--: is_function(M.take, { Options, Function({ Optional(Map(String, raster.Image)), Optional(String) }, {}) }, {})

return M
