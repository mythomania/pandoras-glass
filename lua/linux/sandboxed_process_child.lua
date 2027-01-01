-- What a locked process has inside, on Linux (sandboxed_process.child): the socket as descriptor 3, the film as 0, and a file in memory that it makes for the other side.
--
--   inside(sys, parent, limits, paths) -> a sandboxed_process.child Inside, or nil if whoever started it is gone. sys: { c, memory, architecture }, as linux.lua has them; parent: the id of its process;
--     paths: of the files that it may read, which stay open
local child = require("sandboxed_process.child")
local libc = require("c.libc")
local lock = require("linux.seccomp_filter")
local memories = require("bind.memory")
local message = require("sandboxed_process.message")
local processes = require("sandboxed_process.process")
local sockets = require("linux.sockets")

--: System = { c = libc.Library, memory = memories.Memory, architecture = String }

local function inside(sys, parent, limits, paths)
	--: is(sys, System)
	--: is(parent, Number)
	--: is(limits, processes.SandboxLimits)
	--: is(paths, List(String))
	--: returns(Optional(child.ChildProcessPlatform))
	local c, memory = sys.c, sys.memory

	-- If the other side ends, so does this, whatever it does then.
	assert((c.prctl_PR_SET_PDEATHSIG(c.SIGKILL)), "cannot end with the program")
	if c.getppid() ~= parent then return nil end

	local fd = assert((c.dup(3)), "there is no socket")
	local socket = sockets.create_socket_event_loop(c, memory, function() end).socket_from_descriptor(fd)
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
		--: returns(Optional(Number))
		while true do
			local got, reason = c.pread(file, room, at)
			if got then return got end
			if reason ~= c.EINTR then return nil end
		end
	end
	local readable = {} --: is(readable, List(child.ReadableFile))
	for i, path in ipairs(paths) do
		local file = c.open(path, c.O_RDONLY + c.O_CLOEXEC)
		readable[i] = { size = file and c.lseek(file, 0, c.SEEK_END) or 0, read = function(at, room) return file and read_from(file, at, room) or nil end }
	end
	local function write(at, bytes)
		--: is(at, Number)
		--: is(bytes, memories.Bytes)
		--: returns(Boolean)
		local sent = 0
		while sent < bytes:size() do
			local n, reason = c.pwrite(place, bytes:subarray(sent, bytes:size() - sent), at + sent)
			if not n and reason ~= c.EINTR then return false end
			sent = sent + (n or 0)
		end
		return true
	end

	return { memory = memory, input_file = { read = function(at, room) return read_from(film_file, at, room) end, rewind = function() c.lseek(film_file, 0, c.SEEK_SET) end }, readable_files = readable, shared_memory = { write = write }, now_ms = function()
		c.clock_gettime(c.CLOCK_MONOTONIC, time)
		return time:get_tv_sec(0) * 1000 + time:get_tv_nsec(0) / 1e6
	end, create_shared_memory = function()
		local is_sent, why = socket:send(message.serialize("p", {}, ""), { place })
		if not is_sent then error(why or "", 0) end
	end, enter_sandbox = function() return lock(c, sys.architecture, limits) end, write_bytes = function(written)
		local bytes, sent = memory.view(written), 0
		while sent < #written do
			local n, reason = c.write(fd, bytes:view(sent, #written - sent))
			if not n and reason ~= c.EINTR then return false end
			sent = sent + (n or 0)
		end
		return true
	end, receive_bytes = function(count)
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

return inside
