-- The way to the process that keeps the terminals of this user (linux.terminal_keeper), which is started if there is none.
--
--   terminal_keepers(options) -> a Reach (net.streams), for terminals.reaching. options: c, memory, architecture, root, socket, now_ms: as linux.system has them; watch: linux.watching's process
--     directory, history_bytes, leave_ms: linux.terminal_keeper's
-- Who starts it isn't who it depends on: it goes on when this process ends. Where systemd ends all that is left of a login (KillUserProcesses), it ends with that.
local connections = require("linux.connections")
local libc = require("c.libc")
local memories = require("bind.memory")
local messages = require("things.messages")
local programs = require("linux.programs")
local sockets = require("linux.sockets")
local streams = require("net.streams")

--: Options = { c = libc.Library, memory = memories.Memory, architecture = String, root = String, socket = sockets.M, now_ms = Function({}, { Number }), watch = Function({ Number, Function({}, {}) }, { Optional(Function({}, {})), Optional(String) }), directory = String, history_bytes = Number, leave_ms = Number }

--: extends(connections.Connection, streams.Stream)

-- How long it has until it can be connected to, and until one is that others are just starting (ms).
local START_MS, AGAIN_MS = 10000, 20

return function(options)
	--: is(options, Options)
	local c, socket = options.c, options.socket
	local program = programs({ c = c, memory = options.memory, architecture = options.architecture, root = options.root, socket = socket, now_ms = options.now_ms })
	local connection, path = connections(c, options.memory, socket), options.directory .. "/socket"

	local function connect()
		local other, why = socket.connect(path, false, true)
		local fd = other and other.fd
		if not fd then return nil, why end
		return connection(fd)
	end
	--: is_function(connect, {}, { Optional(streams.Stream), Optional(String) })

	-- heard(why): nil once it's there.
	local function start(heard)
		--: is(heard, Function({ Optional(String) }, {}))
		local ours, theirs, reason = c.socketpair(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0)
		if not ours or not theirs then return heard("cannot make sockets: " .. (reason and c.strerror(reason) or "")) end
		local pid, why = program.start({ options.root .. "/lua/linux/terminal_keeper_start.lua", options.root, options.directory, ("%d"):format(options.history_bytes),
			("%d"):format(options.leave_ms) }, nil, theirs)
		c.close(theirs)
		if not pid then
			c.close(ours)
			return heard(why or "")
		end
		-- Until it's waited for, one that has ended is still in the kernel's list.
		local id = pid
		options.watch(id, function() c.waitpid(id, c.WNOHANG) end)
		local own, read, word = socket.socket(ours), messages.reader(), nil
		--: is(word, Optional(String))
		socket.watch(ours, function()
			local got = own:recv(4096, 0)
			if got then word = read(got.data)[1] end
			if got and not word then return end
			own:close()
			if word == "there" then heard(nil) else heard(word or "what keeps the terminals has ended at once") end
		end)
	end

	return { name = "the terminals of this user", open = function(done)
		local is_over, last = false, options.now_ms() + START_MS
		local try
		local function again(has_started)
			--: is(has_started, Boolean)
			socket.wake(function() try(has_started) end, options.now_ms() + (has_started and AGAIN_MS or 0))
		end
		function try(has_started)
			--: is(has_started, Boolean)
			if is_over then return end
			local stream, why = connect()
			if stream then return done(stream, nil) end
			if options.now_ms() > last then return done(nil, why) end
			if has_started then return again(true) end
			start(function(problem)
				if is_over then return end
				if problem then done(nil, problem) else again(true) end
			end)
		end
		--: is_function(try, { Boolean }, {})
		again(false)
		return function() is_over = true end
	end }
end
