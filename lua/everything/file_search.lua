-- Searches the texts of the files in a folder for what is to be replaced, with the search that everything has (docs/finding.md). What isn't searched is counted, so that it can be shown.
--
--   file_search.new({ tools, folder, most_bytes }) -> search(path, wanted, changed, add, ended) -> a Running. folder(path): the folder there. most_bytes: larger files aren't searched
--     wanted: matching: text.matching's. include, exclude: which files, as ignoring.typed takes it; include: "" for all. has_hidden: also hidden files and folders. has_ignored: also what a .gitignore leaves out
--     changed: texts with unsaved changes, by path, which are searched instead of their files
--     add(found): more files with matches. ended(skipped, has_more): all have been searched, or there are more than MOST matches
--     Skipped: how many weren't searched, by why. A folder counts as one
local files = require("files.file")
local file_finding = require("files.finding")
local folder_finding = require("folders.finding")
local folders = require("folders.folder")
local ignoring = require("files.ignoring")
local json = require("web.json")
local matching = require("text.matching")
local pattern = require("text.pattern")
local read_ahead = require("files.read_ahead")
local results = require("results")
local text_files = require("everything.text_files")

local M = {}

--: Skipped = { hidden = Number, ignored = Number, excluded = Number, binary = Number, encoded = Number, large = Number, unreadable = Number }
--: Wanted = { matching = matching.Matching, include = String, exclude = String, has_hidden = Boolean, has_ignored = Boolean }
--: Found = { path = String, name = String, content = String, matches = List(pattern.Match) }
--: Options = { tools = results.Tools, folder = Function({ String }, { folders.Folder }), most_bytes = Number }
--: Search = Function({ String, Wanted, Map(String, String), Function({ List(Found) }, {}), Function({ Skipped, Boolean }, {}) }, { results.Running })
-- Those of one .gitignore. from: the folder that it's in, relative to the one that is searched: "" or "a/b/". above: what comes before the path of an entry there, if it's in a folder further out
--: Level = { rules = ignoring.Rules, from = String, above = String }

-- MOST: matches in all. MOST_HELD: how much text of files with matches is kept, in bytes. MOST_RULES: a longer .gitignore isn't one.
-- BEGINS: how much of a file is read to see whether it's a text; one of up to SMALL is read at once. Of one over LARGE, PART after PART is looked at first, so that only one with a match is in memory as a whole.
local MOST, MOST_HELD, MOST_RULES, BEGINS, SMALL, LARGE, PART = 5000, 256 * 2 ^ 20, 2 ^ 20, 4096, 2 ^ 17, 4 * 2 ^ 20, 2 ^ 20
M.MOST = MOST

--: Told = results.Told(results.Part(folders.Entry))

