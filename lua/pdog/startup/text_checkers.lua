-- What looks for problems in an open text file: the first line of a script (writing.shebang), and the installed checkers that the settings name for its language (writing.external_checker).
--
--   checkers({ settings, languages, path_of }, file_system, event_loop, get_environment_variable, installed_programs, create_command_runner) -> help(around, field), for pdog.viewers.text; nil on a system that doesn't say which programs it has
--     languages: writing.languages' list. path_of(at): the path of a file of the disk, or nil.
--
-- A checker is the person's own installed program, and it reads a text that can come from anybody. Its own settings files beside the text can make it run code (ESLint's are JavaScript, luacheck's
-- are Lua). So it's shut in unless the settings say otherwise: it gets the text on its standard input, and can read the system's programs and libraries and one folder, the nearest one from the file's upwards that has
-- one of its settings files, or else the file's; and the person's own settings files for it that its entry names. It can't write anywhere but a /tmp of its own, and has no network. Not shut in, it runs as the user, with all that the user may do.
local file_systems = require("files.file_system")
local abilities = require("computer.platform_interface")
local own_settings = require("pdog.settings")
local checked = require("writing.external_checker")
local installs = require("commands.installed_programs")
local running = require("commands.process_runner")
local results = require("results")
local places = require("commands.path_capabilities")
local languages = require("writing.languages")
local shebang = require("writing.shebang")
local text_help = require("pdog.text_help")
local thing = require("pdog.resource")

-- Each is one file in lua/writing/checkers and one line of text_checking.checkers in pdog.settings_schema.
local ALL = { require("writing.checkers.shellcheck") }
-- What a checker gets of this program's environment: where its own settings are, and how it's to write.
local HANDED = { "HOME", "XDG_CONFIG_HOME", "PATH", "LANG", "LC_ALL" }

--: Options = { settings = own_settings.Settings, languages = List(languages.Language), path_of = Function({ String }, { Optional(String) }) }
--: is_data_type(Options)

return function(o, file_system, event_loop, get_environment_variable, installed_programs, create_command_runner)
	--: is(o, Options)
	--: is(file_system, file_systems.FileSystem); is(event_loop, results.EventLoop); is(get_environment_variable, Function({ String }, { Optional(String) })); is(installed_programs, Optional(installs.InstalledPrograms)); is(create_command_runner, Optional(Function({ Optional(String) }, { running.ProgramOpener })))
	local settings = o.settings
	local installed = installed_programs
	local commands_in = create_command_runner
	if not installed or not commands_in then return nil end
	local tools = event_loop
	local environment = {} --: is(environment, List(String))
	for _, name in ipairs(HANDED) do
		local value = get_environment_variable(name)
		if value then environment[#environment + 1] = name .. "=" .. value end
	end
	-- One for programs that are shut in, by the path of what shuts them in, and one for those that aren't.
	local open, confined, confiner = nil, nil, nil --: is(open, Optional(running.ProgramOpener)); is(confined, Optional(running.ProgramOpener)); is(confiner, Optional(String))
	local function commands_now()
		if not settings.now().text_checking.confine_checkers.value then
			open = open or commands_in(nil)
			return open
		end
		local path = installs.find_program_path(installed, "bwrap")
		if not path then return nil end
		if path ~= confiner then confined, confiner = commands_in(path), path end
		return confined
	end
	local function has_any(folder, names)
		for _, name in ipairs(names) do if file_system.find_file_type(folder .. "/" .. name) == "file" then return true end end
		return false
	end
	-- The folder that a run can read, and the file's own in it. Never the home folder for a settings file in it: settings_of hands that file alone.
	local function place_of(commands, folder, checker)
		--: is(commands, running.ProgramOpener); is(folder, String); is(checker, checked.ExternalChecker)
		--: returns(Optional(places.PathCapability))
		local root, home = folder, get_environment_variable("HOME")
		while root ~= "" and root ~= home and not has_any(root, checker.settings_files) do root = root:match("^(.*)/[^/]*$") or "" end
		if root == "" or root == home and folder ~= home then root = folder end
		local given = commands.create_path_capability(root, "read")
		return root == folder and given or given.create_child(folder:sub(#root + 2))
	end
	-- The person's own settings for a checker that are there.
	local function settings_of(commands, checker)
		--: is(commands, running.ProgramOpener); is(checker, checked.ExternalChecker)
		--: returns(List(places.PathCapability))
		local out, home, config = {}, get_environment_variable("HOME"), get_environment_variable("XDG_CONFIG_HOME") --: is(out, List(places.PathCapability))
		if not config or config == "" then config = home and home .. "/.config" end
		local function add(folder, names)
			--: is(folder, Optional(String)); is(names, List(String))
			--: returns()
			if not folder or folder:sub(1, 1) ~= "/" then return end
			for _, name in ipairs(names) do
				if file_system.find_file_type(folder .. "/" .. name) then out[#out + 1] = commands.create_path_capability(folder .. "/" .. name, "read") end
			end
		end
		add(home, checker.home_settings)
		add(config, checker.config_settings)
		return out
	end
	local function wants(checker, name, text)
		--: is(checker, checked.ExternalChecker); is(name, String); is(text, String)
		--: returns(Boolean)
		local language = languages.find_language_by_file(o.languages, name, text:sub(1, 4096))
		local named = language and settings.now().text_checking.checkers[language.name]
		for _, one in ipairs(named and named.value or {}) do if one == checker.name then return true end end
		return false
	end
	return function(around, field)
		if around.is_derived then return end
		local function path() return not around.is_draft and o.path_of(around.get_address()) or nil end
		local help = text_help(around, tools, field, "text")
		-- After a save, a chmod, or a change of the file by another program: what the LanguageAssistants found may no longer hold.
		local folder_at, file_name = thing.split_entry_address(around.get_address())
		if folder_at and file_name then around.follow(folder_at, file_name, function() if field.help == help then help:request_problems_again() end end) end
		help:add_assistant(shebang.create_assistant({ event_loop = tools, installed = installed, path = path }))
		for _, checker in ipairs(ALL) do
			help:add_assistant(checked.create_assistant({ event_loop = tools, checker = checker, start = function(name, text)
				local folder = (path() or ""):match("^(.+)/[^/]*$")
				if not folder or not wants(checker, name, text) then return nil end
				local program_path, commands = installs.find_program_path(installed, checker.program), commands_now()
				local program = program_path and commands and commands.open(program_path)
				if not commands or not program then return nil end
				local place = place_of(commands, folder, checker)
				if not place then return nil end
				return { program = program, directory = place, readable_paths = settings_of(commands, checker), environment = environment }
			end, limits = function()
				local own = settings.now().text_checking
				return { max_duration_seconds = own.max_check_seconds.value, max_output_bytes = own.max_output_mebibytes.value * 2 ^ 20 }
			end }))
		end
	end
end
