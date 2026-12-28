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
--   Entry, distinguished by `is`; a snapshot:
--     Operations on an entry apply to exactly what was returned, and fail with "NAME has changed since it was loaded" if something else has its name now. Files must also have the same content. This
--       also holds for entries that were found, added or followed. Looking up the name again before an operation loses this protection
--     told_by: distinguishes this entry from others that may take its place, for code that only has the values, such as a page. "": the server provides nothing to tell them apart, and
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
--   folder.remove_with_contents(subfolder, told): removes recursively, and stops at the first failure; what was already removed is gone. It removes the current content, so with a told_by of
--     "" that can be the content of a different folder
--   folder.find_seen(folder, name, seen, told): as find, but "failed" unless the entry's told_by equals seen. nil: any
--   folder.remove_at(folder, name, seen, told): removes that entry, folders recursively
--   folder.leads_out(path, leads_to): whether a link in the folder `path` ("" or "a/b") leads out of the whole
-- For implementations:
--   folder.problem_of_name(name) -> why a name isn't allowed, or nil
--   The File of a PlacedFile must inform it of each change.
--   folder.subfolder(name, folder, own) -> a Subfolder. own: the fields that a Folder doesn't have
local files = require("files.file")
local results = require("results")

local M = {}

--: local Running = results.Running
--: local Nothing = results.Nothing
--: NewFile = { name = String, content = results.Content(String) }
--: ComingFile = { name = String, size_bytes = Optional(Number) }
--: NewLink = { name = String, leads_to = String }
--: NewPlace = { folder = Folder, name = String }
--: NewPlaceOfFile = { file = files.File, name = String }
--: NewFileWriting = results.Writing(PlacedFile)
--: PlacedFile = { is = "file", is_hidden = Optional(Boolean), told_by = String, name = results.Key(String), file = files.File, is_same_place = Function({ PlacedFile }, { Boolean }), count_places = Optional(Number), remove = Optional(results.Idempotent(results.Destructive(Function({ results.Told(Nothing) }, { Running })))), rename = Optional(Function({ String, results.Told(PlacedFile) }, { Running })), move_to = Optional(Function({ NewPlace, results.Told(PlacedFile) }, { Running })), make_separate = Optional(results.Idempotent(Function({ results.Told(PlacedFile) }, { Running }))) }
--: Folder = { list = results.ReadOnly(Function({ results.Told(results.Part(Entry)) }, { Running })), find_one = results.ReadOnly(Function({ String, results.Told(Optional(Entry)) }, { Running })), add_file = Optional(Function({ NewFile, results.Told(PlacedFile) }, { Running })), add_file_in_pieces = Optional(Function({ ComingFile, results.Told(NewFileWriting) }, { Running })), add_same_file = Optional(Function({ NewPlaceOfFile, results.Told(PlacedFile) }, { Running })), add_folder = Optional(Function({ String, results.Told(Subfolder) }, { Running })), add_link = Optional(Function({ NewLink, results.Told(Link) }, { Running })), follow_changes = Optional(results.ReadOnly(Function({ results.Follower(String) }, { Running }))) }
-- For moving many files at once, as in folders.on_disk's move_all.
--: ToMove = { name = String, mark = String, to_name = String }
--: MovedItem = { name = String, mark = String }
--: Subfolder = { is = "folder", is_hidden = Optional(Boolean), changed_at_unix_seconds = Optional(Number), told_by = String, name = results.Key(String), is_same_as = Function({ Subfolder }, { Boolean }), is_same_place = Function({ Subfolder }, { Boolean }), remove_if_empty = Optional(results.Idempotent(Function({ results.Told(Nothing) }, { Running }))), rename = Optional(Function({ String, results.Told(Subfolder) }, { Running })), move_to = Optional(Function({ NewPlace, results.Told(Subfolder) }, { Running })), list = results.ReadOnly(Function({ results.Told(results.Part(Entry)) }, { Running })), find_one = results.ReadOnly(Function({ String, results.Told(Optional(Entry)) }, { Running })), add_file = Optional(Function({ NewFile, results.Told(PlacedFile) }, { Running })), add_file_in_pieces = Optional(Function({ ComingFile, results.Told(NewFileWriting) }, { Running })), add_same_file = Optional(Function({ NewPlaceOfFile, results.Told(PlacedFile) }, { Running })), add_folder = Optional(Function({ String, results.Told(Subfolder) }, { Running })), add_link = Optional(Function({ NewLink, results.Told(Link) }, { Running })), follow_changes = Optional(results.ReadOnly(Function({ results.Follower(String) }, { Running }))) }
--: extends(Subfolder, Folder)
--: Link = { is = "link", is_hidden = Optional(Boolean), told_by = String, name = results.Key(String), leads_to = String, remove = Optional(results.Idempotent(Function({ results.Told(Nothing) }, { Running }))) }
--: Other = { is = "other", is_hidden = Optional(Boolean), told_by = String, name = results.Key(String), remove = Optional(results.Idempotent(results.Destructive(Function({ results.Told(Nothing) }, { Running })))) }
--: Entry = OneOf(PlacedFile, Subfolder, Link, Other)
-- The fields that only a Subfolder has.
--: InAnother = { is_hidden = Optional(Boolean), changed_at_unix_seconds = Optional(Number), told_by = String, is_same_as = Function({ Subfolder }, { Boolean }), is_same_place = Function({ Subfolder }, { Boolean }), remove_if_empty = Optional(results.Idempotent(Function({ results.Told(Nothing) }, { Running }))), rename = Optional(Function({ String, results.Told(Subfolder) }, { Running })), move_to = Optional(Function({ NewPlace, results.Told(Subfolder) }, { Running })) }

