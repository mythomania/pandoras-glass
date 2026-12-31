-- Connections that a person made, remembered by what their two ends are and not by which stream it was, and made again when both are there: a server
-- forgets a connection with either end, and a program's sound ends whenever it is restarted or stops playing.
--
--   identity_of(thing, graph) -> what is remembered of a thing. fits(identity, thing) -> whether a thing is one that was meant
--   keeper(opts) -> a audio_io.connection_keeper.ConnectionStore, close. opts: graph: a audio_io.sound_graph.SoundGraph. tools: results.Tools. read() -> what was kept. write(all): keeps it for the next start.
--       close(): it follows nothing from then on
--
-- It follows the graph only while something is remembered. Every giver that fits is connected, so with two instances of a program both are. Of the takers that
-- fit, one for each process gets it: a program can have several streams for the same recording (Discord has one "game capture" for each thing it shares), which it
-- mixes, so more than one would make it louder. A pair of things is
-- looked at once for as long as both exist: one that a person disconnects stays so until one of the two is new, which it is after its program started its sound again.
local results = require("results")
local connection_keeper = require("audio_io.connection_keeper")
local sound_graph = require("audio_io.sound_graph")

--: local Thing = sound_graph.Thing
--: local Identity = connection_keeper.Identity
--: local Remembered = connection_keeper.SavedConnection
--: local Looked = connection_keeper.Looked
--: local Remembering = connection_keeper.Remembering
--: local Changed = connection_keeper.Changed
--: local Keeper = connection_keeper.ConnectionStore
--: Options = {
--:   graph = sound_graph.SoundGraph,
--:   event_loop = results.EventLoop,
--:   read = Function({}, { List(Remembered) }),
--:   write = Function({ List(Remembered) }, {}),
--: }

local M = {}

local function application_of(thing)
	--: is(thing, Thing)
	--: returns(String)
	-- The file is the last choice: many programs are started from the same one, such as an interpreter or Wine.
	return thing.endpoint_type == "program" and (thing.application_id or thing.name == "" and thing.program_file) or thing.name
end

function M.identity_of(thing, graph)
	--: is(thing, Thing); is(graph, sound_graph.Graph)
	--: returns(Identity)
	local application, has_others = application_of(thing), false
	for _, other in ipairs(graph.endpoints) do
		if other.key ~= thing.key and other.is_source == thing.is_source and other.endpoint_type == thing.endpoint_type and application_of(other) == application then has_others = true end
	end
	local identity = { is_source = thing.is_source, endpoint_type = thing.endpoint_type, application = application, stream_description = has_others and thing.stream_description or nil, program_file = thing.program_file, icon_name = thing.icon_name, last_stream_description = thing.stream_description } --: is(identity, Identity)
	return identity
end

function M.fits(identity, thing)
	--: is(identity, Identity); is(thing, Thing)
	--: returns(Boolean)
	return thing.is_source == identity.is_source and thing.endpoint_type == identity.endpoint_type and application_of(thing) == identity.application and (identity.stream_description == nil or identity.stream_description == thing.stream_description)
end

local function is_same(a, b)
	--: is(a, Identity); is(b, Identity)
	--: returns(Boolean)
	return a.is_source == b.is_source and a.endpoint_type == b.endpoint_type and a.application == b.application and a.stream_description == b.stream_description
end

