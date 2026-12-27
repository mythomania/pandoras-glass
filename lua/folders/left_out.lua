-- What isn't searched in a folder unless somebody asks for it: hidden entries, and those that a .gitignore leaves out.
--
--   left_out.above(folder_at, path, told) -> a Running: told(levels): what the .gitignore of the folders further out say about this one, up to the one that Git has its own files in.
--     folder_at(path): the folder there. Without a repository around it, there are none
--   left_out.inside(folder, from, levels, told) -> a Running: told(levels): with those of the folder itself. from: where it is relative to `path`: "" or "a/b/"
--   left_out.is_hidden(entry). left_out.is_ignored(levels, name, is_folder): name: relative to `path`. It doesn't look at the folders that it's in, which are left out themselves
--
--   left_out.noted({ tools, folder_at, path, private }) -> Noted, for an index, which has to know what is left out but nothing about its content
--     private: ignoring's Rules: names of files that usually have passwords or keys
--     folder: the folder at `path`, in which folders that are left out are empty
--     about(entry) -> "", or why it's left out: any of "hidden", "ignored", "private", after each other. Of an entry that came from `folder`
--     forget(): a .gitignore may be another now
--     rules(from) -> the text of the rules that the folder at `from` has itself, once it was listed; for "" with those of the folders around it. nil: it has none, or wasn't listed
--   left_out.without(tools, folder_at, path) -> the folder at `path` without anything that is hidden or ignored, at any depth; and its Noted's `rules`
local folders = require("folders.folder")
local ignoring = require("files.ignoring")
local results = require("results")

local M = {}

-- The rules of one .gitignore. from: the folder that it's in, relative to the outermost: "" or "a/b/". above: what comes before the path of an entry there, if it's in a folder further out
--: Level = { rules = ignoring.Rules, from = String, above = String, text = String }
--: FolderAt = Function({ String }, { folders.Folder })
--: Levels = Function({ List(Level) }, {})
--: Rules = Function({ String }, { Optional(String) })
--: Noted = { rules = Rules, folder = folders.Folder, about = Function({ folders.Entry }, { String }), forget = Function({}, {}) }
--: ToNote = { tools = results.Tools, folder_at = FolderAt, path = String, private = ignoring.Rules }

-- A longer .gitignore isn't one.
local MOST_RULES = 2 ^ 20

local function rules_in(steps, folder, name, told)
	--: is(steps, results.Steps); is(folder, folders.Folder); is(name, String); is(told, Function({ Optional(ignoring.Rules), String }, {}))
	steps.now(folder.find_one(name, function(found)
		local entry = found.is == "done" and found.value or nil
		if not entry or entry.is ~= "file" or (entry.file.size_bytes or 0) > MOST_RULES then return told(nil, "") end
		steps.now(entry.file.read(function(read)
			if read.is ~= "done" then return told(nil, "") end
			told(ignoring.parse(read.value), read.value)
		end))
	end))
end
--: is_function(rules_in, { results.Steps, folders.Folder, String, Function({ Optional(ignoring.Rules), String }, {}) }, {})

function M.above(folder_at, path, told)
	--: is(folder_at, FolderAt); is(path, String); is(told, Levels)
	local steps, levels = results.steps(), {} --: is(levels, List(Level))
	local function look(at, above)
		--: is(at, String); is(above, String)
		local folder = folder_at(at == "" and "/" or at)
		steps.now(folder.find_one(".git", function(found)
			local is_top = found.is == "done" and found.value ~= nil
			local function up()
				if is_top then
					return rules_in(steps, folder_at(at .. "/.git/info"), "exclude", function(rules, text)
						if rules then table.insert(levels, 1, { rules = rules, from = "", above = above, text = text }) end
						told(levels)
					end)
				end
				if at == "" then return told({}) end
				look(at:match("^(.*)/[^/]*$") or "", (at:match("[^/]*$") or "") .. "/" .. above)
			end
			if above == "" then return up() end
			rules_in(steps, folder, ".gitignore", function(rules, text)
				if rules then table.insert(levels, 1, { rules = rules, from = "", above = above, text = text }) end
				up()
			end)
		end))
	end
	--: is_function(look, { String, String }, {})
	look(path == "/" and "" or path, "")
	return steps.running
end
--: is_function(M.above, { FolderAt, String, Levels }, { results.Running })

