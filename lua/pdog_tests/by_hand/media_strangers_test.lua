-- A program that is given a file from a stranger and doesn't end: it is ended. It runs shut in by bubblewrap, which BWRAP names.
local neighbors = require("pdog_tests.neighbors")
local workshops = require("media.media_tool_sandbox")
local support = ...
local eq = support.eq

local function shop(world, name, variable, own)
	own = own or world.directory()
	return workshops.create_tool_sandbox({ event_loop = world.tools, program = assert(world.shut_in_commands().open(world.need(name, variable))), path_capability = world.shut_in_commands().create_path_capability(own.path, "write"), folder = world.folder(own.path), environment = {} })
end

local T = {}

function T.one_that_stands_still(world)
	local own = shop(world, "cat", "CAT")
	own.max_duration_seconds = 0.3
	local result = world.ask(function(told) return workshops.run_in_temporary_folder(own, {}, function(bench) bench.run_tool({ program = "cat", arguments = { "-", "/dev/zero" }, path_capabilities = {} }, nil, function() end) end, told) end)
	eq(result.discriminator, "failed")
	assert(result.error_message:find("took longer than", 1, true), result.error_message)
end

return neighbors.each(support, { shut_in = function() end }, T)
