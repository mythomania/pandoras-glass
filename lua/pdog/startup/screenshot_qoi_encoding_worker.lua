-- The process that stores a screenshot's draft file as QOI, also if the app ends meanwhile (image.screenshot_draft_storage,
-- which says what is sent and answered). It's started as start=pdog.startup.screenshot_qoi_encoding_worker PARENT.
local bmp_encoder = require("draw.bmp_encoder")
local databases = require("linux.databases")
local process_names = require("pdog.startup.process_names")
local qoi_encoder = require("draw.qoi_encoder")
local streams = require("net.streams")
--: local single_instance = require("pdog.startup.single_instance")

local PLACEHOLDER_BYTE_COUNT = 30

local function decode_u32_little_endian(bytes, offset)
	--: is(bytes, String); is(offset, Number)
	--: returns(Number)
	local first, second, third, fourth = bytes:byte(offset + 1, offset + 4)
	return (first or 0) + (second or 0) * 256 + (third or 0) * 65536 + (fourth or 0) * 2 ^ 24
end

local function encode_message(bytes)
	--: is(bytes, String)
	--: returns(String)
	local size = #bytes
	return string.char(size % 256, math.floor(size / 256) % 256, math.floor(size / 65536) % 256, math.floor(size / 2 ^ 24)) .. bytes
end

return function(outside)
	--: is(outside, single_instance.Outside)
	--: returns(Boolean)
	local parent, open_worker_context = outside.arguments[1], outside.open_worker_context
	if not parent or not open_worker_context then return false end
	local context = open_worker_context(parent, process_names.name("pdog/startup/screenshot_qoi_encoding_worker"), databases.create_database_opener)
	if not context then return false end
	context.continue_after_parent_ends()
	local received_parts, received_count, is_client_gone, is_stored = {}, 0, false, false --: is(received_parts, List(String))
	local bmp_byte_count = nil --: is(bmp_byte_count, Optional(Number))
	local placeholder_bytes = ""
	local bmp_bytes, qoi_bytes, draft_path = nil, nil, nil
	--: is(bmp_bytes, Optional(String)); is(qoi_bytes, Optional(String)); is(draft_path, Optional(String))
	local link = nil --: is(link, Optional(streams.Link))
	local function store_when_ready()
		--: returns()
		local encoded, path, own_link = qoi_bytes, draft_path, link
		if is_stored or not encoded or not path or not own_link then return end
		is_stored = true
		local is_written, why = true, nil
		-- A draft that was saved elsewhere, converted or deleted meanwhile is left alone.
		if context.files.read_file(path) == placeholder_bytes then is_written, why = context.files.replace_file(path, encoded) end
		-- Only now, as writing to an app that ended could close the link before the path was read from it.
		own_link:send(encode_message(encoded))
		if not is_written then own_link:send(encode_message(why or "it can't be written")) end
	end
	link = streams.create_link(context.parent_stream, { on_data = function(data)
		received_parts[#received_parts + 1] = data
		received_count = received_count + #data
		local own_link = link
		if not own_link then return end
		if not bmp_bytes then
			-- The size of a BMP file is in its bytes 2 to 5.
			if not bmp_byte_count and received_count >= PLACEHOLDER_BYTE_COUNT + 6 then bmp_byte_count = decode_u32_little_endian(table.concat(received_parts), PLACEHOLDER_BYTE_COUNT + 2) end
			local bmp_size = bmp_byte_count
			if not bmp_size or received_count < PLACEHOLDER_BYTE_COUNT + bmp_size then return end
			local received = table.concat(received_parts)
			placeholder_bytes = received:sub(1, PLACEHOLDER_BYTE_COUNT)
			bmp_bytes = received:sub(PLACEHOLDER_BYTE_COUNT + 1, PLACEHOLDER_BYTE_COUNT + bmp_size)
			received_parts = { received:sub(PLACEHOLDER_BYTE_COUNT + bmp_size + 1) }
			received_count = #(received_parts[1] or "")
			own_link:send("+")
		end
		if received_count >= 4 then
			local received = table.concat(received_parts)
			local path_byte_count = decode_u32_little_endian(received, 0)
			if received_count >= 4 + path_byte_count then draft_path = received:sub(5, 4 + path_byte_count) end
		end
		store_when_ready()
	end, on_ended = function() is_client_gone = true end, on_bytes_sent = function()
		-- The app waits for the "+" before it opens the window, so encoding starts only once that is on its way.
		local received_bmp_bytes = bmp_bytes
		if qoi_bytes or not received_bmp_bytes then return end
		qoi_bytes = qoi_encoder.encode_binary_alpha_image_as_qoi(context.memory, bmp_encoder.decode_bmp_written_by_bmp_encoder(context.memory, received_bmp_bytes), function() end)
		store_when_ready()
	end })
	while not is_client_gone and not is_stored do context.wait(-1) end
	-- The link still has to send what was queued.
	local own_link = link
	while own_link and not is_client_gone and own_link.buffered_byte_count > 0 do context.wait(-1) end
	return true
end
