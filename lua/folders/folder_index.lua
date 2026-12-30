-- An index of the texts and names in a folder, for searches that find the same as reading all files would (pdog.file_search, pdog.open_folder_search). docs/finding.md, "Indexed folders".
--
--   indexed.open(options) -> Index, or nil and why. options:
--     path; folder_at(path): the folder there; for work that nobody waits for. private: ignoring's Rules: names of files whose texts aren't indexed
--     filed, place, is_wanted, log, changed: as search.indexed_source has them. most_followed: how many folders are followed at most
--     read_text(bytes) -> the text, or nil and what it is instead: "binary" or "encoded". most_bytes: larger texts aren't indexed. most_searched: larger ones aren't searched either
--     kept_apart: the text that `private` was typed as, if the index is kept up to date in the process that writes it (search.index_maintenance), by what `keeper` makes there. Then this one only searches.
--       filed has to be one with `kept`. nil: this one indexes
--   Index:
--     find(below, conditions, told): what the index says, from the folder at `below`: "" or "a/b/". With list_unread, all things that match. Nothing hidden or ignored
--     list_unread(below, told): files whose texts have to be read to know whether they match, as the index doesn't have them: new and changed ones, those that may have passwords or keys, and large ones.
--       nil: there are too many, or the index doesn't know the folder yet, so all have to be read. Ask for this before `find`, as a file can move from here to there
--     find_names(below, words, most, told): search.indexed_source's Keys: the paths from `below` of what has one of these words in its name, as the index has it, without a look at the disk. Nothing hidden or ignored
--     fetch(below, paths, told): those of them that are there, in that order
--     look_up(below, paths, names, told): search.indexed_source's, of each path from `below`, without a look at the disk. A file's stamp is search.change_detection' stamp of it as it was indexed;
--       one that is hidden, ignored or private has more behind it
--     list_skipped(below, what, told): entries that are left out; what: "hidden" or "ignored". about(entry): as left_out's Noted. Both can be true of one
--     count(told): Counts of what isn't searched
--     state, look_again, hold, take_out, give_up, close: search.indexed_source's. keeper: search.index_maintenance's, of one that indexes
--   indexed.keeper({ tools, folder_at, read_text, read_properties }) -> search.index_maintenance's Make: opens what a `kept_apart` one asks for, in the process that writes the index
--   indexed.findable({ tools, index, below, walk, read_text, read_properties }) -> a finding.Findable(Found) that puts these together. walk: one that reads all files, for as long as the index can't be used
local file_finding = require("files.file_search")
local filed_things = require("search.index_file")
local filing = require("search.index_process")
local finding = require("search.searchable")
local finding_indexed = require("search.indexed_source")
local folder_finding = require("folders.folder_search")
local folders = require("folders.folder")
local ignoring = require("files.gitignore")
local keeping = require("search.index_maintenance")
local left_out = require("folders.ignore_rules")
local property = require("search.property")
local results = require("results")

local M = {}

--: local Running = results.Operation
--: local Found = folder_finding.FolderSearchResult
--: extends(finding_indexed.EventLoopWithUnixTime, folder_finding.Tools)
--: IndexCounts = { count = Number, count_unread = Number, count_failed = Number, hidden = Number, ignored = Number, private = Number, binary = Number, encoded = Number, too_large_count = Number }
--: Options = { indexer_private_rules_text = Optional(String), dependencies = finding_indexed.EventLoopWithUnixTime, path = String, get_folder = left_out.GetFolder, private = ignoring.Rules, index_file = filing.IndexFileClient, storage_properties = finding_indexed.StorageProperties, is_index_allowed = Boolean, log = Function({ String }, {}), on_index_state_changed = Function({}, {}),
--:     max_watched_folders = Number, read_text = Function({ String }, { Optional(String), String }), most_bytes = Number, max_searched_bytes = Number, read_properties = Optional(file_finding.ReadProperties) }
--: Index = { keeper = keeping.IndexMaintainer, find_names = Function({ String, List(String), Number, results.ResultCallback(finding_indexed.Keys) }, { Running }), fetch = Function({ String, List(String), results.ResultCallback(List(Found)) }, { Running }), find_entries = Function({ String, List(property.Condition), results.ResultCallback(results.ListPage(Found)) }, { Running }), list_unread = Function({ String, results.ResultCallback(Optional(List(Found))) }, { Running }),
--:     list_skipped = Function({ String, String, results.ResultCallback(List(Found)) }, { Running }), get_skip_reasons = Function({ folders.Entry }, { String }), count = Function({ results.ResultCallback(IndexCounts) }, { Running }), state = Function({}, { finding_indexed.State }),
--:     refresh = Function({ results.ResultCallback(results.NoValue) }, { Running }), set_indexing_paused = Function({ Boolean }, {}), erase_deleted_items = Function({ List(String), results.ResultCallback(results.NoValue) }, { Running }), delete_index = Function({ results.ResultCallback(results.NoValue) }, { Running }), close = Function({}, {}),
--:     look_up = Function({ String, List(String), List(String), results.ResultCallback(List(filed_things.IndexedItem)) }, { Running }) }

