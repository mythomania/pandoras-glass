-- Runs an ImageConverter (image.batch_conversion) in a process of its own (image.conversion_worker), so that several can work at a time and
-- file access doesn't block the app.
--
-- Messages are lists of strings (search.index_protocol). The first string is the message type:
--   To the process:
--     "find_images", FORMAT, "subfolders" or "", PATH...
--     "convert", FORMAT, PARTIAL_FILE_NAME, PATH, FOLDER, NAME
--     "convert_content", FORMAT, CONTENT
--     "cancel"
--   From the process:
--     "convertible_image", PATH, FOLDER, NAME, "numbered" or "", PIXELS or "", WIDTH or "", HEIGHT or "", "has_format" or ""
--     "unconvertible_image", PATH, ERROR
--     "other_files", COUNT
--     "all_images_found"
--     "subfolder_images", IMAGE_COUNT, FOLDER_COUNT
--     "search_ended", ERROR or ""
--     "converted", NAME, BYTE_COUNT, DATA_LOSS or ""
--     "failed", ERROR, "folder" or ""
--     "converted_content", CONTENT, then for each data loss its DESCRIPTION, REASON
--     "content_failed", ERROR
--     "canceled"
-- FORMAT is an ImageFormatOptions of pdog.image_formats as JSON.
--: local batch_conversion = require("image.batch_conversion")
local json = require("web.json")
local image_formats = require("pdog.image_formats")
local streams = require("net.streams")
local message_protocol = require("search.index_protocol")
local results = require("results")

local M = {}

local function nil_if_empty(value)
	--: is(value, Optional(String))
	--: returns(Optional(String))
	return value ~= "" and value or nil
end

