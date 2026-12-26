-- A folder that Jujutsu keeps the versions of.
--
--   jj_repository({ tools, program, place, folder, author }) -> a repository.Repository. The options are those of repositories.git, but for program: jj
--
-- jj sees each change of a file as soon as it is run. So a version is what it calls a commit with a new one begun after it, and what isn't saved is
-- what is in that new one.
local commands = require("linux.commands")
local folders = require("folders.folder")
local jj = require("commands.made.jj")
local json = require("web.json")
local keeping = require("repositories.keeping")
local places = require("commands.places")
local results = require("results")
local running = require("repositories.running")
local schema = require("net.schema")
local times = require("services.times")

--: Author = { name = String, address = String }
--: Options = { tools = results.Tools, program = commands.Program, place = places.Place, folder = folders.Folder, author = Author }

return function(options)
	--: is(options, Options)
	local runner = running.new({ tools = options.tools, program = options.program, place = options.place, is_busy = function() return false end,
		environment = { "JJ_USER=" .. options.author.name, "JJ_EMAIL=" .. options.author.address, "JJ_EDITOR=true" } })

	return keeping(runner, options.folder, {
		log = function(steps, from, count, fail, next_)
			running.look(runner, steps, jj.log.call({ jj.log.no_pager(), jj.log.color("never"), jj.log.no_graph(), jj.log.limit(("%d"):format(count)),
				jj.log.revision("first_ancestors(" .. (from or "@-") .. ") ~ root()"), jj.log.template('json(self) ++ "\\n"') }), fail, function(output)
				local found = {}
				--: is(found, List(keeping.Found))
				for line in output:gmatch("[^\n]+") do
					--: is(line, String)
					local fields = schema.fields((json.read(line)))
					local author, id = fields and schema.fields(fields.author), schema.text(fields and fields.commit_id)
					if not fields or not author or not id then return fail(results.failed("jj told something else than its log")) end
					found[#found + 1] = { id = id, author_name = schema.text(author.name) or "", saved_at_unix_seconds = times.seconds(schema.text(author.timestamp) or "") or 0, description = schema.text(fields.description) or "" }
				end
				next_(found)
			end)
		end,
		look = function(steps, fail, next_)
			running.look(runner, steps, jj.diff.call({ jj.diff.no_pager(), jj.diff.color("never"), jj.diff.summary() }), fail, function(output) next_(output ~= "") end)
		end,
		files = function(steps, id, fail, next_)
			running.look(runner, steps, jj.file_list.call({ jj.file_list.no_pager(), jj.file_list.color("never"), jj.file_list.revision(id), jj.file_list.template('path ++ "\\0"') }), fail, function(output)
				local all = {}
				--: is(all, List(String))
				for one in output:gmatch("([^%z]*)%z") do all[#all + 1] = one end
				next_(all)
			end)
		end,
		check = function(_, _, _, next_) next_() end,
		restore = function(steps, id, fail, next_)
			running.run(runner, steps, jj.restore.call({ jj.restore.no_pager(), jj.restore.from(id) }), fail, function() next_() end)
		end,
		save = function(steps, description, fail, next_)
			-- In one word, as jj doesn't take a value of its own that begins with "-".
			running.run(runner, steps, jj.commit.call({ jj.commit.no_pager(), jj.commit.raw("--message=" .. description) }), fail, function() next_() end)
		end,
	})
end
