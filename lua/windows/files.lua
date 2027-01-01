-- The files of this computer, as files.file_system says, on Windows.
--
--   files(c, memory) -> { on_disk, random, about }; c: c.win; memory: bind.memory
--     on_disk: files.file_system's Files. random(count): bytes that nobody can guess. about(what) -> one of c.WIN_DIRECTORY and so on, or nil
--
-- Rights there are lists of who may do what, and nothing of them is like 0644 but whether a file can be written at all. So `rights` has that and, for programs, what their
-- names end with, which is all that makes a file one. set_rights changes the first and leaves the second.
-- What programs have written about a file are streams of it beside its content, which only NTFS has. Links need "developer mode" to be switched on, or rights that a program doesn't have usually.
local memories = require("bind.memory")
local file_system = require("files.file_system")
local path = require("path")
local buffer_strings = require("windows.buffer_strings")
local file_handles = require("windows.file_handles")
local win = require("c.win")

local READ_CHUNK_BYTES, LIST_BUFFER_BYTES = 65536, 65536
local PROGRAM_EXTENSIONS = { exe = true, com = true, bat = true, cmd = true }

--: local View = memories.View
--: local Entry = path.DirectoryEntry
--: local Attribute = file_system.Attribute
--: local Status = file_system.Status

-- What C is given for p: one with a zero byte would be cut there, and this is a name that no file can have.
local function validated_path(file_path)
	--: is(file_path, String)
	--: returns(String)
	return file_path:find("\0", 1, true) and "/C:/?" or file_path
end

