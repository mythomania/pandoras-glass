-- Importing bookmarks (docs/bookmarks.md): which browsers there are actions for, where each keeps its profiles, and how each profile's file is read. This is the
-- only place that knows those folders. Nothing in them is listed or read before a person calls a browser's action (everything.bookmark_import).
--
--   bookmarks(options) -> what `properties` is (everything.set_properties' SetProperties), with the import actions among its own; options:
--     files: of this computer (files.on_disk). random(count): bytes that nobody can guess. open_database(path): linux.databases', or nil, and there is no action for Firefox then
--     cache: a folder of the app's own for what can be made again, or nil. home: the person's folder. config: XDG_CONFIG_HOME, or nil
--     kept: the finding.settable_in_store InStore. store: the things.store Store behind it. path_of(at): the path on a disk of this computer
--
-- Firefox's `places.sqlite` is never opened by SQLite where it is, as that takes locks on it which the running browser would wait for, and can write beside it.
-- Its bytes and those of its write-ahead log are read like any file's and written into a folder of the app's own, and SQLite reads that copy in a process of its
-- own (linux.databases). The copy is removed afterwards. Chromium's `Bookmarks` is read as a file: the browser replaces it as a whole.
local bookmark_import = require("everything.bookmark_import")
local chromium = require("bookmarks.chromium")
local firefox = require("bookmarks.firefox")
local importing = require("bookmarks.importing")
local on_disk = require("files.on_disk")
local path = require("path")
local results = require("results")
local set_properties = require("everything.set_properties")
local settable_in_store = require("finding.settable_in_store")
local sources = require("bookmarks.source")
local sqlite = require("tables.sqlite")
local stores = require("things.store")

--: Options = {
--:   files = on_disk.Files,
--:   random = Function({ Number }, { String }),
--:   open_database = Optional(Function({ String }, { sqlite.Asking })),
--:   cache = Optional(String),
--:   home = String,
--:   config = Optional(String),
--:   tools = results.Tools,
--:   properties = set_properties.SetProperties,
--:   kept = settable_in_store.InStore,
--:   store = stores.Store,
--:   path_of = Function({ String }, { Optional(String) }),
--: }

-- A file that is larger isn't copied, as the copy is in memory once.
local MOST_BYTES = 1024 * 1024 * 1024
-- How often the copy is taken again when the browser wrote meanwhile.
local TRIES = 3
-- Chromium's own name for a profile's folder: "Default", "Profile 1".
local function is_chromium_profile(name)
	--: is(name, String)
	return name == "Default" or name:find("^Profile %d+$") ~= nil
end
--: is_function(is_chromium_profile, { String }, { Boolean })
-- Those built on Chromium: the action's id, the name, and the folder below the one for settings.
local CHROMIUMS = { { "chromium", "Chromium", "chromium" }, { "chrome", "Google Chrome", "google-chrome" }, { "brave", "Brave", "BraveSoftware/Brave-Browser" }, { "vivaldi", "Vivaldi", "vivaldi" },
	{ "edge", "Microsoft Edge", "microsoft-edge" } } --: is(CHROMIUMS, List(List(String)))

local function is_same(one, other)
	--: is(one, Optional(path.Stat)); is(other, Optional(path.Stat))
	if not one or not other then return one == other end
	return one.size == other.size and one.mtime == other.mtime and one.mtime_ns == other.mtime_ns
end
--: is_function(is_same, { Optional(path.Stat), Optional(path.Stat) }, { Boolean })

return function(o)
	--: is(o, Options)
	local files, home, tools = o.files, o.home, o.tools
	local config = o.config
	if not config or config:sub(1, 1) ~= "/" then config = home .. "/.config" end
	local function shown(p)
		--: is(p, String)
		return p:sub(1, #home + 1) == home .. "/" and "~" .. p:sub(#home + 1) or p
	end
	--: is_function(shown, { String }, { String })

	-- profiles.ini (Firefox's "Profiles" documentation): a section "Profile…" for each, with Name, Path and IsRelative, which says that the path is below the file's folder.
	local function firefox_profiles(roots)
		--: is(roots, List(String))
		local all = {} --: is(all, List(bookmark_import.Profile))
		for _, root in ipairs(roots) do
			local name, folder, is_relative, is_profile = nil, nil, false, false --: is(name, Optional(String)); is(folder, Optional(String)); is(is_relative, Boolean); is(is_profile, Boolean)
			local function close()
				local below, called = folder, name
				if is_profile and below then
					local at = is_relative and root .. "/" .. below or below
					if files.kind(at .. "/places.sqlite") == "file" then all[#all + 1] = { name = called or below, reads = at .. "/places.sqlite" } end
				end
				name, folder, is_relative, is_profile = nil, nil, false, false
			end
			for line in (files.read_file(root .. "/profiles.ini") or ""):gmatch("[^\r\n]+") do
				--: is(line, String)
				local section = line:match("^%[(.*)%]%s*$")
				local key, value = line:match("^([^=]+)=(.*)$")
				if section then
					close()
					is_profile = section:find("^Profile") ~= nil
				elseif key == "Name" then name = value
				elseif key == "Path" then folder = value
				elseif key == "IsRelative" then is_relative = value == "1" end
			end
			close()
		end
		return all
	end
	--: is_function(firefox_profiles, { List(String) }, { List(bookmark_import.Profile) })

	-- The file and its log as they were together: neither changed while both were read. The third is why there are none.
	local function bytes_of(p)
		--: is(p, String)
		for _ = 1, TRIES do
			local before, why = files.stat(p)
			if not before then return nil, nil, why end
			if before.size > MOST_BYTES then return nil, nil, "it is larger than 1 GiB" end
			local log_before = files.stat(p .. "-wal")
			if log_before and log_before.size > MOST_BYTES then return nil, nil, "its log is larger than 1 GiB" end
			local has_log = log_before ~= nil and log_before.size > 0
			local bytes, trouble = files.read_file(p)
			if not bytes then return nil, nil, trouble end
			local log = has_log and files.read_file(p .. "-wal") or nil
			if is_same(before, (files.stat(p))) and is_same(log_before, (files.stat(p .. "-wal"))) and (log or not has_log) then return bytes, log, nil end
		end
		return nil, nil, "the browser kept writing to it"
	end
	--: is_function(bytes_of, { String }, { Optional(String), Optional(String), Optional(String) })
	local function read_firefox(profile, told)
		--: is(profile, bookmark_import.Profile); is(told, results.Told(List(sources.Bookmark)))
		local own, open = o.cache, o.open_database
		if not own or not open then return results.later(tools, told, results.failed("there is no folder for a copy")) end
		local bytes, log, why = bytes_of(profile.reads)
		if not bytes then return results.later(tools, told, results.failed(why or "it can't be read")) end
		local folder = own .. "/bookmark import " .. o.random(8):gsub(".", function(one)
			--: is(one, String)
			return ("%02x"):format(one:byte() or 0)
		end)
		local copy = folder .. "/places.sqlite"
		local function remove()
			files.remove(copy)
			files.remove(copy .. "-wal")
			files.remove_dir(folder)
		end
		local made, trouble = files.make_private(folder)
		if made then made, trouble = files.replace_file(copy, bytes, true) end
		if made and log then made, trouble = files.replace_file(copy .. "-wal", log, true) end
		if not made then
			remove()
			return results.later(tools, told, results.failed(trouble or "the copy can't be written"))
		end
		return firefox.read(open(copy), function(read)
			remove()
			told(read)
		end)
	end
	--: is_function(read_firefox, { bookmark_import.Profile, results.Told(List(sources.Bookmark)) }, { results.Running })

	local function chromium_profiles(root)
		--: is(root, String)
		local all = {} --: is(all, List(bookmark_import.Profile))
		for _, one in ipairs(files.list(root) or {}) do
			local at = root .. "/" .. one.name .. "/Bookmarks"
			if is_chromium_profile(one.name) and files.kind(at) == "file" then all[#all + 1] = { name = one.name, reads = at } end
		end
		return all
	end
	--: is_function(chromium_profiles, { String }, { List(bookmark_import.Profile) })
	local function read_chromium(profile, told)
		--: is(profile, bookmark_import.Profile); is(told, results.Told(List(sources.Bookmark)))
		local text, why = files.read_file(profile.reads)
		local all, trouble = nil, why --: is(all, Optional(List(sources.Bookmark)))
		if text then all, trouble = chromium.read(text) end
		if not all then return results.later(tools, told, results.failed(trouble or "it can't be read")) end
		return results.later(tools, told, results.done(all))
	end
	--: is_function(read_chromium, { bookmark_import.Profile, results.Told(List(sources.Bookmark)) }, { results.Running })

	-- Firefox keeps profiles below XDG_CONFIG_HOME if the older folder isn't there (from memory of its release notes for version 147, not checked).
	local firefox_roots = { home .. "/.mozilla/firefox", config .. "/mozilla/firefox" }
	local browsers = {} --: is(browsers, List(bookmark_import.Browser))
	if o.open_database and o.cache then
		browsers[1] = { id = "firefox", label = "Firefox", looked_in = shown(home .. "/.mozilla/firefox") .. " and " .. shown(config .. "/mozilla/firefox"), profiles = function() return firefox_profiles(firefox_roots) end, read = read_firefox }
	end
	for _, one in ipairs(CHROMIUMS) do
		local id, label, folder = one[1], one[2], one[3]
		if id and label and folder then
			local root = config .. "/" .. folder
			browsers[#browsers + 1] = { id = id, label = label, looked_in = shown(root), profiles = function() return chromium_profiles(root) end, read = read_chromium }
		end
	end

	local import = bookmark_import.new({ importing = importing.new({ kept = o.kept, store = o.store }), browsers = browsers, path_of = o.path_of,
		read_file = function(p) return files.read_file(p) end, shown = shown })
	local properties = o.properties
	local both = { of = properties.of, key_of = properties.key_of, moved = properties.moved, source = properties.source, find_kept = properties.find_kept, kind_of = properties.kind_of, names = properties.names, follow = properties.follow, suggest = properties.suggest, actions_of = function(things, told)
		local out = properties.actions_of(things, told)
		for _, one in ipairs(import.actions_of(things, told)) do out[#out + 1] = one end
		return out
	end } --: is(both, set_properties.SetProperties)
	return both
end
