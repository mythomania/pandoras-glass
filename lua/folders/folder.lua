-- Folders: named files and folders in a place. Files themselves are described in lua/files/file.lua.
--
--   Folder:
--     list(told): the direct entries, unordered, each name once
--     find_one(name, told): the current Entry with this name, or nil
--     add_file(file, told), add_folder(name, told): fail if the name exists
--     add_file_in_pieces(file, told): the same with a Writing, for large content. size_bytes: nil if unknown, which some implementations refuse because they send it first
--     add_same_file(placed, told): gives a file of this storage another place (a hard link)
--     add_link(link, told): leads_to: relative to this folder, or to the outermost one if it starts with "/". The target needn't exist
--     follow_changes(follower): the names of direct entries that were added, changed or removed. One change can be reported several times, and temporary names of a Writing can appear
--   Entry, distinguished by `discriminator`; a snapshot:
--     Operations on an entry apply to exactly what was returned, and fail with "NAME has changed since it was loaded" if something else has its name now. Files must also have the same content. This
--       also holds for entries that were found, added or followed. Looking up the name again before an operation loses this protection
--     entity_tag: distinguishes this entry from others that may take its place, for code that only has the values, such as a page. "": the server provides nothing to tell them apart, and
--       operations apply to any entry of this kind and name. Implementations document the remaining race conditions
--     is_hidden: the system marks it as one that people aren't to come across, as Windows does; nil: it doesn't. A name that begins with a dot says so by itself
--     "file" and "folder": is_same_place(other): whether both are at the same place, whatever is there now
--       rename(name, told), move_to(place, told): atomic. Fail if the name exists, or if others have changed the file. move_to fails across storages; use move_by_copying there
--     "file": a PlacedFile. file: the File. Changes made through this `file`, or through Files derived from it, don't count as changes by others: remove, rename and move_to still work and
--         return the current file
--       remove(told): removes it from this folder, and deletes the file if this was its only place
--       count_places: the number of places, in any folder; nil if unknown. With several, file.replace is nil, because it could only replace one
--       make_separate(told): gives this place its own copy
--     "folder": also a Folder. changed_at_unix_seconds: when an entry was last added, removed or renamed directly in it; nil if unknown. remove_if_empty(told): fails if it isn't empty. rename, move_to: with its content. is_same_as(other): the same folder, also after it was renamed
--     "link": leads_to: the target as stored. Links are never followed
--     "other": anything else, such as a device
--   A name is a byte string without "/" and "\0", and not "", "." or "..". Folders with further restrictions fail with a reason.
--
-- For any folder. Functions that copy report progress:
--   folder.add_copy(file, place, told): a new file with this content. Can lose properties and the executable flag, and always loses the modification time
--   folder.copy_folder(from, place, most_bytes, told): copies recursively. Can lose links, including all that lead outside, special files, hard links between files, and what add_copy loses.
--     most_bytes: fails before exceeding this; nil: no limit. After a failure, what was copied remains
--   folder.move_by_copying(placed, place, told): copies, then removes. If it's interrupted in between, both exist, and the result is "failed" or "unclear"
--   folder.find(folder, name, told): as find_one, but "failed" if there is none
--   folder.remove_with_contents(subfolder, told): removes recursively, and stops at the first failure; what was already removed is gone. It removes the current content, so with a entity_tag of
--     "" that can be the content of a different folder
--   folder.find_seen(folder, name, seen, told): as find, but "failed" unless the entry's entity_tag equals seen. nil: any
--   folder.remove_at(folder, name, seen, told): removes that entry, folders recursively
--   folder.leads_out(path, leads_to): whether a link in the folder `path` ("" or "a/b") leads out of the whole
-- For implementations:
--   folder.problem_of_name(name) -> why a name isn't allowed, or nil
--   The File of a PlacedFile must inform it of each change.
--   folder.subfolder(name, folder, own) -> a Subfolder. own: the fields that a Folder doesn't have
local files = require("files.file")
local results = require("results")

