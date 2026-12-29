-- Help with code from installed programs that know a language: which there are, for which files, and where each runs. Whatever shows the help only knows Helpers (writing.helper).
--
--   code_help(sys, settings, shipped, path_of, folder_at) -> help(around, field), for everything.ways.text; nil on a system that doesn't say which programs it has
--     shipped: writing.languages' list. path_of(at): the path of a file of the disk, or nil. folder_at(path): the folder there
--
-- One server runs for a folder of files that belong together, and all open texts share it. It starts once one of them is edited or something is asked about it, and ends with the last one (writing.lsp).
-- It reads texts that can come from anybody, and some can be made to run code by them. So it's always shut in, and gets the folder only for reading. There is no way around that here: for a server that needs more, that
-- would have to be allowed for one folder by the person.
-- One that can't be used is asked, too: why it can't is what it answers, so whoever asks for a definition hears it.
local abilities = require("computer.abilities")
local fields = require("ui.field")
local field_help = require("ui.field_help")
local left_out = require("folders.left_out")
local followed_files = require("folders.followed_files")
local helpers = require("writing.helper")
local installs = require("commands.installed")
local languages = require("writing.languages")
local lsp = require("writing.lsp")
local own_settings = require("everything.settings")
local results = require("results")
local running = require("commands.running")
local server_entry = require("writing.language_servers.server_entry")
local text_help = require("everything.text_help")
local way = require("everything.way")
local words = require("commands.words")

local ALL = { require("writing.language_servers.clangd"), require("writing.language_servers.typescript"), require("writing.language_servers.nixd"), require("writing.language_servers.everything_lua") }
--: is(ALL, List(server_entry.ServerEntry))

-- How long a server may take for an answer (ms). It can have to read a whole project first, and nothing waits for it.
local PATIENCE_MS = 30000
-- The share of the folders that this user's programs can follow, for one server; and the most.
local SHARE, MOST_FOLLOWED = 1 / 8, 4096

-- A text that is open. helped_by: how to take away the Helper of each entry, by its name in the settings
--: HelpedField = { helped = fields.Field, field_helps = field_help.Help, around_it = way.Around, in_language = String, helped_by = Map(String, Function({}, {})) }

