-- mpris_players(tools, bus) -> the players.player.Players on a bus of D-Bus: all programs that have a name below org.mpris.MediaPlayer2.
--
-- Programs say when something changes, but not that time goes on, and most say when somebody jumps. Those that don't say whether they can do something are
-- taken to be able to, as the specification has it for none of them. What isn't there is told as a program with less.
local bus_outcomes = require("services.bus_outcomes")
local calls = require("dbus.calls")
local live = require("dbus.live")
local mpris = require("dbus.made.org_mpris_MediaPlayer2")
local player_made = require("dbus.made.org_mpris_MediaPlayer2_Player")
local players = require("players.player")
local problems = require("dbus.problems")
local results = require("results")
local services = require("dbus.service")
local values = require("dbus.values")
local wire = require("dbus.wire")

local PREFIX, PATH = "org.mpris.MediaPlayer2.", "/org/mpris/MediaPlayer2"
local OPTIONS = { within = bus_outcomes.WITHIN_MS, no_start = true }
--: is(OPTIONS, services.Options)
local PHASES = { Playing = "playing", Paused = "paused", Stopped = "stopped" }
--: is(PHASES, Map(String, players.Phase))
-- In what times are counted.
local PER_SECOND = 1e6

local function seconds(whole)
	--: is(whole, Optional(wire.Whole))
	local number = whole and tonumber(whole)
	return number and number / PER_SECOND or nil
end

