-- The terminals of this process: lua/everything_tests/terminal_checks.lua. Those that another process keeps are in lua/everything_tests/by_hand/terminals_test.lua.
local neighbors = require("everything_tests.neighbors")
local support = ...
local checks = support.load("terminal_checks.lua")

local IMPLS = {}
function IMPLS.here(world)
	local bash = world.need("bash", "BASH_PROGRAM")
	local watching = require("linux.watching")({ c = support.libc, memory = support.memory, socket = world.sockets })
	local start = require("linux.terminal_programs")({ c = support.libc, memory = support.memory, socket = world.sockets, now_ms = world.tools.now_ms, watch = watching.process })
	local terminals, close = require("terminals.kept").new({ start = start, tools = world.tools, environment = checks.environment(world, bash), history_bytes = 4 * 1048576, changed = nil })
	return { terminals = terminals, bash = bash, close = close }
end

return neighbors.each(support, IMPLS, checks.checks)
