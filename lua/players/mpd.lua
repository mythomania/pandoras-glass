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
	return '"' .. text:gsub('[\\"]', "\\%0") .. '"'
end

return function(tools, reach, name)
	--: is(tools, results.Tools)
	--: is(reach, streams.Reach)
	--: is(name, String)

	-- Says these commands, one after the other, and gives what came for all of them. began: called once they are said, for what can take any time;
	-- nil: it's to be answered soon.
	local function say(steps, commands, is_change, began, fail, next_)
		--: is(steps, results.Steps)
		--: is(commands, List(String))
		--: is(is_change, Boolean)
		--: is(began, Optional(Function({}, {})))
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Answer }, {}))
		local is_over, was_said, close = false, false, function() end
		local expire = function() end
		local function finish()
			is_over = true
			tools.wake(expire, nil)
			close()
		end
		local function lost(why)
			--: is(why, String)
			if is_over then return end
			finish()
			if is_change and was_said then fail({ is = "unclear", why = why }) else fail({ is = "not now", why = why, again_in_ms = nil }) end
		end
		expire = function() lost("MPD doesn't answer") end
		if not began then tools.wake(expire, tools.now_ms() + PATIENCE_MS) end
		local cancel = reach.open(function(stream, why)
			if not stream then return lost(why or "it can't be reached") end
			local rest, answer, is_greeted = "", {}, false
			--: is(answer, Answer)
			local link = streams.link(stream, { got = function(data)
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
			end, ended = lost, sent = nil })
			close = function() link:close() end
			was_said = true
			-- As a list, all of them are done or none after the first that fails.
			link:send("command_list_begin\n" .. table.concat(commands, "\n") .. "\ncommand_list_end\n")
			if began then began() end
		end)
		steps.now({ stop = function()
			if is_over then return end
			finish()
			cancel()
			if is_change and was_said then fail({ is = "unclear", why = "it was stopped on the way" }) else fail({ is = "stopped" }) end
		end })
	end
	--: is_function(say, { results.Steps, List(String), Boolean, Optional(Function({}, {})), Function({ results.Trouble }, {}), Function({ Answer }, {}) }, {})

	local function look(steps, fail, next_)
		--: is(steps, results.Steps)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ players.Playing, Boolean }, {}))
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
	--: is_function(look, { results.Steps, Function({ results.Trouble }, {}), Function({ players.Playing, Boolean }, {}) }, {})

	local function doing(command)
		--: is(command, String)
		return function(told)
			--: is(told, results.Told(results.Nothing))
			local steps = results.steps()
			say(steps, { command }, true, nil, told, function() told(results.nothing) end)
			return steps.running
		end
	end
	--: is_function(doing, { String }, { Function({ results.Told(results.Nothing) }, { results.Running }) })

	local function find_playing(told)
		--: is(told, results.Told(players.Playing))
		local steps = results.steps()
		look(steps, told, function(playing) told(results.done(playing)) end)
		return steps.running
	end
	--: is_function(find_playing, { results.Told(players.Playing) }, { results.Running })
	local function play(told)
		--: is(told, results.Told(results.Nothing))
		local steps = results.steps()
		look(steps, told, function(_, is_any)
			if not is_any then return told(results.failed("there is nothing to play")) end
			say(steps, { "play" }, true, nil, told, function() told(results.nothing) end)
		end)
		return steps.running
	end
	--: is_function(play, { results.Told(results.Nothing) }, { results.Running })
	local function jump_to(at_seconds, told)
		--: is(at_seconds, Number)
		--: is(told, results.Told(results.Nothing))
		local steps = results.steps()
		look(steps, told, function(playing)
			local long = playing.length_seconds
			if playing.is_now == "stopped" then return told(results.failed("nothing is playing")) end
			if at_seconds < 0 or long and at_seconds > long then return told(results.failed("it isn't that long")) end
			say(steps, { ("seekcur %.3f"):format(at_seconds) }, true, nil, told, function() told(results.nothing) end)
		end)
		return steps.running
	end
	--: is_function(jump_to, { Number, results.Told(results.Nothing) }, { results.Running })
	local function change_volume(volume, told)
		--: is(volume, Number)
		--: is(told, results.Told(results.Nothing))
		if volume < 0 or volume > 1 then return results.later(tools, told, results.failed("a volume is from 0 to 1")) end
		return doing(("setvol %d"):format(math.floor(volume * 100 + 0.5)))(told)
	end
	--: is_function(change_volume, { Number, results.Told(results.Nothing) }, { results.Running })

	local function follow(follower)
		--: is(follower, results.Follower(players.Playing))
		local steady, steps, is_stopped, is_first = results.steady(follower), results.steps(), false, true
		local looking = results.steps()
		local again = function() end
		local function fail(trouble)
			--: is(trouble, results.Trouble)
			if is_stopped then return end
			steady.interrupted(results.why(trouble))
			tools.wake(again, tools.now_ms() + 1000)
		end
		again = function()
			if is_stopped then return end
			-- idle tells what changed since its connection began. So that is begun first, and nothing is missed between looking and waiting.
			say(steps, { "idle player mixer playlist" }, false, function()
				look(looking, fail, function(playing)
					if is_stopped then return end
					steady.started({ can_have_missed_some = not is_first })
					is_first = false
					steady.heard(playing)
				end)
			end, fail, function() again() end)
		end
		again()
		return { stop = function()
			is_stopped = true
			tools.wake(again, nil)
			steps.running.stop()
			looking.running.stop()
		end }
	end
	--: is_function(follow, { results.Follower(players.Playing) }, { results.Running })

	return { list = function(told)
		--: is(told, results.Told(List(players.Player)))
		local steps = results.steps()
		look(steps, told, function(playing)
			local player = { name = name, find_playing = find_playing, play = play, pause = doing("pause 1"), stop = doing("stop"), skip = doing("next"), skip_back = doing("previous"), jump_to = jump_to,
				change_volume = playing.volume and change_volume or nil, follow = follow }
			--: is(player, players.Player)
			told(results.done({ player }))
		end)
		return steps.running
	end }
end
