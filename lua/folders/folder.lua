-- A place with files and folders in it, each with one name, wherever that is. What a file is by itself is lua/files/file.lua.
--
--   Folder:
--     list(told): what is directly in it, in no particular order, and each name once
--     find_one(name, told): the Entry with this name, as it is now, or nil if there is none
--     add_file(file, told): fails if there is something with this name already
--     add_file_in_pieces(file, told): the same with a Writing, for what is too much to have at once. size_bytes: nil if it isn't known; some fail then, as they write it first
--     add_same_file(placed, told): a file that is here somewhere gets one more place, and stays the same file at both (a hard link)
--     add_folder(name, told): fails if the name is there already; it's empty then
--     add_link(link, told): leads_to: from this folder on, or from the outermost if it begins with "/". Nothing has to be there
--     follow_changes(follower): the name of what was added, changed or went directly in it. What it is now, list says. A change that is made in several
--       steps can be told several times. What is told as added can be a name that a Writing has until it's finished
--   What is in it is an Entry, by `is`. Each is as it was when it was told, and isn't changed by what happens later:
--     What is done with one is done to the very thing that was told, and fails if it isn't there any more, whatever has its name by then: "NAME was changed since". For a file, it
--       has to have the same content, too; for a folder it's enough that it's the same one, and that goes for all that is listed in it, found, added and followed, too. Whoever
--       looks for a name again before doing something gives that up, and does it to what is there now
--     told_by: what it's told by from another thing in its place, which has another text there. Whoever has only the values of an Entry and not itself, such as a page, knows by this
--       whether a newer one with its name is still that one. "": the server says nothing by which that could be told, and then what is done with it is done to any of its kind and
--       name. Each impl says what can still happen between looking and doing
--     "file" and "folder": is_same_place(other): whether both are at the same place, whatever is there by now
--       rename(name, told), move_to(place, told): in one step: there is no time at which it's neither here nor there. Fails if something has that name already, or if
--         somebody else has changed the file since. move_to fails for a folder of another place, such as another server; move_by_copying is for that
--     "file": a PlacedFile. file: what is there. What was changed through this very `file`, or through what came of it, isn't somebody else's change: remove, rename and
--         move_to go on with it, and what they tell has the file as it is by then
--       remove(told): takes it out of this folder. The file is gone if it had no other place. Fails if somebody else has changed it since
--       count_places: how many it has, in this folder and in others; nil if nobody knows. If it has several, file.replace is nil, as it could only be replaced at one
--       make_separate(told): this place gets a copy, and so a file of its own
--     "folder": a Folder itself. remove_if_empty(told): fails if there is something in it. rename, move_to: with all that is in it. is_same_as(other): the same folder, also
--       after renaming it here, as with a File
--     "link": leads_to: as it's written, and nothing follows it
--     "other": what is none of that, such as a device
--   A name is bytes, without "/" and "\0", and isn't "", "." or "..". Some folders can't have every name: they fail, and say why.
--
-- What is made of these, for any folder. The Running of all that copies has progress:
--   folder.add_copy(file, place, told): a file with this content. Lost can be that it's a program, and its properties. When it was changed is always lost
--   folder.copy_folder(from, place, most_bytes, told): a folder with all that is in `from`. Lost can be links, also those that lead out of what is copied, what is neither
--     file, folder nor link, that several places had the same file, and what is lost with add_copy. most_bytes: it fails before there is more than that; nil: any amount. What
--     was copied until then stays
--   folder.move_by_copying(placed, place, told): copies, and then removes. It can stop between the two; then both are there, and it's "failed" or "unclear"
--   folder.find(folder, name, told): as find_one, for who needs it: "failed" if there is none
--   folder.remove_with_contents(subfolder, told): removes one after the other, and stops at the first that it can't. Those before are gone then. What is in it is what is there
--     now, so if its told_by is "", that can be what is in another one
--   folder.find_seen(folder, name, seen, told): as find, but "failed" if it isn't what had this told_by when a person saw it. nil: whatever is there
--   folder.remove_at(folder, name, seen, told): removes that, a folder with all that is in it
--   folder.leads_out(path, leads_to): whether a link in the folder `path` of something, "" or "a/b", leads out of it
-- For impls:
--   folder.problem_of_name(name) -> why nothing can be called that, or nil
--   An impl of `file` lets its PlacedFile know what each change has made of it.
--   folder.subfolder(name, folder, own) -> a Subfolder. own: what a Folder doesn't have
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
--: PlacedFile = { is = "file", told_by = String, name = results.Key(String), file = files.File, is_same_place = Function({ PlacedFile }, { Boolean }), count_places = Optional(Number), remove = Optional(results.Idempotent(results.Destructive(Function({ results.Told(Nothing) }, { Running })))), rename = Optional(Function({ String, results.Told(PlacedFile) }, { Running })), move_to = Optional(Function({ NewPlace, results.Told(PlacedFile) }, { Running })), make_separate = Optional(results.Idempotent(Function({ results.Told(PlacedFile) }, { Running }))) }
--: Folder = { list = results.ReadOnly(Function({ results.Told(results.Part(Entry)) }, { Running })), find_one = results.ReadOnly(Function({ String, results.Told(Optional(Entry)) }, { Running })), add_file = Optional(Function({ NewFile, results.Told(PlacedFile) }, { Running })), add_file_in_pieces = Optional(Function({ ComingFile, results.Told(NewFileWriting) }, { Running })), add_same_file = Optional(Function({ NewPlaceOfFile, results.Told(PlacedFile) }, { Running })), add_folder = Optional(Function({ String, results.Told(Subfolder) }, { Running })), add_link = Optional(Function({ NewLink, results.Told(Link) }, { Running })), follow_changes = Optional(results.ReadOnly(Function({ results.Follower(String) }, { Running }))) }
--: Subfolder = { is = "folder", told_by = String, name = results.Key(String), is_same_as = Function({ Subfolder }, { Boolean }), is_same_place = Function({ Subfolder }, { Boolean }), remove_if_empty = Optional(results.Idempotent(Function({ results.Told(Nothing) }, { Running }))), rename = Optional(Function({ String, results.Told(Subfolder) }, { Running })), move_to = Optional(Function({ NewPlace, results.Told(Subfolder) }, { Running })), list = results.ReadOnly(Function({ results.Told(results.Part(Entry)) }, { Running })), find_one = results.ReadOnly(Function({ String, results.Told(Optional(Entry)) }, { Running })), add_file = Optional(Function({ NewFile, results.Told(PlacedFile) }, { Running })), add_file_in_pieces = Optional(Function({ ComingFile, results.Told(NewFileWriting) }, { Running })), add_same_file = Optional(Function({ NewPlaceOfFile, results.Told(PlacedFile) }, { Running })), add_folder = Optional(Function({ String, results.Told(Subfolder) }, { Running })), add_link = Optional(Function({ NewLink, results.Told(Link) }, { Running })), follow_changes = Optional(results.ReadOnly(Function({ results.Follower(String) }, { Running }))) }
--: extends(Subfolder, Folder)
--: Link = { is = "link", told_by = String, name = results.Key(String), leads_to = String, remove = Optional(results.Idempotent(Function({ results.Told(Nothing) }, { Running }))) }
--: Other = { is = "other", told_by = String, name = results.Key(String), remove = Optional(results.Idempotent(results.Destructive(Function({ results.Told(Nothing) }, { Running })))) }
--: Entry = OneOf(PlacedFile, Subfolder, Link, Other)
-- What only a folder has that is in another.
--: InAnother = { told_by = String, is_same_as = Function({ Subfolder }, { Boolean }), is_same_place = Function({ Subfolder }, { Boolean }), remove_if_empty = Optional(results.Idempotent(Function({ results.Told(Nothing) }, { Running }))), rename = Optional(Function({ String, results.Told(Subfolder) }, { Running })), move_to = Optional(Function({ NewPlace, results.Told(Subfolder) }, { Running })) }

