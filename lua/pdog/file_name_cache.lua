-- The names of what is in the folders that are searched and have no index (pdog.indexed_folders): listed once, kept in memory, and kept current, so that a search by name
-- costs what it finds and one pass over the names, not a listing of every folder. The names themselves take about twice their own length, some megabytes for 100,000;
-- a listing makes many times that as garbage. What the process holds afterwards is the most that Lua held at once while it listed, which the system doesn't get back: with LuaJIT's usual pace,
-- which lets the heap double before it collects, the app was 105 MB larger after the first search in 100,000 files, of which 10 MB were in use. So whoever has the collector says so with
-- `listing`, and collects sooner meanwhile: 45 MB larger then, for a quarter more processor time while it lists.
--
--   known_names.new({ tools, listing, titled }) -> KnownNames. titled(path) (optional): a Titled, if what is in the folder at that path is called something else than its file's name; nil: it isn't.
--     Titled: paths are from that folder. of(path) -> what it's called, where the name says that; nil: as its name. reads(path): whether its content says it; then read(path, content) -> what it's called, or
--       nil. Such files are read once, and again when they changed, which shows at once if the folder's time changed with it and after READ_S if not: at most MOST_READ bytes each
--     listing(so) (optional): the names of a folder are being listed for the first time from now on, or no more
--     of(path, folder, rules) -> a Known for the folder at that path, or nil if its names aren't kept. folder: it, as the search sees it: without what is hidden or ignored. The first
--       call for a path begins listing; every later one looks for changes, if the last look is CHECK_MS ago. rules: folders.ignore_rules's, of that folder; nil: nothing is ignored in it
--   Known:
--     is_whole(): all of it was listed once. whole(told) -> a Running: told(so) once the listing that runs has ended: whether it's whole now. Not whole: whoever searches lists the folder itself
--     find(folded, with_titles) -> Hits: all whose folded name has one of these folded words; with_titles: or what it's called (Titled). folder_names: the folders that lead to it, outermost first.
--       title: what it's called, if that isn't its name
--   is_titled(path): whether `titled` gives one for it
--
-- What changed is found by the folders' own change times, so whoever wraps a folder has to pass on its changed_at_unix_seconds; without it, everything is listed again at each look: a folder that has no folders in it and wasn't changed since it was listed isn't listed again. So a look costs a listing
-- for each folder that has folders in it, for each that changed, and for each that has a .gitignore: where that says something else than before, everything in the folder is listed again.
-- A name can be behind by CHECK_MS and the time such a look takes; whoever opens what is gone is told so there.
-- At most MOST folders are kept, those asked for last, and none with more than MOST_THINGS in it. 900,000 names made the app 150 MB larger. A folder with more is read from
-- the disk for each text that somebody stops typing at, which took 10 s of processor time with 300,000 files.
local files = require("files.file")
local folders = require("folders.folder")
local left_out = require("folders.ignore_rules")
local results = require("results")
local texts = require("unicode.text_operations")

local M = {}

--: Hit = { name = String, is_folder = Boolean, folder_names = List(String), title = Optional(String) }
--: Known = { whole = Function({ Function({ Boolean }, {}) }, { results.Operation }), is_whole = Function({}, { Boolean }), find = Function({ List(String), Optional(Boolean) }, { List(Hit) }) }
local Titled = {} --: is_interface(Titled)
function Titled.of(file_path)
	--: is(file_path, String)
	--: returns(Optional(String))
end
function Titled.reads(file_path)
	--: is(file_path, String)
	--: returns(Boolean)
end
function Titled.read(file_path, file_content)
	--: is(file_path, String); is(file_content, String)
	--: returns(Optional(String))
