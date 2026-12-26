-- A place with files and folders in it, wherever that is.
--
--   Folder:
--     list(told): what is directly in it, in no particular order
--     add_file(file, told): fails if there is something with this name already
--     add_file_in_pieces(name, told): the same with a Writing, for what is too much to have at once
--     add_folder(name, told): fails for the same reason; it's empty then
--     add_link(link, told): leads_to: from this folder on, or from the outermost if it begins with "/". Nothing has to be there
--     follow_changes(follower): the name of what was added, changed or went directly in it. What it is now, list says. A change that is made in several
--       steps can be told several times. What is told as added can be a name that a Writing has until it's finished
--   What is in it is an Entry, by `is`. Each is as it was when it was told, and isn't changed by what happens later:
--     "file" and "folder": is_same_as(other): whether both are at the same place here, one of them perhaps as it was before. What was renamed is at another
--     "file": size_bytes. changed_at_unix_seconds: nil if nobody knows. is_program: whether it can be run; nil: files here don't have that
--       read(told): the whole content, as it is now
--       read_part(range, told): fewer bytes only if the file ends before. Fails if somebody else has changed the file since this one was told, so all
--         parts belong together
--       replace(content, told): the new File. Fails for the same reason, so nothing is lost that nobody has seen. A File that was replaced can't be
--         replaced again, but the new one can
--       replace_in_pieces(told), remove(told), rename(name, told), move_to(place, told), set_is_program(whether, told): likewise
--       rename, move_to: in one step: there is no time at which it's neither here nor there. Fails if something has that name already. move_to fails for a folder of
--         another place, such as another server; move_by_copying is for that
--     "folder": a Folder itself. remove_if_empty(told): fails if there is something in it. rename, move_to: with all that is in it
--     "link": leads_to: as it's written, and nothing follows it
--     "other": what is none of that, such as a device
--   Writing: write(piece, told): one after the other, the next once this was told. finish(told): only now it's there, and only if nothing is in its way
--     then. give_up(told): nothing has happened then. After any other result than "done", only give_up is left
--   A change that failed or is unclear leaves a file as it was, or as it was to become, and never something in between.
--   A name is bytes, without "/" and "\0", and isn't "", "." or "..". Some folders can't have every name: they fail, and say why.
--
-- What is made of these, for any folder. The Running of all that copies has progress:
--   folder.read_in_pieces(file, piece_bytes, take, told): take(piece, told) for each, the next once this was told, such as a Writing's write
--   folder.copy_file(file, place, told): the File there. Lost can be that it's a program. When it was changed is always lost
--   folder.copy_folder(subfolder, place, told): with all that is in it. Lost can be links, and what is neither file, folder nor link
--   folder.move_by_copying(file, place, told): copies, and then removes. It can stop between the two; then both are there, and it's "failed" or "unclear"
--   folder.find(folder, name, told): the Entry with this name, as it is now. "failed" if there is none
--   folder.remove_with_contents(subfolder, told): removes one after the other, and stops at the first that it can't. Those before are gone then
-- For impls:
--   folder.problem_of_name(name) -> why nothing can be called that, or nil
--   folder.subfolder(name, folder, is_same_as, remove_if_empty, rename, move_to) -> a Subfolder
--   folder.write_whole(begin, content, piece_bytes, told): begin(told): tells a Writing
local results = require("results")

local M = {}

