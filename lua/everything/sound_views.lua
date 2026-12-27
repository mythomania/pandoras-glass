-- What gives and takes sound, for a view that has an address and nothing else (everything.ways.sound_connections): sounds.sound_graph's SoundGraph in the shape that
-- web.carried can hand to a window or a page, where a function takes one value before its `told`, a follower none, and a kind is a text.
--
--   sound_views.of(tools, graph, keeper) -> SoundViews. tools: results.Tools. keeper: a sounds.remembered_connections.Keeper of the same graph
--   SoundViews:
--     look(told), follow(follower): as SoundGraph's. The graph also has what the keeper remembers (Graph.remembered), and the follower hears when that is different
--     connect(pair, told), disconnect(pair, told): as SoundGraph's, from pair.from to pair.to
--     remember(pair, told): the keeper's remember, of the things with these keys as they are now; told(what is remembered of them, and whether it wasn't before).
--     forget(kept, told): the keeper's forget. remember_kept(kept, told): the keeper's add, for what was forgotten
--   Remembered: from, to: what is remembered of the two ends, as sounds.remembered_connections' Identity. from_keys, to_keys: the keys of the things that fit them now;
--     none: that end isn't there
--     levels(keys, told): told(Levels) of these things that give. Levels.follow(follower): how loud they are, while it's followed and only then, as SoundGraph's follow_levels.
--       nil: nothing here can listen
--   Thing, Line, Graph, Level: as sounds.sound_graph has them; kind and made_by are texts with the same values
--
-- TODO: this file goes once SoundGraph itself can be carried.
local remembered_connections = require("sounds.remembered_connections")
local results = require("results")
local sound_graph = require("sounds.sound_graph")

local M = {}

--: local Running = results.Running
--: local Nothing = results.Nothing
--: Thing = {
--:   key = results.Key(String),
--:   gives = Boolean,
--:   kind = String,
--:   name = String,
--:   about = Optional(String),
--:   icon_name = Optional(String),
--:   process_number = Optional(Number),
--:   application_id = Optional(String),
--:   program_file = Optional(String),
--:   other_side = Optional(String),
--:   is_busy = Boolean,
--: }
--: Line = {
--:   from = String,
--:   to = String,
--:   is_busy = Boolean,
--:   made_by = String,
--: }
--: Identity = {
--:   gives = Boolean,
--:   kind = String,
--:   application = String,
--:   about = Optional(String),
--:   program_file = Optional(String),
--:   icon_name = Optional(String),
--:   said = Optional(String),
--: }
--: Remembered = {
--:   from = Identity,
--:   to = Identity,
--:   from_keys = List(String),
--:   to_keys = List(String),
--: }
--: Kept = {
--:   from = Identity,
--:   to = Identity,
--: }
--: Remembering = {
--:   kept = Kept,
--:   is_new = Boolean,
--: }
--: Graph = {
--:   things = List(Thing),
--:   lines = List(Line),
--:   remembered = List(Remembered),
--: }
--: Level = {
--:   key = String,
--:   peak = Number,
--: }
--: Heard = {
--:   levels = List(Level),
--: }
--: SomethingChanged = {}
--: Pair = {
--:   from = String,
--:   to = String,
--: }
--: Keys = {
--:   keys = List(String),
--: }
--: Levels = {
--:   follow = results.ReadOnly(Function({ results.Follower(Heard) }, { Running })),
--: }
--: SoundViews = {
--:   look = results.ReadOnly(Function({ results.Told(Graph) }, { Running })),
--:   follow = results.ReadOnly(Function({ results.Follower(SomethingChanged) }, { Running })),
--:   connect = results.Idempotent(Function({ Pair, results.Told(Nothing) }, { Running })),
--:   disconnect = results.Idempotent(Function({ Pair, results.Told(Nothing) }, { Running })),
--:   remember = results.Idempotent(Function({ Pair, results.Told(Remembering) }, { Running })),
--:   remember_kept = results.Idempotent(Function({ Kept, results.Told(Nothing) }, { Running })),
--:   forget = results.Idempotent(Function({ Kept, results.Told(Nothing) }, { Running })),
--:   levels = Optional(results.Lasting(Function({ Keys, results.Told(Levels) }, { Running }))),
--: }

local function identity_of(one)
	--: is(one, remembered_connections.Identity)
	local identity = { gives = one.gives, kind = one.kind, application = one.application, about = one.about, program_file = one.program_file, icon_name = one.icon_name, said = one.said } --: is(identity, Identity)
	return identity
end
--: is_function(identity_of, { remembered_connections.Identity }, { Identity })

local function kept_identity_of(one)
	--: is(one, Identity)
	local identity = { gives = one.gives, kind = one.kind, application = one.application, about = one.about, program_file = one.program_file, icon_name = one.icon_name, said = one.said } --: is(identity, remembered_connections.Identity)
	return identity
