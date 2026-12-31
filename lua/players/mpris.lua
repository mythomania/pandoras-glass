-- mpris_players(tools, bus) -> the players.player.Players on a bus of D-Bus: all programs that have a name below org.mpris.MediaPlayer2.
--
-- Programs say when something changes, but not that time goes on, and most say when somebody jumps. Those that don't say whether they can do something are
-- taken to be able to, as the specification has it for none of them. What isn't there is told as a program with less.
local bus_outcomes = require("services.bus_outcomes")
local calls = require("dbus.calls")
local live = require("dbus.mirrored_objects")
local mpris = require("dbus.made.org_mpris_MediaPlayer2")
local player_made = require("dbus.made.org_mpris_MediaPlayer2_Player")
local players = require("players.player")
local problems = require("dbus.call_errors")
local results = require("results")
local services = require("dbus.service")
local values = require("dbus.variant_values")
local wire = require("dbus.marshaling")

local PREFIX, PATH = "org.mpris.MediaPlayer2.", "/org/mpris/MediaPlayer2"
local OPTIONS = { timeout_ms = bus_outcomes.WITHIN_MS, no_start = true }
--: is(OPTIONS, services.CallOptions)
local PHASES = { Playing = "playing", Paused = "paused", Stopped = "stopped" }
--: is(PHASES, Map(String, players.Phase))
-- In what times are counted.
local PER_SECOND = 1e6

local function seconds(whole)
	--: is(whole, Optional(wire.Integer64))
	--: returns(Optional(Number))
	local number = whole and tonumber(whole)
	return number and number / PER_SECOND or nil
end

