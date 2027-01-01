-- Where the program keeps what is its own: in the folder that the system has for it, or, where nothing can be written there, in one that stands in for it on a file system in memory.
-- Only the start asks this. Whatever keeps something is handed the path of the place, and works the same in either. What is only in a stand-in goes back to the folder at the next start that can write
-- there (files.fallback_folders, pdog.startup.fallback_folder_merge), so a stand-in with something in it is only removed after that.
--
--   own_places.new(files, random, view, in_memory) -> choose; files: files.file_system's Files; random(count) -> bytes that nobody can guess; view: bind.memory's
--     in_memory(number, is_made) -> the folders in which a stand-in can be made, best first, from 1 on; nil: there are no more. Each has to be one that only this user can write to, as the name of a stand-in can be guessed
--       is_made: it's created if it isn't there
--   own_places.here(files, path) -> the OwnPlace that is the folder itself, whether or not it can be written to
--   choose(path, begins) -> an OwnPlace. The same path gives the same stand-in, so that a second start finds the one that runs. begins(name): what a new stand-in has of a file that can be read in the folder,
--     so that a read-only one is still seen with what was kept there. name: its path in the folder. "copy": for what is written in place. "link": for what is only read or replaced, which takes no memory. "nothing"
--   OwnPlace: place_path: of the folder, which needn't be there yet: nothing is created but a stand-in. Where not even a stand-in can be made it's the path that was asked for, and whatever writes there fails and says so
--     stands_for: the path that was asked for, by which every start of the program knows the one that runs. is_lasting: whether what is written there is still there after the computer started anew
--     why_stood_in: why the folder itself can't be used, or nil. is_stand_in
--     begin_stand_in(): gives a stand-in what `begins` says, once. For the start that goes on to run, and not for one that only hands something over
--     other_paths() -> where else there is something for the same folder now: a start before or after this one can have found that the folder can be written to, or that it can't
--     possible_paths() -> all paths at which the same folder can ever be, also this one
--     left_over() -> the stand-in with what isn't in the folder yet, if this is the folder itself, or nil
--     go_on_in(stand_in, why) -> the OwnPlace that is this stand-in, for when what is in it can't be put into the folder now
local on_disk = require("files.file_system")
local memories = require("bind.memory")
local paths = require("path")
local stand_ins = require("files.fallback_folders")

--: local BeginsWith = stand_ins.ChooseInitialContent
--: AppFolder = { path = String, preferred_path = String, is_persistent = Boolean, is_fallback_folder = Boolean, fallback_reason = Optional(String), initialize_fallback_folder = Function({}, {}), list_other_existing_paths = Function({}, { List(String) }),
--:     list_possible_paths = Function({}, { List(String) }), find_unmerged_fallback_folder = Function({}, { Optional(String) }), use_fallback_folder = Function({ String, String }, { AppFolder }) }
--: ChooseAppFolder = Function({ String, BeginsWith }, { AppFolder })
--: AppFolderKind = OneOf("state", "cache", "data", "settings")
-- What linux.app_folders gives.
--: AppFolders = { resolve_app_folder = Function({ AppFolderKind }, { Optional(AppFolder), Optional(String) }), choose_state_folder = Function({ String }, { AppFolder }), get_base_directory = Function({ AppFolderKind }, { String }), remove_fallback_cache_folder = Function({}, {}), release_app_folders = Function({}, {}) }

-- On a full disk a file can often still be created, and only writing to it fails.
local TRIAL_CONTENT = ("\0"):rep(4096)

local function hex_from_bytes(bytes)
	--: is(bytes, String)
	--: returns(String)
	return (bytes:gsub(".", function(one) return ("%02x"):format(one:byte() or 0) end))
end

-- The folder, or the first one above it that is there: what is so of that one is so of whatever is created in it.
local function find_nearest_existing_folder(files, path)
	--: is(files, on_disk.FileSystem); is(path, String)
	--: returns(String)
	while files.find_file_type(path) ~= "dir" do
		local parent_folder = paths.dirname(path)
		if parent_folder == path then break end
		path = parent_folder
	end
	return path
end

local M = {}

-- What a stand-in for the state folder begins with. Of it only the stores are written in place, but not their large contents, nor what was set apart (pdog.startup.fallback_folder_merge). What was asked for is handed over once (pdog.open_requests), and what is there
-- for a moment only is no part of it: a write that was cut off, and the memory that the connections to a database share.
function M.choose_initial_state_content(relative_path)
	--: is(relative_path, String)
	if relative_path:find("^asked/") or relative_path:find("%.tmp%d*$") or relative_path:find("%-shm$") or relative_path:find("^%.tried%-") then return "nothing" end
	return (relative_path:find("%-contents/") or relative_path:find("%.apart$")) and "link" or "copy"
end
--: is(M.choose_initial_state_content, BeginsWith)

