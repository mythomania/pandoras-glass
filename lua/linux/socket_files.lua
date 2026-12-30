-- Programs on this computer that listen at a file, as a Reach (net.streams), so that whoever is handed one can reach that program and no other.
--
--   socket_files(opts) -> at(path) -> a Reach; opts: { c, memory, socket, now_ms }: as linux.system has them
local connections = require("linux.connections")
local libc = require("c.libc")
local memories = require("bind.memory")
local sockets = require("linux.sockets")
local streams = require("net.streams")

--: Options = { c = libc.Library, memory = memories.Memory, socket = sockets.M, now_ms = Function({}, { Number }) }

return function(opts)
	--: is(opts, Options)
	local connection = connections(opts.c, opts.memory, opts.socket)
	return function(path)
		--: is(path, String)
		return { name = path, open = function(done)
			local is_wanted = true
			opts.socket.schedule(function()
				if not is_wanted then return end
				-- It's there at once or not at all: with a queue that is full, too.
				local own, why = opts.socket.connect(path, false, true)
				local fd = own and own.fd
				if not fd then return done(nil, why or "it can't be reached") end
				done(connection(fd))
			end, opts.now_ms())
			return function() is_wanted = false end
		end }
	end
end