function M.create_connection_store(opts)
	--: is(opts, Options)
	--: returns(Keeper, Function({}, {}))
	local graph, all = opts.graph, opts.read()
	local following = nil --: is(following, Optional(results.Operation))
	-- The pairs of keys that were looked at, connected or not.
	local handled = {} --: is(handled, Set(String))
	local is_closed = false

	local function apply(now)
		--: is(now, sound_graph.Graph)
		--: returns()
		local connected, live = {}, {} --: is(connected, Set(String)); is(live, Set(String))
		for _, line in ipairs(now.lines) do connected[line.source_key .. ">" .. line.destination_key] = true end
		for _, one in ipairs(all) do
			for _, giver in ipairs(now.endpoints) do
				if not M.fits(one.source, giver) then continue end
				-- By the taker's process, or all as one where none is known: whether any of its things that fit has this giver or was looked at with it, and the first one.
				local served, first = {}, {} --: is(served, Map(Number, Boolean)); is(first, Map(Number, Thing))
				for _, taker in ipairs(now.endpoints) do
					if not M.fits(one.destination, taker) then continue end
					local pair, process = giver.key .. ">" .. taker.key, taker.process_number or 0
					live[pair] = true
					served[process] = served[process] or handled[pair] == true or connected[pair] == true
					local before = first[process]
					if not before or taker.key < before.key then first[process] = taker end
				end
				for process, taker in pairs(first) do
					if not served[process] then graph.connect({ source_key = giver.key, destination_key = taker.key }, function() end) end
				end
			end
		end
		handled = live
	end
	local function look()
		if is_closed or #all == 0 then return end
		graph.read_graph(function(looked)
			-- A server that isn't there is looked at again when the following starts anew.
			if looked.discriminator ~= "done" or is_closed then return end
			apply(looked.value)
		end)
	end
	local function follow()
		if following or is_closed or #all == 0 then return end
		following = graph.follow({ on_started = look, on_event = look, on_interrupted = function() handled = {} end })
	end
	local function rest()
		local running = following
		if running and #all == 0 then
			running.cancel()
			following = nil
		end
	end
	follow()

	local followers = {} --: is(followers, Set(results.EventListener(Changed)))
	local function tell()
		--: returns()
		local all_now = {} --: is(all_now, List(results.EventListener(Changed)))
		for follower in pairs(followers) do all_now[#all_now + 1] = follower end
		for _, follower in ipairs(all_now) do if followers[follower] then follower.on_event({}) end end
	end
	local function has(new)
		--: is(new, Remembered)
		--: returns(Boolean)
		for _, one in ipairs(all) do if is_same(one.source, new.source) and is_same(one.destination, new.destination) then return true end end
		return false
	end
	local function fitting(things)
		--: is(things, List(Thing))
		--: returns(Looked)
		local looked = { remembered = {} } --: is(looked, Looked)
		for i, one in ipairs(all) do
			local from_keys, to_keys = {}, {} --: is(from_keys, List(String)); is(to_keys, List(String))
			for _, thing in ipairs(things) do
				if M.fits(one.source, thing) then from_keys[#from_keys + 1] = thing.key end
				if M.fits(one.destination, thing) then to_keys[#to_keys + 1] = thing.key end
			end
			looked.remembered[i] = { source = one.source, destination = one.destination, from_keys = from_keys, to_keys = to_keys }
		end
		return looked
	end

	local keeper = { graph = graph, read_connections = function(told)
		--: is(told, results.ResultCallback(Looked))
		return graph.read_graph(function(looked)
			if looked.discriminator == "done" then return told(results.success(fitting(looked.value.endpoints))) end
			told(results.success(fitting({})))
		end)
	end, follow = function(follower)
		--: is(follower, results.EventListener(Changed))
		followers[follower] = true
		opts.event_loop.schedule(function() if followers[follower] then follower.on_started({ can_have_missed_events = false }) end end, opts.event_loop.now_ms())
		return { cancel = function() followers[follower] = nil end, subscribe_to_progress = nil }
	end, remember = function(pair, told)
		--: is(pair, sound_graph.Pair); is(told, results.ResultCallback(Remembering))
		return graph.read_graph(function(looked)
			if looked.discriminator ~= "done" then return told(results.failed(results.error_message_from_result(looked))) end
			local from, to = nil, nil --: is(from, Optional(Thing)); is(to, Optional(Thing))
			for _, thing in ipairs(looked.value.endpoints) do
				if thing.key == pair.source_key then from = thing end
				if thing.key == pair.destination_key then to = thing end
			end
			if not from or not to then return told(results.failed("it is no longer there")) end
			local new = { source = M.identity_of(from, looked.value), destination = M.identity_of(to, looked.value) } --: is(new, Remembered)
			local remembering = { kept = new, is_new = not has(new) } --: is(remembering, Remembering)
			if remembering.is_new then
				all[#all + 1] = new
				-- These two are as the person just left them.
				handled[from.key .. ">" .. to.key] = true
				opts.write(all)
				follow()
				look()
				tell()
			end
			told(results.success(remembering))
		end)
	end, add_connection = function(remembered, told)
		--: is(remembered, Remembered); is(told, results.ResultCallback(results.NoValue))
		if not has(remembered) then
			all[#all + 1] = remembered
			opts.write(all)
			follow()
			look()
			tell()
		end
		return results.deliver_later(opts.event_loop, told, results.success_without_value)
	end, forget = function(remembered, told)
		--: is(remembered, Remembered); is(told, results.ResultCallback(results.NoValue))
		for i = #all, 1, -1 do
			local one = all[i]
			if one and is_same(one.source, remembered.source) and is_same(one.destination, remembered.destination) then table.remove(all, i) end
		end
		opts.write(all)
		rest()
		tell()
		return results.deliver_later(opts.event_loop, told, results.success_without_value)
	end } --: is(keeper, Keeper)
	return keeper, function()
		is_closed = true
		local running = following
		if running then running.cancel() end
		following = nil
	end
end

return M