function M.problem_of_name(name)
	--: is(name, String)
	if name == "" or name == "." or name == ".." or name:find("[/%z]") then return ("%q isn't a valid name"):format(name) end
	return nil
end
--: is_function(M.problem_of_name, { String }, { Optional(String) })

function M.subfolder(name, folder, own)
	--: is(name, String)
	--: is(folder, Folder)
	--: is(own, InAnother)
	return { is = "folder", is_hidden = own.is_hidden, changed_at_unix_seconds = own.changed_at_unix_seconds, told_by = own.told_by, name = name, is_same_as = own.is_same_as, is_same_place = own.is_same_place, remove_if_empty = own.remove_if_empty, rename = own.rename, move_to = own.move_to,
		list = folder.list, find_one = folder.find_one, add_file = folder.add_file, add_file_in_pieces = folder.add_file_in_pieces, add_same_file = folder.add_same_file, add_folder = folder.add_folder, add_link = folder.add_link,
		follow_changes = folder.follow_changes }
end
--: is_function(M.subfolder, { String, Folder, InAnother }, { Subfolder })

function M.leads_out(path, leads_to)
	--: is(path, String)
	--: is(leads_to, String)
	if leads_to:sub(1, 1) == "/" then return true end
	local depth = 0
	for _ in path:gmatch("[^/]+") do depth = depth + 1 end
	for part in leads_to:gmatch("[^/]+") do
		if part == ".." then depth = depth - 1 elseif part ~= "." then depth = depth + 1 end
		if depth < 0 then return true end
	end
	return false
end
--: is_function(M.leads_out, { String, String }, { Boolean })

local NOTHING_ADDED = "nothing can be added there"

function M.find(folder, name, told)
	--: is(folder, Folder)
	--: is(name, String)
	--: is(told, results.Told(Entry))
	return folder.find_one(name, function(found)
		if found.is ~= "done" then return told(found) end
		local one = found.value
		told(one and results.done(one) or results.failed(name .. " doesn't exist"))
	end)
end
--: is_function(M.find, { Folder, String, results.Told(Entry) }, { Running })