-- create_conversion_client(open_stream): Returns an ImageConverter that works in another process, or nil and the error message.
-- open_stream(): Starts the process and returns the stream to it, or nil and the error message.
function M.create_conversion_client(open_stream)
	--: is(open_stream, Function({}, { Optional(streams.Stream), Optional(String) }))
	--: returns(Optional(batch_conversion.ImageConverter), Optional(String))
	local stream, error_message = open_stream()
	if not stream then return nil, error_message end
	local converted_content_callback = nil --: is(converted_content_callback, Optional(results.ResultCallback(results.WithDataLosses(String))))
	local find_callbacks, converted_callback, canceled_callback = nil, nil, nil --: is(find_callbacks, Optional(batch_conversion.ImageSearchCallbacks)); is(converted_callback, Optional(Function({ batch_conversion.ConvertedCopy }, {}))); is(canceled_callback, Optional(Function({}, {})))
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
		if message_type == "converted" then return report_converted({ final_name = first, copy_byte_count = tonumber(second), data_loss_message = nil_if_empty(third), error_message = nil, is_folder_unwritable = false }) end
		if message_type == "failed" then return report_converted({ final_name = nil, copy_byte_count = nil, data_loss_message = nil, error_message = first, is_folder_unwritable = second == "folder" }) end
		if message_type == "converted_content" or message_type == "content_failed" then
			local callback = converted_content_callback
			converted_content_callback = nil
			if not callback then return end
			if message_type == "content_failed" then return callback(results.failed(first)) end
			local data_losses = {} --: is(data_losses, List(results.DataLoss))
			for i = 3, #message, 2 do data_losses[#data_losses + 1] = { lost_item_description = message[i] or "", reason = message[i + 1] or "" } end
			return callback(results.success_with_data_losses(first, data_losses))
		end
		if message_type == "canceled" then
			local callback = canceled_callback
			canceled_callback, converted_callback, converted_content_callback = nil, nil, nil
			if callback then callback() end
			return
		end
		local callbacks = find_callbacks
		if not callbacks then return end
		if message_type == "convertible_image" then callbacks.on_convertible_image({ original_path = first, copy_folder = second, copy_name = third, is_copy_name_numbered = message[5] == "numbered", max_pixel_count = tonumber(message[6] or ""), original_width = tonumber(message[7] or ""), original_height = tonumber(message[8] or ""), has_requested_format = message[9] == "has_format" })
		elseif message_type == "unconvertible_image" then callbacks.on_unconvertible_image(first, second)
		elseif message_type == "other_files" then callbacks.on_other_files(tonumber(first) or 0)
		elseif message_type == "all_images_found" then callbacks.on_all_images_found()
		elseif message_type == "subfolder_images" then callbacks.on_subfolder_images_counted(tonumber(first) or 0, tonumber(second) or 0)
		elseif message_type == "search_ended" then
			find_callbacks = nil
			callbacks.on_search_ended(nil_if_empty(first))
		end
	end
	local converter = { find_images = function(selection, callbacks)
		find_callbacks = callbacks
		local words = { "find_images", json.serialize(image_formats.json_from_options(selection.format_options)), selection.includes_subfolders and "subfolders" or "" } --: is(words, List(String))
		for _, path in ipairs(selection.selected_paths) do words[#words + 1] = path end
		send(words)
	end, convert_image = function(image, format_options, partial_file_name, callback)
		converted_callback = callback
		send({ "convert", json.serialize(image_formats.json_from_options(format_options)), partial_file_name, image.original_path, image.copy_folder, image.copy_name })
	end, convert_image_content = function(image_bytes, format_options, callback)
		converted_content_callback = callback
		send({ "convert_content", json.serialize(image_formats.json_from_options(format_options)), image_bytes })
	end, cancel_conversion = function(callback)
		canceled_callback = callback
		send({ "cancel" })
	end, close = function()
		is_closed = true
		if link then link:close() end
	end, on_converter_exit = nil } --: is(converter, batch_conversion.ImageConverter)
	link = streams.create_link(stream, { on_data = function(data)
		for _, message in ipairs(decode_messages(data)) do if not is_closed then handle_message(message_protocol.decode_texts(message)) end end
	end, on_ended = function(exit_error_message)
		local on_converter_exit = converter.on_converter_exit
		if on_converter_exit and not is_closed then on_converter_exit(exit_error_message) end
	end })
	return converter, nil
end

-- serve_conversions(stream, converter): Handles the requests from the stream with this converter, one after the other. Returns a function
-- that returns whether the connection has ended.
function M.serve_conversions(stream, converter)
	--: is(stream, streams.Stream); is(converter, batch_conversion.ImageConverter)
	--: returns(Function({}, { Boolean }))
	local link, is_over, decode_messages = nil, false, message_protocol.create_decoder() --: is(link, Optional(streams.Link))
	-- Batched by the link, because there can be very many small messages.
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
		if message_type == "cancel" then return converter.cancel_conversion(function() send({ "canceled" }) end) end
		if not format_options then return end
		if message_type == "find_images" then
			local paths = {} --: is(paths, List(String))
			for i = 4, #message do paths[#paths + 1] = message[i] end
			converter.find_images({ selected_paths = paths, includes_subfolders = message[3] == "subfolders", format_options = format_options }, {
				on_convertible_image = function(image) send({ "convertible_image", image.original_path, image.copy_folder, image.copy_name, image.is_copy_name_numbered and "numbered" or "", image.max_pixel_count and text_from_integer(image.max_pixel_count) or "", image.original_width and text_from_integer(image.original_width) or "", image.original_height and text_from_integer(image.original_height) or "", image.has_requested_format and "has_format" or "" }) end,
				on_unconvertible_image = function(path, error_message) send({ "unconvertible_image", path, error_message }) end,
				on_other_files = function(count) send({ "other_files", text_from_integer(count) }) end,
				on_all_images_found = function() send({ "all_images_found" }) end,
				on_subfolder_images_counted = function(count, folders) send({ "subfolder_images", text_from_integer(count), text_from_integer(folders) }) end,
				on_search_ended = function(error_message) send({ "search_ended", error_message or "" }) end,
			})
		elseif message_type == "convert_content" then
			converter.convert_image_content(message[3] or "", format_options, function(result)
				if result.discriminator ~= "done" then return send({ "content_failed", results.error_message_from_result(result) }) end
				local words = { "converted_content", result.value.value } --: is(words, List(String))
				for _, data_loss in ipairs(result.value.data_losses) do words[#words + 1], words[#words + 2] = data_loss.lost_item_description, data_loss.reason end
				send(words)
			end)
		elseif message_type == "convert" then
			converter.convert_image({ original_path = message[4] or "", copy_folder = message[5] or "", copy_name = message[6] or "", is_copy_name_numbered = false, max_pixel_count = nil, original_width = nil, original_height = nil, has_requested_format = false }, format_options, message[3] or "", function(converted_copy)
				if converted_copy.error_message then send({ "failed", converted_copy.error_message, converted_copy.is_folder_unwritable and "folder" or "" }) else send({ "converted", converted_copy.final_name or "", text_from_integer(converted_copy.copy_byte_count or 0), converted_copy.data_loss_message or "" }) end
			end)
		end
	end
	link = streams.create_link(stream, { on_data = function(data) for _, message in ipairs(decode_messages(data)) do handle_message(message_protocol.decode_texts(message)) end end, on_ended = function() is_over = true end })
	return function() return is_over end
end

return M
