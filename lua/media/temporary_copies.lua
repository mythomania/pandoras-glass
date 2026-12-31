-- Copies files from any folder to the disk for programs and libraries that can only read files there. Each copy is alone in a folder, so a
-- sandboxed program can't see any other.
local files = require("files.file")
local folders = require("folders.folder")
local file_destinations = require("media.file_destinations")
local path_capabilities = require("commands.path_capabilities")
local results = require("results")

local M = {}

--: TemporaryCopies = { event_loop = results.EventLoop, path_capability = path_capabilities.PathCapability, folder = folders.Folder, copy_count = Number }
-- path_capability, folder: the same folder, which must not be used for anything else.
--: TemporaryCopiesOptions = { event_loop = results.EventLoop, path_capability = path_capabilities.PathCapability, folder = folders.Folder }
-- path_capability: the folder that contains the copy, read-only. name: in this folder. path: the full path. remove(): call it when nothing
-- reads the copy any more.
--: TemporaryCopy = { path_capability = path_capabilities.PathCapability, name = String, path = String, remove = Function({}, {}) }

local FILE_NAME, MAX_NAME_ATTEMPTS = "copy", 1000

function M.create_temporary_copies(options)
	--: is(options, TemporaryCopiesOptions)
	--: returns(TemporaryCopies)
	return { event_loop = options.event_loop, path_capability = options.path_capability, folder = options.folder, copy_count = 0 }
end

-- Reports the progress.
function M.copy_file(temporary_copies, file, callback)
	--: is(temporary_copies, TemporaryCopies)
	--: is(file, files.File)
	--: is(callback, results.ResultCallback(TemporaryCopy))
	--: returns(results.Operation)
	local operation_sequence, attempt_count, add_folder = results.create_operation_sequence_with_progress(), 0, temporary_copies.folder.add_folder
	if not add_folder then return results.deliver_later(temporary_copies.event_loop, callback, results.failed("nothing can be added there")) end
	local create_folder = add_folder
	local function copy_into_new_folder()
		--: returns()
		temporary_copies.copy_count, attempt_count = temporary_copies.copy_count + 1, attempt_count + 1
		local folder_name = ("copy%d"):format(temporary_copies.copy_count)
		operation_sequence.set_current_operation(create_folder(folder_name, function(folder_result)
			if folder_result.discriminator == "failed" and attempt_count < MAX_NAME_ATTEMPTS and not operation_sequence.is_canceled() then return copy_into_new_folder() end
			if folder_result.discriminator ~= "done" then return callback(folder_result) end
			local copy_folder, copy_capability, is_removed = folder_result.value, temporary_copies.path_capability.create_restricted_child(folder_name, "read"), false
			local function remove(on_removed)
				--: is(on_removed, Function({}, {}))
				--: returns()
				if is_removed then return end
				is_removed = true
				folders.remove_with_contents(copy_folder, function() on_removed() end)
			end
			if not copy_capability then return remove(function() callback(results.failed("this place can't be given to a program")) end) end
			local copy_operation = file_destinations.copy_file(file, file_destinations.create_folder_destination({ folder = copy_folder, name = FILE_NAME }), function(result)
				if result.discriminator ~= "done" then return remove(function() callback(result) end) end
				local temporary_copy = { path_capability = copy_capability, name = FILE_NAME, path = copy_capability.path .. "/" .. FILE_NAME, remove = function() remove(function() end) end } --: is(temporary_copy, TemporaryCopy)
				callback(results.success(temporary_copy))
			end)
			local subscribe_to_progress = copy_operation.subscribe_to_progress
			if subscribe_to_progress then subscribe_to_progress(operation_sequence.report_progress) end
			operation_sequence.set_current_operation(copy_operation)
		end))
	end
	copy_into_new_folder()
	return operation_sequence.operation
end

return M