--: local Running = results.Running
--: local Nothing = results.Nothing
--: NewFile = { name = String, content = results.Content(String) }
--: NewLink = { name = String, leads_to = String }
--: Range = { from_byte = Number, count_bytes = Number }
--: NewPlace = { folder = Folder, name = String }
--: Writing = { write = Function({ results.Content(String), results.Told(Nothing) }, { Running }), finish = Function({ results.Told(File) }, { Running }), give_up = Function({ results.Told(Nothing) }, { Running }) }
--: File = { is = "file", name = String, is_same_as = Function({ File }, { Boolean }), size_bytes = Number, changed_at_unix_seconds = Optional(Number), is_program = Optional(Boolean), read = Function({ results.Told(results.Content(String)) }, { Running }), read_part = Function({ Range, results.Told(results.Content(String)) }, { Running }), replace = Function({ results.Content(String), results.Told(File) }, { Running }), remove = Function({ results.Told(Nothing) }, { Running }), replace_in_pieces = Optional(Function({ results.Told(Writing) }, { Running })), rename = Optional(Function({ String, results.Told(File) }, { Running })), move_to = Optional(Function({ NewPlace, results.Told(File) }, { Running })), set_is_program = Optional(Function({ Boolean, results.Told(File) }, { Running })) }
--: Folder = { list = Function({ results.Told(results.Part(Entry)) }, { Running }), add_file = Function({ NewFile, results.Told(File) }, { Running }), add_folder = Function({ String, results.Told(Subfolder) }, { Running }), add_file_in_pieces = Optional(Function({ String, results.Told(Writing) }, { Running })), add_link = Optional(Function({ NewLink, results.Told(Link) }, { Running })), follow_changes = Optional(Function({ results.Follower(String) }, { Running })) }
--: Subfolder = { is = "folder", name = String, is_same_as = Function({ Subfolder }, { Boolean }), list = Function({ results.Told(results.Part(Entry)) }, { Running }), add_file = Function({ NewFile, results.Told(File) }, { Running }), add_folder = Function({ String, results.Told(Subfolder) }, { Running }), add_file_in_pieces = Optional(Function({ String, results.Told(Writing) }, { Running })), add_link = Optional(Function({ NewLink, results.Told(Link) }, { Running })), follow_changes = Optional(Function({ results.Follower(String) }, { Running })), remove_if_empty = Function({ results.Told(Nothing) }, { Running }), rename = Optional(Function({ String, results.Told(Subfolder) }, { Running })), move_to = Optional(Function({ NewPlace, results.Told(Subfolder) }, { Running })) }
--: extends(Subfolder, Folder)
--: Link = { is = "link", name = String, leads_to = String, remove = Function({ results.Told(Nothing) }, { Running }) }
--: Other = { is = "other", name = String, remove = Function({ results.Told(Nothing) }, { Running }) }
--: Entry = OneOf(File, Subfolder, Link, Other)

-- Bytes that are copied at once.
local PIECE = 8 * 2 ^ 20

function M.problem_of_name(name)
	--: is(name, String)
	if name == "" or name == "." or name == ".." or name:find("[/%z]") then return ("nothing can be called %q"):format(name) end
	return nil
end
--: is_function(M.problem_of_name, { String }, { Optional(String) })

-- A folder with what only one that is in another has. For impls.
function M.subfolder(name, folder, is_same_as, remove_if_empty, rename, move_to)
	--: is(name, String)
	--: is(folder, Folder)
	--: is(rename, Optional(Function({ String, results.Told(Subfolder) }, { Running })))
	--: is(move_to, Optional(Function({ NewPlace, results.Told(Subfolder) }, { Running })))
	return { is = "folder", name = name, is_same_as = is_same_as, list = folder.list, add_file = folder.add_file, add_folder = folder.add_folder, add_file_in_pieces = folder.add_file_in_pieces, add_link = folder.add_link,
		follow_changes = folder.follow_changes, remove_if_empty = remove_if_empty, rename = rename, move_to = move_to }
end
--: is_function(M.subfolder, { String, Folder, Function({ Subfolder }, { Boolean }), Function({ results.Told(Nothing) }, { Running }), Optional(Function({ String, results.Told(Subfolder) }, { Running })), Optional(Function({ NewPlace, results.Told(Subfolder) }, { Running })) }, { Subfolder })

local function finish(steps, writing, told)
	--: is(steps, results.ProgressingSteps)
	--: is(writing, Writing)
	--: is(told, results.Told(File))
	steps.now(writing.finish(function(result)
		if result.is == "done" then return told(result) end
		writing.give_up(function() told(result) end)
	end))
