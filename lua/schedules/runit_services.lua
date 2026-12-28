-- runit_services({ tools, program, place, folder }) -> the schedules.service.Services that a runsvdir of runit looks after. program: sv, as linux.commands opens it. place: the folder
-- that runsvdir looks at, and folder: the same as a folder.Folder. Services that are links to elsewhere aren't told
--
-- runit starts whatever ends anew a second later, for ever: nothing ever is "failed", and one that breaks all the time is "running" or "waits to try again". Nobody counts how often it ended or says why,
-- and a state says so. runsv(8) hands both to a program `finish` in the folder of the service, if there is one: whoever wants to know has it write them down. at_start is a file `down` in the
-- folder of the service. A service whose runsv doesn't run, or that isn't there yet, can't be asked.
-- follow: runsv(8) writes how the service is into `supervise/status` in the folder of the service whenever that changes, and the service is asked again then. It's
-- interrupted where that folder isn't there or can't be followed, and doesn't begin by itself again.
local commands = require("commands.running")
local folders = require("folders.folder")
local places = require("commands.places")
local results = require("results")
local schedules = require("schedules.service")
local sv = require("commands.made.sv")

--: Tools = { now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), unix_time = Function({}, { Number }) }
--: extends(Tools, results.Tools)
--: Options = { tools = Tools, program = commands.Program, place = places.Place, folder = folders.Folder }

local DOWN = "down"
local SUPERVISE = "supervise"
-- runsv writes it as another file and gives that this name.
local STATUS = "status"
-- How long sv waits for what it was asked to do before it says how things are.
local PATIENCE_SECONDS = 60
-- runsv waits a second before it starts something again.
local SETTLED_MS = 3000

