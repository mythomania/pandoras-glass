-- Libraries of this system, each in a process of its own: whatever its description gets wrong, whatever a broken file does to it, and however long it
-- takes, the program goes on. It says "gone" then, and can be started again.
--
--   libraries(opts) -> start; opts: { c, memory, architecture, root, socket, now_ms, log }, as linux.system has them
--   limits(c, architecture, root, may, library) -> what library_process.sandbox takes, as a Value; library: a file that may be read, too, or ""
--   start(what) -> a Library, or nil and why. what: a What
--   Library:
--     call(name, values, done) -> its number, for stop. name: "Gio.File.new_for_path", a method with its object as the first value, or what the library's
--       kind offers besides (library_process/gir.lua: "(get)", "(set)", "(new)", "(watch)", "(kinds)", "(describe)" and so on). done(results, trouble)
--       runs while the program waits: one of them is nil. Never before call has returned
--     describe(name, done): what is known of a namespace, a type or a function, as Fields
--     hearer(f) -> a value: a function f(values) -> answer, that the library may call. An answer is only waited for where the library needs one
--     later_hearer(f) -> likewise, but f(values, answer) calls answer(value) when it has it, at once or later. Nothing else happens in that process until then
--     forget(hearer): it isn't called any more
--     stop(number): asks the library to stop that call. Whether it can is its own matter: done gets a trouble of the kind "stopped" then, and otherwise
--       what it would have got. close() always ends all
--     state() -> "starting", "there" or "gone", and why it's gone
--     on_change(f): f(state, why) each time that changes
--     start_again(): after it's gone. What it made before is gone for good: using it is a trouble of the kind "gone"
--     close()
--   Trouble: kind: "failed": it was tried, and the library says why; "impossible": it can't be done with this library; "missing": the library or a part
--     of it isn't installed; "wrong": what was asked makes no sense; "stopped"; "gone": the process ended, and nobody knows how much it had done;
--     "broken": a mistake in our own code there
--
-- What a library made (a Thing) stays there until nothing here has it any more.
local libc = require("c.libc")
local linux_files = require("linux.files")
local loaders = require("library_process.loaders")
local memories = require("bind.memory")
local programs = require("linux.luajit_processes")
local socket_event_loops = require("linux.socket_event_loop")
local values = require("library_process.protocol")

--: local Value = values.Value
--: local Message = values.Message
-- What the library may reach besides itself and the system's libraries. paths: files and directories with all in them; sockets: their files.
--   network: any computer. events: what the kernel tells everybody of devices. environment: variables it gets
--   semaphores: those of System V, which all programs of the person share, as JACK needs them
--   may_be_open: also where the kernel can't limit files. For systems without Landlock, and never for files of strangers
--: May = { read = List(String), write = List(String), sockets = List(String), network = Boolean, events = Boolean, semaphores = Boolean, environment = Map(String, String), may_be_open = Boolean }
-- how: "gir" with a typelib, "headers" with C's headers, "archives" for libarchive (lua/library_process/archives.lua), or "alsa" (audio_io.alsa_process). name, version: as in "Vips", "8.0". path: of the typelib, or for "headers" of the library. directories: where typelibs
--   are, or headers. library: a file by which the right C library is found, or "" for the usual. more: what only one of them needs
--: LibraryDescription = { adapter_name = String, name = String, version = String, path = String, directories = List(String), library = String, permissions = May, adapter_options = Map(String, List(String)) }
--: Trouble = { discriminator = String, text = String, domain = String, code = Number }
--: Done = Function({ Optional(List(Value)), Optional(Trouble) }, {})
--: Heard = Function({ List(Value) }, { Optional(Value) })
--: HeardLater = Function({ List(Value), Function({ Value }, {}) }, {})
--: Changed = Function({ String, Optional(String) }, {})
--: LibraryStarterOptions = { c = libc.Library, memory = memories.Memory, architecture = String, root = String, socket = socket_event_loops.SocketEventLoop, now_ms = Function({}, { Number }), log = Function({ String }, {}) }
--: is_data_type(LibraryStarterOptions)

local M = {}

