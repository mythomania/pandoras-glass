-- A file that is read and written as a whole, by a program and by others beside it: what is in it, and changes that lose nothing that nobody has seen.
--
--   text_file(folder, name) -> TextFile:
--     read(told): what is in it; "" if there is none yet. It isn't read again as long as the File says that it's the same (version)
--     change(edit, told): edit(text) -> what it's to be, or nil and why not. It tells what is there then. Fails if somebody else changes it in between
--     remove(told): done, too, if there is none
local folders = require("folders.folder")
local results = require("results")

--: local Operation = results.Operation
--: EditText = Function({ String }, { Optional(String), Optional(String) })
--: TextFile = { read = Function({ results.ResultCallback(String) }, { Operation }), edit_text = Function({ EditText, results.ResultCallback(String) }, { Operation }), remove = Function({ results.ResultCallback(results.NoValue) }, { Operation }) }

local function open_shared_text_file(folder, name)
	--: is(folder, folders.Folder)
	--: is(name, String)
	--: returns(TextFile)
	local cached_content = { version = nil, text = "" } --: is(cached_content, { version = Optional(String), text = String })
	local function find_and_read(operation_sequence, can_use_cache, on_error, continuation)
		--: is(operation_sequence, results.OperationSequence); is(can_use_cache, Boolean)
		--: is(on_error, Function({ results.ErrorResult }, {}))
		--: is(continuation, Function({ Optional(folders.FileEntry), String }, {}))
		--: returns()
		operation_sequence.set_current_operation(folder.find_one(name, function(entry_result)
			if entry_result.discriminator ~= "done" then return on_error(entry_result) end
			local entry = entry_result.value
			if not entry then return continuation(nil, "") end
			if entry.discriminator ~= "file" then return on_error(results.failed(name .. " isn't a file")) end
			local version = entry.file.version
			if can_use_cache and version and version == cached_content.version then return continuation(entry, cached_content.text) end
			operation_sequence.set_current_operation(entry.file.read(function(content_result)
				if content_result.discriminator ~= "done" then return on_error(content_result) end
				cached_content.version, cached_content.text = version, content_result.value
				continuation(entry, content_result.value)
			end))
		end))
	end
	local shared_text_file = { read = function(callback)
		local operation_sequence = results.create_operation_sequence()
		find_and_read(operation_sequence, true, callback, function(_, text) callback(results.success(text)) end)
		return operation_sequence.operation
	end, edit_text = function(edit_text, callback)
		local operation_sequence = results.create_operation_sequence()
		find_and_read(operation_sequence, false, callback, function(file_entry, text)
			local new_text, error_message = edit_text(text)
			if not new_text then return callback(results.failed(error_message or "it can't be changed like that")) end
			if new_text == text then return callback(results.success(text)) end
			if not file_entry then
				local add_file = folder.add_file
				if not add_file then return callback(results.failed("nothing can be added there")) end
				return operation_sequence.set_current_operation(add_file({ name = name, content = new_text }, function(result) if result.discriminator == "done" then callback(results.success(new_text)) else callback(result) end end))
			end
			local replace = file_entry.file.replace
			if not replace then return callback(results.failed((file_entry.known_hard_link_count or 1) > 1 and name .. " has several places, and can only be changed at one" or name .. " can't be changed there")) end
			operation_sequence.set_current_operation(replace(new_text, function(result) if result.discriminator == "done" then callback(results.success(new_text)) else callback(result) end end))
		end)
		return operation_sequence.operation
	end, remove = function(callback)
		local operation_sequence = results.create_operation_sequence()
		find_and_read(operation_sequence, false, callback, function(file_entry)
			if not file_entry then return callback(results.success_without_value) end
			local remove = file_entry.remove
			if remove then operation_sequence.set_current_operation(remove(callback)) else callback(results.failed("nothing can be removed there")) end
		end)
		return operation_sequence.operation
	end } --: is(shared_text_file, TextFile)
	return shared_text_file
end

local M = { open = open_shared_text_file }
return M
