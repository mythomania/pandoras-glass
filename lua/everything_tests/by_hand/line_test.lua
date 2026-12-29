-- The line between a page and the computer (page/line.js, web.line), in Node with a clock and a network made up here.
-- SEED: the first random run. COUNT: how many.
local support = ...

-- Seconds
local LONGEST = 100

local T = {}

-- Runs a program of data/tests/page/ with the page that lua/annotated_lua/page.lua makes for lua/everything_tests/page/things.lua. more(folder) -> its other arguments
local function run(name, more)
	local node, directory = support.program("NODE", "node"), support.directory()
	local at = directory.path
	local ok, why = pcall(function()
		local built, said = support.run(LONGEST, support.root .. "/bin/everything", "start=annotated_lua.run", "page.lua", at .. "/page", "handed=lua/everything_tests/page/things.lua:Handed")
		if not built then error(said, 0) end
		directory.write("page/package.json", '{ "type": "module" }')
		local passed, printed = support.run(LONGEST, node, support.root .. "/data/tests/page/" .. name, at .. "/page", unpack(more(at)))
		if not passed then error(printed, 0) end
	end)
	directory.remove()
	if not ok then error(why, 0) end
end

function T.what_a_page_does_when_the_computer_says_exactly_this() run("line_cases.mjs", function() return {} end) end

function T.nothing_is_lost_silently_or_done_twice_over_a_network_that_breaks()
	local first = support.setting("SEED", 1)
	run("line_random.mjs", function(at) return { at .. "/handed.lua", tostring(first), tostring(first + support.setting("COUNT", 100) - 1) } end)
end

return T