function M.app_folder_from_path(files, path)
	--: is(files, on_disk.FileSystem); is(path, String)
	--: returns(AppFolder)
	local app_folder = { path = path, preferred_path = path, is_persistent = not (files.is_on_memory_file_system and files.is_on_memory_file_system(find_nearest_existing_folder(files, path))), is_fallback_folder = false, fallback_reason = nil, initialize_fallback_folder = function() end,
		list_other_existing_paths = function() return {} end, list_possible_paths = function() return { path } end, find_unmerged_fallback_folder = function() return nil end, use_fallback_folder = function() return M.app_folder_from_path(files, path) end } --: is(app_folder, AppFolder)
	return app_folder
end

function M.new(files, random, view, find_memory_folder)
	--: is(files, on_disk.FileSystem); is(random, Function({ Number }, { String })); is(view, Function({ String }, { memories.View })); is(find_memory_folder, Function({ Number, Boolean }, { Optional(String) }))
	--: returns(ChooseAppFolder)
	local fallback_folders = stand_ins.new(files, view)
	-- nil if the folder can be written to, or created and then written to, or why not.
	local function find_write_error(path)
		--: is(path, String)
		--: returns(Optional(String))
		local trial_path = find_nearest_existing_folder(files, path) .. "/.tried-" .. hex_from_bytes(random(8))
		local trial_file, create_error = files.create_private_file(trial_path)
		if not trial_file then return create_error or "nothing can be created in it" end
		local is_written, write_error = trial_file:write(view(TRIAL_CONTENT))
		trial_file:close()
		files.remove_file_or_link(trial_path)
		return not is_written and (write_error or "it can't be written to") or nil
	end
	local function choose_app_folder(path, choose_initial_content)
		--: is(path, String); is(choose_initial_content, BeginsWith)
		local cached_suffix = nil --: is(cached_suffix, Optional(String))
		local function get_folder_name_suffix()
			--: returns(String)
			local hash = require("web.hash")
			cached_suffix = cached_suffix or "-" .. hash.hex_from_bytes(hash.sha256(path)):sub(1, 16)
			return cached_suffix
		end
		local function list_possible_paths()
			--: returns(List(String))
			local possible_paths, number = { path }, 0 --: is(possible_paths, List(String))
			while true do
				number = number + 1
				local memory_folder = find_memory_folder(number, false)
				if not memory_folder then return possible_paths end
				if memory_folder ~= "" then possible_paths[#possible_paths + 1] = memory_folder .. "/pdog" .. get_folder_name_suffix() end
			end
		end
		local function list_other_existing_paths(excluded_path)
			--: is(excluded_path, String)
			--: returns(List(String))
			local existing_paths = {} --: is(existing_paths, List(String))
			for _, possible_path in ipairs(list_possible_paths()) do if possible_path ~= excluded_path and files.find_file_type(possible_path) == "dir" then existing_paths[#existing_paths + 1] = possible_path end end
			return existing_paths
		end
		local function create_fallback_app_folder(fallback_path, reason)
			--: is(fallback_path, String); is(reason, String)
			--: returns(AppFolder)
			local app_folder = { path = fallback_path, preferred_path = path, is_persistent = false, is_fallback_folder = true, fallback_reason = reason, initialize_fallback_folder = function() if not fallback_folders.is_initialized(fallback_path) then fallback_folders.initialize_fallback_folder(path, fallback_path, choose_initial_content) end end,
				list_other_existing_paths = function() return list_other_existing_paths(fallback_path) end, list_possible_paths = list_possible_paths, find_unmerged_fallback_folder = function() return nil end, use_fallback_folder = function(other, why) return M.app_folder_from_path(files, other) end } --: is(app_folder, AppFolder)
			return app_folder
		end
		local app_folder = M.app_folder_from_path(files, path)
		app_folder.list_other_existing_paths, app_folder.list_possible_paths = function() return list_other_existing_paths(path) end, list_possible_paths
		app_folder.use_fallback_folder = function(own, why) return create_fallback_app_folder(own, why) end
		app_folder.find_unmerged_fallback_folder = function()
			for _, existing_path in ipairs(list_other_existing_paths(path)) do if fallback_folders.is_initialized(existing_path) then return existing_path end end
			return nil
		end
		local write_error = find_write_error(path)
		if not write_error then return app_folder end
		-- One with something in it comes first, also if it's in a folder that a start before had to use.
		for _, existing_path in ipairs(list_other_existing_paths(path)) do if fallback_folders.is_initialized(existing_path) and not find_write_error(existing_path) then return create_fallback_app_folder(existing_path, write_error) end end
		local number = 0
		while true do
			number = number + 1
			local memory_folder = find_memory_folder(number, true)
			if not memory_folder then break end
			local fallback_path = memory_folder .. "/pdog" .. get_folder_name_suffix()
			if files.find_file_type(memory_folder) == "dir" and files.create_private_directories(fallback_path) and not find_write_error(fallback_path) then return create_fallback_app_folder(fallback_path, write_error) end
		end
		app_folder.is_persistent, app_folder.fallback_reason = false, write_error
		return app_folder
	end
	--: is(choose_app_folder, ChooseAppFolder)
	return choose_app_folder
end

return M
