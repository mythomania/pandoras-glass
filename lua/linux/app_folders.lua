-- Which folders the program keeps what is its own in, on Linux: those of the XDG Base Directory Specification (0.8), or what stands in for them in memory (files.app_folders). With the C library alone, as a
-- start that only passes something on has to find the same ones.
--
--   own_places(c, memory, files, getenv, name) -> OwnPlaces; files: linux.files'. name: of the program, or nil: it has no folders of its own
--     own_place(which) -> the OwnPlace of "state", "cache", "data" or "settings", the same each time, or nil and why. That of the state isn't begun yet, and what an earlier run left in its stand-in isn't
--       taken over yet: whoever asked can be a start that only passes something on. Of the data it is: what is only in its stand-in is in the folder then, or the place is that stand-in
--     state_place_for(path) -> the OwnPlace for a state folder that the person named. folder_of_all(which): the folder that the system has for this of all programs
--     drop_cache(): removes a stand-in for the cache, unless another instance uses it: for the end of the program. release_all(): this one uses none of them any more, as when the process ends
-- The cache and the data are shared by all instances, also those with another state. Each holds a lock on the folders that stand in for as long as it runs, so that nobody takes them away.
local libc = require("c.libc")
local linux_files = require("linux.files")
local memories = require("bind.memory")
local app_folders = require("files.app_folders")
local path = require("path")
local fallback_folders = require("files.fallback_folders")

--: local OwnFolder = app_folders.AppFolderKind


-- What the cache had is made again.
local BEGINS = { cache = function() return "nothing" end, data = function() return "link" end, state = app_folders.choose_initial_state_content } --: is(BEGINS, Map(String, fallback_folders.ChooseInitialContent))

-- So often another start can take a stand-in away just before this one says that it uses it.
local MOST_TRIES = 20

return function(c, memory, files, getenv, name)
	--: is(c, libc.Library); is(memory, memories.Memory); is(files, linux_files.M); is(getenv, Function({ String }, { Optional(String) })); is(name, Optional(String))
	local function env(variable)
		--: is(variable, String)
		--: returns(Optional(String))
		local v = getenv(variable)
		return v ~= "" and v or nil
	end
	local function folder_of_all(which)
		--: is(which, OwnFolder)
		--: returns(String)
		local home = env("HOME") or "/"
		if which == "state" then return env("XDG_STATE_HOME") or path.join(home, ".local/state") end
		if which == "cache" then return env("XDG_CACHE_HOME") or path.join(home, ".cache") end
		if which == "data" then return env("XDG_DATA_HOME") or path.join(home, ".local/share") end
		return env("XDG_CONFIG_HOME") or path.join(home, ".config")
	end
	-- That of the session is the user's alone, says the specification. In /dev/shm everybody can create something, so the folder there counts only if it's one of this user that nobody else can open.
	-- Made only once the first one won't do.
	local function folder_in_memory(number, is_made)
		--: is(number, Number); is(is_made, Boolean)
		--: returns(Optional(String))
		if number == 1 then return env("XDG_RUNTIME_DIR") or "" end
		if number > 2 then return nil end
		local shared, there = ("/dev/shm/pdog-%d"):format(c.getuid()), c.new.stat(1)
		if is_made then c.mkdir(shared, 448) end -- 0700
		local mode = c.lstat(shared, there) and there:get_st_mode(0) or 0
		return mode == 16384 + 448 and there:get_st_uid(0) == c.getuid() and shared or "" -- S_IFDIR + 0700
	end
	local on_disk = files.get_file_system()
	local taking = fallback_folders.new(on_disk, memory.view)
	local choose = app_folders.new(on_disk, files.random, memory.view, folder_in_memory)

	-- Says that this process uses a stand-in, until release() -> release, or nil. is_alone: only if nobody else does, and nobody can begin to; else it waits for one who has it alone, who won't take long.
	-- It ends with the process, whatever ends that. nil is also the answer for a stand-in that was taken away meanwhile.
	local function use(stand_in, is_alone)
		--: is(stand_in, String); is(is_alone, Boolean)
		--: returns(Optional(Function({}, {})))
		local folder = files.open_file_for_reading(stand_in)
		local fd = folder and folder.fd
		if not folder or not fd then return nil end
		local ok = c.flock(fd, is_alone and c.LOCK_EX + c.LOCK_NB or c.LOCK_SH)
		local mine, there = files.open_item_handle(("/proc/self/fd/%d"):format(fd:get_number()), true), files.status(stand_in)
		local own = mine and mine.status()
		if mine then mine.close() end
		if not ok or not own or not there or own.inode_number ~= there.inode_number or own.device_id ~= there.device_id then
			folder:close()
			return nil
		end
		return function() folder:close() end
	end

	local chosen, used = {}, {} --: is(chosen, Map(String, app_folders.AppFolder)); is(used, Map(String, Function({}, {})))
	-- One that several instances share.
	local function shared_place(which, at, begins)
		--: is(which, OwnFolder); is(at, String); is(begins, fallback_folders.ChooseInitialContent)
		--: returns(app_folders.AppFolder)
		local tries = 0
		while true do
			tries = tries + 1
			local place = choose(at, begins)
			if not place.is_fallback_folder then
				if which == "cache" then
					for _, one in ipairs(place.list_other_existing_paths()) do
						local release = use(one, true)
						if release then
							taking.remove_fallback_folder(one)
							release()
						end
					end
					return place
				end
				local left = place.find_unmerged_fallback_folder()
				local release = left and use(left, true)
				-- While another instance goes on in the stand-in, a later start takes over what is in it.
				if not left or not release then return place end
				local ok, why = taking.merge_user_files(at, left)
				if ok then taking.remove_fallback_folder(left) end
				release()
				if ok then return place end
				place = place.use_fallback_folder(left, why or "it can't be written to")
			end
			local release = use(place.path, false)
			if release then
				used[which] = release
				place.initialize_fallback_folder()
				return place
			end
			-- It was taken away between the two. Where there are no such locks, nobody else gets one either, so nobody takes it away.
			if tries >= MOST_TRIES then
				place.initialize_fallback_folder()
				return place
			end
		end
	end
	local function own_place(which)
		--: is(which, OwnFolder)
		--: returns(Optional(app_folders.AppFolder), Optional(String))
		if not name then return nil, "this app has no directories of its own" end
		local known = chosen[which]
		if known then return known end
		local at, begins = path.join(folder_of_all(which), name), BEGINS[which]
		-- What can't be written to the settings file is kept with the state (pdog.settings), so that one needs no stand-in.
		local own = not begins and app_folders.app_folder_from_path(on_disk, at) or begins and (which == "state" and choose(at, begins) or shared_place(which, at, begins)) or app_folders.app_folder_from_path(on_disk, at)
		chosen[which] = own
		return own
	end
	local own = { resolve_app_folder = own_place, get_base_directory = folder_of_all, choose_state_folder = function(at) return choose(at, app_folders.choose_initial_state_content) end, release_app_folders = function()
		for which, release in pairs(used) do
			release()
			used[which] = nil
		end
	end, remove_fallback_cache_folder = function()
		local place, release = chosen.cache, used.cache
		if not place or not place.is_fallback_folder or not release then return end
		release()
		used.cache = nil
		local is_alone = use(place.path, true)
		if not is_alone then return end
		taking.remove_fallback_folder(place.path)
		is_alone()
	end } --: is(own, app_folders.AppFolders)
	return own
end
