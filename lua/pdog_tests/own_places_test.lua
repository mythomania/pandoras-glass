-- Where the program keeps what is its own when its folders can't be written to (files.app_folders, linux.app_folders), with real folders whose rights are taken away, and that it starts then.
local own_places = require("files.app_folders")
local support = ...
local eq = support.eq
local T = {}

-- The program's folders below `home`, with `run` as the folder of the session. on_disk: whether the disk is said to be one that lasts, as the tests can be in a memory file system.
local function places(home, run, on_disk)
	local files = setmetatable({ get_file_system = function()
		local own = support.files.get_file_system()
		own.is_on_memory_file_system = function() return not on_disk end
		return own
	end }, { __index = support.files })
	return require("linux.app_folders")(support.libc, support.memory, files, function(name) return ({ HOME = home, XDG_RUNTIME_DIR = run })[name] end, "pdog")
end
local function made(...) assert(support.run(5, "mkdir", "-p", ...)) end
local function rights(mode, ...) assert(support.run(5, "chmod", mode, ...)) end
local function entries(path) return #assert(support.files.list_directory(path)) end

function T.a_folder_that_can_be_written_to_is_used_itself_and_nothing_is_created()
	local own = support.directory()
	made(own.path .. "/home", own.path .. "/run")
	local at = places(own.path .. "/home", own.path .. "/run", true)
	for _, which in ipairs({ "state", "cache", "data", "settings" }) do
		local place = assert(at.resolve_app_folder(which))
		eq(place.path, place.preferred_path)
		eq(place.is_persistent, true) eq(place.is_fallback_folder, false) eq(place.fallback_reason, nil)
	end
	eq(entries(own.path .. "/home"), 0) eq(entries(own.path .. "/run"), 0)
	-- It can be written to, but is gone with the next start of the computer.
	local state = assert(places(own.path .. "/home", own.path .. "/run", false).resolve_app_folder("state"))
	eq(state.is_persistent, false) eq(state.is_fallback_folder, false)
	own.remove()
end

function T.a_stand_in_has_what_was_kept_and_stays_for_the_next_start()
	local own = support.directory()
	local state = own.path .. "/home/.local/state/pdog"
	made(state .. "/stores", own.path .. "/run")
	own.write("home/.local/state/pdog/open.json", "before")
	rights("500", state)
	local first, second = assert(places(own.path .. "/home", own.path .. "/run", true).resolve_app_folder("state")), assert(places(own.path .. "/home", own.path .. "/run", true).resolve_app_folder("state"))
	eq(first.is_fallback_folder, true) eq(first.is_persistent, false) eq(first.preferred_path, state) eq(first.fallback_reason ~= nil, true)
	-- A second start has to find the one that runs, and copies nothing.
	eq(second.path, first.path)
	eq(support.files.find_file_type(first.path .. "/open.json"), nil)
	first.initialize_fallback_folder()
	eq(support.files.read_file(first.path .. "/open.json"), "before")
	assert(support.files.replace_file(first.path .. "/open.json", "after"))
	eq(own.read("home/.local/state/pdog/open.json"), "before")
	-- The next one that can't write either goes on with it.
	local next_one = assert(places(own.path .. "/home", own.path .. "/run", true).resolve_app_folder("state"))
	next_one.initialize_fallback_folder()
	eq(next_one.path, first.path) eq(support.files.read_file(next_one.path .. "/open.json"), "after") eq(next_one.find_unmerged_fallback_folder(), nil)
	rights("700", state)
	-- One that can has to know of it.
	local writes = assert(places(own.path .. "/home", own.path .. "/run", true).resolve_app_folder("state"))
	eq(writes.is_fallback_folder, false) eq(writes.find_unmerged_fallback_folder(), first.path)
	own.remove()
end

