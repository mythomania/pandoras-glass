-- The way to a process that keeps something for all programs of this user (linux.daemon), which is started if there is none.
--
--   keepers(system, watch_process, keeps, place) -> a Reach (net.streams). system: linux.luajit_processes'. watch_process: linux.watcher's process. place: linux.daemon's
--     keeps: "terminals": the process is linux.terminal_daemon, for terminals.client. "programs": it's linux.process_daemon, for persistent_processes.client
-- Who starts it isn't who it depends on: it goes on when this process ends. Where systemd ends all that is left of a login (KillUserProcesses), it ends with that.
local connections = require("linux.connections")
local keeper = require("linux.daemon")
local messages = require("object_store.length_prefixed_messages")
local programs = require("linux.luajit_processes")
local streams = require("net.streams")


-- How long it has until it can be connected to, and until one is that others are just starting (ms).
local START_MS, AGAIN_MS = 10000, 20

return function(system, watch_process, keeps, place)
	--: is(system, programs.Options); is(watch_process, Function({ Number, Function({}, {}) }, { Optional(Function({}, {})), Optional(String) })); is(keeps, OneOf("terminals", "programs")); is(place, keeper.KeeperPlace)
	local c, socket = system.c, system.socket
	local program = programs(system)
	local connection, path = connections.create_connection_factory(c, system.memory, socket), place.private_directory .. "/socket"

	local function connect()
		--: returns(Optional(streams.Stream), Optional(String))
		local other, why = socket.connect_to_path_without_waiting(path)
		local fd = other and other.fd
		if not fd then return nil, why end
		return connection(fd)
	end

	-- heard(why): nil once it's there.
	local function start(heard)
		--: is(heard, Function({ Optional(String) }, {}))
		--: returns()
		local ours, theirs, reason = c.socketpair(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0)
		if not ours or not theirs then return heard("cannot make sockets: " .. (reason and c.strerror(reason) or "")) end
		local arguments = { system.root .. "/lua/linux/daemon_start.lua", system.root, keeps, place.private_directory, ("%d"):format(place.stays_ms) }
		for _, number in ipairs(place.keeper_numbers) do arguments[#arguments + 1] = ("%d"):format(number) end
		local pid, why = program.start(arguments, nil, theirs)
		c.close(theirs)
		if not pid then
			c.close(ours)
			return heard(why or "")
		end
		-- Until it's waited for, one that has ended is still in the kernel's list.
		local id = pid
		watch_process(id, function() c.waitpid(id, c.WNOHANG) end)
		local own, read, word = socket.socket_from_descriptor(ours), messages.create_message_decoder(), nil
		--: is(word, Optional(String))
		socket.watch_descriptor(ours, function()
			local got = own:receive(4096, 0)
			if got then word = read(got.data)[1] end
			if got and not word then return end
			own:close()
			if word == "there" then heard(nil) else heard(word or "what keeps the " .. keeps .. " has ended at once") end
		end)
	end

	return { name = "the " .. keeps .. " that are kept", open = function(done)
		local is_over, last = false, system.now_ms() + START_MS
		local try
		local function again(has_started)
			--: is(has_started, Boolean)
			--: returns()
			socket.schedule(function() try(has_started) end, system.now_ms() + (has_started and AGAIN_MS or 0))
		end
		function try(has_started)
			--: is(has_started, Boolean)
			--: returns()
			if is_over then return end
			local stream, why = connect()
			if stream then return done(stream, nil) end
			if system.now_ms() > last then return done(nil, why) end
			if has_started then return again(true) end
			start(function(problem)
				if is_over then return end
				if problem then done(nil, problem) else again(true) end
			end)
		end
		again(false)
		return function() is_over = true end
	end }
end
