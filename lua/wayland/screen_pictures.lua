-- Takes screenshots with zwlr_screencopy_manager_v1 (https://wayland.app/protocols/wlr-screencopy-unstable-v1). Compositors based on
-- wlroots, Hyprland and niri support it. Mutter, KWin and COSMIC don't.
--
-- The images are upright, whatever the transform of the output is. They have the physical pixels of the output as opaque 0xAARRGGBB.
local connections = require("wayland.connection")
local descriptors = require("linux.descriptors")
local memories = require("bind.memory")
local pixel_images = require("draw.pixel_image")
local results = require("results")
local screen_capture = require("screens.screen_capture")
local wire = require("wayland.wire_format")

local u32, read_u32, read_i32 = wire.u32, wire.read_u32, wire.read_i32
local floor = math.floor

local M = {}

--: CreateSharedMemoryFunction = Function({ Number }, { Optional(descriptors.SharedMemory), Optional(String) })
-- connection: A new one, which the capture closes.
-- create_shared_memory: As in linux.descriptors.
--: ScreencopyOptions = {
--:   connection = connections.Connection, create_shared_memory = CreateSharedMemoryFunction, memory = memories.Memory,
--: }
--: is_data_type(ScreencopyOptions)
-- format: A value of wl_shm.format.
--: BufferFormat = { format = Number, width = Number, height = Number, bytes_per_row = Number }
-- x, y, scale, transform: From wl_output.
-- logical_rect: From xdg-output. nil: The compositor doesn't support that.
--: CapturedOutput = {
--:   id = Number, name = String, transform = Number, buffer_format = Optional(BufferFormat), is_y_inverted = Boolean,
--:   shared_memory = Optional(descriptors.SharedMemory), image = Optional(pixel_images.PixelImage), x = Number, y = Number, scale = Number,
--:   logical_rect = Optional(screen_capture.ScreenRectangle),
--: }
-- How a pixel format stores the color channels in a 32-bit word.
--: ChannelLayout = { red_shift = Number, green_shift = Number, blue_shift = Number, bits_per_channel = Number }

local MANAGER_INTERFACE, OUTPUT_INTERFACE, SHM_INTERFACE = "zwlr_screencopy_manager_v1", "wl_output", "wl_shm"
local XDG_OUTPUT_MANAGER_INTERFACE = "zxdg_output_manager_v1"
-- The first version of wl_output with the event "name".
local OUTPUT_VERSION = 4
-- The first version of the manager with the event "buffer_done", which follows the offered formats. Older versions offer only one format.
local MANAGER_VERSION_WITH_BUFFER_DONE = 3

local ARGB = { red_shift = 16, green_shift = 8, blue_shift = 0, bits_per_channel = 8 } --: is(ARGB, ChannelLayout)
local ABGR = { red_shift = 0, green_shift = 8, blue_shift = 16, bits_per_channel = 8 } --: is(ABGR, ChannelLayout)
local ARGB_10_BIT = { red_shift = 20, green_shift = 10, blue_shift = 0, bits_per_channel = 10 } --: is(ARGB_10_BIT, ChannelLayout)
local ABGR_10_BIT = { red_shift = 0, green_shift = 10, blue_shift = 20, bits_per_channel = 10 } --: is(ABGR_10_BIT, ChannelLayout)
-- By wl_shm.format. Of each layout, the first format has an alpha channel, and the second has unused bits instead.
local CHANNEL_LAYOUTS = { [0] = ARGB, [1] = ARGB, [0x34324241] = ABGR, [0x34324258] = ABGR, [0x30335241] = ARGB_10_BIT,
	[0x30335258] = ARGB_10_BIT, [0x30334241] = ABGR_10_BIT, [0x30334258] = ABGR_10_BIT }
--: is(CHANNEL_LAYOUTS, Map(Number, ChannelLayout))

-- Copies the pixels of a buffer, and reverts the transform of the output.
-- transform: As in wl_output.transform: the counterclockwise rotation in quarter turns. From 4 on, the image was mirrored before that.
local function copy_upright(memory, buffer_pixels, buffer_format, channels, transform, is_y_inverted)
	--: is(memory, memories.Memory); is(buffer_pixels, memories.UInt32s); is(buffer_format, BufferFormat); is(channels, ChannelLayout)
	--: is(transform, Number); is(is_y_inverted, Boolean)
	--: returns(pixel_images.PixelImage)
	local buffer_width, buffer_height, pixels_per_row = buffer_format.width, buffer_format.height, buffer_format.bytes_per_row / 4
	local quarter_turns, is_mirrored = transform % 4, transform >= 4
	local width, height = buffer_width, buffer_height
	if quarter_turns % 2 == 1 then width, height = buffer_height, buffer_width end
	local pixels = memory.UInt32s(width * height)
	local red_divisor, green_divisor, blue_divisor = 2 ^ channels.red_shift, 2 ^ channels.green_shift, 2 ^ channels.blue_shift
	-- Reduces a channel to 8 bits.
	local depth_divisor = 2 ^ (channels.bits_per_channel - 8)
	-- Returns the index of an image position in the buffer.
	local function get_buffer_index(x, y)
		--: is(x, Number); is(y, Number)
		--: returns(Number)
		if is_mirrored then x = width - 1 - x end
		local buffer_x, buffer_y = x, y
		if quarter_turns == 1 then
			buffer_x, buffer_y = y, buffer_height - 1 - x
		elseif quarter_turns == 2 then
			buffer_x, buffer_y = buffer_width - 1 - x, buffer_height - 1 - y
		elseif quarter_turns == 3 then
			buffer_x, buffer_y = buffer_width - 1 - y, x
		end
		if is_y_inverted then buffer_y = buffer_height - 1 - buffer_y end
		return buffer_y * pixels_per_row + buffer_x
	end
	local first_index = get_buffer_index(0, 0)
	local column_step, row_step = get_buffer_index(1, 0) - first_index, get_buffer_index(0, 1) - first_index
	for y = 0, height - 1 do
		local buffer_index, row_start = first_index + y * row_step, y * width
		for x = 0, width - 1 do
			local pixel = buffer_pixels:get(buffer_index)
			local red = floor(pixel / red_divisor / depth_divisor) % 256
			local green = floor(pixel / green_divisor / depth_divisor) % 256
			local blue = floor(pixel / blue_divisor / depth_divisor) % 256
			pixels:set(row_start + x, 0xff000000 + red * 65536 + green * 256 + blue)
			buffer_index = buffer_index + column_step
		end
	end
	return { pixels = pixels, width = width, height = height }
end

-- Captures all outputs. callback receives them with their images, or nil and an error message. It isn't called before this returns.
-- Returns a function that cancels the capture. callback isn't called after that.
local function capture_outputs(options, includes_pointer, callback)
	--: is(options, ScreencopyOptions); is(includes_pointer, Boolean)
	--: is(callback, Function({ Optional(List(CapturedOutput)), Optional(String) }, {}))
	--: returns(Function({}, {}))
	local connection, outputs, is_finished = options.connection, {}, false --: is(outputs, List(CapturedOutput))
	local function free_shared_memory()
		--: returns()
		for _, output in ipairs(outputs) do
			if output.shared_memory then output.shared_memory:free() end
		end
	end
	local function finish(captured_outputs, error_message)
		--: is(captured_outputs, Optional(List(CapturedOutput))); is(error_message, Optional(String))
		--: returns()
		if is_finished then return end
		is_finished = true
		free_shared_memory()
		callback(captured_outputs, error_message)
	end
	local function finish_if_complete()
		--: returns()
		for _, output in ipairs(outputs) do
			if not output.image then return end
		end
		finish(outputs, nil)
	end

	local function capture_output(output, manager_id, manager_version, shm_id)
		--: is(output, CapturedOutput); is(manager_id, Number); is(manager_version, Number); is(shm_id, Number)
		--: returns()
		local frame_id = connection:new_id()
		local function request_copy()
			--: returns()
			local format = output.buffer_format
			if not format then return finish(nil, "the desktop offers no supported screenshot format") end
			local shared_memory, error_message = options.create_shared_memory(format.bytes_per_row * format.height)
			if not shared_memory then return finish(nil, error_message) end
			output.shared_memory = shared_memory
			local pool_id, buffer_id = connection:new_id(), connection:new_id()
			connection:send(shm_id, 0, u32(pool_id) .. u32(shared_memory.size), { shared_memory.fd }) -- create_pool
			connection:send(pool_id, 0, u32(buffer_id) .. u32(0) .. u32(format.width) .. u32(format.height) .. u32(format.bytes_per_row)
				.. u32(format.format)) -- create_buffer
			connection:destroy(pool_id, 1)
			connection:send(frame_id, 0, u32(buffer_id)) -- copy
		end
		connection:set_event_handler(frame_id, function(opcode, payload)
			if is_finished then return end
			if opcode == 0 then -- buffer
				local format = { format = read_u32(payload, 0), width = read_u32(payload, 4), height = read_u32(payload, 8),
					bytes_per_row = read_u32(payload, 12) }
				--: is(format, BufferFormat)
				if CHANNEL_LAYOUTS[format.format] and format.bytes_per_row % 4 == 0 then output.buffer_format = format end
				if manager_version < MANAGER_VERSION_WITH_BUFFER_DONE then request_copy() end
			elseif opcode == 6 then -- buffer_done
				request_copy()
			elseif opcode == 1 then -- flags
				output.is_y_inverted = read_u32(payload, 0) % 2 == 1
			elseif opcode == 2 then -- ready
				local format, shared_memory = output.buffer_format, output.shared_memory
				local channels, buffer_pixels = format and CHANNEL_LAYOUTS[format.format], shared_memory and shared_memory:map_pixels()
				if not format or not channels or not buffer_pixels then return finish(nil, "the screenshot can't be read") end
				output.image = copy_upright(options.memory, buffer_pixels, format, channels, output.transform, output.is_y_inverted)
				finish_if_complete()
			elseif opcode == 3 then -- failed
				finish(nil, "the desktop refused the screenshot")
			end
		end)
		connection:send(manager_id, 0, u32(frame_id) .. u32(includes_pointer and 1 or 0) .. u32(output.id)) -- capture_output
	end

	local function bind_outputs()
		--: returns(Optional(String))
		for _, global in ipairs(connection.globals) do
			if global.interface == OUTPUT_INTERFACE then
				-- Without names, there is no way to tell the outputs apart.
				if global.version < OUTPUT_VERSION then return "this desktop doesn't name its screens" end
				local output = { id = 0, name = "", transform = 0, buffer_format = nil, is_y_inverted = false, shared_memory = nil, image = nil,
					x = 0, y = 0, scale = 1, logical_rect = nil }
				--: is(output, CapturedOutput)
				output.id = connection:bind(global, OUTPUT_VERSION, function(opcode, payload)
					if opcode == 0 then -- geometry
						output.x, output.y = read_i32(payload, 0), read_i32(payload, 4)
						local _, make_end = wire.read_string(payload, 20)
						local _, model_end = wire.read_string(payload, make_end)
						output.transform = read_u32(payload, model_end)
					elseif opcode == 3 then -- scale
						output.scale = math.max(1, read_i32(payload, 0))
					elseif opcode == 4 then -- name
						output.name = wire.read_string(payload, 0)
					end
				end)
				outputs[#outputs + 1] = output
			end
		end
		return #outputs == 0 and "no screen found" or nil
	end

	local function request_logical_rects(xdg_output_manager_global)
		--: is(xdg_output_manager_global, wire.Global)
		--: returns()
		local xdg_output_manager_id = connection:bind(xdg_output_manager_global, 1)
		for _, output in ipairs(outputs) do
			local x, y = 0, 0
			local xdg_output_id = connection:new_id(function(opcode, payload)
				if opcode == 0 then -- logical_position
					x, y = read_i32(payload, 0), read_i32(payload, 4)
				elseif opcode == 1 then -- logical_size, which follows logical_position
					output.logical_rect = { x = x, y = y, width = read_i32(payload, 0), height = read_i32(payload, 4) }
				end
			end)
			connection:send(xdg_output_manager_id, 1, u32(xdg_output_id) .. u32(output.id)) -- get_xdg_output
		end
	end

	-- The globals are known after the first roundtrip, and the properties of the outputs after the second.
	connection:call_after_sync(function()
		local manager_global, shm_global = connection:find_global(MANAGER_INTERFACE), connection:find_global(SHM_INTERFACE)
		if not manager_global or not shm_global then return finish(nil, "this desktop doesn't support screenshots by apps") end
		local error_message = bind_outputs()
		if error_message then return finish(nil, error_message) end
		local xdg_output_manager_global = connection:find_global(XDG_OUTPUT_MANAGER_INTERFACE)
		if xdg_output_manager_global then request_logical_rects(xdg_output_manager_global) end
		local shm_id = connection:bind(shm_global, 1)
		local manager_id, manager_version = connection:bind(manager_global, MANAGER_VERSION_WITH_BUFFER_DONE)
		connection:call_after_sync(function()
			for _, output in ipairs(outputs) do capture_output(output, manager_id, manager_version, shm_id) end
		end)
	end)
	-- The connection calls this whenever it has received something, and closes once it returns false.
	connection:keep_open_while(function()
		if connection.disconnect_reason then finish(nil, connection.disconnect_reason) end
		return not is_finished
	end)
	return function()
		if is_finished then return end
		is_finished = true
		free_shared_memory()
	end
end

-- Takes a screenshot of each output without the pointer. callback is called once: with the images by output name, or with nil and an error
-- message. It isn't called before this returns.
function M.capture_screens(options, callback)
	--: is(options, ScreencopyOptions); is(callback, Function({ Optional(Map(String, pixel_images.PixelImage)), Optional(String) }, {}))
	--: returns()
	capture_outputs(options, false, function(outputs, error_message)
		if not outputs then return callback(nil, error_message) end
		local image_by_output_name = {} --: is(image_by_output_name, Map(String, pixel_images.PixelImage))
		for _, output in ipairs(outputs) do image_by_output_name[output.name] = output.image end
		callback(image_by_output_name, nil)
	end)
end

-- connect: Returns a new connection, or nil and an error message.
-- The logical rectangles are those of xdg-output. If the compositor doesn't support that, they are calculated with the scale of wl_output,
-- which is wrong for a fractional scale.
function M.create_screen_capturer(connect, create_shared_memory, memory)
	--: is(connect, Function({}, { Optional(connections.Connection), Optional(String) }))
	--: is(create_shared_memory, CreateSharedMemoryFunction); is(memory, memories.Memory)
	--: returns(screen_capture.ScreenCapturer)
	local function get_capabilities(callback)
		--: is(callback, Function({ screen_capture.CaptureCapabilities }, {}))
		--: returns()
		local connection = connect()
		if not connection then return callback({ screen_capture_prompt = nil, can_include_pointer = false }) end
		local is_finished = false
		connection:call_after_sync(function()
			local is_supported = connection:find_global(MANAGER_INTERFACE) ~= nil and connection:find_global(SHM_INTERFACE) ~= nil
			is_finished = true
			callback({ screen_capture_prompt = is_supported and "never" or nil, can_include_pointer = is_supported })
		end)
		connection:keep_open_while(function()
			if connection.disconnect_reason and not is_finished then
				is_finished = true
				callback({ screen_capture_prompt = nil, can_include_pointer = false })
			end
			return not is_finished
		end)
	end

	local function capture(request, callback)
		--: is(request, screen_capture.CaptureRequest)
		--: is(callback, Function({ Optional(screen_capture.ScreenCapture), Optional(String) }, {}))
		--: returns(results.Operation)
		local finished_operation = { cancel = function() end } --: is(finished_operation, results.Operation)
		if request.capture_source ~= "screens" then
			callback(nil, "only all screens together can be captured here")
			return finished_operation
		end
		local connection, connect_error = connect()
		if not connection then
			callback(nil, connect_error or "there is no connection to the desktop")
			return finished_operation
		end
		local options = { connection = connection, create_shared_memory = create_shared_memory, memory = memory }
		--: is(options, ScreencopyOptions)
		return { cancel = capture_outputs(options, request.includes_pointer, function(outputs, error_message)
			if not outputs then return callback(nil, error_message or "the screen can't be read") end
			local screen_images = {} --: is(screen_images, List(screen_capture.ScreenImage))
			for _, output in ipairs(outputs) do
				local image = output.image
				if image then
					local logical_rect = output.logical_rect
						or { x = output.x, y = output.y, width = image.width / output.scale, height = image.height / output.scale }
					--: is(logical_rect, screen_capture.ScreenRectangle)
					screen_images[#screen_images + 1] = { image = image, screen_name = output.name, logical_rectangle = logical_rect }
				end
			end
			callback({ screen_images = screen_images }, nil)
		end) }
	end

	return { get_capabilities = get_capabilities, capture = capture }
end

return M
