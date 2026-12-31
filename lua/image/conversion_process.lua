-- Has pictures converted in a process of its own (image.conversion_worker), so that several work at a time, and reading and writing files keeps nobody waiting.
--
--   converting_apart.start(begin) -> a ImageConverter of image.batch_conversion, or nil and why. begin() -> the stream to such a process, or nil and why
--   converting_apart.serve(stream, hand) -> is_over(): the other side, in that process: what is asked for is done by this ImageConverter, one after the other. is_over(): whether nobody asks any more
--
-- Messages are packed lists of texts (search.index_protocol), of which the first says what it is:
--   to the process: "look", FORMAT, "deep" or "", PATH...; "convert", FORMAT, PART, PATH, FOLDER, NAME; "stop"
--   from it: "found", PATH, FOLDER, NAME, "numbered" or "", PIXELS or "", WIDTH or "", HEIGHT or "", "already" or ""; "left", PATH, WHY; "others", COUNT; "looked"; "below", PICTURES, FOLDERS; "ended", WHY or ""; "made", NAME, BYTES, LOST or ""; "failed", WHY, "place" or ""; "stopped"
--   FORMAT: a How of pdog.image_formats as JSON
local batch_conversion = require("image.batch_conversion")
local json = require("web.json")
local image_formats = require("pdog.image_formats")
local streams = require("net.streams")
local message_protocol = require("search.index_protocol")

local M = {}

local function nil_if_empty(value)
	--: is(value, Optional(String))
	--: returns(Optional(String))
	return value ~= "" and value or nil
end