end
--: is_function(kept_identity_of, { Identity }, { remembered_connections.Identity })

function M.of(tools, graph, keeper)
	--: is(tools, results.Tools); is(graph, sound_graph.SoundGraph); is(keeper, remembered_connections.Keeper)
	local follow_levels = graph.follow_levels
	-- What each follower is told when what is remembered is different, by the number that it was given.
	local hearing, last = {}, 0 --: is(hearing, Map(Number, Function({}, {})))
	local function tell_all()
		local all = {} --: is(all, List(Function({}, {})))
		for _, hear in pairs(hearing) do all[#all + 1] = hear end
		for _, hear in ipairs(all) do hear() end
	end
	--: is_function(tell_all, {}, {})
	local own = { look = function(told)
		return graph.look(function(looked)
			if looked.is ~= "done" then return told(looked) end
			local things, lines, remembered = {}, {}, {} --: is(things, List(Thing)); is(lines, List(Line)); is(remembered, List(Remembered))
			for i, one in ipairs(looked.value.things) do
				things[i] = { key = one.key, gives = one.gives, kind = one.kind, name = one.name, about = one.about, icon_name = one.icon_name, process_number = one.process_number, application_id = one.application_id, program_file = one.program_file, other_side = one.other_side, is_busy = one.is_busy }
			end
			for i, one in ipairs(looked.value.lines) do lines[i] = { from = one.from, to = one.to, is_busy = one.is_busy, made_by = one.made_by } end
			for i, one in ipairs(keeper.list()) do
				local from_keys, to_keys = {}, {} --: is(from_keys, List(String)); is(to_keys, List(String))
				for _, thing in ipairs(looked.value.things) do
					if remembered_connections.fits(one.from, thing) then from_keys[#from_keys + 1] = thing.key end
					if remembered_connections.fits(one.to, thing) then to_keys[#to_keys + 1] = thing.key end
				end
				remembered[i] = { from = identity_of(one.from), to = identity_of(one.to), from_keys = from_keys, to_keys = to_keys }
			end
			local graph_now = { things = things, lines = lines, remembered = remembered } --: is(graph_now, Graph)
			told(results.done(graph_now))
		end)
	end, follow = function(follower)
		last = last + 1
		local number = last
		local function hear() follower.heard({}) end
		hearing[number] = hear
		local running = graph.follow({ started = follower.started, interrupted = follower.interrupted, heard = hear })
		return { stop = function()
			hearing[number] = nil
			running.stop()
		end }
	end,
		connect = function(pair, told) return graph.connect(pair.from, pair.to, told) end,
		disconnect = function(pair, told) return graph.disconnect(pair.from, pair.to, told) end,
		remember = function(pair, told)
			return graph.look(function(looked)
				if looked.is ~= "done" then return told(results.failed(results.why(looked))) end
				local from, to = nil, nil --: is(from, Optional(sound_graph.Thing)); is(to, Optional(sound_graph.Thing))
				for _, thing in ipairs(looked.value.things) do
					if thing.key == pair.from then from = thing end
					if thing.key == pair.to then to = thing end
				end
				if not from or not to then return told(results.failed("it is no longer there")) end
				local before = #keeper.list()
				keeper.remember(from, to, looked.value)
				tell_all()
				local remembering = { kept = { from = identity_of(remembered_connections.identity_of(from, looked.value)), to = identity_of(remembered_connections.identity_of(to, looked.value)) }, is_new = #keeper.list() > before } --: is(remembering, Remembering)
				told(results.done(remembering))
			end)
		end,
		remember_kept = function(kept, told)
			keeper.add({ from = kept_identity_of(kept.from), to = kept_identity_of(kept.to) })
			tell_all()
			return results.later(tools, told, results.nothing)
		end,
		forget = function(kept, told)
			keeper.forget({ from = kept_identity_of(kept.from), to = kept_identity_of(kept.to) })
			tell_all()
			return results.later(tools, told, results.nothing)
		end,
		levels = follow_levels and function(keys, told)
			local levels = { follow = function(follower)
				return follow_levels(keys.keys, { started = follower.started, interrupted = follower.interrupted, heard = function(heard)
					local levels = {} --: is(levels, List(Level))
					for i, one in ipairs(heard) do levels[i] = { key = one.key, peak = one.peak } end
					follower.heard({ levels = levels })
				end })
			end } --: is(levels, Levels)
			return results.later(tools, told, results.done(levels))
		end or nil } --: is(own, SoundViews)
	return own
end
--: is_function(M.of, { results.Tools, sound_graph.SoundGraph, remembered_connections.Keeper }, { SoundViews })

return M
