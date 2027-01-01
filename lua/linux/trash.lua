-- files.trash as the desktops of Linux share it (specifications.freedesktop.org/trash, 1.0).
--
--   trash({ at, files, home, data, user, zone, now_unix_seconds, later }) -> a Trash
--     at(path) -> a folder.Folder. files: files.file_system's Files. home: the person's own directory. data: $XDG_DATA_HOME. user: their number. zone: the clocks here (times.time_zones)
--     later(run): runs it once the program has done what waits; nil: a list is read in one piece
--
-- Listed are the home trash and, of every mounted file system, "$topdir/.Trash/$uid" (only if ".Trash" is a real directory with the sticky bit) and "$topdir/.Trash-$uid",
-- as the specification's "Trash directories" has them. Items are put into the home trash and ".Trash-$uid" only.
local days = require("times.days")
local folder = require("folders.folder")
local move_items = require("files.move_items")
local file_system = require("files.file_system")
local paths = require("path")
local results = require("results")
local trashes = require("files.trash")
local time_zones = require("times.time_zones")

--: local Put = trashes.TrashedPathCallback
--: local Told = trashes.TrashCompletionCallback
--: local Noted = trashes.TrashInfo
--: Options = {
--:   at = Function({ String }, { folder.Folder }),
--:   files = file_system.FileSystem,
--:   home = String,
--:   data = String,
--:   user = Number,
--:   zone = time_zones.TimeZone,
--:   now_unix_seconds = Function({}, { Number }),
--:   later = Optional(Function({ Function({}, {}) }, {})),
--: }
-- top: the paths in what is noted begin below it; "" for whole ones.
--: Place = { things = String, notes = String, top = String }

local NOTE = ".trashinfo"
-- So many notes are read before the program does something else.
local SLICE = 200
-- proc_pid_mountinfo(5): file systems that hold no files of a person, or that mount something when they're looked into (autofs).
local NOT_DISKS = { proc = true, sysfs = true, devtmpfs = true, devpts = true, cgroup = true, cgroup2 = true, securityfs = true, debugfs = true, tracefs = true, pstore = true, bpf = true, configfs = true, mqueue = true, hugetlbfs = true, autofs = true, binfmt_misc = true, fusectl = true, efivarfs = true, nsfs = true, rpc_pipefs = true }
--: is(NOT_DISKS, Set(String))

local function name_of(path)
	--: is(path, String)
	--: returns(String)
	return path:match("[^/]*$") or path
end

