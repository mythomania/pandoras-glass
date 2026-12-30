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

--: Answer = Function({ List(Number), String }, { List(Number), String })
--: Prepare = Function({}, { Answer })
--: Film = { read = Function({ Number, memories.Bytes }, { Optional(Number) }), rewind = Function({}, {}) }
--: Readable = { size = Number, read = Function({ Number, memories.Bytes }, { Optional(Number) }) }
--: SharedMemoryWriter = { write = Function({ Number, memories.Bytes }, { Boolean }) }
--: ChildProcessPlatform = { memory = memories.Memory, film = Optional(Film), readable = List(Readable), shared_memory = SharedMemoryWriter, now_ms = Function({}, { Number }), share_memory = Function({}, {}), lock = Function({}, { Optional(Boolean), Optional(String) }), receive_bytes = Function({ Number }, { Optional(String) }), write_bytes = Function({ String }, { Boolean }) }

local function child(inside, prepare)
	--: is(inside, ChildProcessPlatform)
	--: is(prepare, Prepare)
	--: returns()
	local helps = false
	local worked, answer_or_why = pcall(function()
		inside.share_memory()
		local prepared = prepare()
		local is_doubly, why = inside.lock()
		if is_doubly == nil then error(why or "it can't be locked", 0) end
		helps = is_doubly
		return prepared
	end)
	if not worked then
		inside.write_bytes(message.write("e", {}, answer_or_why))
		return
	end
	local answer = answer_or_why
	inside.write_bytes(message.write("r", { helps and 1 or 0 }, ""))
	while true do
		local bytes = inside.receive_bytes(message.SIZE)
		local question = bytes and message.read(bytes)
		if not question then return end
		-- Also a number that no message can have is an error that the other side gets.
		local worked, written = pcall(function()
			local numbers, text = answer(question.numbers, question.text)
			return message.write("a", numbers, text)
		end)
		if not inside.write_bytes(worked and written or message.write("e", {}, written)) then return end
	end
end

return child
