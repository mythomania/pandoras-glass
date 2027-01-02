-- A folder in S3-compatible storage (net.smithy, data/net/s3.json).
--
-- S3 has no folders, only keys that contain "/". As in most programs, a new folder is an empty object with the key "NAME/". Folders of
-- other programs may have no such object, and only exist while they contain something. Keys that aren't possible in a folder, such as
-- "a//b", aren't listed.
--
-- Changes use conditional requests, so nothing is overwritten unnoticed. Exceptions:
--   Whether a folder with the name of a new file exists, or the reverse, can only be checked beforehand.
--   Folders are only identified by their name, so another folder with this name counts as the same.
--   Tags can't be set conditionally, so they can be set for an object that has just replaced this one.
--
-- S3 can't rename, so only folder.move_file_by_copying works. Links, the executable permission and subscribe_to_changes aren't supported.
-- If the program is killed during an upload in parts, the uploaded parts remain and cost money until they are removed.
local folders = require("folders.folder")
local results_from_responses = require("services.results_from_responses")
local path_locations = require("folders.path_locations")
local results = require("results")
local s3_objects = require("files.s3_objects")
local s3 = require("services.s3")
local services = require("net.service")
local rfc3339 = require("services.rfc3339")

-- path: The prefix of all keys in the folder, such as "photos/2026/", or "" for the whole bucket.
--: S3FolderOptions = { event_loop = results.EventLoop, connection = services.Connection, bucket = String, key_prefix = String }
--: local Operation = results.Operation
--: local NoValue = results.NoValue
--: local S3ObjectSummary = s3_objects.S3ObjectSummary

