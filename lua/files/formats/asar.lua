-- asar archives, which Electron apps use, as a container format. Only the code of Electron describes the format (github.com/electron/asar):
-- the sizes of two Chromium pickles, then JSON with all names, sizes and offsets, then the contents one after the other.
--
-- Files marked as "unpacked" are in a folder beside the archive, called like it with ".unpacked" appended. They are listed, but can't be
-- read here. If the archive contains hashes of its files, new files get hashes too. Electron can be built to compare the hash of the JSON,
-- which is then in the program (Windows) or its Info.plist (macOS). Nothing in the archive indicates that, and the program doesn't start
-- with a changed archive.
local archives = require("files.archive")
local container_formats = require("files.container_formats")
local files = require("files.file")
local hashes = require("web.hash")
local json = require("web.json")
local results = require("results")
local decompressed_random_access = require("files.decompressed_random_access")

--: local Running = results.Operation
-- path_names: From the top folder. A list, because the names in a malicious archive can contain "/".
-- fields: The JSON fields, except for the files in a folder.
-- content_offset: From the end of the JSON.
-- error_message: Why the content can't be read.
--: AsarEntry = { path_names = List(String), fields = Map(String, json.Json), content_offset = Optional(Number), size = Number, error_message = Optional(String) }
--: AsarFolderTree = { fields = Map(String, json.Json), files = Map(String, AsarFolderTree) }
-- content_start_offset: The end of the JSON.
--: AsarDirectory = { content_start_offset = Number, has_hashes = Boolean, fields = Map(String, json.Json) }

-- Limits for damaged or malicious archives. The JSON of a large program has a few megabytes.
local MAX_DIRECTORY_BYTES, MAX_DEPTH = 2 ^ 27, 1000
-- Electron also hashes each block of this size.
local HASH_BLOCK_BYTES = 4 * 2 ^ 20

local function uint32_from_bytes(text, position)
	--: is(text, String); is(position, Number)
	--: returns(Number)
	return (text:byte(position + 1) or 0) + (text:byte(position + 2) or 0) * 256 + (text:byte(position + 3) or 0) * 65536 + (text:byte(position + 4) or 0) * 2 ^ 24
end
local function bytes_from_uint32(value)
	--: is(value, Number)
	--: returns(String)
	return string.char(value % 256, math.floor(value / 256) % 256, math.floor(value / 65536) % 256, math.floor(value / 2 ^ 24) % 256)
end
local function get_object_fields(value)
	--: is(value, Optional(json.Json))
	--: returns(Optional(Map(String, json.Json)))
	if type(value) == "table" and value.discriminator == "object" then return value.fields end
	return nil
end
-- Returns the size of the JSON from the four numbers in front of it (base/pickle.h of Chromium), or nil if it isn't an asar archive.
local function parse_directory_size(header)
	--: is(header, String)
	--: returns(Optional(Number))
	local byte_count = uint32_from_bytes(header, 12)
	if #header < 16 or uint32_from_bytes(header, 0) ~= 4 or uint32_from_bytes(header, 8) ~= 4 + byte_count + -byte_count % 4 or uint32_from_bytes(header, 4) ~= uint32_from_bytes(header, 8) + 4 then return nil end
	return byte_count
end