function M.new(o)
	--: is(o, Options)
	return function(path, wanted, changed, add, ended)
		--: is(path, String); is(wanted, Wanted); is(changed, Map(String, String)); is(add, Function({ List(Found) }, {})); is(ended, Function({ Skipped, Boolean }, {}))
		local steps, count = results.steps(), 0
		local skipped = { hidden = 0, ignored = 0, excluded = 0, binary = 0, encoded = 0, large = 0, unreadable = 0 } --: is(skipped, Skipped)
		local include, exclude, root = ignoring.typed(wanted.include), ignoring.typed(wanted.exclude), path == "/" and "" or path

		-- Which files ----------------------------------------------------------------------------------------------

		local function is_wanted(entry, name, levels)
			--: is(entry, folders.Entry); is(name, String); is(levels, List(Level))
			local is_folder = entry.is == "folder"
			if not is_folder and entry.is ~= "file" then return false end
			if ignoring.says(exclude, name, is_folder) then
				skipped.excluded = skipped.excluded + 1
				return false
			end
			if not wanted.has_hidden and (entry.name:sub(1, 1) == "." or entry.is_hidden) then
				skipped.hidden = skipped.hidden + 1
				return false
			end
			for i = #levels, 1, -1 do
				local level = levels[i]
				local says = level and ignoring.says(level.rules, level.above .. name:sub(#level.from + 1), is_folder)
				if says then
					skipped.ignored = skipped.ignored + 1
					return false
				elseif says == false then break end
			end
			return is_folder or #include == 0 or ignoring.is_in(include, name, false)
		end
		--: is_function(is_wanted, { folders.Entry, String, List(Level) }, { Boolean })

		-- The rules of a folder, or nil.
		local function rules_in(folder, name, told)
			--: is(folder, folders.Folder); is(name, String); is(told, Function({ Optional(ignoring.Rules) }, {}))
			return folder.find_one(name, function(found)
				local entry = found.is == "done" and found.value or nil
				if not entry or entry.is ~= "file" or (entry.file.size_bytes or 0) > MOST_RULES then return told(nil) end
				steps.now(entry.file.read(function(read) told(read.is == "done" and ignoring.parse(read.value) or nil) end))
			end)
		end
		--: is_function(rules_in, { folders.Folder, String, Function({ Optional(ignoring.Rules) }, {}) }, { results.Running })

		-- The same folder with only what is wanted.
		local without = nil --: is(without, Optional(Function({ folders.Folder, String, List(Level) }, { folders.Folder })))
		without = function(folder, from, levels)
			local function hear(told, now)
				--: is(told, Told); is(now, List(Level))
				return function(listed)
					--: is(listed, results.Result(results.Part(folders.Entry)))
					if listed.is ~= "done" then return told(listed) end
					local out, more, again = {}, listed.value.list_more, without --: is(out, List(folders.Entry))
					local items, all, read = {}, {}, nil --: is(items, List(folders.Entry)); is(all, List(files.File)); is(read, Optional(Function({ Number, results.Told(results.Content(String)) }, { results.Running })))
					for _, one in ipairs(listed.value.items) do if is_wanted(one, from .. one.name, now) then items[#items + 1] = one end end
					-- As folders.finding goes through them.
					table.sort(items, function(a, b) return a.name < b.name end)
					for _, one in ipairs(items) do
						local name = from .. one.name
						if one.is == "folder" and again then
							out[#out + 1] = folders.subfolder(one.name, again(one, name .. "/", now), { told_by = one.told_by, is_same_as = one.is_same_as, is_same_place = one.is_same_place })
						elseif one.is == "file" then
							-- Without list_properties, as no condition here is about any, and asking for them takes as long as reading a small file.
							local file, i = one.file, #all + 1
							all[i] = file
							local only_read = { is_same_as = file.is_same_as, size_bytes = file.size_bytes, loses_if_changed = file.loses_if_changed, read = function(told_read) return read and read(i, told_read) or file.read(told_read) end, read_part = file.read_part } --: is(only_read, files.File)
							out[#out + 1] = { is = "file", told_by = one.told_by, name = one.name, file = only_read, is_same_place = one.is_same_place }
						else continue end
					end
					read = read_ahead.of(all)
					local list_more = nil --: is(list_more, Optional(Function({ Told }, { results.Running })))
					if more then list_more = function(told_more) return more(hear(told_more, now)) end end
					told(results.part(out, list_more, listed.value.losses))
				end
			end
			--: is_function(hear, { Told, List(Level) }, { Told })
			return { find_one = folder.find_one, list = function(told)
				if wanted.has_ignored then return folder.list(hear(told, levels)) end
				local own = results.steps()
				own.now(rules_in(folder, ".gitignore", function(rules)
					local now = levels
					if rules then
						now = {}
						for i, one in ipairs(levels) do now[i] = one end
						now[#now + 1] = { rules = rules, from = from, above = "" }
					end
					own.now(folder.list(hear(told, now)))
				end))
				return own.running
			end }
		end

		-- The rules of the folders further out, up to the one that Git has its own files in.
		local function rules_above(told)
			--: is(told, Function({ List(Level) }, {}))
			local levels = {} --: is(levels, List(Level))
			local function look(at, above)
				--: is(at, String); is(above, String)
				local folder = o.folder(at == "" and "/" or at)
				steps.now(folder.find_one(".git", function(found)
					local is_top = found.is == "done" and found.value ~= nil
					local function up()
						if is_top then
							steps.now(rules_in(o.folder(at .. "/.git/info"), "exclude", function(rules)
								if rules then table.insert(levels, 1, { rules = rules, from = "", above = above }) end
								told(levels)
							end))
							return
						end
						-- Without one, no .gitignore further out is about this folder.
						if at == "" then return told({}) end
						look(at:match("^(.*)/[^/]*$") or "", (at:match("[^/]*$") or "") .. "/" .. above)
					end
					if above == "" then return up() end
					steps.now(rules_in(folder, ".gitignore", function(rules)
						if rules then table.insert(levels, 1, { rules = rules, from = "", above = above }) end
						up()
					end))
				end))
			end
			--: is_function(look, { String, String }, {})
			look(root, "")
		end
		--: is_function(rules_above, { Function({ List(Level) }, {}) }, {})

		-- What is in them ------------------------------------------------------------------------------------------

		-- What was read to look for the text is kept until its file is told.
		local known = weak_map() --: is(known, Map(files.File, Found))
		local function found_in(content, told)
			--: is(content, String); is(told, Function({ Found, Boolean }, {}))
			local step, is_stopped = wanted.matching.begin(content, math.max(0, MOST - count)), false
			local function go_on()
				if is_stopped then return end
				local all, is_cut = step()
				if all then return told({ path = "", name = "", content = content, matches = all }, is_cut) end
				o.tools.wake(go_on, 0)
			end
			go_on()
			return { stop = function() is_stopped = true end }
		end
		--: is_function(found_in, { String, Function({ Found, Boolean }, {}) }, { results.Running })
		local has_more, held = false, 0
		-- Counts one that can't be searched, by its first bytes.
		local function not_text(begins)
			--: is(begins, String)
			-- Guessing an encoding takes 20 ms, and two zero bytes in a row are hardly ever in a text in UTF-16.
			if not begins:find("%z%z") and text_files.recognized(begins, nil, BEGINS) then skipped.encoded = skipped.encoded + 1 else skipped.binary = skipped.binary + 1 end
		end
		local function read_text(file, _, told)
			--: is(file, files.File); is(told, results.Told(Optional(results.Content(String))))
			local size = file.size_bytes
			if not size or size > o.most_bytes or size > LARGE and held + size > MOST_HELD then
				skipped.large = skipped.large + 1
				return results.later(o.tools, told, results.done(nil))
			end
			local own = results.steps()
			local function not_read(why)
				--: is(why, results.Trouble)
				if why.is == "stopped" then return told(why) end
				skipped.unreadable = skipped.unreadable + 1
				told(results.done(nil))
			end
			local function read_all()
				own.now(file.read(function(read)
					if read.is ~= "done" then return not_read(read) end
					if not text_files.is_text(read.value) then
						not_text(read.value:sub(1, BEGINS))
						return told(results.done(nil))
					end
					local content = text_files.read(read.value)
					own.now(found_in(content, function(one, is_cut)
						has_more = has_more or is_cut
						if #one.matches == 0 then return told(results.done(nil)) end
						count, known[file], held = count + #one.matches, one, held + #content
						told(results.done(content))
					end))
				end))
			end
			local function look(at, tail)
				--: is(at, Number); is(tail, String)
				if at >= size then return told(results.done(nil)) end
				own.now(file.read_part({ from_byte = at, count_bytes = PART }, function(part)
					if part.is ~= "done" then return not_read(part) end
					if part.value == "" then return told(results.done(nil)) end
					local text = tail .. part.value
					if wanted.matching.may_have(text) then return read_all() end
					look(at + #part.value, wanted.matching.overlap > 0 and text:sub(-wanted.matching.overlap) or "")
				end))
			end
			--: is_function(look, { Number, String }, {})
			if size <= SMALL then read_all() else
				own.now(file.read_part({ from_byte = 0, count_bytes = BEGINS }, function(begun)
					if begun.is ~= "done" then return not_read(begun) end
					if text_files.is_text(text_files.whole_letters(begun.value, BEGINS)) then
						if size > LARGE then return look(0, "") end
						return read_all()
					end
					not_text(begun.value)
					told(results.done(nil))
				end))
			end
			return own.running
		end
		--: is(read_text, file_finding.ReadText)

		-- Texts with unsaved changes come first, also those of files that aren't there any more.
		local is_changed = {} --: is(is_changed, Set(String))
		local function add_changed(levels, told)
			--: is(levels, List(Level)); is(told, Function({}, {}))
			local paths, names, out = {}, {}, {} --: is(paths, List(String)); is(names, List(String)); is(out, List(Found))
			for one in pairs(changed) do if one:sub(1, #root + 1) == root .. "/" then paths[#paths + 1] = one end end
			table.sort(paths)
			for _, one in ipairs(paths) do
				is_changed[one] = true
				local name, is_out = one:sub(#root + 2), false
				for at in (name .. "/"):gmatch("()/") do
					local part, is_last = name:sub(1, at - 1), at > #name
					local is_hidden = part:find("^%.[^/]*$") ~= nil or part:find("/%.[^/]*$") ~= nil
					for _, level in ipairs(levels) do is_out = is_out or ignoring.says(level.rules, level.above .. part, not is_last) == true end
					is_out = is_out or ignoring.says(exclude, part, not is_last) == true or not wanted.has_hidden and is_hidden
				end
				if is_out or #include > 0 and not ignoring.is_in(include, name, false) then continue end
				names[#names + 1] = name
			end
			local function next_(i)
				--: is(i, Number)
				local name = names[i]
				if not name then
					if #out > 0 then add(out) end
					return told()
				end
				steps.now(found_in(changed[root .. "/" .. name] or "", function(own, is_cut)
					has_more = has_more or is_cut
					count = count + #own.matches
					own.path, own.name = root .. "/" .. name, name
					if #own.matches > 0 then out[#out + 1] = own end
					next_(i + 1)
				end))
			end
			--: is_function(next_, { Number }, {})
			next_(1)
		end
		--: is_function(add_changed, { List(Level), Function({}, {}) }, {})

		local function begin(levels)
			--: is(levels, List(Level))
			local again = without
			if not again then return end
			local findable = folder_finding.findable(o.tools, again(o.folder(path), "", levels), read_text)
			local conditions = wanted.matching.conditions
			local waiting, out = {}, {} --: is(waiting, List(folder_finding.Found)); is(out, List(Found))
			local next_part = nil --: is(next_part, Optional(Function({}, {})))
			local function finish()
				if #out > 0 then add(out) end
				out = {}
				if has_more or count >= MOST or not next_part then return ended(skipped, has_more or next_part ~= nil) end
				next_part()
			end
			local function take(i)
				--: is(i, Number)
				local one = waiting[i]
				if not one then return finish() end
				local entry = one.entry
				local name = table.concat(one.folder_names, "/") .. (#one.folder_names > 0 and "/" or "") .. entry.name
				if entry.is ~= "file" or is_changed[root .. "/" .. name] then return take(i + 1) end
				local file = entry.file
				local function told(_)
					--: is(_, results.Result(Optional(results.Content(String))))
					local own = known[file]
					if own then
						known[file] = nil
						own.path, own.name = root .. "/" .. name, name
						out[#out + 1] = own
					end
					take(i + 1)
				end
				-- The index, or the name of the file, said that it's one.
				--: is(told, results.Told(Optional(results.Content(String))))
				if known[file] or count >= MOST then return told(results.done(nil)) end
				steps.now(read_text(file, nil, told))
			end
			--: is_function(take, { Number }, {})
			local function heard(listed)
				--: is(listed, results.Result(results.Part(folder_finding.Found)))
				if listed.is == "stopped" then return end
				if listed.is ~= "done" then
					skipped.unreadable = skipped.unreadable + 1
					return ended(skipped, false)
				end
				skipped.unreadable = skipped.unreadable + #listed.value.losses
				local more = listed.value.list_more
				waiting, next_part = listed.value.items, more and function() steps.now(more(heard)) end or nil
				take(1)
			end
			--: is(heard, results.Told(results.Part(folder_finding.Found)))
			add_changed(levels, function() steps.now(findable.find(conditions, heard)) end)
		end
		--: is_function(begin, { List(Level) }, {})
		if wanted.has_ignored then begin({}) else rules_above(begin) end
		return steps.running
	end
end
--: is_function(M.new, { Options }, { Search })

return M
