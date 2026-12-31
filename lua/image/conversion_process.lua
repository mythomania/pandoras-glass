-- Has pictures converted in a process of its own (image.conversion_worker), so that several work at a time, and reading and writing files keeps nobody waiting.
--
--   converting_apart.start(begin) -> a ImageConverter of image.batch_conversion, or nil and why. begin() -> the stream to such a process, or nil and why
--   converting_apart.serve(stream, hand) -> is_over(): the other side, in that process: what is asked for is done by this ImageConverter, one after the other. is_over(): whether nobody asks any more
--
-- Messages are packed lists of texts (search.index_protocol), of which the first says what it is:
--   to the process: "look", FORMAT, "deep" or "", PATH...; "convert", FORMAT, PART, PATH, FOLDER, NAME; "stop"
--   from it: "found", PATH, FOLDER, NAME, "numbered" or "", PIXELS or "", WIDTH or "", HEIGHT or "", "already" or ""; "left", PATH, WHY; "others", COUNT; "looked"; "below", PICTURES, FOLDERS; "ended", WHY or ""; "made", NAME, BYTES, LOST or ""; "failed", WHY, "place" or ""; "stopped"
--   FORMAT: a How of pdog.image_formats as JSON
local converting = require("image.batch_conversion")
local json = require("web.json")
local picture_formats = require("pdog.image_formats")
local streams = require("net.streams")
local telling = require("search.index_protocol")

local M = {}

local function optional(value)
	--: is(value, Optional(String))
	--: returns(Optional(String))
	return value ~= "" and value or nil
end

function M.start(begin)
	--: is(begin, Function({}, { Optional(streams.Stream), Optional(String) }))
	--: returns(Optional(converting.ImageConverter), Optional(String))
	local stream, error_message = begin()
	if not stream then return nil, error_message end
	local hearing, told, stopped = nil, nil, nil --: is(hearing, Optional(converting.LookingResults)); is(told, Optional(Function({ converting.ConvertedCopy }, {}))); is(stopped, Optional(Function({}, {})))
	local link, is_closed, read = nil, false, telling.create_decoder() --: is(link, Optional(streams.Link))
	local function send(list)
		--: is(list, List(String))
		--: returns()
		if link then link:send(telling.encode_texts({ telling.encode_texts(list) })) end
	end
	local function tell_made(converted_copy)
		--: is(converted_copy, converting.ConvertedCopy)
		--: returns()
		local give = told
		told = nil
		if give then give(converted_copy) end
	end
	local function hear(message)
		--: is(message, List(String))
		--: returns()
		local what, first, second, third = message[1], message[2] or "", message[3] or "", message[4] or ""
		if what == "made" then return tell_made({ written_name = first, copy_byte_count = tonumber(second), copy_lacks = optional(third), failed_why = nil, is_folder_closed = false }) end
		if what == "failed" then return tell_made({ written_name = nil, copy_byte_count = nil, copy_lacks = nil, failed_why = first, is_folder_closed = second == "place" }) end
		if what == "stopped" then
			local give = stopped
			stopped, told = nil, nil
			if give then give() end
			return
		end
		local heard = hearing
		if not heard then return end
		if what == "found" then heard.to_convert({ original_path = first, copy_folder = second, copy_name = third, is_copy_numbered = message[5] == "numbered", image_pixels = tonumber(message[6] or ""), image_width = tonumber(message[7] or ""), image_height = tonumber(message[8] or ""), is_already_so = message[9] == "already" })
		elseif what == "left" then heard.not_convertible(first, second)
		elseif what == "others" then heard.not_images(tonumber(first) or 0)
		elseif what == "looked" then heard.all_found()
		elseif what == "below" then heard.in_subfolders(tonumber(first) or 0, tonumber(second) or 0)
		elseif what == "ended" then
			hearing = nil
			heard.look_ended(optional(first))
		end
	end
	local hand = { look_through = function(what, heard)
		hearing = heard
		local list = { "look", json.serialize(picture_formats.json_from_options(what.copy_format)), what.has_subfolders and "deep" or "" } --: is(list, List(String))
		for _, picked_path in ipairs(what.picked_paths) do list[#list + 1] = picked_path end
		send(list)
	end, convert_image = function(found, how, part, give)
		told = give
		send({ "convert", json.serialize(picture_formats.json_from_options(how)), part, found.original_path, found.copy_folder, found.copy_name })
	end, stop_image = function(give)
		stopped = give
		send({ "stop" })
	end, close_converter = function()
		is_closed = true
		if link then link:close() end
	end, converter_lost = nil } --: is(hand, converting.ImageConverter)
	link = streams.link(stream, { on_data = function(data)
		for _, message in ipairs(read(data)) do if not is_closed then hear(telling.decode_texts(message)) end end
	end, on_ended = function(trouble)
		local lost = hand.converter_lost
		if lost and not is_closed then lost(trouble) end
	end })
	return hand, nil
end

function M.serve(stream, hand)
	--: is(stream, streams.Stream); is(hand, converting.ImageConverter)
	--: returns(Function({}, { Boolean }))
	local link, is_over, read = nil, false, telling.create_decoder() --: is(link, Optional(streams.Link))
	-- Together, as there can be very many small ones.
	local function send(list)
		--: is(list, List(String))
		--: returns()
		if link then link:send(telling.encode_texts({ telling.encode_texts(list) })) end
	end
	local function digits(number)
		--: is(number, Number)
		--: returns(String)
		return ("%.0f"):format(number)
	end
	local function hear(message)
		--: is(message, List(String))
		--: returns()
		local what, how = message[1], picture_formats.read(json.parse(message[2] or "\"\""))
		if what == "stop" then return hand.stop_image(function() send({ "stopped" }) end) end
		if not how then return end
		if what == "look" then
			local paths = {} --: is(paths, List(String))
			for i = 4, #message do paths[#paths + 1] = message[i] end
			hand.look_through({ picked_paths = paths, has_subfolders = message[3] == "deep", copy_format = how }, {
				to_convert = function(one) send({ "found", one.original_path, one.copy_folder, one.copy_name, one.is_copy_numbered and "numbered" or "", one.image_pixels and digits(one.image_pixels) or "", one.image_width and digits(one.image_width) or "", one.image_height and digits(one.image_height) or "", one.is_already_so and "already" or "" }) end,
				not_convertible = function(path, error_message) send({ "left", path, error_message }) end,
				not_images = function(count) send({ "others", digits(count) }) end,
				all_found = function() send({ "looked" }) end,
				in_subfolders = function(count, folders) send({ "below", digits(count), digits(folders) }) end,
				look_ended = function(error_message) send({ "ended", error_message or "" }) end,
			})
		elseif what == "convert" then
			hand.convert_image({ original_path = message[4] or "", copy_folder = message[5] or "", copy_name = message[6] or "", is_copy_numbered = false, image_pixels = nil, image_width = nil, image_height = nil, is_already_so = false }, how, message[3] or "", function(converted_copy)
				if converted_copy.failed_why then send({ "failed", converted_copy.failed_why, converted_copy.is_folder_closed and "place" or "" }) else send({ "made", converted_copy.written_name or "", digits(converted_copy.copy_byte_count or 0), converted_copy.copy_lacks or "" }) end
			end)
		end
	end
	link = streams.link(stream, { on_data = function(data) for _, message in ipairs(read(data)) do hear(telling.decode_texts(message)) end end, on_ended = function() is_over = true end })
	return function() return is_over end
end

return M
