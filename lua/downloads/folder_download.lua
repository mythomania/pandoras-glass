-- Files from the web, loaded by this program itself into any folder.
--
--   in_folder.open(options, told): tells Downloads. options: { tools, visitor, folder, kept, piece_bytes, retry_ms }
--     visitor: net.url_fetcher's. folder: where complete files get. kept: a folder for this alone: what is incomplete lies there in pieces, a subfolder for each download, with what is
--     known of it. Whoever opens it again has the same list, and what wasn't paused goes on
--     piece_bytes: how much is kept at once: as much is lost if the program ends by force. retry_ms: until the first further try; each next one takes twice as long, up to an hour
-- It goes on in the middle only if the site can say that the file is still the same (ETag or Last-Modified, RFC 9110, section 13.1.5); else from the start, as two halves of
-- different files are worse than none. While the pieces are put together, there has to be room for it twice.
local addresses = require("net.urls")
local downloads = require("downloads.download")
local files = require("files.file")
local folders = require("folders.folder")
local http = require("net.http")
local json = require("web.json")
local results = require("results")
local schema = require("net.json_schema")
local visiting = require("net.url_fetcher")

local M = {}

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: Options = { tools = results.EventLoop, visitor = visiting.UrlFetcher, folder = folders.Folder, kept = folders.Folder, piece_bytes = Number, retry_ms = Number }
--: Piece = { at = Number, file = folders.FileEntry }
--: Record = { address = String, name = String, tag = Optional(String), total = Optional(Number), is_paused = Boolean, is_complete = Boolean, failure = String }

local RECORD = "download.json"
local NOTHING_ADDED = "nothing can be added there"
local LONGEST_WAIT_MS = 3600000
-- Not more often than this it's told how far it is.
local TELL_MS = 200

local function read_record(text)
	--: is(text, String)
	--: returns(Optional(Record))
	local worked, value = pcall(function() return json.parse(text) end)
	if not worked then value = nil end
	local own = value ~= nil and schema.fields_from_json(value) or nil
	local address, name = own and schema.text_from_json(own.address), own and schema.text_from_json(own.name)
	if not own or not address or not name then return nil end
	local total = own.total
	return { address = address, name = name, tag = schema.text_from_json(own.tag), total = type(total) == "number" and total or nil, is_paused = own.is_paused == true, is_complete = own.is_complete == true, failure = schema.text_from_json(own.failure) or "" }
end

-- What the site calls it (RFC 6266), or what its address ends with.
local function name_of(address, header)
	--: is(address, addresses.Url)
	--: is(header, Optional(String))
	--: returns(String)
	local said = header or ""
	local escaped = said:match("[Ff][Ii][Ll][Ee][Nn][Aa][Mm][Ee]%*%s*=%s*[Uu][Tt][Ff]%-8'[^']*'([^;%s]+)") or not said:find("[Ff][Ii][Ll][Ee][Nn][Aa][Mm][Ee]%s*=") and address.path:match("([^/]+)/*$")
	local name = escaped and escaped:gsub("%%(%x%x)", function(hex)
		--: is(hex, String)
		return string.char(tonumber(hex, 16) or 63)
	end) or said:match('[Ff][Ii][Ll][Ee][Nn][Aa][Mm][Ee]%s*=%s*"([^"]*)"') or said:match("[Ff][Ii][Ll][Ee][Nn][Aa][Mm][Ee]%s*=%s*([^;%s]+)") or address.host
	-- Only the last part of a path counts, and nothing is hidden or odd.
	name = name:gsub("^.*[/\\]", ""):gsub("[%z\1-\31\127]", "_"):gsub("^%.+", ""):sub(-200)
	return name ~= "" and name or "download"
end