local M = {}

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: NewFile = { name = String, content = results.Content(String) }
--: ComingFile = { name = String, size_bytes = Optional(Number) }
--: NewLink = { name = String, link_target = String }
--: EntryDestination = { folder = Folder, name = String }
--: NewPlaceOfFile = { file = files.File, name = String }
--: NewFileWriting = results.Writing(PlacedFile)
--: PlacedFile = { discriminator = "file", is_hidden = Optional(Boolean), entity_tag = String, name = results.Key(String), file = files.File, is_same_place = Function({ PlacedFile }, { Boolean }), count_places = Optional(Number), remove = Optional(results.Idempotent(results.Destructive(Function({ results.ResultCallback(Nothing) }, { Running })))), rename = Optional(Function({ String, results.ResultCallback(PlacedFile) }, { Running })), move_to = Optional(Function({ EntryDestination, results.ResultCallback(PlacedFile) }, { Running })), make_separate = Optional(results.Idempotent(Function({ results.ResultCallback(PlacedFile) }, { Running }))) }
--: Folder = { list = results.ReadOnly(Function({ results.ResultCallback(results.ListPage(Entry)) }, { Running })), find_one = results.ReadOnly(Function({ String, results.ResultCallback(Optional(Entry)) }, { Running })), add_file = Optional(Function({ NewFile, results.ResultCallback(PlacedFile) }, { Running })), add_file_in_pieces = Optional(Function({ ComingFile, results.ResultCallback(NewFileWriting) }, { Running })), add_same_file = Optional(Function({ NewPlaceOfFile, results.ResultCallback(PlacedFile) }, { Running })), add_folder = Optional(Function({ String, results.ResultCallback(Subfolder) }, { Running })), add_link = Optional(Function({ NewLink, results.ResultCallback(Link) }, { Running })), follow_changes = Optional(results.ReadOnly(Function({ results.Follower(String) }, { Running }))) }
-- For moving many files at once, as in folders.disk_folder's move_all.
--: ToMove = { name = String, version_tag = String, to_name = String }
--: MovedItem = { name = String, version_tag = String }
--: Subfolder = { discriminator = "folder", is_hidden = Optional(Boolean), changed_at_unix_seconds = Optional(Number), entity_tag = String, name = results.Key(String), is_same_as = Function({ Subfolder }, { Boolean }), is_same_place = Function({ Subfolder }, { Boolean }), remove_if_empty = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))), rename = Optional(Function({ String, results.ResultCallback(Subfolder) }, { Running })), move_to = Optional(Function({ EntryDestination, results.ResultCallback(Subfolder) }, { Running })), list = results.ReadOnly(Function({ results.ResultCallback(results.ListPage(Entry)) }, { Running })), find_one = results.ReadOnly(Function({ String, results.ResultCallback(Optional(Entry)) }, { Running })), add_file = Optional(Function({ NewFile, results.ResultCallback(PlacedFile) }, { Running })), add_file_in_pieces = Optional(Function({ ComingFile, results.ResultCallback(NewFileWriting) }, { Running })), add_same_file = Optional(Function({ NewPlaceOfFile, results.ResultCallback(PlacedFile) }, { Running })), add_folder = Optional(Function({ String, results.ResultCallback(Subfolder) }, { Running })), add_link = Optional(Function({ NewLink, results.ResultCallback(Link) }, { Running })), follow_changes = Optional(results.ReadOnly(Function({ results.Follower(String) }, { Running }))) }
--: extends(Subfolder, Folder)
--: Link = { discriminator = "link", is_hidden = Optional(Boolean), entity_tag = String, name = results.Key(String), link_target = String, remove = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))) }
--: OtherEntry = { discriminator = "other", is_hidden = Optional(Boolean), entity_tag = String, name = results.Key(String), remove = Optional(results.Idempotent(results.Destructive(Function({ results.ResultCallback(Nothing) }, { Running })))) }
--: Entry = OneOf(PlacedFile, Subfolder, Link, OtherEntry)
-- The fields that only a Subfolder has.
--: SubfolderOnlyFields = { is_hidden = Optional(Boolean), changed_at_unix_seconds = Optional(Number), entity_tag = String, is_same_as = Function({ Subfolder }, { Boolean }), is_same_place = Function({ Subfolder }, { Boolean }), remove_if_empty = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))), rename = Optional(Function({ String, results.ResultCallback(Subfolder) }, { Running })), move_to = Optional(Function({ EntryDestination, results.ResultCallback(Subfolder) }, { Running })) }

function M.problem_of_name(name)
	--: is(name, String)
	--: returns(Optional(String))
	if name == "" or name == "." or name == ".." or name:find("[/%z]") then return ("%q isn't a valid name"):format(name) end
	return nil
end

