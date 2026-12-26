-- What the process that has the graphics card runs: LuaJIT for the machine's
-- own C library, started by linux.card with the socket to the program as
-- descriptor 3:
--
--   start.lua ROOT PARENT
--
-- The first message (apart.values) says which driver it loads and what it may
-- do. Then each "order" comes with one or two descriptors: a file in memory
-- with an order (gpu.orders), and one that the pixels it asks for are written
-- to. "done" with its number is the answer. Whatever goes wrong ends the
-- process: the program draws by itself then, and may start another.
local root, parent = ...
local ffi = require("ffi")

dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/").install()
ffi.cdef([[
int card_prctl(int, unsigned long, ...) __asm__("prctl"); int card_parent(void) __asm__("getppid");
int card_setenv(const char *, const char *, int) __asm__("setenv"); int card_close(int) __asm__("close");
ssize_t card_send(int, const void *, size_t, int) __asm__("send");
int64_t card_seek(int, int64_t, int) __asm__("lseek64");
ssize_t card_pread(int, void *, size_t, int64_t) __asm__("pread64");
ssize_t card_pwrite(int, const void *, size_t, int64_t) __asm__("pwrite64");
typedef struct { void *base; size_t size; } CardPart;
typedef struct { void *name; uint32_t name_size; CardPart *parts; size_t part_count; void *control; size_t control_size; int flags; } CardMessage;
typedef struct { size_t size; int level, type; int fds[]; } CardControl;
ssize_t card_receive(int, CardMessage *, int) __asm__("recvmsg");
]])
local C = ffi.C
-- PR_SET_PDEATHSIG, SIGKILL: it ends with the program, whatever it does then.
C.card_prctl(1, 9)
if C.card_parent() ~= tonumber(parent) then return end

local SOCKET, EINTR, NO_SIGNAL, CLOSE_ON_EXEC = 3, 4, 0x4000, 0x40000000
-- An order that takes longer has hung the card.
local LONGEST_MS = 4000

local values = require("apart.values")

local function say(word, id, text)
	local bytes = values.write({ word = word, id = id, name = text or "", values = {} })
	local sent = 0
	while sent < #bytes do
		local n = tonumber(C.card_send(SOCKET, ffi.cast("const char *", bytes) + sent, #bytes - sent, NO_SIGNAL))
		if n < 0 and ffi.errno() ~= EINTR then os.exit(0, true) end
		sent = sent + math.max(n, 0)
	end
end

local ROOM, CONTROL = 65536, 1024
local room, control = ffi.new("char[?]", ROOM), ffi.new("uint64_t[?]", CONTROL / 8)
local read, heard, fds = values.reader(), {}, {}

-- The next message; ends the process when the program is gone.
local function hear()
	while #heard == 0 do
		local part = ffi.new("CardPart[1]", { { room, ROOM } })
		local message = ffi.new("CardMessage[1]")
		message[0].parts, message[0].part_count, message[0].control, message[0].control_size = part, 1, control, CONTROL
		local n = tonumber(C.card_receive(SOCKET, message, CLOSE_ON_EXEC))
		if n == 0 or n < 0 and ffi.errno() ~= EINTR then os.exit(0, true) end
		if n > 0 then
			if message[0].control_size >= 16 then
				-- All that the program sends with a message is one SCM_RIGHTS.
				local first = ffi.cast("CardControl *", control)
				for index = 0, (tonumber(first.size) - 16) / 4 - 1 do fds[#fds + 1] = first.fds[index] end
			end
			for _, one in ipairs(assert(read(ffi.string(room, n)))) do heard[#heard + 1] = one end
		end
	end
	return table.remove(heard, 1)
end

local function texts(value)
	local list = {}
	for index, one in ipairs(value.items) do list[index] = one end
	return list
end

local function contents(path)
	local file = assert(io.open(path, "rb"))
	local text = file:read("*a")
	file:close()
	return text
end

-- Says why it can't.
local function open(settings)
	for name, value in pairs(settings.environment.fields) do C.card_setenv(name, value, 1) end
	local limits = settings.limits.fields
	local shaders = { vertex = contents(root .. "/data/shaders/quad.vert.spv"), fragment = contents(root .. "/data/shaders/item.frag.spv") }
	dofile(root .. "/lua/apart/lock.lua")(ffi, { read = texts(limits.read), write = texts(limits.write), sockets = {}, libraries = texts(limits.libraries), calls = texts(limits.calls),
		domains = {}, landlock = limits.landlock.fields, architecture = limits.architecture, socket = limits.socket, has_network = false, may_be_open = true })
	local vk, memory = dofile(root .. "/lua/card.lua")(root, settings.driver)
	local gpu = require("gpu.card")(vk, memory, shaders)
	for index, one in ipairs(assert(gpu.list())) do
		-- VK_PHYSICAL_DEVICE_TYPE_CPU: a driver that calculates on the processor.
		if (one.kind == 4) == settings.is_software then return assert(gpu.open(index)), memory, one.name end
	end
	error("this driver has no such card", 0)
end

local ok, card, memory, name = pcall(open, hear().values[1].fields)
if not ok then return say("cannot", 0, tostring(card)) end
local orders, there = require("gpu.orders"), { pictures = {}, records = {} }
say("ready", 0, name)

local function each(f, fd, bytes, size, at)
	local count = 0
	while count < size do
		local n = tonumber(f(fd, bytes + count, size - count, at + count))
		if n == 0 or n < 0 and ffi.errno() ~= EINTR then error("cannot reach the program's memory") end
		count = count + math.max(n, 0)
	end
end

while true do
	local message = hear()
	local from, into = table.remove(fds, 1), message.values[1] and table.remove(fds, 1)
	local size = tonumber(C.card_seek(from, 0, 2))
	local bytes = memory.Bytes(size)
	each(C.card_pread, from, ffi.cast("char *", bytes.p), size, 0)
	C.card_close(from)
	local done, ticket, answers = pcall(orders.run, card, memory, bytes, there)
	if not done or not ticket then return say("cannot", 0, tostring(done and answers or ticket)) end
	if ticket:wait(LONGEST_MS) ~= "done" then return say("cannot", 0, "the card is gone, or hangs") end
	for _, answer in ipairs(answers) do
		each(C.card_pwrite, into, ffi.cast("const char *", answer.room:bytes().p), answer.size, answer.at)
		card:give_back(answer.room)
	end
	if into then C.card_close(into) end
	say("done", message.id)
end
