-- Stores the large contents of a store, such as images, videos and books, as files. Each file is written once and is named by the SHA-256
-- of its bytes. docs/store.md, "Parts and large contents", explains why. The references to them are in object_store.store_database, and
-- object_store.store decides who may read them.
--
-- A content hash is the 32 bytes of the SHA-256, not its hexadecimal digits. An incoming file is one whose content isn't stored yet. Its
-- name starts with "new-".
local create_sha256_digest = require("object_store.incremental_sha256")
local hash = require("web.hash")
local store_database = require("object_store.store_database")
local file_system = require("files.file_system")
local memories = require("bind.memory")

local M = {}

-- How much one step reads, hashes and writes. Takes about 3 ms.
local CHUNK_BYTES = 2 ^ 18
-- Files that nothing refers to are kept for so long, because a change that refers to them may be about to be made.
local MIN_UNUSED_AGE_SECONDS = 86400
-- How many files one cleanup step checks.
local MAX_FILES_PER_STEP = 100

-- directory: is created when it is first needed
--: ContentFilesOptions = { files = file_system.FileSystem, memory = memories.Memory, directory = String, random_bytes = Function({ Number }, { String }), now_unix_seconds = Function({}, { Number }) }
--: is_data_type(ContentFilesOptions)
-- Does a small part of the work. Returns whether storing has ended, and then the content hash and the size in bytes, or nil, nil and an
-- error message. The last step waits for the disk.
--: StoreContentStep = Function({}, { Boolean, Optional(String), Optional(Number), Optional(String) })

local ContentFiles = {}
ContentFiles.__index = ContentFiles
local IncomingFile = {}
IncomingFile.__index = IncomingFile

function M.open_content_files(options)
	--: is(options, ContentFilesOptions)
	--: returns(ContentFiles)
	return setmetatable({ files = options.files, memory = options.memory, directory = options.directory, random = options.random_bytes, clock = options.now_unix_seconds }, ContentFiles)
end

local function path_in_directory(self, name)
	--: is(self, ContentFiles)
	--: is(name, String)
	--: returns(String)
	return self.directory .. "/" .. name
end

function ContentFiles:get_path(content_hash)
	--: is(content_hash, String)
	--: returns(String)
	return path_in_directory(self, hash.hex_from_bytes(content_hash))
end

function ContentFiles:has_content(content_hash)
	--: is(content_hash, String)
	--: returns(Boolean)
	return self.files.stat(self:get_path(content_hash)) ~= nil
end

function ContentFiles:create_incoming_name()
	--: returns(String)
	return "new-" .. hash.hex_from_bytes(self.random(16))
end

-- Returns nil and an error message if the file can't be created.
function ContentFiles:create_incoming_file()
	--: returns(Optional(IncomingFile), Optional(String))
	local is_created, error_message = self.files.create_private_directories(self.directory)
	if not is_created then return nil, error_message end
	local name = self:create_incoming_name()
	local file, create_error = self.files.create_private_file(path_in_directory(self, name))
	if not file then return nil, create_error end
	return setmetatable({ name = name, file = file, memory = self.memory }, IncomingFile)
end

-- Returns true, or nil and an error message.
function IncomingFile:append(text)
	--: is(text, String)
	--: returns(Optional(Boolean), Optional(String))
	return self.file:write(self.memory.view(text))
end

function IncomingFile:close()
	--: returns()
	self.file:close()
end

function ContentFiles:remove_incoming_file(name)
	--: is(name, String)
	--: returns()
	self.files.remove_file_or_link(path_in_directory(self, name))
end

-- Returns up to `count` bytes, fewer at the end of the content, or nil and an error message. offset: starts at 0
function ContentFiles:read_content(content_hash, offset, count)
	--: is(content_hash, String)
	--: is(offset, Number); is(count, Number)
	--: returns(Optional(String), Optional(String))
	local file, error_message = self.files.open_file_for_reading(self:get_path(content_hash))
	if not file then return nil, error_message end
	local bytes, read_error = file:read_at(offset, count)
	file:close()
	if not bytes then return nil, read_error end
	return bytes:text(0, bytes:size())
end

