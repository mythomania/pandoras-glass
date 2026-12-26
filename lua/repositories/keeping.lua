-- A repository.Repository, made of what each program does in its own way.
--
--   keeping(runner, folder, program) -> a Repository. runner: of repositories.running. folder: where the files are
--   Program: each is as running.run has it: steps, ..., fail, next
--     log(steps, from, count, fail, next): next(found): at most `count` versions, from the one with this id on and with it, or from the newest on
--     look(steps, fail, next): next(whether something isn't saved)
--     files(steps, id, fail, next): next(paths of all files in it)
--     check(steps, id, fail, next): fails if this version can't be brought back for a reason of the program's own
--     restore(steps, id, fail, next): makes the files as they were in it. The program may not write over files that no version has: that's looked for before
--     save(steps, description, fail, next)
local folders = require("folders.folder")
local repositories = require("repositories.repository")
local results = require("results")
local running = require("repositories.running")

--: local Version = repositories.Version
--: local Steps = results.Steps
--: Fail = Function({ results.Trouble }, {})
--: Found = { id = String, description = String, author_name = String, saved_at_unix_seconds = Number }
--: Program = { log = Function({ Steps, Optional(String), Number, Fail, Function({ List(Found) }, {}) }, {}), look = Function({ Steps, Fail, Function({ Boolean }, {}) }, {}), files = Function({ Steps, String, Fail, Function({ List(String) }, {}) }, {}), check = Function({ Steps, String, Fail, Function({}, {}) }, {}), restore = Function({ Steps, String, Fail, Function({}, {}) }, {}), save = Function({ Steps, String, Fail, Function({}, {}) }, {}) }

-- How many versions are told at a time.
local PART = 50

return function(runner, folder, program)
	--: is(runner, running.Runner)
	--: is(folder, folders.Folder)
	--: is(program, Program)
	local version

	local function newest(steps, told)
		--: is(steps, Steps)
		--: is(told, results.Told(Version))
		program.log(steps, nil, 1, function(trouble) told({ is = "unclear", why = "it was saved, but can't be read: " .. results.why(trouble) }) end, function(found)
			local first = found[1]
			if first then told(results.done(version(first))) else told({ is = "unclear", why = "it was saved, but isn't there" }) end
		end)
	end
	local function needs_words(description, tell, next_)
		--: is(description, String)
		--: is(tell, Fail)
		--: is(next_, Function({}, {}))
		if description:find("%z") or not description:find("%S") then return tell(results.failed("it needs a description")) end
		next_()
	end

	version = function(found)
		--: is(found, Found)
		return { description = found.description:gsub("\n+$", ""), author_name = found.author_name, saved_at_unix_seconds = found.saved_at_unix_seconds, bring_back = function(description, told)
			--: is(description, String)
			--: is(told, results.Told(Version))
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
					program.restore(own, found.id, give_up, function() program.look(own, give_up, function(is_changed)
						if not is_changed then return newest(own, tell) end
						program.save(own, description, give_up, function() newest(own, tell) end)
					end) end)
				end
				needs_words(description, tell, function() program.look(steps, tell, function(is_any)
					if is_any then return tell(results.failed("something isn't saved")) end
					program.check(steps, found.id, tell, function() program.log(steps, nil, 1, tell, function(all)
						local current = all[1] and all[1].id or ""
						program.files(steps, current, tell, function(now) program.files(steps, found.id, tell, function(wanted)
							local tracked = {}
							--: is(tracked, Set(String))
							for _, path in ipairs(now) do tracked[path] = true end
							running.clash(folder, tracked, wanted, steps, tell, function(path)
								if path then return tell(results.failed(path .. " is in the way, and in no version")) end
								change(current)
							end)
						end) end)
					end) end)
				end) end)
			end, told)
		end }
	end
	--: is_function(version, { Found }, { Version })

	-- after: the last that was told, which is where it goes on.
	local function list(after, told)
		--: is(after, Optional(String))
		--: is(told, results.Told(results.Part(Version)))
		return running.queued(runner, function(steps, tell)
			--: is(steps, Steps)
			--: is(tell, results.Told(results.Part(Version)))
			local count = after and PART + 1 or PART
			program.log(steps, after, count, tell, function(found)
				local all, last = {}, found[count]
				--: is(all, List(Version))
				for i, one in ipairs(found) do if i > 1 or not after then all[#all + 1] = version(one) end end
				tell(results.part(all, last and function(more) return list(last.id, more) end or nil))
			end)
		end, told)
	end
	--: is_function(list, { Optional(String), results.Told(results.Part(Version)) }, { results.Running })

	return { list_versions = function(told) return list(nil, told) end, save_version = function(description, told)
		return running.queued(runner, function(steps, tell)
			--: is(steps, Steps)
			--: is(tell, results.Told(Version))
			needs_words(description, tell, function() program.look(steps, tell, function(is_any)
				if not is_any then return tell(results.failed("nothing has changed")) end
				local own = results.steps()
				program.save(own, description, tell, function() newest(own, tell) end)
			end) end)
		end, told)
	end }
end
