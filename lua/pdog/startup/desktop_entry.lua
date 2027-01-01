-- The app's entry in the menu of applications, where the app runs from a folder that nobody installed (applications.own_entry).
--
--   own_entry(files, getenv, home, source, tools, log, changed) -> a pdog.toggles.ActionSwitch, or nil: there is nothing to offer here
--     source: the folder that the app is updated in, not the copy that runs (bin/pdog). changed(): the entry was added or removed
local own_entries = require("applications.own_entry")
local on_disk = require("files.file_system")
local results = require("results")
local switches = require("pdog.toggles")

-- Not needed for the first picture, and it asks the disk.
local AFTER_MS = 2000

return function(files, getenv, home, source_folder, tools, log, changed)
	--: is(files, on_disk.FileSystem); is(getenv, Function({ String }, { Optional(String) })); is(home, String); is(source_folder, String); is(tools, results.EventLoop); is(log, Function({ String }, {})); is(changed, Function({}, {}))
	--: returns(Optional(switches.ActionSwitch))
	local source = files.realpath(source_folder) or source_folder
	-- The Nix package brings its entry (package.nix), and what is in the store is gone some day.
	if source:find("^/nix/store/") then return nil end
	local data = getenv("XDG_DATA_HOME") or ""
	local entry = own_entries.new(files, (data:sub(1, 1) == "/" and data or home .. "/.local/share") .. "/applications", "pdog", "Pandora's Glass",
		source .. "/bin/pdog", source .. "/data/built_from_source/pdog.png")
	if entry.entry_state() == "foreign" then return nil end
	tools.schedule(function()
		local why = entry.follow_program()
		if why then log("The entry in the applications menu can't be updated: " .. why) end
	end, tools.now_ms() + AFTER_MS)
	return { turns_on = "add_to_applications", turns_off = "remove_from_applications", is_turned_on = function() return entry.entry_state() == "added" end, change_to = function(is_on)
		local why = entry.set_added(is_on)
		if why then return (is_on and "Can't add Pandora's Glass to the applications menu: " or "Can't remove Pandora's Glass from the applications menu: ") .. why end
		changed()
		return is_on and "Added to the applications menu" or "Removed from the applications menu"
	end }
end
