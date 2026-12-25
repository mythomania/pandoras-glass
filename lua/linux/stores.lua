-- Opens stores (things.store) so that no window ever stands still for them: with a process that does what takes long (things.helping),
-- and with what is left done in small pieces while the program waits for something.
--
--   stores({ c, memory, library, architecture, root, socket, files, random, unix_time, now_ms, log }) -> open
--     as linux.system has them; library: c.rows; files: linux.files
--   open(path) -> a keeper of things.store, or nil and why. Makes the file, not its directory. Its large contents are in <path>-contents
--     (things.contents). Without the process it works, too:
--     then waiting for the disk is felt, a little
local c_rows = require("c.rows")
local contents = require("things.contents")
local libc = require("c.libc")
local linux_files = require("linux.files")
local memories = require("bind.memory")
local messages = require("things.messages")
local programs = require("linux.programs")
local sockets = require("linux.sockets")
local things = require("things.store")

-- For how long it goes on with something before it looks whether something else has to be done.
local WORK_MS = 4
-- It's told of changes at most so often.
local TELL_MS = 20
-- How long the other process has to end by itself.
local LEAVE_MS = 2000

--: Options = { c = libc.Library, memory = memories.Memory, library = c_rows.Library, architecture = String, root = String, socket = sockets.M, files = linux_files.M,
--:     random = Function({ Number }, { String }), unix_time = Function({}, { Number }), now_ms = Function({}, { Number }), log = Function({ String }, {}) }

return function(opts)
	--: is(opts, Options)
	local c, socket = opts.c, opts.socket
	local program = programs({ c = c, memory = opts.memory, architecture = opts.architecture, root = opts.root, socket = socket, now_ms = opts.now_ms })

	-- heard(): the store may have changed in a way that it isn't told of otherwise.
	local function start(path, heard)
		--: is(path, String)
		--: is(heard, Function({}, {}))
		local ours, theirs, reason = c.socketpair(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0)
		if not ours or not theirs then return nil, "cannot make sockets: " .. (reason and c.strerror(reason) or "") end
		local pid, why = program.start({ opts.root .. "/lua/things/helping_start.lua", opts.root, path, ("%d"):format(c.getpid()) }, nil, theirs)
		c.close(theirs)
		if not pid then
			c.close(ours)
			return nil, why
		end
		local connection, is_there = socket.socket(ours), true
		-- Whether it was told lately that there is something to do, and whether there was more since.
		local is_told, is_more = false, false
		local function tell()
			is_told = is_more
			if not is_more then return end
			is_more = false
			connection:send(messages.framed("t"))
			socket.wake(tell, opts.now_ms() + TELL_MS)
		end
		local settling = {}
		--: is(settling, List(Function({ Boolean }, {})))
		local taking = {}
		--: is(taking, List(Function({ Boolean, Optional(String), Optional(Number), Optional(String) }, {})))
		local function ended()
			if not is_there then return end
			is_there = false
			socket.wake(tell, nil)
			connection:close()
			program.reap(pid, opts.now_ms() + LEAVE_MS, function() end)
			local all = settling
			settling = {}
			local coming = taking
			taking = {}
			for _, done in ipairs(all) do done(false) end
			for _, done in ipairs(coming) do done(false, nil, nil, nil) end
		end
		local trouble = nil
		--: is(trouble, Optional(String))
		local read = messages.reader()
		socket.watch(ours, function()
			local got = connection:recv(4096, 0)
			if not got then
				opts.log("the process that helps with " .. path .. " has ended, so this one does its work" .. (trouble and ": " .. trouble or ""))
				ended()
				return heard()
			end
			for _, message in ipairs(read(got.data)) do
				local kind, rest = message:sub(1, 1), message:sub(2)
				if kind == "e" then trouble = rest end
				if kind == "s" then
					local done = table.remove(settling, 1)
					if done then done(true) end
				end
				if kind == "c" or kind == "x" then
					local done = table.remove(taking, 1)
					if done and kind == "c" then done(true, rest:sub(1, 32), tonumber((rest:sub(33))), nil) end
					if done and kind == "x" then done(true, nil, nil, rest) end
				end
			end
			heard()
		end)
		local helper = { tidy = function()
				if not is_there then return end
				is_more = true
				if not is_told then tell() end
			end, settle = function(done)
				settling[#settling + 1] = done
				connection:send(messages.framed("s"))
			end, take = function(name, from, done)
				taking[#taking + 1] = done
				connection:send(messages.framed("c" .. name .. (from and "\0" .. from or "")))
			end, is_there = function() return is_there end, close = ended }
		--: is(helper, things.Helper)
		return helper
	end
	--: is_function(start, { String, Function({}, {}) }, { Optional(things.Helper), Optional(String) })

	return function(path)
		--: is(path, String)
		local keeper, is_closed = nil, false
		--: is(keeper, Optional(things.Keeper))
		local function work()
			local open = keeper
			local after = open and not is_closed and open.work(WORK_MS)
			if after then socket.wake(work, opts.now_ms() + after) end
		end
		local function later() if not is_closed then socket.wake(work, opts.now_ms()) end end
		-- The file has to be a store before somebody helps with it.
		local first, trouble = things.open({ library = opts.library, memory = opts.memory, path = path, random = opts.random, clock = opts.unix_time,
			now_ms = opts.now_ms, log = opts.log })
		if not first then return nil, trouble end
		local own = contents.open({ files = opts.files, memory = opts.memory, directory = path .. "-contents", random = opts.random, clock = opts.unix_time })
		local helper, problem = start(path, function()
			local open = keeper
			if open and not is_closed then
				open.notice()
				later()
			end
		end)
		if not helper then opts.log(problem or "") end
		local made, why = things.open({ library = opts.library, memory = opts.memory, path = path, random = opts.random, clock = opts.unix_time,
			now_ms = opts.now_ms, log = opts.log, contents = own, later = later, helper = helper })
		first.close()
		if not made then return nil, why end
		keeper = made
		if not helper then later() end
		local close = made.close
		made.close = function()
			is_closed = true
			socket.wake(work, nil)
			return close()
		end
		return made
	end
end
