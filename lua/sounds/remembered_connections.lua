-- Connections that a person made, remembered by what their two ends are and not by which stream it was, and made again when both are there: a server
-- forgets a connection with either end, and a program's sound ends whenever it is restarted or stops playing.
--
--   identity_of(thing, graph) -> what is remembered of a thing. fits(identity, thing) -> whether a thing is one that was meant
--   keeper(opts) -> a sounds.connection_keeper.Keeper, close. opts: graph: a sounds.sound_graph.SoundGraph. tools: results.Tools. read() -> what was kept. write(all): keeps it for the next start.
--       close(): it follows nothing from then on
--
-- It follows the graph only while something is remembered. Every giver that fits is connected, so with two instances of a program both are. Of the takers that
-- fit, one for each process gets it: a program can have several streams for the same recording (Discord has one "game capture" for each thing it shares), which it
-- mixes, so more than one would make it louder. A pair of things is
-- looked at once for as long as both exist: one that a person disconnects stays so until one of the two is new, which it is after its program started its sound again.
local results = require("results")
local connection_keeper = require("sounds.connection_keeper")
local sound_graph = require("sounds.sound_graph")

--: local Thing = sound_graph.Thing
--: local Identity = connection_keeper.Identity
--: local Remembered = connection_keeper.Remembered
--: local Looked = connection_keeper.Looked
--: local Remembering = connection_keeper.Remembering
--: local Changed = connection_keeper.Changed
--: local Keeper = connection_keeper.Keeper
--: Options = {
--:   graph = sound_graph.SoundGraph,
--:   tools = results.Tools,
--:   read = Function({}, { List(Remembered) }),
--:   write = Function({ List(Remembered) }, {}),
--: }

local M = {}

local function application_of(thing)
	--: is(thing, Thing)
	-- The file is the last choice: many programs are started from the same one, such as an interpreter or Wine.
	return thing.kind == "program" and (thing.application_id or thing.name == "" and thing.program_file) or thing.name
end

function M.identity_of(thing, graph)
	--: is(thing, Thing); is(graph, sound_graph.Graph)
	local application, has_others = application_of(thing), false
	for _, other in ipairs(graph.things) do
		if other.key ~= thing.key and other.gives == thing.gives and other.kind == thing.kind and application_of(other) == application then has_others = true end
	end
	local identity = { gives = thing.gives, kind = thing.kind, application = application, about = has_others and thing.about or nil, program_file = thing.program_file, icon_name = thing.icon_name, said = thing.about } --: is(identity, Identity)
	return identity
end
--: is_function(M.identity_of, { Thing, sound_graph.Graph }, { Identity })

function M.fits(identity, thing)
	--: is(identity, Identity); is(thing, Thing)
	return thing.gives == identity.gives and thing.kind == identity.kind and application_of(thing) == identity.application and (identity.about == nil or identity.about == thing.about)
end

local function is_same(a, b)
	--: is(a, Identity); is(b, Identity)
	return a.gives == b.gives and a.kind == b.kind and a.application == b.application and a.about == b.about
end

