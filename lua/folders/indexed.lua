-- An index of the texts and names in a folder, for searches that find the same as reading all files would (everything.file_search, everything.looking). docs/finding.md, "Indexed folders".
--
--   indexed.open(options) -> Index, or nil and why. options:
--     path; folder_at(path): the folder there; for work that nobody waits for. private: ignoring's Rules: names of files whose texts aren't indexed
--     filed, place, is_wanted, log, changed: as finding.indexed has them. most_followed: how many folders are followed at most
--     read_text(bytes) -> the text, or nil and what it is instead: "binary" or "encoded". most_bytes: larger texts aren't indexed. most_searched: larger ones aren't searched either
--     kept_apart: the text that `private` was typed as, if the index is kept up to date in the process that writes it (finding.keeping), by what `keeper` makes there. Then this one only searches.
--       filed has to be one with `kept`. nil: this one indexes
--   Index:
--     find(below, conditions, told): what the index says, from the folder at `below`: "" or "a/b/". With list_unread, all things that match. Nothing hidden or ignored
--     list_unread(below, told): files whose texts have to be read to know whether they match, as the index doesn't have them: new and changed ones, those that may have passwords or keys, and large ones.
--       nil: there are too many, or the index doesn't know the folder yet, so all have to be read. Ask for this before `find`, as a file can move from here to there
--     find_names(below, words, most, told): finding.indexed's Keys: the paths from `below` of what has one of these words in its name, as the index has it, without a look at the disk. Nothing hidden or ignored
--     fetch(below, paths, told): those of them that are there, in that order
--     look_up(below, paths, names, told): finding.indexed's, of each path from `below`, without a look at the disk. A file's stamp is finding.changes' stamp of it as it was indexed;
--       one that is hidden, ignored or private has more behind it
--     list_skipped(below, what, told): entries that are left out; what: "hidden" or "ignored". about(entry): as left_out's Noted. Both can be true of one
--     count(told): Counts of what isn't searched
--     state, look_again, hold, take_out, give_up, close: finding.indexed's. keeper: finding.keeping's, of one that indexes
--   indexed.keeper({ tools, folder_at, read_text, read_properties }) -> finding.keeping's Make: opens what a `kept_apart` one asks for, in the process that writes the index
--   indexed.findable({ tools, index, below, walk, read_text, read_properties }) -> a finding.Findable(Found) that puts these together. walk: one that reads all files, for as long as the index can't be used
local file_finding = require("files.finding")
local filed_things = require("finding.filed")
local filing = require("finding.filing")
local finding = require("finding.finding")
local finding_indexed = require("finding.indexed")
local folder_finding = require("folders.finding")
local folders = require("folders.folder")
local ignoring = require("files.ignoring")
local keeping = require("finding.keeping")
local left_out = require("folders.left_out")
local property = require("finding.property")
local results = require("results")

local M = {}

--: local Running = results.Running
--: local Found = folder_finding.Found
--: extends(finding_indexed.Tools, folder_finding.Tools)
--: Counts = { count = Number, count_unread = Number, count_failed = Number, hidden = Number, ignored = Number, private = Number, binary = Number, encoded = Number, large = Number }
--: Options = { kept_apart = Optional(String), tools = finding_indexed.Tools, path = String, folder_at = left_out.FolderAt, private = ignoring.Rules, filed = filing.Filed, place = finding_indexed.Place, is_wanted = Boolean, log = Function({ String }, {}), changed = Function({}, {}),
--:     most_followed = Number, read_text = Function({ String }, { Optional(String), String }), most_bytes = Number, most_searched = Number, read_properties = Optional(file_finding.ReadProperties) }
--: Index = { keeper = keeping.Keeper, find_names = Function({ String, List(String), Number, results.Told(finding_indexed.Keys) }, { Running }), fetch = Function({ String, List(String), results.Told(List(Found)) }, { Running }), find = Function({ String, List(property.Condition), results.Told(results.Part(Found)) }, { Running }), list_unread = Function({ String, results.Told(Optional(List(Found))) }, { Running }),
--:     list_skipped = Function({ String, String, results.Told(List(Found)) }, { Running }), about = Function({ folders.Entry }, { String }), count = Function({ results.Told(Counts) }, { Running }), state = Function({}, { finding_indexed.State }),
--:     look_again = Function({ results.Told(results.Nothing) }, { Running }), hold = Function({ Boolean }, {}), take_out = Function({ List(String), results.Told(results.Nothing) }, { Running }), give_up = Function({ results.Told(results.Nothing) }, { Running }), close = Function({}, {}),
--:     look_up = Function({ String, List(String), List(String), results.Told(List(filed_things.Known)) }, { Running }) }

