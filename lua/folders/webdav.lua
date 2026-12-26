-- A folder on a server that speaks WebDAV (net.dav).
--
--   webdav({ tools, connection, path }) -> a folder.Folder. path: on the server, with "/" at both ends, not escaped
--
-- What is written goes into ".NAME.part-..." beside it first and is moved then, as a server may keep the half of something that it didn't get whole.
-- If the connection ends just then, that one stays. Two things can't be asked of every server in one step: another change of a file in the
-- moment between looking and moving isn't noticed, and what somebody else puts into a folder between looking whether it's empty and
-- removing it is removed, too.
local dav = require("services.dav")
local folders = require("folders.folder")
local hash = require("web.hash")
local http = require("net.http")
local outcomes = require("services.outcomes")
local results = require("results")
local services = require("net.service")

--: Tools = { now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), random = Function({ Number }, { String }) }
--: extends(Tools, results.Tools)
--: Options = { tools = Tools, connection = services.Connection, path = String }
--: local Running = results.Running
--: local Nothing = results.Nothing
--: Fail = Function({ results.Trouble }, {})
-- tag: differs once the content does.
--: Found = { path = String, is_folder = Boolean, size = Number, changed_at = Optional(Number), tag = String }

local PROPERTIES = { prop = { "resourcetype", "getcontentlength", "getlastmodified", "getetag" } }
--: is(PROPERTIES, dav.Propfind_propfind)

local function read(response)
	--: is(response, dav.DAV_response)
	local href = response.href and response.href[1]
	if not href then return nil end
	local found = { path = http.unescape((href:gsub("^%a[%w+.-]*://[^/]*", ""))), is_folder = false, size = 0, changed_at = nil, tag = "" }
	--: is(found, Found)
	local is_there = false
	for _, some in ipairs(response.propstat or {}) do
		if some.status:find(" 2%d%d") then
			local prop = some.prop
			is_there = true
			found.is_folder = prop.resourcetype ~= nil and prop.resourcetype.collection ~= nil
			found.size = tonumber(prop.getcontentlength or "") or 0
			found.changed_at = http.seconds(prop.getlastmodified or "")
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

	local function href(path)
		--: is(path, String)
		return http.escape(path, "/")
	end

	-- next_ gets nil if nothing is there.
	local function look(steps, path, fail, next_)
		--: is(steps, results.Steps)
		--: is(path, String)
		--: is(fail, Fail)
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

	-- before: what it's to replace, or nil if there has to be nothing.
	local function write(path, name, content, before, told)
		--: is(path, String)
		--: is(name, String)
		--: is(content, String)
		--: is(before, Optional(Found))
		--: is(told, results.Told(folders.File))
		local steps = results.steps()
		local part = path:sub(1, #path - #name) .. "." .. name:sub(1, 200) .. ".part-" .. hash.hex(tools.random(8))
		local function give_up(trouble)
			--: is(trouble, results.Trouble)
			dav.delete(connection, { href = href(part) }, function() end)
			told(trouble)
		end
		local function check(fail, next_)
			--: is(fail, Fail)
			--: is(next_, Function({}, {}))
			look(steps, path, fail, function(now)
				if before and (not now or now.is_folder or now.tag ~= before.tag) then return fail(results.failed(name .. " was changed since")) end
				if not before and now then return fail(there(name)) end
				next_()
			end)
		end
		--: is_function(check, { Fail, Function({}, {}) }, {})
		local function move()
			steps.now(dav.move(connection, { href = href(part), destination = href(path), overwrite = before and "T" or "F" }, function(answer, outcome)
				if not answer then
					if outcome.is == "refused" and outcome.code == "412" and not before then return give_up(there(name)) end
					return give_up(outcomes.trouble(outcome, true))
				end
				look(steps, path, function() told({ is = "unclear", why = "it was written, but can't be found" }) end, function(now)
					if now then told(results.done(M.file(name, now))) else told({ is = "unclear", why = "it was written, but isn't there" }) end
				end)
			end))
		end
		check(told, function()
			steps.now(dav.put(connection, { href = href(part), content = content }, outcomes.expect(false, give_up, function() check(give_up, move) end)))
		end)
		return steps.running
	end
	--: is_function(write, { String, String, String, Optional(Found), results.Told(folders.File) }, { Running })

	local function remove(path, told)
		--: is(path, String)
		--: is(told, results.Told(Nothing))
		return dav.delete(connection, { href = href(path) }, function(_, outcome)
			if outcome.is == "answer" then told(results.nothing) else told(outcomes.trouble(outcome, true)) end
		end)
	end
	--: is_function(remove, { String, results.Told(Nothing) }, { Running })

	function M.file(name, found)
		--: is(name, String)
		--: is(found, Found)
		local path = found.path
		return {
			is = "file", name = name, size_bytes = found.size, changed_at_unix_seconds = found.changed_at,
			read = function(told)
				return dav.get(connection, { href = href(path) }, outcomes.expect(false, told, function(answer)
					--: is(answer, dav.Get_gives)
					told(results.done(answer.content or ""))
				end))
			end,
			replace = function(content, told) return write(path, name, content, found, told) end,
			remove = function(told)
				local steps = results.steps()
				look(steps, path, told, function(now)
					if not now or now.is_folder or now.tag ~= found.tag then return told(results.failed(name .. " was changed since")) end
					steps.now(remove(path, told))
				end)
				return steps.running
			end,
		}
	end
	--: is_function(M.file, { String, Found }, { folders.File })

	local function list(path, told)
		--: is(path, String)
		--: is(told, results.Told(List(folders.Entry)))
		return dav.propfind(connection, { href = href(path), depth = "1", propfind = PROPERTIES }, outcomes.expect(false, told, function(answer)
			--: is(answer, dav.DAV_multistatus)
			local items = {}
			--: is(items, List(folders.Entry))
			for _, response in ipairs(answer.response or {}) do
				local found = read(response)
				local name = found and found.path:sub(1, #path) == path and found.path:sub(#path + 1):match("^([^/]+)/?$")
				if found and name then items[#items + 1] = found.is_folder and M.subfolder(path .. name .. "/", name) or M.file(name, found) end
			end
			told(results.done(items))
		end))
	end
	--: is_function(list, { String, results.Told(List(folders.Entry)) }, { Running })

	function M.subfolder(path, name)
		--: is(path, String)
		--: is(name, String)
		local folder = M.folder(path)
		return { is = "folder", name = name, list = folder.list, add_file = folder.add_file, add_folder = folder.add_folder, remove_if_empty = function(told)
			local steps = results.steps()
			-- To delete one is to delete all that is in it.
			steps.now(list(path, function(listed)
				if listed.is ~= "done" then return told(listed) end
				if #listed.value > 0 then return told(results.failed(name .. " isn't empty")) end
				steps.now(remove(path, told))
			end))
			return steps.running
		end }
	end
	--: is_function(M.subfolder, { String, String }, { folders.Subfolder })

	function M.folder(path)
		--: is(path, String)
		return {
			list = function(told)
				return list(path, function(listed)
					if listed.is == "done" then told(results.part(listed.value, nil)) else told(listed) end
				end)
			end,
			add_file = function(file, told)
				local problem = folders.problem_of_name(file.name)
				if problem then return results.later(tools, told, results.failed(problem)) end
				return write(path .. file.name, file.name, file.content, nil, told)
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
		}
	end
	--: is_function(M.folder, { String }, { folders.Folder })

	return M.folder(options.path)
end
