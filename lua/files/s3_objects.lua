-- The objects of a bucket in S3-compatible storage (net.smithy, data/net/s3.json) as Files. folders.s3_folder and collections.s3_collection
-- decide which ones are shown and how they are found.
--
-- The properties of an object are its tags, "Content-Type", and user metadata with the prefix "x-amz-meta-". The last two can only be set
-- together with the content, so a File can't change them. Tags with the name of one of these or of key_property are ignored. Replacing the
-- content keeps all properties. Tags can only be written all at once, so if others change one at the same moment, one of the changes is
-- lost.
local files = require("files.file")
local text_properties = require("files.text_properties")
local results_from_responses = require("services.results_from_responses")
local http = require("net.http")
local path_locations = require("folders.path_locations")
local property = require("search.property")
local results = require("results")
local s3 = require("services.s3")
local services = require("net.service")

-- key_property: The name of a property that contains the key of the object. nil if there is none.
--: S3ObjectOptions = { event_loop = results.EventLoop, connection = services.Connection, bucket = String, key_property = Optional(String) }
--: local Operation = results.Operation
--: local NoValue = results.NoValue
--: local CallOutcome = services.CallOutcome
-- name: For error messages.
--: S3ObjectSummary = { name = String, size = Number, changed_at_unix_seconds = Optional(Number), entity_tag = String }
-- Shared with a FileEntry, so that it is informed of changes made through its file.
--: LatestObjectState = { object_summary = S3ObjectSummary }
--: S3ObjectProperties = { object_tags = List(s3.Tag), metadata = Map(String, String), content_type = Optional(String) }
--: S3UploadHeaders = { tagging = Optional(String), metadata = Optional(Map(String, String)), content_type = Optional(String) }

local CONTENT_TYPE_NAME, METADATA_PREFIX = "Content-Type", "x-amz-meta-"

-- S3 requires at least 5 MB for each part except the last, and allows 10000 parts. The parts get larger after every PARTS_PER_SIZE parts,
-- which allows 440 GB. In between their size stays the same, because some servers require equal parts.
local MIN_PART_BYTES, PARTS_PER_SIZE = 8 * 2 ^ 20, 1000

local M = {}

local function create_already_exists_error(name)
	--: is(name, String)
	--: returns(results.Failed)
	return results.failed(name .. " already exists")
end
M.create_already_exists_error = create_already_exists_error
-- Returns condition_error if the condition of the request wasn't met.
local function error_result_from_conditional_outcome(outcome, condition_error)
	--: is(outcome, CallOutcome)
	--: is(condition_error, results.Failed)
	--: returns(results.ErrorResult)
	if outcome.discriminator == "refused" and (outcome.code == "PreconditionFailed" or outcome.code == "NoSuchKey" or outcome.code == "412") then return condition_error end
	if outcome.discriminator == "refused" and outcome.code == "ConditionalRequestConflict" then return { discriminator = "not now", error_message = outcome.error_message, retry_after_ms = nil } end
	return results_from_responses.error_result_from_outcome(outcome, true)
end

M.error_result_from_conditional_outcome = error_result_from_conditional_outcome