return function(options)
	--: is(options, S3FolderOptions)
	--: returns(folders.Folder)
	local event_loop, connection, bucket = options.event_loop, options.connection, options.bucket
	local M = {}
	local objects = s3_objects.create_s3_objects({ event_loop = event_loop, connection = connection, bucket = bucket, key_property = nil })
	local locations, create_already_exists_error, error_result_from_conditional_outcome, write_object, create_writer_opener = objects.path_locations, s3_objects.create_already_exists_error, s3_objects.error_result_from_conditional_outcome, objects.write, objects.create_writer_opener

	-- Calls continuation with whether any key other than excluded_key starts with prefix.
	local function check_has_objects(operation_sequence, prefix, excluded_key, on_error, continuation)
		--: is(operation_sequence, results.OperationSequence)
		--: is(prefix, String)
		--: is(excluded_key, Optional(String))
		--: is(on_error, Function({ results.ErrorResult }, {}))
		--: is(continuation, Function({ Boolean }, {}))
		--: returns()
		operation_sequence.set_current_operation(s3.ListObjectsV2(connection, { Bucket = bucket, Prefix = prefix, MaxKeys = 2 }, results_from_responses.create_response_callback(false, on_error, function(response)
			--: is(response, s3.ListObjectsV2_result)
			local has_objects = false
			for _, object in ipairs(response.Contents or {}) do has_objects = has_objects or object.Key ~= excluded_key end
			continuation(has_objects)
		end)))
	end

	function M.create_file_entry(key, object_summary)
		--: is(key, String)
		--: is(object_summary, S3ObjectSummary)
		--: returns(folders.FileEntry)
		local latest_state = { object_summary = object_summary } --: is(latest_state, s3_objects.LatestObjectState)
		return locations.register_file_entry(key, { discriminator = "file", entity_tag = object_summary.entity_tag, name = object_summary.name, file = objects.file(key, object_summary, latest_state), has_same_path = path_locations.never_same, known_hard_link_count = 1, remove = function(callback) return objects.delete(key, latest_state.object_summary, callback) end })
	end

	function M.create_subfolder_entry(key_prefix, name)
		--: is(key_prefix, String)
		--: is(name, String)
		--: returns(folders.Subfolder)
		return locations.register_subfolder(key_prefix:sub(1, -2), folders.subfolder_from_folder(name, M.folder(key_prefix), { entity_tag = key_prefix, is_same_as = path_locations.never_same, has_same_path = path_locations.never_same, remove_if_empty = function(callback)
			local operation_sequence = results.create_operation_sequence()
			check_has_objects(operation_sequence, key_prefix, key_prefix, callback, function(has_objects)
				if has_objects then return callback(results.failed(name .. " isn't empty")) end
				operation_sequence.set_current_operation(s3.DeleteObject(connection, { Bucket = bucket, Key = key_prefix }, results_from_responses.create_response_callback(true, callback, function()
					locations.record_removal(key_prefix:sub(1, -2))
					callback(results.success_without_value)
				end)))
			end)
			return operation_sequence.operation
		end }))
	end

	function M.folder(key_prefix)
		--: is(key_prefix, String)
		--: returns(folders.Folder)
		local function list(continuation_token, callback)
			--: is(continuation_token, Optional(String))
			--: is(callback, results.ResultCallback(results.ListPage(folders.Entry)))
			--: returns(Operation)
			return s3.ListObjectsV2(connection, { Bucket = bucket, Prefix = key_prefix, Delimiter = "/", ContinuationToken = continuation_token }, results_from_responses.create_response_callback(false, callback, function(response)
				--: is(response, s3.ListObjectsV2_result)
				local entries, next_token = {}, response.NextContinuationToken
				--: is(entries, List(folders.Entry))
				for _, common_prefix in ipairs(response.CommonPrefixes or {}) do
					local subfolder_prefix = common_prefix.Prefix or ""
					local name = subfolder_prefix:sub(#key_prefix + 1, -2)
					if not folders.find_name_error(name) then entries[#entries + 1] = M.create_subfolder_entry(subfolder_prefix, name) end
				end
				for _, object in ipairs(response.Contents or {}) do
					local key = object.Key or ""
					local name = key:sub(#key_prefix + 1)
					if not folders.find_name_error(name) then entries[#entries + 1] = M.create_file_entry(key, { name = name, size = object.Size or 0, changed_at_unix_seconds = rfc3339.unix_seconds_from_timestamp(object.LastModified or ""), entity_tag = object.ETag or "" }) end
				end
				callback(results.success_with_list_page(entries, next_token and function(page_callback) return list(next_token, page_callback) end))
			end))
		end
		local function create_entry_factory(name)
			--: is(name, String)
			--: returns(Function({ S3ObjectSummary }, { folders.FileEntry }))
			return function(object_summary) return M.create_file_entry(key_prefix .. name, object_summary) end
		end
		return {
			-- Listing the prefix returns the exact name first. The folder needs a second request, because "NAME-other" can come before
			-- "NAME/".
			find_entry_by_name = function(name, callback)
				if folders.find_name_error(name) then return results.deliver_later(event_loop, callback, results.success(nil)) end
				local operation_sequence = results.create_operation_sequence()
				operation_sequence.set_current_operation(s3.ListObjectsV2(connection, { Bucket = bucket, Prefix = key_prefix .. name, MaxKeys = 1 }, results_from_responses.create_response_callback(false, callback, function(response)
					--: is(response, s3.ListObjectsV2_result)
					local first_object = response.Contents and response.Contents[1]
					if not first_object then return callback(results.success(nil)) end
					if first_object.Key == key_prefix .. name then return callback(results.success(M.create_file_entry(key_prefix .. name, { name = name, size = first_object.Size or 0, changed_at_unix_seconds = rfc3339.unix_seconds_from_timestamp(first_object.LastModified or ""), entity_tag = first_object.ETag or "" }))) end
					check_has_objects(operation_sequence, key_prefix .. name .. "/", nil, callback, function(has_objects) callback(results.success(has_objects and M.create_subfolder_entry(key_prefix .. name .. "/", name) or nil)) end)
				end)))
				return operation_sequence.operation
			end,
			list = function(callback) return list(nil, callback) end,
			add_file = function(new_file, callback)
				local name = new_file.name
				local error_message = folders.find_name_error(name)
				if error_message then return results.deliver_later(event_loop, callback, results.failed(error_message)) end
				local operation_sequence = results.create_operation_sequence()
				check_has_objects(operation_sequence, key_prefix .. name .. "/", nil, callback, function(has_objects)
					if has_objects then return callback(create_already_exists_error(name)) end
					write_object(operation_sequence, key_prefix .. name, name, new_file.content, nil, nil, create_entry_factory(name), callback)
				end)
				return operation_sequence.operation
			end,
			add_file_in_chunks = function(new_file, callback)
				local name = new_file.name
				local error_message = folders.find_name_error(name)
				if error_message then return results.deliver_later(event_loop, callback, results.failed(error_message)) end
				local operation_sequence = results.create_operation_sequence()
				check_has_objects(operation_sequence, key_prefix .. name .. "/", nil, callback, function(has_objects)
					if has_objects then return callback(create_already_exists_error(name)) end
					operation_sequence.set_current_operation(create_writer_opener(key_prefix .. name, name, nil, nil, create_entry_factory(name))(callback))
				end)
				return operation_sequence.operation
			end,
			add_folder = function(name, callback)
				local error_message = folders.find_name_error(name)
				if error_message then return results.deliver_later(event_loop, callback, results.failed(error_message)) end
				local operation_sequence, subfolder_prefix = results.create_operation_sequence(), key_prefix .. name .. "/"
				check_has_objects(operation_sequence, subfolder_prefix, nil, callback, function(has_objects)
					if has_objects then return callback(create_already_exists_error(name)) end
					operation_sequence.set_current_operation(s3.ListObjectsV2(connection, { Bucket = bucket, Prefix = key_prefix .. name, MaxKeys = 1 }, results_from_responses.create_response_callback(false, callback, function(response)
						--: is(response, s3.ListObjectsV2_result)
						-- Keys are sorted, so the exact name comes first.
						local first_object = response.Contents and response.Contents[1]
						if first_object and first_object.Key == key_prefix .. name then return callback(create_already_exists_error(name)) end
						operation_sequence.set_current_operation(s3.PutObject(connection, { Bucket = bucket, Key = subfolder_prefix, Body = "", IfNoneMatch = "*" }, function(put_response, outcome)
							if put_response then callback(results.success(M.create_subfolder_entry(subfolder_prefix, name))) else callback(error_result_from_conditional_outcome(outcome, create_already_exists_error(name))) end
						end))
					end)))
				end)
				return operation_sequence.operation
			end,
		}
	end

	return M.folder(options.key_prefix)
end