end
--: local Rules = left_out.GetIgnoreRulesText
--: KnownNames = { of = Function({ String, folders.Folder, Optional(Rules) }, { Optional(Known) }), is_titled = Function({ String }, { Boolean }) }
-- One folder. names: of what is in it. is_folder: which of them are folders. folded: those names folded, a line each, behind a first line end. starts: where each line begins in it.
-- listed_at, changed_at: when it was listed, and when it says it was changed, in unix seconds; nil: unknown. has_folders: whether a folder is in it. rules: what its own .gitignore said then
-- titles: what those are called that aren't called as their name, by their place in `names`. titles_folded, title_starts: as folded and starts, with an empty line for the others.
-- versions: of the files whose content said what they're called, or that it says nothing, as they were then
--: Listed = { folder_names = List(String), names = List(String), is_folder = Set(Number), folded = String, starts = List(Number), listed_at = Number, changed_at = Optional(Number), has_folders = Boolean, rules = Optional(String),
--:     titles = Map(Number, String), titles_folded = Optional(String), title_starts = List(Number), versions = Map(Number, String), has_read = Boolean }
-- by_path: the folders in it, by their path from it, "" for itself. count: of all names. used: when it was last asked for, as a number that grows
--: Root = { by_path = Map(String, Listed), count = Number, is_whole = Boolean, is_looking = Boolean, looked_ms = Number, used = Number, running = Optional(results.Operation), waiting = List(Function({ Boolean }, {})) }
--: Tools = { now_ms = Function({}, { Number }), now_unix_seconds = Function({}, { Number }), schedule = Function({ Function({}, {}), Optional(Number) }, {}) }
--: is_data_type(Tools)
--: extends(Tools, results.EventLoop)
--: Options = { tools = Tools, listing = Optional(Function({ Boolean }, {})), titled = Optional(Function({ String }, { Optional(Titled) })) }
--: is_data_type(Options)
--: ToRead = { at = Number, path = String, file = files.File }
--: Counted = { count = Number }

local MOST, MOST_THINGS, CHECK_MS = 8, 1000000, 2000
-- A change in the second in which a folder was listed, or just before, may not show in its time.
local NEAR_S = 2
local MOST_READ = 2 ^ 20
-- A file that is written in place doesn't change its folder's time, so a folder with files that were read is listed again after so long (s), to see which of them changed.
local READ_S = 30
-- How long the names of one folder are worked on before other things have their turn (ms).
local SLICE_MS = 4