local function create_upload_headers(object_properties)
	--: is(object_properties, Optional(S3ObjectProperties))
	--: returns(S3UploadHeaders)
	if not object_properties then return {} end
	local tags = {} --: is(tags, List(String))
	for i, tag in ipairs(object_properties.object_tags) do tags[i] = http.percent_encode(tag.Key) .. "=" .. http.percent_encode(tag.Value) end
	return { tagging = #tags > 0 and table.concat(tags, "&") or nil, metadata = next(object_properties.metadata) and object_properties.metadata or nil, content_type = object_properties.content_type }
end

function M.create_s3_objects(options)
	--: is(options, S3ObjectOptions)
	local event_loop, connection, bucket, key_property = options.event_loop, options.connection, options.bucket, options.key_property
	local s3_objects, object_locations, waiting_operations_by_key = {}, path_locations.create_path_locations(), {}
	--: is(waiting_operations_by_key, Map(String, List(Function({}, {}))))
	s3_objects.path_locations = object_locations

	local function is_only_set_with_content(name)
		--: is(name, String)
		--: returns(Boolean)
		return name == key_property or name == CONTENT_TYPE_NAME or name:sub(1, #METADATA_PREFIX) == METADATA_PREFIX
	end

	-- Calls on_error if the object has changed.
	local function read_properties_if_unchanged(operation_sequence, key, object_summary, on_error, continuation)
		--: is(operation_sequence, results.OperationSequence)
		--: is(key, String)
		--: is(object_summary, S3ObjectSummary)
		--: is(on_error, Function({ results.ErrorResult }, {}))
		--: is(continuation, Function({ S3ObjectProperties }, {}))
		--: returns()
		operation_sequence.set_current_operation(s3.HeadObject(connection, { Bucket = bucket, Key = key }, function(head_result, outcome)
			local changed_error = results.failed(object_summary.name .. " has changed since it was loaded")
			-- Responses to HEAD have no body, so there is no error code beyond the status.
			if not head_result then return on_error(outcome.discriminator == "refused" and (outcome.code == "404" or outcome.code == "NotFound" or outcome.code == "NoSuchKey") and changed_error or results_from_responses.error_result_from_outcome(outcome, false)) end
			if head_result.ETag ~= object_summary.entity_tag then return on_error(changed_error) end
			operation_sequence.set_current_operation(s3.GetObjectTagging(connection, { Bucket = bucket, Key = key }, function(response, error_outcome)
				if not response then return on_error(error_outcome.discriminator == "refused" and error_outcome.code == "NoSuchKey" and changed_error or results_from_responses.error_result_from_outcome(error_outcome, false)) end
				continuation({ object_tags = response.TagSet, metadata = head_result.Metadata or {}, content_type = head_result.ContentType })
			end))
		end))
	end

	local function list_object_properties(key, object_properties)
		--: is(key, String)
		--: is(object_properties, S3ObjectProperties)
		--: returns(List(property.Property))
		local properties = {} --: is(properties, List(property.Property))
		if key_property then properties[1] = { discriminator = "text", name = key_property, text = key } end
		if object_properties.content_type then properties[#properties + 1] = { discriminator = "text", name = CONTENT_TYPE_NAME, text = object_properties.content_type } end
		for name, text in pairs(object_properties.metadata) do properties[#properties + 1] = { discriminator = "text", name = METADATA_PREFIX .. name, text = text } end
		for _, tag in ipairs(object_properties.object_tags) do if not is_only_set_with_content(tag.Key) then properties[#properties + 1] = text_properties.property_from_stored_property({ name = tag.Key, text = tag.Value }) end end
		return properties
	end
	local function stored_properties_from_tags(tags)
		--: is(tags, List(s3.Tag))
		--: returns(List(text_properties.StoredProperty))
		local stored_properties = {} --: is(stored_properties, List(text_properties.StoredProperty))
		for i, tag in ipairs(tags) do stored_properties[i] = { name = tag.Key, text = tag.Value } end
		return stored_properties
	end

	-- Returns the key and the other properties of a new object, or nil and an error message if they can't be stored.
	function s3_objects.parse_object_properties(properties)
		--: is(properties, List(property.Property))
		--: returns(Optional({ key = Optional(String), object_properties = S3ObjectProperties }), Optional(String))
		local key, is_name_used, object_properties = nil, {}, { object_tags = {}, metadata = {}, content_type = nil }
		--: is(key, Optional(String)); is(is_name_used, Set(String)); is(object_properties, S3ObjectProperties)
		for _, listed_property in ipairs(properties) do
			local stored_property, error_message = text_properties.stored_property_from_property(listed_property)
			if not stored_property then return nil, error_message end
			local name, text = stored_property.name, stored_property.text
			if is_name_used[name] then return nil, "files there can only have one property called " .. name end
			is_name_used[name] = true
			if name == key_property then key = text
			elseif name == CONTENT_TYPE_NAME then object_properties.content_type = text
			elseif name:sub(1, #METADATA_PREFIX) == METADATA_PREFIX then
				local metadata_name = name:sub(#METADATA_PREFIX + 1)
				if metadata_name == "" or metadata_name:find("[^a-z0-9._-]") or text:find("[^\32-\126]") then return nil, "this store can't save " .. name .. ": names can only contain a-z, 0-9, \".\", \"_\" and \"-\", and values only ASCII" end
				object_properties.metadata[metadata_name] = text
			else object_properties.object_tags[#object_properties.object_tags + 1] = { Key = name, Value = text } end
		end
		return { key = key, object_properties = object_properties }
	end

	local function start_next_operation(key)
		--: is(key, String)
		--: returns()
		local waiting_operations = waiting_operations_by_key[key]
		local start_operation = waiting_operations and table.remove(waiting_operations, 1)
		if start_operation then start_operation() else waiting_operations_by_key[key] = nil end
	end

	-- Runs one change at a time per object, because tags are read, changed and written back.
	local function run_in_order(key, start_change, callback)
		--: is(key, String)
		--: is(start_change, Function({ results.OperationSequence, results.ResultCallback(NoValue) }, {}))
		--: is(callback, results.ResultCallback(NoValue))
		--: returns(Operation)
		local operation_sequence = results.create_operation_sequence()
		local function start_or_cancel()
			if operation_sequence.is_canceled() then return event_loop.schedule(function() start_next_operation(key) callback({ discriminator = "stopped" }) end, event_loop.now_ms()) end
			start_change(operation_sequence, function(result)
				start_next_operation(key)
				callback(result)
			end)
		end
		local waiting_operations = waiting_operations_by_key[key]
		if waiting_operations then waiting_operations[#waiting_operations + 1] = start_or_cancel else
			waiting_operations_by_key[key] = {}
			start_or_cancel()
		end
		return operation_sequence.operation
	end

	local function write_tags(operation_sequence, key, tags, callback)
		--: is(operation_sequence, results.OperationSequence)
		--: is(key, String)
		--: is(tags, List(s3.Tag))
		--: is(callback, results.ResultCallback(NoValue))
		--: returns()
		operation_sequence.set_current_operation(s3.PutObjectTagging(connection, { Bucket = bucket, Key = key, Tagging = { TagSet = tags } }, results_from_responses.create_response_callback(true, callback, function() callback(results.success_without_value) end)))
	end

	-- replaced_object: nil to create an object, which fails if there is one.
	-- object_properties: nil to keep those of replaced_object.
	function s3_objects.write(operation_sequence, key, name, content, replaced_object, object_properties, create_result, callback)
		--: is(operation_sequence, results.OperationSequence)
		--: is(key, String)
		--: is(name, String)
		--: is(content, String)
		--: is(replaced_object, Optional(S3ObjectSummary))
		--: is(object_properties, Optional(S3ObjectProperties))
		--: is(create_result, Function({ S3ObjectSummary }, { T }))
		--: is(callback, results.ResultCallback(T))
		--: returns()
		if replaced_object and not object_properties then return read_properties_if_unchanged(operation_sequence, key, replaced_object, callback, function(current_properties) s3_objects.write(operation_sequence, key, name, content, replaced_object, current_properties, create_result, callback) end) end
		local upload_headers = create_upload_headers(object_properties)
		operation_sequence.set_current_operation(s3.PutObject(connection, { Bucket = bucket, Key = key, Body = content, Tagging = upload_headers.tagging, Metadata = upload_headers.metadata, ContentType = upload_headers.content_type, IfMatch = replaced_object and replaced_object.entity_tag, IfNoneMatch = not replaced_object and "*" or nil }, function(response, outcome)
			if not response then return callback(error_result_from_conditional_outcome(outcome, replaced_object and results.failed(name .. " has changed since it was loaded") or create_already_exists_error(name))) end
			callback(results.success(create_result({ name = name, size = #content, changed_at_unix_seconds = nil, entity_tag = response.ETag or "" })))
		end))
	end

	-- Returns a function that opens a writer. The parameters are the same as for write.
	function s3_objects.create_writer_opener(key, name, replaced_object, object_properties, create_result)
		--: is(key, String)
		--: is(name, String)
		--: is(replaced_object, Optional(S3ObjectSummary))
		--: is(object_properties, Optional(S3ObjectProperties))
		--: is(create_result, Function({ S3ObjectSummary }, { T }))
		--: returns(Function({ results.ResultCallback(results.ContentWriter(T)) }, { Operation }))
		local condition_error = replaced_object and results.failed(name .. " has changed since it was loaded") or create_already_exists_error(name)
		return function(callback)
			local unsent_chunks, unsent_byte_count, total_byte_count, completed_parts, current_upload_id = {}, 0, 0, {}, nil
			--: is(unsent_chunks, List(String)); is(completed_parts, List(s3.CompletedPart)); is(current_upload_id, Optional(String))
			-- Sends unsent_chunks as one part. They stay unsent if it fails, so that finish can't skip them.
			local function send(operation_sequence, on_error, continuation)
				--: is(operation_sequence, results.OperationSequence)
				--: is(on_error, Function({ results.ErrorResult }, {}))
				--: is(continuation, Function({}, {}))
				--: returns()
				local upload_id = current_upload_id
				if not upload_id then
					if replaced_object and not object_properties then
						return read_properties_if_unchanged(operation_sequence, key, replaced_object, on_error, function(current_properties)
							object_properties = current_properties
							send(operation_sequence, on_error, continuation)
						end)
					end
					local upload_headers = create_upload_headers(object_properties)
					return operation_sequence.set_current_operation(s3.CreateMultipartUpload(connection, { Bucket = bucket, Key = key, Tagging = upload_headers.tagging, Metadata = upload_headers.metadata, ContentType = upload_headers.content_type }, results_from_responses.create_response_callback(false, on_error, function(response)
						--: is(response, s3.CreateMultipartUpload_result)
						local new_upload_id = response.UploadId
						if not new_upload_id then return on_error(results.failed("the store doesn't support uploads in parts")) end
						current_upload_id = new_upload_id
						send(operation_sequence, on_error, continuation)
					end)))
				end
				local part_number = #completed_parts + 1
				operation_sequence.set_current_operation(s3.UploadPart(connection, { Bucket = bucket, Key = key, UploadId = upload_id, PartNumber = part_number, Body = table.concat(unsent_chunks) }, results_from_responses.create_response_callback(false, on_error, function(response)
					--: is(response, s3.UploadPart_result)
					completed_parts[part_number] = { PartNumber = part_number, ETag = response.ETag }
					unsent_chunks, unsent_byte_count = {}, 0
					continuation()
				end)))
			end
			local content_writer = { write = function(chunk, write_callback)
				unsent_chunks[#unsent_chunks + 1] = chunk
				unsent_byte_count, total_byte_count = unsent_byte_count + #chunk, total_byte_count + #chunk
				if unsent_byte_count < MIN_PART_BYTES * (1 + math.floor(#completed_parts / PARTS_PER_SIZE)) then return results.deliver_later(event_loop, write_callback, results.success_without_value) end
				local operation_sequence = results.create_operation_sequence()
				send(operation_sequence, write_callback, function() write_callback(results.success_without_value) end)
				return operation_sequence.operation
			end, finish = function(finish_callback)
				local operation_sequence = results.create_operation_sequence()
				if not current_upload_id then
					s3_objects.write(operation_sequence, key, name, table.concat(unsent_chunks), replaced_object, object_properties, create_result, finish_callback)
					return operation_sequence.operation
				end
				local function complete()
					local upload_id = current_upload_id
					if not upload_id then return end
					operation_sequence.set_current_operation(s3.CompleteMultipartUpload(connection, { Bucket = bucket, Key = key, UploadId = upload_id, MultipartUpload = { Parts = completed_parts }, IfMatch = replaced_object and replaced_object.entity_tag, IfNoneMatch = not replaced_object and "*" or nil }, function(response, outcome)
						if not response then return finish_callback(error_result_from_conditional_outcome(outcome, condition_error)) end
						finish_callback(results.success(create_result({ name = name, size = total_byte_count, changed_at_unix_seconds = nil, entity_tag = response.ETag or "" })))
					end))
				end
				if unsent_byte_count > 0 then send(operation_sequence, finish_callback, complete) else complete() end
				return operation_sequence.operation
			end, cancel = function(cancel_callback)
				unsent_chunks = {}
				local upload_id = current_upload_id
				if not upload_id then return results.deliver_later(event_loop, cancel_callback, results.success_without_value) end
				return s3.AbortMultipartUpload(connection, { Bucket = bucket, Key = key, UploadId = upload_id }, function() cancel_callback(results.success_without_value) end)
			end } --: is(content_writer, results.ContentWriter(T))
			local operation_sequence = results.create_operation_sequence()
			-- Checked at once, so that nobody uploads for hours what will be refused. The server checks it again at the end.
			operation_sequence.set_current_operation(s3.HeadObject(connection, { Bucket = bucket, Key = key }, function(response, outcome)
				local tag = response and response.ETag
				if not response and outcome.discriminator ~= "refused" then return callback(results_from_responses.error_result_from_outcome(outcome, false)) end
				if replaced_object and tag ~= replaced_object.entity_tag or not replaced_object and response then return callback(condition_error) end
				callback(results.success(content_writer))
			end))
			return operation_sequence.operation
		end
	end

	function s3_objects.delete(key, object_summary, callback)
		--: is(key, String)
		--: is(object_summary, S3ObjectSummary)
		--: is(callback, results.ResultCallback(NoValue))
		--: returns(Operation)
		return s3.DeleteObject(connection, { Bucket = bucket, Key = key, IfMatch = object_summary.entity_tag }, function(response, outcome)
			if not response then return callback(error_result_from_conditional_outcome(outcome, results.failed(object_summary.name .. " has changed since it was loaded"))) end
			object_locations.record_removal(key)
			callback(results.success_without_value)
		end)
	end

	local function create_property_change(key, object_summary, change_type)
		--: is(key, String)
		--: is(object_summary, S3ObjectSummary)
		--: is(change_type, text_properties.PropertyChangeKind)
		--: returns(Function({ property.Property, results.ResultCallback(NoValue) }, { Operation }))
		return function(this_property, callback)
			return run_in_order(key, function(operation_sequence, finish_change)
				read_properties_if_unchanged(operation_sequence, key, object_summary, finish_change, function(object_properties)
					local has_property = false
					for _, listed_property in ipairs(list_object_properties(key, object_properties)) do has_property = has_property or text_properties.is_same_property(listed_property, this_property) end
					local is_removing = change_type == "remove"
					if has_property ~= is_removing and (is_removing or is_only_set_with_content(this_property.name)) then return finish_change(results.success_without_value) end
					if is_only_set_with_content(this_property.name) then return finish_change(results.failed(this_property.name .. " can't be changed in this store without uploading the file again")) end
					local change, error_message = text_properties.plan_property_change(stored_properties_from_tags(object_properties.object_tags), change_type, this_property)
					if not change then return finish_change(results.failed(error_message or "")) end
					if #change.properties_to_set + #change.names_to_remove == 0 then return finish_change(results.success_without_value) end
					local is_replaced, tags = {}, {}
					--: is(is_replaced, Set(String)); is(tags, List(s3.Tag))
					for _, name in ipairs(change.names_to_remove) do is_replaced[name] = true end
					for _, stored_property in ipairs(change.properties_to_set) do is_replaced[stored_property.name] = true end
					for _, tag in ipairs(object_properties.object_tags) do if not is_replaced[tag.Key] then tags[#tags + 1] = tag end end
					for _, stored_property in ipairs(change.properties_to_set) do tags[#tags + 1] = { Key = stored_property.name, Value = stored_property.text } end
					write_tags(operation_sequence, key, tags, finish_change)
				end)
			end, callback)
		end
	end

	-- latest_state: nil if there is no FileEntry.
	function s3_objects.file(key, object_summary, latest_state)
		--: is(key, String)
		--: is(object_summary, S3ObjectSummary)
		--: is(latest_state, Optional(LatestObjectState))
		--: returns(files.File)
		local function create_changed_file(new_summary)
			--: is(new_summary, S3ObjectSummary)
			--: returns(files.File)
			if latest_state then latest_state.object_summary = new_summary end
			return s3_objects.file(key, new_summary, latest_state)
		end
		return object_locations.register_file(key, {
			is_same_as = path_locations.never_same, size_bytes = object_summary.size, changed_at_unix_seconds = object_summary.changed_at_unix_seconds, version = object_summary.entity_tag ~= "" and object_summary.entity_tag or nil, data_losses_on_change = {},
			read = function(callback)
				local size_error = files.find_size_error(object_summary.size)
				if size_error then return results.deliver_later(event_loop, callback, results.failed(size_error)) end
				return s3.GetObject(connection, { Bucket = bucket, Key = key }, results_from_responses.create_response_callback(false, callback, function(response)
					--: is(response, s3.GetObject_result)
					callback(results.success(response.Body or ""))
				end))
			end,
			read_part = function(range, callback)
				local start_offset = range.from_byte
				local byte_count = math.min(range.byte_count, object_summary.size - start_offset)
				-- S3 refuses empty ranges.
				if byte_count <= 0 then return results.deliver_later(event_loop, callback, results.success("")) end
				return s3.GetObject(connection, { Bucket = bucket, Key = key, IfMatch = object_summary.entity_tag, Range = ("bytes=%.0f-%.0f"):format(start_offset, start_offset + byte_count - 1) }, function(response, outcome)
					local changed_error = results.failed(object_summary.name .. " has changed since it was loaded")
					if not response then return callback(outcome.discriminator == "refused" and error_result_from_conditional_outcome(outcome, changed_error) or results_from_responses.error_result_from_outcome(outcome, false)) end
					local content = response.Body or ""
					if #content ~= byte_count then return callback(changed_error) end
					callback(results.success(content))
				end)
			end,
			replace_in_chunks = function(_, callback) return s3_objects.create_writer_opener(key, object_summary.name, object_summary, nil, create_changed_file)(callback) end,
			replace = function(content, callback)
				local operation_sequence = results.create_operation_sequence()
				s3_objects.write(operation_sequence, key, object_summary.name, content, object_summary, nil, create_changed_file, callback)
				return operation_sequence.operation
			end,
			-- Objects have only one key.
			delete_everywhere = function(callback) return s3_objects.delete(key, object_summary, callback) end,
			list_properties = function(callback)
				local operation_sequence = results.create_operation_sequence()
				read_properties_if_unchanged(operation_sequence, key, object_summary, callback, function(object_properties) callback(results.success(list_object_properties(key, object_properties))) end)
				return operation_sequence.operation
			end,
			set_property = create_property_change(key, object_summary, "set"), add_another_property = create_property_change(key, object_summary, "add another"),
			remove_property = create_property_change(key, object_summary, "remove"),
		})
	end

	return s3_objects
end

return M
