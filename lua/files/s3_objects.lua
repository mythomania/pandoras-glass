-- The objects of a bucket in a store that is compatible with S3 (net.smithy, data/net/s3.json), as Files. Which of them are shown, and how they are found, is the
-- matter of folders.s3 and collections.in_s3.
--
--   s3_objects.new({ tools, connection, bucket, key_property }) -> Objects. key_property: what the property is called that says an object's key; nil: it isn't one
--     file(key, found) -> a File, whose identity is its key
--     write(steps, key, name, content, before, about, make, told), beginning(key, name, before, about, make)(told): at once, and with a Writing. told gets make(found)
--     delete(key, found, told)
--     about_of(properties) -> { key, about }, or nil and why the store can't have them
--   s3_objects.trouble(outcome, or_else): what it is if the store only does it on a condition. or_else: if that wasn't so
--
-- What is known about an object, as properties: its tags; "Content-Type"; and what its owner says with "x-amz-meta-" before the name, as in the store's own answers. The last
-- two can only be given together with the content, so a File can't change them. All are texts, one for each name, as files.named_texts has them. A tag of the store that is
-- called as one of these two or as the key isn't told. Replacing the content keeps them all. Tags can only be written all at once: if somebody else changes one in the same moment, one of the two is lost.
local files = require("files.file")
local named_texts = require("files.named_texts")
local outcomes = require("services.outcomes")
local http = require("net.http")
local places_of = require("folders.places")
local property = require("finding.property")
local results = require("results")
local s3 = require("services.s3")
local services = require("net.service")

--: Options = { tools = results.Tools, connection = services.Connection, bucket = String, key_property = Optional(String) }
--: local Running = results.Running
--: local Nothing = results.Nothing
--: local Outcome = services.Outcome
-- name: for people. tag: the store's mark for this content (ETag)
--: Found = { name = String, size = Number, changed_at = Optional(Number), tag = String }
--: Latest = { found = Found }
--: About = { tags = List(s3.Tag), metadata = Map(String, String), content_type = Optional(String) }
--: Headers = { tagging = Optional(String), metadata = Optional(Map(String, String)), content_type = Optional(String) }

local CONTENT_TYPE, METADATA = "Content-Type", "x-amz-meta-"

-- Each part of an upload but the last has to have 5 MB, and there can be 10000 of them. They get larger, so that it's enough for 440 GB, and are of the same size as
-- long as possible, which some stores insist on.
local PART, SAME = 8 * 2 ^ 20, 1000

local S = {}

local function there(name)
	--: is(name, String)
	return results.failed("there is something called " .. name .. " already")
end
S.there = there
-- What it is if the store only does it on a condition. or_else: if that wasn't so
local function trouble(outcome, or_else)
	--: is(outcome, Outcome)
	--: is(or_else, results.Failed)
	if outcome.is == "refused" and (outcome.code == "PreconditionFailed" or outcome.code == "NoSuchKey" or outcome.code == "412") then return or_else end
	if outcome.is == "refused" and outcome.code == "ConditionalRequestConflict" then return { is = "not now", why = outcome.why, again_in_ms = nil } end
	return outcomes.trouble(outcome, true)
end
--: is_function(trouble, { Outcome, results.Failed }, { results.Trouble })

S.trouble = trouble

