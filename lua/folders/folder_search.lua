-- Finding in a folder and all its subfolders.
--
--   finding.findable(tools, folder, read_text, read_properties) -> a finding.Findable(Found) (docs/finding.md). read_text: a files.file_search.ReadText for search in texts; nil: none. read_properties: a files.file_search.ReadProperties; nil: none. It only reads files whose name and listed properties don't already match
--     Found: entry: a folders.Entry. folder_names: the folders that lead to it, outermost first
--     Properties: "title": its name. "is_folder". For files also "size_bytes", "changed_at", "is_program", "text", and those of the file
--   finding.list_below(tools, folder) -> a function that returns everything in Parts: first the direct content of a folder by name, then that of its subfolders
--   finding.asking(read_text, read_properties, wanted) -> a search.index_source AskFor(Found): gets the properties of one, for finding.by_asking
--   finding.source({ tools, folder, read_text, read_properties }) -> a search.index_source Source(Found) for the index. A key is the path relative to the folder. Each subfolder is watched separately, as far
--     as the system allows
--     about(entry) (optional): what else is part of its version. Folders for which it isn't "" aren't followed. most_followed (optional): how many folders are followed at most
--   finding.read_text_if(is_opened, read_text) -> read_text, or nil: whether the texts of a place's files are indexed
--
-- Links are found, but not followed. A subfolder that can't be listed is a loss.
local changes = require("search.change_detection")
local file_finding = require("files.file_search")
local finding = require("search.searchable")
local folders = require("folders.folder")
local property = require("search.property")
local results = require("results")
local sources = require("search.index_source")

local M = {}

--: local Running = results.Operation
--: FolderSearchResult = { entry = folders.Entry, folder_names = List(String) }
--: Tools = { now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}) }
--: extends(Tools, results.EventLoop)
--: ToFind = { about = Optional(Function({ folders.Entry }, { String })), most_followed = Optional(Number), tools = Tools, folder = folders.Folder, read_text = Optional(file_finding.ReadText), read_properties = Optional(file_finding.ReadProperties) }
-- ms: how long a name isn't reported again. is_again: whether it changed again in that time
--: Recent = { ms = Number, is_again = Boolean }
--: List_ = Function({ results.ResultCallback(results.ListPage(folders.Entry)) }, { Running })
-- The remaining work: a folder to list, or known items from `at` on. Immutable, so that the next Part can be requested more than once.
--: Left = { folder_names = List(String), list = Optional(List_), known = List(FolderSearchResult), at = Number, below = Optional(Left) }

-- The `what` of the loss for a folder that can't be listed. content: its path.
M.LOST_FOLDER = "the content of a folder"

-- The version of what files.file_search's ask_for gives of a file's own properties: since 2 with what their texts are written as. An index reads its files again when it changes.
local OWN = " own 2"

-- Files are read one at a time, so small parts give results early.
local PIECE = 8
-- How many files are asked for at the same time.
local AT_ONCE = 64
-- A folder that is looked up: folder: nil if there's none. waiting: until it's known
--: Lookup = { folder = Optional(folders.Folder), trouble = Optional(results.ErrorResult), waiting = Optional(List(Function({ Lookup }, {}))) }