-- The one that runs and another start can find the folder in another state.
function T.what_another_start_hands_over_is_found_where_it_could_write()
	local own = support.directory()
	local home, run, state = own.path .. "/home", own.path .. "/run", own.path .. "/home/.local/state/pdog"
	made(state, run)
	local runs = assert(places(home, run, true).resolve_app_folder("state"))
	eq(#runs.list_other_existing_paths(), 0)
	rights("500", state)
	local asks = assert(places(home, run, true).resolve_app_folder("state"))
	eq(table.concat(runs.list_other_existing_paths(), " "), asks.path) eq(table.concat(asks.list_other_existing_paths(), " "), state)
	rights("700", state)
	local again = assert(places(home, run, true).resolve_app_folder("state"))
	eq(table.concat(again.list_other_existing_paths(), " "), asks.path)
	-- It only has what was asked for, and nothing that a run kept.
	eq(again.find_unmerged_fallback_folder(), nil)
	-- One that can't be removed would come again each time.
	local asked = require("pdog.open_requests").new({ files = support.files.get_file_system(), directory = own.path .. "/asked", now_unix_seconds = function() return 0 end, random_bytes = support.files.random })
	assert(asked.put({ "/one" }))
	rights("500", own.path .. "/asked") eq(#asked.take(), 0)
	rights("700", own.path .. "/asked") eq(#asked.take(), 1) eq(#asked.take(), 0)
	own.remove()
end

-- Two with different states, one after the other or at once.
function T.what_several_instances_share_stays_as_long_as_one_uses_it()
	local own = support.directory()
	local home, run = own.path .. "/home", own.path .. "/run"
	local data, cache = home .. "/.local/share/pdog", home .. "/.cache/pdog"
	made(data, cache, run)
	own.write("home/.local/share/pdog/things.txt", "on the disk")
	rights("500", data, cache)
	local first, second = places(home, run, true), places(home, run, true)
	local shared, cached = assert(first.resolve_app_folder("data")).path, assert(first.resolve_app_folder("cache")).path
	eq(assert(second.resolve_app_folder("data")).path, shared) eq(assert(second.resolve_app_folder("cache")).path, cached)
	eq(support.files.read_file(shared .. "/things.txt"), "on the disk")
	assert(support.files.replace_file(cached .. "/made", "again")) assert(support.files.replace_file(shared .. "/new.txt", "made in memory")) assert(support.files.replace_file(shared .. "/things.txt", "changed in memory"))
	first.remove_fallback_cache_folder()
	eq(support.files.read_file(cached .. "/made"), "again")
	rights("700", data, cache)
	-- A third one, which can write, leaves alone what the two use.
	local third = places(home, run, true)
	eq(assert(third.resolve_app_folder("data")).path, data) eq(assert(third.resolve_app_folder("cache")).path, cache)
	eq(support.files.read_file(shared .. "/new.txt"), "made in memory") eq(support.files.find_file_type(data .. "/new.txt"), nil) eq(support.files.read_file(cached .. "/made"), "again")
	first.release_app_folders()
	second.remove_fallback_cache_folder()
	eq(support.files.find_file_type(cached), nil)
	eq(assert(places(home, run, true).resolve_app_folder("data")).is_fallback_folder, false) eq(support.files.find_file_type(shared), "dir")
	second.release_app_folders()
	-- Once nobody does, the next start puts it into the folder, where nothing is replaced.
	local last = assert(places(home, run, true).resolve_app_folder("data"))
	eq(last.path, data) eq(support.files.find_file_type(shared), nil)
	eq(support.files.read_file(data .. "/new.txt"), "made in memory") eq(support.files.read_file(data .. "/things.txt"), "on the disk") eq(support.files.read_file(data .. "/things 2.txt"), "changed in memory")
	eq(require("files.fallback_folders").create_fallback_folders(support.files.get_file_system(), support.memory.view).read_renamed_paths(data)[shared .. "/things.txt"], data .. "/things 2.txt")
	own.remove()
end

-- Whoever asks removes the fallback folder if everything was merged, so nothing may be left out without an error.
function T.what_cannot_be_read_in_a_fallback_folder_is_an_error()
	local own, real = support.directory(), support.files.get_file_system()
	made(own.path .. "/fallback/notes")
	own.write("fallback/notes/new.txt", "only in memory")
	local folder, fallback = own.path .. "/folder", own.path .. "/fallback"
	local fails = {}
	local files = setmetatable({ list_directory = function(path)
		if fails.list and path == fallback .. "/notes" then return nil, "cannot list " .. path end
		return real.list_directory(path)
	end, open_file_for_reading = function(path)
		local file, why = real.open_file_for_reading(path)
		if file and fails.size then file.size = function() return nil, "cannot seek in " .. path end end
		return file, why
	end }, { __index = real })
	local fallback_folders = require("files.fallback_folders").create_fallback_folders(files, support.memory.view)
	fails.list = true
	local changed_paths, why = fallback_folders.get_changes_since_initialization(folder, fallback).list_relative_paths()
	eq(changed_paths, nil) eq(why, "cannot list " .. fallback .. "/notes")
	local is_merged, merge_error = fallback_folders.merge_user_files(folder, fallback)
	eq(is_merged, nil) eq(merge_error, "cannot list " .. fallback .. "/notes")
	fails = { size = true }
	is_merged, merge_error = fallback_folders.merge_user_files(folder, fallback)
	eq(is_merged, nil) eq(merge_error, "cannot seek in " .. fallback .. "/notes/new.txt")
	eq(real.find_file_type(folder .. "/notes/new.txt"), nil)
	fails = {}
	eq(fallback_folders.merge_user_files(folder, fallback), true)
	eq(real.read_file(folder .. "/notes/new.txt"), "only in memory")
	own.remove()
end

function T.without_any_folder_in_memory_there_is_still_a_path()
	local choose = own_places.create_app_folder_chooser(support.files.get_file_system(), support.files.random, support.memory.view, function() return nil end)
	local place = choose("/proc/none/pdog", function() return "nothing" end)
	eq(place.path, "/proc/none/pdog") eq(place.is_persistent, false) eq(place.fallback_reason ~= nil, true)
end

function T.what_fails_to_be_saved_is_told_until_it_is_saved()
	local own = support.directory()
	local sockets = support.connections(error)
	local told = {}
	local saving = require("files.save_queue")({ start = support.companions(sockets), files = support.files.get_file_system(), memory = support.memory, wait = sockets.wait_for_events, log = error,
		on_write_failure_changed = function(path, is_failing) told[#told + 1] = path:match("[^/]*$") .. (is_failing and " fails" or " is kept") end })
	made(own.path .. "/state")
	local function save(bytes)
		saving.replace(own.path .. "/state/open.json", bytes, function() end)
		saving.finish()
	end
	save("one") rights("500", own.path .. "/state") save("two") save("three") rights("700", own.path .. "/state") save("four")
	eq(table.concat(told, ", "), "open.json fails, open.json is kept")
	own.remove()
end

-- Without a compositor it goes as far as opening the first window.
function T.the_program_starts_whatever_it_cant_write_to()
	for _, denied in ipairs({ "home", "home/.local/state/pdog", "home/.local/share/pdog", "home/.cache/pdog", "home/.config/pdog" }) do
		local own = support.directory()
		made(own.path .. "/run", own.path .. "/" .. denied)
		rights("700", own.path .. "/run") rights("500", own.path .. "/" .. denied)
		local _, printed = support.run(60, "env", "-u", "XDG_STATE_HOME", "-u", "XDG_CACHE_HOME", "-u", "XDG_DATA_HOME", "-u", "XDG_CONFIG_HOME", "HOME=" .. own.path .. "/home", "XDG_RUNTIME_DIR=" .. own.path .. "/run", support.root .. "/bin/luajit", support.root .. "/lua/pdog/start.lua")
		assert(printed:find("no Wayland compositor", 1, true) and not printed:find("stack traceback", 1, true), denied .. ": " .. printed)
		rights("700", own.path .. "/" .. denied)
		own.remove()
	end
end

return T
