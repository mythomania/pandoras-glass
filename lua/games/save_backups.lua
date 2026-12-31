-- Backs up and restores a game's saves. Fails with "not now" while the game runs, because it could be writing them. Games whose running
-- sessions can't be detected aren't checked.
local folders = require("folders.folder")
local games = require("games.game")
local results = require("results")

local M = {}

--: local Operation = results.Operation
--: ErrorCallback = Function({ results.ErrorResult }, {})
--: extends(results.ResultCallback(T), ErrorCallback)

local function find_saves_unless_running(event_loop, operation_sequence, entry, on_error, continuation)
	--: is(event_loop, results.EventLoop)
	--: is(operation_sequence, results.OperationSequence)
	--: is(entry, games.LibraryEntry)
	--: is(on_error, ErrorCallback)
	--: is(continuation, Function({ folders.Folder }, {}))
	--: returns()
	local saves_folder, installed_game = entry.saves_folder, entry.installed_game
	local list_running_sessions = installed_game and installed_game.list_running_sessions
	local function continue_with_saves()
		if saves_folder then return continuation(saves_folder) end
		event_loop.schedule(function() on_error(results.failed("the location of its saves is unknown")) end, event_loop.now_ms())
	end
	if not list_running_sessions then return continue_with_saves() end
	operation_sequence.set_current_operation(list_running_sessions(function(sessions_result)
		if sessions_result.discriminator ~= "done" then return on_error(sessions_result) end
		if #sessions_result.value > 0 then return on_error({ discriminator = "not now", error_message = "the game is running" }) end
		continue_with_saves()
	end))
end

local function copy_entries(operation_sequence, source, destination, on_error, continuation)
	--: is(operation_sequence, results.OperationSequence)
	--: is(source, folders.Folder)
	--: is(destination, folders.Folder)
	--: is(on_error, ErrorCallback)
	--: is(continuation, Function({}, {}))
	--: returns()
	operation_sequence.set_current_operation(results.list_all_ignoring_data_losses(source.list, function(list_result)
		--: is(list_result, results.Result(List(folders.Entry)))
		if list_result.discriminator ~= "done" then return on_error(list_result) end
		local entry_index = 0
		local function copy_next_entry()
			--: returns()
			entry_index = entry_index + 1
			local folder_entry = list_result.value[entry_index]
			if not folder_entry then return continuation() end
			if folder_entry.discriminator == "file" then operation_sequence.set_current_operation(folders.copy_file(folder_entry.file, { folder = destination, name = folder_entry.name }, function(result) if result.discriminator == "done" then copy_next_entry() else on_error(result) end end))
			elseif folder_entry.discriminator == "folder" then
				operation_sequence.set_current_operation(folders.copy_folder(folder_entry, { folder = destination, name = folder_entry.name }, nil, function(result)
					if result.discriminator ~= "done" then return on_error(result) end
					if #result.value.data_losses > 0 then return on_error(results.failed("can't copy everything in “" .. folder_entry.name .. "”")) end
					copy_next_entry()
				end))
			else on_error(results.failed("“" .. folder_entry.name .. "” is neither a file nor a folder")) end
		end
		copy_next_entry()
	end))
end

local function back_up(event_loop, operation_sequence, entry, backups_folder, backup_name, on_error, continuation)
	--: is(event_loop, results.EventLoop)
	--: is(operation_sequence, results.OperationSequence)
	--: is(entry, games.LibraryEntry)
	--: is(backups_folder, folders.Folder)
	--: is(backup_name, String)
	--: is(on_error, ErrorCallback)
	--: is(continuation, Function({ folders.Folder, folders.Subfolder }, {}))
	--: returns()
	find_saves_unless_running(event_loop, operation_sequence, entry, on_error, function(saves_folder)
		local add_folder = backups_folder.add_folder
		if not add_folder then return on_error(results.failed("can't add a folder to the backups")) end
		operation_sequence.set_current_operation(add_folder(backup_name, function(add_result)
			if add_result.discriminator ~= "done" then return on_error(add_result) end
			copy_entries(operation_sequence, saves_folder, add_result.value, on_error, function() continuation(saves_folder, add_result.value) end)
		end))
	end)
end

-- Copies the saves into a new folder in `backups_folder` and calls back with that folder.
function M.back_up(event_loop, entry, backups_folder, backup_name, callback)
	--: is(event_loop, results.EventLoop)
	--: is(entry, games.LibraryEntry)
	--: is(backups_folder, folders.Folder)
	--: is(backup_name, String)
	--: is(callback, results.ResultCallback(folders.Subfolder))
	--: returns(Operation)
	local operation_sequence = results.create_operation_sequence()
	back_up(event_loop, operation_sequence, entry, backups_folder, backup_name, callback, function(_, new_backup) callback(results.success(new_backup)) end)
	return operation_sequence.operation
end

-- Backs up the current saves under `backup_name`, replaces them with the content of `backup`, and calls back with the new backup.
-- If replacing them fails or is canceled, the saves can be incomplete. The previous saves are in the new backup then, whose name is in the
-- error message.
function M.restore(event_loop, entry, backup, backups_folder, backup_name, callback)
	--: is(event_loop, results.EventLoop)
	--: is(entry, games.LibraryEntry)
	--: is(backup, folders.Folder)
	--: is(backups_folder, folders.Folder)
	--: is(backup_name, String)
	--: is(callback, results.ResultCallback(folders.Subfolder))
	--: returns(Operation)
	local operation_sequence = results.create_operation_sequence()
	back_up(event_loop, operation_sequence, entry, backups_folder, backup_name, callback, function(saves_folder, new_backup)
		local function report_partial_restore(error_result)
			--: is(error_result, results.ErrorResult)
			callback(results.failed("the saves are incomplete, the previous ones are in the backup “" .. backup_name .. "”: " .. results.error_message_from_result(error_result)))
		end
		--: is(report_partial_restore, ErrorCallback)
		operation_sequence.set_current_operation(results.list_all_ignoring_data_losses(saves_folder.list, function(list_result)
			--: is(list_result, results.Result(List(folders.Entry)))
			if list_result.discriminator ~= "done" then return callback(list_result) end
			local entry_index = 0
			local function remove_next_entry(previous_result)
				--: is(previous_result, results.Result(results.NoValue))
				if previous_result.discriminator ~= "done" then return report_partial_restore(previous_result) end
				entry_index = entry_index + 1
				local folder_entry = list_result.value[entry_index]
				if not folder_entry then return copy_entries(operation_sequence, backup, saves_folder, report_partial_restore, function() callback(results.success(new_backup)) end) end
				if folder_entry.discriminator == "folder" then return operation_sequence.set_current_operation(folders.remove_with_contents(folder_entry, remove_next_entry)) end
				local remove = folder_entry.remove
				if remove then operation_sequence.set_current_operation(remove(remove_next_entry)) else remove_next_entry(results.failed("can't delete “" .. folder_entry.name .. "”")) end
			end
			--: is(remove_next_entry, results.ResultCallback(results.NoValue))
			remove_next_entry(results.success_without_value)
		end))
	end)
	return operation_sequence.operation
end

return M
