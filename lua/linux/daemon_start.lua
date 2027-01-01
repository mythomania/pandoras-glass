-- The process of linux.daemon: LuaJIT, started anew. It is outside (sandbox.lua) and only names are checked in it, so it only puts together what others do.
-- linux.daemon_launcher starts it, with these arguments:
--
--   daemon_start.lua ROOT KEEPS DIRECTORY LEAVE_MS [NUMBER ...]: descriptor 3 is a socket to who started it, which hears one message
-- What is started has to require all that it will ever need at once: the files can belong to a later version by the time that it would load more.
local root, keeps, directory, stays_ms = ...
local numbers = {}
for i = 5, select("#", ...) do numbers[i - 4] = tonumber((select(i, ...))) end

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys = dofile(root .. "/lua/linux.lua")({ root = root, only_c = true, process_name = require("pdog.startup.process_names").name(keeps == "programs" and "linux/process_daemon" or "linux/terminal_daemon") })
local messages = require("object_store.length_prefixed_messages")
local socket = require("linux.sockets").create_socket_event_loop(sys.c, sys.memory, function() end)
local own = socket.socket_from_descriptor(require("linux.started_process").duplicate_inherited_socket(sys.c))
local keeper = keeps == "programs" and require("linux.process_daemon") or require("linux.terminal_daemon")
local ok, why = pcall(keeper, sys.c, sys.memory, { private_directory = directory, stays_ms = tonumber(stays_ms), keeper_numbers = numbers }, function(word)
	own:send(messages.encode_message(word))
	own:close()
end)
if not ok then own:send(messages.encode_message(tostring(why))) end
