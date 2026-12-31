-- Gives a program files to work with, in a temporary folder that is removed afterwards.
local folders = require("folders.folder")
local path_capabilities = require("commands.path_capabilities")
local results = require("results")

local M = {}

-- Both fields are the same folder: one for this program, one to give to other programs.
--: WorkingDirectory = { folder = folders.Folder, path_capability = path_capabilities.PathCapability }

local created_folder_count = 0

-- Writes the files into a new folder and calls run(folder, path_capability, finish). finish(result) removes the folder with its contents
-- and passes the result to the callback.
function M.run_with_files(working_directory, content_by_name, operation_sequence, callback, run)
	--: is(working_directory, WorkingDirectory); is(content_by_name, Map(String, String)); is(operation_sequence, results.OperationSequence); is(callback, results.ResultCallback(T))
	--: is(run, Function({ folders.Folder, path_capabilities.PathCapability, Function({ results.Result(T) }, {}) }, {}))
	--: returns()
	local attempt_count = 0
	local add_folder = working_directory.folder.add_folder
	local function create_folder()
		--: returns()
		if not add_folder then return callback(results.failed("there is no place to work in")) end
		created_folder_count, attempt_count = created_folder_count + 1, attempt_count + 1
		local name = "working-" .. created_folder_count
		operation_sequence.set_current_operation(add_folder(name, function(adding_result)
			-- Another program can have created a folder with this name.
			if adding_result.discriminator == "failed" and attempt_count < 100 then return create_folder() end
			if adding_result.discriminator ~= "done" then return callback(adding_result) end
			local temporary_folder, path_capability = adding_result.value, working_directory.path_capability.create_child(name)
			local function finish(result)
				--: is(result, results.Result(T))
				--: returns()
				-- The result counts even if the folder can't be removed.
				folders.remove_with_contents(temporary_folder, function() callback(result) end)
			end
			if not path_capability then return finish(results.failed("this place can't be given to a program")) end
			local add_file = temporary_folder.add_file
			if not add_file then return finish(results.failed("there is no place to work in")) end
			local file_names = {}
			--: is(file_names, List(String))
			for file_name in pairs(content_by_name) do file_names[#file_names + 1] = file_name end
			table.sort(file_names)
			local function write_next_file(file_index)
				--: is(file_index, Number)
				--: returns()
				local file_name = file_names[file_index]
				if operation_sequence.is_canceled() then return finish({ discriminator = "stopped" }) end
				if not file_name then return run(temporary_folder, path_capability, finish) end
				operation_sequence.set_current_operation(add_file({ name = file_name, content = content_by_name[file_name] or "" }, function(writing_result)
					if writing_result.discriminator ~= "done" then return finish(writing_result) end
					write_next_file(file_index + 1)
				end))
			end
			write_next_file(1)
		end))
	end
	create_folder()
end

function M.read_file(folder, name, operation_sequence, on_error, on_read)
	--: is(folder, folders.Folder); is(name, String); is(operation_sequence, results.OperationSequence); is(on_error, Function({ results.ErrorResult }, {})); is(on_read, Function({ String }, {}))
	--: returns()
	operation_sequence.set_current_operation(folders.get_entry_by_name(folder, name, function(entry_result)
		if entry_result.discriminator ~= "done" then return on_error(entry_result) end
		local entry = entry_result.value
		if entry.discriminator ~= "file" then return on_error(results.failed(name .. " isn't a file")) end
		operation_sequence.set_current_operation(entry.file.read(function(reading_result)
			if reading_result.discriminator ~= "done" then return on_error(reading_result) end
			on_read(reading_result.value)
		end))
	end))
end

return M
