-- The terminals of this process: lua/pdog_tests/terminal_checks.lua. Those that another process keeps are in lua/pdog_tests/by_hand/terminals_test.lua.
local neighbors = require("pdog_tests.neighbors")
local support = ...
local checks = support.load("terminal_checks.lua")

local IMPLS = {}
function IMPLS.here(world)
	local bash = world.need("bash", "BASH_PROGRAM")
	local watching = require("linux.watcher").create_watcher({ c = support.libc, memory = support.memory, socket_event_loop = world.sockets })
	local start = require("linux.terminal_programs").create_terminal_process_starter({ c = support.libc, memory = support.memory, socket_event_loop = world.sockets, now_ms = world.tools.now_ms, watch_process = watching.watch_process })
	local terminals, close = require("terminals.local_terminals").new({ start = start, event_loop = world.tools, environment = checks.environment(world, bash), history_bytes = 4 * 1048576, on_terminal_count_changed = nil })
	return { terminals = terminals, bash = bash, close = close }
end

return neighbors.each(support, IMPLS, checks.checks)