-- With more files to read than this, going through the folder is faster than finding each by its path.
local MOST_UNREAD = 500
-- A property for each reason why a text isn't in the index, so that these can be counted and found. "directly": it's large, and searched without the index.
local SKIPPED = { "hidden", "ignored", "private", "binary", "encoded", "large", "directly" }
local function name_of(what)
	--: is(what, String)
	--: returns(String)
	return "skipped_" .. what
end
-- A key that somebody has pasted into a file with another name (RFC 7468).
local KEY = "%-%-%-%-%-BEGIN [A-Z ]*PRIVATE KEY"
-- Changes when the same file would give another text or other properties.
local VERSION = " left out 1"

-- Whether what is left out may be something else if this changes.
local function is_rules(key)
	--: is(key, String)
	--: returns(Boolean)
	local name = key:match("[^/]*$")
	return name == ".gitignore" or name == ".git"
end

function M.open(o)
	--: is(o, Options)
	--: returns(Optional(Index), Optional(String))
	local tools = o.dependencies
	local noted = left_out.noted({ tools = tools, folder_at = o.get_folder, path = o.path, private = o.private })
	-- What was found out while reading a file, until it's put into the index.
	local seen = weak_map() --: is(seen, Map(folders.Entry, String))

	local source = folder_finding.source({ tools = tools, folder = noted.folder, read_properties = o.read_properties, about = function(entry)
		local why = noted.about(entry)
		return why ~= "" and " " .. why or ""
	end, most_followed = o.max_watched_folders })
	local ask_for, list_changes, follow = source.ask_for, source.list_changes, source.follow
	source.version = source.version .. VERSION
	source.ask_for = function(steps, one, fail, next_)
		local entry, why = one.entry, noted.about(one.entry)
		if why:find("hidden", 1, true) or why:find("ignored", 1, true) then
			local own = { property.title(entry.name) } --: is(own, List(property.Property))
			for _, what in ipairs({ "hidden", "ignored" }) do if why:find(what, 1, true) then own[#own + 1] = { discriminator = "yes or no", name = name_of(what), is_true = true } end end
			return next_(own, nil)
		end
		return ask_for(steps, one, fail, function(properties, _)
			if entry.discriminator ~= "file" then return next_(properties, nil) end
			local file = entry.file
			local size = file.size_bytes
			local reason = why ~= "" and why or not size and "large" or nil
			if size and size > o.max_searched_bytes then reason = reason or "large" elseif size and size > o.most_bytes then reason = reason or "directly" end
			if reason then
				local all = {} --: is(all, List(property.Property))
				for i, each in ipairs(properties) do all[i] = each end
				all[#all + 1] = { discriminator = "yes or no", name = name_of(reason), is_true = true }
				return next_(all, nil)
			end
			return next_(properties, { { name = property.names.text, read = function(told)
				return file.read(function(read)
					if read.discriminator ~= "done" then return told(read) end
					if read.value:find(KEY) then
						seen[entry] = "private"
						return told(results.success(nil))
					end
					local text, other = o.read_text(read.value)
					if not text then seen[entry] = other end
					told(results.success(text))
				end)
			end } })
		end)
	end
	source.list_properties_found_while_reading = function(one)
		local what = seen[one.entry]
		seen[one.entry] = nil
		return what and { { discriminator = "yes or no", name = name_of(what), is_true = true } } or {}
	end
	-- How often what is left out has been forgotten: the other half of a `kept_apart` one forgets with it.
	local forgotten = 0
	local function forget()
		forgotten = forgotten + 1
		noted.forget()
	end
	source.list_changes = function(known, told)
		forget()
		return list_changes(known, told)
	end
	if follow then
		source.follow = function(tell, fail)
			return follow(function(keys, was_gap)
				local has_rules = false
				for _, key in ipairs(keys or {}) do
					has_rules = has_rules or is_rules(key)
				end
				if has_rules then forget() end
				tell(keys, was_gap)
				-- Which other files are left out may have changed.
				if has_rules then tell(nil, false) end
			end, fail)
		end
	end

	local typed = o.indexer_private_rules_text
	local apart = typed and keeping.create_client({ event_loop = tools, index_file = o.index_file, index_maintainer_arguments = { o.path, typed, ("%d"):format(o.max_watched_folders), ("%d"):format(o.most_bytes), ("%d"):format(o.max_searched_bytes) }, on_state_changed = o.on_index_state_changed, log = o.log, on_source_revision_changed = noted.forget }) or nil
	local own, why = finding_indexed.new({ event_loop = tools, storage_properties = o.storage_properties, is_allowed_by_user = o.is_index_allowed, index_file = o.index_file, source = source, log = o.log, on_state_changed = o.on_index_state_changed, remote_indexer = apart })
	if not own then
		if apart then apart.close() end
		return nil, why
	end
	local index = own

	local function is_seen(one)
		--: is(one, Found)
		--: returns(Boolean)
		local about = noted.about(one.entry)
		return not about:find("hidden", 1, true) and not about:find("ignored", 1, true)
	end
	-- As they are from the folder at `below`.
	local function from_there(below, list, wanted)
		--: is(below, String); is(list, List(Found)); is(wanted, Optional(Function({ Found }, { Boolean })))
		--: returns(List(Found))
		local _, depth = below:gsub("/", "")
		local out = {} --: is(out, List(Found))
		for _, one in ipairs(list) do
			if wanted and not wanted(one) then continue end
			local names = {} --: is(names, List(String))
			for i = depth + 1, #one.folder_names do names[#names + 1] = one.folder_names[i] end
			out[#out + 1] = { entry = one.entry, folder_names = names }
		end
		return out
	end
	local function find(below, conditions, told)
		--: is(below, String); is(conditions, List(property.Condition)); is(told, results.ResultCallback(results.ListPage(Found)))
		--: returns(Running)
		local function hear(tell)
			--: is(tell, results.ResultCallback(results.ListPage(Found)))
			--: returns(results.ResultCallback(results.ListPage(Found)))
			return function(part)
				--: is(part, results.Result(results.ListPage(Found)))
				if part.discriminator ~= "done" then return tell(part) end
				local more = part.value.list_more
				tell(results.list_page_result(from_there(below, part.value.items, is_seen), more and function(told_more) return more(hear(told_more)) end or nil, part.value.losses))
			end
		end
		return index.find_below(below, conditions, hear(told))
	end
	local function list_with(below, whats, told)
		--: is(below, String); is(whats, List(String)); is(told, results.ResultCallback(List(Found)))
		--: returns(Running)
		local any = {} --: is(any, List(property.Condition))
		for i, what in ipairs(whats) do any[i] = { discriminator = "is so", name = name_of(what), is_true = true } end
		return results.list_all(function(part) return index.find_below(below, { { discriminator = "any of", conditions = any } }, part, true) end, told)
	end

	local function find_names(below, words, most, told)
		--: is(below, String); is(words, List(String)); is(most, Number); is(told, results.ResultCallback(finding_indexed.Keys))
		--: returns(Running)
		local any = {} --: is(any, List(property.Condition))
		for i, word in ipairs(words) do any[i] = { discriminator = "text has", name = property.names.title, text = word } end
		local wanted = { { discriminator = "any of", conditions = any } } --: is(wanted, List(property.Condition))
		for _, what in ipairs({ "hidden", "ignored" }) do wanted[#wanted + 1] = { discriminator = "not", condition = { discriminator = "is so", name = name_of(what), is_true = true } } end
		return index.list_keys(below, wanted, most, function(listed)
			if listed.discriminator ~= "done" then return told(listed) end
			local keys = {} --: is(keys, List(String))
			for i, key in ipairs(listed.value.keys) do keys[i] = key:sub(#below + 1) end
			local all = { keys = keys, is_complete = listed.value.is_complete } --: is(all, finding_indexed.Keys)
			told(results.success(all))
		end)
	end
	local function fetch(below, paths, told)
		--: is(below, String); is(paths, List(String)); is(told, results.ResultCallback(List(Found)))
		--: returns(Running)
		local keys = {} --: is(keys, List(String))
		for i, path in ipairs(paths) do keys[i] = below .. path end
		return index.find_by_keys(keys, function(found)
			if found.discriminator ~= "done" then return told(found) end
			local all = {} --: is(all, List(Found))
			for _, key in ipairs(keys) do
				local one = found.value.items_by_key[key]
				local thing = one and one.item
				if thing then all[#all + 1] = thing end
			end
			told(results.success(from_there(below, all, is_seen)))
		end)
	end

	local keeper = { get_state_with_data_losses = index.get_state_with_data_losses, list_pending_keys = index.list_pending_keys, queue = index.queue, refresh = index.refresh, set_indexing_paused = index.set_indexing_paused, close = index.close, get_source_revision = function() return tostring(forgotten) end } --: is(keeper, keeping.IndexMaintainer)
	return { keeper = keeper, get_skip_reasons = noted.about, find_names = find_names, fetch = fetch, find_entries = find, list_unread = function(below, told)
		if not index.state().has_completed_pass then return results.deliver_later(tools, told, results.success(nil)) end
		local steps = results.create_operation_sequence()
		steps.set_current_operation(index.list_left(MOST_UNREAD + 1, function(left)
			if left.discriminator ~= "done" then return told(left) end
			if #left.value > MOST_UNREAD then return told(results.success(nil)) end
			for _, key in ipairs(left.value) do if is_rules(key) then return told(results.success(nil)) end end
			local keys = {} --: is(keys, List(String))
			for _, key in ipairs(left.value) do if key:sub(1, #below) == below then keys[#keys + 1] = key end end
			steps.set_current_operation(index.find_by_keys(keys, function(found)
				if found.discriminator ~= "done" then return told(found) end
				steps.set_current_operation(list_with(below, { "private", "directly" }, function(others)
					if others.discriminator ~= "done" then return told(others) end
					local all = {} --: is(all, List(Found))
					for _, key in ipairs(keys) do
						local one = found.value.items_by_key[key]
						local thing = one and one.item
						if thing then all[#all + 1] = thing end
					end
					for _, one in ipairs(others.value) do all[#all + 1] = one end
					told(results.success(from_there(below, all, is_seen)))
				end))
			end))
		end))
		return steps.operation
	end, list_skipped = function(below, what, told)
		return list_with(below, { what }, function(all)
			if all.discriminator ~= "done" then return told(all) end
			told(results.success(from_there(below, all.value, nil)))
		end)
	end, count = function(told)
		local names = {} --: is(names, List(String))
		for i, what in ipairs(SKIPPED) do names[i] = name_of(what) end
		return index.count(names, function(counted)
			if counted.discriminator ~= "done" then return told(counted) end
			local now = counted.value
			local function so(what)
				--: is(what, String)
				--: returns(Number)
				return now.true_counts_by_name[name_of(what)] or 0
			end
			local counts = { count = now.count, count_unread = now.count_unread, count_failed = now.count_failed, hidden = so("hidden"), ignored = so("ignored"), private = so("private"), binary = so("binary"), encoded = so("encoded"), too_large_count = so("large") } --: is(counts, IndexCounts)
			told(results.success(counts))
		end)
	end, look_up = function(below, paths, names, told)
		local keys = {} --: is(keys, List(String))
		for i, path in ipairs(paths) do keys[i] = below .. path end
		return index.look_up(keys, names, told)
	end, state = index.state, refresh = index.refresh, set_indexing_paused = index.set_indexing_paused, erase_deleted_items = index.erase_deleted_items, delete_index = index.delete_index, close = index.close }, nil
end

--: ToKeep = { dependencies = finding_indexed.EventLoopWithUnixTime, get_folder = left_out.GetFolder, read_text = Function({ String }, { Optional(String), String }), read_properties = Optional(file_finding.ReadProperties) }
function M.create_index_maintainer(o)
	--: is(o, ToKeep)
	--: returns(keeping.CreateIndexMaintainer)
	return function(filed, given, changed)
		--: is(filed, filing.IndexFileClient); is(given, List(String)); is(changed, Function({}, {}))
		local path, followed, bytes, searched = given[1], tonumber(given[3]), tonumber(given[4]), tonumber(given[5])
		if not path or not followed or not bytes or not searched then return nil, "what to index wasn't said" end
		-- Whether its texts may be kept on this computer was decided by whoever asked.
		local place = { is_encrypted = false, is_removable = false, needs_password = false, disk = nil } --: is(place, finding_indexed.StorageProperties)
		local index, why = M.open({ dependencies = o.dependencies, path = path, get_folder = o.get_folder, private = ignoring.parse_comma_separated(given[2] or ""), index_file = filed, storage_properties = place, is_index_allowed = true, log = function(_) end, on_index_state_changed = changed,
			max_watched_folders = followed, read_text = o.read_text, most_bytes = bytes, max_searched_bytes = searched, read_properties = o.read_properties, indexer_private_rules_text = nil })
		if not index then return nil, why end
		return index.keeper, nil
	end
end

--: ToFind = { event_loop = results.EventLoop, index = Index, path_prefix = String, walk = finding.SearchableSource(Found), read_text = file_finding.ReadText, read_properties = Optional(file_finding.ReadProperties) }
function M.findable(o)
	--: is(o, ToFind)
	--: returns(finding.SearchableSource(Found))
	return { find_items = function(conditions, told)
		--: is(conditions, List(property.Condition))
		local steps, taken = results.create_operation_sequence(), {} --: is(taken, Set(String))
		-- As they come, but each only once: a file can be in both.
		local function once(tell, next_)
			--: is(tell, results.ResultCallback(results.ListPage(Found))); is(next_, Optional(Function({ results.ResultCallback(results.ListPage(Found)) }, {})))
			--: returns(results.ResultCallback(results.ListPage(Found)))
			return function(part)
				--: is(part, results.Result(results.ListPage(Found)))
				if part.discriminator ~= "done" then return tell(part) end
				local out, more = {}, part.value.list_more --: is(out, List(Found))
				for _, one in ipairs(part.value.items) do
					local name = table.concat(one.folder_names, "/") .. "/" .. one.entry.name
					if not taken[name] then out[#out + 1], taken[name] = one, true end
				end
				local go_on = nil --: is(go_on, Optional(Function({ results.ResultCallback(results.ListPage(Found)) }, { Running })))
				if more or next_ then go_on = function(told_more)
					local later = results.create_operation_sequence()
					if more then later.set_current_operation(more(once(told_more, next_))) elseif next_ then next_(told_more) end
					return later.operation
				end end
				tell(results.list_page_result(out, go_on, part.value.losses))
			end
		end
		steps.set_current_operation(o.index.list_unread(o.path_prefix, function(unread)
			if unread.discriminator == "stopped" then return told(unread) end
			local list = unread.discriminator == "done" and unread.value or nil
			if not list then return steps.set_current_operation(o.walk.find_items(conditions, told)) end
			local all = list
			steps.set_current_operation(finding.by_asking(function(tell) return results.deliver_later(o.event_loop, tell, results.list_page_result(all, nil, {})) end, folder_finding.create_property_reader(o.read_text, o.read_properties, conditions)).find_items(conditions, once(told, function(told_more)
				steps.set_current_operation(o.index.find_entries(o.path_prefix, conditions, once(told_more, nil)))
			end)))
		end))
		return steps.operation
	end }
end

return M
