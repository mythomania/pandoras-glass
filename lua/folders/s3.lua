-- A folder in a store that is compatible with S3 (net.smithy, data/net/s3.json).
--
--   s3({ tools, connection, bucket, path }) -> a folder.Folder. path: what all names in it begin with, such as "photos/2026/", or "" for the whole bucket
--
-- S3 has no folders, only names with "/" in them. A folder here is an empty object called "NAME/", as most programs do it. Others don't make
-- one: their folder is there as long as something is in it, and gone when the last file is. What has a name that no folder can hold, such as in
-- "a//b", isn't listed. Changes are the store's own "only if", so none is overwritten unnoticed; but that a file and a folder have the same
-- name can only be looked for first.
-- There's no renaming, as the store has none: whoever needs it copies (folder.move_by_copying). Nor are there links, programs, or being told of changes.
-- Pieces that were written and neither finished nor given up, as when the program ends, stay in the store and cost money until somebody removes them.
local folders = require("folders.folder")

local outcomes = require("services.outcomes")
local results = require("results")
local s3 = require("services.s3")
local services = require("net.service")
local times = require("services.times")

--: Options = { tools = results.Tools, connection = services.Connection, bucket = String, path = String }
--: local Running = results.Running
--: local Nothing = results.Nothing
--: local Outcome = services.Outcome
--: Found = { name = String, size = Number, changed_at = Optional(Number), tag = String }

-- Each part of an upload but the last has to have 5 MB, and there can be 10000 of them. They get larger, so that it's enough for 440 GB, and are of the same size as
-- long as possible, which some stores insist on.
local PART, SAME = 8 * 2 ^ 20, 1000

