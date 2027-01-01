-- Carries out the commands of files.save_queue, in its worker process, or in the app itself if that process can't be started.
--
-- Returns a blocking function that takes the parameters of a command and returns "" or an error message. Each command can be repeated
-- without harm:
--   "replace", path, bytes: Calls FileSystem.replace_file.
--   "create", path: Creates an empty file and keeps it open. Removes an existing one.
--   "write", path, offset, text: Writes to a file that is open.
--   "continue", path, content: Opens a file that another process had created. content: What was written to it so far.
--   "close", path
--   "remove", path: Succeeds if the file doesn't exist.
local file_system = require("files.file_system")
local memories = require("bind.memory")

return function(files, memory)
	--: is(files, file_system.FileSystem); is(memory, memories.Memory)
	--: returns(Function({ List(String) }, { String }))
	local open_file_by_path = {} --: is(open_file_by_path, Map(String, file_system.OpenFile))
	local function close_file(path)
		--: is(path, String)
		--: returns()
		local open_file = open_file_by_path[path]
		open_file_by_path[path] = nil
		if open_file then open_file:close() end
	end
	local function create_file(path)
		--: is(path, String)
		--: returns(String)
		close_file(path)
		if files.status(path) then
			local ok, error_message = files.remove_file_or_link(path)
			if not ok then return error_message or "it can't be replaced" end
		end
		local new_file, error_message = files.create_private_file(path)
		if not new_file then return error_message or "it can't be created" end
		open_file_by_path[path] = new_file
		return ""
	end
	local function write_range(path, offset, text)
		--: is(path, String); is(offset, Number); is(text, String)
		--: returns(String)
		local file = open_file_by_path[path]
		if not file then return "it isn't open" end
		local is_written, error_message = file:seek(offset)
		if is_written then is_written, error_message = file:write(memory.view(text)) end
		return is_written and "" or error_message or "it can't be written"
	end
	-- files.file_system doesn't open existing files for writing, so this replaces the file with a copy.
	local function continue_file(path, content)
		--: is(path, String); is(content, String)
		--: returns(String)
		local new_path = path .. ".new"
		local error_message = create_file(new_path)
		if error_message == "" then error_message = write_range(new_path, 0, content) end
		local new_file = open_file_by_path[new_path]
		open_file_by_path[new_path] = nil
		if not new_file then return error_message end
		if error_message == "" then
			local is_renamed, rename_error = files.rename_and_replace(new_path, path)
			if not is_renamed then error_message = rename_error or "it can't be replaced" end
		end
		if error_message ~= "" then
			new_file:close()
			files.remove_file_or_link(new_path)
			return error_message
		end
		close_file(path)
		open_file_by_path[path] = new_file
		return ""
	end

	return function(command)
		--: is(command, List(String))
		local command_name, path = command[1], command[2] or ""
		if command_name == "create" then return create_file(path)
		elseif command_name == "write" then return write_range(path, tonumber(command[3]) or 0, command[4] or "")
		elseif command_name == "continue" then return continue_file(path, command[3] or "")
		elseif command_name == "close" then close_file(path) return ""
		elseif command_name == "remove" then
			close_file(path)
			if not files.status(path) then return "" end
			local is_removed, error_message = files.remove_file_or_link(path)
			return is_removed and "" or error_message or "it can't be removed"
		elseif command_name == "replace" then
			local is_written, error_message = files.replace_file(path, command[3] or "")
			return is_written and "" or error_message or "it can't be written"
		end
		return "unknown command"
	end
end
