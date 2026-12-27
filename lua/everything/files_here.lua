-- everything.doing's Files, for what is on the disk of this computer.
--
--   files_here(options) -> Files; options: reach. folder(path): the folder on disk. copy(entry, place, told): of folders.on_disk. trash: files.trash' Trash
--     between: everything.files_between's transfer, for what is on another machine; nil: there is none
--     open_inside: everything.opener's, for what is copied out of an archive (docs/archives.md). room(path) -> how many bytes can still be written there, or nil if the system doesn't say. wake, now_ms
--     packing: files.packing's, for new archives; nil: none are made here
local addresses = require("folders.remote_address")
local disk = require("everything.disk")
local doing = require("everything.doing")
local folders = require("folders.folder")
local reaching = require("everything.reach")
local results = require("results")
local thing = require("everything.thing")
local on_disk = require("files.on_disk")
local packings = require("files.packing")
local trashes = require("files.trash")
local opener = require("everything.opener")
local words = require("everything.words")

--: Options = { between = Optional(Function({ thing.Thing, String, String, Boolean, doing.Copied }, { Optional(results.Running) })), packing = Optional(packings.Packing), open_inside = Function({ opener.Inside, results.Told(folders.Folder) }, { results.Running }), room = Function({ String }, { Optional(Number) }), wake = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), copy = Function({ OneOf(folders.PlacedFile, folders.Subfolder), folders.NewPlace, results.Told(results.WithLosses(results.Nothing)), Optional(Boolean) }, { Optional(results.Running) }), reach = reaching.Reach, folder = Function({ String }, { folders.Folder }), trash = trashes.Trash }

local NOT_HERE = "Only files and folders on this computer can be moved to the trash."

local function same_server(a, b)
	--: is(a, String); is(b, String)
	local first, second = addresses.read(a, true), addresses.read(b, true)
	return first ~= nil and second ~= nil and addresses.server_of(first) == addresses.server_of(second)
end
--: is_function(same_server, { String, String }, { Boolean })

