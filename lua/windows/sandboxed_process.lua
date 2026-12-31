-- Starts the processes of sandboxed_process.process, on Windows: LuaJIT anew, in an AppContainer that is given nothing (data/c/win/source/locked.c). If Windows can't do that, none is started. docs/windows.md
--
--   locked({ c, memory, turns, root, random, notes, now_ms, log }) -> a sandboxed_process.process StartOther; as windows.system has them. notes: win_shut's
local lines = require("windows.starting")
local hash = require("web.hash")
local memories = require("bind.memory")
local message = require("sandboxed_process.message")
local opened = require("windows.file_handles")
local processes = require("sandboxed_process.process")
local streams_of = require("windows.streams")
local texts = require("windows.buffer_strings")
local turns_of = require("windows.event_loop")
local win = require("c.win")

local LOOK_MS = 10

--: Options = { c = win.Library, memory = memories.Memory, turns = turns_of.M, root = String, random_bytes = Function({ Number }, { String }), notes = String, now_ms = Function({}, { Number }), log = Function({ String }, {}) }

return function(opts)
	--: is(opts, Options)
	local c, memory, turns = opts.c, opts.memory, opts.turns
	local why_of, stream_of, line = texts(c, memory).why, streams_of(c, memory, turns), lines(c, memory, turns).line
	local may_read = false

	-- What the programs that it starts read of this one, for good, as access lists are the only way to say it.
	local function let_read()
		if may_read then return end
		may_read = true
		local ok, code = c.win_let_ours_read(opts.root)
		-- Where nobody but an administrator may change them, such as in Program Files, containers can read by themselves. Elsewhere it doesn't start.
		if not ok then opts.log("the list of who may read " .. opts.root .. " can't be changed: " .. why_of(code)) end
	end

	local function start(work)
		--: is(work, processes.SandboxedProcessOptions)
		let_read()
		local container, code = c.win_shut_tight("pdog.reads." .. hash.hex_from_bytes(opts.random_bytes(16)), opts.notes)
		if not container then return nil, "it can't be shut in: " .. why_of(code) end
		-- LuaJIT opens files by the names of Windows.
		local root = opts.root:sub(2)
		local words = { root .. "/lua/sandboxed_process/child_start.lua", root, work.module_folder_path:gsub("^/(%a:)", "%1"), work.module_name, "0", ("%d"):format(work.limits.max_memory_bytes), ("%d"):format(work.limits.max_shared_memory_bytes), work.limits.allows_jit and "1" or "0", ("%d"):format(#work.readable_file_paths) }
		-- Nothing gives these files to the container, as that would change their access lists. What it can't read, such as a font that only the user installed, has no size there.
		for _, path in ipairs(work.readable_file_paths) do words[#words + 1] = path:gsub("^/(%a:)", "%1") end
		for _, library in ipairs(work.libraries) do
			local name, path = library:match("^([^=]*)=(.*)$")
			if name and path then
				-- Beside the program, so nothing has let containers read it yet.
				local ok, why = c.win_let_ours_read(path:match("^(.*)/[^/]*$") or path)
				if not ok then opts.log("the list of who may read " .. path .. " can't be changed: " .. why_of(why)) end
				library = name .. "=" .. path:sub(2)
			end
			words[#words + 1] = library
		end
		local made, reason, wrong = nil, nil, nil --: is(made, Optional(win.win_program)); is(reason, Optional(Number)); is(wrong, Optional(String))
		local function begin(film)
			--: is(film, Optional(win.win_file))
			--: returns()
			made, reason = c.win_start_locked(opts.root .. "/bin/luajit.exe", line("luajit.exe", words), opts.root, container, film, work.limits.max_memory_bytes, work.limits.max_shared_memory_bytes)
		end
		if work.input_file then
			local lend = opened.lend_of(work.input_file)
			if lend then wrong = lend(begin) else wrong = "it isn't a file of this system" end
		else begin(nil) end
		-- What Windows keeps about a container is only needed to start it, so nothing is left if this program is ended.
		c.win_unshut(container)
		local program = made
		if not program then return nil, wrong or "it can't be shut in: " .. why_of(reason) end
		local pipe = c.win_program_stream(program, 0)
		if not pipe then
			c.win_program_close(program)
			return nil, "there is no memory for its pipe"
		end

		local stream, is_open, is_leaving, place_is_there = stream_of(pipe), true, false, false
		local spent = memory.Doubles(c.WIN_SPENT)
		local function close_all()
			if not is_open then return end
			is_open = false
			stream:close()
			c.win_program_close(program)
		end
		local other = { set_readable_handler = function(handler) stream:watch(handler, "read") end, read = function(max) return (stream:read(max)) end,
			-- Pipes have room for more than one message.
			write = function(bytes) stream:write(bytes) end, accept_message_attachments = function(kind)
				if kind ~= "p" then return kind ~= "r" or place_is_there end
				local was = place_is_there
				place_is_there = true
				return not was
			end, get_progress = function()
				if not is_open or not c.win_program_spent(program, spent) then return nil, 0 end
				return spent:get(0), spent:get(1)
			end, read_shared_memory = function(at, into) return is_open and c.win_place_read(program, at, into) ~= nil end, terminate_after = function(most_ms, told)
				if not is_open then return told("it was ended") end
				is_leaving = true
				local until_ms = opts.now_ms() + (most_ms or 0)
				local function look()
					local result = c.win_program_result(program)
					if result < 0 and opts.now_ms() < until_ms then return turns.wake(look, opts.now_ms() + LOOK_MS) end
					told(result < 0 and "it was ended" or result == 0 and "it ended" or ("it ended with code %d"):format(result))
					close_all()
				end
				look()
			end, close = function()
				if not is_leaving then close_all() end
			end } --: is(other, processes.ProcessHandle)
		return other, nil
	end
	--: is(start, processes.StartProcess)
	return start
end
