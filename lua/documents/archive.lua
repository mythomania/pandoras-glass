-- Reads documents that are ZIP archives, such as docx and epub files, and creates changed archives in memory.
local files = require("files.file")
local folders = require("folders.folder")
local results = require("results")
local zip_format = require("files.formats.zip")

local M = {}

-- write(content_by_path, callback): Creates the content of an archive in which these files are replaced or added. Copies all others byte
-- for byte. The ZipArchive itself doesn't change.
--: ZipArchive = { file_by_path = Map(String, files.File), read = Function({ String, results.ResultCallback(String) }, { results.Operation }), write = Function({ Map(String, String), results.ResultCallback(String) }, { results.Operation }) }
-- content: The current content, which changes when the file is replaced.
--: MemoryFileContent = { content = String }

local function create_memory_file(dependencies, memory_file_content)
	--: is(dependencies, zip_format.ZipFormatDependencies); is(memory_file_content, MemoryFileContent)
	--: returns(files.File)
	local content = memory_file_content.content
	return { is_same_as = function() return true end, size_bytes = #content, changed_at_unix_seconds = nil, is_program = nil, data_losses_on_change = {}, read = function(callback) return results.deliver_later(dependencies, callback, results.success(content)) end, read_part = function(range, callback)
		return results.deliver_later(dependencies, callback, results.success(content:sub(range.from_byte + 1, range.from_byte + range.byte_count)))
	end, replace = function(new_content, callback)
		memory_file_content.content = new_content
		return results.deliver_later(dependencies, callback, results.success(create_memory_file(dependencies, memory_file_content)))
	end }
end

local function open_folder(dependencies, file, callback)
	--: is(dependencies, zip_format.ZipFormatDependencies); is(file, files.File); is(callback, results.ResultCallback(folders.Folder))
	--: returns(results.Operation)
	return zip_format(dependencies).read_inner_content(file, function(opening_result)
		if opening_result.discriminator ~= "done" then return callback(opening_result) end
		local opened_content = opening_result.value
		if opened_content.discriminator ~= "folder" then return callback(results.failed("it isn't a ZIP archive")) end
		callback(results.success(opened_content.folder))
	end)
end