return function(event_loop)
	--: is(event_loop, results.EventLoop)
	--: returns(container_formats.ContainerFormat)
	local directory_by_listing = weak_map() --: is(directory_by_listing, Map(archives.ArchiveListing, AsarDirectory))
	local entry_by_item = weak_map() --: is(entry_by_item, Map(archives.ArchiveItem, AsarEntry))

	local function list_items(operation_sequence, file, fail, continuation)
		--: is(operation_sequence, results.OperationSequence)
		--: is(file, files.File)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(continuation, Function({ archives.ArchiveListing }, {}))
		--: returns()
		operation_sequence.set_current_operation(file.read_part({ from_byte = 0, byte_count = 16 }, function(header_result)
			if header_result.discriminator ~= "done" then return fail(header_result) end
			local listing = { items = {}, problems = {}, data_losses_on_archive_change = {} } --: is(listing, archives.ArchiveListing)
			if header_result.value == "" then
				directory_by_listing[listing] = { content_start_offset = 0, has_hashes = false, fields = {} }
				return continuation(listing)
			end
			local byte_count = parse_directory_size(header_result.value)
			if not byte_count or byte_count > MAX_DIRECTORY_BYTES then return fail(results.failed("it isn't an asar archive")) end
			operation_sequence.set_current_operation(file.read_part({ from_byte = 16, byte_count = byte_count }, function(part_result)
				if part_result.discriminator ~= "done" then return fail(part_result) end
				local value, parse_error = nil, nil
				--: is(value, Optional(json.Json)); is(parse_error, Optional(String))
				if #part_result.value == byte_count and json.is_utf8(part_result.value) then value, parse_error = json.parse(part_result.value, MAX_DEPTH) end
				local root_fields = get_object_fields(value)
				if not root_fields then return fail(results.failed("this asar archive is damaged: " .. (parse_error or "its list of files can't be read"))) end
				local directory = { content_start_offset = 8 + uint32_from_bytes(header_result.value, 4), has_hashes = false, fields = root_fields } --: is(directory, AsarDirectory)
				directory_by_listing[listing] = directory
				local items = listing.items
				local function add_items(parent_names, file_by_name)
					--: is(parent_names, List(String))
					--: is(file_by_name, Map(String, json.Json))
					--: returns()
					local names = {}
					--: is(names, List(String))
					for name in pairs(file_by_name) do names[#names + 1] = name end
					table.sort(names)
					for _, name in ipairs(names) do
						local fields, path_names = get_object_fields(file_by_name[name]), {}
						--: is(path_names, List(String))
						for i, parent_name in ipairs(parent_names) do path_names[i] = parent_name end
						path_names[#path_names + 1] = name
						local path = table.concat(path_names, "/")
						if fields then
							local subfolder_fields, link_target, size, offset = get_object_fields(fields.files), fields.link, fields.size, tonumber(type(fields.offset) == "string" and fields.offset or "")
							local item = { path = path, discriminator = "other", size_bytes = nil, changed_at_unix_seconds = nil, is_program = nil, link_target = nil, file_id = nil } --: is(item, archives.ArchiveItem)
							local entry = { path_names = path_names, fields = fields, content_offset = offset, size = type(size) == "number" and size or 0, error_message = nil } --: is(entry, AsarEntry)
							if subfolder_fields then item.discriminator = "folder"
							elseif type(link_target) == "string" then
								-- In asar archives, link targets are relative to the top folder and not to the folder of the link.
								item.discriminator, item.link_target = "link", ("../"):rep(#parent_names) .. link_target
							elseif type(size) == "number" and size >= 0 and size == math.floor(size) then
								item.discriminator, item.size_bytes, item.is_program = "file", size, fields.executable == true
								if fields.unpacked == true then entry.error_message = "it's stored outside the archive, in the .unpacked folder"
								elseif not offset or offset < 0 or offset ~= math.floor(offset) then entry.error_message = "the archive has no offset for it"
								elseif file.size_bytes and directory.content_start_offset + offset + size > file.size_bytes then entry.error_message = "it's truncated" end
								directory.has_hashes = directory.has_hashes or fields.integrity ~= nil
							end
							entry_by_item[item], items[#items + 1] = entry, item
							if subfolder_fields then add_items(path_names, subfolder_fields) end
						else listing.problems[#listing.problems + 1] = path .. " can't be read" end
					end
				end
				add_items({}, get_object_fields(root_fields.files) or {})
				continuation(listing)
			end))
		end))
	end

	local function open_item_content(file, item)
		--: is(file, files.File)
		--: is(item, archives.ArchiveItem)
		--: returns(archives.ArchiveItemContent)
		local entry = assert(entry_by_item[item])
		return { unpacked_bytes_before_item = file.unpacked_bytes_before_start, read_part = function(range, callback)
			if entry.error_message then return results.deliver_later(event_loop, callback, results.failed(entry.error_message)) end
			local operation_sequence, byte_count = results.create_operation_sequence(), math.max(0, math.min(range.byte_count, entry.size - range.from_byte))
			operation_sequence.set_current_operation(file.read_part({ from_byte = 0, byte_count = 8 }, function(header_result)
				if header_result.discriminator ~= "done" then return callback(header_result) end
				if byte_count == 0 then return callback(results.success("")) end
				operation_sequence.set_current_operation(file.read_part({ from_byte = 8 + uint32_from_bytes(header_result.value, 4) + (entry.content_offset or 0) + range.from_byte, byte_count = byte_count }, function(part_result)
					if part_result.discriminator == "done" and #part_result.value ~= byte_count then callback(results.failed("the archive is incomplete")) else callback(part_result) end
				end))
			end))
			return operation_sequence.operation
		end }
	end

	-- Passes the value of the "integrity" field to continuation.
	local function hash_content(operation_sequence, added_content, fail, continuation)
		--: is(operation_sequence, results.OperationSequence)
		--: is(added_content, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(continuation, Function({ json.Json }, {}))
		--: returns()
		local content_digest, block_digest, block_byte_count, block_hashes = hashes.create_sha256_digest(), hashes.create_sha256_digest(), 0, {}
		--: is(block_hashes, List(json.Json))
		decompressed_random_access.process_in_steps(event_loop, operation_sequence, added_content, function(chunk)
			content_digest.add_bytes(chunk)
			block_digest.add_bytes(chunk)
			block_byte_count = block_byte_count + #chunk
			-- HASH_BLOCK_BYTES is a multiple of the chunk size, so a chunk never contains the end of a block in its middle.
			if block_byte_count == HASH_BLOCK_BYTES then block_hashes[#block_hashes + 1], block_digest, block_byte_count = hashes.hex_from_bytes(block_digest.finish()), hashes.create_sha256_digest(), 0 end
			return nil
		end, function()
			if operation_sequence.is_canceled() then return fail({ discriminator = "stopped" }) end
			if block_byte_count > 0 or #block_hashes == 0 then block_hashes[#block_hashes + 1] = hashes.hex_from_bytes(block_digest.finish()) end
			continuation({ discriminator = "object", fields = { algorithm = "SHA256", hash = hashes.hex_from_bytes(content_digest.finish()), blockSize = HASH_BLOCK_BYTES, blocks = { discriminator = "list", items = block_hashes } } })
		end)
	end

	local function encode_change(operation_sequence, change, fail, continuation)
		--: is(operation_sequence, results.OperationSequenceWithProgress)
		--: is(change, archives.ArchiveChange)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(continuation, Function({ archives.ArchiveChangeWriter }, {}))
		--: returns()
		local directory, segments, new_content_offset, added_item = assert(directory_by_listing[change.listing]), {}, 0, change.added_item
		--: is(segments, List(archives.ArchiveSegment))
		local root_tree, new_offset_by_old_range = { fields = {}, files = {} }, {} --: is(root_tree, AsarFolderTree); is(new_offset_by_old_range, Map(String, Number))
		-- Adds the fields of an item, and the folders that contain it.
		local function put_fields(path_names, fields)
			--: is(path_names, List(String))
			--: is(fields, Map(String, json.Json))
			--: returns()
			local tree = root_tree
			for _, name in ipairs(path_names) do
				local files = tree.files
				local subfolder = files[name]
				if not subfolder then
					local new_subfolder = { fields = { files = { discriminator = "object", fields = {} } }, files = {} } --: is(new_subfolder, AsarFolderTree)
					files[name] = new_subfolder
					subfolder = files[name]
				end
				tree = subfolder
			end
			tree.fields = fields
		end
		local function split_path(path)
			--: is(path, String)
			--: returns(List(String))
			local path_names = {}
			--: is(path_names, List(String))
			for name in path:gmatch("[^/]+") do path_names[#path_names + 1] = name end
			return path_names
		end
		for _, kept_item in ipairs(change.kept_items) do
			local entry = assert(entry_by_item[kept_item.item])
			local path_names = kept_item.new_path and split_path(kept_item.new_path) or entry.path_names
			local fields = {}
			--: is(fields, Map(String, json.Json))
			for name, value in pairs(entry.fields) do fields[name] = value end
			local offset = entry.content_offset
			if offset and not entry.error_message then
				-- Files that share the same bytes still share them. Otherwise a small archive could become a huge one.
				local old_range = ("%.0f %.0f"):format(offset, entry.size)
				local new_offset = new_offset_by_old_range[old_range]
				if not new_offset then
					new_offset = new_content_offset
					new_offset_by_old_range[old_range], new_content_offset = new_content_offset, new_content_offset + entry.size
					segments[#segments + 1] = archives.create_range_segment(directory.content_start_offset + offset, entry.size)
				end
				fields.offset = ("%.0f"):format(new_offset)
			end
			if kept_item.new_is_program ~= nil then fields.executable = kept_item.new_is_program or nil end
			put_fields(path_names, fields)
		end
		local function json_from_tree(tree)
			--: is(tree, AsarFolderTree)
			--: returns(json.Json)
			if not get_object_fields(tree.fields.files) then return { discriminator = "object", fields = tree.fields } end
			local fields, subfolder_fields = {}, {}
			--: is(fields, Map(String, json.Json)); is(subfolder_fields, Map(String, json.Json))
			for name, value in pairs(tree.fields) do fields[name] = value end
			for name, file in pairs(tree.files) do subfolder_fields[name] = json_from_tree(file) end
			fields.files = { discriminator = "object", fields = subfolder_fields }
			return { discriminator = "object", fields = fields }
		end
		local function finish()
			root_tree.fields = { files = { discriminator = "object", fields = {} } }
			for name, value in pairs(directory.fields) do if name ~= "files" then root_tree.fields[name] = value end end
			local directory_json = json.serialize(json_from_tree(root_tree))
			local padded_json = directory_json .. ("\0"):rep(-#directory_json % 4)
			table.insert(segments, 1, archives.segment_from_bytes(bytes_from_uint32(4) .. bytes_from_uint32(#padded_json + 8) .. bytes_from_uint32(#padded_json + 4) .. bytes_from_uint32(#directory_json) .. padded_json))
			continuation({ segments_before_content = segments, encode_content_chunk = function(chunk) return chunk end, get_segments_after_content = function() return {} end, archive_size_bytes = nil })
		end
		if not added_item then return finish() end
		if not json.is_utf8(added_item.path) then return fail(results.failed("names in an asar archive must be valid UTF-8")) end
		if added_item.discriminator == "folder" then
			put_fields(split_path(added_item.path), { files = { discriminator = "object", fields = {} } })
			return finish()
		end
		local added_content = added_item.content or ""
		local fields = { size = #added_content, offset = ("%.0f"):format(new_content_offset) } --: is(fields, Map(String, json.Json))
		if added_item.is_program then fields.executable = true end
		segments[#segments + 1] = archives.segment_from_bytes(added_content)
		put_fields(split_path(added_item.path), fields)
		if not directory.has_hashes then return finish() end
		hash_content(operation_sequence, added_content, fail, function(integrity)
			fields.integrity = integrity
			finish()
		end)
	end

	return archives.create_archive_format({ event_loop = event_loop, codec = { name = "asar", needs_size_in_advance = false, can_write_in_chunks = false, can_store_links = false, can_store_is_program = true, can_store_hard_links = false, list_items = list_items, open_item_content = open_item_content, encode_change = encode_change, is_recognized = function(file, callback)
		return file.read_part({ from_byte = 0, byte_count = 17 }, function(part_result) if part_result.discriminator == "done" then callback(results.success(parse_directory_size(part_result.value) ~= nil and part_result.value:sub(17) == "{")) else callback(part_result) end end)
	end } })
end
