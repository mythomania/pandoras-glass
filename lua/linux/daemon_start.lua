-- The main file of a daemon (linux.daemon), which linux.daemon_launcher starts as a new LuaJIT process. It runs outside of the sandbox
-- (sandbox.lua) and isn't type-checked, so it only connects other modules.
--
--   daemon_start.lua ROOT KEPT_ITEMS DAEMON_FOLDER_PATH EXIT_WHEN_IDLE_MS MAX_KEPT_BYTES
--
-- KEPT_ITEMS: "programs" or "terminals". Descriptor 3 is a socket to the process that started this one. It gets one message: empty if a
-- daemon accepts connections, or an error message.
--
-- Everything that the daemon ever needs has to be required at the start, because the files can be those of a later version afterwards.
local root, kept_items, daemon_folder_path, exit_when_idle_ms, max_kept_bytes = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local system = dofile(root .. "/lua/linux.lua")({ root = root, only_c = true, process_name = require("pdog.startup.process_names").name(kept_items == "programs" and "linux/process_daemon" or "linux/terminal_daemon") })
local length_prefixed_messages = require("object_store.length_prefixed_messages")
-- Nobody reads the errors of handlers.
local socket_event_loop = require("pdog.startup.socket_event_loop_implementation").create_socket_event_loop(system.c, system.memory, function() end)
local start_socket = socket_event_loop.socket_from_descriptor(require("linux.process_startup").duplicate_inherited_socket(system.c))
local run_daemon = kept_items == "programs" and require("linux.process_daemon").run_process_daemon or require("linux.terminal_daemon").run_terminal_daemon
local has_succeeded, run_error = pcall(run_daemon, system.c, system.memory, socket_event_loop, { daemon_folder_path = daemon_folder_path, exit_when_idle_ms = tonumber(exit_when_idle_ms), max_kept_bytes = tonumber(max_kept_bytes) }, function(error_message)
	start_socket:send(length_prefixed_messages.encode_message(error_message == "" and "unknown error" or error_message or ""))
	start_socket:close()
end)
if not has_succeeded then start_socket:send(length_prefixed_messages.encode_message(tostring(run_error))) end