function M.list_below(tools, folder)
	--: is(tools, results.EventLoop); is(folder, folders.Folder)
	--: returns(Function({ results.ResultCallback(results.ListPage(FolderSearchResult)) }, { Running }))
	local walk = nil
	--: is(walk, Optional(Function({ Left, results.ResultCallback(results.ListPage(FolderSearchResult)) }, { Running })))
	local function part_of(left, losses)
		--: is(left, Optional(Left)); is(losses, List(results.DataLoss))
		--: returns(results.Result(results.ListPage(FolderSearchResult)))
		local items, again = {}, walk
		--: is(items, List(FolderSearchResult))
		if left and not left.list then
			for i = left.at, math.min(left.at + PIECE - 1, #left.known) do items[#items + 1] = left.known[i] end
			if left.at + PIECE > #left.known then left = left.below
			else left = { folder_names = left.folder_names, list = nil, known = left.known, at = left.at + PIECE, below = left.below } end
		end
		local next_left = left
		return results.list_page_result(items, next_left and again and function(more) return again(next_left, more) end or nil, losses)
	end
	walk = function(left, told)
		local list, names, none = left.list, left.folder_names, {}
		--: is(none, List(results.DataLoss))
		if not list then return results.deliver_later(tools, told, part_of(left, none)) end
		return list(function(listed)
			--: is(listed, results.Result(results.ListPage(folders.Entry)))
			if listed.discriminator == "stopped" then return told(listed) end
			if listed.discriminator ~= "done" then
				if #names == 0 then return told(listed) end
				return told(part_of(left.below, { { lost_item_description = M.LOST_FOLDER, content = table.concat(names, "/"), reason = results.error_message_from_result(listed) } }))
			end
			local listing = listed.value
			--: is(listing, results.ListPage(folders.Entry))
			local entries, known, below, list_more = {}, {}, left.below, listing.list_more
			--: is(entries, List(folders.Entry)); is(known, List(FolderSearchResult)); is(below, Optional(Left))
			for i, entry in ipairs(listing.items) do entries[i] = entry end
			table.sort(entries, function(a, b) return a.name < b.name end)
			for i = #entries, 1, -1 do
				local entry = entries[i]
				if entry then
					known[i] = { entry = entry, folder_names = names }
					if entry.discriminator == "folder" then
						local inner = {}
						--: is(inner, List(String))
						for k, name in ipairs(names) do inner[k] = name end
						inner[#inner + 1] = entry.name
						below = { folder_names = inner, list = function(told_inner) return entry.list(told_inner) end, known = {}, at = 1, below = below }
					else continue end
				end
			end
			if list_more then below = { folder_names = names, list = function(hear) return list_more(hear) end, known = {}, at = 1, below = below } end
			told(part_of({ folder_names = names, list = nil, known = known, at = 1, below = below }, listing.losses))
		end)
	end
	local all = walk
	return function(told) return all({ folder_names = {}, list = function(told_first) return folder.list(told_first) end, known = {}, at = 1, below = nil }, told) end
end

-- wanted: properties are only read from files that don't match these conditions without them; nil: from all
local function asking(read_text, read_properties, wanted)
	--: is(read_text, Optional(file_finding.ReadText)); is(read_properties, Optional(file_finding.ReadProperties)); is(wanted, Optional(List(property.Condition)))
	--: returns(sources.RequestProperties(FolderSearchResult))
	return function(steps, one, fail, next_)
		--: is(steps, results.OperationSequence); is(one, FolderSearchResult); is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(property.Property), Optional(List(property.UnreadText)) }, {}))
		local entry = one.entry
		local own = { property.title(entry.name), { discriminator = "yes or no", name = "is_folder", is_true = entry.discriminator == "folder" } }
		--: is(own, List(property.Property))
		if entry.discriminator ~= "file" then return next_(own, nil) end
		local file = entry.file
		local size, changed_at, is_program = file.size_bytes, file.changed_at_unix_seconds, file.is_program
		if size then own[#own + 1] = { discriminator = "number", name = "size_bytes", number = size } end
		if changed_at then own[#own + 1] = { discriminator = "time", name = "changed_at", unix_seconds = changed_at } end
		if is_program ~= nil then own[#own + 1] = { discriminator = "yes or no", name = "is_program", is_true = is_program } end
		local more_of = read_properties
		if wanted and property.fits(own, wanted) then more_of = nil end
		return file_finding.ask_for(steps, file, entry.name, read_text, fail, function(said, unread)
			for _, more in ipairs(said) do own[#own + 1] = more end
			return next_(own, unread)
		end, more_of)
	end
end

M.create_property_reader = asking

function M.findable(tools, folder, read_text, read_properties)
	--: is(read_properties, Optional(file_finding.ReadProperties))
	--: is(tools, results.EventLoop); is(folder, folders.Folder); is(read_text, Optional(file_finding.ReadText))
	--: returns(finding.SearchableSource(FolderSearchResult))
	return { find_items = function(conditions, told)
		--: is(conditions, List(property.Condition))
		return finding.by_asking(M.list_below(tools, folder), asking(read_text, read_properties, conditions)).find_items(conditions, told)
	end }
end

-- By default, only for places that the user has opened as a source (docs/finding.md). This is the only place that decides it.
function M.read_text_if(is_opened, read_text)
	--: is(is_opened, Boolean); is(read_text, file_finding.ReadText)
	--: returns(Optional(file_finding.ReadText))
	return is_opened and read_text or nil
end

-- A file that is being written is reported at once and then in these intervals, doubling each time. The first is long enough for modification times to differ (search.change_detection).
local SOON_MS, LATE_MS = 3000, 5 * 60 * 1000
-- Systems limit the number of watched folders. The others are listed again from time to time.
local MOST_FOLLOWED = 20000

local function in_it(path, name)
	--: is(path, String); is(name, String)
	--: returns(String)
	return path == "" and name or path .. "/" .. name
end

function M.source(options)
	--: is(options, ToFind)
	--: returns(sources.Source(FolderSearchResult))
	local tools, outer = options.tools, options.folder
	local can_follow = outer.follow_changes ~= nil
	local tell, followed, count_followed, are_some_left, is_waiting, recent = nil, {}, 0, false, false, {}
	--: is(tell, Optional(sources.ChangeCallback)); is(followed, Map(String, Running)); is(are_some_left, Boolean); is(is_waiting, Boolean); is(recent, Map(String, Recent))

	local about, most_followed = options.about or function() return "" end, options.most_followed or MOST_FOLLOWED
	local function stamp_of(entry)
		--: is(entry, folders.Entry)
		--: returns(String)
		local own = entry.discriminator == "file" and changes.stamp(entry.file, tools.unix_time()) or entry.discriminator ~= "file" and entry.discriminator or ""
		return own ~= "" and own .. about(entry) or ""
	end
	local function path_of(found)
		--: is(found, FolderSearchResult)
		--: returns(String)
		return in_it(table.concat(found.folder_names, "/"), found.entry.name)
	end

	local function unfollow(path)
		--: is(path, String)
		--: returns()
		for own, running in pairs(followed) do
			if own == path or own:sub(1, #path + 1) == path .. "/" then
				followed[own], count_followed = nil, count_followed - 1
				running.cancel()
			end
		end
	end
	local follow_one
	-- For the content of a new folder.
	local function follow_below(path, folder)
		--: is(path, String); is(folder, folders.Folder)
		--: returns()
		follow_one(path, folder)
		local function hear(part)
			--: is(part, results.Result(results.ListPage(FolderSearchResult)))
			local hear_keys = tell
			if part.discriminator ~= "done" or not hear_keys then return end
			local keys, more = {}, part.value.list_more
			--: is(keys, List(String))
			for i, one in ipairs(part.value.items) do
				local entry = one.entry
				keys[i] = in_it(path, path_of(one))
				if entry.discriminator == "folder" and about(entry) == "" then follow_one(keys[i] or "", entry) else continue end
			end
			if #keys > 0 then hear_keys(keys, false) end
			if more then more(hear) end
		end
		--: is(hear, results.ResultCallback(results.ListPage(FolderSearchResult)))
		M.list_below(tools, folder)(hear)
	end
	local function wait(path, own)
		--: is(path, String); is(own, Recent)
		--: returns()
		tools.schedule(function()
			local hear = tell
			if not hear then return end
			hear({ path }, false)
			if not own.is_again then
				recent[path] = nil
				return
			end
			own.is_again, own.ms = false, math.min(own.ms * 2, LATE_MS)
			wait(path, own)
		end, tools.now_ms() + own.ms)
	end
	local function heard(path, folder, name)
		--: is(path, String); is(folder, folders.Folder); is(name, String)
		--: returns()
		local own, hear = in_it(path, name), tell
		if not hear then return end
		local known = recent[own]
		if known then known.is_again = true
		else
			local new = { ms = SOON_MS, is_again = false } --: is(new, Recent)
			recent[own] = new
			hear({ own }, false)
			wait(own, new)
		end
		folder.find_one(name, function(found)
			if found.discriminator ~= "done" or not tell then return end
			local entry = found.value
			if not entry then return unfollow(own) end
			if entry.discriminator ~= "folder" or about(entry) ~= "" then return unfollow(own) end
			if not followed[own] then follow_below(own, entry) end
		end)
	end
	follow_one = function(path, folder)
		--: is(path, String); is(folder, folders.Folder)
		--: returns()
		local follow = folder.follow_changes
		if not tell or followed[path] then return end
		if not follow or count_followed >= most_followed then
			are_some_left = true
			return
		end
		local is_first = true
		count_followed = count_followed + 1
		followed[path] = follow({ started = function(gap)
			local hear = tell
			if hear and gap.can_have_missed_events and not is_first then hear(nil, true) end
			is_first = false
		end, on_event = function(name) heard(path, folder, name) end, interrupted = function()
			-- It was removed, or the system's limit is reached.
			if path ~= "" then unfollow(path) end
			are_some_left = true
		end })
	end

	return { list_changes = function(known, told)
		local steps, there = results.create_operation_sequence(), { [""] = true }
		--: is(there, Set(String))
		are_some_left = false
		follow_one("", outer)
		local function hear(tell_part)
			--: is(tell_part, results.ResultCallback(changes.ChangeSet(FolderSearchResult)))
			--: returns(results.ResultCallback(results.ListPage(FolderSearchResult)))
			return function(part)
				--: is(part, results.Result(results.ListPage(FolderSearchResult)))
				if part.discriminator ~= "done" then return tell_part(part) end
				local listed, by_key, new, more = {}, {}, changes.none(true), part.value.list_more
				--: is(listed, List(changes.StampedKey)); is(by_key, Map(String, FolderSearchResult)); is(new, changes.ChangeSet(FolderSearchResult))
				new.losses = part.value.losses
				for _, one in ipairs(part.value.losses) do
					if one.lost_item_description == M.LOST_FOLDER and one.content then new.unknown_below[#new.unknown_below + 1] = one.content .. "/" else new.is_complete = false end
				end
				for i, one in ipairs(part.value.items) do
					local path, entry = path_of(one), one.entry
					listed[i], by_key[path] = { key = path, stamp = stamp_of(one.entry) }, one
					if entry.discriminator == "folder" and about(entry) == "" then
						there[path] = true
						follow_one(path, entry)
					else continue end
				end
				if more then new.list_more = function(told_more)
					steps.set_current_operation(more(hear(told_more)))
					return steps.operation
				end
				else
					for path in pairs(followed) do if not there[path] and followed[path] then unfollow(path) end end
					if tell and are_some_left and not is_waiting then
						is_waiting = true
						tools.schedule(function()
							is_waiting = false
							local own = tell
							if own then own(nil, false) end
						end, tools.now_ms() + sources.AGAIN_MS)
					end
				end
				steps.set_current_operation(changes.compare(known, listed, tell_part, function(same, others)
					new.unchanged_keys = same
					for i, one in ipairs(others) do new.changed_items[i] = { key = one.key, stamp = one.stamp, item = by_key[one.key] } end
					tell_part(results.success(new))
				end))
			end
		end
		steps.set_current_operation(M.list_below(tools, outer)(hear(told)))
		return steps.operation
	end, find_by_keys = function(keys, told_all)
		-- Each folder is only looked up once for all that are in it.
		local known, lookups = { [""] = { folder = outer, trouble = nil, waiting = nil } }, {} --: is(known, Map(String, Lookup)); is(lookups, List(Running))
		local function find_folder(path, next_)
			--: is(path, String); is(next_, Function({ Lookup }, {}))
			--: returns()
			local there = known[path]
			if there then
				local waiting = there.waiting
				if waiting then waiting[#waiting + 1] = next_ else next_(there) end
				return
			end
			local own = { folder = nil, trouble = nil, waiting = { next_ } } --: is(own, Lookup)
			known[path] = own
			local function finish()
				local waiting = own.waiting
				own.waiting = nil
				for _, one in ipairs(waiting or {}) do one(own) end
			end
			find_folder(path:match("^(.*)/[^/]*$") or "", function(parent)
				local folder = parent.folder
				if not folder then
					own.trouble = parent.trouble
					return finish()
				end
				lookups[#lookups + 1] = folder.find_one(path:match("[^/]*$") or "", function(found)
					if found.discriminator ~= "done" then own.trouble = found else
						local entry = found.value
						own.folder = entry and entry.discriminator == "folder" and entry or nil
					end
					finish()
				end)
			end)
		end
		local running = sources.one_by_one(function(key, told)
			local steps, path = results.create_operation_sequence(), key:match("^(.*)/[^/]*$") or ""
			find_folder(path, function(own)
				local folder = own.folder
				if not folder then return told(own.trouble or results.success(nil)) end
				steps.set_current_operation(folder.find_one(key:match("[^/]*$") or "", function(found)
					if found.discriminator ~= "done" then return told(found) end
					local entry, folder_names = found.value, {} --: is(folder_names, List(String))
					if not entry then return told(results.success(nil)) end
					for name in path:gmatch("[^/]+") do folder_names[#folder_names + 1] = tostring(name) end
					local new = { key = key, stamp = stamp_of(entry), item = { entry = entry, folder_names = folder_names } } --: is(new, changes.ChangedItem(FolderSearchResult))
					told(results.success(new))
				end))
			end)
			return steps.operation
		end, AT_ONCE)(keys, told_all)
		return { cancel = function()
			running.cancel()
			for _, one in ipairs(lookups) do one.cancel() end
		end }
	end, ask_for = asking(options.read_text, options.read_properties, nil), follow = can_follow and function(hear)
		tell = hear
		return { cancel = function()
			tell = nil
			for path, running in pairs(followed) do
				followed[path] = nil
				running.cancel()
			end
			count_followed = 0
		end }
	end or nil, list_waiting = function()
		local all = {}
		--: is(all, List(String))
		for path, one in pairs(recent) do if one.is_again then all[#all + 1] = path end end
		return all
	end, is_notified_immediately = function() return tell ~= nil and not are_some_left end, again_ms = sources.AGAIN_MS, is_tree = true, version = (options.read_text and "texts 1" or "1") .. OWN .. (options.read_properties and " " .. options.read_properties.version or "") }
end

return M
