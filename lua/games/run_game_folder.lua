-- A library (games.game) of a folder that contains one folder for each game. Uses run-game (https://github.com/rhizone/run-game), which
-- detects a game's engine and provides the runtime.
-- run-game can also translate games, which costs money, and change their versions. That isn't supported here.
local process_runner = require("commands.process_runner")
local folders = require("folders.folder")
local games = require("games.game")
local json = require("web.json")
local mods = require("games.mods")
local path_capabilities = require("commands.path_capabilities")
local results = require("results")
local game_launcher = require("games.game_launcher")
local schema = require("net.json_schema")
local argument_list = require("commands.argument_list")

--: local Operation = results.Operation
-- run_game_program, run_game_path: run-game as an opened program, and its path for the launcher.
-- environment: Environment variables for run-game as "NAME=value". It needs a PATH with sh and coreutils.
-- games_folder_capability, games_folder: The same folder, for passing it to run-game and for reading it.
-- find_folder(path): Returns the folder where run-game says that a game stores its saves, or nil if it isn't accessible. If find_folder is
--   nil, no game has a saves_folder.
--: RunGameFolderOptions = { event_loop = results.EventLoop, run_game_program = process_runner.Program, launcher = game_launcher.GameLauncher, run_game_path = String, environment = List(String), games_folder_capability = path_capabilities.PathCapability, games_folder = folders.Folder, find_folder = Optional(Function({ String }, { Optional(folders.Folder) })) }

local function find_string(fields, field_name)
	--: is(fields, Optional(schema.Fields))
	--: is(field_name, String)
	--: returns(Optional(String))
	local value = fields and fields[field_name]
	return type(value) == "string" and value or nil
end

return function(options)
	--: is(options, RunGameFolderOptions)
	local event_loop = options.event_loop
	-- Calls back with run-game's JSON output for a game. setting: A setting to change first, as "name=value", or nil.
	local function query_run_game(game_path_capability, setting, callback)
		--: is(game_path_capability, path_capabilities.PathCapability)
		--: is(setting, Optional(String))
		--: is(callback, results.ResultCallback(schema.Fields))
		--: returns(Operation)
		local command_arguments, output_parts, stderr_text, running_process = {}, {}, "", nil
		--: is(command_arguments, List(argument_list.Argument)); is(output_parts, List(String)); is(running_process, Optional(process_runner.RunningProcess))
		for i, argument in ipairs(setting and { "--set", setting, "--json", game_path_capability.path } or { "--detect", "--json", game_path_capability.path }) do command_arguments[i] = argument_list.create_raw_argument(argument) end
		local is_stopped = false
		local started_process, error_message = options.run_game_program:run(argument_list.create_call(options.run_game_program.name, {}, command_arguments), { process_working_directory = game_path_capability, environment = options.environment }, { on_output = function(bytes) output_parts[#output_parts + 1] = bytes end, on_stderr = function(bytes)
			--: is(bytes, String)
			stderr_text = (stderr_text .. bytes):sub(-1000)
		end, on_exit = function(process_result)
			if is_stopped then return end
			local json_value = json.parse(table.concat(output_parts))
			local fields = json_value ~= nil and schema.fields_from_json(json_value) or nil
			local run_game_error = find_string(fields, "error")
			if run_game_error then return callback(results.failed(run_game_error)) end
			if not fields or process_result.process_exit_code ~= 0 then return callback(results.failed(stderr_text ~= "" and stderr_text or "no valid output from run-game")) end
			callback(results.success(fields))
		end })
		if not started_process then return results.deliver_later(event_loop, callback, results.failed(error_message or "")) end
		running_process = started_process
		return { cancel = function()
			is_stopped = true
			started_process:stop()
		end }
	end

	local function create_entry(game_path_capability, folder_name, game_info)
		--: is(game_path_capability, path_capabilities.PathCapability)
		--: is(folder_name, String)
		--: is(game_info, schema.Fields)
		--: returns(games.LibraryEntry)
		local function create_setting_changer(setting)
			--: is(setting, String)
			--: returns(Function({ results.ResultCallback(results.NoValue) }, { Operation }))
			return function(callback)
				--: is(callback, results.ResultCallback(results.NoValue))
				return query_run_game(game_path_capability, setting, function(result) if result.discriminator == "done" then callback(results.success_without_value) else callback(result) end end)
			end
		end
		local metadata = games.create_metadata(find_string(game_info, "title") or folder_name)
		local engine = find_string(schema.fields_from_json(game_info.engine), "name")
		if engine then metadata.tags = { engine } end
		local launch_options, language = {}, nil
		--: is(launch_options, List(games.LaunchOption)); is(language, Optional(games.Language))
		for _, option_value in ipairs(schema.items_from_json(game_info.ways) or {}) do
			local option_fields = schema.fields_from_json(option_value)
			local option_id, label = find_string(option_fields, "id"), find_string(option_fields, "label")
			if option_fields and option_id and label then launch_options[#launch_options + 1] = { name = label, is_chosen = option_fields.chosen == true, choose = create_setting_changer("run=" .. option_id) } end
		end
		local settings = schema.fields_from_json(game_info.settings)
		local translation = settings and schema.fields_from_json(settings.translation)
		if translation and translation.supported == true then
			language = { language_tag = find_string(translation, "value"), choose = function(language_tag, callback) return create_setting_changer("translation=" .. (language_tag or "off"))(callback) end }
		end
		local saves_folder
		for _, note in ipairs(schema.items_from_json(game_info.notes) or {}) do
			local saves_path = type(note) == "string" and note:match("^the game's saves? [ia][sr]e? kept in (/.*)$")
			if saves_path and options.find_folder then saves_folder = options.find_folder(saves_path) end
		end
		local launcher, game_key = options.launcher, game_path_capability.path
		return { key = folder_name, metadata = metadata, installed_game = { launch = function(callback) return launcher.launch({ game_key = game_key, game_program_path = options.run_game_path, program_arguments = { game_key }, working_directory = game_path_capability }, callback) end,
			list_running_sessions = function(callback) return results.deliver_later(event_loop, callback, results.success(launcher.get_running_sessions(game_key))) end }, install = nil, uninstall = nil, saves_folder = saves_folder, list_mods = nil, language = language, launch_options = launch_options }
	end

	-- Calls continuation(nil) if the entry isn't a folder.
	local function read_game_folder(operation_sequence, folder_entry, on_error, continuation)
		--: is(operation_sequence, results.OperationSequence); is(folder_entry, folders.Entry); is(on_error, Function({ results.ErrorResult }, {})); is(continuation, Function({ Optional(games.LibraryEntry) }, {}))
		--: returns()
		local game_path_capability = folder_entry.discriminator == "folder" and options.games_folder_capability.create_child(folder_entry.name)
		if folder_entry.discriminator ~= "folder" or not game_path_capability then return continuation(nil) end
		operation_sequence.set_current_operation(query_run_game(game_path_capability, nil, function(result)
			if result.discriminator ~= "done" then return on_error(result) end
			local entry = create_entry(game_path_capability, folder_entry.name, result.value)
			local engine_id = find_string(schema.fields_from_json(result.value.engine), "id") or ""
			if engine_id ~= "rpgmv" and engine_id ~= "rpgmz" then return continuation(entry) end
			-- Exported RPG Maker MV games have their files in the folder "www".
			local function find_mods(folder, is_www_folder)
				--: is(folder, folders.Folder)
				--: is(is_www_folder, Boolean)
				--: returns()
				operation_sequence.set_current_operation(folder.find_entry_by_name("js", function(js_result)
					if js_result.discriminator == "done" and js_result.value and js_result.value.discriminator == "folder" then
						entry.list_mods = mods.create_rpg_maker_mod_lister(js_result.value)
						return continuation(entry)
					end
					if is_www_folder then return continuation(entry) end
					operation_sequence.set_current_operation(folder.find_entry_by_name("www", function(www_result)
						if www_result.discriminator == "done" and www_result.value and www_result.value.discriminator == "folder" then return find_mods(www_result.value, true) end
						continuation(entry)
					end))
				end))
			end
			find_mods(folder_entry, false)
		end))
	end
	return { name = "run-game", find_game = function(key, callback)
		local operation_sequence = results.create_operation_sequence()
		operation_sequence.set_current_operation(options.games_folder.find_entry_by_name(key, function(find_result)
			if find_result.discriminator ~= "done" then return callback(find_result) end
			local folder_entry = find_result.value
			if not folder_entry then return callback(results.success(nil)) end
			read_game_folder(operation_sequence, folder_entry, callback, function(entry) callback(results.success(entry)) end)
		end))
		return operation_sequence.operation
	end, list_games = function(callback)
		--: is(callback, results.ResultCallback(results.WithDataLosses(List(games.LibraryEntry))))
		local operation_sequence, entries, data_losses = results.create_operation_sequence(), {}, {}
		--: is(entries, List(games.LibraryEntry)); is(data_losses, List(results.DataLoss))
		operation_sequence.set_current_operation(results.list_all_ignoring_data_losses(options.games_folder.list, function(list_result)
			--: is(list_result, results.Result(List(folders.Entry)))
			if list_result.discriminator ~= "done" then return callback(list_result) end
			local entry_index = 0
			local function read_next_entry()
				--: returns()
				entry_index = entry_index + 1
				local folder_entry = list_result.value[entry_index]
				if not folder_entry then return callback(results.success_with_data_losses(entries, data_losses)) end
				read_game_folder(operation_sequence, folder_entry, function(error_result)
					data_losses[#data_losses + 1] = { lost_item_description = folder_entry.name, reason = results.error_message_from_result(error_result) }
					read_next_entry()
				end, function(entry)
					entries[#entries + 1] = entry
					read_next_entry()
				end)
			end
			read_next_entry()
		end))
		return operation_sequence.operation
	end }
end
