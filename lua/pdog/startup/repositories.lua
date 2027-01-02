-- What the folders of this computer are told of their repositories (pdog.repository_signs), by the version control systems that are installed.
--
--   repositories({ path_of, log }, file_system, event_loop, get_environment_variable, installed_programs, create_command_runner) -> a Following; nil on a system that doesn't say which programs it has, or can't run them
--     path_of(at): the path of a folder of the disk, or nil.
--
-- Each system is one line in `systems` below: a repositories.folder_state. Git is the only one so far.
-- A repository can come from anybody, and its own settings can make git start programs. So git is always shut in here: it reads the repository, the person's own settings
-- for git and the system's programs, writes nowhere and has no network. Where nothing can shut it in (no bwrap), it isn't run, and folders have no signs.
-- A folder is read when its view asks, never before the view has its list; what was told last stays until the next reading is complete.
local file_systems = require("files.file_system")
local results = require("results")
local abilities = require("computer.platform_interface")
local repository_signs = require("pdog.repository_signs")
local installs = require("commands.installed_programs")
local running = require("commands.process_runner")
local folder_state = require("repositories.folder_state")
local git_folder_state = require("repositories.git_folder_state")

-- What git gets of this program's environment: where the person's settings for it are, and how it's to write.
local HANDED = { "HOME", "XDG_CONFIG_HOME", "PATH", "LANG", "LC_ALL" }
-- A status that takes longer is given up.
local MAX_SECONDS = 120
-- What is read is told to the view at most this often.
local TOLD_MS = 100

--: Options = { path_of = Function({ String }, { Optional(String) }), log = Function({ String }, {}) }
--: is_data_type(Options)

return function(o, file_system, event_loop, get_environment_variable, installed_programs, create_command_runner)
	--: is(o, Options)
	--: is(file_system, file_systems.FileSystem); is(event_loop, results.EventLoop); is(get_environment_variable, Function({ String }, { Optional(String) })); is(installed_programs, Optional(installs.InstalledPrograms)); is(create_command_runner, Optional(Function({ Optional(String) }, { running.ProgramOpener })))
	local installed = installed_programs
	if not installed then return nil end
	local commands = create_command_runner
	if not commands then return nil end
	local environment = {}
	for _, name in ipairs(HANDED) do
		local value = get_environment_variable(name)
		if value then environment[#environment + 1] = name .. "=" .. value end
	end
	local confined, confiner = nil, nil --: is(confined, Optional(running.ProgramOpener)); is(confiner, Optional(String))
	local function start_git()
		--: returns(Optional(git_folder_state.GitRunConfiguration))
		local wall, path = installs.find_program_path(installed, "bwrap"), installs.find_program_path(installed, "git")
		if not wall or not path then return nil end
		local kept = wall == confiner and confined or commands(wall)
		confined, confiner = kept, wall
		-- The path of a program that is shut in is looked up inside: a link from a folder that isn't there leads nowhere.
		local program = kept.open(file_system.realpath(path) or path)
		if not program then return nil end
		local reads, home, config = {}, get_environment_variable("HOME"), get_environment_variable("XDG_CONFIG_HOME")
		if not config or config == "" then config = home and home .. "/.config" end
		for _, one in ipairs({ home and home .. "/.gitconfig", config and config .. "/git" }) do
			if one and one:sub(1, 1) == "/" and file_system.find_file_type(one) then reads[#reads + 1] = kept.create_path_capability(one, "read") end
		end
		return { program = program, create_read_capability = function(at) return kept.create_path_capability(at, "read") end, read_capabilities = reads, environment = environment }
	end
	local systems = folder_state.create_first_matching({ git_folder_state.new({ files = file_system, start = start_git, max_seconds = MAX_SECONDS }) })
	local complained = {}

	local out = { follow = function(folder_at, changed)
		local path = o.path_of(folder_at)
		if not path then return nil end
		-- shown, every: what the view is told now. fresh: what a reading has so far.
		local shown, every, place, is_there = {}, nil, nil, false
		local reading, is_asked, is_complete, is_due, is_stopped = nil, false, false, false, false
		local function show(items, all)
			local keys = {}
			for key, status in pairs(items) do if shown[key] ~= status then keys[#keys + 1] = key end end
			for key in pairs(shown) do if not items[key] then keys[#keys + 1] = key end end
			local now = {}
			for key, status in pairs(items) do now[key] = status end
			local is_all = all ~= every
			shown, every = now, all
			if is_all or #keys > 0 then changed(keys, is_all) end
		end
		local read
		read = function()
			if is_stopped then return end
			if reading then
				is_asked = true
				return
			end
			local is_first, is_over, fresh, fresh_all = not is_complete, false, {}, nil
			local function tell()
				is_due = false
				if not is_over and not is_stopped then show(fresh, fresh_all) end
			end
			local stop = systems.read(path, { on_branch_status = function(now)
				place = now
				if not is_stopped then changed({}, false) end
			end, items = function(items, all)
				fresh, fresh_all = items, all
				-- While it's read again, what was known stays, so that no sign goes and comes back.
				if not is_first or is_due then return end
				is_due = true
				event_loop.schedule(tell, TOLD_MS)
			end, on_ended = function(trouble)
				is_over, reading = true, nil
				if is_stopped then return end
				if trouble then
					if not complained[trouble] then o.log("no repository signs for " .. path .. ": " .. trouble) end
					complained[trouble] = true
				else
					is_complete = true
					show(fresh, fresh_all)
				end
				if is_asked then
					is_asked = false
					read()
				end
			end })
			if not stop then
				local was_there = is_there
				is_there, place, is_complete = false, nil, false
				show({}, nil)
				if was_there then changed({}, true) end
				return
			end
			if not is_there then
				is_there = true
				changed({}, false)
			end
			if not is_over then reading = stop end
		end
		return { status = function(key) return folder_state.worse(every, shown[key]) end, place = function() return place end, is_there = function() return is_there end, look = read, stop = function()
			is_stopped = true
			local stop = reading
			reading = nil
			if stop then stop() end
		end }
	end } --: is(out, repository_signs.Following)
	return out
end
