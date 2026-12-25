-- The inside of a locked process: gets what it may use, locks itself, and then
-- answers one question after the other until the program that started it is
-- gone. start.lua runs this, and locked.process is the other side.
--
--   child(opts, prepare): returns when there is nothing more to answer. opts:
--     c, memory, architecture: as in linux.lua
--     parent: the id of the process that started this one
--     limits: of locked.lock
--   prepare(place) -> answer: does everything that needs more than a locked
--     process may do, such as making callbacks, and reads nothing of the film
--     yet, which is descriptor 0. place: a file in memory, which the other side
--     reads
--   answer(numbers, text) -> numbers, text, both as in locked.message, or raises
--     an error, whose text the other side gets
local libc = require("c.libc")
local lock = require("locked.lock")
local memories = require("bind.memory")
local message = require("locked.message")
local sockets = require("linux.sockets")

--: Answer = Function({ List(Number), String }, { List(Number), String })
--: Prepare = Function({ libc.Descriptor }, { Answer })
--: Options = { c = libc.Library, memory = memories.Memory, architecture = String, parent = Number, limits = lock.Limits }

local function child(opts, prepare)
	--: is(opts, Options)
	--: is(prepare, Prepare)
	local c, memory = opts.c, opts.memory

	-- If the other side ends, so does this, whatever it does then.
	assert((c.prctl_PR_SET_PDEATHSIG(c.SIGKILL)), "cannot end with the program")
	if c.getppid() ~= opts.parent then return end

	-- Where locked.process put the socket.
	local fd = assert((c.dup(3)), "there is no socket")
	local socket = sockets(c, memory, function() end).socket(fd)

	-- Both only with what a locked process may call. Return false or nil when the
	-- other side is gone.
	local function say(written)
		--: is(written, String)
		local bytes, sent = memory.view(written), 0
		while sent < message.SIZE do
			local n, reason = c.write(fd, bytes:view(sent, message.SIZE - sent))
			if not n and reason ~= c.EINTR then return false end
			sent = sent + (n or 0)
		end
		return true
	end
	local function hear()
		local parts, got = {}, 0
		while got < message.SIZE do
			local room = memory.Bytes(message.SIZE - got)
			local n, reason = c.read(fd, room)
			if n == 0 or not n and reason ~= c.EINTR then return nil end
			if n then
				parts[#parts + 1] = room:text(0, n)
				got = got + n
			end
		end
		return message.read(table.concat(parts))
	end

	local helps = false
	local answer, trouble = attempt(function()
		local place = assert((c.memfd_create("locked", c.MFD_CLOEXEC)), "cannot create shared memory")
		assert(socket:send(message.write("p", {}, ""), { place }))
		local prepared = prepare(place)
		local by_landlock, why = lock(c, opts.architecture, opts.limits)
		if by_landlock == nil then error(why, 0) end
		helps = by_landlock
		return prepared
	end)
	if not answer then
		say(message.write("e", {}, trouble or "it can't start"))
		return
	end
	say(message.write("r", { helps and 1 or 0 }, ""))
	while true do
		local question = hear()
		if not question then return end
		-- Also a number that no message can have is an error that the other side gets.
		local written, why = attempt(function()
			local numbers, text = answer(question.numbers, question.text)
			return message.write("a", numbers, text)
		end)
		if not say(written or message.write("e", {}, why or "")) then return end
	end
end

return child
