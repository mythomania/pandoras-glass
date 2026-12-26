-- Notes that are files in a folder and those in it, as a Keeping (notes.keeping). A key is the path from there. It's all that knows of folders.
--
--   in_folder.keeping({ tools, unix_time, folder, is_note, is_hidden, trash, files_in }) -> a Keeping
--     is_note(path), is_hidden(path): what isn't told and not looked into. Links of the file system aren't followed
--     trash: the path of the folder that removed notes are moved to. nil: they are deleted. files_in: where add_file puts files
--   in_folder.read(tools, folder, paths, told): what is in those files, by path; those that aren't there are left out
--   in_folder.unfinished(tools, folder, name) -> an Unfinished of notes.kept, in a file of a folder that isn't among the notes
--
-- A note is only written if it's still as it was read, and goes to its new place in one step. Between looking and writing is a moment in which another program could write; the File fails then, as it's another by then.
local folders = require("folders.folder")
local keepings = require("notes.keeping")
local kepts = require("notes.kept")
local paths = require("notes.paths")
local results = require("results")

local M = {}

--: local Running = results.Running
--: Options = { tools = results.Tools, unix_time = Function({}, { Number }), folder = folders.Folder, is_note = Function({ String }, { Boolean }), is_hidden = Function({ String }, { Boolean }), trash = Optional(String), files_in = String }

-- folder: nil for the outermost
--: Followed = { folder = Optional(folders.Subfolder), running = Running }

local CHANGED = "it has changed since it was loaded"
-- The time of a file can stay the same if it's changed again this soon.
local TOO_NEW_SECONDS = 2
local TRIES = 1000

local function names_in(path)
	--: is(path, String)
	local names = {}
	--: is(names, List(String))
	for name in path:gmatch("[^/]+") do names[#names + 1] = name end
	return names
end

-- next_(entry): nil if there is nothing.
local function entry_in(steps, folder, name, fail, next_)
	--: is(steps, results.Steps); is(folder, folders.Folder); is(name, String); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ Optional(folders.Entry) }, {}))
	steps.now(folder.find_one(name, function(found) if found.is == "done" then next_(found.value) else fail(found) end end))
end
--: is_function(entry_in, { results.Steps, folders.Folder, String, Function({ results.Trouble }, {}), Function({ Optional(folders.Entry) }, {}) }, {})

-- The folder with this path. next_(nil): there is none, and it wasn't to be made.
local function folder_at(steps, outer, path, is_made, fail, next_)
	--: is(steps, results.Steps); is(outer, folders.Folder); is(path, String); is(is_made, Boolean); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ Optional(folders.Folder) }, {}))
	local names = names_in(path)
	local function go(at, i)
		--: is(at, folders.Folder); is(i, Number)
		local name = names[i]
		if not name then return next_(at) end
		entry_in(steps, at, name, fail, function(entry)
			if entry then
				if entry.is == "folder" then return go(entry, i + 1) end
				return fail(results.failed(name .. " isn't a folder"))
			end
			if not is_made then return next_(nil) end
			local add = at.add_folder
			if not add then return fail(results.failed("folders can't be created there")) end
			steps.now(add(name, function(added) if added.is == "done" then go(added.value, i + 1) else fail(added) end end))
		end)
	end
	--: is_function(go, { folders.Folder, Number }, {})
	go(outer, 1)
end
--: is_function(folder_at, { results.Steps, folders.Folder, String, Boolean, Function({ results.Trouble }, {}), Function({ Optional(folders.Folder) }, {}) }, {})

local function file_at(steps, outer, path, fail, next_)
	--: is(steps, results.Steps); is(outer, folders.Folder); is(path, String); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ Optional(folders.PlacedFile) }, {}))
	folder_at(steps, outer, paths.folder(path), false, fail, function(folder)
		if not folder then return next_(nil) end
		entry_in(steps, folder, paths.name(path), fail, function(entry) if entry and entry.is == "file" then next_(entry) else next_(nil) end end)
	end)
end
--: is_function(file_at, { results.Steps, folders.Folder, String, Function({ results.Trouble }, {}), Function({ Optional(folders.PlacedFile) }, {}) }, {})

