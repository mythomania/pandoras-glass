-- A folder on a WebDAV server (net.dav).
--
--   webdav({ tools, connection, path }) -> a folder.Folder. path: on the server, with "/" at both ends, not escaped
--
-- Writes go to a temporary file ".NAME.part-..." in the same folder and are then moved, because servers may keep incomplete uploads. If the connection is lost at that moment, the file remains.
-- Removing a folder removes its content, so it's first renamed to such a name, which prevents others from adding anything after it was checked to be empty.
-- Files are removed and renamed only if their ETag is unchanged (If-Match). What can't be detected:
--   Most servers provide nothing that identifies a folder, so another folder in its place counts as the same (entity_tag)
--   Some servers, such as rclone, ignore the condition, and others provide no ETag or a weak one. There, a file that appears between checking and removing is removed, and a file that is
--     renamed by mistake only gets its name back if its size differs
--   What others write just before a file is replaced is lost: some servers always refuse a condition for the target of a MOVE ("If")
--   Where a server can't rename folders, content that is added to one between checking and removing is removed too
-- Writing in pieces isn't possible, because a PUT contains the whole file and most servers don't support partial ones. Links, the executable flag and following changes aren't supported.
local dav = require("services.dav")
local files = require("files.file")
local folders = require("folders.folder")
local hash = require("web.hash")
local http = require("net.http")
local outcomes = require("services.results_from_responses")
local places_of = require("folders.path_locations")
local results = require("results")
local services = require("net.service")

--: Tools = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), random = Function({ Number }, { String }) }
--: extends(Tools, results.EventLoop)
--: Options = { tools = Tools, connection = services.Connection, path = String }
--: local Running = results.Operation
--: local Nothing = results.NoValue
-- tag: changes with the content. etag: a strong ETag for conditions, or nil
--: Found = { path = String, is_folder = Boolean, size = Number, changed_at = Optional(Number), tag = String, etag = Optional(String) }
--: Latest = { found = Found }

local PROPERTIES = { prop = { "resourcetype", "getcontentlength", "getlastmodified", "getetag" } }
--: is(PROPERTIES, dav.Propfind_propfind)

local function read(response)
	--: is(response, dav.DAV_response)
	--: returns(Optional(Found))
	local href = response.href and response.href[1]
	if not href then return nil end
	local found = { path = http.unescape((href:gsub("^%a[%w+.-]*://[^/]*", ""))), is_folder = false, size = 0, changed_at = nil, tag = "", etag = nil }
	--: is(found, Found)
	local is_there = false
	for _, some in ipairs(response.propstat or {}) do
		if some.status:find(" 2%d%d") then
			local prop = some.prop
			is_there = true
			found.is_folder = prop.resourcetype ~= nil and prop.resourcetype.collection ~= nil
			found.size = tonumber(prop.getcontentlength or "") or 0
			found.changed_at = http.seconds(prop.getlastmodified or "")
			local etag = prop.getetag
			-- RFC 9110, section 13.1.1: If-Match never matches a weak ETag.
			found.etag = etag and etag:sub(1, 1) == '"' and etag or nil
			found.tag = (prop.getetag or "") .. " " .. (prop.getcontentlength or "") .. " " .. (prop.getlastmodified or "")
		end
	end
	return is_there and found or nil
end

