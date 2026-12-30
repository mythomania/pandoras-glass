-- The inside of a locked process: gets what it may use, locks itself, and then
-- answers one question after the other until the program that started it is
-- gone. child_start.lua runs this, and sandboxed_process.process is the other side.
--
--   child(inside, prepare): returns when there is nothing more to answer. inside: an Inside, of linux.sandboxed_process_child or windows.sandboxed_process_child
--   prepare() -> answer: does everything that needs more than a locked
--     process may do, such as making callbacks, and reads nothing of the film
--     yet
--   answer(numbers, text) -> numbers, text, both as in sandboxed_process.message, or raises
--     an error, whose text the other side gets
--   ChildProcessPlatform: share_memory(): before anything else. lock() -> whether all helps that the newest systems have, or nil and why it isn't locked. receive_bytes(count) -> so many bytes, or nil once the other
--     side is gone. write_bytes(bytes) -> whether it's still there. film, readable, shared_memory, now_ms: what a module of sandboxed_process.process gets, with memory and libraries:
--   System: film: the file, or nil: read(at, room) -> how many bytes, 0 at its end, or nil; rewind(): FFmpeg, which reads it by itself, begins at the first byte again
--     readable: for each file of a Work's `readable`: its size, 0 if it can't be read, and read(at, room), as the film has it
--     shared_memory: write(at, bytes) -> whether they are now where the other side can read them
local memories = require("bind.memory")
local message = require("sandboxed_process.message")

--: RequestHandler = Function({ List(Number), String }, { List(Number), String })
--: PrepareRequestHandler = Function({}, { RequestHandler })
--: InputFile = { read = Function({ Number, memories.Bytes }, { Optional(Number) }), rewind = Function({}, {}) }
--: ReadableFile = { size = Number, read = Function({ Number, memories.Bytes }, { Optional(Number) }) }
--: SharedMemoryWriter = { write = Function({ Number, memories.Bytes }, { Boolean }) }
--: ChildProcessPlatform = { memory = memories.Memory, input_file = Optional(InputFile), readable_files = List(ReadableFile), shared_memory = SharedMemoryWriter, now_ms = Function({}, { Number }), create_shared_memory = Function({}, {}), enter_sandbox = Function({}, { Optional(Boolean), Optional(String) }), receive_bytes = Function({ Number }, { Optional(String) }), write_bytes = Function({ String }, { Boolean }) }

local function run_child(platform, prepare)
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
		-- Also a number that no message can have is an error that the other side gets.
		local is_handled, response_or_error = pcall(function()
			local numbers, text = handle_request(request.numbers, request.text)
			return message.serialize("a", numbers, text)
		end)
		if not platform.write_bytes(is_handled and response_or_error or message.serialize("e", {}, response_or_error)) then return end
	end
end

return run_child