local function trash(o)
	--: is(o, Options)
	--: returns(trashes.Trash)
	local files = o.files
	local own, on_others = o.data .. "/Trash", "/.Trash-" .. o.user

	-- "Trash directories": what is on another disk goes to a trash there, as nothing can be moved from one to another in one step.
	local function top_of(path)
		--: is(path, String)
		--: returns(Optional(String))
		local mine, device = files.status(o.home), nil
		--: is(device, Optional(Number))
		repeat
			path = paths.dirname(path)
			local there = files.status(path)
			device = there and there.device_id
		until device or path == "/"
		if not mine or not device or device == mine.device_id then return nil end
		while path ~= "/" do
			local above = files.status(paths.dirname(path))
			if not above or above.device_id ~= device then break end
			path = paths.dirname(path)
		end
		return path == "/" and "" or path
	end

	local function place_for(path)
		--: is(path, String)
		--: returns(Optional(Place), Optional(String))
		local top = top_of(path)
		local trash = top and top .. on_others or own
		local place = { things = trash .. "/files", notes = trash .. "/info", top = top or "" } --: is(place, Place)
		for _, one in ipairs({ place.things, place.notes }) do
			local ok, why = files.create_private_directories(one)
			if not ok then return nil, one .. " can't be created: " .. tostring(why) end
		end
		return place, nil
	end

	local function note_of(path, top, at)
		--: is(path, String)
		--: is(top, String)
		--: is(at, Optional(Number))
		--: returns(String)
		if top ~= "" and path:sub(1, #top + 1) == top .. "/" then path = path:sub(#top + 2) end
		local day, hour, minute, second = days.date_and_time_from_clock(time_zones.clock_from_unix_seconds(o.zone, at or o.now_unix_seconds()))
		return "[Trash Info]\nPath=" .. path:gsub("[^%w%-%._~/]", function(one)
			--: is(one, String)
			return ("%%%02X"):format(one:byte() or 0)
		end) .. ("\nDeletionDate=%04d-%02d-%02dT%02d:%02d:%02d\n"):format(day.year, day.month, day.day, hour, minute, second)
	end

	-- The place is noted first, so that nothing is ever in the trash that nobody knows the place of. Whoever makes the note has the name.
	-- as: what is noted instead of the path and the time of now.
	local function take_name(path, told, as)
		--: is(path, String)
		--: is(told, Function({ Optional(Place), String }, {}))
		--: is(as, Optional(Noted))
		--: returns()
		local place, why = place_for(path)
		if not place then return told(nil, why or "") end
		local there, notes, name = place, o.at(place.notes), name_of(as and as.origin or path)
		local add, stem, ending = notes.add_file, name:match("^(.+)(%.[^.]+)$")
		if not add then return told(nil, "can't write to " .. there.notes) end
		local function try(number)
			--: is(number, Number)
			--: returns()
			local free = number == 1 and name or (stem or name) .. " " .. number .. (ending or "")
			if not files.is_path_free(there.things .. "/" .. free) then return try(number + 1) end
			add({ name = free .. NOTE, content = note_of(as and as.origin or path, there.top, as and as.trashed_at_unix_seconds) }, function(added)
				if added.discriminator == "done" then return told(there, free) end
				if not files.is_path_free(there.notes .. "/" .. free .. NOTE) then return try(number + 1) end
				told(nil, results.error_message_from_result(added))
			end)
		end
		try(1)
	end

	local move = move_items({ get_folder = o.at, files = files })
	local shared = "/.Trash/" .. o.user

	local function is_in(path)
		--: is(path, String)
		--: returns(Boolean)
		return path:sub(1, #own + 7) == own .. "/files/" or path:find(on_others .. "/files/", 1, true) ~= nil or path:find(shared .. "/files/", 1, true) ~= nil
	end

	-- Without it nothing is lost, so nobody is told if that can't be done.
	local function forget(path)
		--: is(path, String)
		--: returns()
		local things, name = path:match("^(.*)/files/([^/]+)$")
		if things and name and is_in(path) then files.remove_file_or_link(things .. "/info/" .. name .. NOTE) end
	end

	-- proc_pid_mountinfo(5): what would break the line is written in octal.
	local function whole(text)
		--: is(text, String)
		--: returns(String)
		return (text:gsub("\\(%d%d%d)", function(digits)
			--: is(digits, String)
			return string.char((tonumber(digits, 8) or 0) % 256)
		end))
	end
	-- Every trash that is there now. "Trash directories": an administrator's "$topdir/.Trash" counts only as a directory, not a link, with the sticky bit.
	local function places()
		--: returns(List(Place))
		local out, is_taken = {}, {} --: is(out, List(Place)); is(is_taken, Set(String))
		local function add(trash, top)
			--: is(trash, String); is(top, String)
			--: returns()
			if is_taken[trash] or files.find_file_type(trash .. "/files") ~= "dir" or files.is_link(trash) then return end
			is_taken[trash] = true
			out[#out + 1] = { things = trash .. "/files", notes = trash .. "/info", top = top }
		end
		add(own, "")
		for line in (files.read_file("/proc/self/mountinfo") or ""):gmatch("[^\n]+") do
			local path, type_ = line:match("^%d+ %d+ %S+ %S+ (%S+) .-%- (%S+)")
			if not path or not type_ or NOT_DISKS[type_] then continue end
			local top = whole(path)
			if top == "/" then top = "" end
			local all = files.status(top .. "/.Trash")
			if all and all.file_type == "dir" and all.has_sticky_bit then add(top .. shared, top) end
			add(top .. on_others, top)
		end
		return out
	end

	-- "Contents of a trash directory": Path is written as in a URL, from the top directory on unless it begins with "/"; DeletionDate is what the clocks here showed.
	local function read_note(place, name)
		--: is(place, Place); is(name, String)
		--: returns(Optional(Noted))
		local text = files.read_file(place.notes .. "/" .. name .. NOTE)
		local path = text and text:match("^%[Trash Info%]") and text:match("\nPath=([^\r\n]*)")
		if not text or not path then return nil end
		path = path:gsub("%%(%x%x)", function(digits)
			--: is(digits, String)
			return string.char(tonumber(digits, 16) or 0)
		end)
		if path == "" or path:find("%z") then return nil end
		if path:sub(1, 1) ~= "/" then path = place.top .. "/" .. path end
		local year, month, day, hour, minute, second = text:match("\nDeletionDate=(%d+)-(%d+)-(%d+)T(%d+):(%d+):(%d+)")
		local on = { year = tonumber(year) or 0, month = tonumber(month) or 0, day = tonumber(day) or 0 } --: is(on, days.Day)
		local at = year and days.is_valid_day(on) and time_zones.unix_seconds_from_clock(o.zone, days.clock_from_date_and_time(on, tonumber(hour) or 0, tonumber(minute) or 0, tonumber(second) or 0)) or nil
		local noted = { path = place.things .. "/" .. name, origin = path, trashed_at_unix_seconds = at } --: is(noted, Noted)
		return noted
	end

	return { move_path_to_trash = function(path, seen, told, as)
		take_name(path, function(place, name)
			if not place then return told(nil, name) end
			local to = place.things .. "/" .. name
			move(path, to, seen, function(why)
				if not why then return told(to, "") end
				forget(to)
				told(nil, why)
			end)
		end, as)
	end, list_trash_items = function(told)
		local out, all, later = {}, places(), o.later --: is(out, List(Noted))
		-- The names of the notes of one trash, and how far they are read.
		local names, at, of = {}, 0, 0 --: is(names, List(String)); is(at, Number); is(of, Number)
		local function go_on()
			for _ = 1, later and SLICE or math.huge do
				local place = all[of]
				local name = names[at + 1]
				if not place or not name then
					of = of + 1
					place = all[of]
					if not place then return told(out) end
					names, at = {}, 0
					for _, one in ipairs(files.list_directory(place.notes) or {}) do
						if one.name:sub(-#NOTE) == NOTE and #one.name > #NOTE then names[#names + 1] = one.name:sub(1, -#NOTE - 1) end
					end
					continue
				end
				at = at + 1
				-- A note alone says nothing: it's made before the item is moved, and can be left over.
				local noted = not files.is_path_free(place.things .. "/" .. name) and read_note(place, name) or nil
				if noted then out[#out + 1] = noted end
			end
			if later then later(go_on) end
		end
		go_on()
	end, find_trash_info = function(path)
		local things, name = path:match("^(.*/files)/([^/]+)$")
		if not things or not name then return nil end
		for _, place in ipairs(places()) do if place.things == things then return read_note(place, name) end end
		return nil
	end, list_trash_folders = function()
		local out = {} --: is(out, List(String))
		for i, place in ipairs(places()) do out[i] = place.things end
		return out
	end, restore_from_trash = function(path, to, seen, told)
		move(path, to, seen, function(why)
			if not why then forget(path) end
			told(why)
		end)
	end, add_file_content = function(path, content, told)
		take_name(path, function(place, name)
			if not place then return told(nil, name) end
			local add = o.at(place.things).add_file
			if not add then return told(nil, "can't write to " .. place.things) end
			add({ name = name, content = content }, function(added)
				local new_path = place.things .. "/" .. name
				if added.discriminator == "done" then return told(new_path, "") end
				forget(new_path)
				told(nil, results.error_message_from_result(added))
			end)
		end)
	end, delete_permanently = function(path, seen, told)
		return folder.remove_entry_with_contents_if_unchanged(o.at(paths.dirname(path)), name_of(path), seen, function(gone)
			if gone.discriminator ~= "done" then return told(results.error_message_from_result(gone)) end
			forget(path)
			told(nil)
		end)
	end, is_in_trash = is_in }
end

return trash