local function new(options)
	--: is(options, Options)
	local tools, folder = options.tools, options.folder

	-- It says everything on its standard output, also what went wrong.
	local function say(steps, what, name, is_change, fail, next_)
		--: is(steps, results.Steps)
		--: is(what, String)
		--: is(name, String)
		--: is(is_change, Boolean)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ String }, {}))
		local said = {} --: is(said, List(String))
		local function hear(bytes) said[#said + 1] = bytes end
		local own, why = options.program:run(sv.itself.call({ sv.itself.w(tostring(PATIENCE_SECONDS)), sv.itself.text(what), sv.itself.text(name) }),
			{ directory = options.place, environment = { "SVDIR=" .. options.place.path }, input = nil, network = nil, notes_files = nil }, { output = hear, said = hear, ended = function(ending)
				local text = table.concat(said):gsub("%s+$", "")
				if ending.code == 0 then return next_(text) end
				if is_change and (not ending.code or text:find("^timeout:")) then return fail({ is = "unclear", why = "it was told to, but hasn't yet" }) end
				if ending.stopped then return fail({ is = "stopped" }) end
				-- What nobody looks after now can be looked after later.
				if text:find("runsv not running", 1, true) or text:find("unable to open supervise", 1, true) then return fail({ is = "not now", why = "runsv doesn't look after it", again_in_ms = nil }) end
				fail(results.failed(text ~= "" and text or "sv returned no message"))
			end })
		if not own then return fail(results.failed(why or "sv can't be started")) end
		steps.now({ stop = function() own:stop() end })
	end
	--: is_function(say, { results.Steps, String, String, Boolean, Function({ results.Trouble }, {}), Function({ String }, {}) }, {})

	-- "run: NAME: (pid 5) 7s, normally down, got TERM", "down: NAME: 7s, normally up, want up", "finish: NAME: ..."; with a log service, that comes after ";".
	local function look(steps, name, fail, next_)
		--: is(steps, results.Steps)
		--: is(name, String)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ schedules.ServiceState }, {}))
		say(steps, "status", name, false, fail, function(text)
			local own = text:match("^[^;]*") or ""
			local what, seconds = own:match("^(%l+): "), own:match(" (%d+)s")
			local now = "stopped" --: is(now, schedules.Phase)
			if what == "run" then now = (own:find("want down", 1, true) or own:find("got TERM", 1, true)) and "ending" or "running"
			elseif what == "finish" then now = "ending"
			elseif own:find("want up", 1, true) then now = "waits to try again"
			elseif what ~= "down" then return fail(results.failed(text)) end
			next_({ is_now = now, why = now == "waits to try again" and "it ended, and runit doesn't say why" or nil, since_unix_seconds = seconds and tools.unix_time() - (tonumber(seconds) or 0), failures = { is = "nobody counts" } })
		end)
	end
	--: is_function(look, { results.Steps, String, Function({ results.Trouble }, {}), Function({ schedules.ServiceState }, {}) }, {})

	local function service_of(name, own_folder)
		--: is(name, String)
		--: is(own_folder, folders.Folder)
		-- For a moment after sv says that it's done, it can still be on the way.
		local function change(what, wanted, told)
			--: is(what, String)
			--: is(wanted, schedules.Phase)
			--: is(told, results.Told(results.Nothing))
			local steps = results.steps()
			local again, is_over = function() end, false
			local function finish(result)
				--: is(result, results.Result(results.Nothing))
				if is_over then return end
				is_over = true
				tools.wake(again, nil)
				told(result)
			end
			--: is_function(finish, { results.Result(results.Nothing) }, {})
			local last = nil --: is(last, Optional(Number))
			again = function()
				look(steps, name, finish, function(state)
					if state.is_now == wanted then return finish(results.nothing) end
					local now = tools.now_ms()
					local ends = last or now + SETTLED_MS
					last = ends
					if now > ends then return finish(results.failed(wanted == "running" and "it ends again at once" or "it doesn't end")) end
					tools.wake(again, tools.now_ms() + 20)
				end)
			end
			say(steps, what, name, true, finish, function() again() end)
			return { stop = function()
				if is_over then return end
				steps.running.stop()
				finish({ is = "unclear", why = "it was told to, and nobody waits for it any more" })
			end }
		end
		--: is_function(change, { String, schedules.Phase, results.Told(results.Nothing) }, { results.Running })
		local function find_down(steps, fail, next_)
			--: is(steps, results.Steps)
			--: is(fail, Function({ results.Trouble }, {}))
			--: is(next_, Function({ Optional(folders.Entry) }, {}))
			steps.now(results.list_all(own_folder.list, function(listed)
				--: is(listed, results.Result(List(folders.Entry)))
				if listed.is ~= "done" then return fail(listed) end
				for _, one in ipairs(listed.value) do if one.name == DOWN then return next_(one) end end
				next_(nil)
			end))
		end
		--: is_function(find_down, { results.Steps, Function({ results.Trouble }, {}), Function({ Optional(folders.Entry) }, {}) }, {})
		local own = { name = name, about = nil, find_state = function(told)
			local steps = results.steps()
			look(steps, name, told, function(state) told(results.done(state)) end)
			return steps.running
		end, start = function(told) return change("start", "running", told) end, stop = function(told) return change("stop", "stopped", told) end, restart = function(told) return change("restart", "running", told) end, at_start = { find_whether = function(told)
			local steps = results.steps()
			find_down(steps, told, function(down) told(results.done(down == nil)) end)
			return steps.running
		end, change = function(whether, told)
			--: is(whether, Boolean)
			--: is(told, results.Told(results.Nothing))
			local steps = results.steps()
			find_down(steps, told, function(down)
				if whether == (down == nil) then return told(results.nothing) end
				if not down then
					local add_file = own_folder.add_file
					if not add_file then return told(results.failed("nothing can be written there")) end
					return steps.now(add_file({ name = DOWN, content = "" }, function(added)
						if added.is == "done" then told(results.nothing) else told(added) end
					end))
				end
				if down.is == "folder" then return told(results.failed("`down` is a folder here")) end
				local remove = down.remove
				if not remove then return told(results.failed("nothing can be removed there")) end
				steps.now(remove(told))
			end)
			return steps.running
		end }, follow = function(follower)
			--: is(follower, results.Follower(schedules.ServiceState))
			local steady, steps = results.steady(follower), results.steps()
			local is_stopped, is_looking, is_wanted = false, false, false
			local last = nil --: is(last, Optional(schedules.Phase))
			local ask = function() end
			-- One program at a time, however often the folder changes.
			ask = function()
				if is_stopped then return end
				if is_looking then
					is_wanted = true
					return
				end
				is_looking = true
				look(steps, name, function(trouble)
					is_looking, last = false, nil
					if is_stopped then return end
					steady.interrupted(results.why(trouble))
					if is_wanted then
						is_wanted = false
						ask()
					end
				end, function(state)
					is_looking = false
					if is_stopped then return end
					steady.started({ can_have_missed_some = false })
					if state.is_now ~= last then
						last = state.is_now
						steady.heard(state)
					end
					if is_wanted then
						is_wanted = false
						ask()
					end
				end)
			end
			local following = nil --: is(following, Optional(results.Running))
			steps.now(own_folder.find_one(SUPERVISE, function(found)
				if is_stopped then return end
				local entry = found.is == "done" and found.value or nil
				local follow_changes = entry and entry.is == "folder" and entry.follow_changes or nil
				if not follow_changes then return steady.interrupted("runsv doesn't look after it") end
				following = follow_changes({ started = function() ask() end, interrupted = function(why) steady.interrupted(why) end, heard = function(changed)
					-- Asking opens files there too, which must not make it ask again.
					if changed == STATUS then ask() end
				end })
			end))
			return { stop = function()
				is_stopped = true
				steps.running.stop()
				local own_following = following
				if own_following then own_following.stop() end
			end }
		end }
		--: is(own, schedules.Service)
		return own
	end
	--: is_function(service_of, { String, folders.Folder }, { schedules.Service })

	return { list = function(told)
		--: is(told, results.Told(List(schedules.Service)))
		return results.list_all(folder.list, function(listed)
			--: is(listed, results.Result(List(folders.Entry)))
			if listed.is ~= "done" then return told(listed) end
			local all = {} --: is(all, List(schedules.Service))
			-- runsvdir(8) leaves out what begins with a dot.
			for _, one in ipairs(listed.value) do
				if one.is == "folder" then
					if not one.name:find("^%.") then all[#all + 1] = service_of(one.name, one) end
				else end
			end
			table.sort(all, function(a, b) return a.name < b.name end)
			told(results.done(all))
		end)
	end }
end
--: is_function(new, { Options }, { schedules.Services })

return new
