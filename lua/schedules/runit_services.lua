-- runit_services({ tools, program, place, folder }) -> the schedules.service.Services that a runsvdir of runit looks after. program: sv, as linux.commands opens it. place: the folder
-- that runsvdir looks at, and folder: the same as a folder.Folder. Services that are links to elsewhere aren't told
--
-- runit starts whatever ends anew a second later, for ever: nothing ever is "failed", and one that breaks all the time is "running" or "waits to try again". Nobody counts how often it ended or says why,
-- and a state says so. runsv(8) hands both to a program `finish` in the folder of the service, if there is one: whoever wants to know has it write them down. at_start is a file `down` in the
-- folder of the service. A service whose runsv doesn't run, or that isn't there yet, can't be asked.
-- follow: runsv(8) writes how the service is into `supervise/status` in the folder of the service whenever that changes, and the service is asked again then. It's
-- interrupted where that folder isn't there or can't be followed, and doesn't begin by itself again.
local commands = require("commands.process_runner")
local folders = require("folders.folder")
local places = require("commands.path_capabilities")
local results = require("results")
local schedules = require("schedules.service")
local sv = require("commands.made.sv")

local EventLoopWithUnixTime = {} --: is_interface(EventLoopWithUnixTime)
function EventLoopWithUnixTime.now_ms()
	--: returns(Number)
end
function EventLoopWithUnixTime.schedule(scheduled_callback, callback_time_ms)
	--: is(scheduled_callback, Function({}, {}))
	--: is(callback_time_ms, Optional(Number))
	--: returns()
end
function EventLoopWithUnixTime.now_unix_seconds()
	--: returns(Number)
