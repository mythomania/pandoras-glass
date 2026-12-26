-- A folder in S3-compatible storage (net.smithy, data/net/s3.json).
--
--   s3({ tools, connection, bucket, path }) -> a folder.Folder. path: the prefix of all names in it, such as "photos/2026/", or "" for the whole bucket
--
-- S3 has no folders, only names that contain "/". A folder here is an empty object called "NAME/", as in most programs. Folders of other programs may have no such object, and only exist while
-- something is in them. Names that aren't possible in a folder, such as in "a//b", aren't listed. Changes use conditional requests, so nothing is overwritten unnoticed. Only a file and a
-- folder with the same name can't be excluded, just checked beforehand. A folder is nothing but its name, so it can't be replaced by another. Tags can't be set conditionally, so they can be
-- set for an object that has just replaced this one.
-- S3 can't rename, so there is only folder.move_by_copying. Links, the executable flag and following changes aren't supported either.
-- If the program is killed during an upload in pieces, the uploaded pieces remain and cost money until they are removed.
local folders = require("folders.folder")
local outcomes = require("services.outcomes")
local places_of = require("folders.places")
local results = require("results")
local s3_objects = require("files.s3_objects")
local s3 = require("services.s3")
local services = require("net.service")
local times = require("services.times")

--: Options = { tools = results.Tools, connection = services.Connection, bucket = String, path = String }
--: local Running = results.Running
--: local Nothing = results.Nothing
--: local Found = s3_objects.Found