function M.read(tools, folder, wanted, told)
	--: is(tools, results.Tools); is(folder, folders.Folder); is(wanted, List(String)); is(told, results.Told(Map(String, String)))
	local steps, all, at = results.steps(), {}, 0
	--: is(all, Map(String, String))
	if #wanted == 0 then return results.later(tools, told, results.done(all)) end
	local function go_on()
		at = at + 1
		local path = wanted[at]
		if not path then return told(results.done(all)) end
		file_at(steps, folder, path, told, function(placed)
			if not placed then return go_on() end
			steps.now(placed.file.read(function(content)
				if content.is ~= "done" then return told(content) end
				all[path] = content.value
				go_on()
			end))
		end)
	end
	--: is_function(go_on, {}, {})
	go_on()
	return steps.running
end
--: is_function(M.read, { results.Tools, folders.Folder, List(String), results.Told(Map(String, String)) }, { Running })

function M.unfinished(tools, folder, name)
	--: is(tools, results.Tools); is(folder, folders.Folder); is(name, String)
	return { read = function(told)
		return M.read(tools, folder, { name }, function(result) if result.is == "done" then told(results.done(result.value[name] or "")) else told(result) end end)
	end, write = function(text, told)
		local steps = results.steps()
		file_at(steps, folder, name, told, function(placed)
			if not placed then
				local add, new = folder.add_file, { name = name, content = text } --: is(new, folders.NewFile)
				if not add then return told(results.failed("nothing can be added there")) end
				return steps.now(add(new, function(added) if added.is == "done" then told(results.nothing) else told(added) end end))
			end
			local replace = placed.file.replace
			if not replace then return told(results.failed(name .. " can't be replaced")) end
			steps.now(replace(text, function(done) if done.is == "done" then told(results.nothing) else told(done) end end))
		end)
		return steps.running
	end }
end
--: is_function(M.unfinished, { results.Tools, folders.Folder, String }, { kepts.Unfinished })

