-- A repository.Repository, made of what each program does in its own way. Here is what all of them promise: that nothing is lost, one thing after the
-- other, and that what comes from another repository is refused.
--
--   keeping({ runner, folder, is_seen_by_others }, program) -> a Repository. runner: of repositories.running. folder: where the files are
--   Program: each function is as running.run has it: steps, ..., fail, next. id: what the program itself needs to find a version again
--     log(steps, from, count, fail, next): next(found): at most `count` versions, from the one with this id on and with it, or from the newest on
--     unsaved(steps, fail, next): next(List(Differing)), for list_unsaved
--     files(steps, id, fail, next): next(paths of all files in it)
--     content(steps, id, path, fail, next): next(content)
--     differing(steps, before, after, fail, next): next(List(Differing)), for list_changes_since
--     check(steps, id, fail, next): fails if this version can't be brought back for a reason of the program's own. nil: it always can
--     restore(steps, id, fail, next): makes the files as they were in it. The program may write over files that no version has: that's looked for before
--     save(steps, description, paths, fail, next): paths: only these; nil: everything
--     save_parts(steps, description, parts, fail, next)
--     has_lines(id) -> whether lines can be asked for in this version; nil: never. lines(steps, id, path, fail, next): next(List(Line))
--     take_in(steps, fail, next): next("nothing new", "merged" or "conflicted")
--     undo(steps, fail, next)
--     names: list(steps, fail, next): next(List({ name, found })); add(steps, id, name, fail, next); remove(steps, name, fail, next)
--     branches: list(steps, fail, next): next(List(FoundBranch)): is_own: whether something can be saved there. add, switch, remove(steps, name, fail, next)
--       merge(steps, branch, description, fail, next): next("nothing new", "merged" or "conflicted")
--     merges: what is open after "conflicted"; nil: that never happens
--       open(steps, fail, next): next(OpenMerge), or next(nil) if there is none. A Side without an id is the file in the folder
--       settle(steps, path, content, fail, next): content: nil to remove it. finish(steps, description, fail, next); give_up(steps, fail, next)
--     sources: list(steps, fail, next): next(List({ name, address })); add(steps, source, fail, next): next(the source as it's kept);
--       remove(steps, name, fail, next)
--       get, send(steps, source, login, fail, next): next(nil), or next(for what a login is needed)
local files_of = require("repositories.files")
local folders = require("folders.folder")
local repositories = require("repositories.repository")
local results = require("results")
local running = require("repositories.running")

--: local Version = repositories.Version
--: local Nothing = results.Nothing
--: local Steps = results.Steps
--: Found = { id = String, description = String, author_name = String, saved_at_unix_seconds = Number }
--: Differing = { path = String, was_there = Boolean, is_there = Boolean }
--: Part = { path = String, content = Optional(String) }
--: Became = OneOf("nothing new", "merged", "conflicted")
--: FoundName = { name = String, found = Found }
--: Names = { list = Function({ Steps, Function({ results.Trouble }, {}), Function({ List(FoundName) }, {}) }, {}), add = Function({ Steps, String, String, Function({ results.Trouble }, {}), Function({}, {}) }, {}), remove = Function({ Steps, String, Function({ results.Trouble }, {}), Function({}, {}) }, {}) }
--: FoundBranch = { name = String, newest = Optional(String), is_current = Boolean, is_own = Boolean }
--: Side = { id = Optional(String), path = String }
--: OpenConflict = { path = String, before = Optional(Side), ours = Optional(Side), theirs = Optional(Side) }
--: OpenMerge = { conflicts = List(OpenConflict), can_give_up = Boolean }
--: Branches = { list = Function({ Steps, Function({ results.Trouble }, {}), Function({ List(FoundBranch) }, {}) }, {}), add = Function({ Steps, String, Function({ results.Trouble }, {}), Function({}, {}) }, {}), switch = Function({ Steps, String, Function({ results.Trouble }, {}), Function({}, {}) }, {}), remove = Function({ Steps, String, Function({ results.Trouble }, {}), Function({}, {}) }, {}), merge = Function({ Steps, FoundBranch, String, Function({ results.Trouble }, {}), Function({ Became }, {}) }, {}) }
--: Merges = { open = Function({ Steps, Function({ results.Trouble }, {}), Function({ Optional(OpenMerge) }, {}) }, {}), settle = Function({ Steps, String, Optional(String), Function({ results.Trouble }, {}), Function({}, {}) }, {}), finish = Function({ Steps, String, Function({ results.Trouble }, {}), Function({}, {}) }, {}), give_up = Function({ Steps, Function({ results.Trouble }, {}), Function({}, {}) }, {}) }
--: local Address = repositories.NewSource
--: Sources = { list = Function({ Steps, Function({ results.Trouble }, {}), Function({ List(Address) }, {}) }, {}), add = Optional(Function({ Steps, Address, Function({ results.Trouble }, {}), Function({ Address }, {}) }, {})), remove = Optional(Function({ Steps, String, Function({ results.Trouble }, {}), Function({}, {}) }, {})), get = Function({ Steps, Address, Optional(results.Login), Function({ results.Trouble }, {}), Function({ Optional(String) }, {}) }, {}), send = Function({ Steps, Address, Optional(results.Login), Function({ results.Trouble }, {}), Function({ Optional(String) }, {}) }, {}) }
--: Program = { log = Function({ Steps, Optional(String), Number, Function({ results.Trouble }, {}), Function({ List(Found) }, {}) }, {}), unsaved = Function({ Steps, Function({ results.Trouble }, {}), Function({ List(Differing) }, {}) }, {}), files = Function({ Steps, String, Function({ results.Trouble }, {}), Function({ List(String) }, {}) }, {}), content = Function({ Steps, String, String, Function({ results.Trouble }, {}), Function({ String }, {}) }, {}), differing = Function({ Steps, String, String, Function({ results.Trouble }, {}), Function({ List(Differing) }, {}) }, {}), check = Optional(Function({ Steps, String, Function({ results.Trouble }, {}), Function({}, {}) }, {})), restore = Function({ Steps, String, Function({ results.Trouble }, {}), Function({}, {}) }, {}), save = Function({ Steps, String, Optional(List(String)), Function({ results.Trouble }, {}), Function({}, {}) }, {}), save_parts = Optional(Function({ Steps, String, List(Part), Function({ results.Trouble }, {}), Function({}, {}) }, {})), has_lines = Optional(Function({ String }, { Boolean })), lines = Optional(Function({ Steps, String, String, Function({ results.Trouble }, {}), Function({ List(repositories.Line) }, {}) }, {})), take_in = Optional(Function({ Steps, Function({ results.Trouble }, {}), Function({ Became }, {}) }, {})), undo = Optional(Function({ Steps, Function({ results.Trouble }, {}), Function({}, {}) }, {})), names = Optional(Names), branches = Optional(Branches), merges = Optional(Merges), sources = Optional(Sources) }
--: Options = { runner = running.Runner, folder = folders.Folder, is_seen_by_others = Boolean }

-- How many versions are told at a time.
local PART = 50

return function(options, program)
	--: is(options, Options)
	--: is(program, Program)
	local runner, folder = options.runner, options.folder
	local M = {}
	-- What was given out here, and what the program calls it. What isn't in there is from somewhere else. A change that isn't saved is known by its files,
	-- as a Change is only data, which can be copied on the way.
	local ids, unsaved_paths = weak_map(), weak_map()
	--: is(ids, Map(Version, String)); is(unsaved_paths, Map(repositories.FileThen, String))

	local function newest(steps, told)
		--: is(steps, Steps)
		--: is(told, results.Told(Version))
		program.log(steps, nil, 1, function(trouble) told({ is = "unclear", why = "it was saved, but can't be read: " .. results.why(trouble) }) end, function(found)
			local first = found[1]
			if first then told(results.done(M.version(first))) else told({ is = "unclear", why = "it was saved, but isn't there" }) end
		end)
	end
	local function needs_words(description, tell, next_)
		--: is(description, String)
		--: is(tell, Function({ results.Trouble }, {}))
		--: is(next_, Function({}, {}))
		if description:find("%z") or not description:find("%S") then return tell(results.failed("it needs a description")) end
		next_()
	end
	-- What nobody can take for an option, or for a part of a path, of any of the programs.
	local function needs_name(name, tell, next_)
		--: is(name, String)
		--: is(tell, Function({ results.Trouble }, {}))
		--: is(next_, Function({}, {}))
		if name == "" or name:find("[%c%s\"'\\~^:?*%[%]{}@]") or name:find("^[-./]") or name:find("[./]$") or name:find("..", 1, true) or name:find("//", 1, true) then return tell(results.failed(("nothing can be called %q here"):format(name))) end
		next_()
	end
	local function unless_open(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({}, {}))
		local merges = program.merges
		if not merges then return next_() end
		merges.open(steps, fail, function(open)
			if open then fail(results.failed("a merge isn't finished")) else next_() end
		end)
	end
	local function unless_unsaved(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({}, {}))
		unless_open(steps, fail, function() program.unsaved(steps, fail, function(differing)
			if #differing > 0 then fail(results.failed("something isn't saved")) else next_() end
		end) end)
	end
	-- The id of the newest version, or "" if there is none.
	local function current_id(steps, fail, next_)
		--: is(steps, Steps)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ String }, {}))
		program.log(steps, nil, 1, fail, function(found)
			local first = found[1]
			next_(first and first.id or "")
		end)
	end
	-- Fails if one of the files of `id` would take the place of something that no version has.
	local function unless_in_the_way(steps, id, fail, next_)
		--: is(steps, Steps)
		--: is(id, String)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({}, {}))
		current_id(steps, fail, function(current)
			local function clash(now)
				--: is(now, List(String))
				program.files(steps, id, fail, function(wanted)
					local tracked = {}
					--: is(tracked, Set(String))
					for _, path in ipairs(now) do tracked[path] = true end
					running.clash(folder, tracked, wanted, steps, fail, function(path)
						if path then fail(results.failed(path .. " is in the way, and in no version")) else next_() end
					end)
				end)
			end
			if current == "" then clash({}) else program.files(steps, current, fail, clash) end
		end)
	end
	-- For all that has no more to say than whether it was done.
	local function plain(start, told)
		--: is(start, Function({ Steps, Function({ results.Trouble }, {}), Function({}, {}) }, {}))
		--: is(told, results.Told(Nothing))
		return running.queued(runner, function(steps, tell)
			--: is(steps, Steps)
			--: is(tell, results.Told(Nothing))
			start(steps, tell, function() tell(results.nothing) end)
		end, told)
	end
	--: is_function(plain, { Function({ Steps, Function({ results.Trouble }, {}), Function({}, {}) }, {}), results.Told(Nothing) }, { results.Running })

	-- id: nil for the file as it is in the folder.
	function M.file(id, path)
		--: is(id, Optional(String))
		--: is(path, String)
		local lines, has_lines = program.lines, program.has_lines
		return { path = path, read = function(told)
			return running.queued(runner, function(steps, tell)
				--: is(steps, Steps)
				--: is(tell, results.Told(String))
				local function heard(content)
					--: is(content, String)
					tell(results.done(content))
				end
				if id then program.content(steps, id, path, tell, heard) else files_of.read(steps, folder, path, tell, heard) end
			end, told)
		end, list_lines = id and lines and has_lines and has_lines(id) and function(told)
			return running.queued(runner, function(steps, tell)
				--: is(steps, Steps)
				--: is(tell, results.Told(List(repositories.Line)))
				lines(steps, id, path, tell, function(all) tell(results.done(all)) end)
			end, told)
		end or nil }
	end
	--: is_function(M.file, { Optional(String), String }, { repositories.FileThen })

	-- before, after: ids. after: nil for the folder.
	local function changes_of(differing, before, after)
		--: is(differing, List(Differing))
		--: is(before, String)
		--: is(after, Optional(String))
		local all = {}
		--: is(all, List(repositories.Change))
		for i, one in ipairs(differing) do
			local old, new = one.was_there and M.file(before, one.path) or nil, one.is_there and M.file(after, one.path) or nil
			if not after then
				if old then unsaved_paths[old] = one.path end
				if new then unsaved_paths[new] = one.path end
			end
			all[i] = { path = one.path, before = old, after = new }
		end
		return all
	end

	function M.version(found)
		--: is(found, Found)
		local names = program.names
		local version = { key = found.id, description = found.description:gsub("\n+$", ""), author_name = found.author_name, saved_at_unix_seconds = found.saved_at_unix_seconds, bring_back = function(description, told)
			return running.queued(runner, function(steps, tell)
				--: is(steps, Steps)
				--: is(tell, results.Told(Version))
				local function change(current)
					--: is(current, String)
					-- From here on nobody stops it.
					local own = results.steps()
					local function give_up(trouble)
						--: is(trouble, results.Trouble)
						program.restore(own, current, function(other)
							tell({ is = "unclear", why = results.why(trouble) .. "; and the files can't be made as they were: " .. results.why(other) })
						end, function() tell(trouble) end)
					end
					program.restore(own, found.id, give_up, function() program.unsaved(own, give_up, function(differing)
						if #differing == 0 then return newest(own, tell) end
						program.save(own, description, nil, give_up, function() newest(own, tell) end)
					end) end)
				end
				needs_words(description, tell, function() unless_unsaved(steps, tell, function()
					local function checked() unless_in_the_way(steps, found.id, tell, function() current_id(steps, tell, change) end) end
					local check = program.check
					if check then check(steps, found.id, tell, checked) else checked() end
				end) end)
			end, told)
		end, list_files = function(told)
			return running.queued(runner, function(steps, tell)
				--: is(steps, Steps)
				--: is(tell, results.Told(results.Part(repositories.FileThen)))
				program.files(steps, found.id, tell, function(paths)
					local all = {}
					--: is(all, List(repositories.FileThen))
					for i, path in ipairs(paths) do all[i] = M.file(found.id, path) end
					tell(results.part(all, nil))
				end)
			end, told)
		end, list_changes_since = function(other, told)
			return running.queued(runner, function(steps, tell)
				--: is(steps, Steps)
				--: is(tell, results.Told(List(repositories.Change)))
				local before = ids[other]
				if not before then return tell(results.failed("that version isn't from here")) end
				if before == found.id then return tell(results.done(changes_of({}, before, before))) end
				program.differing(steps, before, found.id, tell, function(differing) tell(results.done(changes_of(differing, before, found.id))) end)
			end, told)
		end, add_name = names and function(name, told)
			return plain(function(steps, fail, next_) needs_name(name, fail, function() names.add(steps, found.id, name, fail, next_) end) end, told)
		end or nil }
		--: is(version, Version)
		ids[version] = found.id
		return version
	end
	--: is_function(M.version, { Found }, { Version })

	-- first(steps, fail, next): next(the version that it begins with, or nil for the newest). after: the last that was told, which is where it goes on.
	local function list(first, after, told)
		--: is(first, Function({ Steps, Function({ results.Trouble }, {}), Function({ Optional(String) }, {}) }, {}))
		--: is(after, Optional(String))
		--: is(told, results.Told(results.Part(Version)))
		return running.queued(runner, function(steps, tell)
			--: is(steps, Steps)
			--: is(tell, results.Told(results.Part(Version)))
			local count = after and PART + 1 or PART
			local function from(id)
				--: is(id, Optional(String))
				program.log(steps, id, count, tell, function(found)
					local all, last = {}, found[count]
					--: is(all, List(Version))
					for i, one in ipairs(found) do if i > 1 or not after then all[#all + 1] = M.version(one) end end
					tell(results.part(all, last and function(more) return list(first, last.id, more) end or nil))
				end)
			end
			if after then from(after) else first(steps, tell, from) end
		end, told)
	end
	--: is_function(list, { Function({ Steps, Function({ results.Trouble }, {}), Function({ Optional(String) }, {}) }, {}), Optional(String), results.Told(results.Part(Version)) }, { results.Running })

	-- save(steps, paths of what isn't saved, fail, next), after all that has to be so for it.
	local function saving(description, save, told)
		--: is(description, String)
		--: is(save, Function({ Steps, Set(String), Function({ results.Trouble }, {}), Function({}, {}) }, {}))
		--: is(told, results.Told(Version))
		return running.queued(runner, function(steps, tell)
			--: is(steps, Steps)
			--: is(tell, results.Told(Version))
			needs_words(description, tell, function() unless_open(steps, tell, function() program.unsaved(steps, tell, function(differing)
				if #differing == 0 then return tell(results.failed("nothing has changed")) end
				local paths, own = {}, results.steps()
				--: is(paths, Set(String))
				for _, one in ipairs(differing) do paths[one.path] = true end
				save(own, paths, tell, function() newest(own, tell) end)
			end) end) end)
		end, told)
	end
	--: is_function(saving, { String, Function({ Steps, Set(String), Function({ results.Trouble }, {}), Function({}, {}) }, {}), results.Told(Version) }, { results.Running })
	-- The path of a change that can be saved now; or nil, after fail.
	local function chosen_path(change, unsaved, seen, fail)
		--: is(change, repositories.Change)
		--: is(unsaved, Set(String))
		--: is(seen, Set(String))
		--: is(fail, Function({ results.Trouble }, {}))
		local file = change.after or change.before
		local path = file and unsaved_paths[file]
		if not path then
			fail(results.failed("that change isn't one that list_unsaved told here"))
			return nil
		end
		if not unsaved[path] or seen[path] then
			fail(results.failed(path .. (seen[path] and " is chosen twice" or " has no change any more")))
			return nil
		end
		seen[path] = true
		return path
	end
	--: is_function(chosen_path, { repositories.Change, Set(String), Set(String), Function({ results.Trouble }, {}) }, { Optional(String) })

	-- What became of a merge, for whoever asked for it.
	local function became(steps, how, tell)
		--: is(steps, Steps)
		--: is(how, Became)
		--: is(tell, results.Told(repositories.Merged))
		local function done(merged)
			--: is(merged, repositories.Merged)
			tell(results.done(merged))
		end
		if how == "nothing new" then return done({ is = "nothing new" }) end
		if how == "merged" then
			return newest(steps, function(result)
				if result.is == "done" then done({ is = "merged", version = result.value }) else tell(result) end
			end)
		end
		local merges = program.merges
		if not merges then return tell({ is = "unclear", why = "there are conflicts" }) end
		merges.open(steps, tell, function(open)
			if not open then return tell({ is = "unclear", why = "there are conflicts, but they can't be read" }) end
			done(M.conflicted(merges, open))
		end)
	end
	--: is_function(became, { Steps, Became, results.Told(repositories.Merged) }, {})

	function M.conflicted(merges, open)
		--: is(merges, Merges)
		--: is(open, OpenMerge)
		-- What is settled since doesn't count as a conflict any more, but can be settled in another way.
		local conflicts, own_paths = {}, {}
		--: is(conflicts, List(repositories.Conflict)); is(own_paths, Set(String))
		-- next_(the merge as it is now). Fails if it's another one by now, or none.
		local function still(steps, fail, next_)
			--: is(steps, Steps)
			--: is(fail, Function({ results.Trouble }, {}))
			--: is(next_, Function({ OpenMerge }, {}))
			merges.open(steps, fail, function(now)
				if not now then return fail(results.failed("this merge isn't open any more")) end
				for _, one in ipairs(now.conflicts) do if not own_paths[one.path] then return fail(results.failed("there is another merge now")) end end
				next_(now)
			end)
		end
		for i, one in ipairs(open.conflicts) do
			local path = one.path
			own_paths[path] = true
			local function side(own)
				--: is(own, Optional(Side))
				return own and M.file(own.id, own.path) or nil
			end
			--: is_function(side, { Optional(Side) }, { Optional(repositories.FileThen) })
			local function settle(content, told)
				--: is(content, Optional(String))
				--: is(told, results.Told(Nothing))
				return plain(function(steps, fail, next_) still(steps, fail, function() merges.settle(results.steps(), path, content, fail, next_) end) end, told)
			end
			conflicts[i] = { path = path, before = side(one.before), ours = side(one.ours), theirs = side(one.theirs), settle = settle, settle_by_removing = function(told) return settle(nil, told) end }
		end
		return { is = "conflicted", conflicts = conflicts, finish = function(description, told)
			return running.queued(runner, function(steps, tell)
				--: is(steps, Steps)
				--: is(tell, results.Told(Version))
				needs_words(description, tell, function() still(steps, tell, function(now)
					local left = now.conflicts[1]
					if left then return tell(results.failed(left.path .. " still has a conflict")) end
					local own = results.steps()
					merges.finish(own, description, tell, function() newest(own, tell) end)
				end) end)
			end, told)
		end, give_up = open.can_give_up and function(told)
			return plain(function(steps, fail, next_) still(steps, fail, function() merges.give_up(results.steps(), fail, next_) end) end, told)
		end or nil }
	end
	--: is_function(M.conflicted, { Merges, OpenMerge }, { repositories.Conflicted })

	local function branch_of(branches, found)
		--: is(branches, Branches)
		--: is(found, FoundBranch)
		local name = found.name
		-- next_(its newest version now, and the branch as it is)
		local function now(steps, fail, next_)
			--: is(steps, Steps)
			--: is(fail, Function({ results.Trouble }, {}))
			--: is(next_, Function({ String, FoundBranch }, {}))
			branches.list(steps, fail, function(all)
				for _, one in ipairs(all) do
					if one.name == name then
						local id = one.newest
						if id then return next_(id, one) end
						return fail(results.failed(name .. " has no single newest version"))
					end
				end
				fail(results.failed("there is no branch called " .. name .. " any more"))
			end)
		end
		return { name = name, is_current = found.is_current, list_versions = function(told) return list(now, nil, told) end, merge = function(description, told)
			return running.queued(runner, function(steps, tell)
				--: is(steps, Steps)
				--: is(tell, results.Told(repositories.Merged))
				needs_words(description, tell, function() unless_unsaved(steps, tell, function() now(steps, tell, function(id, branch) unless_in_the_way(steps, id, tell, function()
					local own = results.steps()
					branches.merge(own, branch, description, tell, function(how) became(own, how, tell) end)
				end) end) end) end)
			end, told)
		end, switch_to = found.is_own and function(told)
			return plain(function(steps, fail, next_) unless_unsaved(steps, fail, function() now(steps, fail, function(id) unless_in_the_way(steps, id, fail, function()
				branches.switch(results.steps(), name, fail, next_)
			end) end) end) end, told)
		end or nil, remove = found.is_own and function(told)
			return plain(function(_, fail, next_) branches.remove(results.steps(), name, fail, next_) end, told)
		end or nil }
	end
	--: is_function(branch_of, { Branches, FoundBranch }, { repositories.Branch })
	local function branches_of(branches)
		--: is(branches, Branches)
		return { list = function(told)
			return running.queued(runner, function(steps, tell)
				--: is(steps, Steps)
				--: is(tell, results.Told(List(repositories.Branch)))
				branches.list(steps, tell, function(found)
					local all = {}
					--: is(all, List(repositories.Branch))
					for i, one in ipairs(found) do all[i] = branch_of(branches, one) end
					tell(results.done(all))
				end)
			end, told)
		end, add = function(name, told)
			return running.queued(runner, function(steps, tell)
				--: is(steps, Steps)
				--: is(tell, results.Told(repositories.Branch))
				needs_name(name, tell, function() branches.list(steps, tell, function(before)
					for _, one in ipairs(before) do if one.name == name then return tell(results.failed("there is a branch called " .. name .. " already")) end end
					local own = results.steps()
					branches.add(own, name, tell, function() branches.list(own, tell, function(found)
						for _, one in ipairs(found) do if one.name == name then return tell(results.done(branch_of(branches, one))) end end
						tell({ is = "unclear", why = "the branch was made, but isn't there" })
					end) end)
				end) end)
			end, told)
		end }
	end
	--: is_function(branches_of, { Branches }, { repositories.Branches })

	local function source_of(sources, address)
		--: is(sources, Sources)
		--: is(address, Address)
		local remove = sources.remove
		local function asking(ask, login)
			--: is(ask, Function({ Steps, Address, Optional(results.Login), Function({ results.Trouble }, {}), Function({ Optional(String) }, {}) }, {}))
			--: is(login, Optional(results.Login))
			return function(told)
				--: is(told, results.Told(repositories.Got))
				return running.queued(runner, function(steps, tell)
					--: is(steps, Steps)
					--: is(tell, results.Told(repositories.Got))
					ask(steps, address, login, tell, function(for_what)
						local got = { is = "done" }
						--: is(got, repositories.Got)
						if for_what then got = { is = "needs login", for_what = for_what, go_on = function(own, more) return asking(ask, own)(more) end } end
						tell(results.done(got))
					end)
				end, told)
			end
		end
		--: is_function(asking, { Function({ Steps, Address, Optional(results.Login), Function({ results.Trouble }, {}), Function({ Optional(String) }, {}) }, {}), Optional(results.Login) }, { Function({ results.Told(repositories.Got) }, { results.Running }) })
		return { name = address.name, address = address.address, get_versions = asking(sources.get, nil), send_versions = asking(sources.send, nil), remove = remove and function(told)
			return plain(function(_, fail, next_) remove(results.steps(), address.name, fail, next_) end, told)
		end or nil }
	end
	--: is_function(source_of, { Sources, Address }, { repositories.Source })
	local function sources_of(sources)
		--: is(sources, Sources)
		local add = sources.add
		return { list = function(told)
			return running.queued(runner, function(steps, tell)
				--: is(steps, Steps)
				--: is(tell, results.Told(List(repositories.Source)))
				sources.list(steps, tell, function(found)
					local all = {}
					--: is(all, List(repositories.Source))
					for i, one in ipairs(found) do all[i] = source_of(sources, one) end
					tell(results.done(all))
				end)
			end, told)
		end, add = add and function(address, told)
			return running.queued(runner, function(_, tell)
				--: is(tell, results.Told(repositories.Source))
				needs_name(address.name, tell, function()
					if address.address:find("^%-") or address.address:find("[%c]") or address.address == "" then return tell(results.failed("this isn't an address")) end
					add(results.steps(), address, tell, function(kept) tell(results.done(source_of(sources, kept))) end)
				end)
			end, told)
		end or nil }
	end
	--: is_function(sources_of, { Sources }, { repositories.Sources })

	local names, branches, sources, take_in, undo, save_parts = program.names, program.branches, program.sources, program.take_in, program.undo, program.save_parts
	return { is_seen_by_others = options.is_seen_by_others, list_versions = function(told) return list(function(_, _, next_) next_(nil) end, nil, told) end, list_unsaved = function(told)
		return running.queued(runner, function(steps, tell)
			--: is(steps, Steps)
			--: is(tell, results.Told(List(repositories.Change)))
			current_id(steps, tell, function(current) program.unsaved(steps, tell, function(differing) tell(results.done(changes_of(differing, current, nil))) end) end)
		end, told)
	end, list_open_merges = function(told)
		return running.queued(runner, function(steps, tell)
			--: is(steps, Steps)
			--: is(tell, results.Told(List(repositories.Conflicted)))
			local merges = program.merges
			if not merges then return tell(results.done({})) end
			merges.open(steps, tell, function(open)
				local all = {}
				--: is(all, List(repositories.Conflicted))
				if open then all[1] = M.conflicted(merges, open) end
				tell(results.done(all))
			end)
		end, told)
	end, save_version = function(description, told)
		return saving(description, function(own, _, fail, next_) program.save(own, description, nil, fail, next_) end, told)
	end, save_some = function(chosen, told)
		--: is(chosen, repositories.SomeToSave)
		return saving(chosen.description, function(own, unsaved, fail, next_)
			local paths, seen = {}, {}
			--: is(paths, List(String)); is(seen, Set(String))
			for i, change in ipairs(chosen.changes) do
				local path = chosen_path(change, unsaved, seen, fail)
				if not path then return end
				paths[i] = path
			end
			if #paths == 0 then return fail(results.failed("nothing is chosen")) end
			program.save(own, chosen.description, paths, fail, next_)
		end, told)
	end, save_parts = save_parts and function(chosen, told)
		--: is(chosen, repositories.PartsToSave)
		return saving(chosen.description, function(own, unsaved, fail, next_)
			local parts, seen = {}, {}
			--: is(parts, List(Part)); is(seen, Set(String))
			for i, part in ipairs(chosen.parts) do
				local path = chosen_path(part.change, unsaved, seen, fail)
				if not path then return end
				parts[i] = { path = path, content = part.content }
			end
			if #parts == 0 then return fail(results.failed("nothing is chosen")) end
			save_parts(own, chosen.description, parts, fail, next_)
		end, told)
	end or nil, take_in_what_others_saved = take_in and function(told)
		return running.queued(runner, function(steps, tell)
			--: is(steps, Steps)
			--: is(tell, results.Told(repositories.Merged))
			unless_open(steps, tell, function()
				local own = results.steps()
				take_in(own, tell, function(how) became(own, how, tell) end)
			end)
		end, told)
	end or nil, undo_last = undo and function(told)
		return plain(function(steps, fail, next_) unless_unsaved(steps, fail, function() undo(results.steps(), fail, next_) end) end, told)
	end or nil, list_names = names and function(told)
		return running.queued(runner, function(steps, tell)
			--: is(steps, Steps)
			--: is(tell, results.Told(List(repositories.NamedVersion)))
			names.list(steps, tell, function(found)
				local all = {}
				--: is(all, List(repositories.NamedVersion))
				for i, one in ipairs(found) do
					all[i] = { name = one.name, version = M.version(one.found), remove = function(gone) return plain(function(_, fail, next_) names.remove(results.steps(), one.name, fail, next_) end, gone) end }
				end
				tell(results.done(all))
			end)
		end, told)
	end or nil, branches = branches and branches_of(branches) or nil, sources = sources and sources_of(sources) or nil }
end
