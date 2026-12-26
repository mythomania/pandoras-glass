-- The process that has the graphics card (gpu/start.lua), for all windows of
-- the program. While there's none, because it isn't ready yet or because the
-- driver crashed, the processor draws, and nobody waits.
--
--   card(opts) -> a Card. opts: { c, memory, architecture, root, socket,
--     now_ms, log }, as linux.system has them; files: linux.files; getenv;
--     kept_in(): a directory for what the driver compiled, or nil;
--     is_software: whether only a driver is taken that calculates on the
--     processor, or only one that doesn't
--   writer() -> what draw.on_card made for this process, or nil if there's
--     none now. It's another one after a crash, and nothing that was sent
--     before is on the card then
--   new_id(), give_id(id): a number for a picture, for writer():picture
--   send(target, done): sends what was drawn with the writer. target: the
--     descriptor of the memory that the pixels asked for go to, or nil. done(true)
--     is called once they are there, in a later poll, or done(false) if they
--     never will be
--   prefer(major, minor): the card with this file in /dev/dri is taken if there's one, once a process is started
--   shares(major, minor): whether pictures can be handed to whoever draws on the card with this file; nil: to
--     whoever doesn't say with which
--   export(id, w, h, modifiers, done): makes a picture that others can show, for writer():copy. modifiers: { high, low } of
--     each way in which it may lie in memory. Orders may use it from now on; if it can't be made, the process is lost.
--     done(export) is called before those of these orders: an Export, or nil if there'll be none
--   gone(id): that picture isn't needed any more
--   close()
local drivers = require("gpu.drivers")
local libc = require("c.libc")
local libraries = require("apart.libraries")
local linux_files = require("linux.files")
local memories = require("bind.memory")
local on_card = require("draw.on_card")
local processes = require("linux.programs")
local sockets = require("linux.sockets")
local values = require("apart.values")

--: local Value = values.Value
--: Done = Function({ Boolean }, {})
-- One picture that others can show. fd: a dma-buf, which whoever gets it closes. offset, pitch: in bytes. most_w, most_h: how large one like it can be
--: Modifier = { high = Number, low = Number }
--: Export = { fd = libc.Descriptor, offset = Number, pitch = Number, modifier = Modifier, most_w = Number, most_h = Number }
--: Exported = Function({ Optional(Export) }, {})
--: Options = { c = libc.Library, memory = memories.Memory, architecture = String, root = String, socket = sockets.M, now_ms = Function({}, { Number }),
--:     log = Function({ String }, {}), files = linux_files.M, getenv = Function({ String }, { Optional(String) }), kept_in = Function({}, { Optional(String) }), is_software = Boolean }

--: extends(memories.View, drivers.Bytes_)
--: extends(linux_files.File, drivers.File)

local M = {}

local Card = {}
Card.__index = Card

local ROOM = 65536
-- The process gives up earlier.
local LONGEST_MS = 6000
-- After it was lost, the next is started at the first picture after so long (ms), and each time after four times as long, up to so many times.
local AGAIN_MS, TRIES = 1000, 5

local function text_list(list)
	--: is(list, List(String))
	local items = {}
	--: is(items, List(Value))
	for index, one in ipairs(list) do items[index] = one end
	return { kind = "items", items = items }
end
--: is_function(text_list, { List(String) }, { Value })

