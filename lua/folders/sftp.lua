-- A folder on another machine, over SFTP (net.sftp).
--
--   sftp_folder({ tools, connection, path }) -> a folder.Folder. path: on the server, "." being where it starts
--
-- What is written goes into a file of another name first, ".NAME.part-..." beside it, and is renamed once all of it is there. If the connection ends
-- just then, that one stays. Another change in the moment between looking and renaming isn't noticed, as the protocol has no way to say
-- "only if". Its times are in whole seconds: a change in the same second that keeps the size isn't noticed either.
local folders = require("folders.folder")
local hash = require("web.hash")
local outcomes = require("services.outcomes")
local results = require("results")
local services = require("net.service")
local sftp = require("services.sftp")

--: Tools = { now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), random = Function({ Number }, { String }) }
--: extends(Tools, results.Tools)
--: Options = { tools = Tools, connection = services.Connection, path = String }
--: local Running = results.Running
--: local Nothing = results.Nothing
--: local Attributes = sftp.ATTRS
--: Names = { oldpath = String, newpath = String }
--: extends(Names, sftp.Rename_takes)
--: extends(Names, sftp.Rename_over_takes)
--: Fail = Function({ results.Trouble }, {})

-- S_IFMT, S_IFDIR and S_IFREG of POSIX: the draft says no more than that `permissions` has them. Below them are the rights.
local KINDS, RIGHTS, FOLDER, FILE = 0x10000, 0x1000, 0x4000, 0x8000

local function kind_of(attributes)
	--: is(attributes, Attributes)
	local permissions = attributes.permissions or FILE
	return permissions % KINDS - permissions % RIGHTS
end
--: is_function(kind_of, { Attributes }, { Number })

