-- The main loop of a sandboxed process: prepares the request handler, enters the sandbox, and answers requests until the parent process
-- closes the connection. child_start.lua runs it. sandboxed_process.process is the parent's side.
local binding = require("bind.core")
local memories = require("bind.memory")
local message = require("sandboxed_process.message")

-- Handles one request. The parameters and results are the numbers and text of sandboxed_process.message. The parent receives the text of an
-- error that it raises.
--: RequestHandler = Function({ List(Number), String }, { List(Number), String })
-- Does everything that the sandbox doesn't allow, such as creating callbacks. It must not read the input file yet.
--: PrepareRequestHandler = Function({}, { RequestHandler })
-- read(offset, destination): Returns the number of bytes read, 0 at the end of the file, or nil if it failed.
-- rewind(): Moves the file position to the start, for FFmpeg, which reads the file itself.
local InputFile = {} --: is_interface(InputFile)
function InputFile.read(byte_offset, destination)
	--: is(byte_offset, Number); is(destination, memories.Bytes)
	--: returns(Optional(Number))
end
function InputFile.rewind()
	--: returns()
end
-- One of the parent's readable_file_paths. size: 0 if the file can't be read. read: As for InputFile.
local ReadableFile = {} --: is_interface(ReadableFile)
ReadableFile.size = {} --: is_interface_field(ReadableFile.size, Number)
function ReadableFile.read(byte_offset, destination)
	--: is(byte_offset, Number); is(destination, memories.Bytes)
	--: returns(Optional(Number))
end
-- write(offset, bytes): Returns whether the bytes are now where the parent can read them.
local SharedMemoryWriter = {} --: is_interface(SharedMemoryWriter)
function SharedMemoryWriter.write(byte_offset, written_bytes)
	--: is(byte_offset, Number); is(written_bytes, memories.Bytes)
	--: returns(Boolean)
end
-- What linux.lua and windows.lua return for only_c. libraries: Those that were asked for, by name. architecture: nil on Windows.
--: OpenedLibraries = { c = binding.Callable, memory = memories.Memory, architecture = Optional(String), libraries = Map(String, binding.Callable) }
-- What the module that runs in the process receives. It says so with is(platform, ModulePlatform(Libraries)), so that what it uses is compared with what it's handed.
-- write_bytes: As in ChildProcessPlatform. Only for tests of what the parent does with a process that misbehaves. libraries: Those that the parent named, by name.
--: function ModulePlatform(L) return { memory = memories.Memory, input_file = Optional(InputFile), readable_files = List(ReadableFile), shared_memory = SharedMemoryWriter, now_ms = Function({}, { Number }), write_bytes = Function({ String }, { Boolean }), libraries = L } end
-- Implemented by linux.sandboxed_process_child and windows.sandboxed_process_child.
-- create_shared_memory(): Has to be called first.
-- enter_sandbox(): Returns whether all restrictions of the newest systems are active, or nil and the error if the process isn't sandboxed.
-- receive_bytes(byte_count): Returns exactly this many bytes, or nil if the parent has closed the connection.
-- write_bytes(bytes): Returns false if the parent has closed the connection.
local ChildProcessPlatform = {} --: is_interface(ChildProcessPlatform)
ChildProcessPlatform.memory = {} --: is_interface_field(ChildProcessPlatform.memory, memories.Memory)
ChildProcessPlatform.input_file = {} --: is_interface_field(ChildProcessPlatform.input_file, Optional(InputFile))
ChildProcessPlatform.readable_files = {} --: is_interface_field(ChildProcessPlatform.readable_files, List(ReadableFile))
ChildProcessPlatform.shared_memory = {} --: is_interface_field(ChildProcessPlatform.shared_memory, SharedMemoryWriter)
function ChildProcessPlatform.now_ms()
	--: returns(Number)
end
function ChildProcessPlatform.create_shared_memory()
	--: returns()
end
function ChildProcessPlatform.enter_sandbox()
	--: returns(Optional(Boolean), Optional(String))
end
function ChildProcessPlatform.receive_bytes(byte_count)
	--: is(byte_count, Number)
	--: returns(Optional(String))
end
function ChildProcessPlatform.write_bytes(written_bytes)
	--: is(written_bytes, String)
	--: returns(Boolean)
end

local M = {}

function M.create_module_platform(platform, libraries)
	--: is(platform, ChildProcessPlatform); is(libraries, L)
	--: returns(ModulePlatform(L))
	return { memory = platform.memory, input_file = platform.input_file, readable_files = platform.readable_files, shared_memory = platform.shared_memory, now_ms = platform.now_ms, write_bytes = platform.write_bytes, libraries = libraries }
end

function M.run(platform, prepare)
	--: is(platform, ChildProcessPlatform)
	--: is(prepare, PrepareRequestHandler)
	--: returns()
	local is_fully_sandboxed = false
	local is_prepared, handler_or_error = pcall(function()
		platform.create_shared_memory()
		local request_handler = prepare()
		local is_fully_enforced, error_message = platform.enter_sandbox()
		if is_fully_enforced == nil then error(error_message or "it can't be locked", 0) end
		is_fully_sandboxed = is_fully_enforced
		return request_handler
	end)
	if not is_prepared then
		platform.write_bytes(message.serialize("e", {}, handler_or_error))
		return
	end
	local handle_request = handler_or_error
	platform.write_bytes(message.serialize("r", { is_fully_sandboxed and 1 or 0 }, ""))
	while true do
		local bytes = platform.receive_bytes(message.SIZE_BYTES)
		local request = bytes and message.parse(bytes)
		if not request then return end
		-- Includes serialize, which raises an error for numbers that a message can't contain.
		local is_handled, response_or_error = pcall(function()
			local numbers, text = handle_request(request.numbers, request.text)
			return message.serialize("a", numbers, text)
		end)
		if not platform.write_bytes(is_handled and response_or_error or message.serialize("e", {}, response_or_error)) then return end
	end
end

M.InputFile = InputFile
M.ReadableFile = ReadableFile
M.SharedMemoryWriter = SharedMemoryWriter
M.ChildProcessPlatform = ChildProcessPlatform
return M
