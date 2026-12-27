-- What looks for problems in an open text file: the first line of a script (writing.shebang), and the installed checkers that the settings name for its language (writing.checked).
--
--   checkers({ sys, settings, languages, path_of, getenv }) -> help(around, field), for everything.ways.text; nil on a system that doesn't say which programs it has
--     languages: writing.languages' list. path_of(at): the path of a file of the disk, or nil. getenv(name)
--
-- A checker is the person's own installed program, and it reads a text that can come from anybody. Its own settings files beside the text can make it run code (ESLint's are JavaScript, luacheck's
-- are Lua). So it's shut in unless the settings say otherwise: it gets the text on its standard input, and can read the system's programs and libraries and one folder, the nearest one from the file's upwards that has
-- one of its settings files, or else the file's; and the person's own settings files for it that its entry names. It can't write anywhere but a /tmp of its own, and has no network. Not shut in, it runs as the user, with all that the user may do.
local checked = require("writing.checked")
local installs = require("commands.installed")
local languages = require("writing.languages")
local shebang = require("writing.shebang")
local text_help = require("everything.text_help")
local thing = require("everything.thing")

-- Each is one file in lua/writing/checkers and one line of text_checking.checkers in everything.declared_settings.
local ALL = { require("writing.checkers.shellcheck") }
-- What a checker gets of this program's environment: where its own settings are, and how it's to write.
local HANDED = { "HOME", "XDG_CONFIG_HOME", "PATH", "LANG", "LC_ALL" }

return function(o)
	local sys, settings = o.sys, o.settings
	local installed = sys.installed
	if not installed or not sys.commands then return nil end
	local tools = { now_ms = sys.now_ms, wake = sys.wake }
	local environment = {}
	for _, name in ipairs(HANDED) do
		local value = o.getenv(name)
		if value then environment[#environment + 1] = name .. "=" .. value end
	end
	-- One for programs that are shut in, by the path of what shuts them in, and one for those that aren't.
	local open, confined, confiner = nil, nil, nil
	local function commands_now()
		if not settings.now().text_checking.confine_checkers.value then
			open = open or sys.commands(nil)
			return open
		end
		local path = installs.find(installed, "bwrap")
		if not path then return nil end
		if path ~= confiner then confined, confiner = sys.commands(path), path end
		return confined
	end
	local function has_any(folder, names)
		for _, name in ipairs(names) do if sys.files.kind(folder .. "/" .. name) == "file" then return true end end
		return false
	end
	-- The folder that a run can read, and the file's own in it. Never the home folder for a settings file in it: own_settings hands that file alone.
	local function place_of(commands, folder, checker)
		local root, home = folder, o.getenv("HOME")
		while root ~= "" and root ~= home and not has_any(root, checker.settings_files) do root = root:match("^(.*)/[^/]*$") or "" end
		if root == "" or root == home and folder ~= home then root = folder end
		local given = commands.place(root, "read")
		return root == folder and given or given:child(folder:sub(#root + 2))
	end
	-- The person's own settings for a checker that are there.
	local function own_settings(commands, checker)
		local out, home, config = {}, o.getenv("HOME"), o.getenv("XDG_CONFIG_HOME")
		if not config or config == "" then config = home and home .. "/.config" end
		for _, from in ipairs({ { home, checker.home_settings }, { config, checker.config_settings } }) do
			for _, name in ipairs(from[1] and from[1]:sub(1, 1) == "/" and from[2] or {}) do
				if sys.files.kind(from[1] .. "/" .. name) then out[#out + 1] = commands.place(from[1] .. "/" .. name, "read") end
			end
		end
		return out
	end
	local function wants(checker, name, text)
		local language = languages.of(o.languages, name, text:sub(1, 4096))
		local named = language and settings.now().text_checking.checkers[language.name]
		for _, one in ipairs(named and named.value or {}) do if one == checker.name then return true end end
		return false
	end
	return function(around, field)
		if around.is_derived then return end
		local function path() return not around.is_draft and o.path_of(around.at()) or nil end
		local help = text_help(around, tools, field, "text")
		-- After a save, a chmod, or a change of the file by another program: what the Helpers found may no longer hold.
		local folder_at, file_name = thing.place_of(around.at())
		if folder_at and file_name then around.follow(folder_at, file_name, function() if field.help == help then help:ask_again() end end) end
		help:add(shebang.helper({ tools = tools, installed = installed, path = path }))
		for _, checker in ipairs(ALL) do
			help:add(checked.helper({ tools = tools, checker = checker, start = function(name, text)
				local folder = (path() or ""):match("^(.+)/[^/]*$")
				if not folder or not wants(checker, name, text) then return nil end
				local program_path, commands = installs.find(installed, checker.program), commands_now()
				local program = program_path and commands and commands.open(program_path)
				local place = program and place_of(commands, folder, checker)
				return place and { program = program, directory = place, reads = own_settings(commands, checker), environment = environment } or nil
			end, limits = function()
				local own = settings.now().text_checking
				return { seconds = own.max_check_seconds.value, output_bytes = own.max_output_mebibytes.value * 2 ^ 20 }
			end }))
		end
	end
end
