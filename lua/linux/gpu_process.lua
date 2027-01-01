-- The process that has the graphics card (gpu/gpu_process_start.lua), for all windows of
-- the program. While there's none, because it isn't ready yet or because the
-- driver crashed, the processor draws, and nobody waits.
--
--   card(opts) -> a Card. opts: { c, memory, architecture, root, socket,
--     now_ms, log }, as linux.system has them; files: linux.files; getenv;
--     kept_in(): a directory for what the driver compiled, or nil;
--     told(why, has_drawn): the card can't be used, so the processor draws until another is chosen. has_drawn: it has drawn something since it was chosen
--     starts_after_ms: how long after writer() was first called the first process starts; nil: at once
--   choose(which): which one draws: "none", as at first; "auto": the one that the compositor uses; the PCI id of one, such as
--     "1002:744c"; "software": a driver of Vulkan that calculates on the processor. No other is ever used instead
--   writer() -> what draw.gpu_painter made for this process, or nil if there's
--     none now. It's another one after a crash, and nothing that was sent
--     before is on the card then
--   new_id(), give_id(id): a number for a picture, for writer():picture
--   new_writer(costs), in the options: for triangles. Called for each new process, with what they cost there (gpu.triangle_pipeline's Costs); send() then sends what its result's finish() gives, and
--     nothing of writer()
--   send(target, done): sends what was drawn with the writer. target: the
--     descriptor of the memory that the pixels asked for go to, or nil. done(true)
--     is called once they are there, in a later poll, or done(false) if they
--     never will be
--   prefer(major, minor): the compositor uses the card with this file in /dev/dri; nil: it doesn't say. "auto" waits for that
--   preferred() -> major, minor: what prefer() was last told, or nil
--   shares(major, minor): whether pictures can be handed to whoever draws on the card with this file; nil: to
--     whoever doesn't say with which
--   export(id, w, h, modifiers, done): makes a picture that others can show, for writer():copy. modifiers: { high, low } of
--     each way in which it may lie in memory. Orders may use it from now on; if it can't be made, the process is lost.
--     done(export) is called before those of these orders: an Export, or nil if there'll be none
--   gone(id): that picture isn't needed any more
--   close()
local cards = require("gpu.gpu_list")
local drivers = require("gpu.drivers")
local libc = require("c.libc")
local libraries = require("library_process.libraries")
local linux_files = require("linux.files")
local memories = require("bind.memory")
local on_card = require("draw.gpu_painter")
local processes = require("linux.luajit_processes")
local sockets = require("linux.sockets")
local solid = require("gpu.triangle_pipeline")
local values = require("library_process.protocol")

--: local Value = values.Value
--: Done = Function({ Boolean }, {})
-- A file in memory for orders, used again once the card's process has read the order. size: of the file, in bytes
--: File = { fd = libc.Descriptor, size = Number }
--: Sent = { done = Done, file = File }
-- One picture that others can show. fd: a dma-buf, which whoever gets it closes. offset, pitch: in bytes. most_w, most_h: how large one like it can be
--: Modifier = { modifier_hi = Number, modifier_lo = Number }
--: Export = { fd = libc.Descriptor, offset = Number, pitch = Number, modifier = Modifier, max_width_px = Number, max_height_px = Number }
--: Exported = Function({ Optional(Export) }, {})
--: Options = { c = libc.Library, memory = memories.Memory, architecture = String, root = String, socket = sockets.SocketEventLoop, now_ms = Function({}, { Number }),
--:     log = Function({ String }, {}), files = linux_files.M, getenv = Function({ String }, { Optional(String) }), kept_in = Function({}, { Optional(String) }), told = Function({ String, Boolean }, {}),
--:     new_writer = Optional(Function({ solid.Costs }, { Writer })), starts_after_ms = Optional(Number) }
-- What writes orders in place of draw.gpu_painter, for a process that doesn't draw windows.
--: Writer = { finish = Method({}, { List(memories.Bytes) }) }

local M = {}

local Card = {}
Card.__index = Card

local ROOM = 65536
-- The process gives up earlier.
local LONGEST_MS = 6000
-- After it was lost, the next is started at the first picture after so long (ms), and each time after four times as long, up to so many times.
local AGAIN_MS, TRIES = 1000, 5
-- Earlier failures don't count any more after it has worked for so long.
local STEADY_MS = 600000
-- A file for orders larger than this gets smaller again (bytes).
local LARGE = 2 ^ 20

local function text_list(list)
	--: is(list, List(String))
	--: returns(Value)
	local items = {}
	--: is(items, List(Value))
	for index, one in ipairs(list) do items[index] = one end
	return { discriminator = "items", items = items }
end

-- What the driver may reach besides libraries: the card, and what tells it which one that is.
function Card:limits(driver, kept_in)
	--: is(driver, String)
	--: is(kept_in, Optional(String))
	--: returns(Value)
	local opts, may = self.opts, libraries.no_permissions()
	local files = opts.files
	for _, path in ipairs({ opts.root .. "/data/c/kept", "/sys", "/proc", "/etc", "/run/opengl-driver" }) do
		if files.find_file_type(path) then may.read[#may.read + 1] = path end
	end
	local card = self.card
	local devices = { "/dev/udmabuf" }
	--: is(devices, List(String))
	if card then
		-- Drivers list what is there, but only this card can be used.
		if files.find_file_type("/dev/dri") then may.read[#may.read + 1] = "/dev/dri" end
		for _, path in ipairs(card.paths) do devices[#devices + 1] = path end
		if card.driver == "nvidia" then
			for _, entry in ipairs(files.list_directory("/dev") or {}) do
				if entry.name:find("^nvidia") then devices[#devices + 1] = "/dev/" .. entry.name end
			end
		end
	end
	for _, path in ipairs(devices) do
		if files.find_file_type(path) then may.write[#may.write + 1] = path end
	end
	if kept_in then may.write[#may.write + 1] = kept_in end
	return libraries.limits(opts.c, opts.architecture, opts.root, may, driver)
end

-- Finds the chosen card and its drivers. Returns why there's none, or nil.
function Card:find()
	--: returns(Optional(String))
	local all, which = self.found.list(), self.chosen
	self.which, self.unfit = 1, {}
	if which == "software" then
		self.card, self.drivers = nil, all
		return nil
	end
	local wanted = self.wanted
	local card = cards.pick(cards.list({ list_directory = self.opts.files.list_directory, read_file = self.opts.files.read_file }), which, wanted and wanted[1], wanted and wanted[2])
	self.card, self.drivers = card, card and cards.drivers(card, all) or {}
	if not card then return which == "auto" and "No GPU found" or "GPU " .. which .. " not found" end
	if not self.drivers[1] then return "No Vulkan driver found for GPU " .. (card.id ~= "" and card.id or card.driver) end
	return nil
end

-- The processor draws from now on.
function Card:give_up(why)
	--: is(why, String)
	--: returns()
	self.again_at = math.huge
	self.opts.told(why .. ". Using the CPU instead.", self.has_drawn)
end

function Card:start()
	--: returns(Optional(String))
	local opts, driver = self.opts, self.drivers[self.which]
	local c = opts.c
	if not driver then return "no Vulkan driver found" end
	local starter, why = self.found.starter(driver)
	if not starter then return why end
	if starter.libc ~= "glibc" then return driver .. " is built for another C library" end
	local ours, theirs, reason = c.socketpair(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0)
	if not ours or not theirs then return "cannot make sockets: " .. (reason and c.strerror(reason) or "") end
	local pid, trouble = self.programs.start({ opts.root .. "/lua/gpu/gpu_process_start.lua", opts.root, ("%d"):format(c.getpid()) }, nil, theirs, starter.loader)
	c.close(theirs)
	if not pid then
		c.close(ours)
		return trouble
	end
	self.pid, self.fd, self.connection, self.read = pid, ours, opts.socket.socket_from_descriptor(ours), values.reader()
	opts.socket.watch_descriptor(ours, self.on_ready)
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
	local nodes, card = {}, self.card
	--: is(nodes, List(Value))
	for index, node in ipairs(card and card.nodes or {}) do nodes[index] = { discriminator = "items", items = { node[1] or 0, node[2] or 0 } } end
	local settings = { nodes = { discriminator = "items", items = nodes }, driver = driver, is_software = card == nil, draws_solid = opts.new_writer ~= nil, environment = { discriminator = "fields", fields = environment }, limits = self:limits(driver, kept_in) }
	--: is(settings, Map(String, Value))
	self:say("start", 0, { { discriminator = "fields", fields = settings } }, nil)
	return nil
end

function Card:say(word, id, list, fds)
	--: is(word, String); is(id, Number); is(list, List(Value)); is(fds, Optional(List(libc.Descriptor)))
	--: returns()
	local connection = self.connection
	if not connection then return end
	-- A process that is gone is noticed when its answer is read.
	connection:send(values.write({ word = word, id = id, name = "", values = list }), fds)
end

-- Ends it. Who waits for a picture draws it otherwise. is_missing: it never worked.
function Card:lose(why, is_missing)
	--: is(why, String); is(is_missing, Boolean)
	--: returns()
	local opts, connection, waiting, exports = self.opts, self.connection, self.waiting, self.exports
	if not connection then return end
	connection:close()
	self.connection, self.fd, self.own, self.other, self.waiting, self.exports, self.nodes = nil, nil, nil, nil, {}, {}, nil
	for _, fd in ipairs(self.fds) do opts.c.close(fd) end
	self.fds = {}
	opts.socket.schedule(self.on_late, nil)
	opts.c.kill(self.pid, opts.c.SIGKILL)
	self.programs.reap(self.pid, nil, function() end)
	if is_missing then self:next_driver(why) elseif why ~= "" then
		opts.log("graphics card: " .. why)
		self.tries = opts.now_ms() - self.ready_at > STEADY_MS and 1 or self.tries + 1
		self.again_at = opts.now_ms() + AGAIN_MS * 4 ^ (self.tries - 1)
		if self.tries >= TRIES then self:give_up("The GPU failed repeatedly") end
	end
	for _, done in ipairs(exports) do done(nil) end
	for _, file in ipairs(self.files) do opts.c.close(file.fd) end
	self.files = {}
	for _, sent in ipairs(waiting) do opts.c.close(sent.file.fd) end
	if self.is_closed then return end
	for _, sent in ipairs(waiting) do sent.done(false) end
end

-- why: this one can't be used. Many computers have drivers for other cards, so that is only logged if none works.
function Card:next_driver(why)
	--: is(why, String)
	--: returns()
	self.unfit[#self.unfit + 1] = (self.drivers[self.which] or "") .. ": " .. why
	self.which = self.which + 1
	if self.drivers[self.which] then
		self.again_at = 0
		return
	end
	for _, one in ipairs(self.unfit) do self.opts.log("graphics card: " .. one) end
	self:give_up("The GPU can't be used")
end

local function fields_of(message)
	--: is(message, values.Message)
	--: returns(Map(String, Value))
	local first = message.values[1]
	if type(first) == "table" and first.discriminator == "fields" then return first.fields end
	return {}
end
local function number(value)
	--: is(value, Optional(Value))
	--: returns(Number)
	return type(value) == "number" and value or 0
end

-- What it says of the files in /dev/dri that stand for its card, or nil if it can't give pictures to others.
local function nodes_of(fields)
	--: is(fields, Map(String, Value))
	--: returns(Optional(List(List(Number))))
	local nodes, list = {}, fields.nodes
	--: is(nodes, List(List(Number)))
	if fields.shares ~= true then return nil end
	if type(list) == "table" and list.discriminator == "items" then
		for index, node in ipairs(list.items) do
			if type(node) == "table" and node.discriminator == "items" then nodes[index] = { number(node.items[1]), number(node.items[2]) } else return nil end
		end
	else
		return nil
	end
	return nodes
end

local function costs_of(fields)
	--: is(fields, Map(String, Value))
	--: returns(solid.Costs)
	local list = fields.costs
	local items = type(list) == "table" and list.discriminator == "items" and list.items or {}
	return { fragment = number(items[1]), vertex = number(items[2]), draw = number(items[3]), longest = number(items[4]) }
end

function Card:receive()
	local connection = self.connection
	if not connection then return end
	local got = connection:receive(ROOM, 0)
	if not got then return self:lose("its process ended", false) end
	for _, fd in ipairs(got.received_descriptors) do self.fds[#self.fds + 1] = fd end
	if got.data == "" then return end
	local messages = self.read(got.data) or {}
	for _, message in ipairs(messages) do
		if message.word == "ready" then
			self.own, self.nodes, self.ready_at = on_card.new(self.opts.memory), nodes_of(fields_of(message)), self.opts.now_ms()
			local new_writer = self.opts.new_writer
			self.other = new_writer and new_writer(costs_of(fields_of(message)))
		elseif message.word == "exported" then
			local fd, done, about = table.remove(self.fds, 1), table.remove(self.exports, 1), fields_of(message)
			if fd and done then
				done({ fd = fd, offset = number(about.offset), pitch = number(about.pitch), modifier = { modifier_hi = number(about.high), modifier_lo = number(about.low) },
					max_width_px = number(about.most_w), max_height_px = number(about.most_h) })
			end
		elseif message.word == "cannot" then
			return self:lose(message.name, self.own == nil)
		elseif message.word == "done" then
			local sent = table.remove(self.waiting, 1)
			self.opts.socket.schedule(self.on_late, #self.waiting > 0 and self.opts.now_ms() + LONGEST_MS or nil)
			if sent then
				self.has_drawn = true
				self.files[#self.files + 1] = sent.file
				sent.done(true)
			end
		end
	end
end

function Card:writer()
	--: returns(Optional(on_card.GpuPainter))
	local after_ms = self.opts.starts_after_ms
	if after_ms then
		if not self.is_asked then
			self.is_asked = true
			self.opts.socket.schedule(function()
				self.opts.starts_after_ms = nil
				self:writer()
			end, self.opts.now_ms() + after_ms)
		end
		return nil
	end
	if not self.connection and not self.is_closed and self.opts.now_ms() >= self.again_at and self.chosen ~= "none" and (self.is_told or self.chosen ~= "auto") then
		local missing = not self.drivers[self.which] and self:find()
		if missing then
			self:give_up(missing)
			return nil
		end
		local why = self:start()
		if why then
			self:next_driver(why)
		end
	end
	return self.own
end

function Card:prefer(major, minor)
	--: is(major, Optional(Number)); is(minor, Optional(Number))
	--: returns()
	if major and minor then self.wanted = { major, minor } end
	self.is_told = true
end

function Card:preferred()
	--: returns(Optional(Number), Optional(Number))
	local wanted = self.wanted
	return wanted and wanted[1], wanted and wanted[2]
end

function Card:choose(which)
	--: is(which, String)
	--: returns()
	if which == self.chosen then return end
	self:lose("", false)
	self.chosen, self.drivers, self.which, self.card, self.tries, self.again_at, self.has_drawn = which, {}, 1, nil, 0, 0, false
end

function Card:shares(major, minor)
	--: is(major, Optional(Number)); is(minor, Optional(Number))
	--: returns(Boolean)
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
	--: returns()
	if not self.own then return done(nil) end
	local halves = {}
	--: is(halves, List(Value))
	for _, one in ipairs(modifiers) do
		halves[#halves + 1] = one.modifier_hi
		halves[#halves + 1] = one.modifier_lo
	end
	local asked = { w = w, h = h, modifiers = { discriminator = "items", items = halves } }
	--: is(asked, Map(String, Value))
	self.exports[#self.exports + 1] = done
	self:say("export", id, { { discriminator = "fields", fields = asked } }, nil)
end
function Card:release_image(id)
	--: is(id, Number)
	--: returns()
	if self.own then self:say("gone", id, {}, nil) end
end

function Card:new_id()
	--: returns(Number)
	for id = 1, on_card.FIRST_INTERNAL_IMAGE_ID - 1 do
		if not self.ids[id] then
			self.ids[id] = true
			return id
		end
	end
	error("too many surfaces", 0)
end

function Card:give_id(id)
	--: is(id, Number)
	--: returns()
	self.ids[id] = nil
end

-- With room for so many bytes.
function Card:file(size)
	--: is(size, Number)
	--: returns(File)
	local c, file = self.opts.c, table.remove(self.files)
	if not file then
		local fd = c.memfd_create("order", c.MFD_CLOEXEC)
		if not fd then error("cannot make shared memory", 0) end
		file = { fd = fd, size = 0 }
		--: is(file, File)
	end
	-- One that contained a large picture gives its memory back.
	if file.size > LARGE and size <= file.size / 4 and c.ftruncate(file.fd, size) then file.size = size end
	file.size = math.max(file.size, size)
	return file
end

function Card:submit_commands(target, done)
	--: is(target, Optional(libc.Descriptor))
	--: is(done, Done)
	--: returns()
	local opts, own = self.opts, self.own
	if not own then return done(false) end
	local other = self.other
	local order = other and other:finish() or own:finish_order()
	local size = 0
	for _, part in ipairs(order) do size = size + part:size() end
	local file, at = self:file(size), 0
	for _, part in ipairs(order) do
		local sent, count = 0, part:size()
		while sent < count do
			local n, reason = opts.c.pwrite(file.fd, part:view(sent, count - sent), at + sent)
			if not n and reason ~= opts.c.EINTR then
				opts.c.close(file.fd)
				error("cannot write shared memory", 0)
			end
			sent = sent + (n or 0)
		end
		at = at + count
	end
	self.last = self.last + 1
	local sent = { done = done, file = file }
	--: is(sent, Sent)
	self.waiting[#self.waiting + 1] = sent
	opts.socket.schedule(self.on_late, opts.now_ms() + LONGEST_MS)
	local fds = { file.fd, target }
	--: is(fds, List(libc.Descriptor))
	self:say("order", self.last, { target ~= nil, size }, fds)
end

function Card:close()
	self.is_closed = true
	local connection = self.connection
	if not connection then return end
	self.exports = {}
	self.opts.log = function() end
	self:lose("", false)
end

function M.new(opts)
	--: is(opts, Options)
	--: returns(Card)
	local files = opts.files
	local found = drivers({ list_directory = files.list_directory, realpath = files.realpath, open_file_for_reading = function(path)
		local file, why = files.open_file_for_reading(path)
		if not file then return nil, why end
		return file
	end, getenv = opts.getenv, architecture = opts.architecture })
	local programs = processes({ c = opts.c, memory = opts.memory, architecture = opts.architecture, root = opts.root, socket = opts.socket, now_ms = opts.now_ms })
	-- unfit: why the drivers before `which` can't be used. chosen: as choose() has it. card: the one that this means. which: of the drivers is tried. is_told: whether prefer() was called. waiting: who waits for a picture, in the order in which they were sent. exports: the same for export(). Not by id, as one that was given back can be used again before the first answer is there
	local self = setmetatable({ opts = opts, found = found, programs = programs, drivers = {}, unfit = {}, which = 1, chosen = "none", card = nil, is_told = false, is_asked = false, has_drawn = false, ready_at = 0, pid = 0, fd = nil, connection = nil, read = values.reader(),
		own = nil, other = nil, wanted = nil, nodes = nil, fds = {}, exports = {}, waiting = {}, files = {}, ids = {}, last = 0, tries = 0, again_at = 0, is_closed = false, on_ready = function() end, on_late = function() end }, Card)
	--: is(self.card, Optional(cards.Card))
	--: is(self.fd, Optional(libc.Descriptor)); is(self.connection, Optional(sockets.Socket)); is(self.own, Optional(on_card.GpuPainter)); is(self.other, Optional(Writer))
	--: is(self.wanted, Optional(List(Number))); is(self.nodes, Optional(List(List(Number)))); is(self.fds, List(libc.Descriptor)); is(self.exports, List(Exported))
	--: is(self.waiting, List(Sent)); is(self.files, List(File)); is(self.ids, Set(Number)); is(self.drivers, List(String)); is(self.unfit, List(String))
	self.on_ready = function() self:receive() end
	self.on_late = function() self:lose("it doesn't respond", false) end
	return self
end

return M