return function(options)
	--: is(options, Options)
	local tools, connection, bucket = options.tools, options.connection, options.bucket
	local M = {}
	local objects = s3_objects.new({ tools = tools, connection = connection, bucket = bucket, key_property = nil })
	local places, there, trouble, write, beginning = objects.places, s3_objects.there, s3_objects.trouble, objects.write, objects.beginning

	-- next_(whether any name begins with prefix, other than `but` itself)
	local function is_any_below(steps, prefix, but, fail, next_)
		--: is(steps, results.Steps)
		--: is(prefix, String)
		--: is(but, Optional(String))
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Boolean }, {}))
		steps.now(s3.ListObjectsV2(connection, { Bucket = bucket, Prefix = prefix, MaxKeys = 2 }, outcomes.expect(false, fail, function(answer)
			--: is(answer, s3.ListObjectsV2_gives)
			local is_any = false
			for _, one in ipairs(answer.Contents or {}) do is_any = is_any or one.Key ~= but end
			next_(is_any)
		end)))
	end

	function M.placed(key, found)
		--: is(key, String)
		--: is(found, Found)
		local latest = { found = found } --: is(latest, s3_objects.Latest)
		return places.placed(key, { is = "file", told_by = found.tag, name = found.name, file = objects.file(key, found, latest), is_same_place = places_of.never, count_places = 1, remove = function(told) return objects.delete(key, latest.found, told) end })
	end
	--: is_function(M.placed, { String, Found }, { folders.PlacedFile })

	function M.subfolder(path, name)
		--: is(path, String)
		--: is(name, String)
		return places.subfolder(path:sub(1, -2), folders.subfolder(name, M.folder(path), { told_by = path, is_same_as = places_of.never, is_same_place = places_of.never, remove_if_empty = function(told)
			local steps = results.steps()
			is_any_below(steps, path, path, told, function(is_any)
				if is_any then return told(results.failed(name .. " isn't empty")) end
				steps.now(s3.DeleteObject(connection, { Bucket = bucket, Key = path }, outcomes.expect(true, told, function()
					places.removed(path:sub(1, -2))
					told(results.nothing)
				end)))
			end)
			return steps.running
		end }))
	end
	--: is_function(M.subfolder, { String, String }, { folders.Subfolder })

	function M.folder(path)
		--: is(path, String)
		local function list(token, told)
			--: is(token, Optional(String))
			--: is(told, results.Told(results.Part(folders.Entry)))
			return s3.ListObjectsV2(connection, { Bucket = bucket, Prefix = path, Delimiter = "/", ContinuationToken = token }, outcomes.expect(false, told, function(answer)
				--: is(answer, s3.ListObjectsV2_gives)
				local items, next_token = {}, answer.NextContinuationToken
				--: is(items, List(folders.Entry))
				for _, one in ipairs(answer.CommonPrefixes or {}) do
					local full = one.Prefix or ""
					local name = full:sub(#path + 1, -2)
					if not folders.problem_of_name(name) then items[#items + 1] = M.subfolder(full, name) end
				end
				for _, one in ipairs(answer.Contents or {}) do
					local key = one.Key or ""
					local name = key:sub(#path + 1)
					if not folders.problem_of_name(name) then items[#items + 1] = M.placed(key, { name = name, size = one.Size or 0, changed_at = times.seconds(one.LastModified or ""), tag = one.ETag or "" }) end
				end
				told(results.part(items, next_token and function(more) return list(next_token, more) end))
			end))
		end
		--: is_function(list, { Optional(String), results.Told(results.Part(folders.Entry)) }, { Running })
		local function placing(name)
			--: is(name, String)
			return function(found) return M.placed(path .. name, found) end
		end
		--: is_function(placing, { String }, { Function({ Found }, { folders.PlacedFile }) })
		return {
			-- Lists names with this prefix, shortest first. "NAME-other" can come between NAME and "NAME/".
			find_one = function(name, told)
				if folders.problem_of_name(name) then return results.later(tools, told, results.done(nil)) end
				local steps = results.steps()
				steps.now(s3.ListObjectsV2(connection, { Bucket = bucket, Prefix = path .. name, MaxKeys = 1 }, outcomes.expect(false, told, function(answer)
					--: is(answer, s3.ListObjectsV2_gives)
					local first = answer.Contents and answer.Contents[1]
					if not first then return told(results.done(nil)) end
					if first.Key == path .. name then return told(results.done(M.placed(path .. name, { name = name, size = first.Size or 0, changed_at = times.seconds(first.LastModified or ""), tag = first.ETag or "" }))) end
					is_any_below(steps, path .. name .. "/", nil, told, function(is_any) told(results.done(is_any and M.subfolder(path .. name .. "/", name) or nil)) end)
				end)))
				return steps.running
			end,
			list = function(told) return list(nil, told) end,
			add_file = function(file, told)
				local name = file.name
				local problem = folders.problem_of_name(name)
				if problem then return results.later(tools, told, results.failed(problem)) end
				local steps = results.steps()
				is_any_below(steps, path .. name .. "/", nil, told, function(is_any)
					if is_any then return told(there(name)) end
					write(steps, path .. name, name, file.content, nil, nil, placing(name), told)
				end)
				return steps.running
			end,
			add_file_in_pieces = function(file, told)
				local name = file.name
				local problem = folders.problem_of_name(name)
				if problem then return results.later(tools, told, results.failed(problem)) end
				local steps = results.steps()
				is_any_below(steps, path .. name .. "/", nil, told, function(is_any)
					if is_any then return told(there(name)) end
					steps.now(beginning(path .. name, name, nil, nil, placing(name))(told))
				end)
				return steps.running
			end,
			add_folder = function(name, told)
				local problem = folders.problem_of_name(name)
				if problem then return results.later(tools, told, results.failed(problem)) end
				local steps, own = results.steps(), path .. name .. "/"
				is_any_below(steps, own, nil, told, function(is_any)
					if is_any then return told(there(name)) end
					steps.now(s3.ListObjectsV2(connection, { Bucket = bucket, Prefix = path .. name, MaxKeys = 1 }, outcomes.expect(false, told, function(answer)
						--: is(answer, s3.ListObjectsV2_gives)
						-- Names are sorted, so the exact name comes first.
						local first = answer.Contents and answer.Contents[1]
						if first and first.Key == path .. name then return told(there(name)) end
						steps.now(s3.PutObject(connection, { Bucket = bucket, Key = own, Body = "", IfNoneMatch = "*" }, function(put, outcome)
							if put then told(results.done(M.subfolder(own, name))) else told(trouble(outcome, there(name))) end
						end))
					end)))
				end)
				return steps.running
			end,
		}
	end
	--: is_function(M.folder, { String }, { folders.Folder })

	return M.folder(options.path)
end
