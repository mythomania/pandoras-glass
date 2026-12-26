-- A folder on a server that speaks WebDAV (net.dav).
--
--   webdav({ tools, connection, path }) -> a folder.Folder. path: on the server, with "/" at both ends, not escaped
--
-- What is written goes into ".NAME.part-..." beside it first and is moved then, as a server may keep the half of something that it didn't get whole.
-- If the connection ends just then, that one stays. A folder gets such a name before it's removed, so that nobody puts something in it after it was looked whether it's empty, as
-- to remove one is to remove all that is in it. If the connection ends just then, it's called that.
-- A file is removed and renamed on the condition that it's still the one with this ETag (If-Match). What can't be noticed:
--   Of a folder most servers say nothing that stays the same but that it's one, so another in its place is taken for it (told_by)
--   There are servers that don't look at that condition, such as rclone, and those that give no ETag, or a weak one, get none. There a file that comes in the moment between looking and removing is
--     removed, and one that is renamed in such a moment gets its name back only if it has another size
--   What somebody else writes in the moment before a file is replaced is lost: the condition for what a MOVE replaces ("If") is refused by some servers, whatever is there
--   Where a server doesn't rename folders, what is put into one between looking and removing is removed, too
-- There's no writing in pieces, as a PUT is one request with all of it, and most servers don't take a part; nor links, programs, or being told of changes.
local dav = require("services.dav")
local files = require("files.file")
local folders = require("folders.folder")
local hash = require("web.hash")
local http = require("net.http")
local outcomes = require("services.outcomes")
local places_of = require("folders.places")
local results = require("results")
local services = require("net.service")

--: Tools = { now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), random = Function({ Number }, { String }) }
--: extends(Tools, results.Tools)
--: Options = { tools = Tools, connection = services.Connection, path = String }
--: local Running = results.Running
--: local Nothing = results.Nothing
-- tag: differs once the content does. etag: that the server can compare, or nil
--: Found = { path = String, is_folder = Boolean, size = Number, changed_at = Optional(Number), tag = String, etag = Optional(String) }
--: Latest = { found = Found }

local PROPERTIES = { prop = { "resourcetype", "getcontentlength", "getlastmodified", "getetag" } }
--: is(PROPERTIES, dav.Propfind_propfind)

local function read(response)
	--: is(response, dav.DAV_response)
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
			-- RFC 9110, section 13.1.1: a weak one is never the same.
			found.etag = etag and etag:sub(1, 1) == '"' and etag or nil
			found.tag = (prop.getetag or "") .. " " .. (prop.getcontentlength or "") .. " " .. (prop.getlastmodified or "")
		end
	end
	return is_there and found or nil
end
--: is_function(read, { dav.DAV_response }, { Optional(Found) })