-- With more files to read than this, going through the folder is faster than finding each by its path.
local MOST_UNREAD = 500
-- A property for each reason why a text isn't in the index, so that these can be counted and found. "directly": it's large, and searched without the index.
local SKIPPED = { "hidden", "ignored", "private", "binary", "encoded", "large", "directly" }
local function name_of(what) return "skipped_" .. what end
--: is_function(name_of, { String }, { String })
-- A key that somebody has pasted into a file with another name (RFC 7468).
local KEY = "%-%-%-%-%-BEGIN [A-Z ]*PRIVATE KEY"
-- Changes when the same file would give another text or other properties.
local VERSION = " left out 1"

-- Whether what is left out may be something else if this changes.
local function is_rules(key)
	--: is(key, String)
	local name = key:match("[^/]*$")
	return name == ".gitignore" or name == ".git"
end

function M.open(o)
	--: is(o, Options)
	local tools = o.tools
	local noted = left_out.noted({ tools = tools, folder_at = o.folder_at, path = o.path, private = o.private })
	-- What was found out while reading a file, until it's put into the index.
	local seen = weak_map() --: is(seen, Map(folders.Entry, String))

	local source = folder_finding.source({ tools = tools, folder = noted.folder, read_properties = o.read_properties, about = function(entry)
		local why = noted.about(entry)
		return why ~= "" and " " .. why or ""
	end, most_followed = o.most_followed })
	local ask_for, list_changes, follow = source.ask_for, source.list_changes, source.follow
	source.version = source.version .. VERSION
	source.ask_for = function(steps, one, fail, next_)
		local entry, why = one.entry, noted.about(one.entry)
		if why:find("hidden", 1, true) or why:find("ignored", 1, true) then
			local own = { property.title(entry.name) } --: is(own, List(property.Property))
			for _, what in ipairs({ "hidden", "ignored" }) do if why:find(what, 1, true) then own[#own + 1] = { is = "yes or no", name = name_of(what), is_so = true } end end
			return next_(own, nil)
		end
		return ask_for(steps, one, fail, function(properties, _)
			if entry.is ~= "file" then return next_(properties, nil) end
			local file = entry.file
			local size = file.size_bytes
			local reason = why ~= "" and why or not size and "large" or nil
			if size and size > o.most_searched then reason = reason or "large" elseif size and size > o.most_bytes then reason = reason or "directly" end
			if reason then
				local all = {} --: is(all, List(property.Property))
				for i, each in ipairs(properties) do all[i] = each end
				all[#all + 1] = { is = "yes or no", name = name_of(reason), is_so = true }
				return next_(all, nil)
			end
			return next_(properties, { { name = property.names.text, read = function(told)
				return file.read(function(read)
					if read.is ~= "done" then return told(read) end
					if read.value:find(KEY) then
						seen[entry] = "private"
						return told(results.done(nil))
					end
					local text, other = o.read_text(read.value)
					if not text then seen[entry] = other end
					told(results.done(text))
				end)
			end } })
		end)
	end
	source.said = function(one)
		local what = seen[one.entry]
		seen[one.entry] = nil
		return what and { { is = "yes or no", name = name_of(what), is_so = true } } or {}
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

	local typed = o.kept_apart
	local apart = typed and keeping.there({ tools = tools, filed = o.filed, given = { o.path, typed, ("%d"):format(o.most_followed), ("%d"):format(o.most_bytes), ("%d"):format(o.most_searched) }, changed = o.changed, log = o.log, marked = noted.forget }) or nil
	local own, why = finding_indexed.new({ tools = tools, place = o.place, is_wanted = o.is_wanted, filed = o.filed, source = source, log = o.log, changed = o.changed, apart = apart })
	if not own then
		if apart then apart.close() end
		return nil, why
	end
	local index = own

	local function is_seen(one)
		--: is(one, Found)
		local about = noted.about(one.entry)
		return not about:find("hidden", 1, true) and not about:find("ignored", 1, true)
	end
	--: is_function(is_seen, { Found }, { Boolean })
	-- As they are from the folder at `below`.
	local function from_there(below, list, wanted)
		--: is(below, String); is(list, List(Found)); is(wanted, Optional(Function({ Found }, { Boolean })))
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
	--: is_function(from_there, { String, List(Found), Optional(Function({ Found }, { Boolean })) }, { List(Found) })
	local function find(below, conditions, told)
		--: is(below, String); is(conditions, List(property.Condition)); is(told, results.Told(results.Part(Found)))
		local function hear(tell)
			--: is(tell, results.Told(results.Part(Found)))
			return function(part)
				--: is(part, results.Result(results.Part(Found)))
				if part.is ~= "done" then return tell(part) end
				local more = part.value.list_more
				tell(results.part(from_there(below, part.value.items, is_seen), more and function(told_more) return more(hear(told_more)) end or nil, part.value.losses))
			end
		end
		--: is_function(hear, { results.Told(results.Part(Found)) }, { results.Told(results.Part(Found)) })
		return index.find_below(below, conditions, hear(told))
	end
	--: is_function(find, { String, List(property.Condition), results.Told(results.Part(Found)) }, { Running })
	local function list_with(below, whats, told)
		--: is(below, String); is(whats, List(String)); is(told, results.Told(List(Found)))
		local any = {} --: is(any, List(property.Condition))
		for i, what in ipairs(whats) do any[i] = { is = "is so", name = name_of(what), is_so = true } end
		return results.list_all(function(part) return index.find_below(below, { { is = "any of", conditions = any } }, part, true) end, told)
	end
	--: is_function(list_with, { String, List(String), results.Told(List(Found)) }, { Running })

	local function find_names(below, words, most, told)
		--: is(below, String); is(words, List(String)); is(most, Number); is(told, results.Told(finding_indexed.Keys))
		local any = {} --: is(any, List(property.Condition))
		for i, word in ipairs(words) do any[i] = { is = "text has", name = property.names.title, text = word } end
		local wanted = { { is = "any of", conditions = any } } --: is(wanted, List(property.Condition))
		for _, what in ipairs({ "hidden", "ignored" }) do wanted[#wanted + 1] = { is = "not", condition = { is = "is so", name = name_of(what), is_so = true } } end
		return index.list_keys(below, wanted, most, function(listed)
			if listed.is ~= "done" then return told(listed) end
			local keys = {} --: is(keys, List(String))
			for i, key in ipairs(listed.value.keys) do keys[i] = key:sub(#below + 1) end
			local all = { keys = keys, is_all = listed.value.is_all } --: is(all, finding_indexed.Keys)
			told(results.done(all))
		end)
	end
	--: is_function(find_names, { String, List(String), Number, results.Told(finding_indexed.Keys) }, { Running })
	local function fetch(below, paths, told)
		--: is(below, String); is(paths, List(String)); is(told, results.Told(List(Found)))
		local keys = {} --: is(keys, List(String))
		for i, path in ipairs(paths) do keys[i] = below .. path end
		return index.find_several(keys, function(found)
			if found.is ~= "done" then return told(found) end
			local all = {} --: is(all, List(Found))
			for _, key in ipairs(keys) do
				local one = found.value.there[key]
				local thing = one and one.thing
				if thing then all[#all + 1] = thing end
			end
			told(results.done(from_there(below, all, is_seen)))
		end)
	end
	--: is_function(fetch, { String, List(String), results.Told(List(Found)) }, { Running })

	local keeper = { kept = index.kept, waiting = index.waiting, queue = index.queue, look_again = index.look_again, hold = index.hold, close = index.close, mark = function() return tostring(forgotten) end } --: is(keeper, keeping.Keeper)
	return { keeper = keeper, about = noted.about, find_names = find_names, fetch = fetch, find = find, list_unread = function(below, told)
		if not index.state().is_whole then return results.later(tools, told, results.done(nil)) end
		local steps = results.steps()
		steps.now(index.list_left(MOST_UNREAD + 1, function(left)
			if left.is ~= "done" then return told(left) end
			if #left.value > MOST_UNREAD then return told(results.done(nil)) end
			for _, key in ipairs(left.value) do if is_rules(key) then return told(results.done(nil)) end end
			local keys = {} --: is(keys, List(String))
			for _, key in ipairs(left.value) do if key:sub(1, #below) == below then keys[#keys + 1] = key end end
			steps.now(index.find_several(keys, function(found)
				if found.is ~= "done" then return told(found) end
				steps.now(list_with(below, { "private", "directly" }, function(others)
					if others.is ~= "done" then return told(others) end
					local all = {} --: is(all, List(Found))
					for _, key in ipairs(keys) do
						local one = found.value.there[key]
						local thing = one and one.thing
						if thing then all[#all + 1] = thing end
					end
					for _, one in ipairs(others.value) do all[#all + 1] = one end
					told(results.done(from_there(below, all, is_seen)))
				end))
			end))
		end))
		return steps.running
	end, list_skipped = function(below, what, told)
		return list_with(below, { what }, function(all)
			if all.is ~= "done" then return told(all) end
			told(results.done(from_there(below, all.value, nil)))
		end)
	end, count = function(told)
		local names = {} --: is(names, List(String))
		for i, what in ipairs(SKIPPED) do names[i] = name_of(what) end
		return index.count(names, function(counted)
			if counted.is ~= "done" then return told(counted) end
			local now = counted.value
			local function so(what) return now.so[name_of(what)] or 0 end
			--: is_function(so, { String }, { Number })
			local counts = { count = now.count, count_unread = now.count_unread, count_failed = now.count_failed, hidden = so("hidden"), ignored = so("ignored"), private = so("private"), binary = so("binary"), encoded = so("encoded"), large = so("large") } --: is(counts, Counts)
			told(results.done(counts))
		end)
	end, look_up = function(below, paths, names, told)
		local keys = {} --: is(keys, List(String))
		for i, path in ipairs(paths) do keys[i] = below .. path end
		return index.look_up(keys, names, told)
	end, state = index.state, look_again = index.look_again, hold = index.hold, take_out = index.take_out, give_up = index.give_up, close = index.close }, nil
end
--: is_function(M.open, { Options }, { Optional(Index), Optional(String) })

--: ToKeep = { tools = finding_indexed.Tools, folder_at = left_out.FolderAt, read_text = Function({ String }, { Optional(String), String }), read_properties = Optional(file_finding.ReadProperties) }
function M.keeper(o)
	--: is(o, ToKeep)
	return function(filed, given, changed)
		--: is(filed, filing.Filed); is(given, List(String)); is(changed, Function({}, {}))
		local path, followed, bytes, searched = given[1], tonumber(given[3]), tonumber(given[4]), tonumber(given[5])
		if not path or not followed or not bytes or not searched then return nil, "what to index wasn't said" end
		-- Whether its texts may be kept on this computer was decided by whoever asked.
		local place = { is_encrypted = false, is_removable = false, needs_password = false, disk = nil } --: is(place, finding_indexed.Place)
		local index, why = M.open({ tools = o.tools, path = path, folder_at = o.folder_at, private = ignoring.typed(given[2] or ""), filed = filed, place = place, is_wanted = true, log = function(_) end, changed = changed,
			most_followed = followed, read_text = o.read_text, most_bytes = bytes, most_searched = searched, read_properties = o.read_properties, kept_apart = nil })
		if not index then return nil, why end
		return index.keeper, nil
	end
end
--: is_function(M.keeper, { ToKeep }, { keeping.Make })

--: ToFind = { tools = results.Tools, index = Index, below = String, walk = finding.Findable(Found), read_text = file_finding.ReadText, read_properties = Optional(file_finding.ReadProperties) }
function M.findable(o)
	--: is(o, ToFind)
	return { find = function(conditions, told)
		--: is(conditions, List(property.Condition))
		local steps, taken = results.steps(), {} --: is(taken, Set(String))
		-- As they come, but each only once: a file can be in both.
		local function once(tell, next_)
			--: is(tell, results.Told(results.Part(Found))); is(next_, Optional(Function({ results.Told(results.Part(Found)) }, {})))
			return function(part)
				--: is(part, results.Result(results.Part(Found)))
				if part.is ~= "done" then return tell(part) end
				local out, more = {}, part.value.list_more --: is(out, List(Found))
				for _, one in ipairs(part.value.items) do
					local name = table.concat(one.folder_names, "/") .. "/" .. one.entry.name
					if not taken[name] then out[#out + 1], taken[name] = one, true end
				end
				local go_on = nil --: is(go_on, Optional(Function({ results.Told(results.Part(Found)) }, { Running })))
				if more or next_ then go_on = function(told_more)
					local later = results.steps()
					if more then later.now(more(once(told_more, next_))) elseif next_ then next_(told_more) end
					return later.running
				end end
				tell(results.part(out, go_on, part.value.losses))
			end
		end
		--: is_function(once, { results.Told(results.Part(Found)), Optional(Function({ results.Told(results.Part(Found)) }, {})) }, { results.Told(results.Part(Found)) })
		steps.now(o.index.list_unread(o.below, function(unread)
			if unread.is == "stopped" then return told(unread) end
			local list = unread.is == "done" and unread.value or nil
			if not list then return steps.now(o.walk.find(conditions, told)) end
			local all = list
			steps.now(finding.by_asking(function(tell) return results.later(o.tools, tell, results.part(all, nil, {})) end, folder_finding.asking(o.read_text, o.read_properties, conditions)).find(conditions, once(told, function(told_more)
				steps.now(o.index.find(o.below, conditions, once(told_more, nil)))
			end)))
		end))
		return steps.running
	end }
end
--: is_function(M.findable, { ToFind }, { finding.Findable(Found) })

return M