end

function M.write_whole(begin, content, piece_bytes, told)
	--: is(begin, Function({ results.Told(Writing) }, { Running }))
	--: is(content, String)
	--: is(piece_bytes, Number)
	--: is(told, results.Told(File))
	local steps = results.steps_with_progress()
	steps.now(begin(function(begun)
		if begun.is ~= "done" then return told(begun) end
		local writing, at = begun.value, 0
		local function go_on()
			if steps.is_stopped() then return writing.give_up(function() told({ is = "stopped" }) end) end
			if at >= #content then return finish(steps, writing, told) end
			steps.now(writing.write(content:sub(at + 1, at + piece_bytes), function(result)
				if result.is ~= "done" then return writing.give_up(function() told(result) end) end
				at = math.min(at + piece_bytes, #content)
				steps.tell_progress({ done = at, total = #content, unit = "bytes" })
				go_on()
			end))
		end
		--: is_function(go_on, {}, {})
		go_on()
	end))
	return steps.running
end
--: is_function(M.write_whole, { Function({ results.Told(Writing) }, { Running }), String, Number, results.Told(File) }, { Running })

function M.read_in_pieces(file, piece_bytes, take, told)
	--: is(file, File)
	--: is(piece_bytes, Number)
	--: is(take, Function({ String, results.Told(Nothing) }, { Running }))
	--: is(told, results.Told(Nothing))
	local steps, at = results.steps_with_progress(), 0
	local function go_on()
		if at >= file.size_bytes then return told(results.nothing) end
		if steps.is_stopped() then return told({ is = "stopped" }) end
		steps.now(file.read_part({ from_byte = at, count_bytes = piece_bytes }, function(part)
			if part.is ~= "done" then return told(part) end
			local piece = part.value
			if piece == "" then return told(results.failed(file.name .. " ended too early")) end
			steps.now(take(piece, function(taken)
				if taken.is ~= "done" then return told(taken) end
				at = at + #piece
				steps.tell_progress({ done = at, total = file.size_bytes, unit = "bytes" })
				go_on()
			end))
		end))
	end
	--: is_function(go_on, {}, {})
	if file.size_bytes > 0 then
		go_on()
		return steps.running
	end
	-- Without a byte there is nothing to read; but told may not hear of it before this returns.
	return file.read_part({ from_byte = 0, count_bytes = 1 }, function(part) if part.is == "done" then told(results.nothing) else told(part) end end)
end
--: is_function(M.read_in_pieces, { File, Number, Function({ String, results.Told(Nothing) }, { Running }), results.Told(Nothing) }, { Running })

function M.copy_file(file, place, told)
	--: is(file, File)
	--: is(place, NewPlace)
	--: is(told, results.Told(results.WithLosses(File)))
	local steps, folder, name = results.steps_with_progress(), place.folder, place.name
	local function there(result)
		--: is(result, results.Result(File))
		if result.is ~= "done" then return told(result) end
		local copy, losses = result.value, {}
		--: is(losses, List(results.Loss))
		local set = copy.set_is_program
		if file.is_program and set then
			return steps.now(set(true, function(changed)
				if changed.is == "done" then return told(results.with_losses(changed.value, losses)) end
				told(results.with_losses(copy, { { what = "that it's a program", why = results.why(changed) } }))
			end))
		end
		if file.is_program then losses[1] = { what = "that it's a program", why = "files there don't have that" } end
		told(results.with_losses(copy, losses))
	end
	--: is_function(there, { results.Result(File) }, {})
	local in_pieces = folder.add_file_in_pieces
	if not in_pieces or file.size_bytes <= PIECE then
		steps.now(file.read(function(content)
			if content.is ~= "done" then return told(content) end
			steps.now(folder.add_file({ name = name, content = content.value }, there))
		end))
		return steps.running
	end
	steps.now(in_pieces(name, function(begun)
		if begun.is ~= "done" then return told(begun) end
		local writing = begun.value
		local reading = M.read_in_pieces(file, PIECE, writing.write, function(result)
			if result.is == "done" then return finish(steps, writing, there) end
			writing.give_up(function() told(result) end)
		end)
		local follow = reading.follow_progress
		if follow then follow(steps.tell_progress) end
		steps.now(reading)
	end))
	return steps.running
end
--: is_function(M.copy_file, { File, NewPlace, results.Told(results.WithLosses(File)) }, { Running })

function M.move_by_copying(file, place, told)
	--: is(file, File)
	--: is(place, NewPlace)
	--: is(told, results.Told(results.WithLosses(File)))
	local steps = results.steps_with_progress()
	local copying = M.copy_file(file, place, function(copied)
		if copied.is ~= "done" then return told(copied) end
		steps.now(file.remove(function(removed)
			if removed.is == "done" then return told(copied) end
			local why = file.name .. " was copied, but not removed: " .. results.why(removed)
			if removed.is == "unclear" then told({ is = "unclear", why = why }) else told(results.failed(why)) end
		end))
	end)
	local follow = copying.follow_progress
	if follow then follow(steps.tell_progress) end
	steps.now(copying)
	return steps.running
end
--: is_function(M.move_by_copying, { File, NewPlace, results.Told(results.WithLosses(File)) }, { Running })

function M.copy_folder(subfolder, place, told)
	--: is(subfolder, Subfolder)
	--: is(place, NewPlace)
	--: is(told, results.Told(results.WithLosses(Subfolder)))
	local steps, losses, count = results.steps_with_progress(), {}, 0
	--: is(losses, List(results.Loss))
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
				local function lose(what, why)
					--: is(what, String); is(why, String)
					losses[#losses + 1] = { what = what, why = why }
				end
				if entry.is == "folder" then
					steps.now(to.add_folder(name, function(made)
						if made.is ~= "done" then return told(made) end
						copy(entry, made.value, path .. name .. "/", go_on)
					end))
				elseif entry.is == "file" then
					steps.now(M.copy_file(entry, { folder = to, name = name }, function(copied)
						if copied.is ~= "done" then return told(copied) end
						count = count + 1
						for _, loss in ipairs(copied.value.losses) do lose(path .. name .. ": " .. loss.what, loss.why) end
						steps.tell_progress({ done = count, total = nil, unit = "files" })
						go_on()
					end))
				elseif entry.is == "link" then
					local add_link = to.add_link
					if not add_link then
						lose(path .. name, "there are no links there")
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
	steps.now(place.folder.add_folder(place.name, function(made)
		if made.is ~= "done" then return told(made) end
		copy(subfolder, made.value, "", function() told(results.with_losses(made.value, losses)) end)
	end))
	return steps.running
end
--: is_function(M.copy_folder, { Subfolder, NewPlace, results.Told(results.WithLosses(Subfolder)) }, { Running })

function M.find(folder, name, told)
	--: is(folder, Folder)
	--: is(name, String)
	--: is(told, results.Told(Entry))
	return results.list_all(folder.list, function(listed)
		--: is(listed, results.Result(List(Entry)))
		if listed.is ~= "done" then return told(listed) end
		for _, one in ipairs(listed.value) do if one.name == name then return told(results.done(one)) end end
		told(results.failed("there is nothing called " .. name))
	end)
end
--: is_function(M.find, { Folder, String, results.Told(Entry) }, { Running })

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
			if not entry then return steps.now(subfolder.remove_if_empty(told)) end
			if entry.is == "folder" then steps.now(M.remove_with_contents(entry, remove_next))
			elseif entry.is == "file" then steps.now(entry.remove(remove_next))
			elseif entry.is == "link" then steps.now(entry.remove(remove_next))
			else steps.now(entry.remove(remove_next)) end
		end
		--: is_function(remove_next, { results.Result(Nothing) }, {})
		remove_next(results.nothing)
	end))
	return steps.running
end
--: is_function(M.remove_with_contents, { Subfolder, results.Told(Nothing) }, { Running })

return M
