-- The folders that somebody wants to have indexed, so that searching in them takes as long as there are matches (docs/finding.md, "Indexed folders"). Which ones is in the table `search_index` of the settings (docs/settings.md).
--
--   indexed_folders.new(options) -> IndexedFolders; options:
--     settings: pdog.settings'
--     open(path, on_change) -> what it takes to open a folders.folder_index Index there: path, filed and so on are filled in here
--     keeps_apart: open_index gives files with `kept`, so the indexes are kept up to date in the process that writes them (search.index_maintenance), and here they're only searched
--     folder_at(path): with low priority. open_index(path), place_of(path, directory): of the system. make_private(path)
--     directory: for the indexes, which are only for this user to read. list_files(), remove_file(name), size_of(name): what is in it
--     power: power.power_supply's, or nil. room() -> free bytes where the indexes are, or nil if unknown. most_followed: for all indexes together
--   IndexedFolders:
--     place(path) -> pdog.file_search's Place, if there is an index that has the folder at this path; nil: there is none
--     offer(path) -> an Offer, if the folder could be indexed: why: what somebody should know before they agree, or nil. nil: it's indexed already, or can't be
--     can_add(path): quickly, whether it isn't indexed yet
--     info(path) -> the Info of the index that has this folder, or nil
--     add(path, is_agreed) -> nil, or why it can't be. is_agreed: somebody has read the Offer's `why`, and wants it. Folders inside it that were indexed separately become part of it
--     remove(path): deletes its index. pause(path, so)
--     list() -> an Info for each. is_automatic(), set_automatic(so): whether folders are indexed after the first search in them, if `offer` has no `why`
--     problem(): why the settings can't be used or changed, or nil. close()
--     changes: object_store.change_tracking, "folders"
--   Info: said: its state in words. bytes: of the index. replaced: names of the folders in it that were indexed separately before, until the program ends
local changes = require("object_store.change_tracking")
local file_finding = require("files.file_search")
local file_search = require("pdog.file_search")
local filing = require("search.index_process")
local finding_indexed = require("search.indexed_source")
local folder_indexed = require("folders.folder_index")
local ignoring = require("files.gitignore")
local declared = require("data.declared")
local declared_settings = require("pdog.settings_schema")
local own_settings = require("pdog.settings")
local left_out = require("folders.ignore_rules")
local hash = require("web.hash")
local supplies = require("power.power_supply")
local values = require("web.json_validation")

local M = {}

-- is_allowed: somebody agreed that a copy of its texts is kept on this computer although it's encrypted, removable and so on
--: Entry = { path = String, is_allowed = Boolean, is_paused = Boolean }
--: Settings = { is_automatic = Boolean, private = String, folders = List(Entry) }
--: Open = { entry = Entry, index = folder_indexed.FolderIndex, name = String, counts = Optional(folder_indexed.IndexCounts), bytes = Number, is_counting = Boolean, is_due = Boolean, stopped = Boolean }
--: Offer = { why = Optional(String) }
--: Info = { path = String, said = String, is_paused = Boolean, is_done = Boolean, bytes = Number, private = Number, replaced = List(String) }
--: Options = { keeps_apart = Boolean, tools = finding_indexed.EventLoopWithUnixTime, settings = own_settings.Settings, folder_at = left_out.GetFolder, is_folder = Function({ String }, { Boolean }),
--:     open_index = Function({ String }, { filing.IndexFileClient }), place_of = Function({ String, String }, { finding_indexed.StorageProperties }), prepare = Function({}, { Optional(String) }), directory = String, list_files = Function({}, { List(String) }),
--:     remove_file = Function({ String }, {}), size_of = Function({ String }, { Number }), power = Optional(supplies.PowerSupply), room = Function({}, { Optional(Number) }), most_followed = Number,
--:     read_text = Function({ String }, { Optional(String), String }), most_searched = Number, read_properties = Optional(file_finding.PropertyReader), log = Function({ String }, {}) }
--: is_data_type(Options)
--: IndexedFolders = { place = Function({ String }, { Optional(file_search.Place) }), offer = Function({ String }, { Optional(Offer) }), can_add = Function({ String }, { Boolean }), add = Function({ String, Boolean }, { Optional(String) }), remove = Function({ String }, {}), deleted = Function({ String }, {}), pause = Function({ String, Boolean }, {}),
--:     list = Function({}, { List(Info) }), info = Function({ String }, { Optional(Info) }), is_automatic = Function({}, { Boolean }), set_automatic = Function({ Boolean }, {}), problem = Function({}, { Optional(String) }), close = Function({}, {}), changes = changes.ChangeLog }

