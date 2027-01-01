-- An SFTP client for version 3 of the protocol (draft-ietf-secsh-filexfer-02), which OpenSSH and nearly all other servers speak.
--
-- The requests, their fields and the errors come from data/net/sftp.packets, which is extracted from the draft. Each request is an
-- operation of the same name. Written by hand are "get", "put" and "list", because a server transfers only a part per request, and
-- "rename-over", which needs the extension posix-rename@openssh.com. File names and contents are bytes. Handles are only valid in the
-- session that opened them.
local json = require("web.json")
local reconnecting_session = require("net.reconnecting_session")
local packets = require("net.ssh_packets")
local results = require("results")
local schema = require("net.json_schema")
local services = require("net.service")
local streams = require("net.streams")
local types = require("net.service_types")

local M = {}

--: local Json = json.Json
--: SftpDescription = { service_description = services.Service, packet_descriptions = packets.PacketDescriptions, codecs = packets.PacketFieldCodecs, result_packets = Map(String, String) }

local PACKET_PREFIX = "SSH_FXP_"
-- How much data a server has to accept per packet at least (section 3: 34000 bytes with the header), and how many requests are sent before
-- the first is answered.
local MAX_TRANSFER_BYTES, MAX_CONCURRENT_REQUESTS = 32768, 16
-- No SFTP packet should be this long. A greeting that a login shell prints would look like an enormous length.
local MAX_PACKET_BYTES = 1024 * 1024
local IDLE_TIMEOUT_MS = 60000

local BYTES_TYPE, NULL_TYPE, SIZE_TYPE = { discriminator = "bytes" }, { discriminator = "null" }, { discriminator = "number", is_integer = true, min_value = 0 }
--: is(BYTES_TYPE, types.DataType); is(NULL_TYPE, types.DataType); is(SIZE_TYPE, types.DataType)
local NO_VALUES, JSON_NULL = {}, { discriminator = "null" }
--: is(NO_VALUES, packets.FieldValues); is(JSON_NULL, Json)
-- The effect of repeating a request (net.service, Operation). "non_idempotent": The second time fails or does something else. A handle can't be
-- used after closing it.
local EFFECTS = { open = "non_idempotent", close = "idempotent", read = "read_only", write = "idempotent", lstat = "read_only", fstat = "read_only", stat = "read_only", setstat = "idempotent", fsetstat = "idempotent", opendir = "read_only", readdir = "non_idempotent",
	remove = "idempotent", mkdir = "idempotent", rmdir = "idempotent", realpath = "read_only", rename = "non_idempotent", readlink = "read_only", symlink = "idempotent" }
--: is(EFFECTS, Map(String, OneOf("read_only", "idempotent", "non_idempotent", "unknown")))

