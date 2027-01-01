-- gzip files (RFC 1952): a Format of lua/files/container_formats.lua. There is one content in it, and nothing about what that is: a tar.gz is a tar in this.
--
--   gzip(tools) -> the Format. tools: { now_ms, wake, now_unix_seconds(), memory: bind.memory }
--
-- How much comes out isn't known, as the size at the end is only of the last part, and only up to 4 GB. The name and the time in it are properties of the content:
-- "name", "comment", and changed_at_unix_seconds. They stay when the content is replaced, with the new time.
local create_deflate = require("deflate")
local gzip_packer = require("files.formats.gzip_packer")
local files = require("files.file")
local create_inflate = require("inflate")
local memories = require("bind.memory")
local property = require("search.property")
local property = require("search.property")
local results = require("results")
local single_file_compression = require("files.single_file_compression")
local decompressed_random_access = require("files.decompressed_random_access")

--: GzipFormatDependencies = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_unix_seconds = Function({}, { Number }), memory = memories.Memory }
--: extends(GzipFormatDependencies, decompressed_random_access.Tools)
--: extends(GzipFormatDependencies, results.EventLoop)
--: extends(GzipFormatDependencies, gzip_packer.Tools)
--: Head = { flags = Number, seconds = Number, name = Optional(String), comment = Optional(String) }

-- A head is read as far as this: names and comments of strangers have no limit.
local HEAD = 65536
local HAS_EXTRA, HAS_NAME, HAS_COMMENT = 4, 8, 16

local function read_head(text)
	--: is(text, String)
	--: returns(Optional(Head))
	if text:sub(1, 3) ~= "\31\139\8" or #text < 10 then return nil end
	local flags, position = text:byte(4) or 0, 11
	local seconds = (text:byte(5) or 0) + (text:byte(6) or 0) * 256 + (text:byte(7) or 0) * 65536 + (text:byte(8) or 0) * 2 ^ 24
	local head = { flags = flags, seconds = seconds, name = nil, comment = nil } --: is(head, Head)
	if flags % (2 * HAS_EXTRA) >= HAS_EXTRA then position = position + 2 + (text:byte(11) or 0) + (text:byte(12) or 0) * 256 end
	local function take()
		--: returns(Optional(String))
		local ends = text:find("\0", position, true)
		if not ends then return nil end
		local found = text:sub(position, ends - 1)
		position = ends + 1
		return found
	end
	if flags % (2 * HAS_NAME) >= HAS_NAME then head.name = take() end
	if flags % (2 * HAS_COMMENT) >= HAS_COMMENT then head.comment = take() end
	return head
end

return function(tools)
	--: is(tools, GzipFormatDependencies)
	local deflate, inflate = create_deflate(tools.memory), create_inflate(tools.memory)

	local function look(steps, file, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(file, files.File)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ single_file_compression.Seen }, {}))
		--: returns()
		steps.set_current_operation(file.read_part({ from_byte = 0, byte_count = HEAD }, function(got)
			if got.discriminator ~= "done" then return fail(got) end
			local head = read_head(got.value)
			if not head then return fail(results.failed("it isn't gzip data")) end
			local properties = {}
			--: is(properties, List(property.Property))
			local name, comment = head.name, head.comment
			if name then properties[#properties + 1] = { discriminator = "text", name = "name", text = name } end
			if comment then properties[#properties + 1] = { discriminator = "text", name = "comment", text = comment } end
			next_({ size_bytes = nil, changed_at_unix_seconds = head.seconds > 0 and head.seconds or nil, properties = properties, start = function() return decompressed_random_access.inflating(tools, file, 0, nil, "", "") end, pack = function() return gzip_packer(tools, deflate.deflate_chunk, inflate.crc32, name, comment) end })
		end))
	end

	return single_file_compression({ tools = tools, name = "gzip", look = look, recognize = function(file, callback)
		return file.read_part({ from_byte = 0, byte_count = 3 }, function(got) if got.discriminator == "done" then callback(results.success(got.value == "\31\139\8")) else callback(got) end end)
	end })
end
