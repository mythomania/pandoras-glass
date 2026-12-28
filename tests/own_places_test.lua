-- Where the program keeps what is its own when its folders can't be written to (files.own_places, linux.own_places), with real folders whose rights are taken away, and that it starts then.
local own_places = require("files.own_places")
local support = ...
local eq = support.eq
local T = {}

-- The program's folders below `home`, with `run` as the folder of the session. on_disk: whether the disk is said to be one that lasts, as the tests can be in a memory file system.
local function places(home, run, on_disk)
	local files = setmetatable({ on_disk = function()
		local own = support.files.on_disk()
		own.is_in_memory = function() return not on_disk end
		return own
	end }, { __index = support.files })
	return require("linux.own_places")({ c = support.libc, memory = support.memory, files = files, name = "everything", getenv = function(name) return ({ HOME = home, XDG_RUNTIME_DIR = run })[name] end })
end
local function made(...) assert(support.run(5, "mkdir", "-p", ...)) end
local function rights(mode, ...) assert(support.run(5, "chmod", mode, ...)) end
local function entries(path) return #assert(support.files.list(path)) end

function T.a_folder_that_can_be_written_to_is_used_itself_and_nothing_is_created()
	local own = support.directory()
	made(own.path .. "/home", own.path .. "/run")
	local at = places(own.path .. "/home", own.path .. "/run", true)
	for _, which in ipairs({ "state", "cache", "data", "settings" }) do
		local place = assert(at.place(which))
		eq(place.path, place.stands_for)
		eq(place.lasts, true) eq(place.is_stand_in, false) eq(place.trouble, nil)
	end
	eq(entries(own.path .. "/home"), 0) eq(entries(own.path .. "/run"), 0)
	-- It can be written to, but is gone with the next start of the computer.
	local state = assert(places(own.path .. "/home", own.path .. "/run", false).place("state"))
	eq(state.lasts, false) eq(state.is_stand_in, false)
	own.remove()
end

function T.a_stand_in_has_what_was_kept_and_leaves_the_folder_as_it_is()
	local own = support.directory()
	local state = own.path .. "/home/.local/state/everything"
	made(state .. "/stores", own.path .. "/run")
	own.write("home/.local/state/everything/open.json", "before")
	rights("500", state)
	local first, second = assert(places(own.path .. "/home", own.path .. "/run", true).place("state")), assert(places(own.path .. "/home", own.path .. "/run", true).place("state"))
	eq(first.is_stand_in, true) eq(first.lasts, false) eq(first.stands_for, state) eq(first.trouble ~= nil, true)
	-- A second start has to find the one that runs, and copies nothing.
	eq(second.path, first.path)
	eq(support.files.kind(first.path .. "/open.json"), nil)
	first.begin()
	eq(support.files.read_file(first.path .. "/open.json"), "before")
	assert(support.files.replace_file(first.path .. "/open.json", "after"))
	eq(own.read("home/.local/state/everything/open.json"), "before")
	first.remove()
	eq(entries(own.path .. "/run"), 0)
	rights("700", state)
	own.remove()
end

-- The one that runs and another start can find the folder in another state.
function T.what_another_start_hands_over_is_found_where_it_could_write()
	local own = support.directory()
	local home, run, state = own.path .. "/home", own.path .. "/run", own.path .. "/home/.local/state/everything"
	made(state, run)
	local runs = assert(places(home, run, true).place("state"))
	eq(#runs.also(), 0)
	rights("500", state)
	local asks = assert(places(home, run, true).place("state"))
	eq(table.concat(runs.also(), " "), asks.path) eq(table.concat(asks.also(), " "), state)
	rights("700", state)
	eq(table.concat(assert(places(home, run, true).place("state")).also(), " "), asks.path)
	runs.remove()
	eq(entries(run), 0) eq(support.files.kind(state), "dir")
	-- One that can't be removed would come again each time.
	local asked = require("everything.asked").new({ files = support.files.on_disk(), directory = own.path .. "/asked", unix_time = function() return 0 end, random = support.files.random })
	assert(asked.put({ "/one" }))
	rights("500", own.path .. "/asked") eq(#asked.take(), 0)
	rights("700", own.path .. "/asked") eq(#asked.take(), 1) eq(#asked.take(), 0)
	own.remove()
end

function T.without_any_folder_in_memory_there_is_still_a_path()
	local choose = own_places.new({ files = support.files.on_disk(), random = support.files.random, view = support.memory.view, in_memory = function() return nil end })
	local place = choose("/proc/none/everything", function() return "nothing" end)
	eq(place.path, "/proc/none/everything") eq(place.lasts, false) eq(place.trouble ~= nil, true)
end

function T.what_fails_to_be_saved_is_told_until_it_is_saved()
	local own = support.directory()
	local sockets = support.connections(error)
	local told = {}
	local saving = require("files.saving")({ start = support.companions(sockets), files = support.files.on_disk(), memory = support.memory, wait = sockets.wait, log = error,
		told = function(path, is_failing) told[#told + 1] = path:match("[^/]*$") .. (is_failing and " fails" or " is kept") end })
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
	for _, denied in ipairs({ "home", "home/.local/state/everything", "home/.local/share/everything", "home/.cache/everything", "home/.config/everything" }) do
		local own = support.directory()
		made(own.path .. "/run", own.path .. "/" .. denied)
		rights("700", own.path .. "/run") rights("500", own.path .. "/" .. denied)
		local _, printed = support.run(60, "env", "-u", "XDG_STATE_HOME", "-u", "XDG_CACHE_HOME", "-u", "XDG_DATA_HOME", "-u", "XDG_CONFIG_HOME", "HOME=" .. own.path .. "/home", "XDG_RUNTIME_DIR=" .. own.path .. "/run", support.root .. "/bin/luajit", support.root .. "/lua/everything/start.lua")
		assert(printed:find("no Wayland compositor", 1, true) and not printed:find("stack traceback", 1, true), denied .. ": " .. printed)
		eq(entries(own.path .. "/run"), 0, denied)
		rights("700", own.path .. "/" .. denied)
		own.remove()
	end
end

return T
