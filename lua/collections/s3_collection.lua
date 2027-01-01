-- A bucket in a store that is compatible with S3, as what it is: objects, each with a key, and what is said about them (files.s3_objects). There are no folders in it: a "/"
-- in a key is a character as any other.
--
--   in_s3({ tools, connection, bucket, key_property }) -> a collection.Collection. key_property: what the property is called that says an object's key, such as "key"
--
-- A new file must have that property, and it fails if there is an object with this key already. The store can only list keys, so finding reads two answers for
-- each object whose key fits.
local collections = require("files.collection")
local outcomes = require("services.results_from_responses")
local property = require("search.property")
local results = require("results")
local s3 = require("services.s3")
local s3_objects = require("files.s3_objects")
local services = require("net.service")
local rfc3339 = require("services.rfc3339")
local files = require("files.file")

--: Options = { tools = results.EventLoop, connection = services.Connection, bucket = String, key_property = String }
--: local Running = results.Operation
--: local Found = s3_objects.S3ObjectSummary

-- The name that a condition is about, or nil if it's made of others.
local function name_of(condition)
	--: is(condition, property.Condition)
	--: returns(Optional(String))
	if condition.discriminator == "not" then return nil end
	if condition.discriminator == "any of" then return nil end
	return condition.name
end

return function(options)
	--: is(options, Options)
	local tools, connection, bucket, key_property = options.tools, options.connection, options.bucket, options.key_property
	local objects = s3_objects.create_s3_objects({ event_loop = tools, connection = connection, bucket = bucket, key_property = key_property })

	-- fits(key): whether to tell this one
	local function list(fits, token, told)
		--: is(fits, Function({ String }, { Boolean }))
		--: is(token, Optional(String))
		--: is(told, results.ResultCallback(results.ListPage(files.File)))
		--: returns(Running)
		return s3.ListObjectsV2(connection, { Bucket = bucket, ContinuationToken = token }, outcomes.create_response_callback(false, told, function(answer)
			--: is(answer, s3.ListObjectsV2_result)
			local items = {} --: is(items, List(files.File))
			for _, one in ipairs(answer.Contents or {}) do
				local key = one.Key or ""
				if fits(key) then items[#items + 1] = objects.file(key, { name = key, size = one.Size or 0, changed_at_unix_seconds = rfc3339.unix_seconds_from_timestamp(one.LastModified or ""), entity_tag = one.ETag or "" }, nil) end
			end
			local next_token = answer.NextContinuationToken
			told(results.success_with_list_page(items, next_token and function(more) return list(fits, next_token, more) end))
		end))
	end

	local function placed(properties)
		--: is(properties, List(property.Property))
		--: returns(Optional({ key = String, object_properties = s3_objects.S3ObjectProperties }), Optional(String))
		local wanted, why = objects.parse_object_properties(properties)
		if not wanted then return nil, why end
		local key = wanted.key
		if not key or key == "" then return nil, "a file needs a " .. key_property .. " there" end
		return { key = key, object_properties = wanted.object_properties }
	end
	local function making(key)
		--: is(key, String)
		--: returns(Function({ Found }, { files.File }))
		return function(found) return objects.file(key, found, nil) end
	end

	local own = { find_items = function(conditions, told)
		local of_key = {} --: is(of_key, List(property.Condition))
		for _, one in ipairs(conditions) do if name_of(one) == key_property then of_key[#of_key + 1] = one end end
		return collections.find_matching_files(function(listed)
			return list(function(key) return property.matches_conditions({ { discriminator = "text", name = key_property, text = key } }, of_key) == true end, nil, listed)
		end, conditions, told)
	end, add_file = function(file, told)
		local wanted, why = placed(file.properties)
		if not wanted then return results.deliver_later(tools, told, results.failed(why or "")) end
		local steps, key = results.create_operation_sequence(), wanted.key
		objects.write(steps, key, key, file.content, nil, wanted.object_properties, making(key), told)
		return steps.operation
	end, add_file_in_chunks = function(properties, told)
		local wanted, why = placed(properties)
		if not wanted then return results.deliver_later(tools, told, results.failed(why or "")) end
		return objects.create_writer_opener(wanted.key, wanted.key, nil, wanted.object_properties, making(wanted.key))(told)
	end, list_property_names = function(told) return collections.list_property_names_of_files(function(listed) return list(function() return true end, nil, listed) end, told) end } --: is(own, collections.Collection)
	return own
end