-- AUDIT_ARCH_*, linux/audit.h
local ARCHITECTURES = { x86_64 = 0xC000003E, aarch64 = 0xC00000B7 }
-- Where distributions have libraries, and what those read.
local OF_THE_SYSTEM = { "/nix/store", "/gnu/store", "/usr/lib", "/usr/lib64", "/usr/lib32", "/lib", "/lib64", "/usr/share", "/usr/libexec", "/etc/ld.so.cache", "/dev/null", "/dev/urandom", "/sys/devices/system/cpu" }
local ROOM = 65536
-- How long one that closed its socket has until it's told to end.
local LEAVE_MS = 500
-- What nothing here has any more is looked for after so many messages.
local SWEEP = 256

function M.no_permissions()
	local may = { read = {}, write = {}, sockets = {}, network = false, events = false, semaphores = false, environment = {}, may_be_open = false }
	--: is(may, May)
	return may
end

local Library = {}
Library.__index = Library

local function trouble(kind, text)
	--: is(kind, String); is(text, String)
	--: returns(Trouble)
	local one = { discriminator = kind, text = text, domain = "", code = 0 }
	--: is(one, Trouble)
	return one
end

local function texts(list)
	--: is(list, List(String))
	--: returns(Value)
	local items = {}
	--: is(items, List(Value))
	for index, one in ipairs(list) do items[index] = one end
	return { discriminator = "items", items = items }
end

local function numbers(list)
	--: is(list, List(Number))
	--: returns(Value)
	local items = {}
	--: is(items, List(Value))
	for index, one in ipairs(list) do items[index] = one end
	return { discriminator = "items", items = items }
end

local function fields(map)
	--: is(map, Map(String, Value))
	--: returns(Value)
	return { discriminator = "fields", fields = map }
end

