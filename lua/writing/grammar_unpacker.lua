-- Unpacks grammars that are compressed with gzip, for systems that can only load libraries from files. Each is unpacked in a worker process
-- (writing.grammar_unpacking_worker) when a text first needs it.
--
-- The folder of the compressed files also contains checksums.txt, in the format of sha256sum, with the SHA-256 of each unpacked file. The
-- checksum is verified before the first use each time that the app runs, also for files that were unpacked earlier. It's part of the file
-- name, so an update uses new files. Files that aren't in the list are deleted.
local worker_processes = require("worker_process")
local on_disk = require("files.file_system")
local path = require("path")
local streams = require("net.streams")
local telling = require("search.index_protocol")

-- How many characters of the checksum are in the file name.
local CHECKSUM_PREFIX_LENGTH = 16

-- get_destination_folder(): Returns a folder that only this user can write to, or nil and an error message.
--: GrammarUnpackerOptions = { start = worker_processes.StartWorkerProcess, files = on_disk.FileSystem, get_destination_folder = Function({}, { Optional(String), Optional(String) }), log = Function({ String }, {}) }
--: is_data_type(GrammarUnpackerOptions)
-- Takes the paths of the grammars. Calls back with the path of the library for each of them. A grammar that can't be unpacked is missing.
--: UnpackGrammars = Function({ List(String), Function({ Map(String, String) }, {}) }, {})
--: WorkerRequest = { arguments = List(String), callback = Function({ String }, {}) }

local M = {}

function M.create_grammar_unpacker(options)
	--: is(options, GrammarUnpackerOptions)
	--: returns(UnpackGrammars)
	local unpacked_paths, queued_requests, current_request, worker_link = {}, {}, nil, nil
	--: is(unpacked_paths, Map(String, String)); is(queued_requests, List(WorkerRequest)); is(current_request, Optional(WorkerRequest)); is(worker_link, Optional(streams.Link))
	local send_next_request

	local function handle_answer(error_message)
		--: is(error_message, String)
		--: returns()
		local request = current_request
		current_request = nil
		if request then request.callback(error_message) end
		send_next_request()
	end

	-- Sends the next request, one at a time. The process ends when there are no more.
	function send_next_request()
		--: returns()
		if current_request then return end
		local request, link = table.remove(queued_requests, 1), worker_link
		if not request then
			worker_link = nil
			if link then link:close() end
			return
		end
		current_request = request
		if not link then
			local stream, error_message = options.start("writing/grammar_unpacking_process_start.lua", {})
			if not stream then return handle_answer(error_message or "no process can be started") end
			local decode_messages = telling.create_decoder()
			link = streams.create_link(stream, { on_data = function(data) for _, message in ipairs(decode_messages(data)) do handle_answer(telling.decode_texts(message)[1] or "") end end,
				on_ended = function(end_reason)
					worker_link = nil
					handle_answer("the process that unpacks has ended: " .. end_reason)
				end })
			worker_link = link
		end
		link:send(telling.encode_texts({ telling.encode_texts(request.arguments) }))
	end

	local function queue_request(words, callback)
		--: is(words, List(String)); is(callback, Function({ String }, {}))
		--: returns()
		queued_requests[#queued_requests + 1] = { arguments = words, callback = callback }
	end

	local checksums_by_folder, has_requested_deletion = {}, false --: is(checksums_by_folder, Map(String, Map(String, String)))
	local function read_checksums(grammar_path)
		--: is(grammar_path, String)
		--: returns(Map(String, String))
		local folder_path = path.dirname(grammar_path)
		local known_checksums = checksums_by_folder[folder_path]
		if known_checksums then return known_checksums end
		local checksums = {} --: is(checksums, Map(String, String))
		for checksum, name in (options.files.read_file(path.join(folder_path, "checksums.txt")) or ""):gmatch("(%x+) [ *]([^\r\n]+)") do if #checksum == 64 then checksums[name] = checksum:lower() end end
		checksums_by_folder[folder_path] = checksums
		return checksums
	end
	local function create_file_name(library_name, checksum)
		--: is(library_name, String); is(checksum, String)
		--: returns(String)
		local stem, extension = library_name:match("^(.*)(%.[^.]*)$")
		return (stem or library_name) .. "-" .. checksum:sub(1, CHECKSUM_PREFIX_LENGTH) .. (extension or "")
	end

	local function unpack_grammars(grammar_paths, callback)
		--: is(grammar_paths, List(String)); is(callback, Function({ Map(String, String) }, {}))
		local pending_count, library_paths = 1, {} --: is(library_paths, Map(String, String))
		local function finish_one()
			pending_count = pending_count - 1
			if pending_count == 0 then callback(library_paths) end
		end
		local destination_folder, folder_error = options.get_destination_folder()
		if not destination_folder then options.log("no grammar can be unpacked: " .. (folder_error or "")) end
		for _, grammar_path in ipairs(grammar_paths) do
			local unpacked_path, library_name = unpacked_paths[grammar_path], grammar_path:match("([^/]+)%.gz$")
			if unpacked_path then library_paths[grammar_path] = unpacked_path
			elseif not library_name then library_paths[grammar_path] = grammar_path
			elseif destination_folder then
				local checksums = read_checksums(grammar_path)
				if not has_requested_deletion then
					has_requested_deletion = true
					local words = { "only", destination_folder } --: is(words, List(String))
					for other_name, other_checksum in pairs(checksums) do words[#words + 1] = create_file_name(other_name, other_checksum) end
					queue_request(words, function(error_message) if error_message ~= "" then options.log("old grammars are still there: " .. error_message) end end)
				end
				local checksum = checksums[library_name]
				if not checksum then options.log(library_name .. " isn't used, as its checksum is unknown")
				else
					local destination_path = path.join(destination_folder, create_file_name(library_name, checksum))
					pending_count = pending_count + 1
					queue_request({ "unpack", grammar_path, destination_path, checksum }, function(error_message)
						if error_message == "" then unpacked_paths[grammar_path], library_paths[grammar_path] = destination_path, destination_path else options.log(library_name .. " isn't used: " .. error_message) end
						finish_one()
					end)
				end
			end
		end
		finish_one()
		send_next_request()
	end
	--: is(unpack_grammars, UnpackGrammars)
	return unpack_grammars
end

return M
