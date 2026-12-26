-- everything.doing's Files, for what is on the disk of this computer.
--
--   files_here(options) -> Files; options: reach. folder(path): the folder on disk. trash: files.trash' Trash
local disk = require("everything.disk")
local doing = require("everything.doing")
local folders = require("folders.folder")
local reaching = require("everything.reach")
local results = require("results")
local thing = require("everything.thing")
local trashes = require("files.trash")

--: Options = { reach = reaching.Reach, folder = Function({ String }, { folders.Folder }), trash = trashes.Trash }

local NOT_HERE = "Only files and folders on this computer can be moved to the trash."

return function(o)
	--: is(o, Options)
	local reach, trash = o.reach, o.trash

	local function put_in_trash(one, told)
		--: is(one, thing.Thing); is(told, doing.Put)
		local path = disk.path_of(one.at)
		if not path then return told(nil, NOT_HERE) end
		trash.put(path, thing.told_by(one), function(now, why)
			local place, name = (now or ""):match("^(.*)/([^/]+)$")
			if not place or not name then return told(nil, why) end
			told(thing.in_folder(reach, disk.folder_at(reach, place), name), "")
		end)
	end
	--: is_function(put_in_trash, { thing.Thing, doing.Put }, {})

	local function copy(one, folder_at, name, told)
		--: is(one, thing.Thing); is(folder_at, String); is(name, String); is(told, doing.Copied)
		local path, to = disk.path_of(one.at), disk.path_of(thing.place(folder_at))
		if not path or not to then return nil end
		local parent, own_name = path:match("^(.*)/([^/]+)/*$")
		if not parent or not own_name then return nil end
		local steps = results.steps_with_progress()
		steps.now(folders.find_seen(o.folder(parent == "" and "/" or parent), own_name, thing.told_by(one), function(found)
			if found.is ~= "done" then return told(results.why(found), {}) end
			local entry, place = found.value, { folder = o.folder(to), name = name } --: is(place, folders.NewPlace)
			local running = nil --: is(running, Optional(results.Running))
			if entry.is == "file" then
				running = folders.add_copy(entry.file, place, function(copied) told(copied.is ~= "done" and results.why(copied) or nil, copied.is == "done" and copied.value.losses or {}) end)
			elseif entry.is == "folder" then
				if (to .. "/"):sub(1, #path + 1) == path .. "/" then return told("A folder can't be copied into itself.", {}) end
				running = folders.copy_folder(entry, place, nil, function(copied) told(copied.is ~= "done" and results.why(copied) or nil, copied.is == "done" and copied.value.losses or {}) end)
			else return told("Only files and folders can be copied.", {}) end
			local follow = running.follow_progress
			if follow then follow(steps.tell_progress) end
			steps.now(running)
		end))
		return steps.running
	end
	--: is_function(copy, { thing.Thing, String, String, doing.Copied }, { Optional(results.Running) })

	local files = { key = function(at) return disk.path_of(at) or at end, is_in_trash = function(at)
		local path = disk.path_of(at)
		return path ~= nil and trash.is_in(path)
	end, put_in_trash = put_in_trash, put_back = function(one, folder_at, name, told)
		local from, to = disk.path_of(one.at), disk.path_of(thing.place(folder_at))
		if not from or not to then return told(NOT_HERE) end
		trash.put_back(from, to .. "/" .. name, thing.told_by(one), function(why) told(why) end)
	end, keep_in_trash = function(at, content, told)
		local path = disk.path_of(at)
		if not path then return told(NOT_HERE) end
		trash.add(path, content, function(why) told(why) end)
	end, copy = copy } --: is(files, doing.Files)
	return files
end
