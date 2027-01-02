-- Implements the start_process function of sandboxed_process.process on Windows: starts LuaJIT in an AppContainer without any capabilities
-- (data/c/win/source/locked.c). If Windows can't create the sandbox, no process is started. See docs/windows.md.
local process_starters = require("windows.starting")
local hash = require("web.hash")
local memories = require("bind.memory")
local message = require("sandboxed_process.message")
local file_handles = require("windows.file_handles")
local sandboxed_processes = require("sandboxed_process.process")
local stream_factories = require("windows.streams")
local buffer_strings = require("windows.buffer_strings")
local event_loops = require("windows.event_loop")
local win = require("c.win")

local POLL_INTERVAL_MS = 10

-- container_records_path: The folder where containers are recorded, so that windows.system can remove them after a crash.
--: SandboxedProcessDependencies = { c = win.Library, memory = memories.Memory, event_loop = event_loops.WindowsEventLoop, root = String, random_bytes = Function({ Number }, { String }), container_records_path = String, now_ms = Function({}, { Number }), log = Function({ String }, {}) }
--: is_data_type(SandboxedProcessDependencies)

return function(dependencies)
	--: is(dependencies, SandboxedProcessDependencies)
	--: returns(sandboxed_processes.StartProcess)
	local c, memory, event_loop = dependencies.c, dependencies.memory, dependencies.event_loop
	local error_message_from_code, create_stream, format_command_line = buffer_strings(c, memory).error_message_from_code, stream_factories(c, memory, event_loop), process_starters(c, memory, event_loop).format_command_line
	local has_granted_read_access = false

	-- Permanently allows sandboxed processes to read the folder of this program. Windows only supports this with access control lists.
	local function grant_read_access()
		if has_granted_read_access then return end
		has_granted_read_access = true
		local has_succeeded, error_code = c.win_let_ours_read(dependencies.root)
		-- Containers can already read folders such as Program Files, whose access control lists only administrators can change. In other
		-- folders, the process won't start.
		if not has_succeeded then dependencies.log("the list of who may read " .. dependencies.root .. " can't be changed: " .. error_message_from_code(error_code)) end
	end

	local function start_process(options)
		--: is(options, sandboxed_processes.SandboxedProcessOptions)
		grant_read_access()
		local container, error_code = c.win_shut_tight("pdog.reads." .. hash.hex_from_bytes(dependencies.random_bytes(16)), dependencies.container_records_path)
		if not container then return nil, "it can't be shut in: " .. error_message_from_code(error_code) end
		-- LuaJIT needs native paths: "C:/…" instead of "/C:/…".
		local root = dependencies.root:sub(2)
		local arguments = { root .. "/lua/sandboxed_process/child_start.lua", root, options.module_folder_path:gsub("^/(%a:)", "%1"), options.module_name, "0", ("%d"):format(options.limits.max_memory_bytes), ("%d"):format(options.limits.max_shared_memory_bytes), options.limits.allows_jit and "1" or "0", ("%d"):format(#options.readable_file_paths) }
		-- The container gets no access to these files, because that would change their access control lists. Files that it can't read, such
		-- as fonts that were installed only for this user, have no size there.
		for _, file_path in ipairs(options.readable_file_paths) do arguments[#arguments + 1] = file_path:gsub("^/(%a:)", "%1") end
		for _, library in ipairs(options.libraries) do
			local name, library_path = library:match("^([^=]*)=(.*)$")
			if name and library_path then
				-- The library isn't in the folder that grant_read_access includes.
				local has_succeeded, access_error_code = c.win_let_ours_read(library_path:match("^(.*)/[^/]*$") or library_path)
				if not has_succeeded then dependencies.log("the list of who may read " .. library_path .. " can't be changed: " .. error_message_from_code(access_error_code)) end
				library = name .. "=" .. library_path:sub(2)
			end
			arguments[#arguments + 1] = library
		end
		local win_program, start_error_code, error_message = nil, nil, nil --: is(win_program, Optional(win.win_program)); is(start_error_code, Optional(Number)); is(error_message, Optional(String))
		local function start_with_input(input_file)
			--: is(input_file, Optional(win.win_file))
			--: returns()
			win_program, start_error_code = c.win_start_locked(dependencies.root .. "/bin/luajit.exe", format_command_line("luajit.exe", arguments), dependencies.root, container, input_file, options.limits.max_memory_bytes, options.limits.max_shared_memory_bytes)
		end
		if options.input_file then
			local access_handle = file_handles.find_handle_access(options.input_file)
			if access_handle then error_message = access_handle(start_with_input) else error_message = "it isn't a file of this system" end
		else start_with_input(nil) end
		-- Windows only needs the container's profile to start the process. Removing it now ensures that nothing is left if this program
		-- crashes.
		c.win_unshut(container)
		local running_program = win_program
		if not running_program then return nil, error_message or "it can't be shut in: " .. error_message_from_code(start_error_code) end
		local pipe = c.win_program_stream(running_program, 0)
		if not pipe then
			c.win_program_close(running_program)
			return nil, "there is no memory for its pipe"
		end

		local pipe_stream, is_open, is_terminating, has_shared_memory = create_stream(pipe), true, false, false
		local resource_usage = memory.Doubles(c.WIN_SPENT)
		local function close_process()
			if not is_open then return end
			is_open = false
			pipe_stream:close()
			c.win_program_close(running_program)
		end
		local process_handle = { set_readable_handler = function(handler) pipe_stream:watch(handler, "read") end, read = function(max_byte_count) return (pipe_stream:read(max_byte_count)) end,
			-- The buffer of the pipe has room for more than one message.
			write = function(bytes) pipe_stream:write(bytes) end, accept_message_attachments = function(message_type)
				if message_type ~= "p" then return message_type ~= "r" or has_shared_memory end
				local had_shared_memory = has_shared_memory
				has_shared_memory = true
				return not had_shared_memory
			end, get_progress = function()
				if not is_open or not c.win_program_spent(running_program, resource_usage) then return nil, 0 end
				return resource_usage:get(0), resource_usage:get(1)
			end, read_shared_memory = function(offset, buffer) return is_open and c.win_place_read(running_program, offset, buffer) ~= nil end, terminate_after = function(max_wait_ms, callback)
				if not is_open then return callback("it was ended") end
				is_terminating = true
				local timeout_at_ms = dependencies.now_ms() + (max_wait_ms or 0)
				local function check_exit()
					local exit_code = c.win_program_result(running_program)
					if exit_code < 0 and dependencies.now_ms() < timeout_at_ms then return event_loop.schedule(check_exit, dependencies.now_ms() + POLL_INTERVAL_MS) end
					callback(exit_code < 0 and "it was ended" or exit_code == 0 and "it ended" or ("it ended with code %d"):format(exit_code))
					close_process()
				end
				check_exit()
			end, close = function()
				if not is_terminating then close_process() end
			end } --: is(process_handle, sandboxed_processes.ProcessHandle)
		return process_handle, nil
	end
	--: is(start_process, sandboxed_processes.StartProcess)
	return start_process
end