function M.problem_of_name(name)
	--: is(name, String)
	if name == "" or name == "." or name == ".." or name:find("[/%z]") then return ("nothing can be called %q"):format(name) end
	return nil
end
--: is_function(M.problem_of_name, { String }, { Optional(String) })

function M.subfolder(name, folder, own)
	--: is(name, String)
	--: is(folder, Folder)
	--: is(own, InAnother)
	return { is = "folder", told_by = own.told_by, name = name, is_same_as = own.is_same_as, is_same_place = own.is_same_place, remove_if_empty = own.remove_if_empty, rename = own.rename, move_to = own.move_to,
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
		told(one and results.done(one) or results.failed("there is nothing called " .. name))
	end)
end
--: is_function(M.find, { Folder, String, results.Told(Entry) }, { Running })

-- Gives the copy what was known about the file: next_(losses).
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
	local function add_program()
		if not from.is_program or to.is_program then return next_(losses) end
		local set = to.set_is_program
		if not set then
			lose("that it's a program", "files there don't have that")
			return next_(losses)
		end
		steps.now(set(true, function(changed)
			if changed.is == "done" then return next_(losses) end
			lose("that it's a program", results.why(changed))
			next_(losses)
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
				lose("the property " .. name, "files there can't have it")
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
			-- As it is with all that.
			steps.now(M.find(folder, name, function(found)
				--: is(found, results.Result(Entry))
				if found.is ~= "done" then return told(found) end
				local copy = found.value
				if copy.is ~= "file" or copy.file.size_bytes ~= result.value.file.size_bytes then return told(results.failed(name .. " was changed since")) end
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
		if not remove then return told(results.failed(placed.name .. " was copied, but nothing can be removed there")) end
		steps.now(remove(function(removed)
			if removed.is == "done" then return told(copied) end
			local why = placed.name .. " was copied, but not removed: " .. results.why(removed)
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
	-- Reads as the file does, but not more than is left: what an archive says of sizes needn't be so.
	local function limited(file)
		--: is(file, files.File)
		if not most_bytes then return file end
		local limit = most_bytes
		local function read_part(range, part_told)
			--: is(range, files.Range)
			--: is(part_told, results.Told(String))
			return file.read_part(range, function(part)
				if part.is == "done" and bytes + range.from_byte + #part.value > limit then return part_told(results.failed(("there are more than %.0f bytes in it"):format(limit))) end
				part_told(part)
			end)
		end
		-- Without a size it's read in pieces.
		local own = { is_same_as = file.is_same_as, size_bytes = nil, is_program = file.is_program, loses_if_changed = {}, list_properties = file.list_properties, read_part = read_part, read = file.read } --: is(own, files.File)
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
						if copied.is ~= "done" then return told(copied) end
						count = count + 1
						bytes = bytes + (copied.value.value.file.size_bytes or 0)
						if (entry.count_places or 1) > 1 then lose(path .. name .. ": that it's the same file as at another place", "it's copied for each") end
						for _, loss in ipairs(copied.value.losses) do lose(path .. name .. ": " .. loss.what, loss.why) end
						steps.tell_progress({ done = count, total = nil, unit = "files" })
						go_on()
					end))
				elseif entry.is == "link" then
					local add_link = to.add_link
					if not add_link or M.leads_out(path, entry.leads_to) then
						lose(path .. name, add_link and "it leads out of what is copied" or "there are no links there")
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
		if found.is == "done" and seen and found.value.told_by ~= seen then return told(results.failed(name .. " was changed since")) end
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