return function(sys, settings, shipped, path_of, folder_at)
	--: is(sys, abilities.Computer); is(settings, own_settings.Settings); is(shipped, List(languages.Language)); is(path_of, Function({ String }, { Optional(String) })); is(folder_at, left_out.FolderAt)
	local installed, commands_in, architecture = sys.installed, sys.commands, sys.runs_on
	if not installed or not commands_in or not architecture then return nil end
	local tools = { now_ms = sys.now_ms, wake = sys.wake } --: is(tools, results.Tools)
	local lookup = { find_installed = function(name) return installs.find(installed, name) end, is_file_there = function(path) return sys.files.kind(path) == "file" end, for_processor = architecture } --: is(lookup, server_entry.StartLookup)
	local confined, confiner = nil, nil --: is(confined, Optional(running.Commands)); is(confiner, Optional(String))
	local function commands_now()
		local path = installs.find(installed, "bwrap")
		if not path then return nil end
		if path ~= confiner then confined, confiner = commands_in(path), path end
		return confined
	end
	--: is_function(commands_now, {}, { Optional(running.Commands) })

	-- The home folder and those around it hold far more than one project, so a server never gets one of them.
	local home = sys.home:gsub("/+$", "")
	local function is_around_home(folder) return (home .. "/"):sub(1, #folder + 1) == folder .. "/" end
	--: is_function(is_around_home, { String }, { Boolean })
	local function root_of(entry, folder)
		--: is(entry, server_entry.ServerEntry); is(folder, String)
		local at, named = folder, nil --: is(named, Optional(String))
		while at ~= "" and not is_around_home(at) do
			for _, name in ipairs(entry.root_names) do if not named and sys.files.kind(at .. "/" .. name) then named = at end end
			if entry.needs_root and named then return named end
			if not entry.needs_root and sys.files.kind(at .. "/.git") then return at end
			at = at:match("^(.*)/[^/]*$") or ""
		end
		if entry.needs_root then return nil end
		return named or not is_around_home(folder) and folder or nil
	end
	--: is_function(root_of, { server_entry.ServerEntry, String }, { Optional(String) })

	local open_ones = {} --: is(open_ones, List(HelpedField))
	local function each_open(run)
		--: is(run, Function({ HelpedField }, {}))
		local left = {} --: is(left, List(HelpedField))
		for _, one in ipairs(open_ones) do if one.helped.help == one.field_helps then left[#left + 1] = one end end
		open_ones = left
		for _, one in ipairs(left) do run(one) end
	end

	-- The Helper of an entry for a folder. It's looked for anew whenever a text is opened there, as it may have been installed meanwhile.
	local by_folder = {} --: is(by_folder, Map(String, helpers.Helper))
	local function helper_for(entry, root)
		--: is(entry, server_entry.ServerEntry); is(root, String)
		local key = entry.setting_name .. "\0" .. root
		local known = by_folder[key]
		if known then return known end
		local made, made_for, own = nil, "", nil --: is(made, Optional(helpers.Helper)); is(own, Optional(helpers.Helper))
		local function find()
			local start = entry.find_start(root, lookup)
			if not start then return nil, entry.people_name .. " isn't installed" end
			local commands = commands_now()
			if not commands then return nil, entry.people_name .. " needs bubblewrap, which isn't installed" end
			local path, most_bytes = sys.files.realpath(start.start_path) or start.start_path, settings.now().code_help.max_server_memory_mebibytes.value * 2 ^ 20
			local id = path .. "\0" .. most_bytes .. "\0" .. (confiner or "")
			local before = made
			if before and made_for == id then return before end
			local program = commands.open(path)
			if not program then return nil, entry.people_name .. " isn't installed" end
			if before then before.close(function() end) end
			local list = {} --: is(list, List(words.Argument))
			for i, one in ipairs(start.start_words) do list[i] = words.raw(one) end
			local limit = sys.most_followed()
			local new = lsp.helper({ tools = tools, server_name = entry.people_name, program = program, call = words.call(program.name, {}, list), folder = folder_at(root), place = commands.place(root, "read"), work = nil,
				languages = entry.language_ids, patience_ms = PATIENCE_MS, most_memory_bytes = most_bytes, follow_files = followed_files({ now_ms = sys.now_ms, unix_time = sys.unix_time, wake = sys.wake }, folder_at,
					root, sys.files.kind, limit and math.min(MOST_FOLLOWED, math.floor(limit * SHARE)) or MOST_FOLLOWED), found_more = function() each_open(function(one) one.field_helps:ask_again(own) end) end })
			made, made_for = new, id
			return new, nil
		end
		--: is_function(find, {}, { Optional(helpers.Helper), Optional(String) })
		local new = { open = function(text, told)
			--: is(text, helpers.NewText); is(told, results.Told(helpers.OpenText))
			local there, why = find()
			if not there then return results.later(tools, told, results.failed(why or "")) end
			return there.open(text, told)
		end, close = function(told)
			local there = made
			made, by_folder[key] = nil, nil
			if there then return there.close(told) end
			return results.later(tools, told, results.nothing)
		end } --: is(new, helpers.Helper)
		own, by_folder[key] = new, new
		return new
	end
	--: is_function(helper_for, { server_entry.ServerEntry, String }, { helpers.Helper })

	local function update(one)
		--: is(one, HelpedField)
		local now = settings.now().code_help
		local switches = { clangd = now.clangd.value, typescript = now.typescript.value, nixd = now.nixd.value, everything_lua = now.everything_lua.value }
		--: is(switches, Map(String, Boolean))
		local path = path_of(one.around_it.at())
		local folder = path and path:match("^(.*)/[^/]*$")
		if not path or not folder then return end
		for _, entry in ipairs(ALL) do
			local id, is_for = entry.setting_name, false
			local switch, remove = switches[id], one.helped_by[id]
			for _, name in ipairs(entry.of_languages) do is_for = is_for or name == one.in_language end
			is_for = is_for and now.enabled.value and switch == true
			if is_for and not remove then
				local root = root_of(entry, folder)
				if root then one.helped_by[id] = one.field_helps:add(helper_for(entry, root), path:sub(#root + 2), root, true) end
			elseif remove and not is_for then
				one.helped_by[id] = nil
				remove()
			end
		end
	end
	--: is_function(update, { HelpedField }, {})
	settings.follow(function()
		each_open(update)
		return {}
	end)

	return function(around, field)
		--: is(around, way.Around); is(field, fields.Field)
		if around.is_derived or around.is_draft then return end
		local language = languages.of(shipped, around.thing.name, field.on:between(0, 4096))
		if not language then return end
		local new = { helped = field, field_helps = text_help(around, tools, field, "text"), around_it = around, in_language = language.name, helped_by = {} } --: is(new, HelpedField)
		open_ones[#open_ones + 1] = new
		update(new)
	end
end

