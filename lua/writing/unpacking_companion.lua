-- Unpacks grammars for writing.unpacking, in a process of its own, as the larger ones take a while.
--
--   unpacking_companion(sys): returns when the parent process is gone or no longer needs it; sys: worker_process.lua's Inside
--
-- Each message is a list, and is answered with one text: "", or what went wrong.
--   "unpack", packed file, target, SHA-256 of what is in it: nothing is written that has another one
--   "only", folder, name...: removes every other file there
local worker_processes = require("worker_process")
local hash = require("web.hash")
local create_inflate = require("inflate")
local path = require("path")
local streams = require("net.streams")
local telling = require("search.index_protocol")

local MAX_GRAMMAR_SIZE = 2 ^ 28

return function(sys)
	--: is(sys, worker_processes.WorkerContext)
	local files, unpacker, is_gone = sys.files, create_inflate(sys.memory), false

	local function is_right(bytes, sum)
		--: is(bytes, String); is(sum, String)
		--: returns(Boolean)
		return hash.hex_from_bytes(hash.sha256(bytes)) == sum
	end
	local function unpack_to(packed, to, sum)
		--: is(packed, String); is(to, String); is(sum, String)
		--: returns(String)
		local there = files.find_file_type(to) == "file" and files.read_file(to)
		if there and is_right(there, sum) then return "" end
		local bytes, why = files.read_file(packed)
		if not bytes then return why or "it can't be read" end
		local plain, trouble = unpacker.decompress(bytes, MAX_GRAMMAR_SIZE)
		if not plain then return trouble or "it can't be unpacked" end
		if not is_right(plain, sum) then return "it has another checksum than it should" end
		local ok, cannot = files.replace_file(to, plain)
		return ok and "" or cannot or "it can't be written"
	end
	local function keep_only(folder, words)
		--: is(folder, String); is(words, List(String))
		--: returns(String)
		local kept, why = {}, "" --: is(kept, Set(String))
		for i = 3, #words do kept[words[i] or ""] = true end
		for _, one in ipairs(files.list(folder) or {}) do
			if not kept[one.name] then
				local ok, trouble = files.remove(path.join(folder, one.name))
				if not ok then why = trouble or one.name end
			end
		end
		return why
	end

	local read, link = telling.create_decoder(), nil --: is(link, Optional(streams.Link))
	local own = streams.create_link(sys.parent_stream, { on_data = function(data)
		for _, message in ipairs(read(data)) do
			local words = telling.decode_texts(message)
			local answer = "nobody asks that"
			if words[1] == "unpack" then answer = unpack_to(words[2] or "", words[3] or "", words[4] or "")
			elseif words[1] == "only" then answer = keep_only(words[2] or "", words) end
			if link then link:send(telling.encode_texts({ telling.encode_texts({ answer }) })) end
		end
	end, on_ended = function() is_gone = true end })
	link = own
	while not is_gone do sys.wait(-1) end
end