-- What the driver may reach besides libraries: the card, and what tells it which one that is.
function Card:limits(driver, kept_in)
	--: is(driver, String)
	--: is(kept_in, Optional(String))
	local opts, may = self.opts, libraries.nothing()
	local files = opts.files
	for _, path in ipairs({ opts.root .. "/data/c/kept", "/sys", "/proc", "/etc", "/run/opengl-driver" }) do
		if files.kind(path) then may.read[#may.read + 1] = path end
	end
	for _, path in ipairs({ "/dev/dri", "/dev/udmabuf" }) do
		if files.kind(path) then may.write[#may.write + 1] = path end
	end
	-- NVIDIA's own driver.
	for _, entry in ipairs(files.list("/dev") or {}) do
		if entry.name:find("^nvidia") then may.write[#may.write + 1] = "/dev/" .. entry.name end
	end
	if kept_in then may.write[#may.write + 1] = kept_in end
	return libraries.limits(opts.c, opts.architecture, opts.root, may, driver)
end

function Card:start()
	local opts, driver = self.opts, self.drivers[self.which]
	local c = opts.c
	if not driver then return "there is no driver of Vulkan" end
	local starter, why = self.found.starter(driver)
	if not starter then return why end
	if starter.libc ~= "glibc" then return driver .. " is built for another C library" end
	local ours, theirs, reason = c.socketpair(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0)
	if not ours or not theirs then return "cannot make sockets: " .. (reason and c.strerror(reason) or "") end
	local pid, trouble = self.programs.start({ opts.root .. "/lua/gpu/start.lua", opts.root, ("%d"):format(c.getpid()) }, nil, theirs, starter.loader)
	c.close(theirs)
	if not pid then
		c.close(ours)
		return trouble
	end
	self.pid, self.fd, self.connection, self.read = pid, ours, opts.socket.socket(ours), values.reader()
	opts.socket.watch(ours, self.on_ready)
	local kept_in = opts.kept_in()
	local environment = { HOME = opts.getenv("HOME") or "/" }
	--: is(environment, Map(String, Value))
	-- Mesa's (docs.mesa3d.org/envvars.html) and NVIDIA's.
	if kept_in then
		environment.MESA_SHADER_CACHE_DIR, environment.__GL_SHADER_DISK_CACHE_PATH = kept_in, kept_in
	else
		environment.MESA_SHADER_CACHE_DISABLE, environment.__GL_SHADER_DISK_CACHE = "true", "0"
	end
	local threads = opts.getenv("LP_NUM_THREADS")
	if threads then environment.LP_NUM_THREADS = threads end
	local wanted = self.wanted
	local settings = { major = wanted and wanted[1] or -1, minor = wanted and wanted[2] or -1, driver = driver, is_software = opts.is_software, environment = { kind = "fields", fields = environment }, limits = self:limits(driver, kept_in) }
	--: is(settings, Map(String, Value))
	self:say("start", 0, { { kind = "fields", fields = settings } }, nil)
	return nil
end
--: is_function(Card.start, { Card }, { Optional(String) })

function Card:say(word, id, list, fds)
	--: is(word, String); is(id, Number); is(list, List(Value)); is(fds, Optional(List(libc.Descriptor)))
	local connection = self.connection
	if not connection then return end
	-- A process that is gone is noticed when its answer is read.
	connection:send(values.write({ word = word, id = id, name = "", values = list }), fds)
end

-- Ends it. Who waits for a picture draws it otherwise. is_missing: it never worked.
function Card:lose(why, is_missing)
	--: is(why, String); is(is_missing, Boolean)
	local opts, connection, waiting, exports = self.opts, self.connection, self.waiting, self.exports
	if not connection then return end
	connection:close()
	self.connection, self.fd, self.own, self.waiting, self.exports, self.nodes = nil, nil, nil, {}, {}, nil
	for _, fd in ipairs(self.fds) do opts.c.close(fd) end
	self.fds = {}
	opts.socket.wake(self.on_late, nil)
	opts.c.kill(self.pid, opts.c.SIGKILL)
	self.programs.reap(self.pid, nil, function() end)
	if is_missing then
		self.which = self.which + 1
		self.again_at = self.drivers[self.which] and 0 or math.huge
	else
		self.tries = self.tries + 1
		self.again_at = self.tries < TRIES and opts.now_ms() + AGAIN_MS * 4 ^ (self.tries - 1) or math.huge
	end
	opts.log("the graphics card: " .. why)
	for _, done in pairs(exports) do done(nil) end
	for _, done in ipairs(waiting) do done(false) end
end

local function fields_of(message)
	--: is(message, values.Message)
	local first = message.values[1]
	if type(first) == "table" and first.kind == "fields" then return first.fields end
	return {}
end
--: is_function(fields_of, { values.Message }, { Map(String, Value) })
local function number(value)
	--: is(value, Optional(Value))
	return type(value) == "number" and value or 0
end

-- What it says of the files in /dev/dri that stand for its card, or nil if it can't give pictures to others.
local function nodes_of(fields)
	--: is(fields, Map(String, Value))
	local nodes, list = {}, fields.nodes
	--: is(nodes, List(List(Number)))
	if fields.shares ~= true then return nil end
	if type(list) == "table" and list.kind == "items" then
		for index, node in ipairs(list.items) do
			if type(node) == "table" and node.kind == "items" then nodes[index] = { number(node.items[1]), number(node.items[2]) } else return nil end
		end
	else
		return nil
	end
	return nodes
end

function Card:receive()
	local connection = self.connection
	if not connection then return end
	local got = connection:recv(ROOM, 0)
	if not got then return self:lose("its process ended", false) end
	for _, fd in ipairs(got.fds) do self.fds[#self.fds + 1] = fd end
	if got.data == "" then return end
	local messages = self.read(got.data) or {}
	for _, message in ipairs(messages) do
		if message.word == "ready" then
			self.own, self.nodes = on_card.new(self.opts.memory), nodes_of(fields_of(message))
		elseif message.word == "exported" then
			local fd, done, about = table.remove(self.fds, 1), self.exports[message.id], fields_of(message)
			self.exports[message.id] = nil
			if fd and done then
				done({ fd = fd, offset = number(about.offset), pitch = number(about.pitch), modifier = { high = number(about.high), low = number(about.low) },
					most_w = number(about.most_w), most_h = number(about.most_h) })
			end
		elseif message.word == "cannot" then
			return self:lose(message.name, self.own == nil)
		elseif message.word == "done" then
			local done = table.remove(self.waiting, 1)
			self.opts.socket.wake(self.on_late, #self.waiting > 0 and self.opts.now_ms() + LONGEST_MS or nil)
			if done then done(true) end
		end
	end
end

function Card:writer()
	if not self.connection and not self.is_closed and self.opts.now_ms() >= self.again_at then
		local why = self:start()
		if why then
			self.which = self.which + 1
			if not self.drivers[self.which] then self.again_at = math.huge end
			self.opts.log("the graphics card: " .. why)
		end
	end
	return self.own
end
--: is_function(Card.writer, { Card }, { Optional(on_card.Cards) })

function Card:prefer(major, minor)
	--: is(major, Number); is(minor, Number)
	self.wanted = { major, minor }
end

function Card:shares(major, minor)
	--: is(major, Optional(Number)); is(minor, Optional(Number))
	local nodes = self.nodes
	if not self.own or not nodes then return false end
	if not major then return true end
	for _, node in ipairs(nodes) do
		if node[1] == major and node[2] == minor then return true end
	end
	return false
end

function Card:export(id, w, h, modifiers, done)
	--: is(id, Number); is(w, Number); is(h, Number)
	--: is(modifiers, List(Modifier))
	--: is(done, Exported)
	if not self.own then return done(nil) end
	local halves = {}
	--: is(halves, List(Value))
	for _, one in ipairs(modifiers) do
		halves[#halves + 1] = one.high
		halves[#halves + 1] = one.low
	end
	local asked = { w = w, h = h, modifiers = { kind = "items", items = halves } }
	--: is(asked, Map(String, Value))
	self.exports[id] = done
	self:say("export", id, { { kind = "fields", fields = asked } }, nil)
end
function Card:gone(id)
	--: is(id, Number)
	if self.own then self:say("gone", id, {}, nil) end
end

function Card:new_id()
	for id = 1, on_card.FIRST - 1 do
		if not self.ids[id] then
			self.ids[id] = true
			return id
		end
	end
	error("too many surfaces", 0)
end
--: is_function(Card.new_id, { Card }, { Number })

function Card:give_id(id)
	--: is(id, Number)
	self.ids[id] = nil
end

function Card:send(target, done)
	--: is(target, Optional(libc.Descriptor))
	--: is(done, Done)
	local opts, own = self.opts, self.own
	if not own then return done(false) end
	local order = own:finish()
	local size = order:size()
	local descriptor = opts.c.memfd_create("order", opts.c.MFD_CLOEXEC)
	if not descriptor then error("cannot make shared memory", 0) end
	local sent = 0
	while sent < size do
		local n, reason = opts.c.pwrite(descriptor, order:view(sent, size - sent), sent)
		if not n and reason ~= opts.c.EINTR then
			opts.c.close(descriptor)
			error("cannot write shared memory", 0)
		end
		sent = sent + (n or 0)
	end
	self.last = self.last + 1
	self.waiting[#self.waiting + 1] = done
	opts.socket.wake(self.on_late, opts.now_ms() + LONGEST_MS)
	local fds = { descriptor, target }
	--: is(fds, List(libc.Descriptor))
	self:say("order", self.last, { target ~= nil }, fds)
	opts.c.close(descriptor)
end

function Card:close()
	self.is_closed = true
	local connection = self.connection
	if not connection then return end
	self.waiting, self.exports = {}, {}
	self.opts.log = function() end
	self:lose("", false)
end

function M.new(opts)
	--: is(opts, Options)
	local files = opts.files
	local found = drivers({ list = files.list, realpath = files.realpath, open = function(path)
		local file, why = files.open(path)
		if not file then return nil, why end
		return file
	end, getenv = opts.getenv, architecture = opts.architecture })
	local programs = processes({ c = opts.c, memory = opts.memory, architecture = opts.architecture, root = opts.root, socket = opts.socket, now_ms = opts.now_ms })
	-- which: of the drivers is tried. waiting: who waits for a picture, in the order in which they were sent
	local self = setmetatable({ opts = opts, found = found, programs = programs, drivers = found.list(), which = 1, pid = 0, fd = nil, connection = nil, read = values.reader(),
		own = nil, wanted = nil, nodes = nil, fds = {}, exports = {}, waiting = {}, ids = {}, last = 0, tries = 0, again_at = 0, is_closed = false, on_ready = function() end, on_late = function() end }, Card)
	--: is(self.fd, Optional(libc.Descriptor)); is(self.connection, Optional(sockets.Socket)); is(self.own, Optional(on_card.Cards))
	--: is(self.wanted, Optional(List(Number))); is(self.nodes, Optional(List(List(Number)))); is(self.fds, List(libc.Descriptor)); is(self.exports, Map(Number, Exported))
	--: is(self.waiting, List(Done)); is(self.ids, Set(Number)); is(self.drivers, List(String))
	self.on_ready = function() self:receive() end
	self.on_late = function() self:lose("it gives no answer", false) end
	return self
end
--: is_function(M.new, { Options }, { Card })

return M
