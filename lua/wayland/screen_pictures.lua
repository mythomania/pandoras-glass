-- Pictures of what the screens show, with zwlr_screencopy_manager_v1 (https://wayland.app/protocols/wlr-screencopy-unstable-v1). Supported by wlroots-based compositors, Hyprland and niri, but not by Mutter, KWin and COSMIC.
--
--   screen_pictures.take({ conn, shared_memory, memory }, told): conn: a new wayland.connection, which this closes. shared_memory(size): as in linux.descriptors. told(pictures, why) is called once, not
--     before this returns: a picture for each screen by name, without the pointer; or nil and why. With wl_output older than version 4, screens have no names and there's nothing to tell them apart by, so that is an error, too
--   screen_pictures.capturing(connect, shared_memory, memory) -> a screens.screen_capture ScreenCapturer. connect() -> a new connection, or nil and why. A part's place is what xdg-output says (zxdg_output_manager_v1), or else
--     wl_output's position and the picture's size divided by wl_output's scale, which is wrong for a fractional scale
--
-- A picture is upright, whatever the screen's rotation, and has the pixels that the screen shows, 0xAARRGGBB, all of them opaque.
local screen_capture = require("screens.screen_capture")
local connections = require("wayland.connection")
local descriptors = require("linux.descriptors")
local memories = require("bind.memory")
local pixel_images = require("draw.pixel_image")
local results = require("results")
local wire = require("wayland.wire_format")

local u32, read_u32, read_i32 = wire.u32, wire.read_u32, wire.read_i32
local floor = math.floor

local M = {}

--: ScreencopyOptions = { connection = connections.Connection, create_shared_memory = Function({ Number }, { Optional(descriptors.SharedMemory), Optional(String) }), memory = memories.Memory }
--: BufferFormat = { format = Number, width = Number, height = Number, bytes_per_row = Number }
-- x, y, scale: wl_output's. logical: xdg-output's position and size, where there is one.
--: CapturedOutput = { id = Number, name = String, transform = Number, buffer_format = Optional(BufferFormat), is_y_inverted = Boolean, shared_memory = Optional(descriptors.SharedMemory), image = Optional(pixel_images.PixelImage), x = Number, y = Number, scale = Number, logical_rect = Optional(screen_capture.ScreenRectangle) }

local MANAGER, OUTPUT, SHM, PLACES = "zwlr_screencopy_manager_v1", "wl_output", "wl_shm", "zxdg_output_manager_v1"
-- wl_output: the event `name` came with this version.
local NAMED = 4
-- With this version of the manager, the compositor says when all formats have been offered. Before, there's only one.
local OFFERS_END = 3
-- wl_shm's formats, by how the channels are ordered in a word: how far each has to be moved to the right, and how many bits it has.
--: ChannelLayout = { red_shift = Number, green_shift = Number, blue_shift = Number, bits_per_channel = Number }
local ARGB, ABGR, ARGB_10, ABGR_10 = { red_shift = 16, green_shift = 8, blue_shift = 0, bits_per_channel = 8 }, { red_shift = 0, green_shift = 8, blue_shift = 16, bits_per_channel = 8 }, { red_shift = 20, green_shift = 10, blue_shift = 0, bits_per_channel = 10 }, { red_shift = 0, green_shift = 10, blue_shift = 20, bits_per_channel = 10 }
--: is(ARGB, ChannelLayout); is(ABGR, ChannelLayout); is(ARGB_10, ChannelLayout); is(ABGR_10, ChannelLayout)
local FORMATS = { [0] = ARGB, [1] = ARGB, [0x34324241] = ABGR, [0x34324258] = ABGR, [0x30335241] = ARGB_10, [0x30335258] = ARGB_10, [0x30334241] = ABGR_10, [0x30334258] = ABGR_10 }
--: is(FORMATS, Map(Number, ChannelLayout))

-- Copies the compositor's pixels, upright. turn: wl_output's transform: how the content is turned on the screen's own pixels, counterclockwise in quarters; from 4 on it was mirrored before.
local function copy_upright(memory, source, buffer_format, channels, transform, is_y_inverted)
	--: is(memory, memories.Memory); is(source, memories.UInt32s); is(buffer_format, BufferFormat); is(channels, ChannelLayout); is(transform, Number); is(is_y_inverted, Boolean)
	--: returns(pixel_images.PixelImage)
	local w, h, row = buffer_format.width, buffer_format.height, buffer_format.bytes_per_row / 4
	local quarters, is_mirrored = transform % 4, transform >= 4
	local out_w, out_h = w, h
	if quarters % 2 == 1 then out_w, out_h = h, w end
	local px = memory.UInt32s(out_w * out_h)
	local r_at, g_at, b_at, more = 2 ^ channels.red_shift, 2 ^ channels.green_shift, 2 ^ channels.blue_shift, 2 ^ (channels.bits_per_channel - 8)
	-- The place in the buffer of the first pixel, and the steps to the next one to the right and below.
	local function place(x, y)
		--: is(x, Number); is(y, Number)
		--: returns(Number)
		if is_mirrored then x = out_w - 1 - x end
		local u, v = x, y
		if quarters == 1 then u, v = y, h - 1 - x elseif quarters == 2 then u, v = w - 1 - x, h - 1 - y elseif quarters == 3 then u, v = w - 1 - y, x end
		if is_y_inverted then v = h - 1 - v end
		return v * row + u
	end
	local first, right, down = place(0, 0), place(1, 0) - place(0, 0), place(0, 1) - place(0, 0)
	for y = 0, out_h - 1 do
		local at, to = first + y * down, y * out_w
		for x = 0, out_w - 1 do
			local v = source:get(at)
			local r, g, b = floor(v / r_at / more) % 256, floor(v / g_at / more) % 256, floor(v / b_at / more) % 256
			px:set(to + x, 0xff000000 + r * 65536 + g * 256 + b)
			at = at + right
		end
	end
	return { pixels = px, width = out_w, height = out_h }
end

-- told(outputs), each with its picture; or nil and why. -> stop(): gives up, and told isn't called.
local function capture_outputs(options, includes_pointer, callback)
	--: is(options, ScreencopyOptions); is(includes_pointer, Boolean); is(callback, Function({ Optional(List(CapturedOutput)), Optional(String) }, {}))
	--: returns(Function({}, {}))
	local connection, outputs, is_over = options.connection, {}, false --: is(outputs, List(CapturedOutput))
	local function finish(all, why)
		--: is(all, Optional(List(CapturedOutput))); is(why, Optional(String))
		--: returns()
		if is_over then return end
		is_over = true
		for _, one in ipairs(outputs) do if one.shared_memory then one.shared_memory:free() end end
		callback(all, why)
	end
	local function look_if_done()
		for _, one in ipairs(outputs) do if not one.image then return end end
		finish(outputs, nil)
	end

	local function capture(output, manager, version, shm)
		--: is(output, CapturedOutput); is(manager, Number); is(version, Number); is(shm, Number)
		--: returns()
		local frame = connection:new_id()
		local function copy()
			local offer = output.buffer_format
			if not offer then return finish(nil, "the desktop offers no supported screenshot format") end
			local room, why = options.create_shared_memory(offer.bytes_per_row * offer.height)
			if not room then return finish(nil, why) end
			output.shared_memory = room
			local pool, buffer = connection:new_id(), connection:new_id()
			connection:send(shm, 0, u32(pool) .. u32(room.size), { room.fd }) -- create_pool
			connection:send(pool, 0, u32(buffer) .. u32(0) .. u32(offer.width) .. u32(offer.height) .. u32(offer.bytes_per_row) .. u32(offer.format)) -- create_buffer
			connection:destroy(pool, 1)
			connection:send(frame, 0, u32(buffer)) -- copy
		end
		connection:set_event_handler(frame, function(event, content)
			if is_over then return end
			if event == 0 then -- buffer
				local offer = { format = read_u32(content, 0), width = read_u32(content, 4), height = read_u32(content, 8), bytes_per_row = read_u32(content, 12) } --: is(offer, BufferFormat)
				if FORMATS[offer.format] and offer.bytes_per_row % 4 == 0 then output.buffer_format = offer end
				if version < OFFERS_END then copy() end
			elseif event == 6 then copy() -- buffer_done
			elseif event == 1 then output.is_y_inverted = read_u32(content, 0) % 2 == 1 -- flags
			elseif event == 2 then -- ready
				local offer, room = output.buffer_format, output.shared_memory
				local channels, px = offer and FORMATS[offer.format], room and room:map()
				if not offer or not channels or not px then return finish(nil, "the screenshot can't be read") end
				output.image = copy_upright(options.memory, px, offer, channels, output.transform, output.is_y_inverted)
				look_if_done()
			elseif event == 3 then finish(nil, "the desktop refused the screenshot") end -- failed
		end)
		connection:send(manager, 0, u32(frame) .. u32(includes_pointer and 1 or 0) .. u32(output.id)) -- capture_output; overlay_cursor
	end

	-- After the registry's first answer.
	connection:call_after_sync(function()
		local manager, shm = connection:find_global(MANAGER), connection:find_global(SHM)
		if not manager or not shm then return finish(nil, "this desktop doesn't support screenshots by apps") end
		for _, global in ipairs(connection.globals) do if global.interface == OUTPUT then
			if global.version < NAMED then return finish(nil, "this desktop doesn't name its screens") end
			local output = { id = 0, name = "", transform = 0, buffer_format = nil, is_y_inverted = false, shared_memory = nil, image = nil, x = 0, y = 0, scale = 1, logical_rect = nil } --: is(output, CapturedOutput)
			output.id = connection:bind(global, NAMED, function(event, content)
				if event == 0 then -- geometry
					output.x, output.y = read_i32(content, 0), read_i32(content, 4)
					local _, after = wire.read_string(content, 20)
					_, after = wire.read_string(content, after)
					output.transform = read_u32(content, after)
				elseif event == 3 then output.scale = math.max(1, read_i32(content, 0))
				elseif event == 4 then output.name = wire.read_string(content, 0) end
			end)
			outputs[#outputs + 1] = output
		end end
		if #outputs == 0 then return finish(nil, "no screen found") end
		local places = connection:find_global(PLACES)
		if places then
			local places_id = connection:bind(places, 1)
			for _, output in ipairs(outputs) do
				local x, y = 0, 0
				local id = connection:new_id(function(event, content)
					if event == 0 then x, y = read_i32(content, 0), read_i32(content, 4) -- logical_position
					elseif event == 1 then output.logical_rect = { x = x, y = y, width = read_i32(content, 0), height = read_i32(content, 4) } end -- logical_size, which comes after it
				end)
				connection:send(places_id, 1, u32(id) .. u32(output.id)) -- get_xdg_output
			end
		end
		local shm_id = connection:bind(shm, 1)
		local manager_id, version = connection:bind(manager, OFFERS_END)
		connection:call_after_sync(function() for _, output in ipairs(outputs) do capture(output, manager_id, version, shm_id) end end)
	end)
	-- It's asked each time something has arrived, and closes the connection.
	connection:keep_open_while(function()
		if connection.disconnect_reason then finish(nil, connection.disconnect_reason) end
		return not is_over
	end)
	return function()
		if is_over then return end
		is_over = true
		for _, one in ipairs(outputs) do if one.shared_memory then one.shared_memory:free() end end
	end
end

function M.capture_screens(options, callback)
	--: is(options, ScreencopyOptions); is(callback, Function({ Optional(Map(String, pixel_images.PixelImage)), Optional(String) }, {}))
	--: returns()
	capture_outputs(options, false, function(outputs, why)
		if not outputs then return callback(nil, why) end
		local all = {} --: is(all, Map(String, pixel_images.PixelImage))
		for _, one in ipairs(outputs) do all[one.name] = one.image end
		callback(all, nil)
	end)
end

function M.create_screen_capturer(connect, create_shared_memory, memory)
	--: is(connect, Function({}, { Optional(connections.Connection), Optional(String) }))
	--: is(create_shared_memory, Function({ Number }, { Optional(descriptors.SharedMemory), Optional(String) })); is(memory, memories.Memory)
	--: returns(screen_capture.ScreenCapturer)
	local function describe(told)
		--: is(told, Function({ screen_capture.CaptureCapabilities }, {}))
		--: returns()
		local connection = connect()
		if not connection then return told({ screen_capture_prompt = nil, can_include_pointer = false }) end
		local is_known = false
		connection:call_after_sync(function()
			local has = connection:find_global(MANAGER) ~= nil and connection:find_global(SHM) ~= nil
			is_known = true
			told({ screen_capture_prompt = has and "never" or nil, can_include_pointer = has })
		end)
		connection:keep_open_while(function()
			if connection.disconnect_reason and not is_known then
				is_known = true
				told({ screen_capture_prompt = nil, can_include_pointer = false })
			end
			return not is_known
		end)
	end
	local function take(wanted, told)
		--: is(wanted, screen_capture.CaptureRequest); is(told, Function({ Optional(screen_capture.ScreenCapture), Optional(String) }, {}))
		--: returns(results.Operation)
		local nothing = { cancel = function() end } --: is(nothing, results.Operation)
		if wanted.capture_source ~= "screens" then
			told(nil, "only all screens together can be captured here")
			return nothing
		end
		local connection, why = connect()
		if not connection then
			told(nil, why or "there is no connection to the desktop")
			return nothing
		end
		local stop = capture_outputs({ connection = connection, create_shared_memory = create_shared_memory, memory = memory }, wanted.includes_pointer, function(outputs, trouble)
			if not outputs then return told(nil, trouble or "the screen can't be read") end
			local parts = {} --: is(parts, List(screen_capture.ScreenImage))
			for _, one in ipairs(outputs) do
				local picture = one.image
				if picture then
					local place = one.logical_rect or { x = one.x, y = one.y, width = picture.width / one.scale, height = picture.height / one.scale } --: is(place, screen_capture.ScreenRectangle)
					parts[#parts + 1] = { image = picture, screen_name = one.name, logical_rectangle = place }
				end
			end
			told({ screen_images = parts }, nil)
		end)
		return { cancel = stop }
	end
	local out = { get_capabilities = describe, capture = take } --: is(out, screen_capture.ScreenCapturer)
	return out
end

return M