function M.keeping(options)
	--: is(options, Options)
	local outer = options.folder

	-- All folders in it, and all files.
	local function look(steps, fail, next_)
		--: is(steps, results.Steps); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ Map(String, folders.Subfolder), Map(String, folders.PlacedFile) }, {}))
		local all, files, left = {}, {}, { "" }
		--: is(all, Map(String, folders.Subfolder)); is(files, Map(String, folders.PlacedFile)); is(left, List(String))
		local function go_on()
			local path = table.remove(left)
			if not path then return next_(all, files) end
			if steps.is_stopped() then return fail({ is = "stopped" }) end
			local folder = all[path]
			steps.now(results.list_all(folder and folder.list or outer.list, function(listed)
				--: is(listed, results.Result(List(folders.Entry)))
				if listed.is ~= "done" then
					if path ~= "" and listed.is == "failed" then
						-- It has gone since, or it can't be read; saying that there is nothing would be wrong.
						return fail(results.failed(path .. ": " .. listed.why))
					end
					return fail(listed)
				end
				for _, entry in ipairs(listed.value) do
					local own = paths.join(path, entry.name)
					if options.is_hidden(own) then continue
					elseif entry.is == "folder" then all[own], left[#left + 1] = entry, own
					elseif entry.is == "file" then files[own] = entry
					else continue end
				end
				go_on()
			end))
		end
		--: is_function(go_on, {}, {})
		go_on()
	end
	--: is_function(look, { results.Steps, Function({ results.Trouble }, {}), Function({ Map(String, folders.Subfolder), Map(String, folders.PlacedFile) }, {}) }, {})

	-- Where nothing is yet. next_(folder, name)
	local function free_place(steps, path, fail, next_)
		--: is(steps, results.Steps); is(path, String); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ folders.Folder, String }, {}))
		folder_at(steps, outer, paths.folder(path), true, fail, function(folder)
			if not folder then return fail(results.failed("there is no such folder")) end
			steps.now(results.list_all(folder.list, function(listed)
				--: is(listed, results.Result(List(folders.Entry)))
				if listed.is ~= "done" then return fail(listed) end
				local taken = {}
				--: is(taken, Set(String))
				for _, entry in ipairs(listed.value) do taken[keepings.folded(entry.name)] = true end
				local stem, ending = paths.split(paths.name(path))
				local name = stem .. ending
				for i = 1, TRIES do if taken[keepings.folded(name)] then name = stem .. " " .. i .. ending end end
				next_(folder, name)
			end))
		end)
	end
	--: is_function(free_place, { results.Steps, String, Function({ results.Trouble }, {}), Function({ folders.Folder, String }, {}) }, {})

	local function add(steps, folder, name, content, fail, next_)
		--: is(steps, results.Steps); is(folder, folders.Folder); is(name, String); is(content, String); is(fail, Function({ results.Trouble }, {})); is(next_, Function({}, {}))
		local add_file, new = folder.add_file, { name = name, content = content } --: is(new, folders.NewFile)
		if not add_file then return fail(results.failed("files can't be added there")) end
		steps.now(add_file(new, function(added) if added.is == "done" then next_() else fail(added) end end))
	end
	--: is_function(add, { results.Steps, folders.Folder, String, String, Function({ results.Trouble }, {}), Function({}, {}) }, {})

	local function move(steps, placed, folder, name, fail, next_)
		--: is(steps, results.Steps); is(placed, folders.PlacedFile); is(folder, folders.Folder); is(name, String); is(fail, Function({ results.Trouble }, {})); is(next_, Function({ folders.PlacedFile }, {}))
		local move_to = placed.move_to
		if not move_to then return fail(results.failed("files can't be moved there")) end
		steps.now(move_to({ folder = folder, name = name }, function(moved) if moved.is == "done" then next_(moved.value) else fail(moved) end end))
	end
	--: is_function(move, { results.Steps, folders.PlacedFile, folders.Folder, String, Function({ results.Trouble }, {}), Function({ folders.PlacedFile }, {}) }, {})

	local function write(change, told)
		--: is(change, keepings.Write); is(told, results.Told(keepings.Wrote))
		local steps, key, before, after, new_key = results.steps(), change.key, change.before, change.after, change.new_key
		if not key then return results.later(options.tools, told, results.failed("a file needs a name")) end
		if not before then
			local goal = new_key or key
			folder_at(steps, outer, paths.folder(goal), true, told, function(folder)
				if not folder then return told(results.failed("there is no such folder")) end
				add(steps, folder, paths.name(goal), after or "", told, function() told(results.done(keepings.wrote(goal))) end)
			end)
			return steps.running
		end
		file_at(steps, outer, key, told, function(placed)
			if not placed then return told(results.failed("it no longer exists")) end
			steps.now(placed.file.read(function(content)
				if content.is ~= "done" then return told(content) end
				if content.value ~= before then return told(results.failed(CHANGED)) end
				if not after then
					local trash = options.trash
					if trash then return free_place(steps, paths.join(trash, paths.name(key)), told, function(folder, name) move(steps, placed, folder, name, told, function() told(results.done(keepings.wrote(""))) end) end) end
					local remove = placed.remove
					if not remove then return told(results.failed("files can't be removed there")) end
					return steps.now(remove(function(removed) if removed.is == "done" then told(results.done(keepings.wrote(""))) else told(removed) end end))
				end
				local function replace(at, path, fail)
					--: is(at, folders.PlacedFile); is(path, String); is(fail, Function({ results.Trouble }, {}))
					if after == before then return told(results.done(keepings.wrote(path))) end
					local own = at.file.replace
					if not own then return fail(results.failed((at.count_places or 1) > 1 and "this file has several hard links, and only this one would be changed" or "this file can't be changed")) end
					steps.now(own(after, function(done) if done.is == "done" then told(results.done(keepings.wrote(path))) else fail(done) end end))
				end
				--: is_function(replace, { folders.PlacedFile, String, Function({ results.Trouble }, {}) }, {})
				if not new_key or new_key == key then return replace(placed, key, told) end
				folder_at(steps, outer, paths.folder(new_key), true, told, function(folder)
					if not folder then return told(results.failed("there is no such folder")) end
					move(steps, placed, folder, paths.name(new_key), told, function(moved)
						replace(moved, new_key, function(trouble)
							folder_at(steps, outer, paths.folder(key), true, told, function(back)
								if not back then return told(trouble) end
								move(steps, moved, back, paths.name(key), function(no) told({ is = "unclear", why = results.why(trouble) .. ", and it stays at " .. new_key .. ": " .. results.why(no) }) end, function() told(trouble) end)
							end)
						end)
					end)
				end)
			end))
		end)
		return steps.running
	end
	--: is_function(write, { keepings.Write, results.Told(keepings.Wrote) }, { Running })

	local function listed_as(path, placed, now)
		--: is(path, String); is(placed, folders.PlacedFile); is(now, Number)
		local at, size, version = placed.file.changed_at_unix_seconds, placed.file.size_bytes, ""
		if at and size and now - at > TOO_NEW_SECONDS then version = ("%.9f %.0f"):format(at, size) end
		return { key = path, is_note = options.is_note(path), version = version, read = placed.file.read }
	end
	--: is_function(listed_as, { String, folders.PlacedFile, Number }, { keepings.Listed })

	local can_follow = outer.follow_changes ~= nil
	return { find_one = function(path, told)
		--: is(path, String); is(told, results.Told(Optional(keepings.Listed)))
		local steps = results.steps()
		if options.is_hidden(path) then return results.later(options.tools, told, results.done(nil)) end
		file_at(steps, outer, path, told, function(placed) told(results.done(placed and listed_as(path, placed, options.unix_time()))) end)
		return steps.running
	end, list = function(told)
		--: is(told, results.Told(List(keepings.Listed)))
		local steps = results.steps()
		look(steps, told, function(_, files)
			local all, now = {}, options.unix_time()
			--: is(all, List(keepings.Listed))
			for path, placed in pairs(files) do all[#all + 1] = listed_as(path, placed, now) end
			told(results.done(all))
		end)
		return steps.running
	end, write = write, write_all = nil, add_file = outer.add_file and function(file, told)
		local steps = results.steps()
		local problem = folders.problem_of_name(file.name)
		if problem then return results.later(options.tools, told, results.failed(problem)) end
		free_place(steps, paths.join(options.files_in, file.name), told, function(folder, name)
			add(steps, folder, name, file.content, told, function() told(results.done(paths.join(options.files_in, name))) end)
		end)
		return steps.running
	end or nil, follow = can_follow and function(tell, told)
		--: is(tell, Function({ Optional(String) }, {})); is(told, Function({ results.Trouble }, {}))
		local followed, is_over, is_looking, is_again, steps = {}, false, false, false, results.steps()
		--: is(followed, Map(String, Followed))
		local function follow_all()
			if is_over then return end
			if is_looking then
				is_again = true
				return
			end
			is_looking, is_again = true, false
			local function over()
				is_looking = false
				if is_again then follow_all() end
			end
			--: is_function(over, {}, {})
			-- What fails is a folder that went while it was looked at; what is heard next says so.
			look(steps, function(trouble)
				if is_over then return end
				if trouble.is == "failed" then over() else told(trouble) end
			end, function(all)
				if is_over then return end
				for path, one in pairs(followed) do
					local now, was = all[path], one.folder
					if was and not (now and now.is_same_as(was)) then
						followed[path] = nil
						one.running.stop()
					end
				end
				local function begin(path, folder, follow)
					--: is(path, String); is(folder, Optional(folders.Subfolder)); is(follow, Optional(Function({ results.Follower(String) }, { Running })))
					if follow and not followed[path] then
						local is_first = true
						local follower = { started = function()
							if not is_first then tell(nil) end
							is_first = false
						end, heard = function(name)
							local own, inner = paths.join(path, name), path == "" and outer or folder
							if options.is_hidden(own) then return end
							local function hear(entry, is_known)
								--: is(entry, Optional(folders.Entry)); is(is_known, Boolean)
								if is_over then return end
								if is_known and not followed[own] and not (entry and entry.is == "folder") then return tell(own) end
								-- With a folder, all that is in it comes or goes.
								tell(nil)
								follow_all()
							end
							--: is_function(hear, { Optional(folders.Entry), Boolean }, {})
							if not inner or followed[own] then return hear(nil, false) end
							steps.now(inner.find_one(name, function(found) if found.is == "done" then hear(found.value, true) else hear(nil, false) end end))
						end, interrupted = function(why)
							-- Another that can't be followed any more is one that is gone.
							if path == "" then told(results.failed(why)) else follow_all() end
						end }
						--: is(follower, results.Follower(String))
						local own = { folder = folder, running = follow(follower) } --: is(own, Followed)
						followed[path] = own
					end
				end
				--: is_function(begin, { String, Optional(folders.Subfolder), Optional(Function({ results.Follower(String) }, { Running })) }, {})
				begin("", nil, outer.follow_changes)
				for path, folder in pairs(all) do begin(path, folder, folder.follow_changes) end
				over()
			end)
		end
		--: is_function(follow_all, {}, {})
		follow_all()
		return { stop = function()
			is_over = true
			steps.running.stop()
			for _, one in pairs(followed) do one.running.stop() end
			followed = {}
		end }
	end or nil }
end
--: is_function(M.keeping, { Options }, { keepings.Keeping })

return M