function M.subfolder(name, folder, own)
	--: is(name, String)
	--: is(folder, Folder)
	--: is(own, SubfolderOnlyFields)
	--: returns(Subfolder)
	return { discriminator = "folder", is_hidden = own.is_hidden, changed_at_unix_seconds = own.changed_at_unix_seconds, entity_tag = own.entity_tag, name = name, is_same_as = own.is_same_as, is_same_place = own.is_same_place, remove_if_empty = own.remove_if_empty, rename = own.rename, move_to = own.move_to,
		list = folder.list, find_one = folder.find_one, add_file = folder.add_file, add_file_in_pieces = folder.add_file_in_pieces, add_same_file = folder.add_same_file, add_folder = folder.add_folder, add_link = folder.add_link,
		follow_changes = folder.follow_changes }
end

function M.leads_out(path, leads_to)
	--: is(path, String)
	--: is(leads_to, String)
	--: returns(Boolean)
	if leads_to:sub(1, 1) == "/" then return true end
	local depth = 0
	for _ in path:gmatch("[^/]+") do depth = depth + 1 end
	for part in leads_to:gmatch("[^/]+") do
		if part == ".." then depth = depth - 1 elseif part ~= "." then depth = depth + 1 end
		if depth < 0 then return true end
	end
	return false
end

local NOTHING_ADDED = "nothing can be added there"

function M.get_entry(folder, name, told)
	--: is(folder, Folder)
	--: is(name, String)
	--: is(told, results.ResultCallback(Entry))
	--: returns(Running)
	return folder.find_one(name, function(found)
		if found.discriminator ~= "done" then return told(found) end
		local one = found.value
		told(one and results.success(one) or results.failed(name .. " doesn't exist"))
	end)
end

