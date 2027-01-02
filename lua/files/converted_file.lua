-- A read-only File whose content is converted from something else when it's read, such as an image in another format.
local files = require("files.file")
local results = require("results")

local M = {}

-- convert_content(callback): Returns the whole content, and what it lacks of the original. Has to return the same content each time.
--: ContentConversion = Function({ results.ResultCallback(results.WithDataLosses(results.Content(String))) }, { results.Operation })

-- Reading the whole file converts it each time. Reading it in parts converts it once: the content stays in memory until the part with its end was
-- read, or until the File is garbage-collected. The content has to fit in memory.
function M.create_converted_file(event_loop, convert_content)
	--: is(event_loop, results.EventLoop); is(convert_content, ContentConversion)
	--: returns(files.File)
	-- content_held_for_parts: nil if nobody is reading the file in parts.
	local content_held_for_parts, converted_byte_count, conversion_data_losses = nil, nil, nil
	--: is(content_held_for_parts, Optional(String)); is(converted_byte_count, Optional(Number)); is(conversion_data_losses, Optional(List(results.DataLoss)))
	local function convert(callback)
		--: is(callback, results.ResultCallback(String))
		--: returns(results.Operation)
		return convert_content(function(result)
			if result.discriminator ~= "done" then return callback(result) end
			local content = result.value.value
			converted_byte_count, conversion_data_losses = #content, result.value.data_losses
			callback(results.success(content))
		end)
	end
	local function take_part(content, range)
		--: is(content, String); is(range, files.Range)
		--: returns(results.Result(String))
		local end_byte = range.from_byte + range.byte_count
		content_held_for_parts = end_byte < #content and content or nil
		return results.success(content:sub(range.from_byte + 1, end_byte))
	end
	local converted_file = { size_bytes = nil, data_losses_on_change = {}, is_same_as = function(_) return false end, read = function(callback)
		return convert(function(result)
			local size_error = result.discriminator == "done" and files.find_size_error(#result.value)
			callback(size_error and results.failed(size_error) or result)
		end)
	end, read_part = function(range, callback)
		-- Who reads to the end without knowing the size asks for one more part.
		if converted_byte_count and range.from_byte >= converted_byte_count then return results.deliver_later(event_loop, callback, results.success("")) end
		local held_content = content_held_for_parts
		if held_content then return results.deliver_later(event_loop, callback, take_part(held_content, range)) end
		return convert(function(result) callback(result.discriminator == "done" and take_part(result.value, range) or result) end)
	end, list_conversion_data_losses = function(callback)
		local known_data_losses = conversion_data_losses
		if known_data_losses then return results.deliver_later(event_loop, callback, results.success(known_data_losses)) end
		return convert(function(result)
			if result.discriminator ~= "done" then return callback(result) end
			callback(results.success(conversion_data_losses or {}))
		end)
	end } --: is(converted_file, files.File)
	converted_file.is_same_as = function(other_file) return other_file == converted_file end
	return converted_file
end

return M
