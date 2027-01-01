-- A File (files.file) without a place, whose content is in memory: only to be read.
--
--   in_memory(tools, content) -> a File
local files = require("files.file")
local results = require("results")

return function(tools, content)
	--: is(tools, results.EventLoop); is(content, String)
	local own = { size_bytes = #content, data_losses_on_change = {}, is_same_as = function(_) return false end, read = function(callback) return results.deliver_later(tools, callback, results.success(content)) end,
		read_part = function(range, told) return results.deliver_later(tools, told, results.success(content:sub(range.from_byte + 1, range.from_byte + range.count_bytes))) end } --: is(own, files.File)
	own.is_same_as = function(other) return other == own end
	return own
end