local function playing_of(all)
	--: is(all, player_made.Properties)
	--: returns(players.Playing)
	local about, artists = all.Metadata or {}, {}
	--: is(artists, List(String))
	local function text(key)
		--: is(key, String)
		--: returns(Optional(String))
		local value = values.find_value(about, key)
		local own = value and values.as_text(value)
		return own ~= "" and own or nil
	end
	local several = values.find_value(about, "xesam:artist")
	for _, one in ipairs(several and values.as_items(several) or {}) do
		local own = values.as_text(one)
		if own and own ~= "" then artists[#artists + 1] = own end
	end
	local length = values.find_value(about, "mpris:length")
	return { is_now = PHASES[all.PlaybackStatus or ""] or "stopped", title = text("xesam:title"), artist_names = artists, album = text("xesam:album"), address = text("xesam:url"),
		length_seconds = seconds(length and values.as_whole(length)), at_seconds = seconds(all.Position), volume = all.Volume }
end

return function(tools, bus)
	--: is(tools, results.EventLoop)
	--: is(bus, services.Bus)
	local function player_of(object, name, can)
		--: is(object, services.ObjectProxy)
		--: is(name, String)
		--: is(can, player_made.Properties)
		--: returns(players.Player)
		local function find(told)
			--: is(told, results.ResultCallback(players.Playing))
			--: returns(results.Operation)
			local steps = results.create_operation_sequence()
			local stopping = { stop = function() end }
			-- All at once: `follow` tells them, and that is the first thing it does.
			bus_outcomes.ask(steps, false, function(done)
				local own = player_made.follow(object, OPTIONS, function(all, problem)
					stopping.stop()
					done(all, problem)
				end)
				stopping.stop = own.stop
				return own.stop
			end, told, function(all) told(results.success(playing_of(all))) end)
			return steps.operation
		end
		local function simple(call)
			--: is(call, Function({ services.ObjectProxy, services.CallOptions, Function({ Optional(calls.EmptyReply), Optional(problems.Problem) }, {}) }, { Function({}, {}) }))
			--: returns(Function({ results.ResultCallback(results.NoValue) }, { results.Operation }))
			return function(told) return bus_outcomes.tell_done(function(done) return call(object, OPTIONS, done) end, told) end
		end
		local function jump_to(at_seconds, told)
			--: is(at_seconds, Number)
			--: is(told, results.ResultCallback(results.NoValue))
			--: returns(results.Operation)
			local steps = results.create_operation_sequence()
			bus_outcomes.ask(steps, false, function(done) return player_made.read.Metadata(object, OPTIONS, done) end, told, function(about)
				local track, length = values.find_value(about, "mpris:trackid"), values.find_value(about, "mpris:length")
				local path, long = track and values.as_text(track), seconds(length and values.as_whole(length))
				if not path then return told(results.failed("nothing is playing")) end
				-- A player ignores what is beyond the end, and says nothing.
				if at_seconds < 0 or long and at_seconds > long then return told(results.failed("it isn't that long")) end
				bus_outcomes.ask(steps, true, function(done) return player_made.call.SetPosition(object, path, math.floor(at_seconds * PER_SECOND), OPTIONS, done) end, told, function() told(results.success_without_value) end)
			end)
			return steps.operation
		end
		local function change_volume(volume, told)
			--: is(volume, Number)
			--: is(told, results.ResultCallback(results.NoValue))
			--: returns(results.Operation)
			if volume < 0 or volume > 1 then return results.deliver_later(tools, told, results.failed("a volume is from 0 to 1")) end
			return bus_outcomes.tell_done(function(done) return player_made.write.Volume(object, volume, OPTIONS, done) end, told)
		end
		local function play(told)
			--: is(told, results.ResultCallback(results.NoValue))
			--: returns(results.Operation)
			local steps = results.create_operation_sequence()
			-- Play does nothing then, and says nothing.
			bus_outcomes.ask(steps, false, function(done) return player_made.read.CanPlay(object, OPTIONS, done) end, told, function(can_play)
				if not can_play then return told(results.failed("there is nothing to play")) end
				bus_outcomes.ask(steps, true, function(done) return player_made.call.Play(object, OPTIONS, done) end, told, function() told(results.success_without_value) end)
			end)
			return steps.operation
		end
		local function follow(follower)
			--: is(follower, results.EventListener(players.Playing))
			--: returns(results.Operation)
			local steady, is_first = results.create_order_enforcing_listener(follower), true
			local own = player_made.follow(object, OPTIONS, function(all, problem)
				if not all then return steady.on_interrupted(problem and problem.text or "it no longer exists") end
				steady.on_started({ can_have_missed_events = not is_first })
				is_first = false
				steady.on_event(playing_of(all))
			end)
			local stop_jumps = player_made.hear.Seeked(object, function(signal) if signal then own.refresh() end end)
			return { cancel = function()
				own.stop()
				stop_jumps()
			end }
		end
		return { name = name, find_playing = find, play = play, pause = simple(player_made.call.Pause), stop = simple(player_made.call.Stop), skip = can.CanGoNext ~= false and simple(player_made.call.Next) or nil,
			skip_back = can.CanGoPrevious ~= false and simple(player_made.call.Previous) or nil, jump_to = can.CanSeek ~= false and jump_to or nil, change_volume = can.Volume and change_volume or nil, follow = follow }
	end

	return { list = function(told)
		--: is(told, results.ResultCallback(List(players.Player)))
		local steps, is_over = results.create_operation_sequence(), false
		steps.set_current_operation({ cancel = function()
			if is_over then return end
			is_over = true
			told({ discriminator = "stopped" })
		end })
		bus.names(function(names, problem)
			if is_over then return end
			if not names then
				is_over = true
				return told(bus_outcomes.error_result_from_problem(problem, false))
			end
			local found, all = {}, {}
			--: is(found, List(services.ObjectProxy)); is(all, List(players.Player))
			for _, one in ipairs(names) do if one.has_owner and one.name:sub(1, #PREFIX) == PREFIX then found[#found + 1] = bus.service(one.name).object(PATH) end end
			local function next_one()
				--: returns()
				local object = table.remove(found, 1)
				if not object then
					is_over = true
					return told(results.success(all))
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
			next_one()
		end)
		return steps.operation
	end }
end
