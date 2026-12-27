-- Finding in a folder and all its subfolders.
--
--   finding.findable(tools, folder, read_text, read_properties) -> a finding.Findable(Found) (docs/finding.md). read_text: a files.finding.ReadText for search in texts; nil: none. read_properties: a files.finding.ReadProperties; nil: none. It only reads files whose name and listed properties don't already match
--     Found: entry: a folders.Entry. folder_names: the folders that lead to it, outermost first
--     Properties: "title": its name. "is_folder". For files also "size_bytes", "changed_at", "is_program", "text", and those of the file
--   finding.list_below(tools, folder) -> a function that returns everything in Parts: first the direct content of a folder by name, then that of its subfolders
--   finding.asking(read_text, read_properties, wanted) -> a finding.sources AskFor(Found): gets the properties of one, for finding.by_asking
--   finding.source({ tools, folder, read_text, read_properties }) -> a finding.sources Source(Found) for the index. A key is the path relative to the folder. Each subfolder is watched separately, as far
--     as the system allows
--     about(entry) (optional): what else is part of its version. Folders for which it isn't "" aren't followed. most_followed (optional): how many folders are followed at most
--   finding.read_text_if(is_opened, read_text) -> read_text, or nil: whether the texts of a place's files are indexed
--
-- Links are found, but not followed. A subfolder that can't be listed is a loss.
local changes = require("finding.changes")
local file_finding = require("files.finding")
local finding = require("finding.finding")
local folders = require("folders.folder")
local property = require("finding.property")
local results = require("results")
local sources = require("finding.sources")

local M = {}

--: local Running = results.Running
--: Found = { entry = folders.Entry, folder_names = List(String) }
--: Tools = { now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}) }
--: extends(Tools, results.Tools)
--: ToFind = { about = Optional(Function({ folders.Entry }, { String })), most_followed = Optional(Number), tools = Tools, folder = folders.Folder, read_text = Optional(file_finding.ReadText), read_properties = Optional(file_finding.ReadProperties) }
-- ms: how long a name isn't reported again. is_again: whether it changed again in that time
--: Recent = { ms = Number, is_again = Boolean }
--: List_ = Function({ results.Told(results.Part(folders.Entry)) }, { Running })
-- The remaining work: a folder to list, or known items from `at` on. Immutable, so that the next Part can be requested more than once.
--: Left = { folder_names = List(String), list = Optional(List_), known = List(Found), at = Number, below = Optional(Left) }

-- The `what` of the loss for a folder that can't be listed. content: its path.
M.LOST_FOLDER = "the content of a folder"

-- The version of what files.finding's ask_for gives of a file's own properties: since 2 with what their texts are written as. An index reads its files again when it changes.
local OWN = " own 2"

-- Files are read one at a time, so small parts give results early.
local PIECE = 8
-- How many files are asked for at the same time.
local AT_ONCE = 64
-- A folder that is looked up: folder: nil if there's none. waiting: until it's known
--: Lookup = { folder = Optional(folders.Folder), trouble = Optional(results.Trouble), waiting = Optional(List(Function({ Lookup }, {}))) }