function M.open(options, told)
	--: is(options, Options)
	--: is(told, results.ResultCallback(downloads.Downloads))
	--: returns(Running)
	local tools, all, last_number = options.tools, {}, 0
	--: is(all, List(downloads.Download))

	local function make(sub, record, record_file, pieces)
		--: is(sub, folders.Subfolder)
		--: is(record, Record)
		--: is(record_file, files.File)
		--: is(pieces, List(Piece))
		--: returns(downloads.Download)
		local kept_bytes, buffer, buffered, loading, is_loading = 0, {}, 0, nil, false
		--: is(buffer, List(String)); is(loading, Optional(Running))
		for _, one in ipairs(pieces) do kept_bytes = kept_bytes + (one.file.file.size_bytes or 0) end
		local followers, why, tries, last_told, is_removed, round = {}, "", 0, 0, false, 0
		--: is(followers, Map(results.EventListener(downloads.State), Boolean))
		local is_me = function(_) return false end --: is_function(is_me, { downloads.Download }, { Boolean })

		local function state()
			--: returns(downloads.State)
			local done = record.is_complete and record.total or kept_bytes + buffered
			return { stage = record.is_complete and "complete" or record.failure ~= "" and "failed" or record.is_paused and "paused" or is_loading and "loading" or "waiting", why = record.failure ~= "" and record.failure or why, name = record.name,
				done_bytes = done, total_bytes = record.total, is_shared = false, files = record.is_complete and { { path = record.name, size_bytes = done, done_bytes = done } } or {} }
		end
		local function tell()
			last_told = tools.now_ms()
			for one in pairs(followers) do one.on_event(state()) end
		end

		-- What is done with the disk, one after the other, so that nothing overtakes.
		local jobs, is_working = {}, false
		--: is(jobs, List(Function({ Function({}, {}) }, {})))
		local function work()
			local job = table.remove(jobs, 1)
			is_working = job ~= nil
			if job then job(function() tools.schedule(work, tools.now_ms()) end) end
		end
		local function then_(job)
			--: is(job, Function({ Function({}, {}) }, {}))
			--: returns()
			jobs[#jobs + 1] = job
			if not is_working then
				is_working = true
				tools.schedule(work, tools.now_ms())
			end
		end
		local function halt()
			local running = loading
			round, is_loading, loading = round + 1, false, nil
			if running then running.cancel() end
		end
		local function save(is_done)
			--: is(is_done, Function({ results.Result(Nothing) }, {}))
			--: returns()
			then_(function(next_)
				local fields = { address = record.address, name = record.name, tag = record.tag, total = record.total, is_paused = record.is_paused, is_complete = record.is_complete, failure = record.failure } --: is(fields, schema.Fields)
				local replace = record_file.replace
				if not replace then
					is_done(results.failed("it can't be written down how far it is"))
					return next_()
				end
				replace(json.serialize({ discriminator = "object", fields = fields }), function(result)
					if result.discriminator == "done" then
						record_file = result.value
						is_done(results.success_without_value)
					else is_done(result) end
					next_()
				end)
			end)
		end
		local function fail(problem)
			--: is(problem, String)
			--: returns()
			halt()
			record.failure = problem
			save(function() end)
			tell()
		end
		local function flush()
			if buffered == 0 then return end
			local content, at = table.concat(buffer), kept_bytes
			buffer, buffered, kept_bytes = {}, 0, kept_bytes + #content
			then_(function(next_)
				if is_removed then return next_() end
				local function added(result)
					--: is(result, results.Result(folders.FileEntry))
					if result.discriminator == "done" then pieces[#pieces + 1] = { at = at, file = result.value }
					else
						-- What came after it is of no use without it.
						kept_bytes = 0
						for _, one in ipairs(pieces) do kept_bytes = kept_bytes + (one.file.file.size_bytes or 0) end
						fail("it can't be kept: " .. results.error_message_from_result(result))
					end
					next_()
				end
				--: is(added, results.ResultCallback(folders.FileEntry))
				local add_file = sub.add_file
				if add_file then add_file({ name = ("%015d"):format(at), content = content }, added) else added(results.failed(NOTHING_ADDED)) end
			end)
		end
		local function start_over()
			buffer, buffered, kept_bytes = {}, 0, 0
			then_(function(next_)
				local function go(_)
					local one = table.remove(pieces)
					local remove = one and one.file.remove
					if remove then remove(go) elseif one then go(results.success_without_value) else next_() end
				end
				--: is(go, results.ResultCallback(Nothing))
				go(results.success_without_value)
			end)
		end

		local function join()
			then_(function(next_)
				if is_removed or record.failure ~= "" then return next_() end
				local function finish(result, name)
					--: is(result, results.Result(folders.FileEntry))
					--: is(name, String)
					--: returns()
					if result.discriminator ~= "done" then
						fail("it can't be put into the folder: " .. results.error_message_from_result(result))
						return next_()
					end
					record.name, record.is_complete, record.total = name, true, kept_bytes
					-- If the program ends before this is written, it's put together once more under another name, and nothing is lost.
					save(function()
						start_over()
						tell()
					end)
					next_()
				end
				results.list_all_ignoring_data_losses(options.folder.list, function(listed)
					--: is(listed, results.Result(List(folders.Entry)))
					if listed.discriminator ~= "done" then return finish(listed, "") end
					local taken, name, count = {}, record.name, 1
					--: is(taken, Set(String))
					for _, one in ipairs(listed.value) do taken[one.name] = true end
					local stem, ending = record.name:match("^(.+)(%.[^.]+)$")
					while taken[name] do
						count = count + 1
						name = ("%s (%d)%s"):format(stem or record.name, count, ending or "")
					end
					local in_pieces = options.folder.add_file_in_chunks
					if not in_pieces or #pieces <= 1 then
						local parts = {}
						--: is(parts, List(String))
						local function collect(i)
							--: is(i, Number)
							--: returns()
							local one = pieces[i]
							local add_file = options.folder.add_file
							if not one then
								if not add_file then return finish(results.failed(NOTHING_ADDED), name) end
								add_file({ name = name, content = table.concat(parts) }, function(result) finish(result, name) end)
								return
							end
							one.file.file.read(function(content)
								if content.discriminator ~= "done" then return finish(content, name) end
								parts[i] = content.value
								collect(i + 1)
							end)
						end
						return collect(1)
					end
					in_pieces({ name = name, size_bytes = kept_bytes }, function(begun)
						if begun.discriminator ~= "done" then return finish(begun, name) end
						local writing = begun.value
						local function copy(i)
							--: is(i, Number)
							--: returns()
							local one = pieces[i]
							if not one then
								writing.finish(function(result)
									if result.discriminator ~= "done" then return writing.cancel(function() finish(result, name) end) end
									finish(result, name)
								end)
								return
							end
							one.file.file.read(function(content)
								if content.discriminator ~= "done" then return writing.cancel(function() finish(content, name) end) end
								writing.write(content.value, function(written)
									if written.discriminator ~= "done" then return writing.cancel(function() finish(written, name) end) end
									copy(i + 1)
								end)
							end)
						end
						copy(1)
					end)
				end)
			end)
		end

		local run
		local function retry(problem, again_in_ms)
			--: is(problem, String)
			--: is(again_in_ms, Optional(Number))
			--: returns()
			tries = tries + 1
			is_loading, loading, why = false, nil, problem
			local own_round = round
			flush()
			tell()
			tools.schedule(function() if own_round == round then run() end end, tools.now_ms() + (again_in_ms or math.min(options.retry_ms * 2 ^ (tries - 1), LONGEST_WAIT_MS)))
		end
		run = function()
			if record.is_paused or record.is_complete or record.failure ~= "" or is_removed or is_loading then return end
			local address = addresses.parse_url(record.address)
			if not address then return fail("it isn't an address") end
			-- What was written last has to be there before it's said from where on.
			is_loading = true
			local own_round = round
			then_(function(next_)
				next_()
				if own_round ~= round then return end
				local headers, tag, problem, again_in_ms, is_all = { { "Accept-Encoding", "identity" } }, record.tag, nil, nil, false
				--: is(headers, List(http.HeaderField)); is(problem, Optional(String)); is(again_in_ms, Optional(Number))
				if kept_bytes > 0 and not tag then start_over() end
				if kept_bytes > 0 and tag then
					headers[2] = { "Range", ("bytes=%d-"):format(kept_bytes) }
					headers[3] = { "If-Range", tag }
				end
				loading = options.visitor.request_url({ method = "GET", url = address, headers = headers, body = "" }, { on_response_head = function(from, head)
					if own_round ~= round then return end
					local own_headers = head.headers
					if head.status == 429 or head.status == 503 or head.status == 502 or head.status == 504 then
						problem, again_in_ms = ("%d %s"):format(head.status, head.reason), http.retry_after_ms_from_headers(own_headers, 0)
						return
					end
					local first, total = (own_headers["content-range"] or ""):match("^bytes (%d+)%-%d+/(%d+)")
					if head.status == 416 and (own_headers["content-range"] or "") == ("bytes */%d"):format(kept_bytes) then
						is_all, record.total = true, kept_bytes
						return
					end
					if head.status == 206 and tonumber(first or "") == kept_bytes then record.total = tonumber(total or "")
					elseif head.status == 416 or head.status == 206 then
						start_over()
						problem = "the file there is another one now"
						return
					elseif head.status < 200 or head.status > 299 then
						return fail(("%d %s"):format(head.status, head.reason))
					else
						if kept_bytes > 0 then start_over() end
						record.total = not own_headers["content-encoding"] and tonumber(own_headers["content-length"] or "") or nil
						-- Weak ones don't promise that each byte is the same.
						local etag = own_headers.etag
						record.tag = (own_headers["accept-ranges"] or "") ~= "none" and not own_headers["content-encoding"] and (etag and not etag:find("^W/") and etag or own_headers["last-modified"]) or nil
						record.name = name_of(from, own_headers["content-disposition"])
						save(function() end)
					end
					why = ""
					tell()
				end, on_response_bytes = function(bytes)
					if own_round ~= round or problem or is_all then return end
					tries = 0
					buffer[#buffer + 1], buffered = bytes, buffered + #bytes
					if buffered >= options.piece_bytes then flush() end
					if tools.now_ms() - last_told >= TELL_MS then tell() end
				end, on_ended = function(trouble)
					if own_round ~= round then return end
					if problem then return retry(problem, again_in_ms) end
					if trouble and not is_all then
						if trouble.discriminator == "failed" then return fail(trouble.error_message) end
						return retry(results.error_message_from_result(trouble), nil)
					end
					flush()
					is_loading, loading = false, nil
					local total = record.total
					if total and total ~= kept_bytes then return retry("the connection broke off", nil) end
					round = round + 1
					is_loading = true
					join()
				end })
			end)
		end

		if record.is_complete and #pieces > 0 then start_over() end
		local own = { read_state = function(told_state) return results.deliver_later(tools, told_state, results.success(state())) end, follow = function(follower)
			tools.schedule(function()
				if followers[follower] == nil then
					followers[follower] = true
					follower.on_started({ can_have_missed_events = false })
					follower.on_event(state())
				end
			end, tools.now_ms())
			return { cancel = function() followers[follower] = nil end }
		end, pause = function(told_it)
			if record.is_complete or record.failure ~= "" then return results.deliver_later(tools, told_it, results.success_without_value) end
			halt()
			flush()
			record.is_paused, why = true, ""
			save(function(result)
				tell()
				told_it(result)
			end)
			return { cancel = function() end }
		end, go_on = function(told_it)
			if not (record.is_paused or record.failure ~= "") then return results.deliver_later(tools, told_it, results.success_without_value) end
			record.is_paused, record.failure, tries = false, "", 0
			save(function(result)
				told_it(result)
				tell()
				run()
			end)
			return { cancel = function() end }
		end, remove = function(told_it)
			halt()
			is_removed = true
			then_(function(next_)
				folders.remove_with_contents(sub, function(result)
					local is_gone = result.discriminator == "done"
					for i = #all, 1, -1 do
						local one = all[i]
						if is_gone and one and is_me(one) then table.remove(all, i) end
					end
					told_it(result)
					next_()
				end)
			end)
			return { cancel = function() end }
		end } --: is(own, downloads.Download)
		is_me = function(one) return one == own end
		all[#all + 1] = own
		tools.schedule(run, tools.now_ms())
		return own
	end

	local steps = results.create_operation_sequence()
	local function finish()
		local made = { start = function(address, told_it)
			local read = addresses.parse_url(address)
			if not read or read.scheme ~= "http" and read.scheme ~= "https" then return results.deliver_later(tools, told_it, results.failed("only addresses on the web can be loaded")) end
			local record = { address = address, name = name_of(read, nil), tag = nil, total = nil, is_paused = false, is_complete = false, failure = "" } --: is(record, Record)
			local own, add_folder = results.create_operation_sequence(), options.kept.add_folder
			if not add_folder then return results.deliver_later(tools, told_it, results.failed(NOTHING_ADDED)) end
			last_number = last_number + 1
			own.set_current_operation(add_folder(("%06d"):format(last_number), function(added)
				if added.discriminator ~= "done" then return told_it(added) end
				local add_file = added.value.add_file
				if not add_file then return told_it(results.failed(NOTHING_ADDED)) end
				own.set_current_operation(add_file({ name = RECORD, content = json.serialize({ discriminator = "object", fields = { address = address, name = record.name } }) }, function(kept)
					if kept.discriminator ~= "done" then return told_it(kept) end
					told_it(results.success(make(added.value, record, kept.value.file, {})))
				end))
			end))
			return own.operation
		end, start_torrent = nil, limit_speed = nil, list = function(told_it)
			local copy = {}
			--: is(copy, List(downloads.Download))
			for i, one in ipairs(all) do copy[i] = one end
			return results.deliver_later(tools, told_it, results.success(copy))
		end } --: is(made, downloads.Downloads)
		told(results.success(made))
	end
	steps.set_current_operation(results.list_all_ignoring_data_losses(options.kept.list, function(listed)
		--: is(listed, results.Result(List(folders.Entry)))
		if listed.discriminator ~= "done" then return told(listed) end
		local left = listed.value
		table.sort(left, function(a, b) return a.name > b.name end)
		local function go()
			--: returns()
			if steps.is_canceled() then return told({ discriminator = "stopped" }) end
			local one = table.remove(left)
			if not one then return finish() end
			if one.discriminator ~= "folder" then return go() end
			last_number = math.max(last_number, tonumber(one.name) or 0)
			local sub = one
			steps.set_current_operation(results.list_all_ignoring_data_losses(sub.list, function(inner)
				--: is(inner, results.Result(List(folders.Entry)))
				if inner.discriminator ~= "done" then return told(inner) end
				local pieces, record_file = {}, nil
				--: is(pieces, List(Piece)); is(record_file, Optional(files.File))
				for _, each in ipairs(inner.value) do
					if each.discriminator ~= "file" then continue end
					local at = tonumber(each.name:match("^%d+$") or "")
					if each.name == RECORD then record_file = each.file elseif at then pieces[#pieces + 1] = { at = at, file = each } end
				end
				table.sort(pieces, function(a, b) return a.at < b.at end)
				-- One that is missing makes those behind it useless.
				local at = 0
				for i = 1, #pieces do
					local each = pieces[i]
					if each and each.at == at then at = at + (each.file.file.size_bytes or 0) else pieces[i] = nil end
				end
				local found = record_file
				-- It ended before anything was known of it.
				if not found then return go() end
				steps.set_current_operation(found.read(function(content)
					if content.discriminator ~= "done" then return told(content) end
					local record = read_record(content.value)
					if record then make(sub, record, found, pieces) end
					go()
				end))
			end))
		end
		go()
	end))
	return steps.operation
end

return M