return function(options)
	--: is(options, Options)
	local tools, connection = options.tools, options.connection
	local M = {}

	-- Whatever is at a path, as next_ gets it.
	local function look(steps, path, fail, next_)
		--: is(steps, results.Steps)
		--: is(path, String)
		--: is(fail, Fail)
		--: is(next_, Function({ Attributes }, {}))
		steps.now(sftp.lstat(connection, { path = path }, outcomes.expect(false, fail, next_)))
	end

	-- Writes all of it beside its place and then puts it there. attributes: of the file that it replaces, or nil: then nothing may be there.
	local function write(steps, path, name, content, attributes, told)
		--: is(steps, results.Steps)
		--: is(path, String)
		--: is(name, String)
		--: is(content, String)
		--: is(attributes, Optional(Attributes))
		--: is(told, results.Told(folders.File))
		local part = path:sub(1, #path - #name) .. "." .. name:sub(1, 200) .. ".part-" .. hash.hex(tools.random(8))
		local rights = attributes and attributes.permissions and { permissions = attributes.permissions % RIGHTS } or nil
		--: is(rights, Optional(Attributes))
		-- Until it has its name, nothing has happened.
		local function give_up(trouble)
			--: is(trouble, results.Trouble)
			sftp.remove(connection, { filename = part }, function() end)
			told(trouble)
		end
		local function is_there(trouble)
			--: is(trouble, results.Trouble)
			if trouble.is ~= "failed" or attributes then return give_up(trouble) end
			-- What the server says is only "Failure".
			look(steps, path, function() give_up(trouble) end, function() give_up(results.failed("there is something called " .. name .. " already")) end)
		end
		local function done()
			look(steps, path, function() told({ is = "unclear", why = "it was written, but can't be found" }) end, function(now)
				local file = M.file(path, name, now)
				told(results.done(file))
			end)
		end
		local function put_there()
			local names = { oldpath = part, newpath = path } --: is(names, Names)
			if attributes then steps.now(sftp.rename_over(connection, names, outcomes.expect(true, is_there, done)))
			else steps.now(sftp.rename(connection, names, outcomes.expect(true, is_there, done))) end
		end
		steps.now(sftp.put(connection, { path = part, content = content }, outcomes.expect(false, give_up, function()
			if not rights then return put_there() end
			steps.now(sftp.setstat(connection, { path = part, attrs = rights }, outcomes.expect(false, give_up, put_there)))
		end)))
	end

	local function remove(path, told)
		--: is(path, String)
		--: is(told, results.Told(Nothing))
		return sftp.remove(connection, { filename = path }, outcomes.expect(true, told, function() told(results.nothing) end))
	end
	--: is_function(remove, { String, results.Told(Nothing) }, { Running })

	function M.file(path, name, attributes)
		--: is(path, String)
		--: is(name, String)
		--: is(attributes, Attributes)
		local function unless_changed(steps, fail, next_)
			--: is(steps, results.Steps)
			--: is(fail, Fail)
			--: is(next_, Function({}, {}))
			look(steps, path, fail, function(now)
				if kind_of(now) ~= FILE or now.size ~= attributes.size or now.mtime ~= attributes.mtime then fail(results.failed(name .. " was changed since")) else next_() end
			end)
		end
		return {
			is = "file", name = name, size_bytes = attributes.size or 0, changed_at_unix_seconds = attributes.mtime,
			read = function(told)
				return sftp.get(connection, { path = path }, outcomes.expect(false, told, function(content) told(results.done(content)) end))
			end,
			replace = function(content, told)
				local steps = results.steps()
				unless_changed(steps, told, function() write(steps, path, name, content, attributes, told) end)
				return steps.running
			end,
			remove = function(told)
				local steps = results.steps()
				unless_changed(steps, told, function() steps.now(remove(path, told)) end)
				return steps.running
			end,
		}
	end
	--: is_function(M.file, { String, String, Attributes }, { folders.File })

	function M.entry(path, name, attributes)
		--: is(path, String)
		--: is(name, String)
		--: is(attributes, Attributes)
		local kind = kind_of(attributes)
		if kind == FILE then return M.file(path, name, attributes) end
		if kind == FOLDER then return M.subfolder(path, name) end
		return { is = "other", name = name, remove = function(told) return remove(path, told) end }
	end
	--: is_function(M.entry, { String, String, Attributes }, { folders.Entry })

	function M.subfolder(path, name)
		--: is(path, String)
		--: is(name, String)
		local folder = M.folder(path)
		return { is = "folder", name = name, list = folder.list, add_file = folder.add_file, add_folder = folder.add_folder, remove_if_empty = function(told)
			return sftp.rmdir(connection, { path = path }, outcomes.expect(true, told, function() told(results.nothing) end))
		end }
	end
	--: is_function(M.subfolder, { String, String }, { folders.Subfolder })

	function M.folder(path)
		--: is(path, String)
		return {
			list = function(told)
				return sftp.list(connection, { path = path }, outcomes.expect(false, told, function(found)
					--: is(found, List(sftp.List_gives_item))
					local items = {}
					--: is(items, List(folders.Entry))
					for i, one in ipairs(found) do items[i] = M.entry(path .. "/" .. one.filename, one.filename, one.attrs or {}) end
					told(results.part(items, nil))
				end))
			end,
			add_file = function(file, told)
				local problem = folders.problem_of_name(file.name)
				if problem then return results.later(tools, told, results.failed(problem)) end
				local steps = results.steps()
				write(steps, path .. "/" .. file.name, file.name, file.content, nil, told)
				return steps.running
			end,
			add_folder = function(name, told)
				local problem = folders.problem_of_name(name)
				if problem then return results.later(tools, told, results.failed(problem)) end
				local own = path .. "/" .. name
				return sftp.mkdir(connection, { path = own }, outcomes.expect(true, told, function() told(results.done(M.subfolder(own, name))) end))
			end,
		}
	end
	--: is_function(M.folder, { String }, { folders.Folder })

	return M.folder(options.path)
end