function M.new(o)
	--: is(o, Options)
	--: returns(KnownNames)
	local tools, roots, too_large, clock, looking = o.tools, {}, {}, 0, 0
	--: is(roots, Map(String, Root)); is(too_large, Set(String))

	-- Lists what has to be listed again, into `new`, and tells whether all of it could be: false if it's too much or can't be read.
	local function look(root, path, folder_names, list, changed_at, new, steps, counted, rules, is_forced, titled, next_)
		--: is(rules, Optional(Rules)); is(is_forced, Boolean); is(titled, Optional(Titled))
		--: is(root, Root); is(path, String); is(folder_names, List(String)); is(list, Function({ results.ResultCallback(results.ListPage(folders.Entry)) }, { results.Operation })); is(changed_at, Optional(Number))
		--: is(new, Map(String, Listed)); is(steps, results.OperationSequence); is(counted, Counted); is(next_, Function({ Boolean }, {}))
		--: returns()
		local was = root.by_path[path]
		if was and not is_forced and not was.rules and not was.has_folders and (not was.has_read or tools.now_unix_seconds() - was.listed_at < READ_S) and changed_at and was.changed_at == changed_at and changed_at < was.listed_at - NEAR_S then
			new[path], counted.count = was, counted.count + #was.names
			return next_(true)
		end
		local listed_at = tools.now_unix_seconds()
		steps.set_current_operation(results.list_all_ignoring_data_losses(list, function(all)
			--: is(all, results.Result(List(folders.Entry)))
			if all.discriminator ~= "done" then return next_(all.discriminator == "failed" and path ~= "") end
			local entries = all.value
			local names, is_folder, lines, starts, at, inner = {}, {}, { "" }, {}, 2, {}
			--: is(names, List(String)); is(is_folder, Set(Number)); is(lines, List(String)); is(starts, List(Number)); is(inner, List(folders.Subfolder))
			local titles, versions, to_read, was_at, before = {}, {}, {}, {}, path == "" and "" or path .. "/"
			--: is(titles, Map(Number, String)); is(versions, Map(Number, String)); is(to_read, List(ToRead)); is(was_at, Map(String, Number))
			if was and titled then for i, name in ipairs(was.names) do was_at[name] = i end end
			local read_next
			-- A folder can have any number of names, and nothing else runs in the meantime: SLICE_MS at a time.
			local function fold(from)
				--: is(from, Number)
				--: returns()
				local until_ms = tools.now_ms() + SLICE_MS
				for i = from, #entries do
					local entry = entries[i]
					if not entry then break end
					if i % 256 == 0 and tools.now_ms() >= until_ms then
						return tools.schedule(function() if steps.is_canceled() then next_(false) else fold(i) end end, tools.now_ms())
					end
					local folded = texts.lowercase_ascii(entry.name)
					names[i], lines[i + 1], starts[i], at = entry.name, folded, at, at + #folded + 1
					if entry.discriminator == "folder" then is_folder[i], inner[#inner + 1] = true, entry
					elseif entry.discriminator == "file" and titled then
						local file, rel = entry.file, before .. entry.name
						titles[i] = titled.of(rel)
						if titled.reads(rel) then
							local k, version = was_at[entry.name], file.version or ("%.3f %d"):format(file.changed_at_unix_seconds or 0, file.size_bytes or 0)
							versions[i] = version
							if was and k and was.versions[k] == version then titles[i] = was.titles[k]
							elseif (file.size_bytes or 0) <= MOST_READ then to_read[#to_read + 1] = { at = i, path = rel, file = file } end
						end
					else end
				end
				if read_next then read_next(1) end
			end
			local finish
			read_next = function(k)
				--: is(k, Number)
				--: returns()
				local one = to_read[k]
				if not one or not titled then return finish() end
				steps.set_current_operation(one.file.read(function(read)
					if read.discriminator == "stopped" then return next_(false) end
					if read.discriminator == "done" then titles[one.at] = titled.read(one.path, read.value) else versions[one.at] = nil end
					read_next(k + 1)
				end))
			end
			finish = function()
				local said = rules and rules(before) or nil
				local is_other = is_forced or was ~= nil and was.rules ~= said
				local title_lines, title_starts, title_at = { "" }, {}, 2 --: is(title_lines, List(String)); is(title_starts, List(Number))
				if next(titles) then
					for i = 1, #names do
						local folded = titles[i] and texts.lowercase_ascii(titles[i] or ""):gsub("\n", " ") or ""
						title_lines[i + 1], title_starts[i], title_at = folded, title_at, title_at + #folded + 1
					end
				end
				new[path] = { folder_names = folder_names, names = names, is_folder = is_folder, folded = table.concat(lines, "\n") .. "\n", starts = starts, listed_at = listed_at, changed_at = changed_at, has_folders = #inner > 0, rules = said,
					titles = titles, titles_folded = next(titles) and table.concat(title_lines, "\n") .. "\n" or nil, title_starts = title_starts, versions = versions, has_read = next(versions) ~= nil }
				counted.count = counted.count + #names
				if counted.count > MOST_THINGS then return next_(false) end
				local n = 0
				local function go_on(ok)
					--: is(ok, Boolean)
					--: returns()
					if not ok then return next_(false) end
					n = n + 1
					local one = inner[n]
					if not one then return next_(true) end
					local below = {} --: is(below, List(String))
					for i, name in ipairs(folder_names) do below[i] = name end
					below[#below + 1] = one.name
					look(root, (path == "" and "" or path .. "/") .. one.name, below, one.list, one.changed_at_unix_seconds, new, steps, counted, rules, is_other, titled, go_on)
				end
				go_on(true)
			end
			fold(1)
		end))
	end

	local function look_again(path, root, folder, rules)
		--: is(path, String); is(root, Root); is(folder, folders.Folder); is(rules, Optional(Rules))
		--: returns()
		if root.is_looking then return end
		local new, steps, counted = {}, results.create_operation_sequence(), { count = 0 } --: is(new, Map(String, Listed)); is(counted, Counted)
		-- A later look lists little, and comes with every search.
		local listing = not root.is_whole and o.listing or nil
		root.is_looking, root.running, looking = true, steps.operation, looking + (listing and 1 or 0)
		if listing and looking == 1 then listing(true) end
		-- The folder itself says no time of its own here, so it's always listed.
		local titled = o.titled
		look(root, "", {}, folder.list, nil, new, steps, counted, rules, false, titled and titled(path) or nil, function(ok)
			root.is_looking, root.running, root.looked_ms, looking = false, nil, tools.now_ms(), looking - (listing and 1 or 0)
			if listing and looking == 0 then listing(false) end
			local waiting = root.waiting
			root.waiting = {}
			if ok and not steps.is_canceled() then root.by_path, root.count, root.is_whole = new, counted.count, true end
			for _, told in ipairs(waiting) do told(root.is_whole and not steps.is_canceled()) end
			if steps.is_canceled() then return end
			if not ok and counted.count > MOST_THINGS then
				too_large[path], roots[path] = true, nil
			end
		end)
	end

	local function find(root, words, with_titles)
		--: is(root, Root); is(words, List(String)); is(with_titles, Optional(Boolean))
		--: returns(List(Hit))
		local hits = {} --: is(hits, List(Hit))
		for _, listed in pairs(root.by_path) do
			local taken = nil --: is(taken, Optional(Set(Number)))
			for which = 1, with_titles and listed.titles_folded and 2 or 1 do
				local folded, starts = which == 1 and listed.folded or listed.titles_folded or "", which == 1 and listed.starts or listed.title_starts
				for _, word in ipairs(words) do
					local at = word ~= "" and not word:find("\n", 1, true) and folded:find(word, 1, true) or nil
					while at do
						-- The line that it's in: the last that begins at or before it.
						local low, high = 1, #starts
						while low < high do
							local middle = math.ceil((low + high) / 2)
							if (starts[middle] or 0) <= at then low = middle else high = middle - 1 end
						end
						local set = taken or {}
						taken = set
						if not set[low] then
							set[low] = true
							hits[#hits + 1] = { name = listed.names[low] or "", is_folder = listed.is_folder[low] == true, folder_names = listed.folder_names, title = listed.titles[low] }
						end
						local next_line = starts[low + 1]
						at = next_line and folded:find(word, next_line, true) or nil
					end
				end
			end
		end
		return hits
	end

	return { is_titled = function(path)
		local titled = o.titled
		return titled ~= nil and titled(path) ~= nil
	end, of = function(path, folder, rules)
		if too_large[path] then return nil end
		clock = clock + 1
		local root = roots[path]
		if not root then
			local count, oldest_path, oldest = 0, nil, nil --: is(oldest_path, Optional(String)); is(oldest, Optional(Root))
			for at, one in pairs(roots) do
				count = count + 1
				if not oldest or one.used < oldest.used then oldest_path, oldest = at, one end
			end
			if count >= MOST and oldest and oldest_path then
				roots[oldest_path] = nil
				if oldest.running then oldest.running.cancel() end
			end
			local new = { by_path = {}, count = 0, is_whole = false, is_looking = false, looked_ms = 0, used = clock, running = nil, waiting = {} } --: is(new, Root)
			roots[path] = new
			root = roots[path]
			look_again(path, root, folder, rules)
		elseif tools.now_ms() - root.looked_ms >= CHECK_MS then look_again(path, root, folder, rules) end
		root.used = clock
		local own = root
		return { whole = function(told)
			if not own.is_looking then return results.deliver_later(tools, function(_) told(own.is_whole) end, results.success_without_value) end
			local is_over = false
			own.waiting[#own.waiting + 1] = function(so)
				if is_over then return end
				is_over = true
				told(so)
			end
			return { cancel = function() is_over = true end }
		end, is_whole = function() return own.is_whole end, find = function(words, with_titles) return find(own, words, with_titles) end }
	end }
end

return M
