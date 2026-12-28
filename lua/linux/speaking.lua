-- Another program that is spoken with through its standard input and output, as a Stream: servers that are started for one
-- user, such as those of MCP, and `ssh`, which leads to another machine.
--
--   speaking(opts) -> program; opts: { c, memory, socket, now_ms }: as linux.system has them
--   program(path, arguments, environment) -> a Reach (net.streams): each open starts it anew. path: of its file, as nothing is looked
--     for; arguments: without its name; environment: all that it gets, as "NAME=value". The last line of
--     its standard error is why it ended, if there is one
--   close() of the stream ends it: its input ends, and what is still there LEAVE_MS later is told to
local connections = require("linux.connections")
local libc = require("c.libc")
local memories = require("bind.memory")
local sockets = require("linux.sockets")
local streams = require("net.streams")

local LEAVE_MS, REAP_MS = 2000, 20
-- What is kept of what it writes to its standard error (bytes).
local MOST_SAID = 4096

--: Options = { c = libc.Library, memory = memories.Memory, socket = sockets.M, now_ms = Function({}, { Number }) }

return function(opts)
	--: is(opts, Options)
	local c, socket = opts.c, opts.socket
	local connection = connections(c, opts.memory, socket)
	local files = require("linux.files")(c, opts.memory)
	local ending = require("linux.ending")(c)

	local function start(path, arguments, environment, theirs, answers, complaints)
		--: is(path, String)
		--: is(arguments, List(String))
		--: is(environment, List(String))
		--: is(theirs, libc.Descriptor)
		--: is(answers, libc.Descriptor)
		--: is(complaints, libc.Descriptor)
		local open, trouble = files.list("/proc/self/fd")
		if not open then return nil, trouble end
		local all = { path }
		--: is(all, List(String))
		for _, one in ipairs(arguments) do all[#all + 1] = one end
		local _, actions = c.posix_spawn_file_actions_init()
		local ok, reason = c.posix_spawn_file_actions_adddup2(actions, theirs, 0)
		if ok then ok, reason = c.posix_spawn_file_actions_adddup2(actions, answers, 1) end
		if ok then ok, reason = c.posix_spawn_file_actions_adddup2(actions, complaints, 2) end
		-- Nothing else that is open here is any of its business.
		for _, entry in ipairs(open) do
			local fd = tonumber(entry.name) or 0
			if ok and fd > 2 then ok, reason = c.posix_spawn_file_actions_addclose(actions, fd) end
		end
		local pid
		if ok then pid, reason = ending.spawn(path, actions, nil, all, environment) end
		c.posix_spawn_file_actions_destroy(actions)
		return pid, not pid and "cannot start " .. path .. ": " .. (reason and c.strerror(reason) or "") or nil
	end
	--: is_function(start, { String, List(String), List(String), libc.Descriptor, libc.Descriptor, libc.Descriptor }, { Optional(Number), Optional(String) })

	local function reap(pid)
		--: is(pid, Number)
		local kill_at, is_told = opts.now_ms() + LEAVE_MS, false
		local function step()
			if c.waitpid(pid, c.WNOHANG) ~= 0 then return end
			if not is_told and opts.now_ms() >= kill_at then
				is_told = true
				c.kill(pid, c.SIGKILL)
			end
			socket.wake(step, opts.now_ms() + REAP_MS)
		end
		step()
	end

	local Program = {}
	Program.__index = Program
	function Program:read(max)
		--: is(max, Number)
		local data, why = self.output:read(max)
		-- Its last words say more than that it ended.
		if not data and why == "closed" then
			local last = self.errors:read(MOST_SAID)
			local words = (self.said .. (last or "")):match("([^\n]*%S[^\n]*)%s*$")
			if words then why = "it ended: " .. words end
		end
		return data, why
	end
	function Program:write(data)
		--: is(data, String)
		return self.input:write(data)
	end
	function Program:watch(handler, mode)
		--: is(handler, Optional(Function({}, {})))
		--: is(mode, Optional(String))
		self.output:watch(mode ~= "write" and handler or nil)
		self.input:watch((mode == "write" or mode == "both") and handler or nil, "write")
	end
	function Program:close()
		local pid = self.pid
		self.input:close()
		self.output:close()
		self.errors:close()
		self.pid = nil
		if pid then reap(pid) end
	end
	--: extends(Program, streams.Stream)

	local function program(path, arguments, environment)
		--: is(path, String)
		--: is(arguments, List(String))
		--: is(environment, List(String))
		return { name = path, open = function(done)
			--: is(done, streams.Opened)
			local is_wanted = true
			socket.wake(function()
				if not is_wanted then return end
				local ours, theirs = c.socketpair(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0)
				if not ours or not theirs then return done(nil, "no socket for " .. path) end
				local answers, its_answers = c.socketpair(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0)
				if not answers or not its_answers then
					c.close(ours)
					c.close(theirs)
					return done(nil, "no socket for " .. path)
				end
				local complaints, its_complaints = c.socketpair(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0)
				if not complaints or not its_complaints then
					for _, one in ipairs({ ours, theirs, answers, its_answers }) do c.close(one) end
					return done(nil, "no socket for " .. path)
				end
				local pid, why = start(path, arguments, environment, theirs, its_answers, its_complaints)
				c.close(theirs)
				c.close(its_answers)
				c.close(its_complaints)
				if not pid then
					c.close(ours)
					c.close(answers)
					c.close(complaints)
					return done(nil, why)
				end
				-- Only this end: the program expects one that waits.
				c.fcntl_F_SETFL(ours, c.O_NONBLOCK)
				c.fcntl_F_SETFL(answers, c.O_NONBLOCK)
				c.fcntl_F_SETFL(complaints, c.O_NONBLOCK)
				local errors = connection(complaints)
				local own = setmetatable({ input = connection(ours), output = connection(answers), errors = errors, said = "", pid = pid }, Program)
				-- Always read, as the program would stand still once nothing more fits.
				errors:watch(function()
					local text = errors:read(MOST_SAID)
					if not text then return errors:close() end
					own.said = (own.said .. text):sub(-MOST_SAID)
				end)
				--: is(own.pid, Optional(Number))
				done(own)
			end, opts.now_ms())
			return function() is_wanted = false end
		end }
	end
	--: is_function(program, { String, List(String), List(String) }, { streams.Reach })
	return program
end
