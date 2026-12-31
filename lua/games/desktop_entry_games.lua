-- A library (games.game) of the installed apps that have the category "Game" in their .desktop files (Desktop Entry Specification 1.5).
-- Skips hidden entries, entries that need a terminal, and entries whose TryExec program isn't installed.
local desktop_entry = require("programs.desktop_entry")
local folders = require("folders.folder")
local games = require("games.game")
local path_capabilities = require("commands.path_capabilities")
local results = require("results")
local game_launcher = require("games.game_launcher")

-- desktop_entry_folders: The folders with the .desktop files. A file takes precedence over files with the same name in later folders.
-- find_program(name_or_path): Returns the path of a program in PATH, or the given path if it exists. Returns nil if there is no such
--   program.
-- default_working_directory: For entries without a Path key, and for those where find_path_capability returns nil.
-- find_path_capability(path): Returns the capability for the directory in an entry's Path key, or nil.
-- preferred_languages: For names and descriptions, in order of preference, as in the keys of .desktop files: "de" for "Name[de]".
--: DesktopEntryGamesOptions = { event_loop = results.EventLoop, launcher = game_launcher.GameLauncher, desktop_entry_folders = List(folders.Folder), find_program = Function({ String }, { Optional(String) }), default_working_directory = path_capabilities.PathCapability, find_path_capability = Function({ String }, { Optional(path_capabilities.PathCapability) }), preferred_languages = List(String) }

local read_desktop_entry, parse_exec = desktop_entry.read, desktop_entry.parse_exec_without_field_codes

local function create_desktop_entry_library(options)
	--: is(options, DesktopEntryGamesOptions)
	--: returns(games.Library)
	local event_loop, launcher = options.event_loop, options.launcher
	-- Returns nil and an error message if the file is invalid or its program is missing, and only nil if the entry is skipped.
	local function entry_from_desktop_file(file_name, file_text)
		--: is(file_name, String)
		--: is(file_text, String)
		--: returns(Optional(games.LibraryEntry), Optional(String))
		local values_by_key = read_desktop_entry(file_text)
		local function get_localized_value(key)
			--: is(key, String)
			--: returns(Optional(String))
			for _, language in ipairs(options.preferred_languages) do
				local value = values_by_key[key .. "[" .. language .. "]"]
				if value then return value end
			end
			return values_by_key[key]
		end
		local categories = ";" .. (values_by_key.Categories or "") .. ";"
		if not categories:find(";Game;", 1, true) or values_by_key.Type ~= "Application" or values_by_key.NoDisplay == "true" or values_by_key.Hidden == "true" or values_by_key.Terminal == "true" then return nil, nil end
		local title, exec_value = get_localized_value("Name"), values_by_key.Exec
		if not title or not exec_value then return nil, "no Name or Exec key" end
		local command_words = parse_exec(exec_value)
		local program_name = command_words and command_words[1]
		if not command_words or not program_name then return nil, "invalid Exec key" end
		local required_program = values_by_key.TryExec
		if required_program and not options.find_program(required_program) then return nil, nil end
		local program_path = options.find_program(program_name)
		if not program_path then return nil, "“" .. program_name .. "” not found" end
		local program_arguments, metadata, working_directory_path = {}, games.create_metadata(title), values_by_key.Path
		--: is(program_arguments, List(String))
		for i = 2, #command_words do program_arguments[i - 1] = command_words[i] or "" end
		metadata.description = get_localized_value("Comment") or ""
		local tags = {}
		--: is(tags, List(String))
		for category in categories:gmatch("[^;]+") do if category ~= "Game" and not category:find("^X%-") then tags[#tags + 1] = category:gsub("Game$", "") end end
		metadata.tags = tags
		local launch_request = { game_key = file_name, game_program_path = program_path, program_arguments = program_arguments, working_directory = working_directory_path and options.find_path_capability(working_directory_path) or options.default_working_directory } --: is(launch_request, game_launcher.LaunchRequest)
		return { key = file_name, metadata = metadata, installed_game = { launch = function(callback) return launcher.launch(launch_request, callback) end, list_running_sessions = function(callback) return results.deliver_later(event_loop, callback, results.success(launcher.get_running_sessions(file_name))) end },
			install = nil, uninstall = nil, saves_folder = nil, list_mods = nil, language = nil, launch_options = {} }, nil
	end
	return { name = "Programs", list_games = function(callback)
		--: is(callback, results.ResultCallback(results.WithDataLosses(List(games.LibraryEntry))))
		local operation_sequence, library_entries, data_losses, seen_file_names, folder_index = results.create_operation_sequence(), {}, {}, {}, 0
		--: is(library_entries, List(games.LibraryEntry)); is(data_losses, List(results.DataLoss)); is(seen_file_names, Set(String))
		local function read_next_folder()
			--: returns()
			folder_index = folder_index + 1
			local folder = options.desktop_entry_folders[folder_index]
			if not folder then return callback(results.success_with_data_losses(library_entries, data_losses)) end
			operation_sequence.set_current_operation(results.list_all_ignoring_data_losses(folder.list, function(list_result)
				--: is(list_result, results.Result(List(folders.Entry)))
				if list_result.discriminator ~= "done" then
					data_losses[#data_losses + 1] = { lost_item_description = "a folder with .desktop files", reason = results.error_message_from_result(list_result) }
					return read_next_folder()
				end
				local desktop_files = {}
				--: is(desktop_files, List(folders.FileEntry))
				for _, folder_entry in ipairs(list_result.value) do if folder_entry.discriminator == "file" then if folder_entry.name:find("%.desktop$") and not seen_file_names[folder_entry.name] then desktop_files[#desktop_files + 1] = folder_entry end else continue end end
				local function read_next_file()
					--: returns()
					local desktop_file = table.remove(desktop_files)
					if not desktop_file then return read_next_folder() end
					seen_file_names[desktop_file.name] = true
					operation_sequence.set_current_operation(desktop_file.file.read(function(read_result)
						if read_result.discriminator == "done" then
							local entry, error_message = entry_from_desktop_file(desktop_file.name, read_result.value)
							if entry then library_entries[#library_entries + 1] = entry elseif error_message then data_losses[#data_losses + 1] = { lost_item_description = desktop_file.name, reason = error_message } end
						else data_losses[#data_losses + 1] = { lost_item_description = desktop_file.name, reason = results.error_message_from_result(read_result) } end
						read_next_file()
					end))
				end
				read_next_file()
			end))
		end
		read_next_folder()
		return operation_sequence.operation
	end, find_game = function(key, callback)
		local operation_sequence, folder_index = results.create_operation_sequence(), 0
		local function search_next_folder()
			--: returns()
			folder_index = folder_index + 1
			local folder = options.desktop_entry_folders[folder_index]
			if not folder then return callback(results.success(nil)) end
			operation_sequence.set_current_operation(folder.find_entry_by_name(key, function(find_result)
				if find_result.discriminator ~= "done" then return callback(find_result) end
				local folder_entry = find_result.value
				if not folder_entry or folder_entry.discriminator ~= "file" then return search_next_folder() end
				operation_sequence.set_current_operation(folder_entry.file.read(function(read_result)
					if read_result.discriminator ~= "done" then return callback(read_result) end
					callback(results.success((entry_from_desktop_file(key, read_result.value))))
				end))
			end))
		end
		if #options.desktop_entry_folders == 0 or not key:find("%.desktop$") then return results.deliver_later(event_loop, callback, results.success(nil)) end
		search_next_folder()
		return operation_sequence.operation
	end }
end

return create_desktop_entry_library
