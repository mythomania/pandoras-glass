-- A folder that git keeps the versions of.
--
--   git_repository({ tools, program, place, folder, author }) -> a repository.Repository. program: git, as linux.commands opens it. place: where to
--     run it, with write access, and folder: the same as a folder.Folder. It's the outermost of the repository. author: { name, address }
--
-- What is staged and what isn't is all the same here: a version has everything. Hooks and signing are as the repository has them set up. Of a merge
-- only the side that this folder was on is told, with the merge itself as one version.
local commands = require("linux.commands")
local folders = require("folders.folder")
local git = require("commands.made.git")
local keeping = require("repositories.keeping")
local places = require("commands.places")
local results = require("results")
local running = require("repositories.running")

--: Author = { name = String, address = String }
--: Options = { tools = results.Tools, program = commands.Program, place = places.Place, folder = folders.Folder, author = Author }

-- All files, wherever git runs.
local ALL = ":/"

local function split(text)
	--: is(text, String)
	local all = {}
	--: is(all, List(String))
	for one in text:gmatch("([^%z]*)%z") do all[#all + 1] = one end
	return all
end
--: is_function(split, { String }, { List(String) })

return function(options)
	--: is(options, Options)
	local author = options.author
	local runner = running.new({ tools = options.tools, program = options.program, place = options.place, is_busy = function(said) return said:find("%.lock': File exists") ~= nil end, environment = {
		"GIT_AUTHOR_NAME=" .. author.name, "GIT_AUTHOR_EMAIL=" .. author.address, "GIT_COMMITTER_NAME=" .. author.name, "GIT_COMMITTER_EMAIL=" .. author.address,
		"GIT_TERMINAL_PROMPT=0", "GIT_EDITOR=true", "GIT_OPTIONAL_LOCKS=0" } })

	return keeping(runner, options.folder, {
		log = function(steps, from, count, fail, next_)
			running.look(runner, steps, git.status.call({ git.status.porcelain("v2"), git.status.branch(), git.status.untracked_files("no") }), fail, function(state)
				-- Before the first commit there is no HEAD, and log would fail.
				if state:find("# branch.oid (initial)", 1, true) then return next_({}) end
				running.look(runner, steps, git.log.call({ git.log.first_parent(), git.log.max_count(count), git.log.z(), git.log.format("tformat:%H%x00%an%x00%at%x00%B"), git.log.text(from or "HEAD") }), fail, function(output)
					local fields, found = split(output), {}
					--: is(found, List(keeping.Found))
					for i = 1, #fields - 3, 4 do
						found[#found + 1] = { id = fields[i] or "", author_name = fields[i + 1] or "", saved_at_unix_seconds = tonumber(fields[i + 2] or "") or 0, description = fields[i + 3] or "" }
					end
					next_(found)
				end)
			end)
		end,
		look = function(steps, fail, next_)
			running.look(runner, steps, git.status.call({ git.status.porcelain(nil), git.status.z(), git.status.untracked_files("all") }), fail, function(output)
				for _, one in ipairs(split(output)) do
					-- In the middle of a merge: to save would take the marks of the conflict for what was meant.
					if one:find("^U. ") or one:find("^.U ") or one:find("^AA ") or one:find("^DD ") then return fail(results.failed(one:sub(4) .. " has conflicts")) end
				end
				next_(output ~= "")
			end)
		end,
		files = function(steps, id, fail, next_)
			running.look(runner, steps, git.ls_tree.call({ git.ls_tree.r(), git.ls_tree.z(), git.ls_tree.name_only(), git.ls_tree.full_tree(), git.ls_tree.text(id) }), fail, function(output) next_(split(output)) end)
		end,
		check = function(_, _, _, next_) next_() end,
		restore = function(steps, id, fail, next_)
			running.run(runner, steps, git.restore.call({ git.restore.source(id), git.restore.staged(), git.restore.worktree(), git.restore.text(ALL) }), fail, function() next_() end)
		end,
		save = function(steps, description, fail, next_)
			running.run(runner, steps, git.add.call({ git.add.all(), git.add.text(ALL) }), fail, function()
				running.run(runner, steps, git.commit.call({ git.commit.quiet(), git.commit.cleanup("verbatim"), git.commit.message(description) }), fail, function() next_() end)
			end)
		end,
	})
end
