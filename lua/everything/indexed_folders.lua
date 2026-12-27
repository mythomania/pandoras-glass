-- The folders that somebody wants to have indexed, so that searching in them takes as long as there are matches (docs/finding.md, "Indexed folders"). Which ones is in the table `search_index` of the settings (docs/settings.md).
--
--   indexed_folders.new(options) -> IndexedFolders; options:
--     settings: everything.settings'
--     open(path, on_change) -> what it takes to open a folders.indexed Index there: path, filed and so on are filled in here
--     keeps_apart: open_index gives files with `kept`, so the indexes are kept up to date in the process that writes them (finding.keeping), and here they're only searched
--     folder_at(path): with low priority. open_index(path), place_of(path, directory): of the system. make_private(path)
--     directory: for the indexes, which are only for this user to read. list_files(), remove_file(name), size_of(name): what is in it
--     power: power.power_supply's, or nil. room() -> free bytes where the indexes are, or nil if unknown. most_followed: for all indexes together
--   IndexedFolders:
--     place(path) -> everything.file_search's Place, if there is an index that has the folder at this path; nil: there is none
--     offer(path) -> an Offer, if the folder could be indexed: why: what somebody should know before they agree, or nil. nil: it's indexed already, or can't be
--     can_add(path): quickly, whether it isn't indexed yet
--     info(path) -> the Info of the index that has this folder, or nil
--     add(path, is_agreed) -> nil, or why it can't be. is_agreed: somebody has read the Offer's `why`, and wants it. Folders inside it that were indexed separately become part of it
--     remove(path): deletes its index. pause(path, so)
--     list() -> an Info for each. is_automatic(), set_automatic(so): whether folders are indexed after the first search in them, if `offer` has no `why`
--     problem(): why the settings can't be used or changed, or nil. close()
--     changes: things.changes, "folders"
--   Info: said: its state in words. bytes: of the index. replaced: names of the folders in it that were indexed separately before, until the program ends
local changes = require("things.changes")
local file_finding = require("files.finding")
local file_search = require("everything.file_search")
local filing = require("finding.filing")
local finding_indexed = require("finding.indexed")
local folder_indexed = require("folders.indexed")
local ignoring = require("files.ignoring")
local json = require("web.json")
local own_settings = require("everything.settings")
local left_out = require("folders.left_out")
local hash = require("web.hash")
local supplies = require("power.power_supply")
local values = require("web.values")

local M = {}

--: local Json = json.Json
-- is_allowed: somebody agreed that a copy of its texts is kept on this computer although it's encrypted, removable and so on
--: Entry = { path = String, is_allowed = Boolean, is_paused = Boolean }
--: Settings = { is_automatic = Boolean, private = String, folders = List(Entry) }
--: Open = { entry = Entry, index = folder_indexed.Index, name = String, counts = Optional(folder_indexed.Counts), bytes = Number, is_counting = Boolean, is_due = Boolean, stopped = Boolean }
--: Offer = { why = Optional(String) }
--: Info = { path = String, said = String, is_paused = Boolean, is_done = Boolean, bytes = Number, private = Number, replaced = List(String) }
--: Options = { keeps_apart = Boolean, tools = finding_indexed.Tools, settings = own_settings.Settings, folder_at = left_out.FolderAt, is_folder = Function({ String }, { Boolean }),
--:     open_index = Function({ String }, { filing.Filed }), place_of = Function({ String, String }, { finding_indexed.Place }), prepare = Function({}, { Optional(String) }), directory = String, list_files = Function({}, { List(String) }),
--:     remove_file = Function({ String }, {}), size_of = Function({ String }, { Number }), power = Optional(supplies.PowerSupply), room = Function({}, { Optional(Number) }), most_followed = Number,
--:     read_text = Function({ String }, { Optional(String), String }), most_searched = Number, read_properties = Optional(file_finding.ReadProperties), log = Function({ String }, {}) }
--: IndexedFolders = { place = Function({ String }, { Optional(file_search.Place) }), offer = Function({ String }, { Optional(Offer) }), can_add = Function({ String }, { Boolean }), add = Function({ String, Boolean }, { Optional(String) }), remove = Function({ String }, {}), deleted = Function({ String }, {}), pause = Function({ String, Boolean }, {}),
--:     list = Function({}, { List(Info) }), info = Function({ String }, { Optional(Info) }), is_automatic = Function({}, { Boolean }), set_automatic = Function({ Boolean }, {}), problem = Function({}, { Optional(String) }), close = Function({}, {}), changes = changes.Changes }

