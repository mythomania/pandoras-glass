-- For lua/pdog_tests/commands_test.lua and lua/pdog_tests/by_hand/commands_test.lua: running programs, and a directory for them that goes with the test.
--
--   running_programs(support) -> programs(walled) -> commands, a place in the directory, done(program, call, how, input), finish(is_done), the directory. walled: shut in by bwrap
--     open(commands, name, variable) -> the program
--     each(tests) -> the same tests, each of which takes its directories away
local runner = require("linux.commands")

return function(support)
	local directories = {}
	local function programs(walled)
		local problems = {}
		local sockets = support.connections(function(text) problems[#problems + 1] = text end)
		local bwrap = walled and support.program("BWRAP", "bwrap")
		local directory = support.directory()
		directories[#directories + 1] = directory
		local commands = runner.create_command_runner({ c = support.libc, memory = support.memory, socket_event_loop = sockets, now_ms = support.now_ms,
			environment = { "HOME=" .. directory.path, "LC_ALL=C", "GIT_CONFIG_NOSYSTEM=1", "PATH=/nonexistent" },
			sandbox = walled and { bubblewrap_path = bwrap, always_readable_paths = { "/nix/store", "/usr", "/lib", "/lib64", "/bin", "/etc" } } or nil })
		local function finish(is_done)
			local last = support.now_ms() + 20000
			while not is_done() do
				assert(support.now_ms() < last, "it doesn't end")
				sockets.wait_for_events(100)
				assert(#problems == 0, problems[1])
			end
		end
		-- Runs it to its end, and returns what it wrote, what it said and how it ended.
		local function done(program, call, how, input)
			local got, said, ending = {}, {}, nil
			how.accepts_input = input ~= nil
			local run, why, refusal = program:run(call, how, { on_output = function(bytes) got[#got + 1] = bytes end, on_stderr = function(bytes) said[#said + 1] = bytes end, on_exit = function(e) ending = e end })
			if not run then return nil, why, refusal end
			if input then
				run:write(input)
				run:finish_input()
			end
			finish(function() return ending end)
			return table.concat(got), table.concat(said), ending
		end
		return commands, commands.create_path_capability(directory.path, "write"), done, finish, directory
	end

	local function open(commands, name, variable)
		-- What it's called decides what many programs do, so not where a link leads.
		return assert(commands.open(assert(support.files.realpath(support.program(variable, name))):match("^.*/") .. name))
	end

	local function each(tests)
		local all = {}
		for name, test in pairs(tests) do
			all[name] = function()
				local ok, trouble = xpcall(test, support.traceback)
				for _, directory in ipairs(directories) do directory.remove() end
				directories = {}
				if not ok then error(trouble, 0) end
			end
		end
		return all
	end
	return programs, open, each
end
