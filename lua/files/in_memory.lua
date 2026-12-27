-- A File (files.file) without a place, whose content is in memory: only to be read.
--
--   in_memory(tools, content) -> a File
local files = require("files.file")
local results = require("results")

return function(tools, content)
	--: is(tools, results.Tools); is(content, String)
	local own = { size_bytes = #content, loses_if_changed = {}, is_same_as = function(_) return false end, read = function(told) return results.later(tools, told, results.done(content)) end,
		read_part = function(range, told) return results.later(tools, told, results.done(content:sub(range.from_byte + 1, range.from_byte + range.count_bytes))) end } --: is(own, files.File)
	own.is_same_as = function(other) return other == own end
	return own
end
