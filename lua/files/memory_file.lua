-- Creates a read-only files.file.File from content in memory.
local files = require("files.file")
local results = require("results")

return function(tools, content)
	--: is(tools, results.EventLoop); is(content, String)
	local file = { size_bytes = #content, data_losses_on_change = {}, is_same_as = function(_) return false end, read = function(callback) return results.deliver_later(tools, callback, results.success(content)) end,
		read_part = function(range, callback) return results.deliver_later(tools, callback, results.success(content:sub(range.from_byte + 1, range.from_byte + range.byte_count))) end } --: is(file, files.File)
	file.is_same_as = function(other_file) return other_file == file end
	return file
end
