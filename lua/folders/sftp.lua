-- A folder on another machine, over SFTP (net.sftp).
--
--   sftp_folder({ tools, connection, path }) -> a folder.Folder, and at(path) -> the Folder at another path of the same server. path: on the server; "." is the login directory
--     Things are only moved between folders that come from one call: a folder from another call counts as another server
--
-- Writes go to a temporary file ".NAME.part-..." in the same folder, which remains if the connection is lost. SFTP times are in whole seconds, so a change within the same second that keeps
-- the size isn't detected. Changes can't be followed.
-- SFTP has no conditional operations, so an item is renamed to such a temporary name before it's removed, and then checked. If it's another item, it gets its name back. If the connection is
-- lost at that moment, it keeps the temporary name. Renamed items are also checked afterwards. What can't be detected:
--   The protocol has nothing that identifies a folder, so another folder in its place counts as the same (entity_tag). A link to a folder doesn't
--   What others write just before a file is replaced is lost. Avoiding that would require a moment without any file of that name
--   Where the server doesn't allow renaming, a file that appears between checking and removing is removed. Likewise, reading and setting the executable flag can affect a new file
-- To rename without overwriting, OpenSSH links the file to its new name before it removes the old one. For folders it only checks beforehand.
local files = require("files.file")
local folders = require("folders.folder")
local hash = require("web.hash")
local outcomes = require("services.results_from_responses")
local places_of = require("folders.path_locations")
local results = require("results")
local services = require("net.service")
local sftp = require("services.sftp")

--: Tools = { now_ms = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}), random = Function({ Number }, { String }) }
--: extends(Tools, results.EventLoop)
--: Options = { tools = Tools, connection = services.Connection, path = String }
--: local Running = results.Operation
--: local Nothing = results.NoValue
--: local Attributes = sftp.ATTRS
--: Latest = { attributes = Attributes }
--: Names = { oldpath = String, newpath = String }
--: extends(Names, sftp.Rename_takes)
--: extends(Names, sftp.Rename_over_takes)

-- The most bytes in flight.
local PIECE = 8 * 2 ^ 20
-- S_IFMT, S_IFDIR, S_IFREG and S_IFLNK of POSIX, which the draft only says are in `permissions`. The lower bits are the access rights.
local KINDS, RIGHTS, FOLDER, FILE, LINK = 0x10000, 0x1000, 0x4000, 0x8000, 0xA000

local function kind_of(attributes)
	--: is(attributes, Attributes)
	--: returns(Number)
	local permissions = attributes.permissions or FILE
	return permissions % KINDS - permissions % RIGHTS
end

