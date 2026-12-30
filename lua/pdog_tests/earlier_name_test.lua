-- What the program left under its earlier name (files.former_app_name), and that the first start moves it (pdog.startup.folder_migration), with real folders.
local earlier_name = require("files.former_app_name")
local moved_settings = require("pdog.startup.settings_path_migration")
local support = ...
local eq = support.eq
local T = {}

local disk = support.files.on_disk()
local IN = { settings = ".config", data = ".local/share", cache = ".cache", state = ".local/state" }

local function made(...) assert(support.run(5, "mkdir", "-p", ...)) end
local function rights(mode, ...) assert(support.run(5, "chmod", mode, ...)) end
local function put(own, path, text)
	made(own.path .. "/" .. path:match("^(.*)/"))
	own.write(path, text)
end
-- before, now: which of the four there are under each name
local function begun(before, now)
	local own = support.directory()
	made(own.path .. "/run")
	rights("700", own.path .. "/run")
	for which in before:gmatch("%a+") do put(own, IN[which] .. "/everything/file", "earlier " .. which) end
	for which in now:gmatch("%a+") do put(own, IN[which] .. "/pdog/file", "new " .. which) end
	return own
end
local function command(own)
	return { "env", "-i", "PATH=/usr/bin:/bin:/run/current-system/sw/bin", "HOME=" .. own.path, "XDG_RUNTIME_DIR=" .. own.path .. "/run", support.root .. "/bin/luajit", support.root .. "/lua/pdog/start.lua",
		"start=pdog.startup.folder_migration" }
end
local function move(own)
	local ok, printed = support.run(20, unpack(command(own)))
	assert(ok, printed)
	return printed
