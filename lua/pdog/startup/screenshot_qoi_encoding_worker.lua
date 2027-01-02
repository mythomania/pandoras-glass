-- The process that encodes a screenshot as QOI, so that the app stays responsive meanwhile (image.screenshot_draft_storage,
-- which says what is sent and answered). It's started as start=pdog.startup.screenshot_qoi_encoding_worker PARENT.
local bmp_encoder = require("draw.bmp_encoder")
local databases = require("linux.databases")
local process_names = require("pdog.startup.process_names")
local qoi_encoder = require("draw.qoi_encoder")
local streams = require("net.streams")
--: local single_instance = require("pdog.startup.single_instance")

local function decode_u32_little_endian(bytes, offset)
	--: is(bytes, String); is(offset, Number)
	--: returns(Number)
	local first, second, third, fourth = bytes:byte(offset + 1, offset + 4)
	return (first or 0) + (second or 0) * 256 + (third or 0) * 65536 + (fourth or 0) * 2 ^ 24
end

return function(outside)
	--: is(outside, single_instance.Outside)
	--: returns(Boolean)
	local parent, open_worker_context = outside.arguments[1], outside.open_worker_context
	if not parent or not open_worker_context then return false end
	local context = open_worker_context(parent, process_names.name("pdog/startup/screenshot_qoi_encoding_worker"), databases.create_database_opener)
	if not context then return false end
	local received_parts, received_count, is_client_gone = {}, 0, false --: is(received_parts, List(String))
	local bmp_byte_count = nil --: is(bmp_byte_count, Optional(Number))
	local link = nil --: is(link, Optional(streams.Link))
	link = streams.create_link(context.parent_stream, { on_data = function(data)
		received_parts[#received_parts + 1] = data
		received_count = received_count + #data
		-- The size of a BMP file is in its bytes 2 to 5.
		if not bmp_byte_count and received_count >= 6 then bmp_byte_count = decode_u32_little_endian(table.concat(received_parts), 2) end
		local own_link = link
		if not bmp_byte_count or received_count < bmp_byte_count or not own_link then return end
		local qoi_bytes = qoi_encoder.encode_binary_alpha_image_as_qoi(context.memory, bmp_encoder.decode_bmp_written_by_bmp_encoder(context.memory, table.concat(received_parts)))
		local size = #qoi_bytes
		own_link:send(string.char(size % 256, math.floor(size / 256) % 256, math.floor(size / 65536) % 256, math.floor(size / 2 ^ 24)) .. qoi_bytes)
	end, on_ended = function() is_client_gone = true end, on_bytes_sent = nil })
	while not is_client_gone do context.wait(-1) end
	return true
end