return function(c, memory)
	--: is(c, win.Library)
	--: is(memory, memories.Memory)
	local text_reader = buffer_strings(c, memory)
	local function create_error_message(failed_action, file_path, error_code)
		--: is(failed_action, String); is(file_path, String); is(error_code, Optional(Number))
		--: returns(String)
		return failed_action .. " " .. file_path .. ": " .. text_reader.error_message_from_code(error_code)
	end

	local File = {}
	File.__index = File
	local function create_closed_file_error(action, self)
		--: is(action, String); is(self, File)
		--: returns(String)
		return "cannot " .. action .. " " .. self.path .. ": it is closed"
	end

	-- own: nil once it's closed, or for one in memory, which has `bytes_of`
	local function seek_handle(self, offset)
		--: is(self, File); is(offset, Number)
		--: returns(Optional(Boolean), Optional(String))
		local win_file = self.own
		if win_file then
			local has_succeeded, error_code = c.win_seek(win_file, offset)
			if not has_succeeded then return nil, create_error_message("cannot seek in", self.path, error_code) end
		elseif not self.content then return nil, create_closed_file_error("seek in", self) end
		return true, nil
	end
	local function read_into(self, buffer)
		--: is(self, File); is(buffer, memories.Bytes)
		--: returns(Optional(Number), Optional(String))
		local win_file, content = self.own, self.content
		if win_file then
			local byte_count, error_code = c.win_read(win_file, buffer)
			if not byte_count then return nil, create_error_message("cannot read", self.path, error_code) end
			self.at = self.at + byte_count
			return byte_count, nil
		elseif not content then return nil, create_closed_file_error("read", self) end
		local byte_count = math.max(0, math.min(buffer:size(), #content - self.at))
		if byte_count > 0 then buffer:write_string(0, content:sub(self.at + 1, self.at + byte_count)) end
		self.at = self.at + byte_count
		return byte_count, nil
	end

	function File:fill(buffer)
		--: is(buffer, memories.Bytes)
		return read_into(self, buffer)
	end
	function File:read(max_byte_count)
		--: is(max_byte_count, Number)
		--: returns(Optional(String), Optional(String))
		local buffer = memory.Bytes(max_byte_count)
		local byte_count, error_message = read_into(self, buffer)
		if not byte_count then return nil, error_message end
		return buffer:text(0, byte_count)
	end
	function File:seek(offset)
		--: is(offset, Number)
		--: returns(Optional(Boolean), Optional(String))
		local has_succeeded, error_message = seek_handle(self, offset)
		if has_succeeded then self.at = offset end
		return has_succeeded, error_message
	end
	function File:size()
		--: returns(Optional(Number), Optional(String))
		local win_file, content = self.own, self.content
		if content then return #content end
		if not win_file then return nil, create_closed_file_error("read", self) end
		local byte_count, error_code = c.win_size(win_file)
		if not byte_count then return nil, create_error_message("cannot read", self.path, error_code) end
		return byte_count
	end
	function File:bytes(offset, max_byte_count)
		--: is(offset, Number); is(max_byte_count, Number)
		--: returns(Optional(View), Optional(String))
		local previous_offset, buffer = self.at, memory.Bytes(max_byte_count)
		local has_succeeded, error_message = File.seek(self, offset)
		local byte_count = nil
		if has_succeeded then byte_count, error_message = read_into(self, buffer) end
		File.seek(self, previous_offset)
		if not byte_count then return nil, error_message end
		return buffer:view(0, byte_count)
	end
	-- What is only a text becomes a file as soon as somebody writes it or another process gets it, and stays one, so that both have the same.
	local function ensure_win_file(self)
		--: is(self, File)
		--: returns(Optional(win.win_file), Optional(String))
		local content = self.content
		if self.own or not content then return self.own, create_closed_file_error("write", self) end
		local win_file, error_code = c.win_open_passing()
		if not win_file then return nil, create_error_message("cannot make a file for", self.path, error_code) end
		local has_succeeded, write_error_code = c.win_write(win_file, memory.view(content))
		if has_succeeded then has_succeeded, write_error_code = c.win_seek(win_file, self.at) end
		if not has_succeeded then
			c.win_close(win_file)
			return nil, create_error_message("cannot write", self.path, write_error_code)
		end
		self.own, self.content = win_file, nil
		return win_file, nil
	end
	function File:write(bytes)
		--: is(bytes, View)
		--: returns(Optional(Boolean), Optional(String))
		local win_file, error_message = ensure_win_file(self)
		if not win_file then return nil, error_message end
		local has_succeeded, error_code = c.win_write(win_file, bytes)
		if not has_succeeded then return nil, create_error_message("cannot write", self.path, error_code) end
		self.at = self.at + bytes:size()
		return true
	end
	function File:sync()
		--: returns(Optional(Boolean), Optional(String))
		local win_file = self.own
		if not win_file then return nil, create_closed_file_error("sync", self) end
		local has_succeeded, error_code = c.win_sync(win_file)
		if not has_succeeded then return nil, create_error_message("cannot sync", self.path, error_code) end
		return true
	end
	function File:close()
		local win_file = self.own
		self.own, self.content = nil, nil
		if win_file then c.win_close(win_file) end
	end
	--: extends(File, file_system.File)

	local function create_file_object(win_file, file_path, content)
		--: is(win_file, Optional(win.win_file)); is(file_path, String); is(content, Optional(String))
		--: returns(File)
		local self = setmetatable({ own = win_file, path = file_path, at = 0, content = content }, File)
		--: is(self.own, Optional(win.win_file)); is(self.content, Optional(String))
		file_handles.register_handle_access(self, function(callback)
			--: is(callback, Function({ win.win_file }, {}))
			local handle, error_message = ensure_win_file(self)
			if not handle then return error_message end
			callback(handle)
			return nil
		end)
		return self
	end

	local M = {}
	function M.open(file_path)
		--: is(file_path, String)
		--: returns(Optional(file_system.File), Optional(String))
		local win_file, error_code = c.win_open(validated_path(file_path), c.WIN_READ)
		if not win_file then return nil, create_error_message("cannot open", file_path, error_code) end
		return create_file_object(win_file, file_path, nil), nil
	end
	local function create_file(file_path)
		--: is(file_path, String)
		--: returns(Optional(File), Optional(String))
		local win_file, error_code = c.win_open(validated_path(file_path), c.WIN_CREATE)
		if not win_file then return nil, create_error_message("cannot create", file_path, error_code) end
		return create_file_object(win_file, file_path, nil), nil
	end
	-- For this user alone, as folders of a user hand on who may read what's in them.
	function M.create(file_path)
		--: is(file_path, String)
		--: returns(Optional(file_system.File), Optional(String))
		return create_file(file_path)
	end
	function M.in_memory(file_name, bytes)
		--: is(file_name, String); is(bytes, String)
		--: returns(Optional(file_system.File), Optional(String))
		return create_file_object(nil, file_name, bytes), nil
	end

	local function read_remaining_and_close(file)
		--: is(file, File)
		--: returns(Optional(String), Optional(String))
		local parts = {}
		--: is(parts, List(String))
		while true do
			local chunk, error_message = file:read(READ_CHUNK_BYTES)
			if not chunk then
				file:close()
				return nil, error_message
			end
			parts[#parts + 1] = chunk
			if #chunk < READ_CHUNK_BYTES then break end
		end
		file:close()
		return table.concat(parts), nil
	end
	function M.read_file(file_path)
		--: is(file_path, String)
		--: returns(Optional(String), Optional(String))
		local win_file, error_code = c.win_open(validated_path(file_path), c.WIN_READ)
		if not win_file then return nil, create_error_message("cannot open", file_path, error_code) end
		return read_remaining_and_close(create_file_object(win_file, file_path, nil))
	end

	-- What win_look says, from 0 on.
	local function read_file_info(file_path, follows_links)
		--: is(file_path, String); is(follows_links, Boolean)
		--: returns(Optional(memories.Doubles), Optional(Number))
		local file_info = memory.Doubles(c.WIN_ABOUT)
		local has_succeeded, error_code = c.win_look(validated_path(file_path), follows_links and 1 or 0, file_info)
		if not has_succeeded then return nil, error_code end
		return file_info, nil
	end
	function M.stat(file_path)
		--: is(file_path, String)
		--: returns(Optional(path.Stat), Optional(String))
		local file_info, error_code = read_file_info(file_path, true)
		if not file_info then return nil, create_error_message("cannot read file information of", file_path, error_code) end
		return { size = file_info:get(2), mtime = file_info:get(3), mtime_nsec = file_info:get(4) }, nil
	end
	local function status_from_file_info(file_path, file_info)
		--: is(file_path, String); is(file_info, memories.Doubles)
		--: returns(Status)
		local file_type_code = file_info:get(0)
		local is_program = file_type_code == c.WIN_FOLDER or file_type_code == c.WIN_FILE and PROGRAM_EXTENSIONS[(file_path:match("%.(%w+)$") or ""):lower()] == true
		return { file_type = file_type_code == c.WIN_FILE and "file" or file_type_code == c.WIN_FOLDER and "dir" or file_type_code == c.WIN_LINK and "link" or "other",
			rights = 256 + (file_info:get(1) ~= 0 and 128 or 0) + (is_program and 64 or 0),
			-- The upper 16 bits of NTFS' 64 count how often the lower ones were given to another file, and all of them don't fit into a Number: they are in `born`. When it was made can be set by programs, and a new file gets it from one of the same name that is just gone.
			number = file_info:get(7) % 65536 * 2 ^ 32 + file_info:get(6), device = file_info:get(5), hard_link_count = file_info:get(8), size = file_info:get(2), mtime = file_info:get(3), mtime_nsec = file_info:get(4), ctime = file_info:get(9), ctime_nsec = file_info:get(10),
			born = ("%.0f %.0f.%09.0f"):format(math.floor(file_info:get(7) / 65536), file_info:get(11), file_info:get(12)), is_hidden = file_info:get(14) ~= 0 or nil }
	end
	function M.status(file_path)
		--: is(file_path, String)
		--: returns(Optional(Status), Optional(String))
		local file_info, error_code = read_file_info(file_path, false)
		if not file_info then return nil, create_error_message("cannot read file information of", file_path, error_code) end
		return status_from_file_info(file_path, file_info), nil
	end
	function M.open_item_handle(file_path, follows_links)
		--: is(file_path, String); is(follows_links, Boolean)
		--: returns(Optional(file_system.ItemHandle), Optional(String))
		local opened_file, error_code = c.win_open(validated_path(file_path), follows_links and c.WIN_HOLD_TARGET or c.WIN_HOLD)
		if not opened_file then return nil, create_error_message("cannot find", file_path, error_code) end
		local win_file = opened_file
		return { path = file_path, status = function()
			local file_info = memory.Doubles(c.WIN_ABOUT)
			local has_succeeded, read_error_code = c.win_look_open(win_file, file_info)
			if not has_succeeded then return nil, create_error_message("cannot read file information of", file_path, read_error_code) end
			return status_from_file_info(file_path, file_info), nil
		end, close = function() c.win_close(win_file) end }, nil
	end
	-- NTFS can't.
	function M.exchange(file_path, _)
		--: is(file_path, String); is(_, String)
		--: returns(Optional(Boolean), Optional(String))
		return nil, "cannot rename " .. file_path .. ": Windows can't exchange two names"
	end
	function M.is_encrypted(file_path)
		--: is(file_path, String)
		--: returns(Optional(Boolean))
		local file_info = read_file_info(file_path, true)
		if not file_info then return nil end
		return file_info:get(13) ~= 0
	end
	function M.find_file_type(file_path)
		--: is(file_path, String)
		--: returns(Optional(String))
		local file_info = read_file_info(file_path, true)
		return file_info and (file_info:get(0) == c.WIN_FOLDER and "dir" or "file") or nil
	end
	function M.is_link(file_path)
		--: is(file_path, String)
		--: returns(Boolean)
		local file_info = read_file_info(file_path, false)
		return file_info ~= nil and file_info:get(0) == c.WIN_LINK
	end
	function M.is_free(file_path)
		--: is(file_path, String)
		--: returns(Boolean)
		local file_info, error_code = read_file_info(file_path, false)
		-- ERROR_FILE_NOT_FOUND, ERROR_PATH_NOT_FOUND
		return not file_info and (math.abs(error_code or 0) == 2 or math.abs(error_code or 0) == 3)
	end

	function M.list(folder_path)
		--: is(folder_path, String)
		--: returns(Optional(List(Entry)), Optional(String))
		local win_list, error_code = c.win_list_open(validated_path(folder_path))
		if not win_list then return nil, create_error_message("cannot list", folder_path, error_code) end
		local buffer, directory_entries = memory.Bytes(LIST_BUFFER_BYTES), {}
		--: is(directory_entries, List(Entry))
		while true do
			local byte_count, list_error_code = c.win_list_next(win_list, buffer)
			if not byte_count then
				c.win_list_close(win_list)
				return nil, create_error_message("cannot list", folder_path, list_error_code)
			end
			if byte_count == 0 then break end
			for file_type_byte, name in buffer:text(0, byte_count):gmatch("(.)([^%z]+)%z") do
				local file_type_code = file_type_byte:byte()
				directory_entries[#directory_entries + 1] = { name = name, file_type = file_type_code == c.WIN_LINK and "link" or file_type_code == c.WIN_FOLDER and "dir" or "file" }
			end
		end
		c.win_list_close(win_list)
		table.sort(directory_entries, function(entry, other_entry) return entry.name < other_entry.name end)
		return directory_entries, nil
	end

	function M.realpath(file_path)
		--: is(file_path, String)
		--: returns(Optional(String), Optional(String))
		local real_path, error_code = text_reader.read_text(function(buffer) return c.win_real_path(validated_path(file_path), buffer) end)
		if not real_path then return nil, create_error_message("cannot resolve", file_path, error_code) end
		return real_path, nil
	end
	local function read_system_value(value_id)
		--: is(value_id, Number)
		--: returns(Optional(String))
		return (text_reader.read_text(function(buffer) return c.win_about(value_id, buffer) end))
	end
	function M.cwd()
		--: returns(Optional(String), Optional(String))
		local folder_path = read_system_value(c.WIN_DIRECTORY)
		if not folder_path then return nil, "cannot find the working directory" end
		return folder_path, nil
	end

	-- NTFS keeps its names in a log, so that they are there or not, and what renames here waits for it.
	function M.sync_dir()
		--: returns(Optional(Boolean), Optional(String))
		return true, nil
	end

	local function result_from_status(failed_action, file_path, has_succeeded, error_code)
		--: is(failed_action, String); is(file_path, String); is(has_succeeded, Optional(Number)); is(error_code, Optional(Number))
		--: returns(Optional(Boolean), Optional(String))
		if has_succeeded then return true, nil end
		return nil, create_error_message(failed_action, file_path, error_code)
	end

	-- is_own: whether p itself is for this user alone, if it has to be made
	local function create_folders(folder_path, is_private)
		--: is(folder_path, String); is(is_private, Boolean)
		--: returns(Optional(Boolean), Optional(String))
		if M.find_file_type(folder_path) == "dir" then return true, nil end
		local parent_path = path.dirname(folder_path)
		if parent_path ~= folder_path then
			local has_succeeded, error_message = create_folders(parent_path, false)
			if not has_succeeded then return nil, error_message end
		end
		local has_succeeded, error_code = c.win_do(is_private and c.WIN_MAKE_OWN_FOLDER or c.WIN_MAKE_FOLDER, "", validated_path(folder_path))
		if not has_succeeded and M.find_file_type(folder_path) == "dir" then return true, nil end
		return result_from_status("cannot create directory", folder_path, has_succeeded, error_code)
	end
	function M.make_private(folder_path)
		--: is(folder_path, String)
		--: returns(Optional(Boolean), Optional(String))
		return create_folders(folder_path, true)
	end

	function M.rename(source, destination)
		--: is(source, String); is(destination, String)
		--: returns(Optional(Boolean), Optional(String))
		return result_from_status("cannot rename", source, c.win_do(c.WIN_RENAME, validated_path(source), validated_path(destination)))
	end
	function M.rename_to_free(source, destination)
		--: is(source, String); is(destination, String)
		--: returns(Optional(Boolean), Optional(String))
		return result_from_status("cannot rename", source, c.win_do(c.WIN_RENAME_TO_FREE, validated_path(source), validated_path(destination)))
	end
	function M.add_name(source, destination)
		--: is(source, String); is(destination, String)
		--: returns(Optional(Boolean), Optional(String))
		return result_from_status("cannot create", destination, c.win_do(c.WIN_ADD_NAME, validated_path(source), validated_path(destination)))
	end

	function M.native_path_from_path(file_path)
		--: is(file_path, String)
		--: returns(String)
		return (text_reader.read_text(function(buffer) return c.win_shown(validated_path(file_path), buffer) end)) or file_path
	end
	function M.path_from_native_path(native_path)
		--: is(native_path, String)
		--: returns(Optional(String))
		if native_path == "" or native_path:find("%z") then return nil end
		return (text_reader.read_text(function(buffer) return c.win_written(native_path, buffer) end))
	end

	-- A link's text is Windows' own path there; here it's one of ours, or from the link's folder on.
	function M.make_link(target, link_path)
		--: is(target, String); is(link_path, String)
		--: returns(Optional(Boolean), Optional(String))
		if target == "" or target:find("%z") then return nil, "the target of the link is invalid" end
		return result_from_status("cannot create", link_path, c.win_do(c.WIN_LINK_TO, path.is_absolute(target) and M.native_path_from_path(target) or (target:gsub("/", "\\")), validated_path(link_path)))
	end
	function M.read_link(link_path)
		--: is(link_path, String)
		--: returns(Optional(String), Optional(String))
		local target, error_code = text_reader.read_text(function(buffer) return c.win_read_link(validated_path(link_path), buffer) end)
		if not target then return nil, create_error_message("cannot read the link", link_path, error_code) end
		if target:find("^%a:[\\/]") or target:find("^\\\\") then return M.path_from_native_path(target) or target, nil end
		return (target:gsub("\\", "/")), nil
	end

	function M.attributes(file_path)
		--: is(file_path, String)
		--: returns(Optional(List(Attribute)), Optional(String))
		local name_list_file, error_code = c.win_open_note(validated_path(file_path), "", c.WIN_READ)
		if not name_list_file then return nil, create_error_message("cannot read the attributes of", file_path, error_code) end
		local names, error_message = read_remaining_and_close(create_file_object(name_list_file, file_path, nil))
		if not names then return nil, error_message end
		local attributes = {}
		--: is(attributes, List(Attribute))
		for name in names:gmatch("[^%z]+") do
			local win_file = c.win_open_note(validated_path(file_path), name, c.WIN_READ)
			-- nil: it was removed since.
			local content = win_file and read_remaining_and_close(create_file_object(win_file, file_path, nil))
			if content then attributes[#attributes + 1] = { name = name, text = content } end
		end
		return attributes, nil
	end
	function M.set_attribute(file_path, name, content)
		--: is(file_path, String); is(name, String); is(content, String)
		--: returns(Optional(Boolean), Optional(String))
		if name == "" or name:find("%z") then return nil, ("%q isn't a valid name"):format(name) end
		local win_file, error_code = c.win_open_note(validated_path(file_path), name, c.WIN_CREATE)
		if not win_file then return nil, create_error_message("cannot set attribute " .. name .. " on", file_path, error_code) end
		local file = create_file_object(win_file, file_path, nil)
		local has_succeeded, error_message = file:write(memory.view(content))
		file:close()
		return has_succeeded, error_message
	end
	function M.remove_attribute(file_path, name)
		--: is(file_path, String); is(name, String)
		--: returns(Optional(Boolean), Optional(String))
		if name == "" or name:find("%z") then return true, nil end
		local has_succeeded, error_code = c.win_do(c.WIN_REMOVE_NOTE, name, validated_path(file_path))
		-- ERROR_FILE_NOT_FOUND
		if not has_succeeded and error_code == -2 and read_file_info(file_path, false) then return true, nil end
		return result_from_status("cannot remove attribute " .. name .. " from", file_path, has_succeeded, error_code)
	end

	function M.set_rights(file_path, rights)
		--: is(file_path, String); is(rights, Number)
		--: returns(Optional(Boolean), Optional(String))
		return result_from_status("cannot change the read-only attribute of", file_path, c.win_do(math.floor(rights / 128) % 2 == 1 and c.WIN_THAW or c.WIN_FREEZE, "", validated_path(file_path)))
	end
	function M.can_write(file_path)
		--: is(file_path, String)
		--: returns(Boolean)
		return c.win_can_write(validated_path(file_path)) == 1
	end
	function M.make_dir(folder_path)
		--: is(folder_path, String)
		--: returns(Optional(Boolean), Optional(String))
		return result_from_status("cannot create directory", folder_path, c.win_do(c.WIN_MAKE_FOLDER, "", validated_path(folder_path)))
	end
	function M.remove_dir(folder_path)
		--: is(folder_path, String)
		--: returns(Optional(Boolean), Optional(String))
		return result_from_status("cannot remove", folder_path, c.win_do(c.WIN_REMOVE_FOLDER, "", validated_path(folder_path)))
	end
	function M.remove(file_path)
		--: is(file_path, String)
		--: returns(Optional(Boolean), Optional(String))
		return result_from_status("cannot remove", file_path, c.win_do(c.WIN_REMOVE, "", validated_path(file_path)))
	end

	function M.replace_file(file_path, bytes, may_be_lost)
		--: is(file_path, String); is(bytes, String); is(may_be_lost, Optional(Boolean))
		--: returns(Optional(Boolean), Optional(String))
		local has_succeeded, error_message = create_folders(path.dirname(file_path), false)
		if not has_succeeded then return nil, error_message end
		local temporary_path = file_path .. ".tmp" .. c.win_process_id()
		-- One left by a process that had this id and died.
		c.win_do(c.WIN_REMOVE, "", validated_path(temporary_path))
		local file, create_error = create_file(temporary_path)
		if not file then return nil, create_error end
		has_succeeded, error_message = file:write(memory.view(bytes))
		if has_succeeded and not may_be_lost then has_succeeded, error_message = file:sync() end
		file:close()
		if has_succeeded then has_succeeded, error_message = result_from_status("cannot replace", file_path, c.win_do(c.WIN_RENAME, validated_path(temporary_path), validated_path(file_path))) end
		if not has_succeeded then c.win_do(c.WIN_REMOVE, "", validated_path(temporary_path)) end
		return has_succeeded, error_message
	end

	local function create_random_bytes(byte_count)
		--: is(byte_count, Number)
		--: returns(String)
		local buffer = memory.Bytes(byte_count)
		if not c.win_random(buffer) then error("no random bytes", 0) end
		return buffer:text(0, byte_count)
	end

	local files = { open = M.open, create = M.create, in_memory = M.in_memory, read_file = M.read_file, replace_file = M.replace_file, stat = M.stat, status = M.status, find_file_type = M.find_file_type, is_link = M.is_link, is_free = M.is_free, list = M.list, realpath = M.realpath, cwd = M.cwd, sync_dir = M.sync_dir, make_private = M.make_private, rename = M.rename, rename_to_free = M.rename_to_free, is_encrypted = M.is_encrypted, exchange = M.exchange, open_item_handle = M.open_item_handle, add_name = M.add_name, make_link = M.make_link, read_link = M.read_link, attributes = M.attributes, set_attribute = M.set_attribute, remove_attribute = M.remove_attribute, can_write = M.can_write, set_rights = M.set_rights, make_dir = M.make_dir, remove_dir = M.remove_dir, remove = M.remove, native_path_from_path = M.native_path_from_path, path_from_native_path = M.path_from_native_path } --: is(files, file_system.Files)
	return { files = files, random_bytes = create_random_bytes, read_system_value = read_system_value }
end
