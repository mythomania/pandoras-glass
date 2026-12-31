-- worker_process.lua, on Windows: the stream is the other process' standard input and output.
--
--   companions.new({ c, memory, turns, root, now_ms }) -> start; as windows.system has them
--   companions.inside(c, memory, root) -> an Inside; root: as windows.system has it
local worker_processes = require("worker_process")
local files_of = require("windows.files")
local folders = require("folders.disk_folder")
local memories = require("bind.memory")
local net_streams = require("net.streams")
local starting = require("windows.starting")
local streams = require("windows.streams")
local turns_of = require("windows.event_loop")
local watching = require("windows.file_watcher")
local win = require("c.win")

local LEAVE_MS, LOOK_MS = 2000, 10
-- What is kept of what it writes to its standard error (bytes).
local MOST_SAID = 4096

--: Options = { c = win.Library, memory = memories.Memory, turns = turns_of.M, root = String, now_ms = Function({}, { Number }), log = Function({ String }, {}) }

local M = {}

function M.new(opts)
	--: is(opts, Options)
	local c, turns = opts.c, opts.turns
	-- LuaJIT opens files by the names of Windows.
	local root = opts.root:sub(2)
	local start_program = starting(c, opts.memory, turns).program

	local Other = {}
	Other.__index = Other
	function Other:read(max)
		--: is(max, Number)
		return self.program.from:read(max)
	end
	function Other:write(data)
		--: is(data, String)
		return self.program.to:write(data)
	end
	function Other:watch(handler, mode)
		--: is(handler, Optional(Function({}, {})))
		--: is(mode, Optional(String))
		--: returns()
		self.program.from:watch(mode ~= "write" and handler or nil, "read")
		self.program.to:watch((mode == "write" or mode == "both") and handler or nil, "write")
	end
	function Other:close()
		if not self.is_open then return end
		self.is_open = false
		local program, leave_at = self.program, opts.now_ms() + LEAVE_MS
		program.from:close()
		program.to:close()
		local function look()
			if c.win_program_result(program.own) < 0 and opts.now_ms() < leave_at then return turns.wake(look, opts.now_ms() + LOOK_MS) end
			program.close()
		end
		look()
	end
	--: extends(Other, net_streams.Stream)

	local function start(file, arguments)
		--: is(file, String); is(arguments, List(String))
		local words = { root .. "/lua/" .. file, root, "1" }
		if file:find("^start=") then words[1], words[2] = root .. "/lua/pdog/start.lua", file end
		for _, one in ipairs(arguments) do words[#words + 1] = one end
		local program, why = start_program({ path = opts.root .. "/bin/luajit.exe", words = words, directory = opts.root, environment = nil, container = nil, most_bytes = nil, pipes = c.WIN_PIPES_FOR_US })
		if not program then return nil, why end
		local said = ""
		program.said:watch(function()
			local piece = program.said:read(MOST_SAID)
			if piece then
				said = (said .. piece):sub(-MOST_SAID)
				return
			end
			program.said:watch(nil)
			if said ~= "" then opts.log(file .. ": " .. said) end
		end)
		return setmetatable({ program = program, is_open = true }, Other), nil
	end
	--: is(start, worker_processes.StartWorkerProcess)
	return start
end

function M.inside(c, memory, root)
	--: is(root, String)
	--: is(c, win.Library)
	--: is(memory, memories.Memory)
	local turns = turns_of(c, function(why) error(why, 0) end)
	local stream, files = streams(c, memory, turns), files_of(c, memory)
	local from, to = c.win_parent(0), c.win_parent(1)
	if not from or not to then return nil end
	local reads, writes = stream(from), stream(to)
	local Parent = {}
	Parent.__index = Parent
	function Parent:read(max)
		--: is(max, Number)
		return self.reads:read(max)
	end
	function Parent:write(data)
		--: is(data, String)
		return self.writes:write(data)
	end
	function Parent:watch(handler, mode)
		--: is(handler, Optional(Function({}, {})))
		--: is(mode, Optional(String))
		self.reads:watch(mode ~= "write" and handler or nil, "read")
		self.writes:watch((mode == "write" or mode == "both") and handler or nil, "write")
	end
	function Parent:close()
		self.reads:close()
		self.writes:close()
	end
	--: extends(Parent, net_streams.Stream)
	-- TODO: SetPriorityClass with PROCESS_MODE_BACKGROUND_BEGIN
	local start = M.new({ c = c, memory = memory, turns = turns, root = root, now_ms = c.win_now_ms, log = function(_) end })
	local context = { create_disk_folders = function(is_low)
		--: is(is_low, Boolean)
		local disk = folders({ is_low_priority = is_low, start_worker_process = start, schedule = turns.wake, now_ms = c.win_now_ms, watch_folder = watching({ c = c, memory = memory, turns = turns }) })
		return { get_folder = disk.get_folder, close = disk.close }
	end, lower_priority = function() end, memory = memory, files = files.on_disk, random_bytes = files.random, now_ms = c.win_now_ms, now_unix_seconds = c.win_unix_time, wait = turns.wait, schedule = turns.wake,
		parent_stream = setmetatable({ reads = reads, writes = writes }, Parent) }
	--: is(context, worker_processes.WorkerContext)
	return context
end

return M