function M.list_below(tools, folder)
	--: is(tools, results.Tools); is(folder, folders.Folder)
	local walk = nil
	--: is(walk, Optional(Function({ Left, results.Told(results.Part(Found)) }, { Running })))
	local function part_of(left, losses)
		--: is(left, Optional(Left)); is(losses, List(results.Loss))
		local items, again = {}, walk
		--: is(items, List(Found))
		if left and not left.list then
			for i = left.at, math.min(left.at + PIECE - 1, #left.known) do items[#items + 1] = left.known[i] end
			if left.at + PIECE > #left.known then left = left.below
			else left = { folder_names = left.folder_names, list = nil, known = left.known, at = left.at + PIECE, below = left.below } end
		end
		local next_left = left
		return results.part(items, next_left and again and function(more) return again(next_left, more) end or nil, losses)
	end
	--: is_function(part_of, { Optional(Left), List(results.Loss) }, { results.Result(results.Part(Found)) })
	walk = function(left, told)
		local list, names, none = left.list, left.folder_names, {}
		--: is(none, List(results.Loss))
		if not list then return results.later(tools, told, part_of(left, none)) end
		return list(function(listed)
			--: is(listed, results.Result(results.Part(folders.Entry)))
			if listed.is == "stopped" then return told(listed) end
			if listed.is ~= "done" then
				if #names == 0 then return told(listed) end
				return told(part_of(left.below, { { what = M.LOST_FOLDER, content = table.concat(names, "/"), why = results.why(listed) } }))
			end
			local listing = listed.value
			--: is(listing, results.Part(folders.Entry))
			local entries, known, below, list_more = {}, {}, left.below, listing.list_more
			--: is(entries, List(folders.Entry)); is(known, List(Found)); is(below, Optional(Left))
			for i, entry in ipairs(listing.items) do entries[i] = entry end
			table.sort(entries, function(a, b) return a.name < b.name end)
			for i = #entries, 1, -1 do
				local entry = entries[i]
				if entry then
					known[i] = { entry = entry, folder_names = names }
					if entry.is == "folder" then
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
--: is_function(M.list_below, { results.Tools, folders.Folder }, { Function({ results.Told(results.Part(Found)) }, { Running }) })

-- wanted: properties are only read from files that don't match these conditions without them; nil: from all
local function asking(read_text, read_properties, wanted)
	--: is(read_text, Optional(file_finding.ReadText)); is(read_properties, Optional(file_finding.ReadProperties)); is(wanted, Optional(List(property.Condition)))
	return function(steps, one, fail, next_)
		--: is(steps, results.Steps); is(one, Found); is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ List(property.Property), Optional(List(property.UnreadText)) }, {}))
		local entry = one.entry
		local own = { property.title(entry.name), { is = "yes or no", name = "is_folder", is_so = entry.is == "folder" } }
		--: is(own, List(property.Property))
		if entry.is ~= "file" then return next_(own, nil) end
		local file = entry.file
		local size, changed_at, is_program = file.size_bytes, file.changed_at_unix_seconds, file.is_program
		if size then own[#own + 1] = { is = "number", name = "size_bytes", number = size } end
		if changed_at then own[#own + 1] = { is = "time", name = "changed_at", unix_seconds = changed_at } end
		if is_program ~= nil then own[#own + 1] = { is = "yes or no", name = "is_program", is_so = is_program } end
		local more_of = read_properties
		if wanted and property.fits(own, wanted) then more_of = nil end
		return file_finding.ask_for(steps, file, entry.name, read_text, fail, function(said, unread)
			for _, more in ipairs(said) do own[#own + 1] = more end
			return next_(own, unread)
		end, more_of)
	end
end
--: is_function(asking, { Optional(file_finding.ReadText), Optional(file_finding.ReadProperties), Optional(List(property.Condition)) }, { sources.AskFor(Found) })

M.asking = asking

function M.findable(tools, folder, read_text, read_properties)
	--: is(read_properties, Optional(file_finding.ReadProperties))
	--: is(tools, results.Tools); is(folder, folders.Folder); is(read_text, Optional(file_finding.ReadText))
	return { find = function(conditions, told)
		--: is(conditions, List(property.Condition))
		return finding.by_asking(M.list_below(tools, folder), asking(read_text, read_properties, conditions)).find(conditions, told)
	end }
end
--: is_function(M.findable, { results.Tools, folders.Folder, Optional(file_finding.ReadText), Optional(file_finding.ReadProperties) }, { finding.Findable(Found) })

-- By default, only for places that the user has opened as a source (docs/finding.md). This is the only place that decides it.
function M.read_text_if(is_opened, read_text)
	--: is(is_opened, Boolean); is(read_text, file_finding.ReadText)
	return is_opened and read_text or nil
end
--: is_function(M.read_text_if, { Boolean, file_finding.ReadText }, { Optional(file_finding.ReadText) })

-- A file that is being written is reported at once and then in these intervals, doubling each time. The first is long enough for modification times to differ (finding.changes).
local SOON_MS, LATE_MS = 3000, 5 * 60 * 1000
-- Systems limit the number of watched folders. The others are listed again from time to time.
local MOST_FOLLOWED = 20000

local function in_it(path, name)
	--: is(path, String); is(name, String)
	return path == "" and name or path .. "/" .. name
end

function M.source(options)
	--: is(options, ToFind)
	local tools, outer = options.tools, options.folder
	local can_follow = outer.follow_changes ~= nil
	local tell, followed, count_followed, are_some_left, is_waiting, recent = nil, {}, 0, false, false, {}
	--: is(tell, Optional(sources.Tell)); is(followed, Map(String, Running)); is(are_some_left, Boolean); is(is_waiting, Boolean); is(recent, Map(String, Recent))

	local about, most_followed = options.about or function() return "" end, options.most_followed or MOST_FOLLOWED
	local function stamp_of(entry)
		--: is(entry, folders.Entry)
		local own = entry.is == "file" and changes.stamp(entry.file, tools.unix_time()) or entry.is ~= "file" and entry.is or ""
		return own ~= "" and own .. about(entry) or ""
	end
	--: is_function(stamp_of, { folders.Entry }, { String })
	local function path_of(found)
		--: is(found, Found)
		return in_it(table.concat(found.folder_names, "/"), found.entry.name)
	end

	local function unfollow(path)
		--: is(path, String)
		for own, running in pairs(followed) do
			if own == path or own:sub(1, #path + 1) == path .. "/" then
				followed[own], count_followed = nil, count_followed - 1
				running.stop()
			end
		end
	end
	--: is_function(unfollow, { String }, {})
	local follow_one
	-- For the content of a new folder.
	local function follow_below(path, folder)
		--: is(path, String); is(folder, folders.Folder)
		follow_one(path, folder)
		local function hear(part)
			--: is(part, results.Result(results.Part(Found)))
			local hear_keys = tell
			if part.is ~= "done" or not hear_keys then return end
			local keys, more = {}, part.value.list_more
			--: is(keys, List(String))
			for i, one in ipairs(part.value.items) do
				local entry = one.entry
				keys[i] = in_it(path, path_of(one))
				if entry.is == "folder" and about(entry) == "" then follow_one(keys[i] or "", entry) else continue end
			end
			if #keys > 0 then hear_keys(keys, false) end
			if more then more(hear) end
		end
		--: is(hear, results.Told(results.Part(Found)))
		M.list_below(tools, folder)(hear)
	end
	--: is_function(follow_below, { String, folders.Folder }, {})
	local function wait(path, own)
		--: is(path, String); is(own, Recent)
		tools.wake(function()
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
	--: is_function(wait, { String, Recent }, {})
	local function heard(path, folder, name)
		--: is(path, String); is(folder, folders.Folder); is(name, String)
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
			if found.is ~= "done" or not tell then return end
			local entry = found.value
			if not entry then return unfollow(own) end
			if entry.is ~= "folder" or about(entry) ~= "" then return unfollow(own) end
			if not followed[own] then follow_below(own, entry) end
		end)
	end
	--: is_function(heard, { String, folders.Folder, String }, {})
	follow_one = function(path, folder)
		--: is(path, String); is(folder, folders.Folder)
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
			if hear and gap.can_have_missed_some and not is_first then hear(nil, true) end
			is_first = false
		end, heard = function(name) heard(path, folder, name) end, interrupted = function()
			-- It was removed, or the system's limit is reached.
			if path ~= "" then unfollow(path) end
			are_some_left = true
		end })
	end
	--: is_function(follow_one, { String, folders.Folder }, {})

	return { list_changes = function(known, told)
		local steps, there = results.steps(), { [""] = true }
		--: is(there, Set(String))
		are_some_left = false
		follow_one("", outer)
		local function hear(tell_part)
			--: is(tell_part, results.Told(changes.Changes(Found)))
			return function(part)
				--: is(part, results.Result(results.Part(Found)))
				if part.is ~= "done" then return tell_part(part) end
				local listed, by_key, new, more = {}, {}, changes.none(true), part.value.list_more
				--: is(listed, List(changes.Listed)); is(by_key, Map(String, Found)); is(new, changes.Changes(Found))
				new.losses = part.value.losses
				for _, one in ipairs(part.value.losses) do
					if one.what == M.LOST_FOLDER and one.content then new.unknown_below[#new.unknown_below + 1] = one.content .. "/" else new.is_all = false end
				end
				for i, one in ipairs(part.value.items) do
					local path, entry = path_of(one), one.entry
					listed[i], by_key[path] = { key = path, stamp = stamp_of(one.entry) }, one
					if entry.is == "folder" and about(entry) == "" then
						there[path] = true
						follow_one(path, entry)
					else continue end
				end
				if more then new.list_more = function(told_more)
					steps.now(more(hear(told_more)))
					return steps.running
				end
				else
					for path in pairs(followed) do if not there[path] and followed[path] then unfollow(path) end end
					if tell and are_some_left and not is_waiting then
						is_waiting = true
						tools.wake(function()
							is_waiting = false
							local own = tell
							if own then own(nil, false) end
						end, tools.now_ms() + sources.AGAIN_MS)
					end
				end
				steps.now(changes.compare(known, listed, tell_part, function(same, others)
					new.same = same
					for i, one in ipairs(others) do new.changed[i] = { key = one.key, stamp = one.stamp, thing = by_key[one.key] } end
					tell_part(results.done(new))
				end))
			end
		end
		--: is_function(hear, { results.Told(changes.Changes(Found)) }, { results.Told(results.Part(Found)) })
		steps.now(M.list_below(tools, outer)(hear(told)))
		return steps.running
	end, find_several = function(keys, told_all)
		-- Each folder is only looked up once for all that are in it.
		local known, lookups = { [""] = { folder = outer, trouble = nil, waiting = nil } }, {} --: is(known, Map(String, Lookup)); is(lookups, List(Running))
		local function find_folder(path, next_)
			--: is(path, String); is(next_, Function({ Lookup }, {}))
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
					if found.is ~= "done" then own.trouble = found else
						local entry = found.value
						own.folder = entry and entry.is == "folder" and entry or nil
					end
					finish()
				end)
			end)
		end
		--: is_function(find_folder, { String, Function({ Lookup }, {}) }, {})
		local running = sources.one_by_one(function(key, told)
			local steps, path = results.steps(), key:match("^(.*)/[^/]*$") or ""
			find_folder(path, function(own)
				local folder = own.folder
				if not folder then return told(own.trouble or results.done(nil)) end
				steps.now(folder.find_one(key:match("[^/]*$") or "", function(found)
					if found.is ~= "done" then return told(found) end
					local entry, folder_names = found.value, {} --: is(folder_names, List(String))
					if not entry then return told(results.done(nil)) end
					for name in path:gmatch("[^/]+") do folder_names[#folder_names + 1] = tostring(name) end
					local new = { key = key, stamp = stamp_of(entry), thing = { entry = entry, folder_names = folder_names } } --: is(new, changes.Changed(Found))
					told(results.done(new))
				end))
			end)
			return steps.running
		end, AT_ONCE)(keys, told_all)
		return { stop = function()
			running.stop()
			for _, one in ipairs(lookups) do one.stop() end
		end }
	end, ask_for = asking(options.read_text, options.read_properties, nil), follow = can_follow and function(hear)
		tell = hear
		return { stop = function()
			tell = nil
			for path, running in pairs(followed) do
				followed[path] = nil
				running.stop()
			end
			count_followed = 0
		end }
	end or nil, list_waiting = function()
		local all = {}
		--: is(all, List(String))
		for path, one in pairs(recent) do if one.is_again then all[#all + 1] = path end end
		return all
	end, is_heard = function() return tell ~= nil and not are_some_left end, again_ms = sources.AGAIN_MS, is_tree = true, version = (options.read_text and "texts 1" or "1") .. OWN .. (options.read_properties and " " .. options.read_properties.version or "") }
end
--: is_function(M.source, { ToFind }, { sources.Source(Found) })

return M
