-- A folder that Pijul keeps the versions of.
--
--   pijul_repository({ tools, program, place, folder, identity, environment }) -> a repository.Repository. program: pijul, as linux.commands opens it.
--     place: where to run it, with write access, and folder: the same as a folder.Folder. It's the outermost of the repository. identity: the name of
--     that whose versions these are, which Pijul has to know. environment: what Pijul needs for it, such as "SSH_AUTH_SOCK=..."
--
-- Pijul keeps changes, not versions: a version is the state after one of them. It can't make the files as they were in a state, but it can
-- write an archive of it. So bring_back makes the files that differ through `folder`, and that can't make links or programs: if one of them
-- differs, it fails. A description comes back with one empty line after the first.
local commands = require("linux.commands")
local folders = require("folders.folder")
local json = require("web.json")
local keeping = require("repositories.keeping")
local net_http = require("net.http")
local pijul = require("commands.made.pijul")
local places = require("commands.places")
local results = require("results")
local running = require("repositories.running")
local schema = require("net.schema")
local tar = require("repositories.tar")
local times = require("services.times")

--: Tools = { now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), decoder = Function({}, { net_http.Decoder }) }
--: extends(Tools, results.Tools)
--: Options = { tools = Tools, program = commands.Program, place = places.Place, folder = folders.Folder, identity = String, environment = List(String) }
--: local Steps = results.Steps
--: Fail = Function({ results.Trouble }, {})
--: Files = Map(String, tar.Entry)

local HIDDEN, ARCHIVE = ".pijul", "version-to-bring-back"