-- text: data/net/sftp.packets.
function M.parse_description(text)
	--: is(text, String)
	--: returns(SftpDescription)
	local packet_descriptions = packets.parse_descriptions(text)
	local numbers = packet_descriptions.numbers
	-- The attributes of a file. The draft gives this structure no name where it defines it.
	local attribute_fields = {}
	--: is(attribute_fields, List(packets.PacketField))
	local attribute_packet = packet_descriptions.fields_by_packet["?"]
	for _, field in ipairs(attribute_packet and attribute_packet.fixed_fields or {}) do if field.flag and field.name ~= "extended_count" then attribute_fields[#attribute_fields + 1] = field end end
	local function get_flag_bit(field)
		--: is(field, packets.PacketField)
		--: returns(Number)
		-- The draft uses two names for the same flag: SSH_FILEXFER_ACMODTIME and SSH_FILEXFER_ATTR_ACMODTIME.
		local name = field.flag or ""
		return numbers[name] or numbers[(name:gsub("^SSH_FILEXFER_", "SSH_FILEXFER_ATTR_"))] or 0
	end
	local function has_flag(flags, flag_bit)
		--: is(flags, Number)
		--: is(flag_bit, Number)
		--: returns(Boolean)
		return flag_bit > 0 and math.floor(flags / flag_bit) % 2 == 1
	end
	local EXTENDED_FLAG = numbers.SSH_FILEXFER_ATTR_EXTENDED or 0
	local service_fields = packets.record_type_from_fields(attribute_fields, {}).fields
	local codecs = { ATTRS = { service_type = { discriminator = "named", name = "ATTRS" }, encode = function(value)
		local values, flags = schema.fields_from_json(value) or NO_VALUES, 0
		local present_fields = {}
		--: is(present_fields, List(packets.PacketField))
		for _, field in ipairs(attribute_fields) do if values[field.name] ~= nil and not has_flag(flags, get_flag_bit(field)) then flags = flags + get_flag_bit(field) end end
		for _, field in ipairs(attribute_fields) do if has_flag(flags, get_flag_bit(field)) then present_fields[#present_fields + 1] = field end end
		return packets.encode_integer(flags, 4) .. packets.encode_fields(present_fields, values, {})
	end, decode = function(bytes, position)
		local flags = packets.decode_integer(bytes, position, 4)
		if not flags then return nil, position end
		position = position + 4
		local values = {}
		--: is(values, packets.FieldValues)
		for _, field in ipairs(attribute_fields) do
			if has_flag(flags, get_flag_bit(field)) then
				local value, next_position = packets.decode_field(field.type, bytes, position, {})
				if value == nil then return nil, position end
				values[field.name], position = value, next_position
			end
		end
		if has_flag(flags, EXTENDED_FLAG) then
			local count = packets.decode_integer(bytes, position, 4) or 0
			position = position + 4
			for _ = 1, count * 2 do
				local value, next_position = packets.decode_field("string", bytes, position, {})
				if value == nil then return nil, position end
				position = next_position
			end
		end
		return { discriminator = "object", fields = values }, position
	end } }
	--: is(codecs, packets.PacketFieldCodecs)

	local open_flags = {}
	--: is(open_flags, List(String))
	for name in pairs(numbers) do if name:find("^SSH_FXF_") then open_flags[#open_flags + 1] = name:sub(9):lower() end end
	table.sort(open_flags)
	local names = { ATTRS = { discriminator = "record", fields = service_fields, additional_fields_type = nil }, Flags = { discriminator = "list", element_type = { discriminator = "text", choices = open_flags } } }
	--: is(names, types.NamedTypes)
	local name_packet = packet_descriptions.fields_by_packet[PACKET_PREFIX .. "NAME"]
	local entry_list_type = { discriminator = "list", element_type = packets.record_type_from_fields(name_packet and name_packet.repeated_fields or {}, codecs) }
	--: is(entry_list_type, types.DataType)
	local result_types = { HANDLE = BYTES_TYPE, DATA = BYTES_TYPE, NAME = entry_list_type, ATTRS = { discriminator = "named", name = "ATTRS" }, STATUS = NULL_TYPE }
	--: is(result_types, Map(String, types.DataType))
	local operations, result_packets = {}, {}
	--: is(operations, List(services.Operation)); is(result_packets, Map(String, String))
	for packet_name in pairs(packet_descriptions.fields_by_packet) do
		local short_name = packet_name:sub(#PACKET_PREFIX + 1)
		local result_packet = nil
		--: is(result_packet, Optional(String))
		local is_request = false
		for _, response in ipairs(packet_descriptions.responses_by_packet[packet_name] or {}) do
			local response_name = response:sub(#PACKET_PREFIX + 1)
			if response_name == "STATUS" then is_request = true elseif result_types[response_name] and not result_packet then result_packet = response_name end
		end
		local packet = packet_descriptions.fields_by_packet[packet_name]
		-- The content of "extended" depends on the extension. Responses aren't operations.
		if packet_name:sub(1, #PACKET_PREFIX) == PACKET_PREFIX and packet and is_request and not result_types[short_name] and short_name ~= "EXTENDED" and short_name ~= "EXTENDED_REPLY" then
			local operation_name = short_name:lower()
			local argument_fields = {}
			--: is(argument_fields, List(types.Field))
			for _, field in ipairs(packets.record_type_from_fields(packet.fixed_fields, codecs).fields) do
				if field.name == "pflags" then argument_fields[#argument_fields + 1] = { name = field.name, data_type = { discriminator = "named", name = "Flags" }, is_required = field.is_required }
				elseif field.name ~= "id" then argument_fields[#argument_fields + 1] = field end
			end
			result_packets[operation_name] = result_packet or "STATUS"
			operations[#operations + 1] = { name = operation_name, documentation = "", argument_data_type = { discriminator = "record", fields = argument_fields, additional_fields_type = nil }, result_data_type = result_types[result_packet or "STATUS"] or NULL_TYPE, effect = EFFECTS[operation_name] or "unknown", has_partial_results = false, is_deprecated = false }
		end
	end
	table.sort(operations, function(a, b) return a.name < b.name end)
	local path_field = { name = "path", data_type = BYTES_TYPE, is_required = true }
	--: is(path_field, types.Field)
	local function add_operation(name, operation_description, argument_fields, result_type, effect, has_partial_results)
		--: is(name, String)
		--: is(operation_description, String)
		--: is(argument_fields, List(types.Field))
		--: is(result_type, types.DataType)
		--: is(effect, OneOf("read_only", "idempotent", "non_idempotent", "unknown"))
		--: is(has_partial_results, Boolean)
		--: returns()
		operations[#operations + 1] = { name = name, documentation = operation_description, argument_data_type = { discriminator = "record", fields = argument_fields, additional_fields_type = nil }, result_data_type = result_type, effect = effect, has_partial_results = has_partial_results, is_deprecated = false }
	end
	add_operation("get", "A whole file, or from `offset` on, and at most `count` bytes.", { path_field, { name = "offset", data_type = SIZE_TYPE, is_required = false }, { name = "count", data_type = SIZE_TYPE, is_required = false } }, BYTES_TYPE, "read_only", true)
	add_operation("put", "Replaces a file, or makes it. With an `offset` it writes into one that is there. If it's stopped or fails on the way, a part of it is there.", { path_field, { name = "content", data_type = BYTES_TYPE, is_required = true }, { name = "offset", data_type = SIZE_TYPE, is_required = false }, { name = "attrs", data_type = { discriminator = "named", name = "ATTRS" }, is_required = false } }, NULL_TYPE, "idempotent", false)
	add_operation("rename-over", "Renames, and in the same step replaces what has the new name. Refused as OP_UNSUPPORTED where the server doesn't have it.", { { name = "oldpath", data_type = BYTES_TYPE, is_required = true }, { name = "newpath", data_type = BYTES_TYPE, is_required = true } }, NULL_TYPE, "non_idempotent", false)
	add_operation("list", "All that is in a directory.", { path_field }, entry_list_type, "read_only", true)
	return { service_description = { name = "SFTP", description = "", operations = operations, named_types = names, gaps = {} }, packet_descriptions = packet_descriptions, codecs = codecs, result_packets = result_packets }
end

--: SftpResponseCallback = Function({ Optional(services.CallOutcome), Json }, {})
--: PendingSftpRequest = { sftp_operation = String, callback = SftpResponseCallback }
--: SftpSession = { send_sftp_request = Function({ String, packets.FieldValues, SftpResponseCallback }, {}), has_extension = Function({ String }, { Boolean }), close = Function({}, {}) }

local function create_session_opener(event_loop, connector, sftp_description)
	--: is(event_loop, results.EventLoop)
	--: is(connector, streams.Connector)
	--: is(sftp_description, SftpDescription)
	--: returns(reconnecting_session.SessionOpener(SftpSession))
	local packet_descriptions, codecs = sftp_description.packet_descriptions, sftp_description.codecs
	local numbers, packet_names, status_names = packet_descriptions.numbers, {}, {}
	--: is(packet_names, Map(Number, String)); is(status_names, Map(Number, String))
	for name, number in pairs(numbers) do
		if name:sub(1, #PACKET_PREFIX) == PACKET_PREFIX then packet_names[number] = name:sub(#PACKET_PREFIX + 1) end
		if name:find("^SSH_FX_") then status_names[number] = name:sub(8) end
	end
	return function(on_opened, on_lost)
		--: is(on_opened, reconnecting_session.SessionOpenedCallback(SftpSession))
		--: is(on_lost, Function({ String }, {}))
		local link, received, pending_requests, last_id = nil, "", {}, 0
		--: is(link, Optional(streams.Link)); is(pending_requests, Map(Number, PendingSftpRequest))
		local is_open, has_ended, is_openssh, version_body = false, false, false, ""
		local on_timeout
		local function finish(error_message)
			--: is(error_message, String)
			--: returns()
			if has_ended then return end
			has_ended = true
			event_loop.schedule(on_timeout, nil)
			local open_link = link
			if open_link then open_link:close() end
			local requests = pending_requests
			pending_requests = {}
			for _, request in pairs(requests) do request.callback({ discriminator = "unclear", error_message = error_message }, JSON_NULL) end
			if is_open then on_lost(error_message) else on_opened(nil, error_message, nil) end
		end
		function on_timeout() finish("no answer for " .. IDLE_TIMEOUT_MS / 1000 .. " s") end
		local function send_packet(packet_name, body)
			--: is(packet_name, String)
			--: is(body, String)
			--: returns()
			local open_link = link
			if open_link then open_link:send(packets.encode_integer(#body + 1, 4) .. string.char(numbers[PACKET_PREFIX .. packet_name] or 0) .. body) end
		end
		local function send_sftp_request(operation_name, values, callback)
			--: is(operation_name, String)
			--: is(values, packets.FieldValues)
			--: is(callback, SftpResponseCallback)
			--: returns()
			local packet_fields = packet_descriptions.fields_by_packet[PACKET_PREFIX .. operation_name:upper()]
			if has_ended or not packet_fields then return callback({ discriminator = "not now", error_message = "the session has ended", retry_after_ms = nil }, JSON_NULL) end
			last_id = last_id % 2 ^ 31 + 1
			local packet_values = { id = last_id }
			--: is(packet_values, packets.FieldValues)
			for key, value in pairs(values) do packet_values[key] = value end
			local open_flags = schema.items_from_json(values.pflags)
			if open_flags then
				local flag_sum = 0
				for _, flag_name in ipairs(open_flags) do flag_sum = flag_sum + (type(flag_name) == "string" and numbers["SSH_FXF_" .. flag_name:upper()] or 0) end
				packet_values.pflags = flag_sum
			end
			-- The data of an extension follows its name (section 8).
			local extension_data = values["request-specific data"]
			packet_values["request-specific data"] = nil
			-- OpenSSH expects these two in the opposite order, and documents it (PROTOCOL, section 4.1).
			if operation_name == "symlink" and is_openssh then packet_values.linkpath, packet_values.targetpath = packet_values.targetpath, packet_values.linkpath end
			local pending_request = { sftp_operation = operation_name, callback = callback }
			--: is(pending_request, PendingSftpRequest)
			pending_requests[last_id] = pending_request
			send_packet(operation_name:upper(), packets.encode_fields(packet_fields.fixed_fields, packet_values, codecs) .. (type(extension_data) == "string" and extension_data or ""))
			event_loop.schedule(on_timeout, event_loop.now_ms() + IDLE_TIMEOUT_MS)
		end
		local function handle_packet(packet_name, body)
			--: is(packet_name, String)
			--: is(body, String)
			if packet_name == "VERSION" then
				is_openssh, version_body = body:find("@openssh.com", 1, true) ~= nil, body
				is_open = true
				event_loop.schedule(on_timeout, nil)
				return on_opened({ send_sftp_request = send_sftp_request, has_extension = function(extension) return version_body:find(packets.encode_integer(#extension, 4) .. extension, 1, true) ~= nil end, close = function() finish("closed") end }, nil, nil)
			end
			local packet_fields = packet_descriptions.fields_by_packet[PACKET_PREFIX .. packet_name]
			local values = packet_fields and packets.decode_fields(packet_fields, body, codecs)
			local id = values and values.id
			local request = type(id) == "number" and pending_requests[id]
			if not values or type(id) ~= "number" or not request then return finish("an answer that isn't one: " .. packet_name) end
			pending_requests[id] = nil
			event_loop.schedule(on_timeout, next(pending_requests) ~= nil and event_loop.now_ms() + IDLE_TIMEOUT_MS or nil)
			if packet_name == "STATUS" then
				local status, status_message = values["error-status-code"], values["error-message"]
				local status_name, error_message = status_names[type(status) == "number" and status or 4] or "FAILURE", type(status_message) == "string" and status_message or ""
				if status_name == "OK" then return request.callback(nil, JSON_NULL) end
				if status_name == "NO_CONNECTION" or status_name == "CONNECTION_LOST" then return request.callback({ discriminator = "not now", error_message = error_message, retry_after_ms = nil }, JSON_NULL) end
				return request.callback({ discriminator = "refused", code = status_name, error_message = error_message, value = JSON_NULL }, JSON_NULL)
			end
			if packet_name ~= sftp_description.result_packets[request.sftp_operation] then return finish(request.sftp_operation .. " was answered with " .. packet_name) end
			request.callback(nil, values.each or values.handle or values.data or values.attrs or JSON_NULL)
		end
		local cancel = connector.open(function(stream, error_message)
			if not stream then return finish(error_message or "it can't be reached") end
			link = streams.create_link(stream, { on_data = function(bytes)
				--: is(bytes, String)
				received = received .. bytes
				while not has_ended do
					local length = packets.decode_integer(received, 1, 4)
					if not length then return end
					if length == 0 or length > MAX_PACKET_BYTES then return finish("it isn't SFTP that is spoken there") end
					if #received < 4 + length then return end
					local packet_name, body = packet_names[received:byte(5) or 0], received:sub(6, 4 + length)
					received = received:sub(5 + length)
					handle_packet(packet_name or "?", body)
				end
			end, on_ended = function(reason) finish(reason == "closed" and "the other side has ended it" or reason) end, on_bytes_sent = function()
				if next(pending_requests) ~= nil then event_loop.schedule(on_timeout, event_loop.now_ms() + IDLE_TIMEOUT_MS) end
			end })
			send_packet("INIT", packets.encode_integer(3, 4))
			event_loop.schedule(on_timeout, event_loop.now_ms() + IDLE_TIMEOUT_MS)
		end)
		return function()
			has_ended = true
			event_loop.schedule(on_timeout, nil)
			cancel()
			local open_link = link
			if open_link then open_link:close() end
		end
	end
end

--: SftpTransfer = { session = SftpSession, arguments = services.Arguments, hearing = services.CallHandlers, finish = Function({ services.CallOutcome }, {}), has_ended = Function({}, { Boolean }) }
-- Whether the request failed only because there is nothing more to read.
local function is_end_of_file(failure)
	--: is(failure, Optional(services.CallOutcome))
	--: returns(Boolean)
	return failure ~= nil and failure.discriminator == "refused" and failure.code == "EOF"
end

local function download_file(transfer)
	--: is(transfer, SftpTransfer)
	--: returns()
	local session, on_partial_result, on_progress = transfer.session, transfer.hearing.on_partial_result, transfer.hearing.on_progress
	session.send_sftp_request("open", { filename = transfer.arguments.path, pflags = { discriminator = "list", items = { "read" } } }, function(open_failure, handle)
		if open_failure then return transfer.finish(open_failure) end
		local offset_argument, count_argument = transfer.arguments.offset, transfer.arguments.count
		local next_offset, next_piece, last_piece, file_size = type(offset_argument) == "number" and offset_argument or 0, 1, nil, nil
		local end_offset = type(count_argument) == "number" and next_offset + count_argument or nil
		--: is(last_piece, Optional(Number)); is(file_size, Optional(Number))
		local received_pieces, content_parts, requested_pieces, has_finished, delivered_bytes = {}, {}, 0, false, 0
		--: is(received_pieces, Map(Number, String)); is(content_parts, List(String))
		local function finish(outcome)
			--: is(outcome, services.CallOutcome)
			--: returns()
			if has_finished then return end
			has_finished = true
			session.send_sftp_request("close", { handle = handle }, function() end)
			transfer.finish(outcome)
		end
		local function request_more() end
		-- byte_count: How many bytes this piece has unless the file ends in it.
		local function request_piece(index, offset, received, byte_count)
			--: is(index, Number)
			--: is(offset, Number)
			--: is(received, String)
			--: is(byte_count, Number)
			--: returns()
			session.send_sftp_request("read", { handle = handle, offset = offset, len = byte_count - #received }, function(failure, data)
				if has_finished then return end
				if transfer.has_ended() then return finish({ discriminator = "stopped", was_sent = true }) end
				local bytes = type(data) == "string" and data or ""
				if failure and not is_end_of_file(failure) then return finish(failure) end
				received = received .. bytes
				-- A short read isn't necessarily the end of the file (section 6.4).
				if not failure and #received < byte_count and #bytes > 0 then return request_piece(index, offset + #bytes, received, byte_count) end
				received_pieces[index] = received
				if #received < byte_count then last_piece = math.min(last_piece or index, index) end
				while received_pieces[next_piece] do
					local piece = received_pieces[next_piece] or ""
					received_pieces[next_piece] = nil
					delivered_bytes = delivered_bytes + #piece
					if piece ~= "" then if on_partial_result then on_partial_result(piece) else content_parts[#content_parts + 1] = piece end end
					if on_progress then on_progress(delivered_bytes, file_size) end
					if last_piece and next_piece >= last_piece then return finish({ discriminator = "answer", value = table.concat(content_parts), deviations = {} }) end
					next_piece = next_piece + 1
				end
				request_more()
			end)
		end
		function request_more()
			while not last_piece and requested_pieces - next_piece + 1 < MAX_CONCURRENT_REQUESTS do
				requested_pieces = requested_pieces + 1
				local piece_offset, byte_count = next_offset, MAX_TRANSFER_BYTES
				if end_offset and end_offset - next_offset <= MAX_TRANSFER_BYTES then byte_count, last_piece = end_offset - next_offset, requested_pieces end
				next_offset = next_offset + byte_count
				request_piece(requested_pieces, piece_offset, "", byte_count)
			end
		end
		if end_offset == next_offset then return finish({ discriminator = "answer", value = "", deviations = {} }) end
		session.send_sftp_request("fstat", { handle = handle }, function(_, attributes)
			local reported_size = (schema.fields_from_json(attributes) or NO_VALUES).size
			file_size = type(reported_size) == "number" and math.max(0, math.min(reported_size, end_offset or reported_size) - next_offset) or nil
			request_more()
		end)
	end)
end

local function upload_file(transfer)
	--: is(transfer, SftpTransfer)
	--: returns()
	local session, on_progress = transfer.session, transfer.hearing.on_progress
	local content = transfer.arguments.content
	local bytes = type(content) == "string" and content or ""
	local offset_argument = transfer.arguments.offset
	local start_offset, open_flags = 0, { "write", "creat", "trunc" }
	--: is(open_flags, List(Json))
	if type(offset_argument) == "number" then start_offset, open_flags = offset_argument, { "write" } end
	session.send_sftp_request("open", { filename = transfer.arguments.path, pflags = { discriminator = "list", items = open_flags }, attrs = transfer.arguments.attrs or { discriminator = "object", fields = {} } }, function(open_failure, handle)
		if open_failure then return transfer.finish(open_failure) end
		local position, pending_writes, has_finished, written_bytes = 1, 0, false, 0
		local function finish(outcome)
			--: is(outcome, services.CallOutcome)
			--: returns()
			if has_finished then return end
			has_finished = true
			-- Some errors are only reported when the file is closed.
			session.send_sftp_request("close", { handle = handle }, function(close_failure) transfer.finish(outcome.discriminator == "answer" and close_failure or outcome) end)
		end
		local function write_more()
			while not has_finished and pending_writes < MAX_CONCURRENT_REQUESTS and position <= #bytes do
				local piece = bytes:sub(position, position + MAX_TRANSFER_BYTES - 1)
				local offset = start_offset + position - 1
				position, pending_writes = position + #piece, pending_writes + 1
				session.send_sftp_request("write", { handle = handle, offset = offset, data = piece }, function(failure)
					pending_writes, written_bytes = pending_writes - 1, written_bytes + #piece
					if failure then return finish(failure) end
					if transfer.has_ended() then return finish({ discriminator = "stopped", was_sent = true }) end
					if on_progress then on_progress(written_bytes, #bytes) end
					write_more()
				end)
			end
			if pending_writes == 0 and position > #bytes then finish({ discriminator = "answer", value = JSON_NULL, deviations = {} }) end
		end
		write_more()
	end)
end

local function list_directory(transfer)
	--: is(transfer, SftpTransfer)
	--: returns()
	local session, on_partial_result = transfer.session, transfer.hearing.on_partial_result
	session.send_sftp_request("opendir", { path = transfer.arguments.path }, function(open_failure, handle)
		if open_failure then return transfer.finish(open_failure) end
		local collected_entries = {}
		--: is(collected_entries, List(Json))
		local function finish(outcome)
			--: is(outcome, services.CallOutcome)
			--: returns()
			session.send_sftp_request("close", { handle = handle }, function() end)
			transfer.finish(outcome)
		end
		local function read_next()
			--: returns()
			session.send_sftp_request("readdir", { handle = handle }, function(failure, batch)
				if transfer.has_ended() then return finish({ discriminator = "stopped", was_sent = true }) end
				if is_end_of_file(failure) then return finish({ discriminator = "answer", value = { discriminator = "list", items = collected_entries }, deviations = {} }) end
				if failure then return finish(failure) end
				local visible_entries = {}
				--: is(visible_entries, List(Json))
				for _, entry in ipairs(schema.items_from_json(batch) or {}) do
					local name = (schema.fields_from_json(entry) or NO_VALUES).filename
					if name ~= "." and name ~= ".." then visible_entries[#visible_entries + 1] = entry end
				end
				if on_partial_result then on_partial_result({ discriminator = "list", items = visible_entries }) else for _, entry in ipairs(visible_entries) do collected_entries[#collected_entries + 1] = entry end end
				read_next()
			end)
		end
		read_next()
	end)
end
-- OpenSSH's PROTOCOL, section 4.3.
local POSIX_RENAME_EXTENSION = "posix-rename@openssh.com"
local function replace_by_rename(transfer)
	--: is(transfer, SftpTransfer)
	--: returns()
	local session, old_path, new_path = transfer.session, transfer.arguments.oldpath, transfer.arguments.newpath
	if type(old_path) ~= "string" or type(new_path) ~= "string" then return end
	if not session.has_extension(POSIX_RENAME_EXTENSION) then return transfer.finish({ discriminator = "refused", code = "OP_UNSUPPORTED", error_message = "the server can't replace a file in one step", value = JSON_NULL }) end
	session.send_sftp_request("extended", { extended = POSIX_RENAME_EXTENSION, ["request-specific data"] = packets.encode_integer(#old_path, 4) .. old_path .. packets.encode_integer(#new_path, 4) .. new_path }, function(failure)
		transfer.finish(failure or { discriminator = "answer", value = JSON_NULL, deviations = {} })
	end)
end
local COMPOSED_OPERATIONS = { get = download_file, put = upload_file, list = list_directory, ["rename-over"] = replace_by_rename }
--: is(COMPOSED_OPERATIONS, Map(String, Function({ SftpTransfer }, {})))

-- Opens a session when it's needed, and again after it has ended. connector: Leads to an SFTP server, for example through `ssh -s HOST
-- sftp` (linux.stdio_stream), which uses the keys and settings of the user.
function M.connect(event_loop, connector, sftp_description)
	--: is(event_loop, results.EventLoop)
	--: is(connector, streams.Connector)
	--: is(sftp_description, SftpDescription)
	--: returns(services.Connection)
	local session_keeper = reconnecting_session.create_reconnecting_session(event_loop, create_session_opener(event_loop, connector, sftp_description))
	return { service_description = sftp_description.service_description, call = function(name, arguments, handlers)
		local has_ended, was_sent = false, false
		local function finish(outcome)
			--: is(outcome, services.CallOutcome)
			--: returns()
			if not has_ended then has_ended = true handlers.on_ended(outcome) end
		end
		local problems = services.check_arguments(sftp_description.service_description, name, arguments)
		if problems then event_loop.schedule(function() finish({ discriminator = "wrong", problems = problems }) end, event_loop.now_ms())
		else
			session_keeper.with_session(function(session)
				if has_ended then return end
				was_sent = true
				local composed_operation = COMPOSED_OPERATIONS[name]
				if composed_operation then return composed_operation({ session = session, arguments = arguments, hearing = handlers, finish = finish, has_ended = function() return has_ended end }) end
				session.send_sftp_request(name, arguments, function(failure, value) finish(failure or { discriminator = "answer", value = value, deviations = {} }) end)
			end, function(error_message, retry_after_ms, outcome)
				--: is(error_message, String)
				--: is(retry_after_ms, Number)
				--: is(outcome, Optional(services.CallOutcome))
				finish(outcome or { discriminator = "not now", error_message = error_message, retry_after_ms = retry_after_ms })
			end)
		end
		return { cancel = function() finish({ discriminator = "stopped", was_sent = was_sent }) end }
	end, close = function() session_keeper.close_session(function(session) session.close() end) end }
end

return M