function M.keeper(opts)
	--: is(opts, Options)
	local graph, all = opts.graph, opts.read()
	local following = nil --: is(following, Optional(results.Running))
	-- The pairs of keys that were looked at, connected or not.
	local handled = {} --: is(handled, Set(String))
	local is_closed = false

	local function apply(now)
		--: is(now, sound_graph.Graph)
		local connected, live = {}, {} --: is(connected, Set(String)); is(live, Set(String))
		for _, line in ipairs(now.lines) do connected[line.from .. ">" .. line.to] = true end
		for _, one in ipairs(all) do
			for _, giver in ipairs(now.things) do
				if not M.fits(one.from, giver) then continue end
				-- By the taker's process, or all as one where none is known: whether any of its things that fit has this giver or was looked at with it, and the first one.
				local served, first = {}, {} --: is(served, Map(Number, Boolean)); is(first, Map(Number, Thing))
				for _, taker in ipairs(now.things) do
					if not M.fits(one.to, taker) then continue end
					local pair, process = giver.key .. ">" .. taker.key, taker.process_number or 0
					live[pair] = true
					served[process] = served[process] or handled[pair] == true or connected[pair] == true
					local before = first[process]
					if not before or taker.key < before.key then first[process] = taker end
				end
				for process, taker in pairs(first) do
					if not served[process] then graph.connect({ from = giver.key, to = taker.key }, function() end) end
				end
			end
		end
		handled = live
	end
	local function look()
		if is_closed or #all == 0 then return end
		graph.look(function(looked)
			-- A server that isn't there is looked at again when the following starts anew.
			if looked.is ~= "done" or is_closed then return end
			apply(looked.value)
		end)
	end
	local function follow()
		if following or is_closed or #all == 0 then return end
		following = graph.follow({ started = look, heard = look, interrupted = function() handled = {} end })
	end
	local function rest()
		local running = following
		if running and #all == 0 then
			running.stop()
			following = nil
		end
	end
	follow()

	local followers = {} --: is(followers, Set(results.Follower(Changed)))
	local function tell()
		local all_now = {} --: is(all_now, List(results.Follower(Changed)))
		for follower in pairs(followers) do all_now[#all_now + 1] = follower end
		for _, follower in ipairs(all_now) do if followers[follower] then follower.heard({}) end end
	end
	--: is_function(tell, {}, {})
	local function has(new)
		--: is(new, Remembered)
		for _, one in ipairs(all) do if is_same(one.from, new.from) and is_same(one.to, new.to) then return true end end
		return false
	end
	--: is_function(has, { Remembered }, { Boolean })
	local function fitting(things)
		--: is(things, List(Thing))
		local looked = { remembered = {} } --: is(looked, Looked)
		for i, one in ipairs(all) do
			local from_keys, to_keys = {}, {} --: is(from_keys, List(String)); is(to_keys, List(String))
			for _, thing in ipairs(things) do
				if M.fits(one.from, thing) then from_keys[#from_keys + 1] = thing.key end
				if M.fits(one.to, thing) then to_keys[#to_keys + 1] = thing.key end
			end
			looked.remembered[i] = { from = one.from, to = one.to, from_keys = from_keys, to_keys = to_keys }
		end
		return looked
	end
	--: is_function(fitting, { List(Thing) }, { Looked })

	local keeper = { graph = graph, look = function(told)
		--: is(told, results.Told(Looked))
		return graph.look(function(looked)
			if looked.is == "done" then return told(results.done(fitting(looked.value.things))) end
			told(results.done(fitting({})))
		end)
	end, follow = function(follower)
		--: is(follower, results.Follower(Changed))
		followers[follower] = true
		opts.tools.wake(function() if followers[follower] then follower.started({ can_have_missed_some = false }) end end, opts.tools.now_ms())
		return { stop = function() followers[follower] = nil end, follow_progress = nil }
	end, remember = function(pair, told)
		--: is(pair, sound_graph.Pair); is(told, results.Told(Remembering))
		return graph.look(function(looked)
			if looked.is ~= "done" then return told(results.failed(results.why(looked))) end
			local from, to = nil, nil --: is(from, Optional(Thing)); is(to, Optional(Thing))
			for _, thing in ipairs(looked.value.things) do
				if thing.key == pair.from then from = thing end
				if thing.key == pair.to then to = thing end
			end
			if not from or not to then return told(results.failed("it is no longer there")) end
			local new = { from = M.identity_of(from, looked.value), to = M.identity_of(to, looked.value) } --: is(new, Remembered)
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
			told(results.done(remembering))
		end)
	end, add = function(remembered, told)
		--: is(remembered, Remembered); is(told, results.Told(results.Nothing))
		if not has(remembered) then
			all[#all + 1] = remembered
			opts.write(all)
			follow()
			look()
			tell()
		end
		return results.later(opts.tools, told, results.nothing)
	end, forget = function(remembered, told)
		--: is(remembered, Remembered); is(told, results.Told(results.Nothing))
		for i = #all, 1, -1 do
			local one = all[i]
			if one and is_same(one.from, remembered.from) and is_same(one.to, remembered.to) then table.remove(all, i) end
		end
		opts.write(all)
		rest()
		tell()
		return results.later(opts.tools, told, results.nothing)
	end } --: is(keeper, Keeper)
	return keeper, function()
		is_closed = true
		local running = following
		if running then running.stop() end
		following = nil
	end
end
--: is_function(M.keeper, { Options }, { Keeper, Function({}, {}) })

return M
