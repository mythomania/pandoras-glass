-- The names of what is in the folders that are searched and have no index (everything.indexed_folders): listed once, kept in memory, and kept current, so that a search by name
-- costs what it finds and one pass over the names, not a listing of every folder. The names themselves take about twice their own length, some megabytes for 100,000;
-- a listing makes many times that as garbage. What the process holds afterwards is the most that Lua held at once while it listed, which the system doesn't get back: with LuaJIT's usual pace,
-- which lets the heap double before it collects, the app was 105 MB larger after the first search in 100,000 files, of which 10 MB were in use. So whoever has the collector says so with
-- `listing`, and collects sooner meanwhile: 45 MB larger then, for a quarter more processor time while it lists.
--
--   known_names.new({ tools, listing }) -> KnownNames. listing(so) (optional): names are being listed from now on, or no more
--     of(path, folder, rules) -> a Known for the folder at that path, or nil if its names aren't kept. folder: it, as the search sees it: without what is hidden or ignored. The first
--       call for a path begins listing; every later one looks for changes, if the last look is CHECK_MS ago. rules: folders.left_out's, of that folder; nil: nothing is ignored in it
--   Known:
--     is_whole(): all of it was listed once. whole(told) -> a Running: told(so) once the listing that runs has ended: whether it's whole now. Not whole: whoever searches lists the folder itself
--     find(folded) -> Hits: all whose folded name has one of these folded words. folder_names: the folders that lead to it, outermost first
--
-- What changed is found by the folders' own change times: a folder that has no folders in it and wasn't changed since it was listed isn't listed again. So a look costs a listing
-- for each folder that has folders in it, for each that changed, and for each that has a .gitignore: where that says something else than before, everything in the folder is listed again.
-- A name can be behind by CHECK_MS and the time such a look takes; whoever opens what is gone is told so there.
-- At most MOST folders are kept, those asked for last, and none with more than MOST_THINGS in it: more would take more memory than the search saves time.
local folders = require("folders.folder")
local results = require("results")
local texts = require("unicode.texts")

local M = {}

--: Hit = { name = String, is_folder = Boolean, folder_names = List(String) }
--: Known = { whole = Function({ Function({ Boolean }, {}) }, { results.Running }), is_whole = Function({}, { Boolean }), find = Function({ List(String) }, { List(Hit) }) }
--: Rules = Function({ String }, { Optional(String) })
--: KnownNames = { of = Function({ String, folders.Folder, Optional(Rules) }, { Optional(Known) }) }
-- One folder. names: of what is in it. is_folder: which of them are folders. folded: those names folded, a line each, behind a first line end. starts: where each line begins in it.
-- listed_at, changed_at: when it was listed, and when it says it was changed, in unix seconds; nil: unknown. has_folders: whether a folder is in it. rules: what its own .gitignore said then
--: Listed = { folder_names = List(String), names = List(String), is_folder = Set(Number), folded = String, starts = List(Number), listed_at = Number, changed_at = Optional(Number), has_folders = Boolean, rules = Optional(String) }
-- by_path: the folders in it, by their path from it, "" for itself. count: of all names. used: when it was last asked for, as a number that grows
--: Root = { by_path = Map(String, Listed), count = Number, is_whole = Boolean, is_looking = Boolean, looked_ms = Number, used = Number, running = Optional(results.Running), waiting = List(Function({ Boolean }, {})) }
--: Tools = { now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}) }
--: extends(Tools, results.Tools)
--: Options = { tools = Tools, listing = Optional(Function({ Boolean }, {})) }
--: Counted = { count = Number }

local MOST, MOST_THINGS, CHECK_MS = 8, 300000, 2000
-- A change in the second in which a folder was listed, or just before, may not show in its time.
local NEAR_S = 2