-- What the kernel is told to refuse, in the numbers of this machine.
local function limits(c, architecture, root, may, library)
	--: is(c, libc.Library); is(architecture, String); is(root, String); is(may, May); is(library, String)
	--: returns(Value)
	local refused = { c.SYS_ptrace, c.SYS_process_vm_readv, c.SYS_process_vm_writev, c.SYS_process_madvise, c.SYS_kcmp, c.SYS_pidfd_getfd, c.SYS_bpf, c.SYS_perf_event_open, c.SYS_userfaultfd,
		c.SYS_io_uring_setup, c.SYS_io_uring_enter, c.SYS_io_uring_register, c.SYS_add_key, c.SYS_request_key, c.SYS_keyctl, c.SYS_mount, c.SYS_umount2, c.SYS_move_mount, c.SYS_fsopen, c.SYS_fsmount,
		c.SYS_open_tree, c.SYS_mount_setattr, c.SYS_pivot_root, c.SYS_chroot, c.SYS_setns, c.SYS_unshare, c.SYS_execve, c.SYS_execveat, c.SYS_init_module, c.SYS_finit_module, c.SYS_delete_module,
		c.SYS_kexec_load, c.SYS_kexec_file_load, c.SYS_reboot, c.SYS_swapon, c.SYS_swapoff, c.SYS_quotactl, c.SYS_acct, c.SYS_settimeofday, c.SYS_clock_settime, c.SYS_adjtimex, c.SYS_name_to_handle_at,
		c.SYS_open_by_handle_at, c.SYS_personality, c.SYS_syslog, c.SYS_shmget, c.SYS_shmat, c.SYS_msgget, c.SYS_mq_open, c.SYS_setxattr, c.SYS_prlimit64 }
	if not may.semaphores then refused[#refused + 1] = c.SYS_semget end
	local domains = {}
	--: is(domains, List(Number))
	if #may.sockets > 0 then domains[#domains + 1] = c.AF_UNIX end
	if may.network then
		domains[#domains + 1] = c.AF_INET
		domains[#domains + 1] = c.AF_INET6
	end
	if may.events then domains[#domains + 1] = c.AF_NETLINK end
	local own = { root .. "/lua" }
	-- Whoever names a file as the library lets it be read.
	if library:find("^/") then own[#own + 1] = library end
	for _, one in ipairs(OF_THE_SYSTEM) do own[#own + 1] = one end
	return fields({ read = texts(may.read), write = texts(may.write), sockets = texts(may.sockets), libraries = texts(own), calls = numbers(refused), domains = numbers(domains),
		landlock = fields({ create = c.SYS_landlock_create_ruleset, add = c.SYS_landlock_add_rule, restrict = c.SYS_landlock_restrict_self }), architecture = ARCHITECTURES[architecture] or 0,
		socket = c.SYS_socket, has_network = may.network, may_be_open = may.may_be_open })
end

M.limits = limits

-- Runs a function of the program in the middle of other work, which goes on if that fails.
local function tell(self, f)
	--: is(self, Library); is(f, Function({}, {}))
	--: returns()
	local ok, why = pcall(function()
		f()
	end)
	if not ok then self.opts.log(why) end
end

local function change(self, state, why)
	--: is(self, Library); is(state, String); is(why, Optional(String))
	--: returns()
	self.now, self.why = state, why
	for _, f in ipairs(self.changed) do tell(self, function() f(state, why) end) end
end

local function forget_all(self, why)
	--: is(self, Library); is(why, String)
	--: returns()
	local connection = self.connection
	if connection then connection:close() end
	self.connection, self.fd = nil, nil
	local calls = self.calls
	self.calls, self.out = {}, {}
	-- What it made means nothing to another process.
	self.known, self.counts = weak_map(), {}
	change(self, "gone", why)
	for _, done in pairs(calls) do tell(self, function() done(nil, trouble("gone", why)) end) end
end

local function flush(self)
	--: is(self, Library)
	local fd, connection = self.fd, self.connection
	while fd and connection and #self.out > 0 do
		local first = self.out[1] or ""
		local sent, why = connection:send_without_waiting(self.opts.memory.view(first):view(self.sent, #first - self.sent))
		if not sent then return self.opts.log(why or "") end
		if sent == 0 then break end
		self.sent = self.sent + sent
		if self.sent == #first then
			table.remove(self.out, 1)
			self.sent = 0
		end
	end
	-- What doesn't fit now goes once there's room: a library that works doesn't read.
	if fd then self.opts.socket.watch_descriptor(fd, self.on_ready, #self.out > 0 and "both" or "read") end
end

local function say(self, word, id, name, list)
	--: is(self, Library); is(word, String); is(id, Number); is(name, String); is(list, List(Value))
	--: returns()
	self.out[#self.out + 1] = values.write({ word = word, id = id, name = name, values = list })
	flush(self)
end

-- Notes each Thing that came, so that what nothing here has any more can be given up.
local function note(self, value)
	--: is(self, Library); is(value, Value)
	--: returns()
	if type(value) == "table" then
		if value.discriminator == "thing" then
			self.known[value] = value.id
			self.counts[value.id] = (self.counts[value.id] or 0) + 1
		elseif value.discriminator == "items" then
			for _, one in ipairs(value.items) do note(self, one) end
		elseif value.discriminator == "fields" then
			for _, one in pairs(value.fields) do note(self, one) end
		else
			return
		end
	end
end

local function sweep(self)
	--: is(self, Library)
	--: returns()
	local alive = {}
	--: is(alive, Set(Number))
	for _, id in pairs(self.known) do alive[id] = true end
	local gone = {}
	--: is(gone, List(Number))
	for id in pairs(self.counts) do
		if not alive[id] then gone[#gone + 1] = id end
	end
	for _, id in ipairs(gone) do
		say(self, "drop", id, "", { self.counts[id] or 0 })
		self.counts[id] = nil
	end
end

local function hear(self, message)
	--: is(self, Library); is(message, Message)
	--: returns()
	for _, value in ipairs(message.values) do note(self, value) end
	if message.word == "did" or message.word == "failed" then
		local done = self.calls[message.id]
		self.calls[message.id] = nil
		if not done then return end
		if message.word == "did" then
			tell(self, function() done(message.values, nil) end)
		else
			local text, domain, code = message.values[1], message.values[2], message.values[3]
			local one = { discriminator = message.name, text = type(text) == "string" and text or "", domain = type(domain) == "string" and domain or "", code = type(code) == "number" and code or 0 }
			--: is(one, Trouble)
			tell(self, function() done(nil, one) end)
		end
	elseif message.word == "heard" then
		local f, later = self.hearers[tonumber(message.name) or 0], self.later_hearers[tonumber(message.name) or 0]
		if later then
			local id, connection, is_answered = message.id, self.connection, false
			return tell(self, function()
				later(message.values, function(value)
					-- The process that asked can be gone.
					if is_answered or id == 0 or self.connection ~= connection or not connection then return end
					is_answered = true
					say(self, "answer", id, "", { value })
				end)
			end)
		end
		local answer = nil
		--: is(answer, Optional(Value))
		if f then tell(self, function() answer = f(message.values) end) end
		if message.id > 0 then say(self, "answer", message.id, "", { answer ?? values.NONE }) end
	elseif message.word == "ready" then
		change(self, "there", nil)
	elseif message.word == "cannot" then
		local text = message.values[1]
		self.refusal = type(text) == "string" and text or "it can't start"
	elseif message.word == "log" then
		self.opts.log(self.what.name .. ": " .. message.name)
	end
end

local function receive(self)
	--: is(self, Library)
	--: returns()
	local connection = self.connection
	if not connection then return end
	if #self.out > 0 then flush(self) end
	local got = connection:receive(ROOM, 0)
	if not got then
		-- It closed the socket, and most likely ends now, or has, which says more.
		local fd = self.fd
		if fd then self.opts.socket.watch_descriptor(fd, nil) end
		self.programs.wait_for_exit(self.pid, self.opts.now_ms() + LEAVE_MS, function(how) forget_all(self, self.refusal or how) end)
		self.pid = 0
		return
	end
	if got.data == "" then return end
	local messages, why = self.read(got.data)
	if not messages then
		self.refusal = why
		return self:close()
	end
	for _, message in ipairs(messages) do hear(self, message) end
	self.messages = self.messages + #messages
	if self.messages > SWEEP then
		self.messages = 0
		sweep(self)
	end
end

local function start(self)
	--: is(self, Library)
	--: returns(Optional(String))
	local c, what = self.opts.c, self.what
	local ours, theirs, reason = c.socketpair(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0)
	if not ours or not theirs then return "cannot make sockets: " .. (reason and c.strerror(reason) or "") end
	local pid, why = self.programs.start_luajit({ self.opts.root .. "/lua/library_process/child_start.lua", self.opts.root, ("%d"):format(c.getpid()) }, nil, theirs, self.loader)
	c.close(theirs)
	if not pid then
		c.close(ours)
		return why or ""
	end
	self.pid, self.fd, self.connection, self.read, self.refusal = pid, ours, self.opts.socket.socket_from_descriptor(ours), values.reader(), nil
	self.sent, self.messages = 0, 0
	self.on_ready = function() receive(self) end
	local environment, more = {}, {}
	--: is(environment, Map(String, Value)); is(more, Map(String, Value))
	for name, value in pairs(what.permissions.environment) do environment[name] = value end
	for name, list in pairs(what.adapter_options) do more[name] = texts(list) end
	change(self, "starting", nil)
	say(self, "start", 0, "", { fields({ how = what.adapter_name, name = what.name, version = what.version, path = what.path, directories = texts(what.directories), environment = fields(environment),
		more = fields(more), architecture = self.opts.architecture, limits = limits(c, self.opts.architecture, self.opts.root, what.permissions, what.library) }) })
	return nil
end

local function is_known(self, value)
	--: is(self, Library); is(value, Value)
	--: returns(Boolean)
	if type(value) == "table" then
		if value.discriminator == "thing" then return self.known[value] ~= nil end
		if value.discriminator == "items" then
			for _, one in ipairs(value.items) do
				if not is_known(self, one) then return false end
			end
		elseif value.discriminator == "fields" then
			for _, one in pairs(value.fields) do
				if not is_known(self, one) then return false end
			end
		else
			return true
		end
	end
	return true
end

local function ask(self, word, name, list, done)
	--: is(self, Library); is(word, String); is(name, String); is(list, List(Value)); is(done, Done)
	--: returns(Number)
	self.last = self.last + 1
	local id, bad = self.last, nil
	--: is(bad, Optional(Trouble))
	if self.now == "gone" then bad = trouble("gone", self.why or "") end
	for _, value in ipairs(list) do
		if not bad and not is_known(self, value) then bad = trouble("gone", "what is given was made by a process that is gone, or by another library") end
	end
	if bad then
		self.opts.socket.schedule(function() done(nil, bad) end, self.opts.now_ms())
		return id
	end
	self.calls[id] = done
	say(self, word, id, name, list)
	return id
end

function Library:call(name, list, done)
	--: is(name, String); is(list, List(Value)); is(done, Done)
	--: returns(Number)
	return ask(self, "call", name, list, done)
end

function Library:describe(name, done)
	--: is(name, String); is(done, Done)
	--: returns(Number)
	return ask(self, "describe", name, {}, done)
end

function Library:create_callback_reference(f)
	--: is(f, Heard)
	--: returns(values.CallbackReference)
	self.last_hearer = self.last_hearer + 1
	self.hearers[self.last_hearer] = f
	return { discriminator = "hearer", id = self.last_hearer }
end

function Library:later_hearer(f)
	--: is(f, HeardLater)
	--: returns(values.CallbackReference)
	self.last_hearer = self.last_hearer + 1
	self.later_hearers[self.last_hearer] = f
	return { discriminator = "hearer", id = self.last_hearer }
end

function Library:forget(hearer)
	--: is(hearer, values.CallbackReference)
	--: returns()
	self.later_hearers[hearer.id] = nil
	self.hearers[hearer.id] = nil
end

function Library:cancel_call(number)
	--: is(number, Number)
	--: returns()
	if self.calls[number] then say(self, "stop", number, "", {}) end
end

function Library:state() return self.now, self.why end

function Library:on_change(f)
	--: is(f, Changed)
	--: returns()
	self.changed[#self.changed + 1] = f
end

function Library:start_again()
	if self.now ~= "gone" then return end
	local why = start(self)
	if why then change(self, "gone", why) end
end

function Library:close()
	if self.now == "gone" or self.pid == 0 then return end
	self.opts.c.kill(self.pid, self.opts.c.SIGKILL)
	self.programs.wait_for_exit(self.pid, nil, function() end)
	self.pid = 0
	forget_all(self, self.refusal or "it was closed")
end

function M.libraries(opts)
	--: is(opts, LibraryStarterOptions)
	--: returns(Function({ LibraryDescription }, { Optional(Library), Optional(String) }))
	local files = linux_files(opts.c, opts.memory)
	local find = loaders(files, opts.architecture)
	local program = programs.create_luajit_processes({ c = opts.c, memory = opts.memory, architecture = opts.architecture, root = opts.root, socket_event_loop = opts.socket, now_ms = opts.now_ms })
	return function(what)
		--: is(what, LibraryDescription)
		local loader, why = find(what.library)
		if not loader then return nil, why end
		-- out: messages that wait for room, and how much of the first is sent. counts: how often each thing came
		local self = setmetatable({ opts = opts, programs = program, what = what, loader = loader ~= "ours" and loader or nil, now = "starting", why = nil, pid = 0, fd = nil, connection = nil, read = values.reader(),
			refusal = nil, sent = 0, messages = 0, on_ready = function() end, changed = {}, calls = {}, out = {}, known = weak_map(), counts = {}, hearers = {}, later_hearers = {}, last = 0, last_hearer = 0 }, Library)
		--: is(self.loader, Optional(String)); is(self.why, Optional(String)); is(self.fd, Optional(libc.Descriptor)); is(self.connection, Optional(socket_event_loops.Socket)); is(self.refusal, Optional(String))
		--: is(self.changed, List(Changed)); is(self.calls, Map(Number, Done)); is(self.out, List(String)); is(self.known, Map(values.Thing, Number)); is(self.counts, Map(Number, Number)); is(self.hearers, Map(Number, Heard)); is(self.later_hearers, Map(Number, HeardLater))
		local trouble_ = start(self)
		if trouble_ then return nil, trouble_ end
		return self
	end
end

return M