-- Texts over MOST_INDEXED are looked through when somebody searches. With less than LEAST_ROOM left on the disk, indexes don't grow.
local MOST_INDEXED, LEAST_ROOM = 4 * 2 ^ 20, 5 * 2 ^ 30
-- How often what is shown about an index is brought up to date, and the room looked at (ms).
local COUNTS_MS, ROOM_MS = 500, 30000
-- And what can't be used of them, for people.
local function read_settings(own)
	--: is(own, declared_settings.SearchIndex)
	--: returns(Settings, List(String))
	local settings, faults = { is_automatic = own.index_after_first_search.value, private = table.concat(own.excluded_file_names.value, ", "), folders = {} }, {} --: is(settings, Settings); is(faults, List(String))
	for _, path in ipairs(own.folders.names) do
		local one = own.folders.get_table(path)
		if path:sub(1, 1) == "/" then settings.folders[#settings.folders + 1] = { path = path, is_allowed = one.allow_readable_copy.value, is_paused = one.paused.value }
		else faults[#faults + 1] = "search_index.folders: expected an absolute path, not “" .. path .. "”" end
	end
	return settings, faults
end

local function is_same(one, other)
	--: is(one, Settings); is(other, Settings)
	--: returns(Boolean)
	if one.is_automatic ~= other.is_automatic or one.private ~= other.private or #one.folders ~= #other.folders then return false end
	for i, entry in ipairs(one.folders) do
		local there = other.folders[i]
		if not there or there.path ~= entry.path or there.is_allowed ~= entry.is_allowed or there.is_paused ~= entry.is_paused then return false end
	end
	return true
end

-- Whether a folder is the other one or in it.
local function is_in(path, outer)
	--: is(path, String); is(outer, String)
	--: returns(Boolean)
	return path == outer or outer == "/" or path:sub(1, #outer + 1) == outer .. "/"
end

local function why_not(place)
	--: is(place, finding_indexed.StorageProperties)
	--: returns(Optional(String))
	local kept = " The index would keep a readable copy of its text on this computer."
	if place.is_encrypted then return "This folder is encrypted." .. kept end
	if place.is_removable then return "This folder is on a removable disk." .. kept end
	if place.needs_password then return "This folder needs a password." .. kept end
	if place.is_encrypted == nil or place.is_removable == nil or place.needs_password == nil then return "This folder may be on another computer or an encrypted disk." .. kept end
	return nil
end

local function grouped(count)
	--: is(count, Number)
	--: returns(String)
	return (("%d"):format(count):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end
local function counted(count)
	--: is(count, Number)
	--: returns(String)
	return grouped(count) .. (count == 1 and " file" or " files")
end

function M.new(o)
	--: is(o, Options)
	--: returns(IndexedFolders)
	local tools, noted, open = o.tools, changes.create_change_log(), {}
	--: is(open, Map(String, Open))
	local settings, problem, on_battery, is_full, is_closed = read_settings(declared_settings.NONE.search_index), nil, false, false, false
	-- By path: folders in it that were indexed separately before.
	local replaced_in = {} --: is(replaced_in, Map(String, List(String)))
	--: is(problem, Optional(String)); is(on_battery, Boolean); is(is_full, Boolean); is(is_closed, Boolean)

	local function hold_all()
		for _, one in pairs(open) do one.index.set_indexing_paused(one.entry.is_paused or on_battery or is_full) end
		noted:record_change("folders")
	end
	local look_at_room
	look_at_room = function()
		if is_closed then return end
		local is_working = false
		for _, one in pairs(open) do
			local counts = one.counts
			is_working = is_working or not one.index.get_index_state().has_completed_pass or counts ~= nil and counts.unread_text_count > 0
		end
		-- While there's nothing to write, nobody has to look.
		if not is_working then return end
		local room = o.room()
		local now = room ~= nil and room < LEAST_ROOM
		if now ~= is_full then
			is_full = now
			hold_all()
		end
		tools.schedule(look_at_room, tools.now_ms() + ROOM_MS)
	end

	-- Asks what is in the index after a change, but not after each of many.
	local count = nil --: is(count, Optional(Function({ Open }, {})))
	local function count_soon(one)
		--: is(one, Open)
		--: returns()
		if one.is_counting then
			one.is_due = true
			return
		end
		one.is_counting = true
		tools.schedule(function() if count and not one.stopped then count(one) end end, tools.now_ms() + COUNTS_MS)
	end
	count = function(one)
		one.is_due = false
		one.index.count_items(function(now)
			one.is_counting = false
			if one.stopped then return end
			one.counts = now.discriminator == "done" and now.value or one.counts
			one.bytes = o.size_of(one.name) + o.size_of(one.name .. "-wal")
			noted:record_change("folders")
			if one.is_due then count_soon(one) end
		end)
	end

	-- The path says what it's of, and nobody has to read it from the file's name.
	local function name_of(path)
		--: is(path, String)
		--: returns(String)
		return hash.hex_from_bytes(hash.sha256(path)):sub(1, 32)
	end
	local function open_one(entry, share)
		--: is(entry, Entry); is(share, Number)
		--: returns(Optional(String))
		local name, one, place = name_of(entry.path), nil, o.place_of(entry.path, o.directory)
		--: is(one, Optional(Open))
		local trouble = why_not(place)
		if trouble and not entry.is_allowed then return trouble end
		local index, why = folder_indexed.open({ dependencies = tools, folder_path = entry.path, get_folder = o.folder_at, private_file_rules = ignoring.parse_comma_separated(settings.private), index_file = o.open_index(o.directory .. "/" .. name), storage_properties = place, is_indexing_private_storage_allowed = entry.is_allowed,
			max_watched_folders = share, read_text = o.read_text, max_indexed_bytes = MOST_INDEXED, max_searched_bytes = o.most_searched, read_properties = o.read_properties, indexer_private_rules_text = o.keeps_apart and settings.private or nil, log = function(text) o.log("Index: " .. text) end, on_index_state_changed = function() if one then count_soon(one) end end })
		if not index then return why end
		local new = { entry = entry, index = index, name = name, counts = nil, bytes = 0, is_counting = false, is_due = false, stopped = false } --: is(new, Open)
		one = new
		open[entry.path] = new
		index.set_indexing_paused(entry.is_paused or on_battery or is_full)
		count_soon(new)
		tools.schedule(look_at_room, tools.now_ms())
		return nil
	end
	local function drop(path)
		--: is(path, String)
		--: returns()
		local one = open[path]
		if not one then return end
		open[path], one.stopped = nil, true
		one.index.delete_index(function(done) if done.discriminator == "failed" then o.log("An index couldn't be deleted: " .. done.error_message) else return end end)
	end

	-- Opens and drops indexes until they're those of the settings.
	local function apply()
		local wanted = {} --: is(wanted, Map(String, Entry))
		for _, one in ipairs(settings.folders) do wanted[one.path] = one end
		for path in pairs(open) do if not wanted[path] then drop(path) end end
		problem = nil
		if #settings.folders > 0 then problem = o.prepare() end
		if problem then return noted:record_change("folders") end
		for _, entry in ipairs(settings.folders) do
			local there = open[entry.path]
			if there then there.entry = entry else
				local why = open_one(entry, math.floor(o.most_followed / #settings.folders))
				if why then o.log("“" .. entry.path .. "” isn't indexed: " .. why) end
			end
		end
		hold_all()
	end
	local function change(all)
		--: is(all, List(declared.Change))
		--: returns(Optional(String))
		local trouble = o.settings.change(all)
		if trouble then
			problem = trouble
			noted:record_change("folders")
			return trouble
		end
		return problem
	end
	local function folders_now()
		--: returns(declared.NamedTables(declared_settings.IndexedFolder))
		return o.settings.now().search_index.folders
	end
	o.settings.follow(function(all)
		local now, faults = read_settings(all.search_index)
		if is_same(now, settings) and not problem then return faults end
		settings = now
		apply()
		return faults
	end)
	-- What is left of folders that somebody has taken out of the file while the program didn't run. A file that can't be read says nothing about them.
	if not problem and o.settings.is_readable() then
		local wanted = {} --: is(wanted, Set(String))
		for _, one in ipairs(settings.folders) do wanted[name_of(one.path)] = true end
		for _, name in ipairs(o.list_files()) do
			local own = name:match("^(%x+)") or ""
			if #own == 32 and not wanted[own] then o.remove_file(name) end
		end
	end
	local power = o.power
	local follow = power and power.follow
	local following = follow and follow({ on_started = function() end, on_interrupted = function() end, on_event = function(state)
		local now = state.is_plugged_in == false
		if state.is_plugged_in == nil then for _, one in ipairs(state.batteries) do now = now or one.charging_state == "discharging" end end
		if now == on_battery then return end
		on_battery = now
		hold_all()
	end })

	local function covering(path)
		--: is(path, String)
		--: returns(Optional(Open))
		for _, one in pairs(open) do if is_in(path, one.entry.path) then return one end end
		return nil
	end
	local function said(one)
		--: is(one, Open)
		--: returns(String, Boolean)
		local state, counts = one.index.get_index_state(), one.counts
		local left = counts and counts.unread_text_count or 0
		if state.error_message then return "Not up to date: " .. state.error_message, false end
		if state.has_completed_pass and left == 0 then
			if not state.is_up_to_date then return "Checking for changes…", true end
			local text = counts and counted(counts.item_count - counts.hidden_count - counts.ignored_count) or ""
			if not state.is_notified_immediately then text = text .. " · some folders are rescanned every 15 minutes: inotify watch limit reached" end
			return text, true
		end
		local progress = "Looking for files…"
		if state.has_completed_pass and counts then progress = ("Indexing: %s of %s"):format(grouped(counts.item_count - left), counted(counts.item_count)) end
		if one.entry.is_paused then return "Paused · " .. progress:gsub("^Indexing: ", ""), false end
		if on_battery then return "Paused while on battery · " .. progress:gsub("^Indexing: ", ""), false end
		if is_full then return "Paused: less than 5 GB of disk space free", false end
		return progress, false
	end
	local function info_of(one)
		--: is(one, Open)
		--: returns(Info)
		local text, is_done = said(one)
		local info = { path = one.entry.path, said = text, is_paused = one.entry.is_paused, is_done = is_done, bytes = one.bytes, private = one.counts and one.counts.private_count or 0, replaced = replaced_in[one.entry.path] or {} } --: is(info, Info)
		return info
	end

	return { changes = noted, place = function(path)
		local one = covering(path)
		if not one then return nil end
		local outer = one.entry.path
		return { index = one.index, below = path == outer and "" or path:sub(outer == "/" and 2 or #outer + 2) .. "/" }
	end, can_add = function(path)
		noted:record_read("folders")
		return not covering(path) and not problem and not is_in(path, o.directory)
	end, offer = function(path)
		noted:record_read("folders")
		if covering(path) or problem then return nil end
		-- The folder of the indexes grows by what is indexed in it.
		if is_in(path, o.directory) or not o.is_folder(path) then return nil end
		return { why = why_not(o.place_of(path, o.directory)) }
	end, add = function(path, is_agreed)
		if covering(path) then return nil end
		local folders, all, replaced = folders_now(), {}, {} --: is(all, List(declared.Change)); is(replaced, List(String))
		for _, one in ipairs(settings.folders) do
			if is_in(one.path, path) then
				replaced[#replaced + 1] = one.path
				for _, inner in ipairs(replaced_in[one.path] or {}) do replaced[#replaced + 1] = inner end
				all[#all + 1] = folders.create_remove_change(one.path)
			end
		end
		replaced_in[path] = replaced
		all[#all + 1] = is_agreed and folders.get_table(path).allow_readable_copy.create_change(true) or folders.create_add_change(path)
		return change(all)
	end, remove = function(path) change({ folders_now().create_remove_change(path) }) end, deleted = function(path)
		local one = covering(path)
		if one and path ~= one.entry.path then
			local outer = one.entry.path
			one.index.erase_deleted_items({ path:sub(outer == "/" and 2 or #outer + 2) }, function(done) if done.discriminator == "failed" then o.log("The index still has something of a deleted file: " .. done.error_message) else return end end)
		end
		local folders, all = folders_now(), {} --: is(all, List(declared.Change))
		for _, each in ipairs(settings.folders) do if is_in(each.path, path) then all[#all + 1] = folders.create_remove_change(each.path) end end
		if #all > 0 then change(all) end
	end, pause = function(path, so)
		-- What isn't said isn't paused, but the folder has to stay in the file.
		change({ folders_now().get_table(path).paused.create_change(so) })
	end, list = function()
		noted:record_read("folders")
		local all = {} --: is(all, List(Info))
		for _, entry in ipairs(settings.folders) do
			local one = open[entry.path]
			if one then all[#all + 1] = info_of(one) else all[#all + 1] = { path = entry.path, said = "Not indexed: encrypted, removable or on another computer. To index it anyway, remove it here and index it again.", is_paused = false, is_done = false, bytes = 0, private = 0, replaced = replaced_in[entry.path] or {} } end
		end
		return all
	end, info = function(path)
		noted:record_read("folders")
		local one = covering(path)
		return one and info_of(one)
	end, is_automatic = function()
		noted:record_read("folders")
		return settings.is_automatic
	end, set_automatic = function(so)
		change({ o.settings.now().search_index.index_after_first_search.create_change(so) })
	end, problem = function()
		noted:record_read("folders")
		return problem
	end, close = function()
		is_closed = true
		if following then following.cancel() end
		for _, one in pairs(open) do
			one.stopped = true
			one.index.close()
		end
	end }
end

return M