-- Copies the metadata and properties; next_(losses).
local function add_what_is_known(steps, from, to, next_)
	--: is(steps, results.ProgressingSteps)
	--: is(from, files.File)
	--: is(to, files.File)
	--: is(next_, Function({ List(results.Loss) }, {}))
	local losses = {} --: is(losses, List(results.Loss))
	local function lose(what, why)
		--: is(what, String); is(why, String)
		losses[#losses + 1] = { what = what, why = why }
	end
	-- Last, as the changes before it are changes too.
	local function add_time()
		local at, set = from.changed_at_unix_seconds, to.set_changed_at
		if not at or not set then return next_(losses) end
		steps.now(set(at, function(changed)
			if changed.is == "done" then return next_(losses) end
			lose("the modification time", results.why(changed))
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
		steps.now(set(true, function(changed)
			if changed.is == "done" then return add_time() end
			lose("the executable permission", results.why(changed))
			add_time()
		end))
	end
	local list_properties = from.list_properties
	if not list_properties then return add_program() end
	steps.now(list_properties(function(listed)
		if listed.is ~= "done" then
			lose("its properties", results.why(listed))
			return add_program()
		end
		local left, seen = listed.value, {}
		--: is(seen, Set(String))
		local at = 0
		local function go_on()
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
			steps.now(add(this_property, function(added)
				if added.is == "done" then return go_on() end
				lose("the property " .. name, results.why(added))
				go_on()
			end))
		end
		--: is_function(go_on, {}, {})
		go_on()
	end))
end
--: is_function(add_what_is_known, { results.ProgressingSteps, files.File, files.File, Function({ List(results.Loss) }, {}) }, {})

function M.add_copy(file, place, told)
	--: is(file, files.File)
	--: is(place, NewPlace)
	--: is(told, results.Told(results.WithLosses(PlacedFile)))
	local steps, folder, name = results.steps_with_progress(), place.folder, place.name
	local function there(result)
		--: is(result, results.Result(PlacedFile))
		if result.is ~= "done" then return told(result) end
		add_what_is_known(steps, file, result.value.file, function(losses)
			-- Read again, so that it includes the metadata.
			steps.now(M.find(folder, name, function(found)
				--: is(found, results.Result(Entry))
				if found.is ~= "done" then return told(found) end
				local copy = found.value
				if copy.is ~= "file" or copy.file.size_bytes ~= result.value.file.size_bytes then return told(results.failed(name .. " has changed since it was loaded")) end
				told(results.with_losses(copy, losses))
			end))
		end)
	end
	--: is(there, results.Told(PlacedFile))
	local in_pieces, add_file, size = folder.add_file_in_pieces, folder.add_file, file.size_bytes
	if in_pieces and not (add_file and size and size <= files.PIECE) then
		local writing = files.write_content(file, function(begun) return in_pieces({ name = name, size_bytes = size }, begun) end, there)
		local follow = writing.follow_progress
		if follow then follow(steps.tell_progress) end
		steps.now(writing)
	elseif add_file then
		steps.now(file.read(function(content)
			if content.is ~= "done" then return told(content) end
			steps.now(add_file({ name = name, content = content.value }, there))
		end))
	else steps.now(file.read_part({ from_byte = 0, count_bytes = 1 }, function() told(results.failed(NOTHING_ADDED)) end)) end
	return steps.running
end
--: is_function(M.add_copy, { files.File, NewPlace, results.Told(results.WithLosses(PlacedFile)) }, { Running })

function M.move_by_copying(placed, place, told)
	--: is(placed, PlacedFile)
	--: is(place, NewPlace)
	--: is(told, results.Told(results.WithLosses(PlacedFile)))
	local steps = results.steps_with_progress()
	local copying = M.add_copy(placed.file, place, function(copied)
		if copied.is ~= "done" then return told(copied) end
		local remove = placed.remove
		if not remove then return told(results.failed(placed.name .. " was copied, but the original can't be removed")) end
		steps.now(remove(function(removed)
			if removed.is == "done" then return told(copied) end
			local why = placed.name .. " was copied, but the original wasn't removed: " .. results.why(removed)
			if removed.is == "unclear" then told({ is = "unclear", why = why }) else told(results.failed(why)) end
		end))
	end)
	local follow = copying.follow_progress
	if follow then follow(steps.tell_progress) end
	steps.now(copying)
	return steps.running
end
--: is_function(M.move_by_copying, { PlacedFile, NewPlace, results.Told(results.WithLosses(PlacedFile)) }, { Running })

function M.copy_folder(from_folder, place, most_bytes, told)
	--: is(from_folder, Folder)
	--: is(place, NewPlace)
	--: is(most_bytes, Optional(Number))
	--: is(told, results.Told(results.WithLosses(Subfolder)))
	local steps, losses, count, bytes = results.steps_with_progress(), {}, 0, 0
	--: is(losses, List(results.Loss))
	local function lose(what, why)
		--: is(what, String); is(why, String)
		losses[#losses + 1] = { what = what, why = why }
	end
	-- Limits reading to what remains of most_bytes, because sizes given by archives can be wrong.
	local function limited(file)
		--: is(file, files.File)
		if not most_bytes then return file end
		local limit = most_bytes
		local function read_part(range, part_told)
			--: is(range, files.Range)
			--: is(part_told, results.Told(String))
			return file.read_part(range, function(part)
				if part.is == "done" and bytes + range.from_byte + #part.value > limit then return part_told(results.failed(("it contains more than %.0f bytes"):format(limit))) end
				part_told(part)
			end)
		end
		-- Files of unknown size are read in pieces.
		local own = { is_same_as = file.is_same_as, size_bytes = nil, changed_at_unix_seconds = file.changed_at_unix_seconds, is_program = file.is_program, loses_if_changed = {}, list_properties = file.list_properties, read_part = read_part, read = file.read } --: is(own, files.File)
		own.read = function(content_told) return files.read_whole(own, content_told) end
		return own
	end
	--: is_function(limited, { files.File }, { files.File })
	local function copy(from, to, path, next_)
		--: is(from, Folder)
		--: is(to, Folder)
		--: is(path, String)
		--: is(next_, Function({}, {}))
		steps.now(results.list_all(from.list, function(listed)
			--: is(listed, results.Result(List(Entry)))
			if listed.is ~= "done" then return told(listed) end
			local left = listed.value
			local function go_on()
				if steps.is_stopped() then return told({ is = "stopped" }) end
				local entry = table.remove(left)
				if not entry then return next_() end
				local name = entry.name
				if entry.is == "folder" then
					local add_folder = to.add_folder
					if not add_folder then return told(results.failed(NOTHING_ADDED)) end
					steps.now(add_folder(name, function(made)
						if made.is ~= "done" then return told(made) end
						copy(entry, made.value, path .. name .. "/", go_on)
					end))
				elseif entry.is == "file" then
					steps.now(M.add_copy(limited(entry.file), { folder = to, name = name }, function(copied)
						-- Of thousands of files, which one it was.
						if copied.is == "failed" then return told(results.failed(path .. name .. ": " .. copied.why)) end
						if copied.is ~= "done" then return told(copied) end
						count = count + 1
						bytes = bytes + (copied.value.value.file.size_bytes or 0)
						if (entry.count_places or 1) > 1 then lose(path .. name .. ": its hard links", "each was copied as a separate file") end
						for _, loss in ipairs(copied.value.losses) do lose(path .. name .. ": " .. loss.what, loss.why) end
						steps.tell_progress({ done = count, total = nil, unit = "files" })
						go_on()
					end))
				elseif entry.is == "link" then
					local add_link = to.add_link
					if not add_link or M.leads_out(path, entry.leads_to) then
						lose(path .. name, add_link and "it points outside of the copied folder" or "links aren't supported there")
						return go_on()
					end
					steps.now(add_link({ name = name, leads_to = entry.leads_to }, function(added)
						if added.is ~= "done" then return told(added) end
						go_on()
					end))
				else
					lose(path .. name, "it's neither a file, a folder nor a link")
					go_on()
				end
			end
			--: is_function(go_on, {}, {})
			go_on()
		end))
	end
	--: is_function(copy, { Folder, Folder, String, Function({}, {}) }, {})
	local add_outermost = place.folder.add_folder
	steps.now(from_folder.list(function(first)
		--: is(first, results.Result(results.Part(Entry)))
		if first.is ~= "done" then return told(first) end
		if not add_outermost then return told(results.failed(NOTHING_ADDED)) end
		steps.now(add_outermost(place.name, function(made)
			if made.is ~= "done" then return told(made) end
			copy(from_folder, made.value, "", function() told(results.with_losses(made.value, losses)) end)
		end))
	end))
	return steps.running
end
--: is_function(M.copy_folder, { Folder, NewPlace, Optional(Number), results.Told(results.WithLosses(Subfolder)) }, { Running })

function M.remove_with_contents(subfolder, told)
	--: is(subfolder, Subfolder)
	--: is(told, results.Told(Nothing))
	local steps = results.steps()
	steps.now(results.list_all(subfolder.list, function(listed)
		--: is(listed, results.Result(List(Entry)))
		if listed.is ~= "done" then return told(listed) end
		local left = listed.value
		local function remove_next(result)
			--: is(result, results.Result(Nothing))
			if result.is ~= "done" then return told(result) end
			local entry = table.remove(left)
			local remove = nil
			--: is(remove, Optional(Function({ results.Told(Nothing) }, { Running })))
			if not entry then
				remove = subfolder.remove_if_empty
				if remove then return steps.now(remove(told)) end
			elseif entry.is == "folder" then return steps.now(M.remove_with_contents(entry, remove_next))
			elseif entry.is == "file" then remove = entry.remove
			elseif entry.is == "link" then remove = entry.remove
			else remove = entry.remove end
			if not remove then return told(results.failed("nothing can be removed there")) end
			steps.now(remove(remove_next))
		end
		--: is(remove_next, results.Told(Nothing))
		remove_next(results.nothing)
	end))
	return steps.running
end
--: is_function(M.remove_with_contents, { Subfolder, results.Told(Nothing) }, { Running })

function M.find_seen(folder, name, seen, told)
	--: is(folder, Folder)
	--: is(name, String)
	--: is(seen, Optional(String))
	--: is(told, results.Told(Entry))
	return M.find(folder, name, function(found)
		if found.is == "done" and seen and found.value.told_by ~= seen then return told(results.failed(name .. " has changed since it was loaded")) end
		told(found)
	end)
end
--: is_function(M.find_seen, { Folder, String, Optional(String), results.Told(Entry) }, { Running })

function M.remove_at(folder, name, seen, told)
	--: is(folder, Folder)
	--: is(name, String)
	--: is(seen, Optional(String))
	--: is(told, results.Told(Nothing))
	local steps = results.steps()
	steps.now(M.find_seen(folder, name, seen, function(found)
		if found.is ~= "done" then return told(found) end
		local entry, remove = found.value, nil
		--: is(remove, Optional(Function({ results.Told(Nothing) }, { Running })))
		if entry.is == "folder" then return steps.now(M.remove_with_contents(entry, told))
		elseif entry.is == "file" then remove = entry.remove
		elseif entry.is == "link" then remove = entry.remove
		else remove = entry.remove end
		if not remove then return told(results.failed("nothing can be removed there")) end
		steps.now(remove(told))
	end))
	return steps.running
end
--: is_function(M.remove_at, { Folder, String, Optional(String), results.Told(Nothing) }, { Running })

return M
