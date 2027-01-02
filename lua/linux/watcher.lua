-- Notifies of changes of files (inotify.7) and of the end of processes (pidfd_open.2), without polling.
local file_system = require("files.file_system")
local libc = require("c.libc")
local memories = require("bind.memory")
local processes = require("linux.processes")
local socket_event_loops = require("linux.socket_event_loop")

--: local Descriptor = libc.Descriptor
--: local FileSystemEventCallback = file_system.FileSystemEventCallback
--: WatcherDependencies = { c = libc.Library, memory = memories.Memory, socket_event_loop = socket_event_loops.SocketEventLoop }
-- watch_file(path, on_event): Calls on_event(event_name, name) for each change of the file, or of the folder and what is directly in it.
--   name: In the folder, or "" for path itself. event_name: "made", "removed", "changed" (written to), "finished" (closed after writing),
--   "named" (metadata changed), "came" and "went" (moved), "gone" (path no longer exists, no events follow) or "lost" (events were lost, so
--   read everything again). Not notified: changes in subfolders, and those that another computer makes in a network file system.
-- watch_process(process_id, on_ended): Calls on_ended once when the process has ended, also for processes of other users.
--   Both return a function that stops watching, or nil and an error message.
--: Watcher = {
--:   watch_file = Function({ String, FileSystemEventCallback }, { Optional(Function({}, {})), Optional(String) }),
--:   watch_process = Function({ Number, Function({}, {}) }, { Optional(Function({}, {})), Optional(String) }),
--:   close = Function({}, {}),
--: }
--: FileWatch = { on_event = FileSystemEventCallback }

local READ_BUFFER_BYTES = 65536
-- The time between two reads. The kernel merges equal events that follow each other unread, so a file that is written to all the time
-- causes at most 20 reads per second. The first event after a pause is delivered immediately.
local READ_INTERVAL_MS = 50
-- struct inotify_event: wd, mask, cookie and len, then the name.
local EVENT_HEADER_BYTES = 16

local M = {}