-- Returns a function that stores a content step by step. The content is the incoming file with this name or, if there is a source_path, a
-- copy of that file, which is first written to an incoming file with this name. If the process ends before the last step, storing can be
-- started again with the same arguments.
function ContentFiles:create_store_step_function(incoming_name, source_path)
	--: is(incoming_name, String)
	--: is(source_path, Optional(String))
	--: returns(StoreContentStep)
	local files, incoming_path = self.files, path_in_directory(self, incoming_name)
	local buffer, sha256_digest, size = self.memory.Bytes(CHUNK_BYTES), create_sha256_digest(self.memory), 0
	local source_file, incoming_file = nil, nil
	--: is(source_file, Optional(file_system.OpenFile))
	--: is(incoming_file, Optional(file_system.OpenFile))
	local function open_files()
		--: returns(Boolean, Optional(String))
		if not source_path then
			local file, error_message = files.open_file_for_reading(incoming_path)
			source_file, incoming_file = file, file
			return file ~= nil, error_message
		end
		local is_created, error_message = files.create_private_directories(self.directory)
		if not is_created then return false, error_message end
		-- Reading something else, such as a pipe, might never end.
		if files.find_file_type(source_path) ~= "file" then return false, "there is no file " .. source_path end
		local file, open_error = files.open_file_for_reading(source_path)
		if not file then return false, open_error end
		source_file = file
		-- Left by an earlier attempt that was interrupted.
		files.remove_file_or_link(incoming_path)
		local new_file, create_error = files.create_private_file(incoming_path)
		incoming_file = new_file
		return new_file ~= nil, create_error
	end
	local function fail(error_message)
		--: is(error_message, Optional(String))
		--: returns(Boolean, Optional(String), Optional(Number), Optional(String))
		if source_file then source_file:close() end
		if incoming_file then incoming_file:close() end
		files.remove_file_or_link(incoming_path)
		return true, nil, nil, error_message or "it can't be stored"
	end
	local step = function()
		if not source_file then
			local is_open, open_error = open_files()
			if not is_open then return fail(open_error) end
		end
		local open_source, open_target = source_file, incoming_file
		if not open_source or not open_target then return fail(nil) end
		local read_byte_count, read_error = open_source:read_into(buffer)
		if not read_byte_count then return fail(read_error) end
		sha256_digest.add_memory_bytes(buffer, read_byte_count)
		size = size + read_byte_count
		if source_path and read_byte_count > 0 then
			local is_written, write_error = open_target:write(buffer:view(0, read_byte_count))
			if not is_written then return fail(write_error) end
		end
		if read_byte_count == CHUNK_BYTES then return false end
		-- Syncs the bytes, renames the file, and then syncs the directory. The caller learns of the content only after that, so no change
		-- can refer to a content that a power failure would remove.
		local is_synced, sync_error = open_target:sync()
		if not is_synced then return fail(sync_error) end
		open_source:close()
		open_target:close()
		local content_hash = sha256_digest.finish_hash()
		-- An existing file with this name has the same bytes, unless it is damaged. Replacing it also renews its modification time, so it
		-- isn't cleaned up.
		local is_renamed, rename_error = files.rename_and_replace(incoming_path, self:get_path(content_hash))
		if not is_renamed then return fail(rename_error) end
		local is_directory_synced, directory_sync_error = files.sync_directory(self.directory)
		if not is_directory_synced then return true, nil, nil, directory_sync_error end
		return true, content_hash, size
	end
	--: is(step, StoreContentStep)
	return step
end

-- Removes the file of a content that was erased from the store. Keeps a file that was modified after that: it was stored again, for a
-- change that is about to refer to it.
function ContentFiles:remove_erased_content(content_hash, erased_at_unix_seconds)
	--: is(content_hash, String); is(erased_at_unix_seconds, Number)
	--: returns()
	local path = self:get_path(content_hash)
	local stat = self.files.stat(path)
	if stat and stat.mtime <= erased_at_unix_seconds then self.files.remove_file_or_link(path) end
end

local function hash_from_file_name(name)
	--: is(name, String)
	--: returns(Optional(String))
	if #name ~= 64 or name:find("[^0-9a-f]") then return nil end
	return (name:gsub("..", function(hex_digits)
		--: is(hex_digits, String)
		return string.char(tonumber(hex_digits, 16) or 0)
	end))
end

-- Returns a function that removes old files that no change refers to, which processes leave when they are interrupted. Each call does a
-- small part of the work and returns whether there is more.
function ContentFiles:create_cleanup_step_function(database)
	--: is(database, store_database.StoreDatabase)
	--: returns(Function({}, { Boolean }))
	local directory_entries, entry_index = self.files.list_directory(self.directory) or {}, 0
	return function()
		for _ = 1, MAX_FILES_PER_STEP do
			entry_index = entry_index + 1
			local directory_entry = directory_entries[entry_index]
			if not directory_entry then return false end
			local content_hash = hash_from_file_name(directory_entry.name)
			-- Files with other names don't belong to the store.
			if directory_entry.name:match("^new%-%x+$") or content_hash and not database:is_known_content(content_hash) then
				local file_path = path_in_directory(self, directory_entry.name)
				-- Checks again while no other process can write: one could have just referred to the content, or stored it again.
				database:run_exclusively(function()
					local stat = self.files.stat(file_path)
					if stat and stat.mtime < self.clock() - MIN_UNUSED_AGE_SECONDS and not (content_hash and database:is_known_content(content_hash)) then self.files.remove_file_or_link(file_path) end
				end)
			end
		end
		return true
	end
end

M.ContentFiles = ContentFiles

return M