function M.new(o)
	--: is(o, Options)
	local tools, roots, too_large, clock, looking = o.tools, {}, {}, 0, 0
	--: is(roots, Map(String, Root)); is(too_large, Set(String))

	-- Lists what has to be listed again, into `new`, and tells whether all of it could be: false if it's too much or can't be read.
	local function look(root, path, folder_names, list, changed_at, new, steps, counted, rules, is_forced, next_)
		--: is(rules, Optional(Rules)); is(is_forced, Boolean)
		--: is(root, Root); is(path, String); is(folder_names, List(String)); is(list, Function({ results.Told(results.Part(folders.Entry)) }, { results.Running })); is(changed_at, Optional(Number))
		--: is(new, Map(String, Listed)); is(steps, results.Steps); is(counted, Counted); is(next_, Function({ Boolean }, {}))
		local was = root.by_path[path]
		if was and not is_forced and not was.rules and not was.has_folders and changed_at and was.changed_at == changed_at and changed_at < was.listed_at - NEAR_S then
			new[path], counted.count = was, counted.count + #was.names
			return next_(true)
		end
		local listed_at = tools.unix_time()
		steps.now(results.list_all(list, function(all)
			--: is(all, results.Result(List(folders.Entry)))
			if all.is ~= "done" then return next_(all.is == "failed" and path ~= "") end
			local entries = all.value
			table.sort(entries, function(a, b) return a.name < b.name end)
			local names, is_folder, lines, starts, at, inner = {}, {}, { "" }, {}, 2, {}
			--: is(names, List(String)); is(is_folder, Set(Number)); is(lines, List(String)); is(starts, List(Number)); is(inner, List(folders.Subfolder))
			for i, entry in ipairs(entries) do
				local folded = texts.fold(entry.name)
				names[i], lines[i + 1], starts[i], at = entry.name, folded, at, at + #folded + 1
				if entry.is == "folder" then is_folder[i], inner[#inner + 1] = true, entry else end
			end
			local said = rules and rules(path == "" and "" or path .. "/") or nil
			local is_other = is_forced or was ~= nil and was.rules ~= said
			new[path] = { folder_names = folder_names, names = names, is_folder = is_folder, folded = table.concat(lines, "\n") .. "\n", starts = starts, listed_at = listed_at, changed_at = changed_at, has_folders = #inner > 0, rules = said }
			counted.count = counted.count + #names
			if counted.count > MOST_THINGS then return next_(false) end
			local n = 0
			local function go_on(ok)
				--: is(ok, Boolean)
				if not ok then return next_(false) end
				n = n + 1
				local one = inner[n]
				if not one then return next_(true) end
				local below = {} --: is(below, List(String))
				for i, name in ipairs(folder_names) do below[i] = name end
				below[#below + 1] = one.name
				look(root, (path == "" and "" or path .. "/") .. one.name, below, one.list, one.changed_at_unix_seconds, new, steps, counted, rules, is_other, go_on)
			end
			--: is_function(go_on, { Boolean }, {})
			go_on(true)
		end))
	end

	local function look_again(path, root, folder, rules)
		--: is(path, String); is(root, Root); is(folder, folders.Folder); is(rules, Optional(Rules))
		if root.is_looking then return end
		local new, steps, counted = {}, results.steps(), { count = 0 } --: is(new, Map(String, Listed)); is(counted, Counted)
		root.is_looking, root.running, looking = true, steps.running, looking + 1
		local listing = o.listing
		if listing and looking == 1 then listing(true) end
		-- The folder itself says no time of its own here, so it's always listed.
		look(root, "", {}, folder.list, nil, new, steps, counted, rules, false, function(ok)
			root.is_looking, root.running, root.looked_ms, looking = false, nil, tools.now_ms(), looking - 1
			if listing and looking == 0 then listing(false) end
			local waiting = root.waiting
			root.waiting = {}
			if ok and not steps.is_stopped() then root.by_path, root.count, root.is_whole = new, counted.count, true end
			for _, told in ipairs(waiting) do told(root.is_whole and not steps.is_stopped()) end
			if steps.is_stopped() then return end
			if not ok and counted.count > MOST_THINGS then
				too_large[path], roots[path] = true, nil
			end
		end)
	end
	--: is_function(look_again, { String, Root, folders.Folder, Optional(Rules) }, {})

	local function find(root, words)
		--: is(root, Root); is(words, List(String))
		local hits = {} --: is(hits, List(Hit))
		for _, listed in pairs(root.by_path) do
			local folded, starts, taken = listed.folded, listed.starts, nil --: is(taken, Optional(Set(Number)))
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
						hits[#hits + 1] = { name = listed.names[low] or "", is_folder = listed.is_folder[low] == true, folder_names = listed.folder_names }
					end
					local next_line = starts[low + 1]
					at = next_line and folded:find(word, next_line, true) or nil
				end
			end
		end
		return hits
	end
	--: is_function(find, { Root, List(String) }, { List(Hit) })

	return { of = function(path, folder, rules)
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
				if oldest.running then oldest.running.stop() end
			end
			local new = { by_path = {}, count = 0, is_whole = false, is_looking = false, looked_ms = 0, used = clock, running = nil, waiting = {} } --: is(new, Root)
			root, roots[path] = new, new
			look_again(path, new, folder, rules)
		elseif tools.now_ms() - root.looked_ms >= CHECK_MS then look_again(path, root, folder, rules) end
		root.used = clock
		local own = root
		return { whole = function(told)
			if not own.is_looking then return results.later(tools, function(_) told(own.is_whole) end, results.nothing) end
			local is_over = false
			own.waiting[#own.waiting + 1] = function(so)
				if is_over then return end
				is_over = true
				told(so)
			end
			return { stop = function() is_over = true end }
		end, is_whole = function() return own.is_whole end, find = function(words) return find(own, words) end }
	end }
end
--: is_function(M.new, { Options }, { KnownNames })

return M