function M.create_conversion_client(open_stream)
	--: is(open_stream, Function({}, { Optional(streams.Stream), Optional(String) }))
	--: returns(Optional(batch_conversion.ImageConverter), Optional(String))
	local stream, error_message = open_stream()
	if not stream then return nil, error_message end
	local find_callbacks, converted_callback, stopped_callback = nil, nil, nil --: is(find_callbacks, Optional(batch_conversion.ImageSearchCallbacks)); is(converted_callback, Optional(Function({ batch_conversion.ConvertedCopy }, {}))); is(stopped_callback, Optional(Function({}, {})))
	local link, is_closed, decode_messages = nil, false, message_protocol.create_decoder() --: is(link, Optional(streams.Link))
	local function send(words)
		--: is(words, List(String))
		--: returns()
		if link then link:send(message_protocol.encode_texts({ message_protocol.encode_texts(words) })) end
	end
	local function report_converted(converted_copy)
		--: is(converted_copy, batch_conversion.ConvertedCopy)
		--: returns()
		local callback = converted_callback
		converted_callback = nil
		if callback then callback(converted_copy) end
	end
	local function handle_message(message)
		--: is(message, List(String))
		--: returns()
		local message_type, first, second, third = message[1], message[2] or "", message[3] or "", message[4] or ""
		if message_type == "made" then return report_converted({ final_name = first, copy_byte_count = tonumber(second), data_loss_message = nil_if_empty(third), error_message = nil, is_folder_unwritable = false }) end
		if message_type == "failed" then return report_converted({ final_name = nil, copy_byte_count = nil, data_loss_message = nil, error_message = first, is_folder_unwritable = second == "place" }) end
		if message_type == "stopped" then
			local callback = stopped_callback
			stopped_callback, converted_callback = nil, nil
			if callback then callback() end
			return
		end
		local callbacks = find_callbacks
		if not callbacks then return end
		if message_type == "found" then callbacks.on_convertible_image({ original_path = first, copy_folder = second, copy_name = third, is_copy_name_numbered = message[5] == "numbered", max_pixel_count = tonumber(message[6] or ""), original_width = tonumber(message[7] or ""), original_height = tonumber(message[8] or ""), has_requested_format = message[9] == "already" })
		elseif message_type == "left" then callbacks.on_unconvertible_image(first, second)
		elseif message_type == "others" then callbacks.on_other_files(tonumber(first) or 0)
		elseif message_type == "looked" then callbacks.on_all_images_found()
		elseif message_type == "below" then callbacks.on_subfolder_images_counted(tonumber(first) or 0, tonumber(second) or 0)
		elseif message_type == "ended" then
			find_callbacks = nil
			callbacks.on_search_ended(nil_if_empty(first))
		end
	end
	local converter = { find_images = function(selection, callbacks)
		find_callbacks = callbacks
		local words = { "look", json.serialize(image_formats.json_from_options(selection.format_options)), selection.includes_subfolders and "deep" or "" } --: is(words, List(String))
		for _, picked_path in ipairs(selection.selected_paths) do words[#words + 1] = picked_path end
		send(words)
	end, convert_image = function(image, format_options, partial_file_name, callback)
		converted_callback = callback
		send({ "convert", json.serialize(image_formats.json_from_options(format_options)), partial_file_name, image.original_path, image.copy_folder, image.copy_name })
	end, cancel_conversion = function(callback)
		stopped_callback = callback
		send({ "stop" })
	end, close = function()
		is_closed = true
		if link then link:close() end
	end, on_converter_exit = nil } --: is(converter, batch_conversion.ImageConverter)
	link = streams.link(stream, { on_data = function(data)
		for _, message in ipairs(decode_messages(data)) do if not is_closed then handle_message(message_protocol.decode_texts(message)) end end
	end, on_ended = function(exit_error_message)
		local on_converter_lost = converter.on_converter_exit
		if on_converter_lost and not is_closed then on_converter_lost(exit_error_message) end
	end })
	return converter, nil
end

function M.serve_conversions(stream, converter)
	--: is(stream, streams.Stream); is(converter, batch_conversion.ImageConverter)
	--: returns(Function({}, { Boolean }))
	local link, is_over, decode_messages = nil, false, message_protocol.create_decoder() --: is(link, Optional(streams.Link))
	-- Together, as there can be very many small ones.
	local function send(words)
		--: is(words, List(String))
		--: returns()
		if link then link:send(message_protocol.encode_texts({ message_protocol.encode_texts(words) })) end
	end
	local function text_from_integer(number)
		--: is(number, Number)
		--: returns(String)
		return ("%.0f"):format(number)
	end
	local function handle_message(message)
		--: is(message, List(String))
		--: returns()
		local message_type, format_options = message[1], image_formats.read(json.parse(message[2] or "\"\""))
		if message_type == "stop" then return converter.cancel_conversion(function() send({ "stopped" }) end) end
		if not format_options then return end
		if message_type == "look" then
			local paths = {} --: is(paths, List(String))
			for i = 4, #message do paths[#paths + 1] = message[i] end
			converter.find_images({ selected_paths = paths, includes_subfolders = message[3] == "deep", format_options = format_options }, {
				on_convertible_image = function(image) send({ "found", image.original_path, image.copy_folder, image.copy_name, image.is_copy_name_numbered and "numbered" or "", image.max_pixel_count and text_from_integer(image.max_pixel_count) or "", image.original_width and text_from_integer(image.original_width) or "", image.original_height and text_from_integer(image.original_height) or "", image.has_requested_format and "already" or "" }) end,
				on_unconvertible_image = function(path, error_message) send({ "left", path, error_message }) end,
				on_other_files = function(count) send({ "others", text_from_integer(count) }) end,
				on_all_images_found = function() send({ "looked" }) end,
				on_subfolder_images_counted = function(count, folders) send({ "below", text_from_integer(count), text_from_integer(folders) }) end,
				on_search_ended = function(error_message) send({ "ended", error_message or "" }) end,
			})
		elseif message_type == "convert" then
			converter.convert_image({ original_path = message[4] or "", copy_folder = message[5] or "", copy_name = message[6] or "", is_copy_name_numbered = false, max_pixel_count = nil, original_width = nil, original_height = nil, has_requested_format = false }, format_options, message[3] or "", function(converted_copy)
				if converted_copy.error_message then send({ "failed", converted_copy.error_message, converted_copy.is_folder_unwritable and "place" or "" }) else send({ "made", converted_copy.final_name or "", text_from_integer(converted_copy.copy_byte_count or 0), converted_copy.data_loss_message or "" }) end
			end)
		end
	end
	link = streams.link(stream, { on_data = function(data) for _, message in ipairs(decode_messages(data)) do handle_message(message_protocol.decode_texts(message)) end end, on_ended = function() is_over = true end })
	return function() return is_over end
end

return M