return function(options)
	--: is(options, Options)
	local folder = options.folder
	local runner = running.new({ tools = options.tools, program = options.program, place = options.place, is_busy = function() return false end, environment = options.environment })
	-- What is in the two states that are dealt with now: the newest, and the one to bring back.
	local newest, wanted = "", ""
	local states = {}
	--: is(states, Map(String, Files))

	-- What has this name in a folder, or nil.
	local function find(steps, at, name, fail, next_)
		--: is(steps, Steps)
		--: is(at, folders.Folder)
		--: is(name, String)
		--: is(fail, Fail)
		--: is(next_, Function({ Optional(folders.Entry) }, {}))
		steps.now(results.list_all(at.list, function(listed)
			--: is(listed, results.Result(List(folders.Entry)))
			if listed.is ~= "done" then return fail(listed) end
			for _, one in ipairs(listed.value) do if one.name == name then return next_(one) end end
			next_(nil)
		end))
	end
	local function log(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Fail)
		--: is(next_, Function({ List(keeping.Found) }, {}))
		running.look(runner, steps, pijul.log.call({ pijul.log.output_format("json"), pijul.log.state(), pijul.log.description() }), fail, function(output)
			local all = {}
			--: is(all, List(keeping.Found))
			for _, one in ipairs(schema.items((json.read(output))) or {}) do
				local fields = schema.fields(one)
				local id, authors = schema.text(fields and fields.state), schema.items(fields and fields.authors) or {}
				if not fields or not id then return fail(results.failed("pijul told something else than its log")) end
				local first, more = schema.text(fields.message) or "", schema.text(fields.description) or ""
				-- Nobody made the one that every repository begins with.
				if #authors > 0 or first ~= "" then
					all[#all + 1] = { id = id, author_name = (schema.text(authors[1]) or ""):gsub(" <[^<>]*>$", ""):gsub(" %(.*%)$", ""), description = first .. (more ~= "" and "\n\n" .. more or ""),
						saved_at_unix_seconds = times.seconds(schema.text(fields.timestamp) or "") or 0 }
				end
			end
			next_(all)
		end)
	end
	local function look(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Fail)
		--: is(next_, Function({ Boolean }, {}))
		running.look(runner, steps, pijul.status.call({ pijul.status.output_format("json") }), fail, function(output)
			local fields = schema.fields((json.read(output)))
			local changes, untracked = schema.items(fields and fields.changes), schema.items(fields and fields.untracked)
			if not changes or not untracked then return fail(results.failed("pijul told something else than what has changed")) end
			next_(#changes > 0 or #untracked > 0)
		end)
	end

	-- All files of a state, into `states`.
	local function read(steps, id, fail, next_)
		--: is(steps, Steps)
		--: is(id, String)
		--: is(fail, Fail)
		--: is(next_, Function({}, {}))
		running.look(runner, steps, pijul.archive.call({ pijul.archive.state(id), pijul.archive.o(HIDDEN .. "/" .. ARCHIVE) }), fail, function()
			find(steps, folder, HIDDEN, fail, function(hidden)
				if not hidden or hidden.is ~= "folder" then return fail(results.failed("there is no " .. HIDDEN .. " in the folder")) end
				find(steps, hidden, ARCHIVE .. ".tar.gz", fail, function(archive)
					if not archive or archive.is ~= "file" then return fail(results.failed("pijul hasn't written the version")) end
					steps.now(archive.read(function(content)
						if content.is ~= "done" then return fail(content) end
						steps.now(archive.remove(function(removed)
							if removed.is ~= "done" then return fail(removed) end
							local parts, unpacker, files = {}, options.tools.decoder(), {}
							--: is(parts, List(String)); is(files, Files)
							local ok, why = unpacker:push(content.value, function(part) parts[#parts + 1] = part end)
							if ok then ok, why = unpacker:finish() end
							if not ok then return fail(results.failed("the version can't be unpacked: " .. (why or ""))) end
							local all, trouble = tar.read(table.concat(parts))
							if not all then return fail(results.failed("the version can't be read: " .. (trouble or ""))) end
							for _, one in ipairs(all) do files[one.path] = one end
							states[id] = files
							next_()
						end))
					end))
				end)
			end)
		end)
	end
	-- What differs between the two states, sorted.
	local function differing()
		local before, after, paths = states[newest] or {}, states[wanted] or {}, {}
		--: is(paths, List(String))
		for path, one in pairs(before) do
			local other = after[path]
			if not other or other.is ~= one.is or other.content ~= one.content or other.can_run ~= one.can_run then paths[#paths + 1] = path end
		end
		for path in pairs(after) do if not before[path] then paths[#paths + 1] = path end end
		table.sort(paths)
		return paths
	end
	--: is_function(differing, {}, { List(String) })

	-- Makes what is at `path` below `at` this content, or takes it away, and the folders that are empty then.
	local function set(steps, at, path, content, fail, next_)
		--: is(steps, Steps)
		--: is(at, folders.Folder)
		--: is(path, String)
		--: is(content, Optional(String))
		--: is(fail, Fail)
		--: is(next_, Function({}, {}))
		local first, rest = path:match("^([^/]+)/(.+)$")
		local name = first or path
		local function heard(result)
			--: is(result, results.Result(folders.File))
			if result.is == "done" then next_() else fail(result) end
		end
		local function gone(result)
			--: is(result, results.Result(results.Nothing))
			if result.is == "done" then next_() else fail(result) end
		end
		find(steps, at, name, fail, function(entry)
			if rest then
				local function inside(folder_there)
					--: is(folder_there, folders.Subfolder)
					set(steps, folder_there, rest, content, fail, function()
						if content then return next_() end
						steps.now(results.list_all(folder_there.list, function(left)
							--: is(left, results.Result(List(folders.Entry)))
							if left.is ~= "done" then return fail(left) end
							if #left.value > 0 then return next_() end
							steps.now(folder_there.remove_if_empty(gone))
						end))
					end)
				end
				if entry and entry.is == "folder" then return inside(entry) end
				if entry then return fail(results.failed(name .. " is in the way")) end
				if not content then return next_() end
				return steps.now(at.add_folder(name, function(made)
					if made.is == "done" then inside(made.value) else fail(made) end
				end))
			end
			if not entry then
				if content then return steps.now(at.add_file({ name = name, content = content }, heard)) end
				return next_()
			end
			if entry.is ~= "file" then return fail(results.failed(name .. " is in the way")) end
			if content then steps.now(entry.replace(content, heard)) else steps.now(entry.remove(gone)) end
		end)
	end
	--: is_function(set, { Steps, folders.Folder, String, Optional(String), Fail, Function({}, {}) }, {})

	return keeping(runner, folder, {
		log = function(steps, from, count, fail, next_)
			log(steps, fail, function(all)
				local found, has_begun = {}, from == nil
				--: is(found, List(keeping.Found))
				for _, one in ipairs(all) do
					has_begun = has_begun or one.id == from
					if has_begun and #found < count then found[#found + 1] = one end
				end
				next_(found)
			end)
		end,
		look = look,
		check = function(steps, id, fail, next_)
			log(steps, fail, function(all)
				states, newest, wanted = {}, all[1] and all[1].id or "", id
				read(steps, newest, fail, function() read(steps, wanted, fail, function()
					for _, path in ipairs(differing()) do
						local before, after = (states[newest] or {})[path], (states[wanted] or {})[path]
						for _, one in ipairs({ before or after, after or before }) do
							if one.is ~= "file" then return fail(results.failed(path .. " is a link, which this can't make or take away")) end
						end
						if after and after.can_run ~= (before ~= nil and before.can_run) then return fail(results.failed(path .. " can be run as a program in only one of the versions, which this can't change")) end
					end
					next_()
				end) end)
			end)
		end,
		files = function(_, id, _, next_)
			local paths = {}
			--: is(paths, List(String))
			for path in pairs(states[id] or {}) do paths[#paths + 1] = path end
			next_(paths)
		end,
		restore = function(steps, id, fail, next_)
			local files, left = states[id] or {}, differing()
			-- Those that go are first, as a folder can take the place of a file.
			table.sort(left, function(a, b)
				local is_gone, is_other_gone = files[a] == nil, files[b] == nil
				if is_gone ~= is_other_gone then return is_gone end
				return a < b
			end)
			local function go_on()
				local path = table.remove(left, 1)
				if not path then return next_() end
				set(steps, folder, path, files[path] and files[path].content, fail, go_on)
			end
			--: is_function(go_on, {}, {})
			go_on()
		end,
		save = function(steps, description, fail, next_)
			running.run(runner, steps, pijul.add.call({ pijul.add.recursive(), pijul.add.text(".") }), fail, function()
				-- In one word, as pijul doesn't take a value of its own that begins with "-".
				running.run(runner, steps, pijul.record.call({ pijul.record.all(), pijul.record.identity(options.identity), pijul.record.raw("--message=" .. description) }), fail, function() next_() end)
			end)
		end,
	})
end
