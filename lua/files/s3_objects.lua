-- The objects of a bucket in S3-compatible storage (net.smithy, data/net/s3.json), as Files. folders.s3_folder and collections.s3_collection decide which are shown and how they are found.
--
--   s3_objects.new({ tools, connection, bucket, key_property }) -> Objects. key_property: the name of a property with the object's key; nil: there is none
--     file(key, found) -> a File, whose identity is its key
--     write(steps, key, name, content, before, about, make, told), beginning(key, name, before, about, make)(told): at once, and with a Writing. The result is make(found)
--     delete(key, found, told)
--     about_of(properties) -> { key, about }, or nil and why they can't be stored
--   s3_objects.trouble(outcome, or_else): the result of a conditional request that failed. or_else: if the condition wasn't met
--
-- Properties of an object: its tags, "Content-Type", and user metadata with the prefix "x-amz-meta-". The last two can only be set together with the content, so a File can't change them.
-- All are texts, one per name, as in files.text_properties. Tags that have the name of one of these or of key_property are ignored. Replacing the content keeps all properties. Tags can only be
-- written all at once, so if others change one at the same moment, one of the changes is lost.
local files = require("files.file")
local text_properties = require("files.text_properties")
local results_from_responses = require("services.results_from_responses")
local http = require("net.http")
local path_locations = require("folders.path_locations")
local property = require("search.property")
local results = require("results")
local s3 = require("services.s3")
local services = require("net.service")

--: Options = { event_loop = results.EventLoop, connection = services.Connection, bucket = String, key_property = Optional(String) }
--: local Running = results.Operation
--: local Nothing = results.NoValue
--: local Outcome = services.CallOutcome
-- name: for messages. tag: the ETag
--: S3ObjectSummary = { name = String, size = Number, changed_at_unix_seconds = Optional(Number), tag = String }
--: LatestObjectState = { object_summary = S3ObjectSummary }
--: S3ObjectProperties = { tags = List(s3.Tag), metadata = Map(String, String), content_type = Optional(String) }
--: Headers = { tagging = Optional(String), metadata = Optional(Map(String, String)), content_type = Optional(String) }

local CONTENT_TYPE, METADATA = "Content-Type", "x-amz-meta-"

-- S3 requires at least 5 MB for each part but the last, and allows 10000 parts. The part size grows, so that 440 GB are possible, but stays the same for as long as possible, because some
-- servers require equal parts.
local PART, SAME = 8 * 2 ^ 20, 1000

local S = {}

local function there(name)
	--: is(name, String)
	--: returns(results.Failed)
	return results.failed(name .. " already exists")
end
S.already_exists_error = there
-- The result of a conditional request that failed. or_else: if the condition wasn't met
local function trouble(outcome, or_else)
	--: is(outcome, Outcome)
	--: is(or_else, results.Failed)
	--: returns(results.ErrorResult)
	if outcome.discriminator == "refused" and (outcome.code == "PreconditionFailed" or outcome.code == "NoSuchKey" or outcome.code == "412") then return or_else end
	if outcome.discriminator == "refused" and outcome.code == "ConditionalRequestConflict" then return { discriminator = "not now", error_message = outcome.error_message, retry_after_ms = nil } end
	return results_from_responses.error_result_from_outcome(outcome, true)
end

S.error_result_from_conditional_outcome = trouble

