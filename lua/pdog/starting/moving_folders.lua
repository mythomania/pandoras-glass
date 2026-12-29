-- Moves the folders of the program from its earlier name to the one it has now, each by one rename: `start=pdog.starting.moving_folders`, which bin/pdog runs as long as there is a folder with the earlier name, before
-- anything of this version creates one with the new name. Linux only. Whatever is still under the earlier name afterwards is used there (files.earlier_name), and the next start tries again.
--
-- It writes what the person has to know, a line for each. That is nothing where the folders are only left for later:
--   while a program that uses them runs, of this version or an earlier one: a start then reaches that one
--   while something of the state or the data is only in memory (files.own_places): it goes back into its folder first, at the start after this
-- If one can't be renamed, those that were go back, so that all are under one name and an earlier version finds them, too.
local earlier_name = require("files.earlier_name")
local own_places = require("files.own_places")
local passing = require("pdog.starting.passing")
local paths = require("path")

--: local OwnFolder = own_places.OwnFolder
--: FolderMove = { folder_kind = OwnFolder, earlier_path = String, later_path = String }

-- The state last, as the name by which a running program is found depends on where that is.
local ALL = { "settings", "data", "cache", "state" } --: is(ALL, List(OwnFolder))
local HOLDS = { settings = "settings", data = "data", cache = "cache", state = "open windows, unsaved text and clipboard history" } --: is(HOLDS, Map(String, String))

return function(outside)
	--: is(outside, passing.Outside)
	if not outside.is_linux then return true end
	local few = outside.few(nil)
	local c, memory = few.c, few.memory
	local files = require("linux.files")(c, memory)
	local disk, own_folders = files.on_disk(), require("linux.own_places")
	local function folders_of(getenv)
		--: is(getenv, Function({ String }, { Optional(String) }))
		return own_folders(c, memory, files, getenv, nil).folder_of_all
	end
	--: is_function(folders_of, { Function({ String }, { Optional(String) }) }, { Function({ OwnFolder }, { String }) })
	local folder_of = folders_of(outside.getenv)

	-- Two starts at once do this one after the other. Released when this process ends.
	disk.make_private(folder_of("state"))
	local lock = files.open(folder_of("state"))
	local fd = lock and lock.fd
	if fd then c.flock(fd, c.LOCK_EX) end

	local function tell(text) outside.write(text .. "\n") end
	--: is_function(tell, { String }, {})
	local to_move = {} --: is(to_move, List(FolderMove))
	for _, which in ipairs(ALL) do
		local before, now = paths.join(folder_of(which), earlier_name.EARLIER), paths.join(folder_of(which), earlier_name.NAME)
		if disk.kind(before) ~= "dir" then continue end
		if disk.is_free(now) then to_move[#to_move + 1] = { folder_kind = which, earlier_path = before, later_path = now }
		-- What the cache has is made again.
		elseif which ~= "cache" then
			tell(("There are two folders for %s. %s is used, and %s isn't. To use the other one, quit the app and swap their names."):format(HOLDS[which] or which, now, before))
		end
	end
	if #to_move == 0 then return true end

	-- Whether a process is the app itself, not a program that it was started for (start=MODULE), and uses one of these folders.
	local function uses_them(number)
		--: is(number, String)
		local words, is_app = {}, false --: is(words, List(String))
		for one in (disk.read_file("/proc/" .. number .. "/cmdline") or ""):gmatch("([^%z]*)%z") do words[#words + 1] = one end
		for i, one in ipairs(words) do
			if one:find("/lua/" .. earlier_name.EARLIER .. "/start.lua", 1, true) or one:find("/lua/" .. earlier_name.NAME .. "/start.lua", 1, true) then is_app = not (words[i + 1] or ""):find("^start=") end
		end
		-- That of another user can't be read.
		local all = is_app and disk.read_file("/proc/" .. number .. "/environ")
		if not all then return false end
		local set = {} --: is(set, Map(String, String))
		for name, value in all:gmatch("([^=%z]+)=([^%z]*)") do set[name] = value end
		local theirs = folders_of(function(name) return set[name] end)
		for _, one in ipairs(to_move) do if theirs(one.folder_kind) == folder_of(one.folder_kind) then return true end end
		return false
	end
	--: is_function(uses_them, { String }, { Boolean })
	for _, one in ipairs(disk.list("/proc") or {}) do if one.name:find("^%d+$") and uses_them(one.name) then return true end end
	for _, one in ipairs(to_move) do
		if one.folder_kind == "state" or one.folder_kind == "data" then
			local place = own_folders(c, memory, files, outside.getenv, nil).state_place_for(one.earlier_path)
			if place.is_stand_in or place.left_over() then return true end
		end
	end

	for i, one in ipairs(to_move) do
		local ok, why = disk.rename_to_free(one.earlier_path, one.later_path)
		if ok then continue end
		tell(("The app is called %s now, but %s can't be renamed: %s. Its folders keep the name %s until a start can rename them."):format(earlier_name.NAME, one.earlier_path, why or "unknown reason", earlier_name.EARLIER))
		for back = i - 1, 1, -1 do
			local other = to_move[back]
			if not other then continue end
			local is_back, trouble = disk.rename_to_free(other.later_path, other.earlier_path)
			if not is_back then tell(("%s stays, as it can't be renamed back: %s."):format(other.later_path, trouble or "unknown reason")) end
		end
		return true
	end
	for _, one in ipairs(to_move) do disk.sync_dir(folder_of(one.folder_kind)) end
	return true
end