end
--: extends(EventLoopWithUnixTime, results.EventLoop)
--: Options = { event_loop = EventLoopWithUnixTime, program = commands.Program, service_folder_location = places.PathCapability, folder = folders.Folder }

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
	--: returns(schedules.Services)
	local tools, folder = options.event_loop, options.folder

	-- It says everything on its standard output, also what went wrong.
	local function say(steps, what, name, is_change, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(what, String)
		--: is(name, String)
		--: is(is_change, Boolean)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ String }, {}))
		--: returns()
		local said = {} --: is(said, List(String))
		local function hear(bytes) said[#said + 1] = bytes end
		local own, why = options.program:run(sv.itself.call({ sv.itself.w(tostring(PATIENCE_SECONDS)), sv.itself.text(what), sv.itself.text(name) }),
			{ process_working_directory = options.service_folder_location, environment = { "SVDIR=" .. options.service_folder_location.path }, accepts_input = nil, allows_network = nil, records_file_changes = nil }, { on_output = hear, on_stderr = hear, on_exit = function(ending)
				local text = table.concat(said):gsub("%s+$", "")
				if ending.process_exit_code == 0 then return next_(text) end
				if is_change and (not ending.process_exit_code or text:find("^timeout:")) then return fail({ discriminator = "unclear", error_message = "it was told to, but hasn't yet" }) end
				if ending.was_stopped then return fail({ discriminator = "stopped" }) end
				-- What nobody looks after now can be looked after later.
				if text:find("runsv not running", 1, true) or text:find("unable to open supervise", 1, true) then return fail({ discriminator = "not now", error_message = "runsv doesn't look after it", retry_after_ms = nil }) end
				fail(results.failed(text ~= "" and text or "sv returned no message"))
			end })
		if not own then return fail(results.failed(why or "sv can't be started")) end
		steps.set_current_operation({ cancel = function() own:stop() end })
	end

	-- "run: NAME: (pid 5) 7s, normally down, got TERM", "down: NAME: 7s, normally up, want up", "finish: NAME: ..."; with a log service, that comes after ";".
	local function look(steps, name, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(name, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ schedules.ServiceState }, {}))
		--: returns()
		say(steps, "status", name, false, fail, function(text)
			local own = text:match("^[^;]*") or ""
			local what, seconds = own:match("^(%l+): "), own:match(" (%d+)s")
			local now = "stopped" --: is(now, schedules.Phase)
			if what == "run" then now = (own:find("want down", 1, true) or own:find("got TERM", 1, true)) and "ending" or "running"
			elseif what == "finish" then now = "ending"
			elseif own:find("want up", 1, true) then now = "waits to try again"
			elseif what ~= "down" then return fail(results.failed(text)) end
			next_({ is_now = now, why = now == "waits to try again" and "it ended, and runit doesn't say why" or nil, since_unix_seconds = seconds and tools.now_unix_seconds() - (tonumber(seconds) or 0), failures = { discriminator = "nobody counts" } })
		end)
	end

	local function service_of(name, own_folder)
		--: is(name, String)
		--: is(own_folder, folders.Folder)
		--: returns(schedules.Service)
		-- For a moment after sv says that it's done, it can still be on the way.
		local function change(what, wanted, told)
			--: is(what, String)
			--: is(wanted, schedules.Phase)
			--: is(told, results.ResultCallback(results.NoValue))
			--: returns(results.Operation)
			local steps = results.create_operation_sequence()
			local again, is_over = function() end, false
			local function finish(result)
				--: is(result, results.Result(results.NoValue))
				--: returns()
				if is_over then return end
				is_over = true
				tools.schedule(again, nil)
				told(result)
			end
			local last = nil --: is(last, Optional(Number))
			again = function()
				look(steps, name, finish, function(state)
					if state.is_now == wanted then return finish(results.success_without_value) end
					local now = tools.now_ms()
					local ends = last or now + SETTLED_MS
					last = ends
					if now > ends then return finish(results.failed(wanted == "running" and "it ends again at once" or "it doesn't end")) end
					tools.schedule(again, tools.now_ms() + 20)
				end)
			end
			say(steps, what, name, true, finish, function() again() end)
			return { cancel = function()
				if is_over then return end
				steps.operation.cancel()
				finish({ discriminator = "unclear", error_message = "it was told to, and nobody waits for it any more" })
			end }
		end
		local function find_down(steps, fail, next_)
			--: is(steps, results.OperationSequence)
			--: is(fail, Function({ results.ErrorResult }, {}))
			--: is(next_, Function({ Optional(folders.Entry) }, {}))
			--: returns()
			steps.set_current_operation(results.list_all_ignoring_data_losses(own_folder.list, function(listed)
				--: is(listed, results.Result(List(folders.Entry)))
				if listed.discriminator ~= "done" then return fail(listed) end
				for _, one in ipairs(listed.value) do if one.name == DOWN then return next_(one) end end
				next_(nil)
			end))
		end
		local own = { name = name, about = nil, find_state = function(told)
			local steps = results.create_operation_sequence()
			look(steps, name, told, function(state) told(results.success(state)) end)
			return steps.operation
		end, start = function(told) return change("start", "running", told) end, stop = function(told) return change("stop", "stopped", told) end, restart = function(told) return change("restart", "running", told) end, at_start = { find_whether = function(told)
			local steps = results.create_operation_sequence()
			find_down(steps, told, function(down) told(results.success(down == nil)) end)
			return steps.operation
		end, change = function(whether, told)
			--: is(whether, Boolean)
			--: is(told, results.ResultCallback(results.NoValue))
			local steps = results.create_operation_sequence()
			find_down(steps, told, function(down)
				if whether == (down == nil) then return told(results.success_without_value) end
				if not down then
					local add_file = own_folder.add_file
					if not add_file then return told(results.failed("nothing can be written there")) end
					return steps.set_current_operation(add_file({ name = DOWN, content = "" }, function(added)
						if added.discriminator == "done" then told(results.success_without_value) else told(added) end
					end))
				end
				if down.discriminator == "folder" then return told(results.failed("`down` is a folder here")) end
				local remove = down.remove
				if not remove then return told(results.failed("nothing can be removed there")) end
				steps.set_current_operation(remove(told))
			end)
			return steps.operation
		end }, follow = function(follower)
			--: is(follower, results.EventListener(schedules.ServiceState))
			local steady, steps = results.create_order_enforcing_listener(follower), results.create_operation_sequence()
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
					steady.on_interrupted(results.error_message_from_result(trouble))
					if is_wanted then
						is_wanted = false
						ask()
					end
				end, function(state)
					is_looking = false
					if is_stopped then return end
					steady.on_started({ can_have_missed_events = false })
					if state.is_now ~= last then
						last = state.is_now
						steady.on_event(state)
					end
					if is_wanted then
						is_wanted = false
						ask()
					end
				end)
			end
			local following = nil --: is(following, Optional(results.Operation))
			steps.set_current_operation(own_folder.find_entry_by_name(SUPERVISE, function(found)
				if is_stopped then return end
				local entry = found.discriminator == "done" and found.value or nil
				local subscribe_to_changes = entry and entry.discriminator == "folder" and entry.subscribe_to_changes or nil
				if not subscribe_to_changes then return steady.on_interrupted("runsv doesn't look after it") end
				following = subscribe_to_changes({ on_started = function() ask() end, on_interrupted = function(why) steady.on_interrupted(why) end, on_event = function(changed)
					-- Asking opens files there too, which must not make it ask again.
					if changed == STATUS then ask() end
				end })
			end))
			return { cancel = function()
				is_stopped = true
				steps.operation.cancel()
				local own_following = following
				if own_following then own_following.cancel() end
			end }
		end }
		--: is(own, schedules.Service)
		return own
	end

	return { list = function(told)
		--: is(told, results.ResultCallback(List(schedules.Service)))
		return results.list_all_ignoring_data_losses(folder.list, function(listed)
			--: is(listed, results.Result(List(folders.Entry)))
			if listed.discriminator ~= "done" then return told(listed) end
			local all = {} --: is(all, List(schedules.Service))
			-- runsvdir(8) leaves out what begins with a dot.
			for _, one in ipairs(listed.value) do
				if one.discriminator == "folder" then
					if not one.name:find("^%.") then all[#all + 1] = service_of(one.name, one) end
				else end
			end
			table.sort(all, function(a, b) return a.name < b.name end)
			told(results.success(all))
		end)
	end }
end

return new
