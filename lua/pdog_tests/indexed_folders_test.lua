-- The list of indexed folders (pdog.indexed_folders), without what an index does; and a folder without what is left out (folders.ignore_rules).
local indexed_folders = require("pdog.indexed_folders")
local left_out = require("folders.ignore_rules")
local own_settings = require("pdog.settings")
local results = require("results")
local support = ...
local eq = support.eq
local T = {}

local RUNNING = { cancel = function() end }
-- One that never answers.
local SILENT = setmetatable({}, { __index = function() return function() return RUNNING end end })
local HERE = { is_encrypted = false, is_removable = false, needs_password = false }

local function world(text)
	local own = { text = text, opened = {}, removed = {}, files = {}, places = {} }
	function own.new()
		own.settings = own_settings.new({ description = { names = {}, initially_expanded_paths = {}, has_all = true }, now_ms = function() return 0 end, wake = function() end, told = function() end, problem = function() return nil end,
			read = function() return own.text end, write = function(new, done)
				own.text = new
				done(true, "")
			end })
		return indexed_folders.new({ keeps_apart = false, tools = { now_ms = function() return 0 end, now_unix_seconds = function() return 0 end, schedule = function() end }, settings = own.settings, folder_at = function() return { list = function() return RUNNING end, find_entry_by_name = function() return RUNNING end } end, is_folder = function() return true end, open_index = function(path)
			own.opened[#own.opened + 1] = path
			return SILENT
		end, place_of = function(path) return own.places[path] or HERE end, prepare = function() return nil end, directory = "/cache/indexes", list_files = function() return own.files end,
			remove_file = function(name) own.removed[#own.removed + 1] = name end, size_of = function() return 0 end, power = nil, room = function() return nil end, most_followed = 100, read_text = function(bytes) return bytes, "" end,
			most_searched = 1000, read_properties = nil, log = function() end })
	end
	return own
end

local function paths(folders)
	local all = {}
	for i, one in ipairs(folders.list()) do all[i] = one.path .. (#one.replaced > 0 and " (" .. table.concat(one.replaced, " ") .. ")" or "") end
	return table.concat(all, ", ")
end

function T.nothing_is_indexed_until_somebody_asks()
	local own = world(nil)
	local folders = own.new()
	eq(paths(folders), "") eq(#own.opened, 0) eq(folders.is_automatic(), false) eq(own.text, nil)
	assert(folders.offer("/home/a")) eq(folders.offer("/home/a").why, nil)
	eq(folders.offer("/cache/indexes"), nil)
	eq(folders.add("/home/a", true), nil)
	eq(#own.opened, 1) eq(folders.offer("/home/a/b"), nil)
	eq(folders.place("/home/a").below, "") eq(folders.place("/home/a/b/c").below, "b/c/") eq(folders.place("/home/ab"), nil)
	own.settings.flush() eq(paths(own.new()), "/home/a")
end

function T.a_folder_around_others_replaces_their_indexes()
	local own = world(nil)
	local folders = own.new()
	folders.add("/a/b", true) folders.add("/a/c", true) folders.add("/ab", true)
	folders.add("/a", true)
	eq(paths(folders), "/a (/a/b /a/c), /ab")
	folders.remove("/a")
	eq(paths(folders), "/ab") eq(folders.place("/a/b"), nil)
end

function T.a_disk_that_may_be_taken_away_needs_agreement()
	local own = world(nil)
	own.places["/usb"] = { is_encrypted = false, is_removable = true, needs_password = false }
	local folders = own.new()
	assert(folders.offer("/usb").why:find("removable", 1, true))
	folders.add("/usb", false)
	eq(#own.opened, 0) eq(folders.place("/usb"), nil) assert(folders.list()[1].said:find("Not indexed", 1, true))
	folders.remove("/usb") folders.add("/usb", true)
	eq(#own.opened, 1) assert(folders.place("/usb"))
end

function T.the_file_is_for_people()
	local own = world('[search_index]\nindex_after_first_search = true\nexcluded_file_names = ["*.key", "x"] # mine\n\n[search_index.folders."/a"]\npaused = true\n')
	own.files = { ("0"):rep(32), ("0"):rep(32) .. "-wal", "notes.txt" }
	local folders = own.new()
	eq(paths(folders), "/a") eq(folders.is_automatic(), true) eq(folders.list()[1].is_paused, true)
	eq(table.concat(own.removed, " "), ("0"):rep(32) .. " " .. ("0"):rep(32) .. "-wal")
	folders.pause("/a", false)
	own.settings.flush()
	assert(own.text:find('excluded_file_names = ["*.key", "x"] # mine', 1, true), own.text)
	own.text = "{ no" own.settings.again()
	eq(paths(folders), "/a") assert(folders.add("/b", true):find("settings.toml", 1, true))
end

function T.an_unreadable_file_deletes_and_replaces_nothing()
	local own = world("{ no")
	own.files = { ("0"):rep(32) }
	local folders = own.new()
	eq(#own.removed, 0)
	folders.set_automatic(true) assert(folders.add("/a", true):find("settings.toml", 1, true)) own.settings.flush()
	eq(own.text, "{ no")
end

function T.hidden_and_ignored_files_are_left_out_at_any_depth()
	local all = { ["/p/.gitignore"] = "/out\n*.log\n", ["/p/a"] = "", ["/p/out/x"] = "", ["/p/d/e.log"] = "", ["/p/d/f"] = "", ["/p/.h/g"] = "", ["/p/.git/c"] = "" }
	local folder_at
	folder_at = function(path)
		local from, by = path == "/" and "/" or path .. "/", {}
		for one, content in pairs(all) do
			local name, rest = nil, nil
			if one:sub(1, #from) == from then name, rest = one:sub(#from + 1):match("^([^/]+)(.*)$") end
			if name and rest == "" then
				by[name] = { discriminator = "file", name = name, file = { size_bytes = #content, read = function(told) told(results.success(content)) return RUNNING end } }
			elseif name then
				local inner = folder_at(from .. name)
				by[name] = { discriminator = "folder", name = name, entity_tag = "", list = inner.list, find_entry_by_name = inner.find_entry_by_name }
			end
		end
		return { list = function(told)
			local out = {}
			for _, one in pairs(by) do out[#out + 1] = one end
			told(results.success_with_list_page(out, nil, {}))
			return RUNNING
		end, find_entry_by_name = function(name, told) told(results.success(by[name])) return RUNNING end }
	end
	local names = {}
	local function go(folder, above)
		folder.list(function(listed)
			for _, one in ipairs(listed.value.items) do if one.discriminator == "folder" then go(one, above .. one.name .. "/") else names[#names + 1] = above .. one.name end end
		end)
	end
	go(left_out.create_filtered_folder({ now_ms = function() return 0 end, schedule = function(f) f() end }, folder_at, "/p"), "")
	table.sort(names)
	eq(table.concat(names, " "), "a d/f")
end

return T
