-- Hears of files that change and of processes that end, without asking again and again.
--
--   watching(opts) -> the functions below; opts: { c, memory, socket }, as linux.system has them
--   file(path, heard) -> stop, or nil and why. heard(what, name) for each change of a file, or of what is directly in a directory; name: in it, or "" for itself. what:
--     "made", "removed", "changed" (written to), "finished" (closed after writing), "named" (rights, owner, times), "came", "went" (renamed, to here or away), "gone" (it isn't there
--     any more, and nothing follows), "lost" (too much happened at once: look yourself). Directories in it aren't watched. Changes that another computer makes in
--     a network's file system aren't told by the kernel
--   process(pid, ended) -> stop, or nil and why: ended() once that process has ended, whoever's it is
--   close()
local libc = require("c.libc")
local memories = require("bind.memory")
local on_disk = require("files.file_system")
local processes = require("linux.processes")
local sockets = require("linux.sockets")

--: local Descriptor = libc.Descriptor
--: local Heard = on_disk.FileSystemEventCallback
--: Watch = { heard = Heard }
--: Options = { c = libc.Library, memory = memories.Memory, socket = sockets.SocketEventLoop }

local ROOM = 65536
-- After changes were read, the next ones are read no sooner than this. The kernel makes one of equal ones that follow each other unread, so a file that is written to all the time costs
-- 20 readings a second, not one for each write; the first change after a quiet time is still told at once.
local REST_MS = 50
-- struct inotify_event: wd, mask, cookie, len, name
local HEAD = 16

return function(opts)
	--: is(opts, Options)
	local c = opts.c
	local M = {}
	local now_ms = processes.create_process_functions(c).now_ms
	local fd = nil
	--: is(fd, Optional(Descriptor))
	local receive = nil
	--: is(receive, Optional(Function({}, {})))
	local function listen()
		if fd and receive then opts.socket.watch_descriptor(fd, receive) end
	end
	-- The kernel gives the same number for the same file, by whatever path.
	local watches = {}
	--: is(watches, Map(Number, List(Watch)))
	local NAMES = { { c.IN_CREATE, "made" }, { c.IN_DELETE, "removed" }, { c.IN_MODIFY, "changed" }, { c.IN_CLOSE_WRITE, "finished" }, { c.IN_ATTRIB, "named" },
		{ c.IN_MOVED_TO, "came" }, { c.IN_MOVED_FROM, "went" }, { c.IN_DELETE_SELF, "gone" }, { c.IN_MOVE_SELF, "went" } }
	local mask = 0
	for _, one in ipairs(NAMES) do mask = mask + one[1] end

	local function tell(list, what, name)
		--: is(list, List(Watch)); is(what, String); is(name, String)
		--: returns()
		local all = {}
		--: is(all, List(Watch))
		for index, one in ipairs(list) do all[index] = one end
		for _, one in ipairs(all) do one.heard(what, name) end
	end

	receive = function()
		local own = fd
		if not own then return end
		opts.socket.watch_descriptor(own, nil)
		opts.socket.schedule(listen, now_ms() + REST_MS)
		local room = opts.memory.Bytes(ROOM)
		local count = c.read(own, room)
		local at = 0
		local function whole(from)
			--: is(from, Number)
			--: returns(Number)
			return room:get(at + from) + room:get(at + from + 1) * 2 ^ 8 + room:get(at + from + 2) * 2 ^ 16 + room:get(at + from + 3) * 2 ^ 24
		end
		while count and at + HEAD <= count do
			local number, bits, length = whole(0), whole(4), whole(12)
			local name = room:text(at + HEAD, length):match("^[^%z]*") or ""
			at = at + HEAD + length
			local function has(flag)
				--: is(flag, Number)
				--: returns(Boolean)
				return math.floor(bits / flag) % 2 == 1
			end
			if has(c.IN_Q_OVERFLOW) then
				for _, list in pairs(watches) do tell(list, "lost", "") end
			end
			local list = watches[number]
			if list then
				for _, one in ipairs(NAMES) do
					if has(one[1]) then tell(list, one[2], name) end
				end
				-- The kernel has given it up: the file is gone, or its file system.
				if has(c.IN_IGNORED) then watches[number] = nil end
			end
		end
	end

	function M.file(path, heard)
		--: is(path, String); is(heard, Heard)
		--: returns(Optional(Function({}, {})), Optional(String))
		if path:find("\0", 1, true) then return nil, "no file has a zero in its name" end
		if not fd then
			local new, reason = c.inotify_init1(c.IN_CLOEXEC)
			if not new then return nil, reason and c.strerror(reason) or "" end
			fd = new
			listen()
		end
		local own = fd
		if not own then return nil, "" end
		local number, reason = c.inotify_add_watch(own, path, mask)
		if not number then return nil, path .. ": " .. (reason and c.strerror(reason) or "") end
		local watch = { heard = heard }
		--: is(watch, Watch)
		local list = watches[number] ?? {}
		list[#list + 1] = watch
		watches[number] = list
		return function()
			for index, one in ipairs(list) do
				if one == watch then table.remove(list, index) end
			end
			if #list == 0 and watches[number] == list then
				watches[number] = nil
				if fd == own then c.inotify_rm_watch(own, number) end
			end
		end
	end

	local ends = {}
	--: is(ends, Map(Descriptor, Boolean))
	local function let_go(own)
		--: is(own, Descriptor)
		--: returns()
		if not ends[own] then return end
		ends[own] = nil
		opts.socket.watch_descriptor(own, nil)
		c.close(own)
	end
	function M.process(pid, ended)
		--: is(pid, Number); is(ended, Function({}, {}))
		--: returns(Optional(Function({}, {})), Optional(String))
		local own, reason = c.syscall_SYS_pidfd_open(pid, 0)
		if not own then return nil, reason and c.strerror(reason) or "" end
		ends[own] = true
		opts.socket.watch_descriptor(own, function()
			let_go(own)
			ended()
		end)
		return function() let_go(own) end
	end

	function M.close()
		local own = fd
		if own then
			opts.socket.schedule(listen, nil)
			opts.socket.watch_descriptor(own, nil)
			c.close(own)
		end
		fd, watches = nil, {}
		for one in pairs(ends) do let_go(one) end
	end

	return M
end