end
-- What is in each folder, in the order of the names: "cache: earlier cache". The other name comes with "still".
local function seen(own)
	local out = {}
	for which, place in pairs(IN) do
		for _, name in ipairs({ "pdog", "everything" }) do
			local text = support.files.read_file(own.path .. "/" .. place .. "/" .. name .. "/file")
			if text then out[#out + 1] = (name == "pdog" and "" or "still ") .. text end
		end
	end
	table.sort(out)
	return table.concat(out, ", ")
end

function T.all_four_folders_move_and_nothing_is_said()
	local own = begun("settings data cache state", "")
	eq(move(own), "") eq(seen(own), "earlier cache, earlier data, earlier settings, earlier state")
	eq(move(own), "") eq(seen(own), "earlier cache, earlier data, earlier settings, earlier state")
	own.remove()
end

function T.a_folder_that_exists_is_never_replaced()
	local own = begun("settings data cache state", "settings cache")
	local said = move(own)
	eq(seen(own), "earlier data, earlier state, new cache, new settings, still earlier cache, still earlier settings")
	assert(said:find("two folders for settings", 1, true) and not said:find("cache", 1, true), said)
	own.remove()
end

function T.without_an_earlier_version_nothing_is_created()
	local own = begun("", "")
	eq(move(own), "") eq(seen(own), "")
	for _, place in pairs(IN) do for _, name in ipairs({ "pdog", "everything" }) do eq(disk.find_file_type(own.path .. "/" .. place .. "/" .. name), nil) end end
	own.remove()
end

function T.if_one_cant_be_moved_all_go_back()
	local own = begun("settings data cache state", "")
	rights("500", own.path .. "/.cache")
	local said = move(own)
	eq(seen(own), "still earlier cache, still earlier data, still earlier settings, still earlier state")
	assert(said:find(own.path .. "/.cache/everything can't be renamed", 1, true), said)
	-- They're used where they are.
	for _, place in pairs(IN) do eq(earlier_name.path_in(disk, own.path .. "/" .. place), own.path .. "/" .. place .. "/everything") end
	rights("700", own.path .. "/.cache")
	eq(move(own), "") eq(seen(own), "earlier cache, earlier data, earlier settings, earlier state")
	own.remove()
end

-- Runs the move while a process runs that looks like the app, with this folder as its home.
local function move_beside(own, lua_folder, home)
	local line = command(own)
	for i, word in ipairs(line) do line[i] = "'" .. word .. "'" end
	put(own, "program/lua/" .. lua_folder .. "/start.lua", "os.exit(os.execute([==[" .. table.concat(line, " ") .. "]==]))")
	local ok, printed = support.run(20, "env", "-i", "PATH=/usr/bin:/bin:/run/current-system/sw/bin", "HOME=" .. home, support.root .. "/bin/luajit", own.path .. "/program/lua/" .. lua_folder .. "/start.lua")
	assert(ok, printed)
	return printed
end
function T.nothing_moves_while_the_app_uses_the_folders()
	for _, version in ipairs({ "everything", "pdog" }) do
		local own = begun("settings data cache state", "")
		eq(move_beside(own, version, own.path), "")
		eq(seen(own), "still earlier cache, still earlier data, still earlier settings, still earlier state")
		-- One of another home has other folders.
		eq(move_beside(own, version, own.path .. "/other"), "") eq(seen(own), "earlier cache, earlier data, earlier settings, earlier state")
		own.remove()
	end
end

-- An earlier version that couldn't write to its folder kept in memory what it had to save. Only from the folder's path is it known whose that is.
function T.what_is_only_in_memory_goes_into_its_folder_before_that_moves()
	local own = begun("state", "")
	local state = own.path .. "/.local/state/everything"
	local hash = require("web.hash")
	local stand_in = own.path .. "/run/everything-" .. hash.hex_from_bytes(hash.sha256(state)):sub(1, 16)
	made(stand_in) rights("700", stand_in)
	require("files.fallback_folders").new(disk, support.memory.view).fill_stand_in(state, stand_in, function() return "copy" end)
	assert(support.files.replace_file(stand_in .. "/file", "only in memory"))
	eq(move(own), "") eq(seen(own), "still earlier state")
	local place = assert(require("linux.app_folders")(support.libc, support.memory, support.files, function(name) return ({ HOME = own.path, XDG_RUNTIME_DIR = own.path .. "/run" })[name] end, "pdog").resolve_app_folder("state"))
	eq(place.place_path, state) eq(place.find_unmerged_fallback_folder(), stand_in)
	own.remove()
end

function T.the_database_is_renamed_with_all_that_belongs_to_it()
	local own = support.directory()
	for _, name in ipairs({ "everything", "everything-wal", "everything-contents/ab", "everything.apart", "everything.before-kept-keys", "everythingelse" }) do put(own, "stores/" .. name, name) end
	eq(earlier_name.move_store(disk, own.path .. "/stores"), nil)
	local names = {}
	for i, one in ipairs(disk.list(own.path .. "/stores")) do names[i] = one.name end
	table.sort(names)
	eq(table.concat(names, " "), "everythingelse pdog pdog-contents pdog-wal pdog.apart pdog.before-kept-keys")
	-- Two databases can't become one.
	put(own, "stores/everything", "another")
	assert(earlier_name.move_store(disk, own.path .. "/stores"))
	eq(own.read("stores/pdog"), "everything") eq(own.read("stores/everything"), "another")
	own.remove()
end

function T.a_rename_of_the_database_that_was_cut_off_is_gone_on_with()
	local own = support.directory()
	put(own, "stores/everything", "all")
	put(own, "stores/pdog-wal", "newest")
	eq(earlier_name.path_in(disk, own.path .. "/stores"), own.path .. "/stores/everything")
	eq(earlier_name.move_store(disk, own.path .. "/stores"), nil)
	eq(own.read("stores/pdog"), "all") eq(own.read("stores/pdog-wal"), "newest")
	own.remove()
end

function T.the_settings_keep_their_comments_with_the_new_names()
	local led = require("pdog.joined_sessions").led({ { moved_from = "/home/a b/.cache/everything", moved_to = "/home/a b/.cache/pdog" } })
	eq(moved_settings.text("#:schema file:///home/a%20b/.cache/everything/settings.schema.json\n[x]\n", led), "#:schema file:///home/a%20b/.cache/pdog/settings.schema.json\n[x]\n")
	eq(moved_settings.text("[code_help]\neverything_lua = false # mine\n", led), "[code_help]\npdog_lua = false # mine\n")
	for _, text in ipairs({ "", "[x]\n",
 "#:schema https://example.org/everything\n", "# everything\n#:schema file:///home/a%20b/.cache/everything/x\n" }) do eq(moved_settings.text(text, led), text) end
end

return T