-- Texts over MOST_INDEXED are looked through when somebody searches. With less than LEAST_ROOM left on the disk, indexes don't grow.
local MOST_INDEXED, LEAST_ROOM = 4 * 2 ^ 20, 5 * 2 ^ 30
-- How often what is shown about an index is brought up to date, and the room looked at (ms).
local COUNTS_MS, ROOM_MS = 500, 30000
-- Names of files that usually have passwords or keys (as files.ignoring takes them).
M.PRIVATE = "id_rsa, id_dsa, id_ecdsa, id_ed25519, *.pem, *.key, *.ppk, *.p12, *.pfx, *.jks, *.keystore, *.kdbx, *.env, .env*, secrets.{json,yaml,yml,toml,ini,txt}, credentials, credentials.{json,yaml,yml,toml,ini}, *.tfstate, .netrc, .pgpass, .htpasswd"

local function texts_in(value)
	--: is(value, Optional(Json))
	local all = {} --: is(all, List(String))
	for i, one in ipairs(value ~= nil and values.items(value) or {}) do all[i] = values.text(one) end
	return all
end
--: is_function(texts_in, { Optional(Json) }, { List(String) })

-- What isn't said is as it is at first. An error: it isn't written as it should be.
local function read_settings(fields)
	--: is(fields, Map(String, Json))
	local settings = { is_automatic = false, private = M.PRIVATE, folders = {} } --: is(settings, Settings)
	local f = fields.search_index ~= nil and values.fields(fields.search_index) or {} --: is(f, Map(String, Json))
	settings.is_automatic = f.index_after_first_search == true
	if f.excluded_file_names ~= nil then settings.private = table.concat(texts_in(f.excluded_file_names), ", ") end
	for path, one in pairs(f.folders ~= nil and values.fields(f.folders) or {}) do
		local own = values.fields(one)
		if path:sub(1, 1) ~= "/" then error("folders needs whole paths, not “" .. path .. "”", 0) end
		settings.folders[#settings.folders + 1] = { path = path, is_allowed = own.allow_readable_copy == true, is_paused = own.paused == true }
	end
	table.sort(settings.folders, function(a, b) return a.path < b.path end)
	return settings
end
--: is_function(read_settings, { Map(String, Json) }, { Settings })

-- Without what is only changed by hand.
local function written(settings)
	--: is(settings, Settings)
	local folders = {} --: is(folders, Map(String, Json))
	for _, one in ipairs(settings.folders) do
		local own = {} --: is(own, Map(String, Json))
		if one.is_allowed then own.allow_readable_copy = true end
		if one.is_paused then own.paused = true end
		folders[one.path] = { is = "object", fields = own }
	end
	return { search_index = { is = "object", fields = { index_after_first_search = settings.is_automatic, folders = { is = "object", fields = folders } } } }
end
--: is_function(written, { Settings }, { Map(String, Json) })

-- Whether a folder is the other one or in it.
local function is_in(path, outer)
	--: is(path, String); is(outer, String)
	return path == outer or outer == "/" or path:sub(1, #outer + 1) == outer .. "/"
end
--: is_function(is_in, { String, String }, { Boolean })

local function why_not(place)
	--: is(place, finding_indexed.Place)
	local kept = " The index would keep a readable copy of its texts on this computer."
	if place.is_encrypted then return "This folder is encrypted." .. kept end
	if place.is_removable then return "This folder is on a removable disk." .. kept end
	if place.needs_password then return "This folder needs a password." .. kept end
	if place.is_encrypted == nil or place.is_removable == nil or place.needs_password == nil then return "This folder may be on another computer or an encrypted disk." .. kept end
	return nil
end
--: is_function(why_not, { finding_indexed.Place }, { Optional(String) })

local function grouped(count) return (("%d"):format(count):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")) end
--: is_function(grouped, { Number }, { String })
local function counted(count) return grouped(count) .. (count == 1 and " file" or " files") end
--: is_function(counted, { Number }, { String })

function M.new(o)
	--: is(o, Options)
	local tools, noted, open = o.tools, changes.new(), {}
	--: is(open, Map(String, Open))
	local settings, problem, on_battery, is_full, is_closed = read_settings({}), nil, false, false, false
	-- By path: folders in it that were indexed separately before.
	local replaced_in = {} --: is(replaced_in, Map(String, List(String)))
	--: is(problem, Optional(String)); is(on_battery, Boolean); is(is_full, Boolean); is(is_closed, Boolean)

	local function hold_all()
		for _, one in pairs(open) do one.index.hold(one.entry.is_paused or on_battery or is_full) end
		noted:wrote("folders")
	end
	local look_at_room
	look_at_room = function()
		if is_closed then return end
		local is_working = false
		for _, one in pairs(open) do
			local counts = one.counts
			is_working = is_working or not one.index.state().is_whole or counts ~= nil and counts.count_unread > 0
		end
		-- While there's nothing to write, nobody has to look.
		if not is_working then return end
		local room = o.room()
		local now = room ~= nil and room < LEAST_ROOM
		if now ~= is_full then
			is_full = now
			hold_all()
		end
		tools.wake(look_at_room, tools.now_ms() + ROOM_MS)
	end

	-- Asks what is in the index after a change, but not after each of many.
	local count = nil --: is(count, Optional(Function({ Open }, {})))
	local function count_soon(one)
		--: is(one, Open)
		if one.is_counting then
			one.is_due = true
			return
		end
		one.is_counting = true
		tools.wake(function() if count and not one.stopped then count(one) end end, tools.now_ms() + COUNTS_MS)
	end
	count = function(one)
		one.is_due = false
		one.index.count(function(now)
			one.is_counting = false
			if one.stopped then return end
			one.counts = now.is == "done" and now.value or one.counts
			one.bytes = o.size_of(one.name) + o.size_of(one.name .. "-wal")
			noted:wrote("folders")
			if one.is_due then count_soon(one) end
		end)
	end

	-- The path says what it's of, and nobody has to read it from the file's name.
	local function name_of(path) return hash.hex(hash.sha256(path)):sub(1, 32) end
	--: is_function(name_of, { String }, { String })
	local function open_one(entry, share)
		--: is(entry, Entry); is(share, Number)
		local name, one, place = name_of(entry.path), nil, o.place_of(entry.path, o.directory)
		--: is(one, Optional(Open))
		local trouble = why_not(place)
		if trouble and not entry.is_allowed then return trouble end
		local index, why = folder_indexed.open({ tools = tools, path = entry.path, folder_at = o.folder_at, private = ignoring.typed(settings.private), filed = o.open_index(o.directory .. "/" .. name), place = place, is_wanted = entry.is_allowed,
			most_followed = share, read_text = o.read_text, most_bytes = MOST_INDEXED, most_searched = o.most_searched, read_properties = o.read_properties, kept_apart = o.keeps_apart and settings.private or nil, log = function(text) o.log("Index: " .. text) end, changed = function() if one then count_soon(one) end end })
		if not index then return why end
		local new = { entry = entry, index = index, name = name, counts = nil, bytes = 0, is_counting = false, is_due = false, stopped = false } --: is(new, Open)
		one = new
		open[entry.path] = new
		index.hold(entry.is_paused or on_battery or is_full)
		count_soon(new)
		tools.wake(look_at_room, tools.now_ms())
		return nil
	end
	--: is_function(open_one, { Entry, Number }, { Optional(String) })
	local function drop(path)
		--: is(path, String)
		local one = open[path]
		if not one then return end
		open[path], one.stopped = nil, true
		one.index.give_up(function(done) if done.is == "failed" then o.log("An index couldn't be deleted: " .. done.why) else return end end)
	end

	-- Opens and drops indexes until they're those of the settings.
	local function apply()
		local wanted = {} --: is(wanted, Map(String, Entry))
		for _, one in ipairs(settings.folders) do wanted[one.path] = one end
		for path in pairs(open) do if not wanted[path] then drop(path) end end
		problem = nil
		if #settings.folders > 0 then problem = o.prepare() end
		if problem then return noted:wrote("folders") end
		for _, entry in ipairs(settings.folders) do
			local there = open[entry.path]
			if there then there.entry = entry else
				local why = open_one(entry, math.floor(o.most_followed / #settings.folders))
				if why then o.log("“" .. entry.path .. "” isn't indexed: " .. why) end
			end
		end
		hold_all()
	end
	-- What somebody has written and can't be used isn't replaced.
	local is_wrong = false
	local function change(with)
		--: is(with, Function({ Settings }, {}))
		if is_wrong then return problem end
		local new = { is_automatic = settings.is_automatic, private = settings.private, folders = {} } --: is(new, Settings)
		for i, one in ipairs(settings.folders) do new.folders[i] = { path = one.path, is_allowed = one.is_allowed, is_paused = one.is_paused } end
		with(new)
		local trouble = o.settings.change(written(settings), written(new))
		if trouble then
			problem = trouble
			noted:wrote("folders")
			return trouble
		end
		return problem
	end
	--: is_function(change, { Function({ Settings }, {}) }, { Optional(String) })
	local function take(fields)
		--: is(fields, Map(String, Json))
		local now, why = attempt(function() return read_settings(fields) end)
		is_wrong = now == nil
		if not now then
			problem = "The settings of search_index can't be used: " .. (why or "")
			noted:wrote("folders")
			return { "search_index: " .. (why or "") }
		end
		if now.private == settings.private and #own_settings.differences(written(now), written(settings)) == 0 and not problem then return {} end
		settings = now
		apply()
		return {}
	end
	--: is(take, own_settings.Take)
	o.settings.add(take)
	-- What is left of folders that somebody has taken out of the file while the program didn't run.
	if not problem then
		local wanted = {} --: is(wanted, Set(String))
		for _, one in ipairs(settings.folders) do wanted[name_of(one.path)] = true end
		for _, name in ipairs(o.list_files()) do
			local own = name:match("^(%x+)") or ""
			if #own == 32 and not wanted[own] then o.remove_file(name) end
		end
	end
	local power = o.power
	local follow = power and power.follow
	local following = follow and follow({ started = function() end, interrupted = function() end, heard = function(state)
		local now = state.is_plugged_in == false
		if state.is_plugged_in == nil then for _, one in ipairs(state.batteries) do now = now or one.now == "discharging" end end
		if now == on_battery then return end
		on_battery = now
		hold_all()
	end })

	local function covering(path)
		--: is(path, String)
		for _, one in pairs(open) do if is_in(path, one.entry.path) then return one end end
		return nil
	end
	--: is_function(covering, { String }, { Optional(Open) })
	local function said(one)
		--: is(one, Open)
		local state, counts = one.index.state(), one.counts
		local left = counts and counts.count_unread or 0
		if state.why then return "Not up to date: " .. state.why, false end
		if state.is_whole and left == 0 then
			if not state.is_known then return "Checking for changes…", true end
			local text = counts and counted(counts.count - counts.hidden - counts.ignored) or ""
			if not state.is_heard then text = text .. " · changes in some folders are only noticed every 15 minutes, because the system can't watch more folders" end
			return text, true
		end
		local progress = "Looking for files…"
		if state.is_whole and counts then progress = ("Indexing: %s of %s"):format(grouped(counts.count - left), counted(counts.count)) end
		if one.entry.is_paused then return "Paused · " .. progress:gsub("^Indexing: ", ""), false end
		if on_battery then return "Paused while on battery · " .. progress:gsub("^Indexing: ", ""), false end
		if is_full then return "Paused: less than 5 GB of disk space are free", false end
		return progress, false
	end
	--: is_function(said, { Open }, { String, Boolean })
	local function info_of(one)
		--: is(one, Open)
		local text, is_done = said(one)
		local info = { path = one.entry.path, said = text, is_paused = one.entry.is_paused, is_done = is_done, bytes = one.bytes, private = one.counts and one.counts.private or 0, replaced = replaced_in[one.entry.path] or {} } --: is(info, Info)
		return info
	end
	--: is_function(info_of, { Open }, { Info })

	return { changes = noted, place = function(path)
		local one = covering(path)
		if not one then return nil end
		local outer = one.entry.path
		return { index = one.index, below = path == outer and "" or path:sub(outer == "/" and 2 or #outer + 2) .. "/" }
	end, can_add = function(path)
		noted:read("folders")
		return not covering(path) and not problem and not is_in(path, o.directory)
	end, offer = function(path)
		noted:read("folders")
		if covering(path) or problem then return nil end
		-- The folder of the indexes grows by what is indexed in it.
		if is_in(path, o.directory) or not o.is_folder(path) then return nil end
		return { why = why_not(o.place_of(path, o.directory)) }
	end, add = function(path, is_agreed)
		if covering(path) then return nil end
		return change(function(new)
			local kept, replaced = {}, {} --: is(kept, List(Entry)); is(replaced, List(String))
			for _, one in ipairs(new.folders) do
				if is_in(one.path, path) then
					replaced[#replaced + 1] = one.path
					for _, inner in ipairs(replaced_in[one.path] or {}) do replaced[#replaced + 1] = inner end
				else kept[#kept + 1] = one end
			end
			replaced_in[path] = replaced
			kept[#kept + 1] = { path = path, is_allowed = is_agreed, is_paused = false }
			new.folders = kept
		end)
	end, remove = function(path)
		change(function(new)
			local kept = {} --: is(kept, List(Entry))
			for _, one in ipairs(new.folders) do if one.path ~= path then kept[#kept + 1] = one end end
			new.folders = kept
		end)
	end, deleted = function(path)
		local one = covering(path)
		if one and path ~= one.entry.path then
			local outer = one.entry.path
			one.index.take_out({ path:sub(outer == "/" and 2 or #outer + 2) }, function(done) if done.is == "failed" then o.log("The index still has something of a deleted file: " .. done.why) else return end end)
		end
		local is_any = false
		for _, each in ipairs(settings.folders) do is_any = is_any or is_in(each.path, path) end
		if not is_any then return end
		change(function(new)
			local kept = {} --: is(kept, List(Entry))
			for _, each in ipairs(new.folders) do if not is_in(each.path, path) then kept[#kept + 1] = each end end
			new.folders = kept
		end)
	end, pause = function(path, so)
		change(function(new) for _, one in ipairs(new.folders) do if one.path == path then one.is_paused = so end end end)
	end, list = function()
		noted:read("folders")
		local all = {} --: is(all, List(Info))
		for _, entry in ipairs(settings.folders) do
			local one = open[entry.path]
			if one then all[#all + 1] = info_of(one) else all[#all + 1] = { path = entry.path, said = "Not indexed: it's encrypted, removable or on another computer. To allow it, remove it here and index it again.", is_paused = false, is_done = false, bytes = 0, private = 0, replaced = replaced_in[entry.path] or {} } end
		end
		return all
	end, info = function(path)
		noted:read("folders")
		local one = covering(path)
		return one and info_of(one)
	end, is_automatic = function()
		noted:read("folders")
		return settings.is_automatic
	end, set_automatic = function(so)
		change(function(new) new.is_automatic = so end)
	end, problem = function()
		noted:read("folders")
		return problem
	end, close = function()
		is_closed = true
		if following then following.stop() end
		for _, one in pairs(open) do
			one.stopped = true
			one.index.close()
		end
	end }
end
--: is_function(M.new, { Options }, { IndexedFolders })

return M
