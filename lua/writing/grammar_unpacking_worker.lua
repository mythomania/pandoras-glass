-- The worker process of writing.grammar_unpacker, because unpacking the larger grammars takes a while.
--
-- Each message is a list of strings. The answer is one string: "" or an error message.
--   "unpack", compressed file, destination, SHA-256 of the unpacked content: Writes nothing if the checksum is wrong.
--   "only", folder, file name...: Deletes all other files in the folder.
local worker_processes = require("worker_process")
local hash = require("web.hash")
local create_inflate = require("inflate")
local path = require("path")
local streams = require("net.streams")
local telling = require("search.index_protocol")

local M = {}

local MAX_GRAMMAR_SIZE = 2 ^ 28

-- Returns when the parent process has ended or closes the connection.
function M.run(sys)
	--: is(sys, worker_processes.WorkerContext)
	--: returns()
	local files, inflater, has_parent_ended = sys.files, create_inflate(sys.memory), false

	local function has_checksum(content, checksum)
		--: is(content, String); is(checksum, String)
		--: returns(Boolean)
		return hash.hex_from_bytes(hash.sha256(content)) == checksum
	end
	local function unpack_grammar(compressed_path, destination_path, checksum)
		--: is(compressed_path, String); is(destination_path, String); is(checksum, String)
		--: returns(String)
		local existing_content = files.find_file_type(destination_path) == "file" and files.read_file(destination_path)
		if existing_content and has_checksum(existing_content, checksum) then return "" end
		local compressed_content, read_error = files.read_file(compressed_path)
		if not compressed_content then return read_error or "it can't be read" end
		local content, decompression_error = inflater.decompress(compressed_content, MAX_GRAMMAR_SIZE)
		if not content then return decompression_error or "it can't be unpacked" end
		if not has_checksum(content, checksum) then return "it has another checksum than it should" end
		local is_written, write_error = files.replace_file(destination_path, content)
		return is_written and "" or write_error or "it can't be written"
	end
	local function delete_other_files(folder_path, words)
		--: is(folder_path, String); is(words, List(String))
		--: returns(String)
		local kept_names, error_message = {}, "" --: is(kept_names, Set(String))
		for i = 3, #words do kept_names[words[i] or ""] = true end
		for _, entry in ipairs(files.list_directory(folder_path) or {}) do
			if not kept_names[entry.name] then
				local is_removed, removal_error = files.remove_file_or_link(path.join(folder_path, entry.name))
				if not is_removed then error_message = removal_error or entry.name end
			end
		end
		return error_message
	end

	local decode_messages, parent_link = telling.create_decoder(), nil --: is(parent_link, Optional(streams.Link))
	local link = streams.create_link(sys.parent_stream, { on_data = function(data)
		for _, message in ipairs(decode_messages(data)) do
			local words = telling.decode_texts(message)
			local answer = "nobody asks that"
			if words[1] == "unpack" then answer = unpack_grammar(words[2] or "", words[3] or "", words[4] or "")
			elseif words[1] == "only" then answer = delete_other_files(words[2] or "", words) end
			if parent_link then parent_link:send(telling.encode_texts({ telling.encode_texts({ answer }) })) end
		end
	end, on_ended = function() has_parent_ended = true end })
	parent_link = link
	while not has_parent_ended do sys.wait(-1) end
end

return M