-- Reads only the parts of the file that are needed.
function M.open_zip_file(dependencies, zip_file, callback)
	--: is(dependencies, zip_format.ZipFormatDependencies); is(zip_file, files.File); is(callback, results.ResultCallback(ZipArchive))
	--: returns(results.Operation)
	local operation_sequence, file_by_path = results.create_operation_sequence(), {}
	--: is(file_by_path, Map(String, files.File))
	local function list_files(folder, parent_path, on_finished)
		--: is(folder, folders.Folder); is(parent_path, String); is(on_finished, Function({}, {}))
		--: returns()
		operation_sequence.set_current_operation(results.list_all_ignoring_data_losses(folder.list, function(listing_result)
			--: is(listing_result, results.Result(List(folders.Entry)))
			if listing_result.discriminator ~= "done" then return callback(listing_result) end
			local remaining_entries = listing_result.value
			local function process_next()
				--: returns()
				local entry = table.remove(remaining_entries)
				if not entry then return on_finished() end
				if entry.discriminator == "folder" then return list_files(entry, parent_path .. entry.name .. "/", process_next)
				elseif entry.discriminator == "file" then file_by_path[parent_path .. entry.name] = entry.file
				else return process_next() end
				process_next()
			end
			process_next()
		end))
	end
	operation_sequence.set_current_operation(open_folder(dependencies, zip_file, function(folder_result)
	if folder_result.discriminator ~= "done" then return callback(folder_result) end
	list_files(folder_result.value, "", function()
		local archive = { file_by_path = file_by_path, read = function(path, read_callback)
			local file = file_by_path[path]
			if not file then return results.deliver_later(dependencies, read_callback, results.failed("there is no " .. path .. " in it")) end
			return file.read(read_callback)
		end, write = function(content_by_path, write_callback)
			--: is(content_by_path, Map(String, String))
			local memory_file_content, remaining_paths = { content = "" }, {}
			--: is(memory_file_content, MemoryFileContent); is(remaining_paths, List(String))
			for path in pairs(content_by_path) do remaining_paths[#remaining_paths + 1] = path end
			table.sort(remaining_paths)
			local write_sequence = results.create_operation_sequence()
			local root_folder, write_next_file = nil, nil
			--: is(root_folder, Optional(folders.Folder)); is(write_next_file, Optional(Function({}, {})))
			local function put_file(folder, path_parts, file_content)
				--: is(folder, folders.Folder); is(path_parts, List(String)); is(file_content, String)
				--: returns()
				local name = table.remove(path_parts, 1) or ""
				write_sequence.set_current_operation(results.list_all_ignoring_data_losses(folder.list, function(listing_result)
					--: is(listing_result, results.Result(List(folders.Entry)))
					if listing_result.discriminator ~= "done" then return write_callback(listing_result) end
					local function on_file_replaced(result)
						--: is(result, results.Result(files.File))
						local continue_writing = write_next_file
						if result.discriminator ~= "done" then return write_callback(result) end
						if continue_writing then continue_writing() end
					end
					--: is(on_file_replaced, results.ResultCallback(files.File))
					local function on_file_added(result)
						--: is(result, results.Result(folders.FileEntry))
						local continue_writing = write_next_file
						if result.discriminator ~= "done" then return write_callback(result) end
						if continue_writing then continue_writing() end
					end
					--: is(on_file_added, results.ResultCallback(folders.FileEntry))
					for _, entry in ipairs(listing_result.value) do
						if entry.name == name then
							local replace = entry.discriminator == "file" and entry.file.replace or nil
							if entry.discriminator == "folder" and #path_parts > 0 then return put_file(entry, path_parts, file_content)
							elseif replace and #path_parts == 0 then return write_sequence.set_current_operation(replace(file_content, on_file_replaced))
							else return write_callback(results.failed(name .. " is something else")) end
						end
					end
					local add_file, add_folder = folder.add_file, folder.add_folder
					if not add_file or not add_folder then return write_callback(results.failed("nothing can be added to it")) end
					if #path_parts == 0 then return write_sequence.set_current_operation(add_file({ name = name, content = file_content }, on_file_added)) end
					write_sequence.set_current_operation(add_folder(name, function(adding_result)
						if adding_result.discriminator ~= "done" then return write_callback(adding_result) end
						put_file(adding_result.value, path_parts, file_content)
					end))
				end))
			end
			write_next_file = function()
				if write_sequence.is_canceled() then return write_callback({ discriminator = "stopped" }) end
				local path = table.remove(remaining_paths)
				if not path then return write_callback(results.success(memory_file_content.content)) end
				local path_parts = {}
				--: is(path_parts, List(String))
				for name in path:gmatch("[^/]+") do path_parts[#path_parts + 1] = name end
				if root_folder then put_file(root_folder, path_parts, content_by_path[path] or "") end
			end
			write_sequence.set_current_operation(zip_file.read(function(reading_result)
				if reading_result.discriminator ~= "done" or #remaining_paths == 0 then return write_callback(reading_result) end
				memory_file_content.content = reading_result.value
				write_sequence.set_current_operation(open_folder(dependencies, create_memory_file(dependencies, memory_file_content), function(memory_folder_result)
					if memory_folder_result.discriminator ~= "done" then return write_callback(memory_folder_result) end
					root_folder = memory_folder_result.value
					local continue_writing = write_next_file
					if continue_writing then continue_writing() end
				end))
			end))
			return write_sequence.operation
		end } --: is(archive, ZipArchive)
		callback(results.success(archive))
	end)
	end))
	return operation_sequence.operation
end
function M.open_zip_content(dependencies, content, callback)
	--: is(dependencies, zip_format.ZipFormatDependencies); is(content, String); is(callback, results.ResultCallback(ZipArchive))
	--: returns(results.Operation)
	return M.open_zip_file(dependencies, create_memory_file(dependencies, { content = content }), callback)
end

return M
