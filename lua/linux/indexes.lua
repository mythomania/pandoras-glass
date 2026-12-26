-- The files in which what is known about things is filed (finding.filed), with one process that does the work for all of them (finding.filing).
--
--   indexes({ c, memory, architecture, root, socket, now_ms, log }) -> { open, close }
--   open(path) -> a finding.filing Filed. The file is made once something is filed, its directory isn't. Whoever has the file can read what is in it: so the directory has to be its user's alone, and no
--     backup needs it
--   close(): the process ends. If it ends by itself, it's started again for the next question
local filing = require("finding.filing")
local libc = require("c.libc")
local memories = require("bind.memory")
local programs = require("linux.programs")
local results = require("results")
local sockets = require("linux.sockets")
local telling = require("finding.telling")

local ROOM = 65536
-- How long the process has to end by itself.
local LEAVE_MS = 2000
-- After it has ended without having been told to, the next one isn't started before that.
local AGAIN_MS = 5000

--: Options = { c = libc.Library, memory = memories.Memory, architecture = String, root = String, socket = sockets.M, now_ms = Function({}, { Number }), log = Function({ String }, {}) }
--: Question = { text = String, told = results.Told(List(String)), is_over = Boolean }

return function(opts)
	--: is(opts, Options)
	local c, socket = opts.c, opts.socket
	local program = programs({ c = c, memory = opts.memory, architecture = opts.architecture, root = opts.root, socket = socket, now_ms = opts.now_ms })
	local urgent, waiting, asked, connection, pid, is_closed, ended_at = {}, {}, nil, nil, nil, false, nil
	--: is(urgent, List(Question)); is(waiting, List(Question)); is(asked, Optional(Question)); is(connection, Optional(sockets.Socket)); is(pid, Optional(Number)); is(ended_at, Optional(Number)); is(is_closed, Boolean)
	local next_one

	local function tell(one, answer)
		--: is(one, Question); is(answer, results.Result(List(String)))
		if one.is_over then return end
		one.is_over = true
		one.told(answer)
	end
	--: is_function(tell, { Question, results.Result(List(String)) }, {})

	local function ended()
		local own, process, question = connection, pid, asked
		connection, pid, asked = nil, nil, nil
		if own then own:close() end
		if process then program.reap(process, opts.now_ms() + LEAVE_MS, function() end) end
		if question then tell(question, { is = "not now", why = "the process that looks into the index has ended", again_in_ms = AGAIN_MS }) end
	end
	--: is_function(ended, {}, {})

	local function start()
		local ours, theirs, reason = c.socketpair(c.AF_UNIX, c.SOCK_STREAM + c.SOCK_CLOEXEC, 0)
		if not ours or not theirs then return "cannot make sockets: " .. (reason and c.strerror(reason) or "") end
		local made, why = program.start({ opts.root .. "/lua/finding/filing_start.lua", opts.root, ("%d"):format(c.getpid()) }, nil, theirs)
		c.close(theirs)
		if not made then
			c.close(ours)
			return why or "it can't be started"
		end
		local own, read = socket.socket(ours), telling.reader()
		connection, pid = own, made
		socket.watch(ours, function()
			local got = own:recv(ROOM, 0)
			if not got then
				opts.log("the process that looks into the index has ended")
				ended_at = opts.now_ms()
				ended()
				return next_one()
			end
			for _, message in ipairs(read(got.data)) do
				local question = asked
				asked = nil
				if question then tell(question, results.done(telling.unpacked(message))) end
			end
			next_one()
		end)
		return nil
	end
	--: is_function(start, {}, { Optional(String) })

	-- One question at a time: so it reads all of it before it answers, and neither side waits for the other with a full socket. Those for which somebody waits come first.
	next_one = function()
		while not asked do
			local one = table.remove(urgent, 1) or table.remove(waiting, 1)
			if not one then return end
			if one.is_over then continue end
			local why = is_closed and "it's closed" or nil
			if not why and not connection then
				local at = ended_at
				if at and opts.now_ms() - at < AGAIN_MS then why = "the process that looks into the index has ended" else why = start() end
			end
			local own = connection
			if why or not own then tell(one, { is = "not now", why = why or "", again_in_ms = AGAIN_MS })
			else
				asked = one
				if not own:send(telling.packed({ one.text })) then ended() end
			end
		end
	end
	--: is_function(next_one, {}, {})

	local function ask(question, is_urgent, told)
		--: is(question, List(String)); is(is_urgent, Boolean); is(told, results.Told(List(String)))
		local one = { text = telling.packed(question), told = told, is_over = false } --: is(one, Question)
		if is_urgent then urgent[#urgent + 1] = one else waiting[#waiting + 1] = one end
		socket.wake(next_one, opts.now_ms())
		return { stop = function() if one ~= asked then tell(one, { is = "stopped" }) end end }
	end
	--: is(ask, filing.Ask)
	return { open = function(path)
		--: is(path, String)
		return filing.file(ask, path)
	end, close = function()
		is_closed = true
		ended()
	end }
end
