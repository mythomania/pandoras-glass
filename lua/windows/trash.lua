-- Implements files.trash with the Recycle Bin of Windows.
local folder = require("folders.folder")
local memories = require("bind.memory")
local item_movers = require("files.move_items")
local file_system = require("files.file_system")
local paths = require("path")
local results = require("results")
local buffer_strings = require("windows.buffer_strings")
local trash_interface = require("files.trash")
local event_loops = require("windows.event_loop")
local win = require("c.win")

--: TrashDependencies = { get_folder = Function({ String }, { folder.Folder }), c = win.Library, memory = memories.Memory, event_loop = event_loops.WindowsEventLoop, files = file_system.FileSystem }
--: is_data_type(TrashDependencies)

local function create_trash(dependencies)
	--: is(dependencies, TrashDependencies)
	--: returns(trash_interface.Trash)
	local c, files, text_reader = dependencies.c, dependencies.files, buffer_strings(dependencies.c, dependencies.memory)

	local move_item = item_movers({ get_folder = dependencies.get_folder, files = files })
	local function get_file_name(file_path)
		--: is(file_path, String)
		--: returns(String)
		return file_path:match("[^/]*$") or file_path
	end

	local function move_to_recycle_bin(file_path, callback)
		--: is(file_path, String)
		--: is(callback, trash_interface.TrashedPathCallback)
		--: returns()
		local win_trashing, error_code = c.win_trash(file_path)
		if not win_trashing then return callback(nil, text_reader.error_message_from_code(error_code)) end
		local trashing, trashed_path, trash_error_code = win_trashing, nil, nil --: is(trashed_path, Optional(String)); is(trash_error_code, Optional(Number))
		local stop_watching = nil --: is(stop_watching, Optional(Function({}, {})))
		stop_watching = dependencies.event_loop.watch(function()
			trashed_path, trash_error_code = text_reader.read_buffer_text(function(buffer) return c.win_trash_result(trashing, buffer) end)
			return trashed_path ~= nil or trash_error_code ~= c.WIN_NOT_YET
		end, function()
			if stop_watching then stop_watching() end
			c.win_trash_close(trashing)
			callback(trashed_path, not trashed_path and get_file_name(file_path) .. " can't go to the Recycle Bin: " .. text_reader.error_message_from_code(trash_error_code) or "")
		end)
	end

	-- The Recycle Bin stores each file as "$R…", and its original path and deletion time as "$I…" in the same folder. Microsoft doesn't
	-- document this. Windows doesn't show a "$I…" file without its "$R…" file.
	local function remove_info_file(trashed_path)
		--: is(trashed_path, String)
		--: returns()
		local folder_path, file_name = trashed_path:match("^(.*/)%$R([^/]+)$")
		if folder_path and file_name then files.remove_file_or_link(folder_path .. "$I" .. file_name) end
	end

	return { move_path_to_trash = function(file_path, expected_version, callback)
		folder.get_entry_if_unchanged(dependencies.get_folder(paths.dirname(file_path)), get_file_name(file_path), expected_version, function(result)
			if result.discriminator ~= "done" then return callback(nil, results.error_message_from_result(result)) end
			move_to_recycle_bin(file_path, function(new_trashed_path, error_message)
				local trashed_path = new_trashed_path
				if not trashed_path or not expected_version then return callback(trashed_path, error_message) end
				-- The file may have been replaced between the check and the move, so check the version of the trashed file as well.
				folder.get_entry_if_unchanged(dependencies.get_folder(paths.dirname(trashed_path)), get_file_name(trashed_path), expected_version, function(result_after_move)
					if result_after_move.discriminator == "done" then return callback(trashed_path, "") end
					move_item(trashed_path, file_path, nil, function(restore_error)
						if not restore_error then remove_info_file(trashed_path) end
						callback(nil, get_file_name(file_path) .. " has changed since it was loaded" .. (restore_error and ". The new version is now in the Recycle Bin" or ""))
					end)
				end)
			end)
		end)
	end, restore_from_trash = function(trashed_path, destination, expected_version, callback)
		move_item(trashed_path, destination, expected_version, function(error_message)
			if not error_message then remove_info_file(trashed_path) end
			callback(error_message)
		end)
	end, add_file_content = function(file_path, content, callback)
		-- Windows can only move existing files to the Recycle Bin, and restores them to where they were. So first write the content to a
		-- free path next to file_path.
		local stem, extension = file_path:match("^(.+)(%.[^./]+)$")
		local suffix_number, free_path = 1, file_path
		while not files.is_path_free(free_path) do
			suffix_number = suffix_number + 1
			free_path = (stem or file_path) .. " " .. suffix_number .. (extension or "")
		end
		local has_succeeded, error_message = files.replace_file(free_path, content)
		if not has_succeeded then return callback(nil, error_message or "it can't be written") end
		move_to_recycle_bin(free_path, function(trashed_path, move_error)
			if not trashed_path then files.remove_file_or_link(free_path) end
			callback(trashed_path, move_error)
		end)
	end, delete_permanently = function(trashed_path, expected_version, callback)
		return folder.remove_entry_with_contents_if_unchanged(dependencies.get_folder(paths.dirname(trashed_path)), get_file_name(trashed_path), expected_version, function(result)
			if result.discriminator ~= "done" then return callback(results.error_message_from_result(result)) end
			remove_info_file(trashed_path)
			callback(nil)
		end)
	end, is_in_trash = function(file_path) return file_path:upper():find("/$RECYCLE.BIN/", 1, true) ~= nil end }
end

return create_trash
