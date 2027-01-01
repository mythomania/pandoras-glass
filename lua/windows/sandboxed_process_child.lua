-- What a locked process has inside, on Windows (sandboxed_process.child): what data/c/shut/source/shut.c does, and nothing else.
--
--   inside(sys, files) -> a sandboxed_process.child Inside; sys: { c: c.shut, memory }. files: what it may read besides the film: { size, read(at, most) -> bytes or nil }
local sandboxed_process_child = require("sandboxed_process.child")
local memories = require("bind.memory")
local message = require("sandboxed_process.message")
local shut = require("c.shut")

--: ReadableFileSource = { size = Number, read = Function({ Number, Number }, { Optional(String) }) }
--: ChildProcessLibraries = { c = shut.Library, memory = memories.Memory }

-- What is read at once becomes a string on its way (bytes).
local MAX_READ_BYTES = 2 ^ 20

local function create_child_process_platform(libraries, file_sources)
	--: is(libraries, ChildProcessLibraries)
	--: is(file_sources, List(ReadableFileSource))
	--: returns(sandboxed_process_child.ChildProcessPlatform)
	local c, memory = libraries.c, libraries.memory
	local SANDBOX_ERRORS = { [c.SHUT_NO_CONTAINER] = "it isn't in a container", [c.SHUT_HAS_NETWORK] = "its container has a right that it shouldn't have", [c.SHUT_NO_JOB] = "nothing limits its memory",
		[c.SHUT_HAS_CODE] = "it could make code", [c.SHUT_HAS_WINDOWS] = "it could use what belongs to windows", [c.SHUT_HAS_CHILDREN] = "it could start programs" }

	local function write_bytes(message_bytes)
		--: is(message_bytes, String)
		--: returns(Boolean)
		local view, sent_byte_count = memory.view(message_bytes), 0
		while sent_byte_count < #message_bytes do
			local byte_count = c.shut_say(view:view(sent_byte_count, #message_bytes - sent_byte_count))
			if not byte_count then return false end
			sent_byte_count = sent_byte_count + byte_count
		end
		return true
	end
	local readable_files = {} --: is(readable_files, List(sandboxed_process_child.ReadableFile))
	for i, file_source in ipairs(file_sources) do
		readable_files[i] = { size = file_source.size, read = function(offset, buffer)
			local bytes = file_source.read(offset, math.min(buffer:size(), MAX_READ_BYTES))
			if bytes then buffer:write_string(0, bytes) end
			return bytes and #bytes
		end }
	end
	local platform = { memory = memory, input_file = { read = function(offset, buffer) return (c.shut_film_read(offset, buffer)) end, rewind = function() c.shut_film_rewind() end },
		readable_files = readable_files, shared_memory = { write = function(offset, bytes) return c.shut_place(offset, bytes) ~= nil end }, now_ms = c.shut_now_ms, create_shared_memory = function() assert(write_bytes(message.serialize("p", {}, ""))) end,
		enter_sandbox = function()
			local missing_restriction = c.shut_lock()
			if not missing_restriction then return nil, "it can't be shut in" end
			if missing_restriction == c.SHUT_ALL then return true, nil end
			return nil, "it can't be shut in: " .. (SANDBOX_ERRORS[missing_restriction] or "Windows doesn't say why")
		end, write_bytes = write_bytes, receive_bytes = function(requested_byte_count)
			local parts, received_byte_count = {}, 0
			--: is(parts, List(String))
			while received_byte_count < requested_byte_count do
				local buffer = memory.Bytes(requested_byte_count - received_byte_count)
				local byte_count = c.shut_hear(buffer)
				if not byte_count or byte_count == 0 then return nil end
				parts[#parts + 1] = buffer:text(0, byte_count)
				received_byte_count = received_byte_count + byte_count
			end
			return table.concat(parts)
		end } --: is(platform, sandboxed_process_child.ChildProcessPlatform)
	return platform
end

return create_child_process_platform
