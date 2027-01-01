-- Asks the running kernel in its own terms, and hears what it says by itself: networks, wireless, devices that come and go, and whatever else has a description in
-- data/kernel/netlink. kernel/netlink.lua knows the bytes.
--
--   netlink(opts) -> the functions below; opts: { c, memory, socket, read }: c, memory, socket as linux.system has them; read(name) -> the text of a description, or nil
--   connect(name) -> a Connection, or nil and why. name: of a description, as "rt-link" or "nl80211". Whoever has it can ask what this user may
--   connection:call(name, how, fields, done): how: "one", "all" or "new". done(answers, trouble) runs while the program waits: a list of Fields, or
--     nil and a Trouble
--   connection:listen(group, heard, done): heard(name, fields) for each message to that group, and heard("lost", {}) when some came too fast, so that whoever
--     follows a state has to ask anew. done(trouble): nil if it listens now
--   connection:close(): done of what is still open gets a trouble
--   connection.family: kernel/netlink.lua's, with what can be asked
--   events(heard) -> stop, or nil and why: devices as they come, go and change, from any bus. heard(action, path, facts): "add", "remove", "change", "bind", ...; its
--     path below /sys; facts: such as SUBSYSTEM and DEVNAME
--   Trouble: kind: "failed": the kernel says why; "refused": this user may not; "missing": this kernel hasn't got it; "wrong": the description has no such thing; "gone"
local libc = require("c.libc")
local memories = require("bind.memory")
local codec = require("kernel.netlink")
local sockets = require("linux.sockets")
local values = require("library_process.protocol")

--: local Descriptor = libc.Descriptor
--: local Value = values.Value
--: local Fields = values.Fields
--: local Family = codec.Family
--: Trouble = { kind = String, text = String, code = Number }
--: Done = Function({ Optional(List(Fields)), Optional(Trouble) }, {})
--: Heard = Function({ String, Fields }, {})
--: Listened = Function({ Optional(Trouble) }, {})
--: Waiting = { answers = List(Fields), done = Done }
--: Question = { name = String, how = String, fields = Map(String, Value), done = Done }
--: Options = { c = libc.Library, memory = memories.Memory, socket = sockets.SocketEventLoop, read = Function({ String }, { Optional(String) }) }
--: Connection = { family = Family, fd = Optional(Descriptor), kind = Number, last = Number, waiting = Map(Number, Waiting), queue = List(Question), heard = List(Heard), on_ready = List(Function({}, {})),
--:     groups = Map(String, Number), is_ready = Boolean, trouble = Optional(Trouble) }

-- linux/netlink.h. What has a lower number than MESSAGES isn't of a family.
local ERROR, DONE, MESSAGES = 2, 3, 16
local ROOM = 65536
-- The family that knows the others: linux/genetlink.h
local GENERIC, CONTROL = 16, 16

local function trouble(kind, text, code)
	--: is(kind, String); is(text, String); is(code, Number)
	--: returns(Trouble)
	return { kind = kind, text = text, code = code }
end