function M.inside(folder, from, levels, told)
	--: is(folder, folders.Folder); is(from, String); is(levels, List(Level)); is(told, Levels)
	local steps = results.steps()
	rules_in(steps, folder, ".gitignore", function(rules, text)
		if not rules then return told(levels) end
		local now = {} --: is(now, List(Level))
		for i, one in ipairs(levels) do now[i] = one end
		now[#now + 1] = { rules = rules, from = from, above = "", text = text }
		told(now)
	end)
	return steps.running
end
--: is_function(M.inside, { folders.Folder, String, List(Level), Levels }, { results.Running })

function M.is_hidden(entry)
	--: is(entry, folders.Entry)
	return entry.name:sub(1, 1) == "." or entry.is_hidden == true
end
--: is_function(M.is_hidden, { folders.Entry }, { Boolean })

function M.is_ignored(levels, name, is_folder)
	--: is(levels, List(Level)); is(name, String); is(is_folder, Boolean)
	for i = #levels, 1, -1 do
		local level = levels[i]
		local says = level and ignoring.says(level.rules, level.above .. name:sub(#level.from + 1), is_folder)
		if says ~= nil then return says end
	end
	return false
end
--: is_function(M.is_ignored, { List(Level), String, Boolean }, { Boolean })

--: Told = results.Told(results.Part(folders.Entry))

function M.noted(o)
	--: is(o, ToNote)
	local reasons = weak_map() --: is(reasons, Map(folders.Entry, String))
	-- By folder, as `from`. Asking for the entry at a path goes through all folders on it.
	local known = {} --: is(known, Map(String, List(Level)))
	local none = { list = function(told) return results.later(o.tools, told, results.part({}, nil, {})) end, find_one = function(_, told) return results.later(o.tools, told, results.done(nil)) end } --: is(none, folders.Folder)
	local wrapped = nil --: is(wrapped, Optional(Function({ folders.Folder, String, List(Level) }, { folders.Folder })))

	local function entry_of(one, from, levels)
		--: is(one, folders.Entry); is(from, String); is(levels, List(Level))
		local name, is_folder, reason, again = from .. one.name, one.is == "folder", "", wrapped
		if M.is_hidden(one) then reason = "hidden" end
		if M.is_ignored(levels, name, is_folder) then reason = reason .. "ignored" end
		if reason == "" and not is_folder and ignoring.says(o.private, name, false) then reason = "private" end
		local out = one
		if one.is == "folder" and again then
			out = folders.subfolder(one.name, reason ~= "" and none or again(one, name .. "/", levels), { is_hidden = one.is_hidden, changed_at_unix_seconds = one.changed_at_unix_seconds, told_by = one.told_by, is_same_as = one.is_same_as, is_same_place = one.is_same_place })
		else out = one end
		if reason ~= "" then reasons[out] = reason end
		return out
	end
	--: is_function(entry_of, { folders.Entry, String, List(Level) }, { folders.Entry })
	wrapped = function(folder, from, levels)
		local function with_levels(steps, next_)
			--: is(steps, results.Steps); is(next_, Levels)
			local now = known[from]
			if now then return next_(now) end
			local function inside(outer)
				--: is(outer, List(Level))
				steps.now(M.inside(folder, from, outer, function(all)
					known[from] = all
					next_(all)
				end))
			end
			--: is(inside, Levels)
			if from == "" then steps.now(M.above(o.folder_at, o.path, inside)) else inside(levels) end
		end
		--: is_function(with_levels, { results.Steps, Levels }, {})
		local function hear(told, now)
			--: is(told, Told); is(now, List(Level))
			return function(listed)
				--: is(listed, results.Result(results.Part(folders.Entry)))
				if listed.is ~= "done" then return told(listed) end
				local out, more = {}, listed.value.list_more --: is(out, List(folders.Entry))
				for i, one in ipairs(listed.value.items) do out[i] = entry_of(one, from, now) end
				local list_more = nil --: is(list_more, Optional(Function({ Told }, { results.Running })))
				if more then list_more = function(told_more) return more(hear(told_more, now)) end end
				told(results.part(out, list_more, listed.value.losses))
			end
		end
		--: is_function(hear, { Told, List(Level) }, { Told })
		return { follow_changes = folder.follow_changes, list = function(told)
			local steps = results.steps()
			with_levels(steps, function(now) steps.now(folder.list(hear(told, now))) end)
			return steps.running
		end, find_one = function(name, told)
			local steps = results.steps()
			with_levels(steps, function(now)
				steps.now(folder.find_one(name, function(found)
					if found.is ~= "done" then return told(found) end
					local one = found.value
					told(results.done(one and entry_of(one, from, now)))
				end))
			end)
			return steps.running
		end }
	end
	return { folder = wrapped(o.folder_at(o.path), "", {}), about = function(entry) return reasons[entry] or "" end, forget = function() known = {} end, rules = function(from)
		--: is(from, String)
		local own = {} --: is(own, List(String))
		for _, level in ipairs(known[from] or {}) do if from == "" or level.from == from and level.above == "" then own[#own + 1] = level.text end end
		if not known[from] or from ~= "" and #own == 0 then return nil end
		return table.concat(own, "\0")
	end }
end
--: is_function(M.noted, { ToNote }, { Noted })

function M.without(tools, folder_at, path)
	--: is(tools, results.Tools); is(folder_at, FolderAt); is(path, String)
	local own = M.noted({ tools = tools, folder_at = folder_at, path = path, private = {} })
	local wrapped = nil --: is(wrapped, Optional(Function({ folders.Folder }, { folders.Folder })))
	local function hear(told)
		--: is(told, Told)
		return function(listed)
			--: is(listed, results.Result(results.Part(folders.Entry)))
			if listed.is ~= "done" then return told(listed) end
			local out, more, again = {}, listed.value.list_more, wrapped --: is(out, List(folders.Entry))
			for _, one in ipairs(listed.value.items) do
				if own.about(one) ~= "" then continue end
				if one.is == "folder" and again then out[#out + 1] = folders.subfolder(one.name, again(one), { changed_at_unix_seconds = one.changed_at_unix_seconds, told_by = one.told_by, is_same_as = one.is_same_as, is_same_place = one.is_same_place }) else out[#out + 1] = one end
			end
			told(results.part(out, more and function(told_more) return more(hear(told_more)) end or nil, listed.value.losses))
		end
	end
	--: is_function(hear, { Told }, { Told })
	wrapped = function(folder) return { list = function(told) return folder.list(hear(told)) end, find_one = folder.find_one } end
	return wrapped(own.folder), own.rules
end
--: is_function(M.without, { results.Tools, FolderAt, String }, { folders.Folder, Rules })

return M