local function headers(about)
	--: is(about, Optional(About))
	if not about then return {} end
	local tags = {} --: is(tags, List(String))
	for i, one in ipairs(about.tags) do tags[i] = http.escape(one.Key) .. "=" .. http.escape(one.Value) end
	return { tagging = #tags > 0 and table.concat(tags, "&") or nil, metadata = next(about.metadata) and about.metadata or nil, content_type = about.content_type }
end
--: is_function(headers, { Optional(About) }, { Headers })

function S.new(options)
	--: is(options, Options)
	local tools, connection, bucket, key_property = options.tools, options.connection, options.bucket, options.key_property
	local M, places, waiting = {}, places_of.new(), {}
	--: is(waiting, Map(String, List(Function({}, {}))))
	M.places = places

	local function is_fixed(name)
		--: is(name, String)
		return name == key_property or name == CONTENT_TYPE or name:sub(1, #METADATA) == METADATA
	end

	-- What is said about it, if it's still this one.
	local function look_up(steps, key, found, fail, next_)
		--: is(steps, results.Steps)
		--: is(key, String)
		--: is(found, Found)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ About }, {}))
		steps.now(s3.HeadObject(connection, { Bucket = bucket, Key = key }, function(head, outcome)
			local changed = results.failed(found.name .. " was changed since")
			-- An answer to HEAD has no body, so the store can't say more than that it refuses.
			if not head then return fail(outcome.is == "refused" and (outcome.code == "404" or outcome.code == "NotFound" or outcome.code == "NoSuchKey") and changed or outcomes.trouble(outcome, false)) end
			if head.ETag ~= found.tag then return fail(changed) end
			steps.now(s3.GetObjectTagging(connection, { Bucket = bucket, Key = key }, function(answer, why)
				if not answer then return fail(why.is == "refused" and why.code == "NoSuchKey" and changed or outcomes.trouble(why, false)) end
				next_({ tags = answer.TagSet, metadata = head.Metadata or {}, content_type = head.ContentType })
			end))
		end))
	end
	--: is_function(look_up, { results.Steps, String, Found, Function({ results.Trouble }, {}), Function({ About }, {}) }, {})

	local function properties_of(key, about)
		--: is(key, String)
		--: is(about, About)
		local properties = {} --: is(properties, List(property.Property))
		if key_property then properties[1] = { is = "text", name = key_property, text = key } end
		if about.content_type then properties[#properties + 1] = { is = "text", name = CONTENT_TYPE, text = about.content_type } end
		for name, text in pairs(about.metadata) do properties[#properties + 1] = { is = "text", name = METADATA .. name, text = text } end
		for _, one in ipairs(about.tags) do if not is_fixed(one.Key) then properties[#properties + 1] = named_texts.read({ name = one.Key, text = one.Value }) end end
		return properties
	end
	--: is_function(properties_of, { String, About }, { List(property.Property) })
	local function named(tags)
		--: is(tags, List(s3.Tag))
		local all = {} --: is(all, List(named_texts.NamedText))
		for i, one in ipairs(tags) do all[i] = { name = one.Key, text = one.Value } end
		return all
	end
	--: is_function(named, { List(s3.Tag) }, { List(named_texts.NamedText) })

	function M.about_of(properties)
		--: is(properties, List(property.Property))
		local key, seen, about = nil, {}, { tags = {}, metadata = {}, content_type = nil }
		--: is(key, Optional(String)); is(seen, Set(String)); is(about, About)
		for _, one in ipairs(properties) do
			local new, why = named_texts.write(one)
			if not new then return nil, why end
			local name, text = new.name, new.text
			if seen[name] then return nil, "files there can have " .. name .. " only once" end
			seen[name] = true
			if name == key_property then key = text
			elseif name == CONTENT_TYPE then about.content_type = text
			elseif name:sub(1, #METADATA) == METADATA then
				local own = name:sub(#METADATA + 1)
				if own == "" or own:find("[^a-z0-9._-]") or text:find("[^\32-\126]") then return nil, "this store can't have " .. name .. ": it's to be small letters of ASCII, and what it says ASCII" end
				about.metadata[own] = text
			else about.tags[#about.tags + 1] = { Key = name, Value = text } end
		end
		return { key = key, about = about }
	end
	--: is_function(M.about_of, { List(property.Property) }, { Optional({ key = Optional(String), about = About }), Optional(String) })

	local function next_turn(key)
		--: is(key, String)
		local others = waiting[key]
		local following = others and table.remove(others, 1)
		if following then following() else waiting[key] = nil end
	end

	-- One after the other for each object, as tags are read, changed and written.
	local function in_turn(key, start, told)
		--: is(key, String)
		--: is(start, Function({ results.Steps, results.Told(Nothing) }, {}))
		--: is(told, results.Told(Nothing))
		local steps = results.steps()
		local function begin()
			if steps.is_stopped() then return tools.wake(function() next_turn(key) told({ is = "stopped" }) end, tools.now_ms()) end
			start(steps, function(result)
				next_turn(key)
				told(result)
			end)
		end
		local others = waiting[key]
		if others then others[#others + 1] = begin else
			waiting[key] = {}
			begin()
		end
		return steps.running
	end
	--: is_function(in_turn, { String, Function({ results.Steps, results.Told(Nothing) }, {}), results.Told(Nothing) }, { Running })

	local function put_tags(steps, key, tags, told)
		--: is(steps, results.Steps)
		--: is(key, String)
		--: is(tags, List(s3.Tag))
		--: is(told, results.Told(Nothing))
		steps.now(s3.PutObjectTagging(connection, { Bucket = bucket, Key = key, Tagging = { TagSet = tags } }, outcomes.expect(true, told, function() told(results.nothing) end)))
	end
	--: is_function(put_tags, { results.Steps, String, List(s3.Tag), results.Told(Nothing) }, {})

	-- before: what it's to replace, or nil if there has to be nothing. about: what is said about it, or nil: as it was. make: of what is there then.
	function M.write(steps, key, name, content, before, about, make, told)
		--: is(steps, results.Steps)
		--: is(key, String)
		--: is(name, String)
		--: is(content, String)
		--: is(before, Optional(Found))
		--: is(about, Optional(About))
		--: is(make, Function({ Found }, { T }))
		--: is(told, results.Told(T))
		if before and not about then return look_up(steps, key, before, told, function(now) M.write(steps, key, name, content, before, now, make, told) end) end
		local known = headers(about)
		steps.now(s3.PutObject(connection, { Bucket = bucket, Key = key, Body = content, Tagging = known.tagging, Metadata = known.metadata, ContentType = known.content_type, IfMatch = before and before.tag, IfNoneMatch = not before and "*" or nil }, function(answer, outcome)
			if not answer then return told(trouble(outcome, before and results.failed(name .. " was changed since") or there(name))) end
			told(results.done(make({ name = name, size = #content, changed_at = nil, tag = answer.ETag or "" })))
		end))
	end
	--: is_function(M.write, { results.Steps, String, String, String, Optional(Found), Optional(About), Function({ Found }, { T }), results.Told(T) }, {})

	-- before: as with write
	function M.beginning(key, name, before, about, make)
		--: is(key, String)
		--: is(name, String)
		--: is(before, Optional(Found))
		--: is(about, Optional(About))
		--: is(make, Function({ Found }, { T }))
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
					if before and not about then
						return look_up(steps, key, before, fail, function(now)
							about = now
							send(steps, fail, next_)
						end)
					end
					local known = headers(about)
					return steps.now(s3.CreateMultipartUpload(connection, { Bucket = bucket, Key = key, Tagging = known.tagging, Metadata = known.metadata, ContentType = known.content_type }, outcomes.expect(false, fail, function(answer)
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
					M.write(steps, key, name, table.concat(waiting), before, about, make, finished)
					return steps.running
				end
				local function complete()
					local own = upload
					if not own then return end
					steps.now(s3.CompleteMultipartUpload(connection, { Bucket = bucket, Key = key, UploadId = own, MultipartUpload = { Parts = parts }, IfMatch = before and before.tag, IfNoneMatch = not before and "*" or nil }, function(answer, outcome)
						if not answer then return finished(trouble(outcome, or_else)) end
						finished(results.done(make({ name = name, size = size, changed_at = nil, tag = answer.ETag or "" })))
					end))
				end
				if waiting_bytes > 0 then send(steps, finished, complete) else complete() end
				return steps.running
			end, give_up = function(gone)
				waiting = {}
				local own = upload
				if not own then return results.later(tools, gone, results.nothing) end
				return s3.AbortMultipartUpload(connection, { Bucket = bucket, Key = key, UploadId = own }, function() gone(results.nothing) end)
			end } --: is(writing, results.Writing(T))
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
	--: is_function(M.beginning, { String, String, Optional(Found), Optional(About), Function({ Found }, { T }) }, { Function({ results.Told(results.Writing(T)) }, { Running }) })

	function M.delete(key, found, told)
		--: is(key, String)
		--: is(found, Found)
		--: is(told, results.Told(Nothing))
		return s3.DeleteObject(connection, { Bucket = bucket, Key = key, IfMatch = found.tag }, function(answer, outcome)
			if not answer then return told(trouble(outcome, results.failed(found.name .. " was changed since"))) end
			places.removed(key)
			told(results.nothing)
		end)
	end
	--: is_function(M.delete, { String, Found, results.Told(Nothing) }, { Running })

	local function changing(key, found, how)
		--: is(key, String)
		--: is(found, Found)
		--: is(how, named_texts.How)
		return function(this_property, told)
			return in_turn(key, function(steps, tell)
				look_up(steps, key, found, tell, function(about)
					local is_there = false
					for _, one in ipairs(properties_of(key, about)) do is_there = is_there or named_texts.is_same(one, this_property) end
					local is_removing = how == "remove"
					if is_there ~= is_removing and (is_removing or is_fixed(this_property.name)) then return tell(results.nothing) end
					if is_fixed(this_property.name) then return tell(results.failed(this_property.name .. " can't be changed in this store without writing the file anew")) end
					local wanted, why = named_texts.change(named(about.tags), how, this_property)
					if not wanted then return tell(results.failed(why or "")) end
					if #wanted.put + #wanted.take == 0 then return tell(results.nothing) end
					local taken, tags = {}, {}
					--: is(taken, Set(String)); is(tags, List(s3.Tag))
					for _, name in ipairs(wanted.take) do taken[name] = true end
					for _, one in ipairs(wanted.put) do taken[one.name] = true end
					for _, one in ipairs(about.tags) do if not taken[one.Key] then tags[#tags + 1] = one end end
					for _, one in ipairs(wanted.put) do tags[#tags + 1] = { Key = one.name, Value = one.text } end
					put_tags(steps, key, tags, tell)
				end)
			end, told)
		end
	end
	--: is_function(changing, { String, Found, named_texts.How }, { Function({ property.Property, results.Told(Nothing) }, { Running }) })

	-- latest: is told what was made of the file here, for a PlacedFile; or nil
	function M.file(key, found, latest)
		--: is(key, String)
		--: is(found, Found)
		--: is(latest, Optional(Latest))
		local function make(now)
			if latest then latest.found = now end
			return M.file(key, now, latest)
		end
		--: is_function(make, { Found }, { files.File })
		return places.file(key, {
			is_same_as = places_of.never, size_bytes = found.size, changed_at_unix_seconds = found.changed_at, version = found.tag ~= "" and found.tag or nil, loses_if_changed = {},
			read = function(told)
				local problem = files.problem_of_size(found.size)
				if problem then return results.later(tools, told, results.failed(problem)) end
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
			replace_in_pieces = function(_, told) return M.beginning(key, found.name, found, nil, make)(told) end,
			replace = function(content, told)
				local steps = results.steps()
				M.write(steps, key, found.name, content, found, nil, make, told)
				return steps.running
			end,
			-- An object has only this name.
			delete_everywhere = function(told) return M.delete(key, found, told) end,
			list_properties = function(told)
				local steps = results.steps()
				look_up(steps, key, found, told, function(about) told(results.done(properties_of(key, about))) end)
				return steps.running
			end,
			set_property = changing(key, found, "set"), add_another_property = changing(key, found, "add another"),
			remove_property = changing(key, found, "remove"),
		})
	end
	--: is_function(M.file, { String, Found, Optional(Latest) }, { files.File })

	return M
end

return S