local function headers(about)
	--: is(about, Optional(S3ObjectProperties))
	--: returns(Headers)
	if not about then return {} end
	local tags = {} --: is(tags, List(String))
	for i, tag in ipairs(about.tags) do tags[i] = http.percent_encode(tag.Key) .. "=" .. http.percent_encode(tag.Value) end
	return { tagging = #tags > 0 and table.concat(tags, "&") or nil, metadata = next(about.metadata) and about.metadata or nil, content_type = about.content_type }
end

function S.new(options)
	--: is(options, Options)
	local tools, connection, bucket, key_property = options.event_loop, options.connection, options.bucket, options.key_property
	local M, places, waiting = {}, path_locations.create_path_locations(), {}
	--: is(waiting, Map(String, List(Function({}, {}))))
	M.path_locations = places

	local function is_fixed(name)
		--: is(name, String)
		--: returns(Boolean)
		return name == key_property or name == CONTENT_TYPE or name:sub(1, #METADATA) == METADATA
	end

	-- The properties of the object, if it's unchanged.
	local function look_up(steps, key, found, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(key, String)
		--: is(found, S3ObjectSummary)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ S3ObjectProperties }, {}))
		--: returns()
		steps.set_current_operation(s3.HeadObject(connection, { Bucket = bucket, Key = key }, function(head, outcome)
			local changed = results.failed(found.name .. " has changed since it was loaded")
			-- Responses to HEAD have no body, so there is no error code beyond the status.
			if not head then return fail(outcome.discriminator == "refused" and (outcome.code == "404" or outcome.code == "NotFound" or outcome.code == "NoSuchKey") and changed or results_from_responses.error_result_from_outcome(outcome, false)) end
			if head.ETag ~= found.tag then return fail(changed) end
			steps.set_current_operation(s3.GetObjectTagging(connection, { Bucket = bucket, Key = key }, function(answer, why)
				if not answer then return fail(why.discriminator == "refused" and why.code == "NoSuchKey" and changed or results_from_responses.error_result_from_outcome(why, false)) end
				next_({ tags = answer.TagSet, metadata = head.Metadata or {}, content_type = head.ContentType })
			end))
		end))
	end

	local function properties_of(key, about)
		--: is(key, String)
		--: is(about, S3ObjectProperties)
		--: returns(List(property.Property))
		local properties = {} --: is(properties, List(property.Property))
		if key_property then properties[1] = { discriminator = "text", name = key_property, text = key } end
		if about.content_type then properties[#properties + 1] = { discriminator = "text", name = CONTENT_TYPE, text = about.content_type } end
		for name, text in pairs(about.metadata) do properties[#properties + 1] = { discriminator = "text", name = METADATA .. name, text = text } end
		for _, tag in ipairs(about.tags) do if not is_fixed(tag.Key) then properties[#properties + 1] = text_properties.property_from_stored_property({ name = tag.Key, text = tag.Value }) end end
		return properties
	end
	local function named(tags)
		--: is(tags, List(s3.Tag))
		--: returns(List(text_properties.StoredProperty))
		local all = {} --: is(all, List(text_properties.StoredProperty))
		for i, tag in ipairs(tags) do all[i] = { name = tag.Key, text = tag.Value } end
		return all
	end

	function M.about_of(properties)
		--: is(properties, List(property.Property))
		--: returns(Optional({ key = Optional(String), about = S3ObjectProperties }), Optional(String))
		local key, seen, about = nil, {}, { tags = {}, metadata = {}, content_type = nil }
		--: is(key, Optional(String)); is(seen, Set(String)); is(about, S3ObjectProperties)
		for _, one in ipairs(properties) do
			local new, error_message = text_properties.stored_property_from_property(one)
			if not new then return nil, error_message end
			local name, text = new.name, new.text
			if seen[name] then return nil, "files there can only have one property called " .. name end
			seen[name] = true
			if name == key_property then key = text
			elseif name == CONTENT_TYPE then about.content_type = text
			elseif name:sub(1, #METADATA) == METADATA then
				local own = name:sub(#METADATA + 1)
				if own == "" or own:find("[^a-z0-9._-]") or text:find("[^\32-\126]") then return nil, "this store can't save " .. name .. ": names can only contain a-z, 0-9, \".\", \"_\" and \"-\", and values only ASCII" end
				about.metadata[own] = text
			else about.tags[#about.tags + 1] = { Key = name, Value = text } end
		end
		return { key = key, about = about }
	end

	local function next_turn(key)
		--: is(key, String)
		--: returns()
		local others = waiting[key]
		local following = others and table.remove(others, 1)
		if following then following() else waiting[key] = nil end
	end

	-- Runs one operation at a time per object, because tags are read, changed and written back.
	local function in_turn(key, start, callback)
		--: is(key, String)
		--: is(start, Function({ results.OperationSequence, results.ResultCallback(Nothing) }, {}))
		--: is(callback, results.ResultCallback(Nothing))
		--: returns(Running)
		local steps = results.create_operation_sequence()
		local function begin()
			if steps.is_canceled() then return tools.schedule(function() next_turn(key) callback({ discriminator = "stopped" }) end, tools.now_ms()) end
			start(steps, function(result)
				next_turn(key)
				callback(result)
			end)
		end
		local others = waiting[key]
		if others then others[#others + 1] = begin else
			waiting[key] = {}
			begin()
		end
		return steps.operation
	end

	local function put_tags(steps, key, tags, callback)
		--: is(steps, results.OperationSequence)
		--: is(key, String)
		--: is(tags, List(s3.Tag))
		--: is(callback, results.ResultCallback(Nothing))
		--: returns()
		steps.set_current_operation(s3.PutObjectTagging(connection, { Bucket = bucket, Key = key, Tagging = { TagSet = tags } }, results_from_responses.create_response_callback(true, callback, function() callback(results.success_without_value) end)))
	end

	-- before: the object to replace, or nil if there must be none. about: its new properties, or nil to keep them. make: creates the result.
	function M.write(steps, key, name, content, before, about, make, callback)
		--: is(steps, results.OperationSequence)
		--: is(key, String)
		--: is(name, String)
		--: is(content, String)
		--: is(before, Optional(S3ObjectSummary))
		--: is(about, Optional(S3ObjectProperties))
		--: is(make, Function({ S3ObjectSummary }, { T }))
		--: is(callback, results.ResultCallback(T))
		--: returns()
		if before and not about then return look_up(steps, key, before, callback, function(now) M.write(steps, key, name, content, before, now, make, callback) end) end
		local known = headers(about)
		steps.set_current_operation(s3.PutObject(connection, { Bucket = bucket, Key = key, Body = content, Tagging = known.tagging, Metadata = known.metadata, ContentType = known.content_type, IfMatch = before and before.tag, IfNoneMatch = not before and "*" or nil }, function(answer, outcome)
			if not answer then return callback(trouble(outcome, before and results.failed(name .. " has changed since it was loaded") or there(name))) end
			callback(results.success(make({ name = name, size = #content, changed_at_unix_seconds = nil, tag = answer.ETag or "" })))
		end))
	end

	-- before, about, make: as for write
	function M.beginning(key, name, before, about, make)
		--: is(key, String)
		--: is(name, String)
		--: is(before, Optional(S3ObjectSummary))
		--: is(about, Optional(S3ObjectProperties))
		--: is(make, Function({ S3ObjectSummary }, { T }))
		--: returns(Function({ results.ResultCallback(results.ContentWriter(T)) }, { Running }))
		local or_else = before and results.failed(name .. " has changed since it was loaded") or there(name)
		return function(callback)
			local waiting, waiting_bytes, size, parts, upload = {}, 0, 0, {}, nil
			--: is(waiting, List(String)); is(parts, List(s3.CompletedPart)); is(upload, Optional(String))
			-- Sends everything in `waiting` as one part.
			local function send(steps, fail, next_)
				--: is(steps, results.OperationSequence)
				--: is(fail, Function({ results.ErrorResult }, {}))
				--: is(next_, Function({}, {}))
				--: returns()
				local own = upload
				if not own then
					if before and not about then
						return look_up(steps, key, before, fail, function(now)
							about = now
							send(steps, fail, next_)
						end)
					end
					local known = headers(about)
					return steps.set_current_operation(s3.CreateMultipartUpload(connection, { Bucket = bucket, Key = key, Tagging = known.tagging, Metadata = known.metadata, ContentType = known.content_type }, results_from_responses.create_response_callback(false, fail, function(answer)
						--: is(answer, s3.CreateMultipartUpload_result)
						local id = answer.UploadId
						if not id then return fail(results.failed("the store doesn't support uploads in parts")) end
						upload = id
						send(steps, fail, next_)
					end)))
				end
				local number = #parts + 1
				steps.set_current_operation(s3.UploadPart(connection, { Bucket = bucket, Key = key, UploadId = own, PartNumber = number, Body = table.concat(waiting) }, results_from_responses.create_response_callback(false, fail, function(answer)
					--: is(answer, s3.UploadPart_result)
					parts[number] = { PartNumber = number, ETag = answer.ETag }
					waiting, waiting_bytes = {}, 0
					next_()
				end)))
			end
			local writing = { write = function(piece, wrote)
				waiting[#waiting + 1] = piece
				waiting_bytes, size = waiting_bytes + #piece, size + #piece
				if waiting_bytes < PART * (1 + math.floor(#parts / SAME)) then return results.deliver_later(tools, wrote, results.success_without_value) end
				local steps = results.create_operation_sequence()
				send(steps, wrote, function() wrote(results.success_without_value) end)
				return steps.operation
			end, finish = function(finished)
				local steps = results.create_operation_sequence()
				if not upload then
					M.write(steps, key, name, table.concat(waiting), before, about, make, finished)
					return steps.operation
				end
				local function complete()
					local own = upload
					if not own then return end
					steps.set_current_operation(s3.CompleteMultipartUpload(connection, { Bucket = bucket, Key = key, UploadId = own, MultipartUpload = { Parts = parts }, IfMatch = before and before.tag, IfNoneMatch = not before and "*" or nil }, function(answer, outcome)
						if not answer then return finished(trouble(outcome, or_else)) end
						finished(results.success(make({ name = name, size = size, changed_at_unix_seconds = nil, tag = answer.ETag or "" })))
					end))
				end
				if waiting_bytes > 0 then send(steps, finished, complete) else complete() end
				return steps.operation
			end, cancel = function(gone)
				waiting = {}
				local own = upload
				if not own then return results.deliver_later(tools, gone, results.success_without_value) end
				return s3.AbortMultipartUpload(connection, { Bucket = bucket, Key = key, UploadId = own }, function() gone(results.success_without_value) end)
			end } --: is(writing, results.ContentWriter(T))
			local steps = results.create_operation_sequence()
			-- Checked at once, so that nobody spends hours writing something that will be refused. The decisive check is the server's at the end.
			steps.set_current_operation(s3.HeadObject(connection, { Bucket = bucket, Key = key }, function(answer, outcome)
				local tag = answer and answer.ETag
				if not answer and outcome.discriminator ~= "refused" then return callback(results_from_responses.error_result_from_outcome(outcome, false)) end
				if before and tag ~= before.tag or not before and answer then return callback(or_else) end
				callback(results.success(writing))
			end))
			return steps.operation
		end
	end

	function M.delete(key, found, callback)
		--: is(key, String)
		--: is(found, S3ObjectSummary)
		--: is(callback, results.ResultCallback(Nothing))
		--: returns(Running)
		return s3.DeleteObject(connection, { Bucket = bucket, Key = key, IfMatch = found.tag }, function(answer, outcome)
			if not answer then return callback(trouble(outcome, results.failed(found.name .. " has changed since it was loaded"))) end
			places.record_removal(key)
			callback(results.success_without_value)
		end)
	end

	local function changing(key, found, how)
		--: is(key, String)
		--: is(found, S3ObjectSummary)
		--: is(how, text_properties.PropertyChangeKind)
		--: returns(Function({ property.Property, results.ResultCallback(Nothing) }, { Running }))
		return function(this_property, callback)
			return in_turn(key, function(steps, tell)
				look_up(steps, key, found, tell, function(about)
					local is_there = false
					for _, one in ipairs(properties_of(key, about)) do is_there = is_there or text_properties.is_same_property(one, this_property) end
					local is_removing = how == "remove"
					if is_there ~= is_removing and (is_removing or is_fixed(this_property.name)) then return tell(results.success_without_value) end
					if is_fixed(this_property.name) then return tell(results.failed(this_property.name .. " can't be changed in this store without uploading the file again")) end
					local change, error_message = text_properties.plan_property_change(named(about.tags), how, this_property)
					if not change then return tell(results.failed(error_message or "")) end
					if #change.properties_to_set + #change.names_to_remove == 0 then return tell(results.success_without_value) end
					local taken, tags = {}, {}
					--: is(taken, Set(String)); is(tags, List(s3.Tag))
					for _, name in ipairs(change.names_to_remove) do taken[name] = true end
					for _, named_text in ipairs(change.properties_to_set) do taken[named_text.name] = true end
					for _, tag in ipairs(about.tags) do if not taken[tag.Key] then tags[#tags + 1] = tag end end
					for _, named_text in ipairs(change.properties_to_set) do tags[#tags + 1] = { Key = named_text.name, Value = named_text.text } end
					put_tags(steps, key, tags, tell)
				end)
			end, callback)
		end
	end

	-- latest: informed of changes to the file, for a FileEntry; or nil
	function M.file(key, found, latest)
		--: is(key, String)
		--: is(found, S3ObjectSummary)
		--: is(latest, Optional(LatestObjectState))
		--: returns(files.File)
		local function make(now)
			--: is(now, S3ObjectSummary)
			--: returns(files.File)
			if latest then latest.object_summary = now end
			return M.file(key, now, latest)
		end
		return places.register_file(key, {
			is_same_as = path_locations.never_same, size_bytes = found.size, changed_at_unix_seconds = found.changed_at_unix_seconds, version = found.tag ~= "" and found.tag or nil, data_losses_on_change = {},
			read = function(callback)
				local problem = files.find_size_error(found.size)
				if problem then return results.deliver_later(tools, callback, results.failed(problem)) end
				return s3.GetObject(connection, { Bucket = bucket, Key = key }, results_from_responses.create_response_callback(false, callback, function(answer)
					--: is(answer, s3.GetObject_result)
					callback(results.success(answer.Body or ""))
				end))
			end,
			read_part = function(range, callback)
				local from = range.from_byte
				local count = math.min(range.byte_count, found.size - from)
				-- S3 refuses empty ranges.
				if count <= 0 then return results.deliver_later(tools, callback, results.success("")) end
				return s3.GetObject(connection, { Bucket = bucket, Key = key, IfMatch = found.tag, Range = ("bytes=%.0f-%.0f"):format(from, from + count - 1) }, function(answer, outcome)
					local changed = results.failed(found.name .. " has changed since it was loaded")
					if not answer then return callback(outcome.discriminator == "refused" and trouble(outcome, changed) or results_from_responses.error_result_from_outcome(outcome, false)) end
					local content = answer.Body or ""
					if #content ~= count then return callback(changed) end
					callback(results.success(content))
				end)
			end,
			replace_in_chunks = function(_, callback) return M.beginning(key, found.name, found, nil, make)(callback) end,
			replace = function(content, callback)
				local steps = results.create_operation_sequence()
				M.write(steps, key, found.name, content, found, nil, make, callback)
				return steps.operation
			end,
			-- Objects have only one key.
			delete_everywhere = function(callback) return M.delete(key, found, callback) end,
			list_properties = function(callback)
				local steps = results.create_operation_sequence()
				look_up(steps, key, found, callback, function(about) callback(results.success(properties_of(key, about))) end)
				return steps.operation
			end,
			set_property = changing(key, found, "set"), add_another_property = changing(key, found, "add another"),
			remove_property = changing(key, found, "remove"),
		})
	end

	return M
end

return S