-- Copies the metadata and properties; next_(losses).
local function add_what_is_known(steps, from, to, next_)
	--: is(steps, results.OperationSequenceWithProgress)
	--: is(from, files.File)
	--: is(to, files.File)
	--: is(next_, Function({ List(results.DataLoss) }, {}))
	--: returns()
	local losses = {} --: is(losses, List(results.DataLoss))
	local function lose(what, why)
		--: is(what, String); is(why, String)
		--: returns()
		losses[#losses + 1] = { lost_item_description = what, reason = why }
	end
	-- Last, as the changes before it are changes too.
	local function add_time()
		local at, set = from.changed_at_unix_seconds, to.set_changed_at
		if not at or not set then return next_(losses) end
		steps.set_current_operation(set(at, function(changed)
			if changed.discriminator == "done" then return next_(losses) end
			lose("the modification time", results.error_message_from_result(changed))
			next_(losses)
		end))
	end
	local function add_program()
		if not from.is_program or to.is_program then return add_time() end
		local set = to.set_is_program
		if not set then
			lose("the executable permission", "not supported there")
			return add_time()
		end
		steps.set_current_operation(set(true, function(changed)
			if changed.discriminator == "done" then return add_time() end
			lose("the executable permission", results.error_message_from_result(changed))
			add_time()
		end))
	end
	local list_properties = from.list_properties
	if not list_properties then return add_program() end
	steps.set_current_operation(list_properties(function(listed)
		if listed.discriminator ~= "done" then
			lose("its properties", results.error_message_from_result(listed))
			return add_program()
		end
		local left, seen = listed.value, {}
		--: is(seen, Set(String))
		local at = 0
		local function go_on()
			--: returns()
			at = at + 1
			local this_property = left[at]
			if not this_property then return add_program() end
			local name = this_property.name
			local add = to.set_property
			if seen[name] then add = to.add_another_property end
			seen[name] = true
			if not add then
				lose("the property " .. name, "not supported there")
				return go_on()
			end
			steps.set_current_operation(add(this_property, function(added)
				if added.discriminator == "done" then return go_on() end
				lose("the property " .. name, results.error_message_from_result(added))
				go_on()
			end))
		end
		go_on()
	end))
end

function M.add_copy(file, place, told)
	--: is(file, files.File)
	--: is(place, EntryDestination)
	--: is(told, results.ResultCallback(results.WithDataLosses(PlacedFile)))
	--: returns(Running)
	local steps, folder, name = results.steps_with_progress(), place.folder, place.name
	local function there(result)
		--: is(result, results.Result(PlacedFile))
		if result.discriminator ~= "done" then return told(result) end
		add_what_is_known(steps, file, result.value.file, function(losses)
			-- Read again, so that it includes the metadata.
			steps.set_current_operation(M.get_entry(folder, name, function(found)
				--: is(found, results.Result(Entry))
				if found.discriminator ~= "done" then return told(found) end
				local copy = found.value
				if copy.discriminator ~= "file" or copy.file.size_bytes ~= result.value.file.size_bytes then return told(results.failed(name .. " has changed since it was loaded")) end
				told(results.with_losses(copy, losses))
			end))
		end)
	end
	--: is(there, results.ResultCallback(PlacedFile))
	local in_pieces, add_file, size = folder.add_file_in_pieces, folder.add_file, file.size_bytes
	if in_pieces and not (add_file and size and size <= files.PIECE) then
		local writing = files.write_content(file, function(begun) return in_pieces({ name = name, size_bytes = size }, begun) end, there)
		local follow = writing.follow_progress
		if follow then follow(steps.report_progress) end
		steps.set_current_operation(writing)
	elseif add_file then
		steps.set_current_operation(file.read(function(content)
			if content.discriminator ~= "done" then return told(content) end
			steps.set_current_operation(add_file({ name = name, content = content.value }, there))
		end))
	else steps.set_current_operation(file.read_part({ from_byte = 0, count_bytes = 1 }, function() told(results.failed(NOTHING_ADDED)) end)) end
	return steps.operation
end

function M.move_by_copying(placed, place, told)
	--: is(placed, PlacedFile)
	--: is(place, EntryDestination)
	--: is(told, results.ResultCallback(results.WithDataLosses(PlacedFile)))
	--: returns(Running)
	local steps = results.steps_with_progress()
	local copying = M.add_copy(placed.file, place, function(copied)
		if copied.discriminator ~= "done" then return told(copied) end
		local remove = placed.remove
		if not remove then return told(results.failed(placed.name .. " was copied, but the original can't be removed")) end
		steps.set_current_operation(remove(function(removed)
			if removed.discriminator == "done" then return told(copied) end
			local why = placed.name .. " was copied, but the original wasn't removed: " .. results.error_message_from_result(removed)
			if removed.discriminator == "unclear" then told({ discriminator = "unclear", error_message = why }) else told(results.failed(why)) end
		end))
	end)
	local follow = copying.follow_progress
	if follow then follow(steps.report_progress) end
	steps.set_current_operation(copying)
	return steps.operation
end

function M.copy_folder(from_folder, place, most_bytes, told)
	--: is(from_folder, Folder)
	--: is(place, EntryDestination)
	--: is(most_bytes, Optional(Number))
	--: is(told, results.ResultCallback(results.WithDataLosses(Subfolder)))
	--: returns(Running)
	local steps, losses, count, bytes = results.steps_with_progress(), {}, 0, 0
	--: is(losses, List(results.DataLoss))
	local function lose(what, why)
		--: is(what, String); is(why, String)
		--: returns()
		losses[#losses + 1] = { lost_item_description = what, reason = why }
	end
	-- Limits reading to what remains of most_bytes, because sizes given by archives can be wrong.
	local function limited(file)
		--: is(file, files.File)
		--: returns(files.File)
		if not most_bytes then return file end
		local limit = most_bytes
		local function read_part(range, part_told)
			--: is(range, files.Range)
			--: is(part_told, results.ResultCallback(String))
			--: returns(Running)
			return file.read_part(range, function(part)
				if part.discriminator == "done" and bytes + range.from_byte + #part.value > limit then return part_told(results.failed(("it contains more than %.0f bytes"):format(limit))) end
				part_told(part)
			end)
		end
		-- Files of unknown size are read in pieces.
		local own = { is_same_as = file.is_same_as, size_bytes = nil, changed_at_unix_seconds = file.changed_at_unix_seconds, is_program = file.is_program, data_losses_on_change = {}, list_properties = file.list_properties, read_part = read_part, read = file.read } --: is(own, files.File)
		own.read = function(content_told) return files.read_whole(own, content_told) end
		return own
	end
	local function copy(from, to, path, next_)
		--: is(from, Folder)
		--: is(to, Folder)
		--: is(path, String)
		--: is(next_, Function({}, {}))
		--: returns()
		steps.set_current_operation(results.list_all(from.list, function(listed)
			--: is(listed, results.Result(List(Entry)))
			if listed.discriminator ~= "done" then return told(listed) end
			local left = listed.value
			local function go_on()
				--: returns()
				if steps.is_stopped() then return told({ discriminator = "stopped" }) end
				local entry = table.remove(left)
				if not entry then return next_() end
				local name = entry.name
				if entry.discriminator == "folder" then
					local add_folder = to.add_folder
					if not add_folder then return told(results.failed(NOTHING_ADDED)) end
					steps.set_current_operation(add_folder(name, function(made)
						if made.discriminator ~= "done" then return told(made) end
						copy(entry, made.value, path .. name .. "/", go_on)
					end))
				elseif entry.discriminator == "file" then
					steps.set_current_operation(M.add_copy(limited(entry.file), { folder = to, name = name }, function(copied)
						-- Of thousands of files, which one it was.
						if copied.discriminator == "failed" then return told(results.failed(path .. name .. ": " .. copied.error_message)) end
						if copied.discriminator ~= "done" then return told(copied) end
						count = count + 1
						bytes = bytes + (copied.value.value.file.size_bytes or 0)
						if (entry.count_places or 1) > 1 then lose(path .. name .. ": its hard links", "each was copied as a separate file") end
						for _, loss in ipairs(copied.value.losses) do lose(path .. name .. ": " .. loss.lost_item_description, loss.reason) end
						steps.report_progress({ completed_count = count, total = nil, unit = "files" })
						go_on()
					end))
				elseif entry.discriminator == "link" then
					local add_link = to.add_link
					if not add_link or M.leads_out(path, entry.link_target) then
						lose(path .. name, add_link and "it points outside of the copied folder" or "links aren't supported there")
						return go_on()
					end
					steps.set_current_operation(add_link({ name = name, link_target = entry.link_target }, function(added)
						if added.discriminator ~= "done" then return told(added) end
						go_on()
					end))
				else
					lose(path .. name, "it's neither a file, a folder nor a link")
					go_on()
				end
			end
			go_on()
		end))
	end
	local add_outermost = place.folder.add_folder
	steps.set_current_operation(from_folder.list(function(first)
		--: is(first, results.Result(results.ListPage(Entry)))
		if first.discriminator ~= "done" then return told(first) end
		if not add_outermost then return told(results.failed(NOTHING_ADDED)) end
		steps.set_current_operation(add_outermost(place.name, function(made)
			if made.discriminator ~= "done" then return told(made) end
			copy(from_folder, made.value, "", function() told(results.with_losses(made.value, losses)) end)
		end))
	end))
	return steps.operation
end

function M.remove_with_contents(subfolder, told)
	--: is(subfolder, Subfolder)
	--: is(told, results.ResultCallback(Nothing))
	--: returns(Running)
	local steps = results.create_operation_sequence()
	steps.set_current_operation(results.list_all(subfolder.list, function(listed)
		--: is(listed, results.Result(List(Entry)))
		if listed.discriminator ~= "done" then return told(listed) end
		local left = listed.value
		local function remove_next(result)
			--: is(result, results.Result(Nothing))
			if result.discriminator ~= "done" then return told(result) end
			local entry = table.remove(left)
			local remove = nil
			--: is(remove, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
			if not entry then
				remove = subfolder.remove_if_empty
				if remove then return steps.set_current_operation(remove(told)) end
			elseif entry.discriminator == "folder" then return steps.set_current_operation(M.remove_with_contents(entry, remove_next))
			elseif entry.discriminator == "file" then remove = entry.remove
			elseif entry.discriminator == "link" then remove = entry.remove
			else remove = entry.remove end
			if not remove then return told(results.failed("nothing can be removed there")) end
			steps.set_current_operation(remove(remove_next))
		end
		--: is(remove_next, results.ResultCallback(Nothing))
		remove_next(results.success_without_value)
	end))
	return steps.operation
end

function M.find_seen(folder, name, seen, told)
	--: is(folder, Folder)
	--: is(name, String)
	--: is(seen, Optional(String))
	--: is(told, results.ResultCallback(Entry))
	--: returns(Running)
	return M.get_entry(folder, name, function(found)
		if found.discriminator == "done" and seen and found.value.entity_tag ~= seen then return told(results.failed(name .. " has changed since it was loaded")) end
		told(found)
	end)
end

function M.remove_at(folder, name, seen, told)
	--: is(folder, Folder)
	--: is(name, String)
	--: is(seen, Optional(String))
	--: is(told, results.ResultCallback(Nothing))
	--: returns(Running)
	local steps = results.create_operation_sequence()
	steps.set_current_operation(M.find_seen(folder, name, seen, function(found)
		if found.discriminator ~= "done" then return told(found) end
		local entry, remove = found.value, nil
		--: is(remove, Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
		if entry.discriminator == "folder" then return steps.set_current_operation(M.remove_with_contents(entry, told))
		elseif entry.discriminator == "file" then remove = entry.remove
		elseif entry.discriminator == "link" then remove = entry.remove
		else remove = entry.remove end
		if not remove then return told(results.failed("nothing can be removed there")) end
		steps.set_current_operation(remove(told))
	end))
	return steps.operation
end

return M
