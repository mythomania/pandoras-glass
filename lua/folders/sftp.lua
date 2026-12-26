-- A folder on another machine, over SFTP (net.sftp).
--
--   sftp_folder({ tools, connection, path }) -> a folder.Folder. path: on the server, "." being where it starts
--
-- What is written goes into a file of another name first, ".NAME.part-..." beside it, and is renamed once all of it is there. If the connection ends
-- just then, that one stays. Its times are in whole seconds: a change in the same second that keeps the size isn't noticed. Nor does it say what changes.
-- The protocol has no way to say "only if", so what is removed gets such a name first, and what has it by then is looked at: if it's another thing, it gets its own back. If the
-- connection ends just then, it's called that. What is renamed is looked at afterwards, too. What can't be noticed:
--   Of a folder the protocol says nothing that stays the same but that it's one, so another in its place is taken for it (told_by). A link to one isn't
--   What somebody else writes in the moment before a file is replaced is lost. That can't be avoided without a moment in which nothing has the name
--   Where a server lets nobody rename, a file that comes in the moment between looking and removing is removed; and what is read or set to be a program in such a moment is of that file
-- To rename without overwriting, OpenSSH gives a file its second name before it takes the first, and looks before it renames a folder.
local files = require("files.file")
local folders = require("folders.folder")
local hash = require("web.hash")
local outcomes = require("services.outcomes")
local places_of = require("folders.places")
local results = require("results")
local services = require("net.service")
local sftp = require("services.sftp")

--: Tools = { now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), random = Function({ Number }, { String }) }
--: extends(Tools, results.Tools)
--: Options = { tools = Tools, connection = services.Connection, path = String }
--: local Running = results.Running
--: local Nothing = results.Nothing
--: local Attributes = sftp.ATTRS
--: Latest = { attributes = Attributes }
--: Names = { oldpath = String, newpath = String }
--: extends(Names, sftp.Rename_takes)
--: extends(Names, sftp.Rename_over_takes)

-- Bytes that wait in memory at once.
local PIECE = 8 * 2 ^ 20
-- S_IFMT, S_IFDIR, S_IFREG and S_IFLNK of POSIX: the draft says no more than that `permissions` has them. Below them are the rights.
local KINDS, RIGHTS, FOLDER, FILE, LINK = 0x10000, 0x1000, 0x4000, 0x8000, 0xA000

local function kind_of(attributes)
	--: is(attributes, Attributes)
	local permissions = attributes.permissions or FILE
	return permissions % KINDS - permissions % RIGHTS
end
--: is_function(kind_of, { Attributes }, { Number })

-- 0100, 0010 and 0001 of a mode, each of which is only set where 0400 and so on are: who may read it may run it.
local function with_program(rights, is_program)
	--: is(rights, Number)
	--: is(is_program, Boolean)
	local all = 0
	for _, who in ipairs({ 512, 64, 8, 1 }) do
		local own = math.floor(rights / who) % 8
		if who < 512 then own = own - own % 2 + (is_program and own >= 4 and 1 or 0) end
		all = all + who * own
	end
	return all
end