return function(opts)
	--: is(opts, Options)
	local c, memory = opts.c, opts.memory
	local M = {}

	-- groups: bits, of the first 32.
	local function open(protocol, groups)
		--: is(protocol, Number); is(groups, Number)
		local fd, reason = c.socket(c.AF_NETLINK, c.SOCK_RAW + c.SOCK_CLOEXEC + c.SOCK_NONBLOCK, protocol)
		if not fd then return nil, reason end
		-- struct sockaddr_nl: family, padding, the kernel chooses our number, groups
		local address = memory.Bytes(12)
		address:set(0, c.AF_NETLINK)
		for index = 0, 3 do address:set(8 + index, math.floor(groups / 256 ^ index) % 256) end
		local ok, why = c.bind(fd, address)
		if not ok then
			c.close(fd)
			return nil, why
		end
		return fd
	end

	local function of_errno(code)
		--: is(code, Number)
		--: returns(Trouble)
		local text = c.strerror(code) or "error " .. code
		if code == c.EPERM or code == c.EACCES then return trouble("refused", text, code) end
		return trouble(code == c.EOPNOTSUPP and "missing" or "failed", text, code)
	end

	local Connection = {}
	Connection.__index = Connection

	local function finish(self, number, why)
		--: is(self, Connection); is(number, Number); is(why, Optional(Trouble))
		--: returns()
		local own = self.waiting[number]
		self.waiting[number] = nil
		if own then own.done(not why and own.answers or nil, why) end
	end

	local function send(self, question)
		--: is(self, Connection); is(question, Question)
		--: returns()
		self.last = self.last + 1
		local number, fd = self.last, self.fd
		local bytes, why = self.family:ask(question.name, question.how, question.fields, number, self.kind)
		if not fd then return question.done(nil, trouble("gone", "it was closed", 0)) end
		if not bytes then return question.done(nil, trouble("wrong", why ?? "", 0)) end
		self.waiting[number] = { answers = {}, done = question.done }
		local sent, reason = c.write(fd, memory.view(bytes))
		if not sent then finish(self, number, of_errno(reason ?? 0)) end
	end

	local function receive(self)
		--: is(self, Connection)
		--: returns()
		local fd = self.fd
		if not fd then return end
		local room = memory.Bytes(ROOM)
		local count, reason = c.read(fd, room)
		if not count then
			if reason == c.ENOBUFS then
				local nothing = { discriminator = "fields", fields = {} }
				--: is(nothing, Fields)
				for _, heard in ipairs(self.heard) do heard("lost", nothing) end
				-- An answer could have been among them.
				for number in pairs(self.waiting) do finish(self, number, trouble("failed", "the kernel said more than could be read in time", c.ENOBUFS)) end
			elseif reason ~= c.EAGAIN and reason ~= c.EINTR then
				self.trouble = of_errno(reason ?? 0)
				self:close()
			end
			return
		end
		for _, message in ipairs(codec.split(room:text(0, count))) do
			local own = self.waiting[message.number]
			if message.message_type == ERROR then
				local code = 0
				for index = 4, 1, -1 do code = code * 256 + (message.body:byte(index) or 0) end
				-- 0 is that it worked.
				code = code == 0 and 0 or 2 ^ 32 - code
				finish(self, message.number, code ~= 0 and of_errno(code) or nil)
			elseif message.message_type == DONE then
				finish(self, message.number, nil)
			elseif message.message_type >= MESSAGES then
				local name, fields = self.family:decode_message(message.message_type, message.body, own == nil)
				if name and type(fields) == "table" then
					if own and message.number ~= 0 then own.answers[#own.answers + 1] = fields
					else
						for _, heard in ipairs(self.heard) do heard(name, fields) end
					end
				end
			end
		end
	end

	function Connection:close()
		--: is(self, Connection)
		local fd = self.fd
		if not fd then return end
		self.fd = nil
		opts.socket.watch_descriptor(fd, nil)
		c.close(fd)
		local why = self.trouble or trouble("gone", "it was closed", 0)
		for number in pairs(self.waiting) do finish(self, number, why) end
		local queue = self.queue
		self.queue = {}
		for _, question in ipairs(queue) do question.done(nil, why) end
	end

	function Connection:call(name, how, fields, done)
		--: is(self, Connection); is(name, String); is(how, String); is(fields, Map(String, Value)); is(done, Done)
		--: returns()
		local question = { name = name, how = how, fields = fields, done = done }
		--: is(question, Question)
		if self.is_ready then send(self, question) else self.queue[#self.queue + 1] = question end
	end

	local function join(self, group, heard, done)
		--: is(self, Connection); is(group, String); is(heard, Heard); is(done, Listened)
		--: returns()
		local number, fd = self.groups[group], self.fd
		if not number or not fd then return done(trouble(self.family.groups[group] and "missing" or "wrong", self.family.name .. " has no group " .. group, 0)) end
		local value = memory.UInt32s(1)
		value:set(0, number)
		local ok, reason = c.setsockopt_NETLINK_ADD_MEMBERSHIP(fd, c.SOL_NETLINK, value:bytes())
		if not ok then return done(of_errno(reason ?? 0)) end
		self.heard[#self.heard + 1] = heard
		done(nil)
	end

	function Connection:listen(group, heard, done)
		--: is(self, Connection); is(group, String); is(heard, Heard); is(done, Listened)
		--: returns()
		if self.is_ready then return join(self, group, heard, done) end
		-- As a question, so that it waits for its turn.
		self.on_ready[#self.on_ready + 1] = function() join(self, group, heard, done) end
	end

	local function describe(name)
		--: is(name, String)
		local text = name:find("^[%w_-]+$") and opts.read(name)
		if not text then return nil, "there's no description of " .. name end
		return codec.netlink(text)
	end

	local function ready(self)
		--: is(self, Connection)
		--: returns()
		self.is_ready = true
		local queue, on_ready = self.queue, self.on_ready
		self.queue, self.on_ready = {}, {}
		for _, f in ipairs(on_ready) do f() end
		for _, question in ipairs(queue) do send(self, question) end
	end

	function M.connect(name)
		--: is(name, String)
		--: returns(Optional(Connection), Optional(String))
		local family, why = describe(name)
		if not family then return nil, why end
		local fd, reason = open(family.is_generic and GENERIC or family.protocol, 0)
		if not fd then return nil, c.strerror(reason ?? 0) end
		local self = setmetatable({ family = family, fd = fd, kind = name == "nlctrl" and CONTROL or 0, last = 0, waiting = {}, queue = {}, on_ready = {}, heard = {}, groups = {},
			is_ready = not family.is_generic or name == "nlctrl", trouble = nil }, Connection)
		--: is(self, Connection)
		for group, number in pairs(family.groups) do
			if number > 0 then self.groups[group] = number end
		end
		opts.socket.watch_descriptor(fd, function() receive(self) end)
		if self.is_ready then return self end
		-- Its number is only known to the running kernel.
		local control, trouble_ = M.connect("nlctrl")
		if not control then
			self:close()
			return nil, trouble_
		end
		local asked = {}
		--: is(asked, Map(String, Value))
		asked["family-name"] = family.name
		control:call("getfamily", "one", asked, function(answers, problem)
			control:close()
			local own = answers and answers[1]
			local kind = own and own.fields["family-id"]
			if type(kind) ~= "number" then
				self.trouble = trouble("missing", "this kernel has no " .. family.name .. (problem and ": " .. problem.text or ""), problem and problem.code or 0)
				return self:close()
			end
			self.kind = kind
			local groups = own and own.fields["mcast-groups"]
			for _, group in ipairs(groups ~= nil and codec.items_of(groups) or {}) do
				local fields = codec.fields_of(group)
				local group_name, number = fields and fields.name, fields and fields.id
				if type(group_name) == "string" and type(number) == "number" then self.groups[group_name] = number end
			end
			ready(self)
		end)
		return self
	end

	function M.events(heard)
		--: is(heard, Function({ String, String, Map(String, String) }, {}))
		-- Group 1 is the kernel's; 2 is udev's, once it has done its part.
		local fd, reason = open(c.NETLINK_KOBJECT_UEVENT, 1)
		if not fd then return nil, c.strerror(reason ?? 0) end
		opts.socket.watch_descriptor(fd, function()
			local room = memory.Bytes(ROOM)
			local count, why = c.read(fd, room)
			if not count then
				if why == c.ENOBUFS then heard("lost", "", {}) end
				return
			end
			local text, facts = room:text(0, count), {}
			--: is(facts, Map(String, String))
			local action, path = text:match("^(%l+)@([^%z]*)")
			for key, value in text:gmatch("%z([^%z=]+)=([^%z]*)") do facts[key] = value end
			if action then heard(action, path ?? "", facts) end
		end)
		return function()
			opts.socket.watch_descriptor(fd, nil)
			c.close(fd)
		end
	end

	return M
end