return function(options)
	--: is(options, Options)
	local tools, connection, bucket = options.tools, options.connection, options.bucket
	local M = {}
	-- Where each is that was given out.
	local files = weak_map() --: is(files, Map(folders.File, String))
	local places = weak_map() --: is(places, Map(folders.Subfolder, String))

	local function there(name)
		--: is(name, String)
		return results.failed("there is something called " .. name .. " already")
	end
	-- What it is if the store only does it on a condition. or_else: if that wasn't so
	local function trouble(outcome, or_else)
		--: is(outcome, Outcome)
		--: is(or_else, results.Failed)
		if outcome.is == "refused" and (outcome.code == "PreconditionFailed" or outcome.code == "NoSuchKey" or outcome.code == "412") then return or_else end
		if outcome.is == "refused" and outcome.code == "ConditionalRequestConflict" then return { is = "not now", why = outcome.why, again_in_ms = nil } end
		return outcomes.trouble(outcome, true)
	end
	--: is_function(trouble, { Outcome, results.Failed }, { results.Trouble })

	-- next_ is told whether any name begins with it, but for one that is `but` itself.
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

	-- before: what it's to replace, or nil if there has to be nothing.
	local function write(steps, key, name, content, before, told)
		--: is(steps, results.Steps)
		--: is(key, String)
		--: is(name, String)
		--: is(content, String)
		--: is(before, Optional(Found))
		--: is(told, results.Told(folders.File))
		steps.now(s3.PutObject(connection, { Bucket = bucket, Key = key, Body = content, IfMatch = before and before.tag, IfNoneMatch = not before and "*" or nil }, function(answer, outcome)
			if not answer then return told(trouble(outcome, before and results.failed(name .. " was changed since") or there(name))) end
			local file = M.file(key, { name = name, size = #content, changed_at = nil, tag = answer.ETag or "" })
			told(results.done(file))
		end))
	end

	-- before: as with write
	local function beginning(key, name, before)
		--: is(key, String)
		--: is(name, String)
		--: is(before, Optional(Found))
		local or_else = before and results.failed(name .. " was changed since") or there(name)
		return function(told)
			local waiting, waiting_bytes, size, parts, upload = {}, 0, 0, {}, nil
			--: is(waiting, List(String)); is(parts, List(s3.CompletedPart)); is(upload, Optional(String))
			-- What waits, as one part.
			local function send(steps, fail, next_)
				--: is(steps, results.Steps)
				--: is(fail, Function({ results.Trouble }, {}))
				--: is(next_, Function({}, {}))
				local own = upload
				if not own then
					return steps.now(s3.CreateMultipartUpload(connection, { Bucket = bucket, Key = key }, outcomes.expect(false, fail, function(answer)
						--: is(answer, s3.CreateMultipartUpload_gives)
						local id = answer.UploadId
						if not id then return fail(results.failed("the store doesn't take pieces")) end
						upload = id
						send(steps, fail, next_)
					end)))
				end
				local number = #parts + 1
				steps.now(s3.UploadPart(connection, { Bucket = bucket, Key = key, UploadId = own, PartNumber = number, Body = table.concat(waiting) }, outcomes.expect(false, fail, function(answer)
					--: is(answer, s3.UploadPart_gives)
					parts[number] = { PartNumber = number, ETag = answer.ETag }
					waiting, waiting_bytes = {}, 0
					next_()
				end)))
			end
			--: is_function(send, { results.Steps, Function({ results.Trouble }, {}), Function({}, {}) }, {})
			local writing = { write = function(piece, wrote)
				waiting[#waiting + 1] = piece
				waiting_bytes, size = waiting_bytes + #piece, size + #piece
				if waiting_bytes < PART * (1 + math.floor(#parts / SAME)) then return results.later(tools, wrote, results.nothing) end
				local steps = results.steps()
				send(steps, wrote, function() wrote(results.nothing) end)
				return steps.running
			end, finish = function(finished)
				local steps = results.steps()
				if not upload then
					write(steps, key, name, table.concat(waiting), before, finished)
					return steps.running
				end
				local function complete()
					local own = upload
					if not own then return end
					steps.now(s3.CompleteMultipartUpload(connection, { Bucket = bucket, Key = key, UploadId = own, MultipartUpload = { Parts = parts }, IfMatch = before and before.tag, IfNoneMatch = not before and "*" or nil }, function(answer, outcome)
						if not answer then return finished(trouble(outcome, or_else)) end
						local file = M.file(key, { name = name, size = size, changed_at = nil, tag = answer.ETag or "" })
						finished(results.done(file))
					end))
				end
				if waiting_bytes > 0 then send(steps, finished, complete) else complete() end
				return steps.running
			end, give_up = function(gone)
				waiting = {}
				local own = upload
				if not own then return results.later(tools, gone, results.nothing) end
				return s3.AbortMultipartUpload(connection, { Bucket = bucket, Key = key, UploadId = own }, function() gone(results.nothing) end)
			end } --: is(writing, folders.Writing)
			local steps = results.steps()
			-- So that nobody writes for hours what can't stay. What counts is what the store says at the end.
			steps.now(s3.HeadObject(connection, { Bucket = bucket, Key = key }, function(answer, outcome)
				local tag = answer and answer.ETag
				if not answer and outcome.is ~= "refused" then return told(outcomes.trouble(outcome, false)) end
				if before and tag ~= before.tag or not before and answer then return told(or_else) end
				told(results.done(writing))
			end))
			return steps.running
		end
	end
	--: is_function(beginning, { String, String, Optional(Found) }, { Function({ results.Told(folders.Writing) }, { Running }) })

	function M.file(key, found)
		--: is(key, String)
		--: is(found, Found)
		local own = {
			is = "file", name = found.name, is_same_as = function(other) return files[other] == key end, size_bytes = found.size, changed_at_unix_seconds = found.changed_at,
			read = function(told)
				return s3.GetObject(connection, { Bucket = bucket, Key = key }, outcomes.expect(false, told, function(answer)
					--: is(answer, s3.GetObject_gives)
					told(results.done(answer.Body or ""))
				end))
			end,
			read_part = function(range, told)
				local from = range.from_byte
				local count = math.min(range.count_bytes, found.size - from)
				-- The store refuses a range without a byte in it.
				if count <= 0 then return results.later(tools, told, results.done("")) end
				return s3.GetObject(connection, { Bucket = bucket, Key = key, IfMatch = found.tag, Range = ("bytes=%.0f-%.0f"):format(from, from + count - 1) }, function(answer, outcome)
					local changed = results.failed(found.name .. " was changed since")
					if not answer then return told(outcome.is == "refused" and trouble(outcome, changed) or outcomes.trouble(outcome, false)) end
					local content = answer.Body or ""
					if #content ~= count then return told(changed) end
					told(results.done(content))
				end)
			end,
			replace_in_pieces = beginning(key, found.name, found),
			replace = function(content, told)
				local steps = results.steps()
				write(steps, key, found.name, content, found, told)
				return steps.running
			end,
			remove = function(told)
				return s3.DeleteObject(connection, { Bucket = bucket, Key = key, IfMatch = found.tag }, function(answer, outcome)
					if answer then told(results.nothing) else told(trouble(outcome, results.failed(found.name .. " was changed since"))) end
				end)
			end,
		} --: is(own, folders.File)
		files[own] = key
		return own
	end
	--: is_function(M.file, { String, Found }, { folders.File })

	function M.subfolder(path, name)
		--: is(path, String)
		--: is(name, String)
		local own = folders.subfolder(name, M.folder(path), function(other) return places[other] == path end, function(told)
			local steps = results.steps()
			is_any_below(steps, path, path, told, function(is_any)
				if is_any then return told(results.failed(name .. " isn't empty")) end
				steps.now(s3.DeleteObject(connection, { Bucket = bucket, Key = path }, outcomes.expect(true, told, function() told(results.nothing) end)))
			end)
			return steps.running
		end, nil, nil)
		places[own] = path
		return own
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
					if not folders.problem_of_name(name) then items[#items + 1] = M.file(key, { name = name, size = one.Size or 0, changed_at = times.seconds(one.LastModified or ""), tag = one.ETag or "" }) end
				end
				told(results.part(items, next_token and function(more) return list(next_token, more) end))
			end))
		end
		--: is_function(list, { Optional(String), results.Told(results.Part(folders.Entry)) }, { Running })
		return {
			list = function(told) return list(nil, told) end,
			add_file = function(file, told)
				local name = file.name
				local problem = folders.problem_of_name(name)
				if problem then return results.later(tools, told, results.failed(problem)) end
				local steps = results.steps()
				is_any_below(steps, path .. name .. "/", nil, told, function(is_any)
					if is_any then return told(there(name)) end
					write(steps, path .. name, name, file.content, nil, told)
				end)
				return steps.running
			end,
			add_file_in_pieces = function(name, told)
				local problem = folders.problem_of_name(name)
				if problem then return results.later(tools, told, results.failed(problem)) end
				local steps = results.steps()
				is_any_below(steps, path .. name .. "/", nil, told, function(is_any)
					if is_any then return told(there(name)) end
					steps.now(beginning(path .. name, name, nil)(told))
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
						-- The first is the shortest: names are sorted.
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