return function(options)
	--: is(options, Options)
	local tools, connection = options.tools, options.connection
	local M = {}
	local places = places_of.new()
	-- What each was listed with. None for the outermost.
	local names_there = weak_map() --: is(names_there, Map(folders.Folder, String))

	-- Whatever is at a path, as next_ gets it.
	local function look(steps, path, fail, next_)
		--: is(steps, results.Steps)
		--: is(path, String)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Attributes }, {}))
		steps.now(sftp.lstat(connection, { path = path }, outcomes.expect(false, fail, next_)))
	end

	-- All that the protocol says about whether it's still that thing.
	local function is_still(now, before)
		--: is(now, Attributes); is(before, Attributes)
		local kind = kind_of(before)
		return kind_of(now) == kind and (kind == FOLDER or now.size == before.size and now.mtime == before.mtime)
	end
	--: is_function(is_still, { Attributes, Attributes }, { Boolean })
	local function told_by(attributes)
		--: is(attributes, Attributes)
		local mtime, size = attributes.mtime, attributes.size or 0
		return mtime and ("%.0f %.0f %.0f"):format(kind_of(attributes), size, mtime) or ""
	end
	-- Fails if it isn't what was listed.
	local function check_same(steps, path, name, before, fail, next_)
		--: is(steps, results.Steps)
		--: is(path, String)
		--: is(name, String)
		--: is(before, Attributes)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({}, {}))
		look(steps, path, function(trouble) fail(trouble.is == "failed" and results.failed(name .. " was changed since") or trouble) end, function(now)
			if is_still(now, before) then next_() else fail(results.failed(name .. " was changed since")) end
		end)
	end
	--: is_function(check_same, { results.Steps, String, String, Attributes, Function({ results.Trouble }, {}), Function({}, {}) }, {})
	-- Fails if something is there.
	local function check_free(steps, path, name, fail, next_)
		--: is(steps, results.Steps)
		--: is(path, String)
		--: is(name, String)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({}, {}))
		look(steps, path, function(trouble)
			-- Among other things that nothing is there. If it's something else, it comes up again with what follows.
			if trouble.is == "failed" then next_() else fail(trouble) end
		end, function() fail(results.failed("there is something called " .. name .. " already")) end)
	end
	--: is_function(check_free, { results.Steps, String, String, Function({ results.Trouble }, {}), Function({}, {}) }, {})

	-- A name that nobody else knows, in the same folder.
	local function part_of(path, name)
		--: is(path, String); is(name, String)
		return path:sub(1, #path - #name) .. "." .. name:sub(1, 200) .. ".part-" .. hash.hex(tools.random(8))
	end
	-- What was taken for another thing gets its name back.
	local function give_back(steps, from, path, name, told)
		--: is(steps, results.Steps); is(from, String); is(path, String); is(name, String)
		--: is(told, Function({ results.Trouble }, {}))
		steps.now(sftp.rename(connection, { oldpath = from, newpath = path }, function(_, outcome)
			told(results.failed(name .. " was changed since" .. (outcome.is == "answer" and "" or ". What had that name is called " .. (from:match("[^/]*$") or from) .. " now")))
		end))
	end
	--: is_function(give_back, { results.Steps, String, String, String, Function({ results.Trouble }, {}) }, {})

	-- Of something that has got a new name just now.
	local function found(steps, path, told, next_)
		--: is(steps, results.Steps)
		--: is(path, String)
		--: is(told, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Attributes }, {}))
		look(steps, path, function() told({ is = "unclear", why = "it was done, but can't be found" }) end, next_)
	end

	-- attributes: of the file that it replaces, or nil: then nothing may be there. make: of what is there then.
	local function beginning(path, name, attributes, make)
		--: is(path, String)
		--: is(name, String)
		--: is(attributes, Optional(Attributes))
		--: is(make, Function({ Attributes }, { T }))
		return function(told)
			local part = part_of(path, name)
			local function check(steps, fail, next_)
				--: is(steps, results.Steps)
				--: is(fail, Function({ results.Trouble }, {}))
				--: is(next_, Function({}, {}))
				if attributes then check_same(steps, path, name, attributes, fail, next_) else check_free(steps, path, name, fail, next_) end
			end
			--: is_function(check, { results.Steps, Function({ results.Trouble }, {}), Function({}, {}) }, {})
			local rights = attributes and attributes.permissions and { permissions = attributes.permissions % RIGHTS } or nil
			--: is(rights, Optional(Attributes))
			local at = nil
			--: is(at, Optional(Number))
			local function write(piece, wrote)
				--: is(piece, String)
				--: is(wrote, results.Told(Nothing))
				return sftp.put(connection, { path = part, content = piece, offset = at }, outcomes.expect(false, wrote, function()
					at = (at or 0) + #piece
					wrote(results.nothing)
				end))
			end
			--: is_function(write, { String, results.Told(Nothing) }, { Running })
			local writing = { write = write, finish = function(finished)
				local steps = results.steps()
				local function done() found(steps, path, finished, function(now) finished(results.done(make(now))) end) end
				local function put_there()
					-- What the server says if there is something is only "Failure", so it's looked for.
					check(steps, finished, function()
						local names = { oldpath = part, newpath = path } --: is(names, Names)
						if attributes then steps.now(sftp.rename_over(connection, names, outcomes.expect(true, finished, done)))
						else steps.now(sftp.rename(connection, names, outcomes.expect(true, finished, done))) end
					end)
				end
				local function set_rights()
					if not rights then return put_there() end
					steps.now(sftp.setstat(connection, { path = part, attrs = rights }, outcomes.expect(false, finished, put_there)))
				end
				if at then set_rights() else
					steps.now(write("", function(result) if result.is == "done" then set_rights() else finished(result) end end))
				end
				return steps.running
			end, give_up = function(gone)
				return sftp.remove(connection, { filename = part }, function() gone(results.nothing) end)
			end } --: is(writing, results.Writing(T))
			local steps = results.steps()
			check(steps, told, function() told(results.done(writing)) end)
			return steps.running
		end
	end
	--: is_function(beginning, { String, String, Optional(Attributes), Function({ Attributes }, { T }) }, { Function({ results.Told(results.Writing(T)) }, { Running }) })

	-- before: what was listed there
	local function rename(path, name, before, to, to_name, told, next_)
		--: is(path, String)
		--: is(name, String)
		--: is(before, Attributes)
		--: is(to, String)
		--: is(to_name, String)
		--: is(told, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Attributes }, {}))
		local problem = folders.problem_of_name(to_name)
		if problem then
			local why = results.failed(problem)
			tools.wake(function() told(why) end, tools.now_ms())
			return { stop = function() end }
		end
		local steps = results.steps()
		check_same(steps, path, name, before, told, function()
			check_free(steps, to, to_name, told, function()
				steps.now(sftp.rename(connection, { oldpath = path, newpath = to }, outcomes.expect(true, told, function()
					found(steps, to, told, function(now)
						if not is_still(now, before) then return give_back(steps, to, path, name, told) end
						if path ~= to then places.renamed(path, to) end
						next_(now)
					end)
				end)))
			end)
		end)
		return steps.running
	end
	--: is_function(rename, { String, String, Attributes, String, String, Function({ results.Trouble }, {}), Function({ Attributes }, {}) }, { Running })
	local THE_FOLDER = { permissions = FOLDER } --: is(THE_FOLDER, Attributes)
	-- begin(path): once it's sure that it's a folder of this server, and not a link to another
	local function into(place, told, begin)
		--: is(place, folders.NewPlace)
		--: is(told, Function({ results.Trouble }, {}))
		--: is(begin, Function({ String }, { Running }))
		local own, name = places.path_of(place.folder), names_there[place.folder]
		if own and not name then return begin(own .. "/" .. place.name) end
		if own and name then
			local steps = results.steps()
			check_same(steps, own, name, THE_FOLDER, told, function() steps.now(begin(own .. "/" .. place.name)) end)
			return steps.running
		end
		tools.wake(function() told(results.failed("that folder isn't on this server")) end, tools.now_ms())
		return { stop = function() end }
	end
	--: is_function(into, { folders.NewPlace, Function({ results.Trouble }, {}), Function({ String }, { Running }) }, { Running })

	-- Anything but a folder. before: what was listed there
	local function remove(path, name, before, told)
		--: is(path, String); is(name, String)
		--: is(before, Attributes)
		--: is(told, results.Told(Nothing))
		local steps, aside = results.steps(), part_of(path, name)
		local function take(from)
			--: is(from, String)
			steps.now(sftp.remove(connection, { filename = from }, outcomes.expect(true, function(trouble)
				if from == path or trouble.is == "unclear" then return told(trouble) end
				steps.now(sftp.rename(connection, { oldpath = from, newpath = path }, function() told(trouble) end))
			end, function()
				places.removed(path)
				told(results.nothing)
			end)))
		end
		check_same(steps, path, name, before, told, function()
			steps.now(sftp.rename(connection, { oldpath = path, newpath = aside }, function(_, outcome)
				if outcome.is == "refused" then return take(path) end
				if outcome.is ~= "answer" then return told(outcomes.trouble(outcome, true)) end
				look(steps, aside, function() told({ is = "unclear", why = name .. " is called " .. (aside:match("[^/]*$") or aside) .. " now, and wasn't removed" }) end, function(now)
					if is_still(now, before) then take(aside) else give_back(steps, aside, path, name, told) end
				end)
			end))
		end)
		return steps.running
	end
	--: is_function(remove, { String, String, Attributes, results.Told(Nothing) }, { Running })

	-- latest: what the PlacedFile goes by, which has to know what was made of its file here.
	function M.file(path, name, attributes, latest)
		--: is(path, String)
		--: is(name, String)
		--: is(attributes, Attributes)
		--: is(latest, Latest)
		local permissions = attributes.permissions
		local function changed(now)
			--: is(now, Attributes)
			latest.attributes = now
			return M.file(path, name, now, latest)
		end
		--: is_function(changed, { Attributes }, { files.File })
		local begin_again = beginning(path, name, attributes, changed)
		return places.file(path, {
			is_same_as = places_of.never, size_bytes = attributes.size or 0, changed_at_unix_seconds = attributes.mtime, is_program = permissions and permissions % 128 >= 64,
			loses_if_changed = {},
			read = function(told)
				local steps = results.steps_with_progress()
				local problem = files.problem_of_size(attributes.size or 0)
				if problem then return results.later(tools, told, results.failed(problem)) end
				steps.now(sftp.get(connection, { path = path }, outcomes.expect(false, told, function(content) told(results.done(content)) end),
					{ progress = function(done, total) steps.tell_progress({ done = done, total = total, unit = "bytes" }) end }))
				return steps.running
			end,
			read_part = function(range, told)
				local steps = results.steps()
				check_same(steps, path, name, attributes, told, function()
					steps.now(sftp.get(connection, { path = path, offset = range.from_byte, count = range.count_bytes }, outcomes.expect(false, told, function(content) told(results.done(content)) end)))
				end)
				return steps.running
			end,
			replace = function(content, told) return files.write_whole(begin_again, content, PIECE, told) end,
			replace_in_pieces = function(_, told) return begin_again(told) end,
			set_is_program = permissions and function(whether, told)
				local steps = results.steps()
				local attrs = { permissions = with_program(permissions % RIGHTS, whether) } --: is(attrs, Attributes)
				check_same(steps, path, name, attributes, told, function()
					steps.now(sftp.setstat(connection, { path = path, attrs = attrs }, outcomes.expect(true, told, function()
						found(steps, path, told, function(now) told(results.done(changed(now))) end)
					end)))
				end)
				return steps.running
			end,
		})
	end
	--: is_function(M.file, { String, String, Attributes, Latest }, { files.File })

	function M.placed(path, name, attributes)
		--: is(path, String)
		--: is(name, String)
		--: is(attributes, Attributes)
		local beside, latest = path:sub(1, #path - #name), { attributes = attributes }
		--: is(latest, Latest)
		local function renamed(to, to_name, told)
			--: is(to, String)
			--: is(to_name, String)
			--: is(told, results.Told(folders.PlacedFile))
			return rename(path, name, latest.attributes, to, to_name, told, function(now) told(results.done(M.placed(to, to_name, now))) end)
		end
		--: is_function(renamed, { String, String, results.Told(folders.PlacedFile) }, { Running })
		return places.placed(path, {
			is = "file", told_by = told_by(attributes), name = name, file = M.file(path, name, attributes, latest), is_same_place = places_of.never,
			remove = function(told) return remove(path, name, latest.attributes, told) end,
			rename = function(to, told) return renamed(beside .. to, to, told) end,
			move_to = function(place, told)
				return into(place, told, function(to) return renamed(to, place.name, told) end)
			end,
		})
	end
	--: is_function(M.placed, { String, String, Attributes }, { folders.PlacedFile })

	local function link(path, name, attributes, leads_to)
		--: is(path, String)
		--: is(name, String)
		--: is(attributes, Attributes)
		--: is(leads_to, String)
		return { is = "link", told_by = told_by(attributes), name = name, leads_to = leads_to, remove = function(told) return remove(path, name, attributes, told) end }
	end
	--: is_function(link, { String, String, Attributes, String }, { folders.Link })
	local function other(path, name, attributes)
		--: is(path, String)
		--: is(name, String)
		--: is(attributes, Attributes)
		return { is = "other", told_by = told_by(attributes), name = name, remove = function(told) return remove(path, name, attributes, told) end }
	end
	--: is_function(other, { String, String, Attributes }, { folders.Other })

	function M.subfolder(path, name)
		--: is(path, String)
		--: is(name, String)
		local beside = path:sub(1, #path - #name)
		local function renamed(to, to_name, told)
			--: is(to, String)
			--: is(to_name, String)
			--: is(told, results.Told(folders.Subfolder))
			return rename(path, name, THE_FOLDER, to, to_name, told, function() told(results.done(M.subfolder(to, to_name))) end)
		end
		--: is_function(renamed, { String, String, results.Told(folders.Subfolder) }, { Running })
		local subfolder = folders.subfolder(name, M.folder(path, name), { told_by = "", is_same_as = places_of.never, is_same_place = places_of.never, remove_if_empty = function(told)
			-- The server refuses that for anything else.
			return sftp.rmdir(connection, { path = path }, outcomes.expect(true, told, function()
				places.removed(path)
				told(results.nothing)
			end))
		end, rename = function(to, told) return renamed(beside .. to, to, told) end, move_to = function(place, told)
			return into(place, told, function(to) return renamed(to, place.name, told) end)
		end })
		names_there[subfolder] = name
		return places.subfolder(path, subfolder)
	end
	--: is_function(M.subfolder, { String, String }, { folders.Subfolder })

	-- name: that it was listed with; nil: the outermost, which somebody chose by its path
	function M.folder(path, name_there)
		--: is(path, String)
		--: is(name_there, Optional(String))
		-- begin: once it's sure that what was listed as a folder is one, and not a link to another.
		local function inside(told, begin)
			--: is(told, Function({ results.Trouble }, {}))
			--: is(begin, Function({ results.Steps }, {}))
			local steps = results.steps()
			if name_there then check_same(steps, path, name_there, THE_FOLDER, told, function() begin(steps) end) else begin(steps) end
			return steps.running
		end
		--: is_function(inside, { Function({ results.Trouble }, {}), Function({ results.Steps }, {}) }, { Running })
		local function adding(name)
			--: is(name, String)
			local full = path .. "/" .. name
			return beginning(full, name, nil, function(now)
				--: is(now, Attributes)
				return M.placed(full, name, now)
			end)
		end
		--: is_function(adding, { String }, { Function({ results.Told(folders.NewFileWriting) }, { Running }) })
		return places.folder(path, {
			find_one = function(name, told)
				if folders.problem_of_name(name) then return results.later(tools, told, results.done(nil)) end
				local full = path .. "/" .. name
				return inside(told, function(steps) steps.now(sftp.lstat(connection, { path = full }, function(attributes, outcome)
					if not attributes then return told(outcome.is == "refused" and outcome.code == "NO_SUCH_FILE" and results.done(nil) or outcomes.trouble(outcome, false)) end
					local kind = kind_of(attributes)
					if kind == FILE then return told(results.done(M.placed(full, name, attributes))) end
					if kind == FOLDER then return told(results.done(M.subfolder(full, name))) end
					if kind ~= LINK then return told(results.done(other(full, name, attributes))) end
					steps.now(sftp.readlink(connection, { path = full }, outcomes.expect(false, told, function(leads_to)
						told(results.done(link(full, name, attributes, leads_to[1] and leads_to[1].filename or "")))
					end)))
				end)) end)
			end,
			list = function(told)
				local is_over = false
				return inside(told, function(steps) steps.now(sftp.list(connection, { path = path }, outcomes.expect(false, told, function(listed)
					--: is(listed, List(sftp.List_gives_item))
					local items, asked, left = {}, {}, 1
					--: is(items, List(folders.Entry)); is(asked, List(Running))
					local function finish(result)
						--: is(result, results.Result(results.Part(folders.Entry)))
						if is_over then return end
						is_over = true
						told(result)
					end
					local function count()
						left = left - 1
						if left == 0 then finish(results.part(items, nil)) end
					end
					for _, one in ipairs(listed) do
						local name, attributes = one.filename, one.attrs or {}
						--: is(attributes, Attributes)
						local full, kind = path .. "/" .. name, kind_of(attributes)
						if kind == FILE then items[#items + 1] = M.placed(full, name, attributes)
						elseif kind == FOLDER then items[#items + 1] = M.subfolder(full, name)
						elseif kind == LINK then
							left = left + 1
							asked[#asked + 1] = sftp.readlink(connection, { path = full }, function(leads_to, outcome)
								local first = leads_to and leads_to[1]
								if first then items[#items + 1] = link(full, name, attributes, first.filename) end
								-- Refused: it was removed since.
								if not first and outcome.is ~= "refused" and outcome.is ~= "answer" then return finish(outcomes.trouble(outcome, false)) end
								count()
							end)
						else items[#items + 1] = other(full, name, attributes) end
					end
					steps.now({ stop = function() for _, one in ipairs(asked) do one.stop() end end })
					count()
				end))) end)
			end,
			add_file = function(file, told)
				local problem = folders.problem_of_name(file.name)
				if problem then return results.later(tools, told, results.failed(problem)) end
				return inside(told, function(steps) steps.now(files.write_whole(adding(file.name), file.content, PIECE, told)) end)
			end,
			add_file_in_pieces = function(file, told)
				local name = file.name
				local problem = folders.problem_of_name(name)
				if problem then return results.later(tools, told, results.failed(problem)) end
				return inside(told, function(steps) steps.now(adding(name)(told)) end)
			end,
			add_folder = function(name, told)
				local problem = folders.problem_of_name(name)
				if problem then return results.later(tools, told, results.failed(problem)) end
				local own = path .. "/" .. name
				return inside(told, function(steps) steps.now(sftp.mkdir(connection, { path = own }, outcomes.expect(true, told, function() told(results.done(M.subfolder(own, name))) end))) end)
			end,
			add_link = function(new, told)
				local problem = folders.problem_of_name(new.name) or (new.leads_to == "" or new.leads_to:find("%z")) and "a link can't lead to that"
				if problem then return results.later(tools, told, results.failed(problem)) end
				local full = path .. "/" .. new.name
				return inside(told, function(steps)
					steps.now(sftp.symlink(connection, { linkpath = full, targetpath = new.leads_to }, outcomes.expect(true, told, function()
						found(steps, full, told, function(now) told(results.done(link(full, new.name, now, new.leads_to))) end)
					end)))
				end)
			end,
		})
	end
	--: is_function(M.folder, { String, Optional(String) }, { folders.Folder })

	return M.folder(options.path, nil)
end
