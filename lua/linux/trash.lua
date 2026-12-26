-- files.trash as the desktops of Linux share it (specifications.freedesktop.org/trash, 1.0).
--
--   trash({ at, files, home, data, user, zone, unix_time }) -> a Trash
--     at(path) -> a folder.Folder. files: files.on_disk's Files. home: the person's own directory. data: $XDG_DATA_HOME. user: their number. zone: the clocks here (times.zones)
local days = require("times.days")
local folder = require("folders.folder")
local on_disk = require("files.on_disk")
local paths = require("path")
local results = require("results")
local trashes = require("files.trash")
local zones = require("times.zones")

--: local Put = trashes.Put
--: local Told = trashes.Told
--: Options = { at = Function({ String }, { folder.Folder }), files = on_disk.Files, home = String, data = String, user = Number, zone = zones.Zone, unix_time = Function({}, { Number }) }
-- top: the paths in what is noted begin below it; "" for whole ones.
--: Place = { things = String, notes = String, top = String }

local NOTE = ".trashinfo"

local function name_of(path)
	--: is(path, String)
	return path:match("[^/]*$") or path
end

local function trash(o)
	--: is(o, Options)
	local files = o.files
	local own, on_others = o.data .. "/Trash", "/.Trash-" .. o.user

	-- "Trash directories": what is on another disk goes to a trash there, as nothing can be moved from one to another in one step.
	local function top_of(path)
		--: is(path, String)
		local mine, device = files.status(o.home), nil
		--: is(device, Optional(Number))
		repeat
			path = paths.dirname(path)
			local there = files.status(path)
			device = there and there.device
		until device or path == "/"
		if not mine or not device or device == mine.device then return nil end
		while path ~= "/" do
			local above = files.status(paths.dirname(path))
			if not above or above.device ~= device then break end
			path = paths.dirname(path)
		end
		return path == "/" and "" or path
	end
	--: is_function(top_of, { String }, { Optional(String) })

	local function place_for(path)
		--: is(path, String)
		local top = top_of(path)
		local trash = top and top .. on_others or own
		local place = { things = trash .. "/files", notes = trash .. "/info", top = top or "" } --: is(place, Place)
		for _, one in ipairs({ place.things, place.notes }) do
			local ok, why = files.make_private(one)
			if not ok then return nil, one .. " can't be made: " .. tostring(why) end
		end
		return place, nil
	end
	--: is_function(place_for, { String }, { Optional(Place), Optional(String) })

	local function note_of(path, top)
		--: is(path, String)
		--: is(top, String)
		if top ~= "" and path:sub(1, #top + 1) == top .. "/" then path = path:sub(#top + 2) end
		local day, hour, minute, second = days.parts(zones.clock(o.zone, o.unix_time()))
		return "[Trash Info]\nPath=" .. path:gsub("[^%w%-%._~/]", function(one)
			--: is(one, String)
			return ("%%%02X"):format(one:byte() or 0)
		end) .. ("\nDeletionDate=%04d-%02d-%02dT%02d:%02d:%02d\n"):format(day.year, day.month, day.day, hour, minute, second)
	end

	-- The place is noted first, so that nothing is ever in the trash that nobody knows the place of. Whoever makes the note has the name.
	local function take_name(path, told)
		--: is(path, String)
		--: is(told, Function({ Optional(Place), String }, {}))
		local place, why = place_for(path)
		if not place then return told(nil, why or "") end
		local there, notes, name = place, o.at(place.notes), name_of(path)
		local add, stem, ending = notes.add_file, name:match("^(.+)(%.[^.]+)$")
		if not add then return told(nil, "nothing can be written into " .. there.notes) end
		local function try(number)
			--: is(number, Number)
			local free = number == 1 and name or (stem or name) .. " " .. number .. (ending or "")
			if not files.is_free(there.things .. "/" .. free) then return try(number + 1) end
			add({ name = free .. NOTE, content = note_of(path, there.top) }, function(added)
				if added.is == "done" then return told(there, free) end
				if not files.is_free(there.notes .. "/" .. free .. NOTE) then return try(number + 1) end
				told(nil, results.why(added))
			end)
		end
		--: is_function(try, { Number }, {})
		try(1)
	end
	--: is_function(take_name, { String, Function({ Optional(Place), String }, {}) }, {})

	local function move(from, to, told)
		--: is(from, String)
		--: is(to, String)
		--: is(told, Told)
		local name = name_of(from)
		folder.find(o.at(paths.dirname(from)), name, function(found)
			if found.is ~= "done" then return told(results.why(found)) end
			local one, place = found.value, { folder = o.at(paths.dirname(to)), name = name_of(to) } --: is(place, folder.NewPlace)
			if one.is == "file" and one.move_to then one.move_to(place, function(moved) told(moved.is ~= "done" and results.why(moved) or nil) end)
			elseif one.is == "folder" and one.move_to then one.move_to(place, function(moved) told(moved.is ~= "done" and results.why(moved) or nil) end)
			else
				local ok, why = files.rename_to_free(from, to)
				told(not ok and (why or "it can't be moved") or nil)
			end
		end)
	end
	--: is_function(move, { String, String, Told }, {})

	local function is_in(path)
		--: is(path, String)
		return path:sub(1, #own + 7) == own .. "/files/" or path:find(on_others .. "/files/", 1, true) ~= nil
	end
	--: is_function(is_in, { String }, { Boolean })

	-- Without it nothing is lost, so nobody is told if that can't be done.
	local function forget(path)
		--: is(path, String)
		local things, name = path:match("^(.*)/files/([^/]+)$")
		if things and name and is_in(path) then files.remove(things .. "/info/" .. name .. NOTE) end
	end

	return { put = function(path, told)
		take_name(path, function(place, name)
			if not place then return told(nil, name) end
			local to = place.things .. "/" .. name
			move(path, to, function(why)
				if not why then return told(to, "") end
				forget(to)
				told(nil, why)
			end)
		end)
	end, put_back = function(path, to, told)
		move(path, to, function(why)
			if not why then forget(path) end
			told(why)
		end)
	end, add = function(path, content, told)
		take_name(path, function(place, name)
			if not place then return told(name) end
			local add = o.at(place.things).add_file
			if not add then return told("nothing can be written into " .. place.things) end
			add({ name = name, content = content }, function(added)
				if added.is == "done" then return told(nil) end
				forget(place.things .. "/" .. name)
				told(results.why(added))
			end)
		end)
	end, delete = function(path, told)
		return folder.remove_at(o.at(paths.dirname(path)), name_of(path), function(gone)
			if gone.is ~= "done" then return told(results.why(gone)) end
			forget(path)
			told(nil)
		end)
	end, is_in = is_in }
end
--: is_function(trash, { Options }, { trashes.Trash })

return trash
