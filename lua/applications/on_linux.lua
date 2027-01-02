-- The desktop's menu on Linux, with what it takes to start one of its programs: where the .desktop files are (XDG Base Directory Specification), PATH, and the environment.
--
--   on_linux(options) -> an application.Applications. options:
--     spawn: linux.detached_process's StartDetachedProcess. This file is the only one that gets it, and it only ever runs what a .desktop file of the menu's folders names, or systemd-run with that.
--     getenv, kind(path), read_file(path): of this computer. folder_at(path) -> a Folder. tools
--   A program gets the environment that this one was started with, as from a desktop's menu, but not the right to come to the front that was meant for this one.
--   Where the user's systemd can be reached, that starts it, as a service of its own, app-pdog-NAME-N.service in app.slice, as KDE does it (systemd.io/DESKTOP_ENVIRONMENTS): it's
--   counted and limited by itself, and what it writes to its standard outputs is in the journal. Elsewhere this program starts it, and those outputs are this program's own (linux.detached_process).
local apart = require("linux.detached_process")
local applications = require("applications.application")
local desktop_entries = require("applications.desktop_entries")
local folders = require("folders.folder")
local results = require("results")

--: Options = { event_loop = results.EventLoop, spawn = apart.StartDetachedProcess, getenv = Function({ String }, { Optional(String) }), find_file_type = Function({ String }, { Optional(String) }), read_file = Function({ String }, { Optional(String), Optional(String) }), get_folder = Function({ String }, { folders.Folder }) }
--: is_data_type(Options)

return function(o)
	--: is(o, Options)
	local home, count = o.getenv("HOME") or "/", 0
	local places, is_known = {}, {}
	--: is(places, List(desktop_entries.Place)); is(is_known, Set(String))
	for place in ((o.getenv("XDG_DATA_HOME") or home .. "/.local/share") .. ":" .. (o.getenv("XDG_DATA_DIRS") or "/usr/local/share:/usr/share")):gmatch("[^:]+") do
		local path = place:gsub("/+$", "") .. "/applications"
		if not is_known[path] and o.find_file_type(path) == "dir" then places[#places + 1], is_known[path] = { folder = o.get_folder(path), path = path }, true end
	end
	local function find_program(name)
		--: is(name, String)
		--: returns(Optional(String))
		if name:sub(1, 1) == "/" then return o.find_file_type(name) == "file" and name or nil end
		if name:find("/", 1, true) then return nil end
		for place in (o.getenv("PATH") or ""):gmatch("[^:]+") do if o.find_file_type(place .. "/" .. name) == "file" then return place .. "/" .. name end end
		return nil
	end
	local languages, desktops = {}, {}
	--: is(languages, List(String)); is(desktops, List(String))
	local language = (o.getenv("LC_ALL") or o.getenv("LC_MESSAGES") or o.getenv("LANG") or ""):match("^[%a_]+")
	if language then languages = { language, (language:gsub("_.*$", "")) } end
	for one in (o.getenv("XDG_CURRENT_DESKTOP") or ""):gmatch("[^:]+") do desktops[#desktops + 1] = one end
	local all = desktop_entries({ tools = o.event_loop, folders = places, languages = languages, desktops = desktops, find_program = find_program, start = function(start)
		local environment = {} --: is(environment, List(String))
		for one in (o.read_file("/proc/self/environ") or ""):gmatch("[^%z]+") do if not one:find("^XDG_ACTIVATION_TOKEN=") and not one:find("^DESKTOP_STARTUP_ID=") then environment[#environment + 1] = one end end
		local runtime = o.getenv("XDG_RUNTIME_DIR")
		local scope = runtime and o.find_file_type(runtime .. "/systemd/private") and find_program("systemd-run") or nil
		local directory = start.directory
		if not directory or o.find_file_type(directory) ~= "dir" then directory = home end
		if not scope then return o.spawn(start.path, start.words, environment, directory) end
		count = count + 1
		-- Unit names take letters, digits and a few signs (systemd.unit(5)); the number keeps two runs of one program apart.
		local name = start.key:gsub("%.desktop$", ""):gsub("[^%w_.]", "_")
		-- --no-block: it's done once systemd has the unit, not once the program has ended. A service gets what its manager has, so all that the program is to get is named.
		local words = { "--user", "--quiet", "--collect", "--no-block", "--slice=app.slice", "--unit=app-pdog-" .. name .. "-" .. ("%d"):format(o.event_loop.now_ms()) .. count .. ".service", "--working-directory=" .. directory } --: is(words, List(String))
		for _, one in ipairs(environment) do words[#words + 1] = "--setenv=" .. one end
		words[#words + 1] = "--"
		words[#words + 1] = start.path
		for _, word in ipairs(start.words) do words[#words + 1] = word end
		return o.spawn(scope, words, environment, directory)
	end }) --: is(all, applications.Applications)
	return all
end