-- Sets the execute bit for user, group and others, each only if it has the read bit.
local function with_program(rights, is_program)
	--: is(rights, Number)
	--: is(is_program, Boolean)
	--: returns(Number)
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
	-- The names under which folders were listed. The outermost has none.
	local names_there = weak_map() --: is(names_there, Map(folders.Folder, String))

	local function look(steps, path, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(path, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Attributes }, {}))
		--: returns()
		steps.set_current_operation(sftp.lstat(connection, { path = path }, outcomes.expect(false, fail, next_)))
	end

	-- Compares everything that the protocol provides.
	local function is_still(now, before)
		--: is(now, Attributes); is(before, Attributes)
		--: returns(Boolean)
		local kind = kind_of(before)
		return kind_of(now) == kind and (kind == FOLDER or now.size == before.size and now.mtime == before.mtime)
	end
	local function entity_tag_from_attributes(attributes)
		--: is(attributes, Attributes)
		--: returns(String)
		local mtime, size = attributes.mtime, attributes.size or 0
		return mtime and ("%.0f %.0f %.0f"):format(kind_of(attributes), size, mtime) or ""
	end
	-- Fails if the item has changed since it was listed.
	local function check_same(steps, path, name, before, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(path, String)
		--: is(name, String)
		--: is(before, Attributes)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		look(steps, path, function(trouble) fail(trouble.discriminator == "failed" and results.failed(name .. " has changed since it was loaded") or trouble) end, function(now)
			if is_still(now, before) then next_() else fail(results.failed(name .. " has changed since it was loaded")) end
		end)
	end
	local function check_free(steps, path, name, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(path, String)
		--: is(name, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		look(steps, path, function(trouble)
			-- "failed" can also have another cause, which the next operation will report.
			if trouble.discriminator == "failed" then next_() else fail(trouble) end
		end, function() fail(results.failed(name .. " already exists")) end)
	end

	-- An unguessable name in the same folder.
	local function part_of(path, name)
		--: is(path, String); is(name, String)
		--: returns(String)
		return path:sub(1, #path - #name) .. "." .. name:sub(1, 200) .. ".part-" .. hash.hex(tools.random(8))
	end
	-- Restores the name of an item that turned out to be a different one.
	local function give_back(steps, from, path, name, told)
		--: is(steps, results.OperationSequence); is(from, String); is(path, String); is(name, String)
		--: is(told, Function({ results.ErrorResult }, {}))
		--: returns()
		steps.set_current_operation(sftp.rename(connection, { oldpath = from, newpath = path }, function(_, outcome)
			told(results.failed(name .. " has changed since it was loaded" .. (outcome.discriminator == "answer" and "" or ". The changed version couldn't be renamed back, and is now called " .. (from:match("[^/]*$") or from))))
		end))
	end

	-- Attributes of an item that was just renamed.
	local function found(steps, path, told, next_)
		--: is(steps, results.OperationSequence)
		--: is(path, String)
		--: is(told, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Attributes }, {}))
		--: returns()
		look(steps, path, function() told({ discriminator = "unclear", error_message = "it was done, but the result can't be found" }) end, next_)
	end

	-- attributes: of the file to replace, or nil if the name must be free. make: creates the result.
	local function beginning(path, name, attributes, make)
		--: is(path, String)
		--: is(name, String)
		--: is(attributes, Optional(Attributes))
		--: is(make, Function({ Attributes }, { T }))
		--: returns(Function({ results.ResultCallback(results.Writing(T)) }, { Running }))
		return function(told)
			local part = part_of(path, name)
			local function check(steps, fail, next_)
				--: is(steps, results.OperationSequence)
				--: is(fail, Function({ results.ErrorResult }, {}))
				--: is(next_, Function({}, {}))
				--: returns()
				if attributes then check_same(steps, path, name, attributes, fail, next_) else check_free(steps, path, name, fail, next_) end
			end
			local rights = attributes and attributes.permissions and { permissions = attributes.permissions % RIGHTS } or nil
			--: is(rights, Optional(Attributes))
			local at = nil
			--: is(at, Optional(Number))
			local function write(piece, wrote)
				--: is(piece, String)
				--: is(wrote, results.ResultCallback(Nothing))
				--: returns(Running)
				return sftp.put(connection, { path = part, content = piece, offset = at }, outcomes.expect(false, wrote, function()
					at = (at or 0) + #piece
					wrote(results.success_without_value)
				end))
			end
			local writing = { write = write, finish = function(finished)
				local steps = results.create_operation_sequence()
				local function done() found(steps, path, finished, function(now) finished(results.success(make(now))) end) end
				local function put_there()
					-- If the name exists, the server only reports "Failure", so it's checked first.
					check(steps, finished, function()
						local names = { oldpath = part, newpath = path } --: is(names, Names)
						if attributes then steps.set_current_operation(sftp.rename_over(connection, names, outcomes.expect(true, finished, done)))
						else steps.set_current_operation(sftp.rename(connection, names, outcomes.expect(true, finished, done))) end
					end)
				end
				local function set_rights()
					if not rights then return put_there() end
					steps.set_current_operation(sftp.setstat(connection, { path = part, attrs = rights }, outcomes.expect(false, finished, put_there)))
				end
				if at then set_rights() else
					steps.set_current_operation(write("", function(result) if result.discriminator == "done" then set_rights() else finished(result) end end))
				end
				return steps.operation
			end, cancel = function(gone)
				return sftp.remove(connection, { filename = part }, function() gone(results.success_without_value) end)
			end } --: is(writing, results.Writing(T))
			local steps = results.create_operation_sequence()
			check(steps, told, function() told(results.success(writing)) end)
			return steps.operation
		end
	end

	-- before: the attributes when it was listed
	local function rename(path, name, before, to, to_name, told, next_)
		--: is(path, String)
		--: is(name, String)
		--: is(before, Attributes)
		--: is(to, String)
		--: is(to_name, String)
		--: is(told, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Attributes }, {}))
		--: returns(Running)
		local problem = folders.problem_of_name(to_name)
		if problem then
			local why = results.failed(problem)
			tools.schedule(function() told(why) end, tools.now_ms())
			return { cancel = function() end }
		end
		local steps = results.create_operation_sequence()
		check_same(steps, path, name, before, told, function()
			check_free(steps, to, to_name, told, function()
				steps.set_current_operation(sftp.rename(connection, { oldpath = path, newpath = to }, outcomes.expect(true, told, function()
					found(steps, to, told, function(now)
						if not is_still(now, before) then return give_back(steps, to, path, name, told) end
						if path ~= to then places.renamed(path, to) end
						next_(now)
					end)
				end)))
			end)
		end)
		return steps.operation
	end
	local THE_FOLDER = { permissions = FOLDER } --: is(THE_FOLDER, Attributes)
	-- begin(path): called once it's certain that the target is a folder of this server, and not a link
	local function into(place, told, begin)
		--: is(place, folders.EntryDestination)
		--: is(told, Function({ results.ErrorResult }, {}))
		--: is(begin, Function({ String }, { Running }))
		--: returns(Running)
		local own, name = places.find_folder_path(place.folder), names_there[place.folder]
		if own and not name then return begin(own .. "/" .. place.name) end
		if own and name then
			local steps = results.create_operation_sequence()
			check_same(steps, own, name, THE_FOLDER, told, function() steps.set_current_operation(begin(own .. "/" .. place.name)) end)
			return steps.operation
		end
		tools.schedule(function() told(results.failed("that folder isn't on this server")) end, tools.now_ms())
		return { cancel = function() end }
	end

	-- For everything but folders. before: the attributes when it was listed
	local function remove(path, name, before, told)
		--: is(path, String); is(name, String)
		--: is(before, Attributes)
		--: is(told, results.ResultCallback(Nothing))
		--: returns(Running)
		local steps, aside = results.create_operation_sequence(), part_of(path, name)
		local function take(from)
			--: is(from, String)
			--: returns()
			steps.set_current_operation(sftp.remove(connection, { filename = from }, outcomes.expect(true, function(trouble)
				if from == path or trouble.discriminator == "unclear" then return told(trouble) end
				steps.set_current_operation(sftp.rename(connection, { oldpath = from, newpath = path }, function() told(trouble) end))
			end, function()
				places.removed(path)
				told(results.success_without_value)
			end)))
		end
		check_same(steps, path, name, before, told, function()
			steps.set_current_operation(sftp.rename(connection, { oldpath = path, newpath = aside }, function(_, outcome)
				if outcome.discriminator == "refused" then return take(path) end
				if outcome.discriminator ~= "answer" then return told(outcomes.error_result_from_outcome(outcome, true)) end
				look(steps, aside, function() told({ discriminator = "unclear", error_message = name .. " wasn't removed, but is now called " .. (aside:match("[^/]*$") or aside) }) end, function(now)
					if is_still(now, before) then take(aside) else give_back(steps, aside, path, name, told) end
				end)
			end))
		end)
		return steps.operation
	end

	-- latest: shared with the PlacedFile, so that it learns of changes made through this file.
	function M.file(path, name, attributes, latest)
		--: is(path, String)
		--: is(name, String)
		--: is(attributes, Attributes)
		--: is(latest, Latest)
		--: returns(files.File)
		local permissions = attributes.permissions
		local function changed(now)
			--: is(now, Attributes)
			--: returns(files.File)
			latest.attributes = now
			return M.file(path, name, now, latest)
		end
		local begin_again = beginning(path, name, attributes, changed)
		return places.file(path, {
			is_same_as = places_of.never, size_bytes = attributes.size or 0, changed_at_unix_seconds = attributes.mtime, is_program = permissions and permissions % 128 >= 64,
			data_losses_on_change = {},
			read = function(told)
				local steps = results.steps_with_progress()
				local problem = files.problem_of_size(attributes.size or 0)
				if problem then return results.deliver_later(tools, told, results.failed(problem)) end
				steps.set_current_operation(sftp.get(connection, { path = path }, outcomes.expect(false, told, function(content) told(results.success(content)) end),
					{ progress = function(done, total) steps.report_progress({ completed_count = done, total = total, unit = "bytes" }) end }))
				return steps.operation
			end,
			read_part = function(range, told)
				local steps = results.create_operation_sequence()
				check_same(steps, path, name, attributes, told, function()
					steps.set_current_operation(sftp.get(connection, { path = path, offset = range.from_byte, count = range.count_bytes }, outcomes.expect(false, told, function(content) told(results.success(content)) end)))
				end)
				return steps.operation
			end,
			replace = function(content, told) return files.write_whole(begin_again, content, PIECE, told) end,
			replace_in_pieces = function(_, told) return begin_again(told) end,
			set_is_program = permissions and function(whether, told)
				local steps = results.create_operation_sequence()
				local attrs = { permissions = with_program(permissions % RIGHTS, whether) } --: is(attrs, Attributes)
				check_same(steps, path, name, attributes, told, function()
					steps.set_current_operation(sftp.setstat(connection, { path = path, attrs = attrs }, outcomes.expect(true, told, function()
						found(steps, path, told, function(now) told(results.success(changed(now))) end)
					end)))
				end)
				return steps.operation
			end,
		})
	end

	function M.placed(path, name, attributes)
		--: is(path, String)
		--: is(name, String)
		--: is(attributes, Attributes)
		--: returns(folders.PlacedFile)
		local beside, latest = path:sub(1, #path - #name), { attributes = attributes }
		--: is(latest, Latest)
		local function renamed(to, to_name, told)
			--: is(to, String)
			--: is(to_name, String)
			--: is(told, results.ResultCallback(folders.PlacedFile))
			--: returns(Running)
			return rename(path, name, latest.attributes, to, to_name, told, function(now) told(results.success(M.placed(to, to_name, now))) end)
		end
		return places.register_placed_file(path, {
			discriminator = "file", entity_tag = entity_tag_from_attributes(attributes), name = name, file = M.file(path, name, attributes, latest), is_same_place = places_of.never,
			remove = function(told) return remove(path, name, latest.attributes, told) end,
			rename = function(to, told) return renamed(beside .. to, to, told) end,
			move_to = function(place, told)
				return into(place, told, function(to) return renamed(to, place.name, told) end)
			end,
		})
	end

	local function link(path, name, attributes, leads_to)
		--: is(path, String)
		--: is(name, String)
		--: is(attributes, Attributes)
		--: is(leads_to, String)
		--: returns(folders.Link)
		return { discriminator = "link", entity_tag = entity_tag_from_attributes(attributes), name = name, link_target = leads_to, remove = function(told) return remove(path, name, attributes, told) end }
	end
	local function other(path, name, attributes)
		--: is(path, String)
		--: is(name, String)
		--: is(attributes, Attributes)
		--: returns(folders.OtherEntry)
		return { discriminator = "other", entity_tag = entity_tag_from_attributes(attributes), name = name, remove = function(told) return remove(path, name, attributes, told) end }
	end

	function M.subfolder(path, name)
		--: is(path, String)
		--: is(name, String)
		--: returns(folders.Subfolder)
		local beside = path:sub(1, #path - #name)
		local function renamed(to, to_name, told)
			--: is(to, String)
			--: is(to_name, String)
			--: is(told, results.ResultCallback(folders.Subfolder))
			--: returns(Running)
			return rename(path, name, THE_FOLDER, to, to_name, told, function() told(results.success(M.subfolder(to, to_name))) end)
		end
		local subfolder = folders.subfolder(name, M.folder(path, name), { entity_tag = "", is_same_as = places_of.never, is_same_place = places_of.never, remove_if_empty = function(told)
			-- The server refuses that for anything else.
			return sftp.rmdir(connection, { path = path }, outcomes.expect(true, told, function()
				places.removed(path)
				told(results.success_without_value)
			end))
		end, rename = function(to, told) return renamed(beside .. to, to, told) end, move_to = function(place, told)
			return into(place, told, function(to) return renamed(to, place.name, told) end)
		end })
		names_there[subfolder] = name
		return places.subfolder(path, subfolder)
	end

	-- name_there: the name under which it was listed; nil: the outermost, which a user chose by path
	function M.folder(path, name_there)
		--: is(path, String)
		--: is(name_there, Optional(String))
		--: returns(folders.Folder)
		-- begin: called once it's certain that a listed folder is still a folder, and not a link.
		local function inside(told, begin)
			--: is(told, Function({ results.ErrorResult }, {}))
			--: is(begin, Function({ results.OperationSequence }, {}))
			--: returns(Running)
			local steps = results.create_operation_sequence()
			if name_there then check_same(steps, path, name_there, THE_FOLDER, told, function() begin(steps) end) else begin(steps) end
			return steps.operation
		end
		local function adding(name)
			--: is(name, String)
			--: returns(Function({ results.ResultCallback(folders.NewFileWriting) }, { Running }))
			local full = path .. "/" .. name
			return beginning(full, name, nil, function(now)
				--: is(now, Attributes)
				return M.placed(full, name, now)
			end)
		end
		return places.folder(path, {
			find_one = function(name, told)
				if folders.problem_of_name(name) then return results.deliver_later(tools, told, results.success(nil)) end
				local full = path .. "/" .. name
				return inside(told, function(steps) steps.set_current_operation(sftp.lstat(connection, { path = full }, function(attributes, outcome)
					if not attributes then return told(outcome.discriminator == "refused" and outcome.code == "NO_SUCH_FILE" and results.success(nil) or outcomes.error_result_from_outcome(outcome, false)) end
					local kind = kind_of(attributes)
					if kind == FILE then return told(results.success(M.placed(full, name, attributes))) end
					if kind == FOLDER then return told(results.success(M.subfolder(full, name))) end
					if kind ~= LINK then return told(results.success(other(full, name, attributes))) end
					steps.set_current_operation(sftp.readlink(connection, { path = full }, outcomes.expect(false, told, function(leads_to)
						told(results.success(link(full, name, attributes, leads_to[1] and leads_to[1].filename or "")))
					end)))
				end)) end)
			end,
			list = function(told)
				local is_over = false
				return inside(told, function(steps) steps.set_current_operation(sftp.list(connection, { path = path }, outcomes.expect(false, told, function(listed)
					--: is(listed, List(sftp.List_gives_item))
					local items, asked, left = {}, {}, 1
					--: is(items, List(folders.Entry)); is(asked, List(Running))
					local function finish(result)
						--: is(result, results.Result(results.ListPage(folders.Entry)))
						--: returns()
						if is_over then return end
						is_over = true
						told(result)
					end
					local function count()
						left = left - 1
						if left == 0 then finish(results.list_page_result(items, nil)) end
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
								-- Refused: it was removed in the meantime.
								if not first and outcome.discriminator ~= "refused" and outcome.discriminator ~= "answer" then return finish(outcomes.error_result_from_outcome(outcome, false)) end
								count()
							end)
						else items[#items + 1] = other(full, name, attributes) end
					end
					steps.set_current_operation({ cancel = function() for _, one in ipairs(asked) do one.cancel() end end })
					count()
				end))) end)
			end,
			add_file = function(file, told)
				local problem = folders.problem_of_name(file.name)
				if problem then return results.deliver_later(tools, told, results.failed(problem)) end
				return inside(told, function(steps) steps.set_current_operation(files.write_whole(adding(file.name), file.content, PIECE, told)) end)
			end,
			add_file_in_pieces = function(file, told)
				local name = file.name
				local problem = folders.problem_of_name(name)
				if problem then return results.deliver_later(tools, told, results.failed(problem)) end
				return inside(told, function(steps) steps.set_current_operation(adding(name)(told)) end)
			end,
			add_folder = function(name, told)
				local problem = folders.problem_of_name(name)
				if problem then return results.deliver_later(tools, told, results.failed(problem)) end
				local own = path .. "/" .. name
				return inside(told, function(steps) steps.set_current_operation(sftp.mkdir(connection, { path = own }, outcomes.expect(true, told, function() told(results.success(M.subfolder(own, name))) end))) end)
			end,
			add_link = function(new, told)
				local problem = folders.problem_of_name(new.name) or (new.link_target == "" or new.link_target:find("%z")) and "the target of the link is invalid"
				if problem then return results.deliver_later(tools, told, results.failed(problem)) end
				local full = path .. "/" .. new.name
				return inside(told, function(steps)
					steps.set_current_operation(sftp.symlink(connection, { linkpath = full, targetpath = new.link_target }, outcomes.expect(true, told, function()
						found(steps, full, told, function(now) told(results.success(link(full, new.name, now, new.link_target))) end)
					end)))
				end)
			end,
		})
	end

	-- The second: other folders of the same server, which it can move things to and from.
	return M.folder(options.path, nil), function(path)
		--: is(path, String)
		return M.folder(path, nil)
	end
end