return function(options)
	--: is(options, Options)
	local tools, connection = options.tools, options.connection
	local M = {}
	local places = places_of.new()

	local function href(path)
		--: is(path, String)
		--: returns(String)
		return http.escape(path, "/")
	end

	-- next_(nil) if nothing is there.
	local function look(steps, path, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(path, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Optional(Found) }, {}))
		--: returns()
		steps.set_current_operation(dav.propfind(connection, { href = href(path), depth = "0", propfind = PROPERTIES }, function(answer, outcome)
			if outcome.discriminator == "refused" and outcome.code == "404" then return next_(nil) end
			if not answer then return fail(outcomes.error_result_from_outcome(outcome, false)) end
			local response = answer.response and answer.response[1]
			local now = response and read(response)
			-- The path in the response isn't trusted.
			if now then now.path = path end
			next_(now)
		end))
	end

	local function there(name)
		--: is(name, String)
		--: returns(results.Failed)
		return results.failed(name .. " already exists")
	end

	-- before: the file to replace, or nil if the name must be free. make: creates the result.
	local function write(path, name, content, before, make, told)
		--: is(path, String)
		--: is(name, String)
		--: is(content, String)
		--: is(before, Optional(Found))
		--: is(make, Function({ Found }, { T }))
		--: is(told, results.ResultCallback(T))
		--: returns(Running)
		local steps = results.create_operation_sequence()
		local part = path:sub(1, #path - #name) .. "." .. name:sub(1, 200) .. ".part-" .. hash.hex(tools.random(8))
		local function give_up(trouble)
			--: is(trouble, results.ErrorResult)
			--: returns()
			dav.delete(connection, { href = href(part) }, function() end)
			told(trouble)
		end
		local function check(fail, next_)
			--: is(fail, Function({ results.ErrorResult }, {}))
			--: is(next_, Function({}, {}))
			--: returns()
			look(steps, path, fail, function(now)
				if before and (not now or now.is_folder or now.tag ~= before.tag) then return fail(results.failed(name .. " has changed since it was loaded")) end
				if not before and now then return fail(there(name)) end
				next_()
			end)
		end
		local function move()
			steps.set_current_operation(dav.move(connection, { href = href(part), destination = href(path), overwrite = before and "T" or "F" }, function(answer, outcome)
				if not answer then
					if outcome.discriminator == "refused" and outcome.code == "412" and not before then return give_up(there(name)) end
					return give_up(outcomes.error_result_from_outcome(outcome, true))
				end
				look(steps, path, function() told({ discriminator = "unclear", error_message = "it was written, but can't be found" }) end, function(now)
					if now then told(results.success(make(now))) else told({ discriminator = "unclear", error_message = "it was written, but doesn't exist" }) end
				end)
			end))
		end
		check(told, function()
			steps.set_current_operation(dav.put(connection, { href = href(part), content = content }, outcomes.expect(false, give_up, function() check(give_up, move) end)))
		end)
		return steps.operation
	end

	local function changed(name)
		--: is(name, String)
		--: returns(results.Failed)
		return results.failed(name .. " has changed since it was loaded")
	end
	-- Compares everything that the server provides.
	local function is_still(now, before)
		--: is(now, Optional(Found)); is(before, Found)
		--: returns(Boolean)
		return now ~= nil and now.is_folder == before.is_folder and (before.is_folder or now.tag == before.tag)
	end
	local function the_folder(path)
		--: is(path, String)
		--: returns(Found)
		return { path = path, is_folder = true, size = 0, changed_at = nil, tag = "", etag = nil }
	end

	-- before: as it was listed. to: without a "/" at the end
	local function rename(path, name, before, to, to_name, told, next_)
		--: is(path, String)
		--: is(name, String)
		--: is(before, Found)
		--: is(to, String)
		--: is(to_name, String)
		--: is(told, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Found }, {}))
		--: returns(Running)
		local problem = folders.problem_of_name(to_name)
		if problem then
			local why = results.failed(problem)
			tools.schedule(function() told(why) end, tools.now_ms())
			return { cancel = function() end }
		end
		local steps = results.create_operation_sequence()
		look(steps, path, told, function(now)
			if not is_still(now, before) then return told(changed(name)) end
			-- rclone replaces an empty folder at the target even with `overwrite` = "F".
			look(steps, to, told, function(other)
				if other then return told(there(to_name)) end
				local target = before.is_folder and to .. "/" or to
				steps.set_current_operation(dav.move(connection, { href = href(path), destination = href(target), overwrite = "F", ["if-match"] = before.etag }, function(answer, outcome)
					if not answer then
						if outcome.discriminator ~= "refused" or outcome.code ~= "412" then return told(outcomes.error_result_from_outcome(outcome, true)) end
						-- 412 doesn't say whether If-Match or `overwrite` failed.
						return look(steps, to, told, function(since) told(since and there(to_name) or changed(name)) end)
					end
					look(steps, target, function() told({ discriminator = "unclear", error_message = "it was done, but the result can't be found" }) end, function(moved)
						if not moved then return told({ discriminator = "unclear", error_message = "it was done, but the result doesn't exist" }) end
						-- The ETag isn't compared, because it may change with a rename.
						if moved.is_folder ~= before.is_folder or moved.size ~= before.size and not moved.is_folder then
							return steps.set_current_operation(dav.move(connection, { href = href(target), destination = href(path), overwrite = "F" }, function(_, back)
								told(results.failed(name .. " has changed since it was loaded" .. (back.discriminator == "answer" and "" or ". The changed version couldn't be renamed back, and is now called " .. to_name)))
							end))
						end
						places.renamed((path:gsub("/$", "")), to)
						next_(moved)
					end)
				end))
			end)
		end)
		return steps.operation
	end
	-- Returns nil and calls told if the folder isn't on this server
	local function into(place, told)
		--: is(place, folders.EntryDestination)
		--: is(told, Function({ results.ErrorResult }, {}))
		--: returns(Optional(String))
		local own = places.find_folder_path(place.folder)
		if own then return own .. "/" .. place.name end
		tools.schedule(function() told(results.failed("that folder isn't on this server")) end, tools.now_ms())
		return nil
	end

	-- latest: shared with the PlacedFile, so that it learns of changes made through this file.
	function M.file(name, found, latest)
		--: is(name, String)
		--: is(found, Found)
		--: is(latest, Latest)
		--: returns(files.File)
		local path = found.path
		return places.file(path, {
			is_same_as = places_of.never, size_bytes = found.size, changed_at_unix_seconds = found.changed_at, version = found.tag, data_losses_on_change = {},
			read = function(told)
				local problem = files.problem_of_size(found.size)
				if problem then return results.deliver_later(tools, told, results.failed(problem)) end
				return dav.get(connection, { href = href(path) }, outcomes.expect(false, told, function(answer)
					--: is(answer, dav.Get_gives)
					told(results.success(answer.content or ""))
				end))
			end,
			read_part = function(range, told)
				local steps = results.create_operation_sequence()
				look(steps, path, told, function(now)
					if not now or now.is_folder or now.tag ~= found.tag then return told(results.failed(name .. " has changed since it was loaded")) end
					local from = range.from_byte
					local count = math.min(range.count_bytes, found.size - from)
					if count <= 0 then return told(results.success("")) end
					steps.set_current_operation(dav.get(connection, { href = href(path), range = ("bytes=%.0f-%.0f"):format(from, from + count - 1) }, outcomes.expect(false, told, function(answer)
						--: is(answer, dav.Get_gives)
						local content = answer.content or ""
						-- RFC 9110, section 14.2: a server may ignore `range` and return the whole content.
						if #content == found.size then content = content:sub(from + 1, from + count) end
						if #content ~= count then return told(results.failed(name .. " has changed since it was loaded")) end
						told(results.success(content))
					end)))
				end)
				return steps.operation
			end,
			replace = function(content, told)
				return write(path, name, content, found, function(now)
					latest.found = now
					return M.file(name, now, latest)
				end, told)
			end,
		})
	end

	function M.placed(name, found)
		--: is(name, String)
		--: is(found, Found)
		--: returns(folders.PlacedFile)
		local path, latest = found.path, { found = found }
		--: is(latest, Latest)
		local function renamed(to, to_name, told)
			--: is(to, String)
			--: is(to_name, String)
			--: is(told, results.ResultCallback(folders.PlacedFile))
			--: returns(Running)
			return rename(path, name, latest.found, to, to_name, told, function(now) told(results.success(M.placed(to_name, now))) end)
		end
		return places.register_placed_file(path, {
			discriminator = "file", entity_tag = (found.etag or found.changed_at) and found.tag or "", name = name, file = M.file(name, found, latest), is_same_place = places_of.never,
			rename = function(to, told) return renamed(path:sub(1, #path - #name) .. to, to, told) end,
			move_to = function(place, told)
				local to = into(place, told)
				if not to then return { cancel = function() end } end
				return renamed(to, place.name, told)
			end,
			remove = function(told)
				local steps = results.create_operation_sequence()
				look(steps, path, told, function(now)
					if not is_still(now, latest.found) then return told(changed(name)) end
					steps.set_current_operation(dav.delete(connection, { href = href(path), ["if-match"] = latest.found.etag }, function(_, outcome)
						if outcome.discriminator == "refused" and outcome.code == "412" then return told(changed(name)) end
						if outcome.discriminator ~= "answer" then return told(outcomes.error_result_from_outcome(outcome, true)) end
						places.removed(path)
						told(results.success_without_value)
					end))
				end)
				return steps.operation
			end,
		})
	end

	-- name_there: the name under which it was listed; nil: the outermost, which a user chose by path
	local function list(path, name_there, told)
		--: is(path, String)
		--: is(name_there, Optional(String))
		--: is(told, results.ResultCallback(List(folders.Entry)))
		--: returns(Running)
		return dav.propfind(connection, { href = href(path), depth = "1", propfind = PROPERTIES }, outcomes.expect(false, told, function(answer)
			--: is(answer, dav.DAV_multistatus)
			local items = {}
			--: is(items, List(folders.Entry))
			for _, response in ipairs(answer.response or {}) do
				local found = read(response)
				if name_there and found and not found.is_folder and found.path == path:sub(1, -2) then return told(changed(name_there)) end
				local name = found and found.path:sub(1, #path) == path and found.path:sub(#path + 1):match("^([^/]+)/?$")
				if found and name then items[#items + 1] = found.is_folder and M.subfolder(path .. name .. "/", name) or M.placed(name, found) end
			end
			told(results.success(items))
		end))
	end

	function M.subfolder(path, name)
		--: is(path, String)
		--: is(name, String)
		--: returns(folders.Subfolder)
		local function renamed(to, to_name, told)
			--: is(to, String)
			--: is(to_name, String)
			--: is(told, results.ResultCallback(folders.Subfolder))
			--: returns(Running)
			return rename(path, name, the_folder(path), to, to_name, told, function() told(results.success(M.subfolder(to .. "/", to_name))) end)
		end
		return places.subfolder((path:gsub("/$", "")), folders.subfolder(name, M.folder(path, name), { entity_tag = "", is_same_as = places_of.never, is_same_place = places_of.never, remove_if_empty = function(told)
			local steps, part = results.create_operation_sequence(), "." .. name:sub(1, 200) .. ".part-" .. hash.hex(tools.random(8))
			local aside = path:sub(1, -#name - 2) .. part .. "/"
			-- next_: if the folder is empty, otherwise not_so
			local function empty(from, not_so, next_)
				--: is(from, String)
				--: is(not_so, Function({ results.ErrorResult }, {}))
				--: is(next_, Function({}, {}))
				--: returns()
				steps.set_current_operation(list(from, name, function(listed)
					if listed.discriminator ~= "done" then return not_so(listed) end
					if #listed.value > 0 then return not_so(results.failed(name .. " isn't empty")) end
					next_()
				end))
			end
			local function delete(from, not_so)
				--: is(from, String)
				--: is(not_so, Function({ results.ErrorResult }, {}))
				--: returns()
				steps.set_current_operation(dav.delete(connection, { href = href(from) }, function(_, outcome)
					if outcome.discriminator ~= "answer" then return not_so(outcomes.error_result_from_outcome(outcome, true)) end
					places.removed((path:gsub("/$", "")))
					told(results.success_without_value)
				end))
			end
			local function give_back(trouble)
				--: is(trouble, results.ErrorResult)
				--: returns()
				steps.set_current_operation(dav.move(connection, { href = href(aside), destination = href(path), overwrite = "F" }, function(_, outcome)
					told(outcome.discriminator == "answer" and trouble or results.failed(results.error_message_from_result(trouble) .. ". It's now called " .. part))
				end))
			end
			empty(path, told, function()
				steps.set_current_operation(dav.move(connection, { href = href(path), destination = href(aside), overwrite = "F" }, function(_, outcome)
					if outcome.discriminator == "refused" then return delete(path, told) end
					if outcome.discriminator ~= "answer" then return told(outcomes.error_result_from_outcome(outcome, true)) end
					empty(aside, give_back, function() delete(aside, give_back) end)
				end))
			end)
			return steps.operation
		end, rename = function(to, told) return renamed(path:sub(1, -#name - 2) .. to, to, told) end, move_to = function(place, told)
			local to = into(place, told)
			if not to then return { cancel = function() end } end
			return renamed(to, place.name, told)
		end }))
	end

	-- name_there: as for list
	function M.folder(path, name_there)
		--: is(path, String)
		--: is(name_there, Optional(String))
		--: returns(folders.Folder)
		return places.folder((path:gsub("/$", "")), {
			find_one = function(name, told)
				if folders.problem_of_name(name) then return results.deliver_later(tools, told, results.success(nil)) end
				local steps = results.create_operation_sequence()
				look(steps, path .. name, told, function(now)
					if not now and not name_there then return told(results.success(nil)) end
					if not now then
						-- Distinguishes a missing entry from a missing folder.
						return look(steps, path, told, function(own)
							if own and own.is_folder then told(results.success(nil)) else told(changed(name_there or "")) end
						end)
					end
					told(results.success(now.is_folder and M.subfolder(path .. name .. "/", name) or M.placed(name, now)))
				end)
				return steps.operation
			end,
			list = function(told)
				return list(path, name_there, function(listed)
					if listed.discriminator == "done" then told(results.list_page_result(listed.value, nil)) else told(listed) end
				end)
			end,
			add_file = function(file, told)
				local problem = folders.problem_of_name(file.name)
				if problem then return results.deliver_later(tools, told, results.failed(problem)) end
				return write(path .. file.name, file.name, file.content, nil, function(now) return M.placed(file.name, now) end, told)
			end,
			add_folder = function(name, told)
				local problem = folders.problem_of_name(name)
				if problem then return results.deliver_later(tools, told, results.failed(problem)) end
				local steps = results.create_operation_sequence()
				-- rclone reports success for MKCOL if the folder already exists.
				look(steps, path .. name, told, function(now)
					if now then return told(there(name)) end
					steps.set_current_operation(dav.mkcol(connection, { href = href(path .. name .. "/") }, function(_, outcome)
						if outcome.discriminator == "answer" then told(results.success(M.subfolder(path .. name .. "/", name)))
						-- RFC 4918, section 9.3.1
						elseif outcome.discriminator == "refused" and outcome.code == "405" then told(there(name))
						else told(outcomes.error_result_from_outcome(outcome, true)) end
					end))
				end)
				return steps.operation
			end,
		})
	end

	return M.folder(options.path, nil)
end
