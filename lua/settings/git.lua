-- git_settings({ tools, program, place, environment, is_repository }) -> the setting.Settings of git, in a place. program: git, as linux.commands opens it. place: where to run it.
--   environment: what it needs to find its files, such as "HOME=..." or "GIT_CONFIG_GLOBAL=...". is_repository: whether place is in one, which has settings of its own
--
-- Git says neither what a setting can be nor what it is if nobody set it, so `allowed` is "anything", a value is a text as it's written, and the default isn't known. Nor does it
-- say whether a setting can have several values: one that has several in a place is told as "texts". With included files, what is in them can be seen but not changed here.
local git = require("commands.made.git")
local commands = require("commands.process_runner")
local places = require("commands.path_capabilities")
local results = require("results")
local running = require("repositories.command_queue")
local settings = require("settings.setting")

--: Options = { tools = results.EventLoop, program = commands.Program, place = places.PathCapability, environment = List(String), is_repository = Boolean }
--: Entry = { scope = String, name = String, content = String }
--: Level = { scope = String, name = String, option = Function({}, { git.OfGitConfig }) }

return function(options)
	--: is(options, Options)
	local tools = options.tools
	-- lockfile.c, unable_to_lock_message; config.c
	local runner = running.new({ event_loop = tools, program = options.program, working_directory = options.place, environment = options.environment,
		is_busy_message = function(said) return said:find("could not lock config file", 1, true) ~= nil and said:find("File exists", 1, true) ~= nil end })

	-- The one that counts most first.
	local levels = {} --: is(levels, List(Level))
	if options.is_repository then levels[1] = { scope = "local", name = "for this repository", option = git.config.local_ } end
	local own_level = { scope = "global", name = "for this person", option = git.config.global } --: is(own_level, Level)
	levels[#levels + 1] = own_level
	levels[#levels + 1] = { scope = "system", name = "for everybody on this computer", option = git.config.system }

	local function read(steps, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ List(Entry) }, {}))
		--: returns()
		running.run_read_only(runner, steps, git.config.call({ git.config.list(), git.config.show_scope(), git.config.null() }), fail, function(output)
			local all, scope = {}, nil
			--: is(all, List(Entry)); is(scope, Optional(String))
			for part in output:gmatch("([^%z]*)%z") do
				if not scope then scope = part
				else
					local name, content = part:match("^([^\n]*)\n(.*)$")
					-- Without "=" it's yes.
					all[#all + 1] = { scope = scope, name = name or part, content = content or "true" }
					scope = nil
				end
			end
			next_(all)
		end)
	end

	-- The section and the last part of a name are the same in capitals or not.
	local function known_as(name)
		--: is(name, String)
		--: returns(String)
		local section, middle, last = name:match("^([^.]*)(.*)%.([^.]*)$")
		return section and middle and last and section:lower() .. middle .. "." .. last:lower() or name
	end
	local function value_of(all)
		--: is(all, List(String))
		--: returns(Optional(settings.Value))
		local first = all[1]
		if not first then return nil end
		if #all == 1 then return { discriminator = "text", text = first } end
		return { discriminator = "texts", texts = all }
	end
	local function find_all(all, scope, name)
		--: is(all, List(Entry))
		--: is(scope, String)
		--: is(name, String)
		--: returns(List(String))
		local out = {} --: is(out, List(String))
		for _, one in ipairs(all) do if one.scope == scope and one.name == name then out[#out + 1] = one.content end end
		return out
	end

	local function written(value)
		--: is(value, settings.Value)
		--: returns(List(String))
		if value.discriminator == "texts" then return value.texts
		elseif value.discriminator == "text" then return { value.text }
		elseif value.discriminator == "yes or no" then return { value.yes and "true" or "false" }
		elseif value.discriminator == "number" then return { ("%.17g"):format(value.number) }
		else return { value.written } end
	end

	local function setting_of(called)
		--: is(called, String)
		--: returns(settings.Setting)
		local name = known_as(called)
		-- Git reads them each time it's run.
		local function told_of(level, all)
			--: is(level, Level)
			--: is(all, List(Entry))
			--: returns(results.Success(settings.Changed))
			local is_overruled = false
			for _, one in ipairs(levels) do
				if one.scope == level.scope then break end
				is_overruled = is_overruled or #find_all(all, one.scope, name) > 0
			end
			return settings.create_change_result("now", is_overruled)
		end
		local function forget_at(level)
			--: is(level, Level)
			--: returns(Function({ results.ResultCallback(settings.Changed) }, { results.Operation }))
			return function(told)
				--: is(told, results.ResultCallback(settings.Changed))
				return running.queued(runner, function(steps, told_)
					read(steps, told_, function(all)
						if #find_all(all, level.scope, name) == 0 then return told_(told_of(level, all)) end
						running.run(runner, steps, git.config.call({ level.option(), git.config.unset_all({ called }) }), told_, function() told_(told_of(level, all)) end)
					end)
				end, told)
			end
		end
		local function change_at(level)
			--: is(level, Level)
			--: returns(Function({ settings.Value, results.ResultCallback(settings.Changed) }, { results.Operation }))
			return function(value, told)
				--: is(value, settings.Value)
				--: is(told, results.ResultCallback(settings.Changed))
				local texts = written(value)
				if #texts == 0 then return forget_at(level)(told) end
				return running.queued(runner, function(steps, told_)
					read(steps, told_, function(all)
						--: is(all, List(Entry))
						local at = 0
						local function next_text()
							--: returns()
							at = at + 1
							local text = texts[at]
							if not text then return told_(told_of(level, all)) end
							local call = at == 1 and git.config.call({ level.option(), git.config.replace_all(), git.config.text(called), git.config.raw(text) }) or git.config.call({ level.option(), git.config.add(called, text) })
							running.run(runner, steps, call, function(trouble)
								if at > 1 and trouble.discriminator == "failed" then return told_(results.failed(("only the first %d were set: %s"):format(at - 1, trouble.error_message))) end
								told_(trouble)
							end, function() next_text() end)
						end
						next_text()
					end)
				end, told)
			end
		end
		return { name = called, about = nil, allowed = { discriminator = "anything" }, find_state = function(told)
			--: is(told, results.ResultCallback(settings.State))
			return running.queued(runner, function(steps, told_)
				read(steps, told_, function(all)
					--: is(all, List(Entry))
					local own, first = {}, nil
					--: is(own, List(settings.Place)); is(first, Optional(settings.Place))
					local last = nil
					--: is(last, Optional(String))
					local is_several = false
					for _, one in ipairs(all) do if one.name == name then last = one.content end end
					local everywhere = {} --: is(everywhere, List(String))
					for i, level in ipairs(levels) do
						local texts = find_all(all, level.scope, name)
						is_several = is_several or #texts > 1
						own[i] = { name = level.name, value = value_of(texts), change = change_at(level), forget = #texts > 0 and forget_at(level) or nil }
						if #texts > 0 then first = first or own[i] end
					end
					for _, one in ipairs(all) do if one.name == name then everywhere[#everywhere + 1] = one.content end end
					local in_effect = nil
					--: is(in_effect, Optional(settings.Value))
					if is_several then in_effect = value_of(everywhere) elseif last then in_effect = { discriminator = "text", text = last } end
					local state = { in_effect = in_effect, default = nil, places = own, comes_from = first, waits_for = nil } --: is(state, settings.State)
					told_(results.success(state))
				end)
			end, told)
		end, change = change_at(own_level), reset = forget_at(own_level), follow = nil }
	end

	return { list = function(told)
		--: is(told, results.ResultCallback(results.ListPage(settings.Setting)))
		return running.queued(runner, function(steps, told_)
			running.run_read_only(runner, steps, git.help.call({ git.help.config() }), told_, function(known)
				read(steps, told_, function(all)
					--: is(all, List(Entry))
					local names, is_there = {}, {}
					--: is(names, List(settings.Setting)); is(is_there, Set(String))
					local function add(name)
						--: is(name, String)
						--: returns()
						if is_there[known_as(name)] then return end
						is_there[known_as(name)] = true
						names[#names + 1] = setting_of(name)
					end
					for name in known:gmatch("[^\n]+") do
						-- "branch.<name>.remote" stands for many.
						if name:find("^%a[%w.-]*%.[%w-]+$") then add(name) end
					end
					for _, one in ipairs(all) do add(one.name) end
					told_(results.success_with_list_page(names, nil))
				end)
			end)
		end, told)
	end }
end
