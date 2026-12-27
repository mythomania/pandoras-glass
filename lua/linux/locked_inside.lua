-- What a locked process has inside, on Linux (locked.child): the socket as descriptor 3, the film as 0, and a file in memory that it makes for the other side.
--
--   inside(sys, parent, limits, paths) -> a locked.child Inside, or nil if whoever started it is gone. sys: { c, memory, architecture }, as linux.lua has them; parent: the id of its process;
--     paths: of the files that it may read, which stay open
local child = require("locked.child")
local libc = require("c.libc")
local lock = require("linux.lock")
local memories = require("bind.memory")
local message = require("locked.message")
local processes = require("locked.process")
local sockets = require("linux.sockets")

--: System = { c = libc.Library, memory = memories.Memory, architecture = String }

local function inside(sys, parent, limits, paths)
	--: is(sys, System)
	--: is(parent, Number)
	--: is(limits, processes.Limits)
	--: is(paths, List(String))
	local c, memory = sys.c, sys.memory

	-- If the other side ends, so does this, whatever it does then.
	assert((c.prctl_PR_SET_PDEATHSIG(c.SIGKILL)), "cannot end with the program")
	if c.getppid() ~= parent then return nil end

	local fd = assert((c.dup(3)), "there is no socket")
	local socket = sockets(c, memory, function() end).socket(fd)
	local place = assert((c.memfd_create("locked", c.MFD_CLOEXEC)), "cannot create shared memory")
	-- FFmpeg's own copies have the same place in the file.
	local film_file = assert((c.dup(0)), "there is no film")
	-- With the first use, lua/bind looks what it is, which a locked process can't.
	c.lseek(film_file, 0, c.SEEK_SET)
	local time = c.new.timespec(1)

	-- All of these only with what a locked process may call.
	local function read_from(file, at, room)
		--: is(file, libc.Descriptor)
		--: is(at, Number)
		--: is(room, memories.Bytes)
		while true do
			local got, reason = c.pread(file, room, at)
			if got then return got end
			if reason ~= c.EINTR then return nil end
		end
	end
	--: is_function(read_from, { libc.Descriptor, Number, memories.Bytes }, { Optional(Number) })
	local readable = {} --: is(readable, List(child.Readable))
	for i, path in ipairs(paths) do
		local file = c.open(path, c.O_RDONLY + c.O_CLOEXEC)
		readable[i] = { size = file and c.lseek(file, 0, c.SEEK_END) or 0, read = function(at, room) return file and read_from(file, at, room) or nil end }
	end
	local function write(at, bytes)
		--: is(at, Number)
		--: is(bytes, memories.Bytes)
		local sent = 0
		while sent < bytes:size() do
			local n, reason = c.pwrite(place, bytes:part(sent, bytes:size() - sent), at + sent)
			if not n and reason ~= c.EINTR then return false end
			sent = sent + (n or 0)
		end
		return true
	end
	--: is_function(write, { Number, memories.Bytes }, { Boolean })

	return { memory = memory, film = { read = function(at, room) return read_from(film_file, at, room) end, rewind = function() c.lseek(film_file, 0, c.SEEK_SET) end }, readable = readable, place = { write = write }, now_ms = function()
		c.clock_gettime(c.CLOCK_MONOTONIC, time)
		return time:get_tv_sec(0) * 1000 + time:get_tv_nsec(0) / 1e6
	end, begin = function()
		assert(socket:send(message.write("p", {}, ""), { place }))
	end, lock = function() return lock(c, sys.architecture, limits) end, say = function(written)
		local bytes, sent = memory.view(written), 0
		while sent < #written do
			local n, reason = c.write(fd, bytes:view(sent, #written - sent))
			if not n and reason ~= c.EINTR then return false end
			sent = sent + (n or 0)
		end
		return true
	end, hear = function(count)
		local parts, got = {}, 0
		--: is(parts, List(String))
		while got < count do
			local room = memory.Bytes(count - got)
			local n, reason = c.read(fd, room)
			if n == 0 or not n and reason ~= c.EINTR then return nil end
			if n then
				parts[#parts + 1] = room:text(0, n)
				got = got + n
			end
		end
		return table.concat(parts)
	end }
end
--: is_function(inside, { System, Number, processes.Limits, List(String) }, { Optional(child.Inside) })

return inside
