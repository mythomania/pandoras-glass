-- The terminals that a process of its own keeps: lua/pdog_tests/terminal_checks.lua, and what becomes of them when either side ends. It takes long as each test starts such a process and waits for its end.
local neighbors = require("pdog_tests.neighbors")
local results = require("results")
local using = require("terminals.terminal_automation")
local support = ...
local checks = support.load("terminal_checks.lua")
local own_environment, run, screen_with, type_text = checks.environment, checks.run, checks.screen_with, checks.type_text

local IMPLS = {}

-- In a process of its own, which goes on without this one.
local function reach_keeper(world, directory, environment)
	local watching = require("linux.watcher").create_watcher({ c = support.libc, memory = support.memory, socket_event_loop = world.sockets })
	local reach = require("linux.daemon_launcher").create_daemon_connector({ c = support.libc, memory = support.memory, architecture = support.architecture, root = support.root, socket_event_loop = world.sockets, now_ms = world.tools.now_ms }, watching.watch_process, "terminals",
		{ daemon_folder_path = directory, exit_when_idle_ms = 300, max_kept_bytes = 4 * 1048576 })
	local list = {}
	for i, entry in ipairs(environment) do list[i] = { name = entry:match("^[^=]+"), value = entry:match("=(.*)$") } end
	local reach_broken, cut, mend = world.breakable(reach)
	local terminals, close = require("terminals.client")({ tools = world.tools, reach = reach_broken, environment = list })
	return { terminals = terminals, cut = cut, mend = mend, close = function()
		close()
		watching.close()
	end }
end
-- Until nothing of it is left.
local function end_keeper(world, directory, own)
	for _, one in ipairs(world.value(own.terminals.list)) do
		world.value(one.kill_process)
		world.run(function() return world.ask(one.remove).discriminator == "done" end)
	end
	own.close()
	world.run(function() return not support.files.find_file_type(directory .. "/socket") end)
end

function IMPLS.kept_by_another_process(world)
	local bash, directory = world.need("bash", "BASH_PROGRAM"), world.directory().path
	local own = reach_keeper(world, directory, own_environment(world, bash))
	return { terminals = own.terminals, bash = bash, close = function() end_keeper(world, directory, own) end, directory = directory, cut = own.cut, mend = own.mend }
end

local tests = neighbors.each(support, IMPLS, checks.checks)

local function with_keeper(check)
	return function()
		local world = neighbors.new(support)
		local bash, directory = world.need("bash", "BASH_PROGRAM"), world.directory().path
		local environment = own_environment(world, bash)
		local function reach() return reach_keeper(world, directory, environment) end
		local ok, trouble = xpcall(function() check(world, { bash = bash }, reach) end, support.traceback)
		end_keeper(world, directory, reach())
		world.close()
		if not ok then error(trouble, 0) end
	end
end

-- What becomes of it when this program ends and is started again: nothing. Another one can look at the same time.
tests.goes_on_without_who_started_it = with_keeper(function(world, impl, reach)
	local one = reach()
	impl.terminals = one.terminals
	local own = run(world, impl, [=[seq 1 50; echo ready; read x; echo "got:$x"; read y]=])
	screen_with(world, own, "ready")
	one.close()
	local two, three = reach(), reach()
	local list = world.value(two.terminals.list)
	support.eq(#list, 1)
	screen_with(world, list[1], "ready")
	type_text(world, list[1], "still there\n")
	screen_with(world, world.value(three.terminals.list)[1], "got:still there")
	support.eq(#world.value(function(told) return results.list_all_ignoring_data_losses(list[1].history.list_lines, told) end) > 40, true)
	two.close()
	three.close()
end)

tests.goes_on_after_a_break = with_keeper(function(world, impl, reach)
	local one = reach()
	impl.terminals = one.terminals
	local own = run(world, impl, [=[echo ready; read x; echo "got:$x"; read y]=])
	local heard, last = {}, nil
	local following = own.follow({ on_started = function(gap) heard[#heard + 1] = "started " .. tostring(gap.can_have_missed_events) end, on_interrupted = function() heard[#heard + 1] = "interrupted" end,
		on_event = function(happening) if happening.discriminator == "seen" then last = happening.screen end end })
	world.run(function() return last and #using.find_text(last, "ready") > 0 end)
	local result
	own.type_text({ text = "typed\n" }, function(told) result = told end)
	one.cut()
	world.run(function() return result and #heard == 2 end)
	-- It can have arrived.
	support.eq(result.discriminator, "unclear")
	support.eq(world.ask(own.read_screen).discriminator, "not now")
	one.mend()
	world.run(function() return #heard == 3 end)
	support.eq(table.concat(heard, " "), "started false interrupted started true")
	support.eq(world.value(own.read_screen).columns, 40)
	following.cancel()
	one.close()
end)

tests.says_so_when_what_kept_it_has_ended = with_keeper(function(world, impl, reach)
	local one = reach()
	impl.terminals = one.terminals
	local own = run(world, impl, [=[echo $PPID; echo ready; read x]=])
	local last
	own.follow({ on_started = function() end, on_interrupted = function() end, on_event = function(happening) if happening.discriminator == "seen" then last = happening.screen end end })
	world.run(function() return last and #using.find_text(last, "ready") > 0 end)
	support.libc.kill(tonumber(using.text_from_row(last.rows[1])), support.libc.SIGKILL)
	world.run(function() return last.ending end)
	support.eq(last.ending.discriminator, "unclear")
	support.eq(#using.find_text(last, "ready"), 1)
	support.eq(world.ask(function(told) return own.type_text({ text = "a" }, told) end).discriminator, "failed")
	-- Another one has begun, with nothing in it.
	support.eq(#world.value(one.terminals.list), 0)
	one.close()
end)

return tests
