-- The process of linux.terminal_keeper: LuaJIT, started anew. It is outside (sandbox.lua) and nothing checks it, so it only puts together what others do.
-- linux.terminal_keepers starts it, with these arguments:
--
--   terminal_keeper_start.lua ROOT DIRECTORY HISTORY_BYTES LEAVE_MS: descriptor 3 is a socket to who started it, which hears one message
local root, directory, history_bytes, leave_ms = ...

local modules = dofile(root .. "/lua/sandbox.lua").modules(root .. "/lua/")
modules.install()
local sys = dofile(root .. "/lua/linux.lua")({ root = root, only_c = true, process_name = require("everything.starting.process_names").name("linux/terminal_keeper_start") })
local messages = require("things.messages")
local socket = require("linux.sockets")(sys.c, sys.memory, function() end)
local own = socket.socket(assert((sys.c.dup(3))))
local ok, why = pcall(require("linux.terminal_keeper"), { c = sys.c, memory = sys.memory, directory = directory, history_bytes = tonumber(history_bytes), leave_ms = tonumber(leave_ms),
	say = function(word)
		own:send(messages.framed(word))
		own:close()
	end })
if not ok then own:send(messages.framed(tostring(why))) end
