-- Starts the processes of sandboxed_process.process, on Linux: LuaJIT anew, which gives up its rights by itself (linux.sandboxed_process_child).
--
--   locked({ c, memory, architecture, root, socket, read_file, now_ms }) -> a sandboxed_process.process StartOther; as linux.system has them; socket: linux.sockets
local libc = require("c.libc")
local memories = require("bind.memory")
local opened = require("linux.file_descriptors")
local processes = require("sandboxed_process.process")
local programs = require("linux.luajit_processes")
local sockets = require("linux.sockets")

-- What times in /proc/<pid>/stat are counted in: 100 a second for every program (USER_HZ in include/asm-generic/param.h).
local TICK_MS = 10

--: Options = { c = libc.Library, memory = memories.Memory, architecture = String, root = String, socket = sockets.SocketEventLoop, read_file = Function({ String }, { Optional(String) }), now_ms = Function({}, { Number }) }

return function(opts)
	--: is(opts, Options)
	local c = opts.c
	local program = programs({ c = c, memory = opts.memory, architecture = opts.architecture, root = opts.root, socket = opts.socket, now_ms = opts.now_ms })

	local function start(work)
		--: is(work, processes.SandboxedProcessOptions)
		local ours, theirs, reason = c.socketpair(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0)
		if not ours or not theirs then return nil, "cannot make sockets: " .. (reason and c.strerror(reason) or "") end
		local own = ours
		local arguments = { opts.root .. "/lua/sandboxed_process/child_start.lua", opts.root, work.module_folder_path, work.module_name,
			("%d"):format(c.getpid()), ("%d"):format(work.limits.max_memory_bytes), ("%d"):format(work.limits.max_shared_memory_bytes), work.limits.allows_jit and "1" or "0", ("%d"):format(#work.readable_file_paths) }
		for _, path in ipairs(work.readable_file_paths) do arguments[#arguments + 1] = path end
		for _, library in ipairs(work.libraries) do arguments[#arguments + 1] = library end
		-- The film is its descriptor 0, where FFmpeg looks for it (fd_open in libavformat/file.c).
		local pid, why = program.start(arguments, work.input_file and opened.descriptor_of(work.input_file), theirs)
		c.close(theirs)
		if not pid then
			c.close(own)
			return nil, why
		end
		local id, conn = pid, opts.socket.socket_from_descriptor(own)
		local place, came = nil, {} --: is(place, Optional(libc.Descriptor)); is(came, List(libc.Descriptor))
		local function drop()
			for _, fd in ipairs(came) do c.close(fd) end
			came = {}
		end

		local other = { set_readable_handler = function(handler) opts.socket.watch_descriptor(own, handler) end, read = function(max)
			local got = conn:receive(max, 0)
			if not got then return nil end
			for _, fd in ipairs(got.received_descriptors) do came[#came + 1] = fd end
			return got.data
		end, write = function(bytes) conn:send(bytes) end, accept_message_attachments = function(kind)
			if kind == "p" and not place and #came == 1 then
				place = table.remove(came)
				return true
			end
			local is_right = kind ~= "p" and #came == 0 and (kind ~= "r" or place ~= nil)
			drop()
			return is_right
		end, get_progress = function()
			local stat = opts.read_file("/proc/" .. id .. "/stat")
			-- Its name can have spaces and parentheses. Then utime and stime are the 12th and 13th (proc_pid_stat.5).
			local rest = stat and stat:match("^.*%) (.*)$")
			local user, system = (rest or ""):match("^" .. ("%S+ "):rep(11) .. "(%d+) (%d+)")
			local io = opts.read_file("/proc/" .. id .. "/io")
			local calculated = user and system and (tonumber(user) or 0) + (tonumber(system) or 0)
			return calculated and calculated * TICK_MS or nil, tonumber((io or ""):match("rchar: (%d+)") or 0) or 0
		end, read_shared_memory = function(at, into)
			local got, there = 0, place
			while there and got < into:size() do
				local n, trouble = c.pread(there, into:subarray(got, into:size() - got), at + got)
				if n == 0 or not n and trouble ~= c.EINTR then return false end
				got = got + (n or 0)
			end
			return there ~= nil
		end, terminate_after = function(most_ms, told)
			if not most_ms then c.kill(id, c.SIGKILL) end
			program.reap(id, most_ms and opts.now_ms() + most_ms or nil, told)
		end, close = function()
			conn:close()
			drop()
			if place then c.close(place) end
			place = nil
		end } --: is(other, processes.ProcessHandle)
		return other, nil
	end
	--: is(start, processes.StartProcess)
	return start
end