local function playing_of(all)
	--: is(all, player_made.Properties)
	local about, artists = all.Metadata or {}, {}
	--: is(artists, List(String))
	local function text(key)
		--: is(key, String)
		local value = values.get(about, key)
		local own = value and values.as_text(value)
		return own ~= "" and own or nil
	end
	local several = values.get(about, "xesam:artist")
	for _, one in ipairs(several and values.as_items(several) or {}) do
		local own = values.as_text(one)
		if own and own ~= "" then artists[#artists + 1] = own end
	end
	local length = values.get(about, "mpris:length")
	return { is_now = PHASES[all.PlaybackStatus or ""] or "stopped", title = text("xesam:title"), artist_names = artists, album = text("xesam:album"), address = text("xesam:url"),
		length_seconds = seconds(length and values.as_whole(length)), at_seconds = seconds(all.Position), volume = all.Volume }
end
--: is_function(playing_of, { player_made.Properties }, { players.Playing })

return function(tools, bus)
	--: is(tools, results.Tools)
	--: is(bus, services.Bus)
	local function player_of(object, name, can)
		--: is(object, services.Object)
		--: is(name, String)
		--: is(can, player_made.Properties)
		local function find(told)
			--: is(told, results.Told(players.Playing))
			local steps = results.steps()
			local stopping = { stop = function() end }
			-- All at once: `follow` tells them, and that is the first thing it does.
			bus_outcomes.ask(steps, false, function(done)
				local own = player_made.follow(object, OPTIONS, function(all, problem)
					stopping.stop()
					done(all, problem)
				end)
				stopping.stop = own.stop
				return own.stop
			end, told, function(all) told(results.done(playing_of(all))) end)
			return steps.running
		end
		--: is_function(find, { results.Told(players.Playing) }, { results.Running })
		local function simple(call)
			--: is(call, Function({ services.Object, services.Options, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}) }, { Function({}, {}) }))
			return function(told) return bus_outcomes.tell_done(function(done) return call(object, OPTIONS, done) end, told) end
		end
		--: is_function(simple, { Function({ services.Object, services.Options, Function({ Optional(calls.Nothing), Optional(problems.Problem) }, {}) }, { Function({}, {}) }) }, { Function({ results.Told(results.Nothing) }, { results.Running }) })
		local function jump_to(at_seconds, told)
			--: is(at_seconds, Number)
			--: is(told, results.Told(results.Nothing))
			local steps = results.steps()
			bus_outcomes.ask(steps, false, function(done) return player_made.read.Metadata(object, OPTIONS, done) end, told, function(about)
				local track, length = values.get(about, "mpris:trackid"), values.get(about, "mpris:length")
				local path, long = track and values.as_text(track), seconds(length and values.as_whole(length))
				if not path then return told(results.failed("nothing is playing")) end
				-- A player ignores what is beyond the end, and says nothing.
				if at_seconds < 0 or long and at_seconds > long then return told(results.failed("it isn't that long")) end
				bus_outcomes.ask(steps, true, function(done) return player_made.call.SetPosition(object, path, math.floor(at_seconds * PER_SECOND), OPTIONS, done) end, told, function() told(results.nothing) end)
			end)
			return steps.running
		end
		--: is_function(jump_to, { Number, results.Told(results.Nothing) }, { results.Running })
		local function change_volume(volume, told)
			--: is(volume, Number)
			--: is(told, results.Told(results.Nothing))
			if volume < 0 or volume > 1 then return results.later(tools, told, results.failed("a volume is from 0 to 1")) end
			return bus_outcomes.tell_done(function(done) return player_made.write.Volume(object, volume, OPTIONS, done) end, told)
		end
		--: is_function(change_volume, { Number, results.Told(results.Nothing) }, { results.Running })
		local function play(told)
			--: is(told, results.Told(results.Nothing))
			local steps = results.steps()
			-- Play does nothing then, and says nothing.
			bus_outcomes.ask(steps, false, function(done) return player_made.read.CanPlay(object, OPTIONS, done) end, told, function(can_play)
				if not can_play then return told(results.failed("there is nothing to play")) end
				bus_outcomes.ask(steps, true, function(done) return player_made.call.Play(object, OPTIONS, done) end, told, function() told(results.nothing) end)
			end)
			return steps.running
		end
		--: is_function(play, { results.Told(results.Nothing) }, { results.Running })
		local function follow(follower)
			--: is(follower, results.Follower(players.Playing))
			local steady, is_first = results.steady(follower), true
			local own = player_made.follow(object, OPTIONS, function(all, problem)
				if not all then return steady.interrupted(problem and problem.text or "it no longer exists") end
				steady.started({ can_have_missed_some = not is_first })
				is_first = false
				steady.heard(playing_of(all))
			end)
			local stop_jumps = player_made.hear.Seeked(object, function(signal) if signal then own.again() end end)
			return { stop = function()
				own.stop()
				stop_jumps()
			end }
		end
		--: is_function(follow, { results.Follower(players.Playing) }, { results.Running })
		return { name = name, find_playing = find, play = play, pause = simple(player_made.call.Pause), stop = simple(player_made.call.Stop), skip = can.CanGoNext ~= false and simple(player_made.call.Next) or nil,
			skip_back = can.CanGoPrevious ~= false and simple(player_made.call.Previous) or nil, jump_to = can.CanSeek ~= false and jump_to or nil, change_volume = can.Volume and change_volume or nil, follow = follow }
	end
	--: is_function(player_of, { services.Object, String, player_made.Properties }, { players.Player })

	return { list = function(told)
		--: is(told, results.Told(List(players.Player)))
		local steps, is_over = results.steps(), false
		steps.now({ stop = function()
			if is_over then return end
			is_over = true
			told({ is = "stopped" })
		end })
		bus.names(function(names, problem)
			if is_over then return end
			if not names then
				is_over = true
				return told(bus_outcomes.trouble(problem, false))
			end
			local found, all = {}, {}
			--: is(found, List(services.Object)); is(all, List(players.Player))
			for _, one in ipairs(names) do if one.is_there and one.name:sub(1, #PREFIX) == PREFIX then found[#found + 1] = bus.service(one.name).object(PATH) end end
			local function next_one()
				local object = table.remove(found, 1)
				if not object then
					is_over = true
					return told(results.done(all))
				end
				-- One that has gone meanwhile, or hangs, isn't there for the others.
				mpris.read.Identity(object, OPTIONS, function(name)
					if is_over then return end
					local stopping, is_told = { stop = function() end }, false
					local own = player_made.follow(object, OPTIONS, function(can)
						if is_told or is_over then return end
						is_told = true
						stopping.stop()
						if can then all[#all + 1] = player_of(object, name or object.service:sub(#PREFIX + 1), can) end
						next_one()
					end)
					stopping.stop = own.stop
				end)
			end
			--: is_function(next_one, {}, {})
			next_one()
		end)
		return steps.running
	end }
end
