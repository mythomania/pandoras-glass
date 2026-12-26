-- gzip files (RFC 1952): a Format of lua/files/inside.lua. There is one content in it, and nothing about what that is: a tar.gz is a tar in this.
--
--   gzip(tools) -> the Format. tools: { now_ms, wake, unix_time(), memory: bind.memory }
--
-- How much comes out isn't known, as the size at the end is only of the last part, and only up to 4 GB. The name and the time in it are properties of the content:
-- "name", "comment", and changed_at_unix_seconds. They stay when the content is replaced, with the new time.
local deflates = require("deflate")
local files = require("files.file")
local inflates = require("inflate")
local memories = require("bind.memory")
local property = require("finding.property")
local property = require("finding.property")
local results = require("results")
local one_content = require("files.one_content")
local unpacked = require("files.unpacked")

--: Tools = { now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), unix_time = Function({}, { Number }), memory = memories.Memory }
--: extends(Tools, unpacked.Tools)
--: extends(Tools, results.Tools)
--: Head = { flags = Number, seconds = Number, name = Optional(String), comment = Optional(String) }

-- A head is read as far as this: names and comments of strangers have no limit.
local HEAD = 65536
local HAS_EXTRA, HAS_NAME, HAS_COMMENT = 4, 8, 16

local function four(value)
	--: is(value, Number)
	return string.char(value % 256, math.floor(value / 256) % 256, math.floor(value / 65536) % 256, math.floor(value / 2 ^ 24) % 256)
end

local function read_head(text)
	--: is(text, String)
	if text:sub(1, 3) ~= "\31\139\8" or #text < 10 then return nil end
	local flags, at = text:byte(4) or 0, 11
	local seconds = (text:byte(5) or 0) + (text:byte(6) or 0) * 256 + (text:byte(7) or 0) * 65536 + (text:byte(8) or 0) * 2 ^ 24
	local head = { flags = flags, seconds = seconds, name = nil, comment = nil } --: is(head, Head)
	if flags % (2 * HAS_EXTRA) >= HAS_EXTRA then at = at + 2 + (text:byte(11) or 0) + (text:byte(12) or 0) * 256 end
	local function take()
		local ends = text:find("\0", at, true)
		if not ends then return nil end
		local found = text:sub(at, ends - 1)
		at = ends + 1
		return found
	end
	--: is_function(take, {}, { Optional(String) })
	if flags % (2 * HAS_NAME) >= HAS_NAME then head.name = take() end
	if flags % (2 * HAS_COMMENT) >= HAS_COMMENT then head.comment = take() end
	return head
end
--: is_function(read_head, { String }, { Optional(Head) })

return function(tools)
	--: is(tools, Tools)
	local deflate, inflate = deflates(tools.memory), inflates(tools.memory)

	local function look(steps, file, fail, next_)
		--: is(steps, results.Steps)
		--: is(file, files.File)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ one_content.Seen }, {}))
		steps.now(file.read_part({ from_byte = 0, count_bytes = HEAD }, function(got)
			if got.is ~= "done" then return fail(got) end
			local head = read_head(got.value)
			if not head then return fail(results.failed("it isn't gzip data")) end
			local properties = {}
			--: is(properties, List(property.Property))
			local name, comment = head.name, head.comment
			if name then properties[#properties + 1] = { is = "text", name = "name", text = name } end
			if comment then properties[#properties + 1] = { is = "text", name = "comment", text = comment } end
			next_({ size_bytes = nil, changed_at_unix_seconds = head.seconds > 0 and head.seconds or nil, properties = properties, start = function() return unpacked.inflating(tools, file, 0, nil, "", "") end, pack = function()
				local flags = (name and HAS_NAME or 0) + (comment and HAS_COMMENT or 0)
				local crc, size, before = 0, 0, "\31\139\8" .. string.char(flags) .. four(math.floor(tools.unix_time())) .. "\0\255" .. (name and name .. "\0" or "") .. (comment and comment .. "\0" or "")
				return { close = function() end, piece = function(text, told)
					local own, parts = results.steps(), { before }
					--: is(parts, List(String))
					before, size = "", size + #text
					tools.wake(function()
						unpacked.slowly(tools, own, text, function(slice)
							crc = inflate.crc32(crc, slice) % 2 ^ 32
							parts[#parts + 1] = deflate.pack(slice, false)
							return nil
						end, function() if own.is_stopped() then told({ is = "stopped" }) else told(results.done(table.concat(parts))) end end)
					end, tools.now_ms())
					return own.running
				end, finish = function(told) return results.later(tools, told, results.done(before .. deflate.pack("", true) .. four(crc) .. four(size % 2 ^ 32))) end }
			end })
		end))
	end

	return one_content({ tools = tools, name = "gzip", look = look, recognize = function(file, told)
		return file.read_part({ from_byte = 0, count_bytes = 3 }, function(got) if got.is == "done" then told(results.done(got.value == "\31\139\8")) else told(got) end end)
	end })
end
