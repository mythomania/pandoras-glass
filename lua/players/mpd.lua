-- mpd_players(tools, reach, name) -> the players.player.Players of one MPD, which is a single Player. reach: to it, as net.streams has it. name: for people
--
-- What it plays is a queue, so skipping is always there. Each thing that is asked has a connection of its own, as one that waits for changes can't be asked anything
-- (mpd protocol, "idle"). A volume is there only if its output has one.
local players = require("players.player")
local results = require("results")
local streams = require("net.streams")

--: Answer = List({ key = String, content = String })
local PHASES = { play = "playing", pause = "paused", stop = "stopped" }
--: is(PHASES, Map(String, players.Phase))
local PATIENCE_MS = 10000

local function quoted(text)
	--: is(text, String)
	--: returns(String)
	return '"' .. text:gsub('[\\"]', "\\%0") .. '"'
end

return function(tools, reach, name)
	--: is(tools, results.EventLoop)
	--: is(reach, streams.Connector)
	--: is(name, String)

	-- Says these commands, one after the other, and gives what came for all of them. began: called once they are said, for what can take any time;
	-- nil: it's to be answered soon.
	local function say(steps, commands, is_change, began, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(commands, List(String))
		--: is(is_change, Boolean)
		--: is(began, Optional(Function({}, {})))
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Answer }, {}))
		--: returns()
		local is_over, was_said, close = false, false, function() end
		local expire = function() end
		local function finish()
			is_over = true
			tools.schedule(expire, nil)
			close()
		end
		local function lost(why)
			--: is(why, String)
			--: returns()
			if is_over then return end
			finish()
			if is_change and was_said then fail({ discriminator = "unclear", error_message = why }) else fail({ discriminator = "not now", error_message = why, retry_after_ms = nil }) end
		end
		expire = function() lost("MPD doesn't answer") end
		if not began then tools.schedule(expire, tools.now_ms() + PATIENCE_MS) end
		local cancel = reach.open(function(stream, why)
			if not stream then return lost(why or "it can't be reached") end
			local rest, answer, is_greeted = "", {}, false
			--: is(answer, Answer)
			local link = streams.link(stream, { on_data = function(data)
				rest = rest .. data
				while not is_over do
					local line, after = rest:match("^([^\n]*)\n(.*)$")
					if not line or not after then return end
					rest = after
					if not is_greeted then
						if not line:find("^OK MPD ") then return lost("this isn't MPD") end
						is_greeted = true
					elseif line == "OK" then
						finish()
						return next_(answer)
					elseif line:find("^ACK ") then
						finish()
						return fail(results.failed(line:match("^ACK %[.-%] {.-} (.*)$") or line))
					else
						local key, content = line:match("^([^:]+): (.*)$")
						if key and content then answer[#answer + 1] = { key = key, content = content } end
					end
				end
			end, on_ended = lost, on_bytes_sent = nil })
			close = function() link:close() end
			was_said = true
			-- As a list, all of them are done or none after the first that fails.
			link:send("command_list_begin\n" .. table.concat(commands, "\n") .. "\ncommand_list_end\n")
			if began then began() end
		end)
		steps.set_current_operation({ cancel = function()
			if is_over then return end
			finish()
			cancel()
			if is_change and was_said then fail({ discriminator = "unclear", error_message = "it was stopped on the way" }) else fail({ discriminator = "stopped" }) end
		end })
	end

	local function look(steps, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ players.Playing, Boolean }, {}))
		--: returns()
		say(steps, { "status", "currentsong" }, false, nil, fail, function(answer)
			local all, artists = {}, {}
			--: is(all, Map(String, String)); is(artists, List(String))
			for _, one in ipairs(answer) do
				if one.key == "Artist" then artists[#artists + 1] = one.content end
				all[one.key] = all[one.key] or one.content
			end
			local volume, file = tonumber(all.volume or ""), all.file
			next_({ is_now = PHASES[all.state or ""] or "stopped", title = all.Title or all.Name, artist_names = artists, album = all.Album, address = file, length_seconds = tonumber(all.duration or ""),
				at_seconds = tonumber(all.elapsed or ""), volume = volume and volume >= 0 and volume / 100 or nil }, (tonumber(all.playlistlength or "") or 0) > 0)
		end)
	end

	local function doing(command)
		--: is(command, String)
		--: returns(Function({ results.ResultCallback(results.NoValue) }, { results.Operation }))
		return function(told)
			--: is(told, results.ResultCallback(results.NoValue))
			local steps = results.create_operation_sequence()
			say(steps, { command }, true, nil, told, function() told(results.success_without_value) end)
			return steps.operation
		end
	end

	local function find_playing(told)
		--: is(told, results.ResultCallback(players.Playing))
		--: returns(results.Operation)
		local steps = results.create_operation_sequence()
		look(steps, told, function(playing) told(results.success(playing)) end)
		return steps.operation
	end
	local function play(told)
		--: is(told, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		local steps = results.create_operation_sequence()
		look(steps, told, function(_, is_any)
			if not is_any then return told(results.failed("there is nothing to play")) end
			say(steps, { "play" }, true, nil, told, function() told(results.success_without_value) end)
		end)
		return steps.operation
	end
	local function jump_to(at_seconds, told)
		--: is(at_seconds, Number)
		--: is(told, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		local steps = results.create_operation_sequence()
		look(steps, told, function(playing)
			local long = playing.length_seconds
			if playing.is_now == "stopped" then return told(results.failed("nothing is playing")) end
			if at_seconds < 0 or long and at_seconds > long then return told(results.failed("it isn't that long")) end
			say(steps, { ("seekcur %.3f"):format(at_seconds) }, true, nil, told, function() told(results.success_without_value) end)
		end)
		return steps.operation
	end
	local function change_volume(volume, told)
		--: is(volume, Number)
		--: is(told, results.ResultCallback(results.NoValue))
		--: returns(results.Operation)
		if volume < 0 or volume > 1 then return results.deliver_later(tools, told, results.failed("a volume is from 0 to 1")) end
		return doing(("setvol %d"):format(math.floor(volume * 100 + 0.5)))(told)
	end

	local function follow(follower)
		--: is(follower, results.EventListener(players.Playing))
		--: returns(results.Operation)
		local steady, steps, is_stopped, is_first = results.create_order_enforcing_listener(follower), results.create_operation_sequence(), false, true
		local looking = results.create_operation_sequence()
		local again = function() end
		local function fail(trouble)
			--: is(trouble, results.ErrorResult)
			--: returns()
			if is_stopped then return end
			steady.on_interrupted(results.error_message_from_result(trouble))
			tools.schedule(again, tools.now_ms() + 1000)
		end
		again = function()
			if is_stopped then return end
			-- idle tells what changed since its connection began. So that is begun first, and nothing is missed between looking and waiting.
			say(steps, { "idle player mixer playlist" }, false, function()
				look(looking, fail, function(playing)
					if is_stopped then return end
					steady.on_started({ can_have_missed_events = not is_first })
					is_first = false
					steady.on_event(playing)
				end)
			end, fail, function() again() end)
		end
		again()
		return { cancel = function()
			is_stopped = true
			tools.schedule(again, nil)
			steps.operation.cancel()
			looking.operation.cancel()
		end }
	end

	return { list = function(told)
		--: is(told, results.ResultCallback(List(players.Player)))
		local steps = results.create_operation_sequence()
		look(steps, told, function(playing)
			local player = { name = name, find_playing = find_playing, play = play, pause = doing("pause 1"), stop = doing("stop"), skip = doing("next"), skip_back = doing("previous"), jump_to = jump_to,
				change_volume = playing.volume and change_volume or nil, follow = follow }
			--: is(player, players.Player)
			told(results.success({ player }))
		end)
		return steps.operation
	end }
end