return function(o)
	--: is(o, Options)
	local reach, trash = o.reach, o.trash

	local function put_in_trash(one, told, as)
		--: is(one, thing.Thing); is(told, doing.Put); is(as, Optional(trashes.Noted))
		local path = disk.path_of(one.at)
		local far = not path and disk.place_of(one.at)
		local server = far and addresses.read(far.address, true)
		if server then return told(nil, "There is no trash on “" .. server.host .. "”. To delete “" .. one.name .. "” there: “Delete permanently…”.") end
		if not path then return told(nil, NOT_HERE) end
		trash.put(path, thing.told_by(one), function(now, why)
			local place, name = (now or ""):match("^(.*)/([^/]+)$")
			if not place or not name then return told(nil, why) end
			told(thing.in_folder(reach, disk.folder_at(reach, place), name), "")
		end, as)
	end
	--: is_function(put_in_trash, { thing.Thing, doing.Put, Optional(trashes.Noted) }, {})

	-- What is at these names below a folder: next_(the entry), or next_(nil) for the folder itself.
	local function find_below(steps, folder, names, fail, next_)
		--: is(steps, results.Steps); is(folder, folders.Folder); is(names, List(String))
		--: is(fail, Function({ String }, {})); is(next_, Function({ Optional(folders.Entry), folders.Folder }, {}))
		local function go_on(from, i)
			--: is(from, folders.Folder); is(i, Number)
			local name = names[i]
			if not name then return next_(nil, from) end
			steps.now(folders.find(from, name, function(found)
				if found.is ~= "done" then return fail(results.why(found)) end
				local entry = found.value
				if not names[i + 1] then return next_(entry, from) end
				if entry.is ~= "folder" then return fail("“" .. name .. "” isn't a folder.") end
				go_on(entry, i + 1)
			end))
		end
		--: is_function(go_on, { folders.Folder, Number }, {})
		go_on(folder, 1)
	end
	--: is_function(find_below, { results.Steps, folders.Folder, List(String), Function({ String }, {}), Function({ Optional(folders.Entry), folders.Folder }, {}) }, {})

	-- How many bytes the files below a folder say they have, for a folder of any kind.
	local function measure(steps, folder, fail, next_)
		--: is(steps, results.Steps); is(folder, folders.Folder)
		--: is(fail, Function({ String }, {})); is(next_, Function({ Number }, {}))
		local total, waiting = 0, { folder } --: is(waiting, List(folders.Folder))
		local function go_on()
			local from = table.remove(waiting)
			if not from then return next_(total) end
			if steps.is_stopped() then return fail("it was stopped") end
			steps.now(results.list_all(from.list, function(listed)
				--: is(listed, results.Result(List(folders.Entry)))
				if listed.is ~= "done" then return fail(results.why(listed)) end
				for _, entry in ipairs(listed.value) do
					if entry.is == "folder" then waiting[#waiting + 1] = entry elseif entry.is == "file" then total = total + (entry.file.size_bytes or 0) else continue end
				end
				go_on()
			end))
		end
		--: is_function(go_on, {}, {})
		go_on()
	end
	--: is_function(measure, { results.Steps, folders.Folder, Function({ String }, {}), Function({ Number }, {}) }, {})

	-- Out of an archive, onto the disk. A folder is called NAME.part until all of it is there, and a file is only there when it's complete (folder.add_file_in_pieces).
	-- No more is written than was free when it began, whatever the archive says about its sizes.
	local function copy_out(inside, to, name, told)
		--: is(inside, disk.Inside); is(to, String); is(name, String); is(told, doing.Copied)
		local steps, target, room = results.steps_with_progress(), o.folder(to), o.room(to)
		local function fail(why)
			--: is(why, String)
			told(why, {}, nil)
		end
		--: is_function(fail, { String }, {})
		local function fits(bytes)
			--: is(bytes, Number)
			if not room or bytes <= room then return true end
			fail(("It extracts to %s, and only %s is free there."):format(words.bytes(bytes), words.bytes(room)))
			return false
		end
		--: is_function(fits, { Number }, { Boolean })
		steps.now(o.open_inside({ path = inside.path, within = inside.within }, function(opened)
			if opened.is ~= "done" then return fail(results.why(opened)) end
			find_below(steps, opened.value, inside.names, fail, function(entry, around)
				if entry and entry.is == "file" then
					if not fits(entry.file.size_bytes or 0) then return end
					local copying = folders.add_copy(entry.file, { folder = target, name = name }, function(copied)
						if copied.is ~= "done" then return fail(results.why(copied)) end
						told(nil, copied.value.losses, nil)
					end)
					local follow = copying.follow_progress
					if follow then follow(steps.tell_progress) end
					return steps.now(copying)
				end
				local from = around --: is(from, folders.Folder)
				if entry then
					if entry.is ~= "folder" then return fail("Only files and folders can be copied.") end
					from = entry
				end
				measure(steps, from, fail, function(bytes)
					if not fits(bytes) then return end
					local part = name .. ".part"
					-- What was written of a copy that didn't end is removed (docs/archives.md). Not as one of the steps, which may have been stopped.
					local function discard(why)
						--: is(why, String)
						folders.find(target, part, function(found)
							if found.is ~= "done" or found.value.is ~= "folder" then return told(why, {}, part) end
							folders.remove_with_contents(found.value, function(removed) told(why, {}, removed.is ~= "done" and part or nil) end)
						end)
					end
					--: is_function(discard, { String }, {})
					local copying = folders.copy_folder(from, { folder = target, name = part }, room, function(copied)
						if copied.is ~= "done" then return discard(results.why(copied)) end
						local rename = copied.value.value.rename
						if not rename then return discard("It can't be renamed there.") end
						steps.now(rename(name, function(renamed)
							if renamed.is ~= "done" then return discard(results.why(renamed)) end
							told(nil, copied.value.losses, nil)
						end))
					end)
					local follow = copying.follow_progress
					if follow then follow(steps.tell_progress) end
					steps.now(copying)
				end)
			end)
		end))
		return steps.running
	end
	--: is_function(copy_out, { disk.Inside, String, String, doing.Copied }, { results.Running })

	local function transfer(one, folder_at, name, takes, told)
		--: is(takes, Boolean)
		--: is(one, thing.Thing); is(folder_at, String); is(name, String); is(told, doing.Copied)
		local path, to = disk.path_of(one.at), disk.path_of(thing.place(folder_at))
		local far = o.between and o.between(one, folder_at, name, takes, told)
		if far then return far end
		local inside = not path and not takes and disk.inside_of(thing.place(one.at)) or nil
		if inside and to then return copy_out(inside, to, name, told) end
		if (path or inside) and not to and disk.inside_of(thing.place(folder_at)) then
			o.wake(function() told("Archives are read-only. Extract it to change its files.", {}, nil) end, o.now_ms())
			return { stop = function() end }
		end
		if not path or not to then return nil end
		local parent, own_name = path:match("^(.*)/([^/]+)/*$")
		if not parent or not own_name then return nil end
		local steps = results.steps_with_progress()
		local seen = thing.told_by(one)
		steps.now(folders.find_seen(o.folder(parent == "" and "/" or parent), own_name, seen ~= "" and seen or nil, function(found)
			if found.is ~= "done" then return told(results.why(found), {}, nil) end
			local entry, place = found.value, { folder = o.folder(to), name = name } --: is(place, folders.NewPlace)
			if entry.is ~= "folder" and entry.is ~= "file" then return told(takes and "Only files and folders can be moved to another file system." or "Only files and folders can be copied.", {}, nil) end
			if entry.is == "folder" and (to .. "/"):sub(1, #path + 1) == path .. "/" then return told(takes and "A folder can't be moved into itself." or "A folder can't be copied into itself.", {}, nil) end
			local running = o.copy(entry, place, function(copied) told(copied.is ~= "done" and results.why(copied) or nil, copied.is == "done" and copied.value.losses or {}, not takes and entry.is == "folder" and name .. ".part" or nil) end, takes)
			if not running then return told("Can't be copied.", {}, nil) end
			local follow = running.follow_progress
			if follow then follow(steps.tell_progress) end
			steps.now(running)
		end))
		return steps.running
	end
	--: is_function(transfer, { thing.Thing, String, String, Boolean, doing.Copied }, { Optional(results.Running) })
	-- A new archive called name in that folder, with these things in it, each under its own name. Nothing of it is there unless all of it is (folder.add_file_in_pieces).
	local function pack(all, folder_at, name, format, told)
		--: is(all, List(thing.Thing)); is(folder_at, String); is(name, String); is(format, String); is(told, doing.Copied)
		local packing, to = o.packing, disk.path_of(thing.place(folder_at))
		local writer = packing and packing.writer(format)
		if not packing or not writer or not to then return nil end
		local steps, items, total, taken = results.steps_with_progress(), {}, 0, {}
		--: is(items, List(packings.Item)); is(taken, Set(String))
		local function fail(why)
			--: is(why, String)
			writer.close()
			told(why, {}, nil)
		end
		--: is_function(fail, { String }, {})
		local function write()
			local add = o.folder(to).add_file_in_pieces
			if not add then return fail("Files can't be added there.") end
			steps.now(add({ name = name, size_bytes = nil }, function(begun)
				if begun.is ~= "done" then return fail(results.why(begun)) end
				local writing = begun.value
				local running = packing.write(writer, items, total, writing.write, function(written)
					-- Not as one of the steps, which may have been stopped.
					if written.is ~= "done" then return writing.give_up(function() told(written.is == "stopped" and "it was stopped" or results.why(written), {}, nil) end) end
					steps.now(writing.finish(function(finished)
						if finished.is ~= "done" then return told(results.why(finished), {}, nil) end
						told(nil, written.value, nil)
					end))
				end)
				local follow = running.follow_progress
				if follow then follow(steps.tell_progress) end
				steps.now(running)
			end))
		end
		--: is_function(write, {}, {})
		local function find(i)
			--: is(i, Number)
			local one = all[i]
			if not one then return write() end
			if steps.is_stopped() then return fail("it was stopped") end
			local path = disk.path_of(one.at)
			local parent, own_name = (path or ""):match("^(.*)/([^/]+)/*$")
			if not path or not parent or not own_name then return fail("“" .. one.name .. "” isn't a file or folder on this computer.") end
			if taken[own_name] then return fail("Two of them are called “" .. own_name .. "”.") end
			if (to .. "/"):sub(1, #path + 1) == path .. "/" then return fail("An archive can't be made inside a folder that it contains.") end
			taken[own_name] = true
			local seen = thing.told_by(one)
			steps.now(folders.find_seen(o.folder(parent == "" and "/" or parent), own_name, seen ~= "" and seen or nil, function(found)
				if found.is ~= "done" then return fail(results.why(found)) end
				local entry = found.value
				items[#items + 1] = { path = own_name, entry = entry }
				if entry.is == "file" then total = total + (entry.file.size_bytes or 0) else end
				if entry.is ~= "folder" then return find(i + 1) end
				measure(steps, entry, fail, function(bytes)
					total = total + bytes
					find(i + 1)
				end)
			end))
		end
		--: is_function(find, { Number }, {})
		o.wake(function() find(1) end, o.now_ms())
		return steps.running
	end
	--: is_function(pack, { List(thing.Thing), String, String, String, doing.Copied }, { Optional(results.Running) })
	local function copy(one, folder_at, name, told) return transfer(one, folder_at, name, false, told) end
	--: is_function(copy, { thing.Thing, String, String, doing.Copied }, { Optional(results.Running) })
	local function carry(one, folder_at, name, trouble, told)
		--: is(one, thing.Thing); is(folder_at, String); is(name, String); is(trouble, String); is(told, doing.Copied)
		if not trouble:find(on_disk.ELSEWHERE, 1, true) then
			-- Between a server and anything else, a move is always a copy and then a removal. On one server, the server moves it or says why not.
			local from, to = disk.place_of(one.at), disk.place_of(thing.place(folder_at))
			if not from and not to or from and to and same_server(from.address, to.address) then return nil end
		end
		return transfer(one, folder_at, name, true, told)
	end
	--: is_function(carry, { thing.Thing, String, String, String, doing.Copied }, { Optional(results.Running) })

	local files = { inside_at = function(at) return disk.inside_at_of(reach, at) end, key = function(at) return disk.path_of(at) or at end, is_in_trash = function(at)
		local path = disk.path_of(at)
		return path ~= nil and trash.is_in(path)
	end, trashed = function(at)
		local path, noted = disk.path_of(at), trash.noted
		return path and noted and trash.is_in(path) and noted(path) or nil
	end, put_in_trash = put_in_trash, put_back = function(one, folder_at, name, told)
		local from, to = disk.path_of(one.at), disk.path_of(thing.place(folder_at))
		if not from or not to then return told(NOT_HERE) end
		trash.put_back(from, to .. "/" .. name, thing.told_by(one), function(why) told(why) end)
	end, keep_in_trash = function(at, content, told)
		local path = disk.path_of(at)
		if not path then return told(NOT_HERE) end
		trash.add(path, content, function(new_path, why) told(not new_path and why or nil) end)
	end, copy = copy, carry = carry, pack = o.packing and pack or nil } --: is(files, doing.Files)
	return files
end
