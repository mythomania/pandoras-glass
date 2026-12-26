-- A bucket in a store that is compatible with S3, as what it is: objects, each with a key, and what is said about them (files.s3_objects). There are no folders in it: a "/"
-- in a key is a character as any other.
--
--   in_s3({ tools, connection, bucket, key_property }) -> a collection.Collection. key_property: what the property is called that says an object's key, such as "key"
--
-- A new file must have that property, and it fails if there is an object with this key already. The store can only list keys, so finding reads two answers for
-- each object whose key fits.
local collections = require("files.collection")
local outcomes = require("services.outcomes")
local property = require("finding.property")
local results = require("results")
local s3 = require("services.s3")
local s3_objects = require("files.s3_objects")
local services = require("net.service")
local times = require("services.times")
local files = require("files.file")

--: Options = { tools = results.Tools, connection = services.Connection, bucket = String, key_property = String }
--: local Running = results.Running
--: local Found = s3_objects.Found

-- The name that a condition is about, or nil if it's made of others.
local function name_of(condition)
	--: is(condition, property.Condition)
	if condition.is == "not" then return nil end
	if condition.is == "any of" then return nil end
	return condition.name
end
--: is_function(name_of, { property.Condition }, { Optional(String) })

return function(options)
	--: is(options, Options)
	local tools, connection, bucket, key_property = options.tools, options.connection, options.bucket, options.key_property
	local objects = s3_objects.new({ tools = tools, connection = connection, bucket = bucket, key_property = key_property })

	-- fits(key): whether to tell this one
	local function list(fits, token, told)
		--: is(fits, Function({ String }, { Boolean }))
		--: is(token, Optional(String))
		--: is(told, results.Told(results.Part(files.File)))
		return s3.ListObjectsV2(connection, { Bucket = bucket, ContinuationToken = token }, outcomes.expect(false, told, function(answer)
			--: is(answer, s3.ListObjectsV2_gives)
			local items = {} --: is(items, List(files.File))
			for _, one in ipairs(answer.Contents or {}) do
				local key = one.Key or ""
				if fits(key) then items[#items + 1] = objects.file(key, { name = key, size = one.Size or 0, changed_at = times.seconds(one.LastModified or ""), tag = one.ETag or "" }, nil) end
			end
			local next_token = answer.NextContinuationToken
			told(results.part(items, next_token and function(more) return list(fits, next_token, more) end))
		end))
	end
	--: is_function(list, { Function({ String }, { Boolean }), Optional(String), results.Told(results.Part(files.File)) }, { Running })

	local function placed(properties)
		--: is(properties, List(property.Property))
		local wanted, why = objects.about_of(properties)
		if not wanted then return nil, why end
		local key = wanted.key
		if not key or key == "" then return nil, "a file needs a " .. key_property .. " there" end
		return { key = key, about = wanted.about }
	end
	--: is_function(placed, { List(property.Property) }, { Optional({ key = String, about = s3_objects.About }), Optional(String) })
	local function making(key) return function(found) return objects.file(key, found, nil) end end
	--: is_function(making, { String }, { Function({ Found }, { files.File }) })

	local own = { find = function(wanted, told)
		local of_key = {} --: is(of_key, List(property.Condition))
		for _, one in ipairs(wanted.conditions) do if name_of(one) == key_property then of_key[#of_key + 1] = one end end
		local only = { words = "", conditions = of_key } --: is(only, property.Wanted)
		return collections.filter(function(listed)
			return list(function(key) return property.fits({ { is = "text", name = key_property, text = key } }, only) end, nil, listed)
		end, wanted, told)
	end, add_file = function(file, told)
		local wanted, why = placed(file.properties)
		if not wanted then return results.later(tools, told, results.failed(why or "")) end
		local steps, key = results.steps(), wanted.key
		objects.write(steps, key, key, file.content, nil, wanted.about, making(key), told)
		return steps.running
	end, add_file_in_pieces = function(properties, told)
		local wanted, why = placed(properties)
		if not wanted then return results.later(tools, told, results.failed(why or "")) end
		return objects.beginning(wanted.key, wanted.key, nil, wanted.about, making(wanted.key))(told)
	end, list_property_names = function(told) return collections.list_names(function(listed) return list(function() return true end, nil, listed) end, told) end } --: is(own, collections.Collection)
	return own
end