return function(options)
	--: is(options, Options)
	local tools, connection = options.tools, options.connection
	local M = {}
	local places = places_of.new()

	local function href(path)
		--: is(path, String)
		return http.escape(path, "/")
	end

	-- next_ gets nil if nothing is there.
	local function look(steps, path, fail, next_)
		--: is(steps, results.Steps)
		--: is(path, String)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Optional(Found) }, {}))
		steps.now(dav.propfind(connection, { href = href(path), depth = "0", propfind = PROPERTIES }, function(answer, outcome)
			if outcome.is == "refused" and outcome.code == "404" then return next_(nil) end
			if not answer then return fail(outcomes.trouble(outcome, false)) end
			local response = answer.response and answer.response[1]
			local now = response and read(response)
			-- What it calls itself isn't followed.
			if now then now.path = path end
			next_(now)
		end))
	end

	local function there(name)
		--: is(name, String)
		return results.failed("there is something called " .. name .. " already")
	end

	-- before: what it's to replace, or nil if there has to be nothing. make: of what is there then.
	local function write(path, name, content, before, make, told)
		--: is(path, String)
		--: is(name, String)
		--: is(content, String)
		--: is(before, Optional(Found))
		--: is(make, Function({ Found }, { T }))
		--: is(told, results.Told(T))
		local steps = results.steps()
		local part = path:sub(1, #path - #name) .. "." .. name:sub(1, 200) .. ".part-" .. hash.hex(tools.random(8))
		local function give_up(trouble)
			--: is(trouble, results.Trouble)
			dav.delete(connection, { href = href(part) }, function() end)
			told(trouble)
		end
		local function check(fail, next_)
			--: is(fail, Function({ results.Trouble }, {}))
			--: is(next_, Function({}, {}))
			look(steps, path, fail, function(now)
				if before and (not now or now.is_folder or now.tag ~= before.tag) then return fail(results.failed(name .. " was changed since")) end
				if not before and now then return fail(there(name)) end
				next_()
			end)
		end
		--: is_function(check, { Function({ results.Trouble }, {}), Function({}, {}) }, {})
		local function move()
			steps.now(dav.move(connection, { href = href(part), destination = href(path), overwrite = before and "T" or "F" }, function(answer, outcome)
				if not answer then
					if outcome.is == "refused" and outcome.code == "412" and not before then return give_up(there(name)) end
					return give_up(outcomes.trouble(outcome, true))
				end
				look(steps, path, function() told({ is = "unclear", why = "it was written, but can't be found" }) end, function(now)
					if now then told(results.done(make(now))) else told({ is = "unclear", why = "it was written, but isn't there" }) end
				end)
			end))
		end
		check(told, function()
			steps.now(dav.put(connection, { href = href(part), content = content }, outcomes.expect(false, give_up, function() check(give_up, move) end)))
		end)
		return steps.running
	end
	--: is_function(write, { String, String, String, Optional(Found), Function({ Found }, { T }), results.Told(T) }, { Running })

	local function changed(name)
		--: is(name, String)
		return results.failed(name .. " was changed since")
	end
	-- Whether it's still what was listed, by all that the server says.
	local function is_still(now, before)
		--: is(now, Optional(Found)); is(before, Found)
		return now ~= nil and now.is_folder == before.is_folder and (before.is_folder or now.tag == before.tag)
	end
	--: is_function(is_still, { Optional(Found), Found }, { Boolean })
	-- What was listed as a folder.
	local function the_folder(path)
		--: is(path, String)
		return { path = path, is_folder = true, size = 0, changed_at = nil, tag = "", etag = nil }
	end
	--: is_function(the_folder, { String }, { Found })

	-- before: what was listed there. to: without a "/" at the end
	local function rename(path, name, before, to, to_name, told, next_)
		--: is(path, String)
		--: is(name, String)
		--: is(before, Found)
		--: is(to, String)
		--: is(to_name, String)
		--: is(told, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Found }, {}))
		local problem = folders.problem_of_name(to_name)
		if problem then
			local why = results.failed(problem)
			tools.wake(function() told(why) end, tools.now_ms())
			return { stop = function() end }
		end
		local steps = results.steps()
		look(steps, path, told, function(now)
			if not is_still(now, before) then return told(changed(name)) end
			-- rclone moves a folder over an empty one that is there, whatever `overwrite` says.
			look(steps, to, told, function(other)
				if other then return told(there(to_name)) end
				local target = before.is_folder and to .. "/" or to
				steps.now(dav.move(connection, { href = href(path), destination = href(target), overwrite = "F", ["if-match"] = before.etag }, function(answer, outcome)
					if not answer then
						if outcome.is ~= "refused" or outcome.code ~= "412" then return told(outcomes.trouble(outcome, true)) end
						-- One of the two conditions.
						return look(steps, to, told, function(since) told(since and there(to_name) or changed(name)) end)
					end
					look(steps, target, function() told({ is = "unclear", why = "it was done, but can't be found" }) end, function(moved)
						if not moved then return told({ is = "unclear", why = "it was done, but it isn't there" }) end
						-- Not the tag: nobody says that it stays the same.
						if moved.is_folder ~= before.is_folder or moved.size ~= before.size and not moved.is_folder then
							return steps.now(dav.move(connection, { href = href(target), destination = href(path), overwrite = "F" }, function(_, back)
								told(results.failed(name .. " was changed since" .. (back.is == "answer" and "" or ". What had that name is called " .. to_name .. " now")))
							end))
						end
						places.renamed((path:gsub("/$", "")), to)
						next_(moved)
					end)
				end))
			end)
		end)
		return steps.running
	end
	--: is_function(rename, { String, String, Found, String, String, Function({ results.Trouble }, {}), Function({ Found }, {}) }, { Running })
	-- nil, and `told`, if it's of another server
	local function into(place, told)
		--: is(place, folders.NewPlace)
		--: is(told, Function({ results.Trouble }, {}))
		local own = places.path_of(place.folder)
		if own then return own .. "/" .. place.name end
		tools.wake(function() told(results.failed("that folder isn't on this server")) end, tools.now_ms())
		return nil
	end
	--: is_function(into, { folders.NewPlace, Function({ results.Trouble }, {}) }, { Optional(String) })

	-- latest: what the PlacedFile goes by, which has to know what was made of its file here.
	function M.file(name, found, latest)
		--: is(name, String)
		--: is(found, Found)
		--: is(latest, Latest)
		local path = found.path
		return places.file(path, {
			is_same_as = places_of.never, size_bytes = found.size, changed_at_unix_seconds = found.changed_at, version = found.tag, loses_if_changed = {},
			read = function(told)
				local problem = files.problem_of_size(found.size)
				if problem then return results.later(tools, told, results.failed(problem)) end
				return dav.get(connection, { href = href(path) }, outcomes.expect(false, told, function(answer)
					--: is(answer, dav.Get_gives)
					told(results.done(answer.content or ""))
				end))
			end,
			read_part = function(range, told)
				local steps = results.steps()
				look(steps, path, told, function(now)
					if not now or now.is_folder or now.tag ~= found.tag then return told(results.failed(name .. " was changed since")) end
					local from = range.from_byte
					local count = math.min(range.count_bytes, found.size - from)
					if count <= 0 then return told(results.done("")) end
					steps.now(dav.get(connection, { href = href(path), range = ("bytes=%.0f-%.0f"):format(from, from + count - 1) }, outcomes.expect(false, told, function(answer)
						--: is(answer, dav.Get_gives)
						local content = answer.content or ""
						-- RFC 9110, section 14.2: a server may ignore `range`, and gives all of it then.
						if #content == found.size then content = content:sub(from + 1, from + count) end
						if #content ~= count then return told(results.failed(name .. " was changed since")) end
						told(results.done(content))
					end)))
				end)
				return steps.running
			end,
			replace = function(content, told)
				return write(path, name, content, found, function(now)
					latest.found = now
					return M.file(name, now, latest)
				end, told)
			end,
		})
	end
	--: is_function(M.file, { String, Found, Latest }, { files.File })

	function M.placed(name, found)
		--: is(name, String)
		--: is(found, Found)
		local path, latest = found.path, { found = found }
		--: is(latest, Latest)
		local function renamed(to, to_name, told)
			--: is(to, String)
			--: is(to_name, String)
			--: is(told, results.Told(folders.PlacedFile))
			return rename(path, name, latest.found, to, to_name, told, function(now) told(results.done(M.placed(to_name, now))) end)
		end
		--: is_function(renamed, { String, String, results.Told(folders.PlacedFile) }, { Running })
		return places.placed(path, {
			is = "file", told_by = (found.etag or found.changed_at) and found.tag or "", name = name, file = M.file(name, found, latest), is_same_place = places_of.never,
			rename = function(to, told) return renamed(path:sub(1, #path - #name) .. to, to, told) end,
			move_to = function(place, told)
				local to = into(place, told)
				if not to then return { stop = function() end } end
				return renamed(to, place.name, told)
			end,
			remove = function(told)
				local steps = results.steps()
				look(steps, path, told, function(now)
					if not is_still(now, latest.found) then return told(changed(name)) end
					steps.now(dav.delete(connection, { href = href(path), ["if-match"] = latest.found.etag }, function(_, outcome)
						if outcome.is == "refused" and outcome.code == "412" then return told(changed(name)) end
						if outcome.is ~= "answer" then return told(outcomes.trouble(outcome, true)) end
						places.removed(path)
						told(results.nothing)
					end))
				end)
				return steps.running
			end,
		})
	end
	--: is_function(M.placed, { String, Found }, { folders.PlacedFile })

	-- name_there: that it was listed with; nil: the outermost, which somebody chose by its path
	local function list(path, name_there, told)
		--: is(path, String)
		--: is(name_there, Optional(String))
		--: is(told, results.Told(List(folders.Entry)))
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
			told(results.done(items))
		end))
	end
	--: is_function(list, { String, Optional(String), results.Told(List(folders.Entry)) }, { Running })

	function M.subfolder(path, name)
		--: is(path, String)
		--: is(name, String)
		local function renamed(to, to_name, told)
			--: is(to, String)
			--: is(to_name, String)
			--: is(told, results.Told(folders.Subfolder))
			return rename(path, name, the_folder(path), to, to_name, told, function() told(results.done(M.subfolder(to .. "/", to_name))) end)
		end
		--: is_function(renamed, { String, String, results.Told(folders.Subfolder) }, { Running })
		return places.subfolder((path:gsub("/$", "")), folders.subfolder(name, M.folder(path, name), { told_by = "", is_same_as = places_of.never, is_same_place = places_of.never, remove_if_empty = function(told)
			local steps, part = results.steps(), "." .. name:sub(1, 200) .. ".part-" .. hash.hex(tools.random(8))
			local aside = path:sub(1, -#name - 2) .. part .. "/"
			-- next_: if there is nothing in it. not_so: else
			local function empty(from, not_so, next_)
				--: is(from, String)
				--: is(not_so, Function({ results.Trouble }, {}))
				--: is(next_, Function({}, {}))
				steps.now(list(from, name, function(listed)
					if listed.is ~= "done" then return not_so(listed) end
					if #listed.value > 0 then return not_so(results.failed(name .. " isn't empty")) end
					next_()
				end))
			end
			--: is_function(empty, { String, Function({ results.Trouble }, {}), Function({}, {}) }, {})
			local function delete(from, not_so)
				--: is(from, String)
				--: is(not_so, Function({ results.Trouble }, {}))
				steps.now(dav.delete(connection, { href = href(from) }, function(_, outcome)
					if outcome.is ~= "answer" then return not_so(outcomes.trouble(outcome, true)) end
					places.removed((path:gsub("/$", "")))
					told(results.nothing)
				end))
			end
			--: is_function(delete, { String, Function({ results.Trouble }, {}) }, {})
			local function give_back(trouble)
				--: is(trouble, results.Trouble)
				steps.now(dav.move(connection, { href = href(aside), destination = href(path), overwrite = "F" }, function(_, outcome)
					told(outcome.is == "answer" and trouble or results.failed(results.why(trouble) .. ". It's called " .. part .. " now"))
				end))
			end
			empty(path, told, function()
				steps.now(dav.move(connection, { href = href(path), destination = href(aside), overwrite = "F" }, function(_, outcome)
					if outcome.is == "refused" then return delete(path, told) end
					if outcome.is ~= "answer" then return told(outcomes.trouble(outcome, true)) end
					empty(aside, give_back, function() delete(aside, give_back) end)
				end))
			end)
			return steps.running
		end, rename = function(to, told) return renamed(path:sub(1, -#name - 2) .. to, to, told) end, move_to = function(place, told)
			local to = into(place, told)
			if not to then return { stop = function() end } end
			return renamed(to, place.name, told)
		end }))
	end
	--: is_function(M.subfolder, { String, String }, { folders.Subfolder })

	-- name_there: as with list
	function M.folder(path, name_there)
		--: is(path, String)
		--: is(name_there, Optional(String))
		return places.folder((path:gsub("/$", "")), {
			find_one = function(name, told)
				if folders.problem_of_name(name) then return results.later(tools, told, results.done(nil)) end
				local steps = results.steps()
				look(steps, path .. name, told, function(now)
					if not now and not name_there then return told(results.done(nil)) end
					if not now then
						-- If that folder isn't there any more, nobody knows what is in it.
						return look(steps, path, told, function(own)
							if own and own.is_folder then told(results.done(nil)) else told(changed(name_there or "")) end
						end)
					end
					told(results.done(now.is_folder and M.subfolder(path .. name .. "/", name) or M.placed(name, now)))
				end)
				return steps.running
			end,
			list = function(told)
				return list(path, name_there, function(listed)
					if listed.is == "done" then told(results.part(listed.value, nil)) else told(listed) end
				end)
			end,
			add_file = function(file, told)
				local problem = folders.problem_of_name(file.name)
				if problem then return results.later(tools, told, results.failed(problem)) end
				return write(path .. file.name, file.name, file.content, nil, function(now) return M.placed(file.name, now) end, told)
			end,
			add_folder = function(name, told)
				local problem = folders.problem_of_name(name)
				if problem then return results.later(tools, told, results.failed(problem)) end
				local steps = results.steps()
				-- rclone answers MKCOL as if it had made one that is there already.
				look(steps, path .. name, told, function(now)
					if now then return told(there(name)) end
					steps.now(dav.mkcol(connection, { href = href(path .. name .. "/") }, function(_, outcome)
						if outcome.is == "answer" then told(results.done(M.subfolder(path .. name .. "/", name)))
						-- RFC 4918, section 9.3.1
						elseif outcome.is == "refused" and outcome.code == "405" then told(there(name))
						else told(outcomes.trouble(outcome, true)) end
					end))
				end)
				return steps.running
			end,
		})
	end
	--: is_function(M.folder, { String, Optional(String) }, { folders.Folder })

	return M.folder(options.path, nil)
end