function M.create_watcher(dependencies)
	--: is(dependencies, WatcherDependencies)
	--: returns(Watcher)
	local c, socket_event_loop = dependencies.c, dependencies.socket_event_loop
	local now_ms = processes.create_process_functions(c).now_ms
	local inotify_descriptor = nil
	--: is(inotify_descriptor, Optional(Descriptor))
	local read_events = nil
	--: is(read_events, Optional(Function({}, {})))
	local function resume_reading()
		if inotify_descriptor and read_events then socket_event_loop.watch_descriptor(inotify_descriptor, read_events) end
	end
	-- By watch descriptor (wd). The kernel returns the same one for the same file, whatever its path is.
	local watches_by_number = {}
	--: is(watches_by_number, Map(Number, List(FileWatch)))
	local EVENT_NAMES = { { c.IN_CREATE, "made" }, { c.IN_DELETE, "removed" }, { c.IN_MODIFY, "changed" }, { c.IN_CLOSE_WRITE, "finished" }, { c.IN_ATTRIB, "named" },
		{ c.IN_MOVED_TO, "came" }, { c.IN_MOVED_FROM, "went" }, { c.IN_DELETE_SELF, "gone" }, { c.IN_MOVE_SELF, "went" } }
	local event_mask = 0
	for _, flag_and_name in ipairs(EVENT_NAMES) do event_mask = event_mask + flag_and_name[1] end

	local function notify(watches, event_name, name)
		--: is(watches, List(FileWatch)); is(event_name, String); is(name, String)
		--: returns()
		-- A copy, because on_event can stop watching.
		local current_watches = {}
		--: is(current_watches, List(FileWatch))
		for index, watch in ipairs(watches) do current_watches[index] = watch end
		for _, watch in ipairs(current_watches) do watch.on_event(event_name, name) end
	end

	read_events = function()
		local fd = inotify_descriptor
		if not fd then return end
		socket_event_loop.watch_descriptor(fd, nil)
		socket_event_loop.schedule(resume_reading, now_ms() + READ_INTERVAL_MS)
		local buffer = dependencies.memory.Bytes(READ_BUFFER_BYTES)
		local read_bytes = c.read(fd, buffer)
		local position = 0
		local function read_u32(offset)
			--: is(offset, Number)
			--: returns(Number)
			return buffer:get(position + offset) + buffer:get(position + offset + 1) * 2 ^ 8 + buffer:get(position + offset + 2) * 2 ^ 16 + buffer:get(position + offset + 3) * 2 ^ 24
		end
		while read_bytes and position + EVENT_HEADER_BYTES <= read_bytes do
			local watch_number, event_flags, name_bytes = read_u32(0), read_u32(4), read_u32(12)
			local name = buffer:text(position + EVENT_HEADER_BYTES, name_bytes):match("^[^%z]*") or ""
			position = position + EVENT_HEADER_BYTES + name_bytes
			local function has_flag(flag)
				--: is(flag, Number)
				--: returns(Boolean)
				return math.floor(event_flags / flag) % 2 == 1
			end
			if has_flag(c.IN_Q_OVERFLOW) then
				for _, watches in pairs(watches_by_number) do notify(watches, "lost", "") end
			end
			local watches = watches_by_number[watch_number]
			if watches then
				for _, flag_and_name in ipairs(EVENT_NAMES) do
					if has_flag(flag_and_name[1]) then notify(watches, flag_and_name[2], name) end
				end
				-- The kernel has removed the watch, because the file was deleted or its file system unmounted.
				if has_flag(c.IN_IGNORED) then watches_by_number[watch_number] = nil end
			end
		end
	end

	local function watch_file(path, on_event)
		--: is(path, String); is(on_event, FileSystemEventCallback)
		--: returns(Optional(Function({}, {})), Optional(String))
		if path:find("\0", 1, true) then return nil, "no file has a zero in its name" end
		if not inotify_descriptor then
			local new_descriptor, init_errno = c.inotify_init1(c.IN_CLOEXEC)
			if not new_descriptor then return nil, init_errno and c.strerror(init_errno) or "" end
			inotify_descriptor = new_descriptor
			resume_reading()
		end
		local fd = inotify_descriptor
		if not fd then return nil, "" end
		local watch_number, errno = c.inotify_add_watch(fd, path, event_mask)
		if not watch_number then return nil, path .. ": " .. (errno and c.strerror(errno) or "") end
		local new_watch = { on_event = on_event }
		--: is(new_watch, FileWatch)
		local watches = watches_by_number[watch_number] ?? {}
		watches[#watches + 1] = new_watch
		watches_by_number[watch_number] = watches
		return function()
			for index, watch in ipairs(watches) do
				if watch == new_watch then table.remove(watches, index) end
			end
			if #watches == 0 and watches_by_number[watch_number] == watches then
				watches_by_number[watch_number] = nil
				if inotify_descriptor == fd then c.inotify_rm_watch(fd, watch_number) end
			end
		end
	end

	local process_descriptors = {}
	--: is(process_descriptors, Set(Descriptor))
	local function close_process_descriptor(fd)
		--: is(fd, Descriptor)
		--: returns()
		if not process_descriptors[fd] then return end
		process_descriptors[fd] = nil
		socket_event_loop.watch_descriptor(fd, nil)
		c.close(fd)
	end
	local function watch_process(process_id, on_ended)
		--: is(process_id, Number); is(on_ended, Function({}, {}))
		--: returns(Optional(Function({}, {})), Optional(String))
		local fd, errno = c.syscall_SYS_pidfd_open(process_id, 0)
		if not fd then return nil, errno and c.strerror(errno) or "" end
		process_descriptors[fd] = true
		socket_event_loop.watch_descriptor(fd, function()
			close_process_descriptor(fd)
			on_ended()
		end)
		return function() close_process_descriptor(fd) end
	end

	return { watch_file = watch_file, watch_process = watch_process, close = function()
		local fd = inotify_descriptor
		if fd then
			socket_event_loop.schedule(resume_reading, nil)
			socket_event_loop.watch_descriptor(fd, nil)
			c.close(fd)
		end
		inotify_descriptor, watches_by_number = nil, {}
		for process_descriptor in pairs(process_descriptors) do close_process_descriptor(process_descriptor) end
	end }
end

return M
