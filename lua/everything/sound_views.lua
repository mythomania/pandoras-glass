-- What gives and takes sound, for a view that has an address and nothing else (everything.ways.sound_connections): sounds.sound_graph's SoundGraph in the shape that
-- web.carried can hand to a window or a page, where a function takes one value before its `told`, a follower none, and a kind is a text.
--
--   sound_views.of(tools, graph) -> SoundViews. tools: results.Tools
--   SoundViews:
--     look(told), follow(follower): as SoundGraph's
--     connect(pair, told), disconnect(pair, told): as SoundGraph's, from pair.from to pair.to
--     levels(keys, told): told(Levels) of these things that give. Levels.follow(follower): how loud they are, while it's followed and only then, as SoundGraph's follow_levels.
--       nil: nothing here can listen
--   Thing, Line, Graph, Level: as sounds.sound_graph has them; kind and made_by are texts with the same values
--
-- TODO: this file goes once SoundGraph itself can be carried.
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
--: Graph = {
--:   things = List(Thing),
--:   lines = List(Line),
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
--:   levels = Optional(results.Lasting(Function({ Keys, results.Told(Levels) }, { Running }))),
--: }

function M.of(tools, graph)
	--: is(tools, results.Tools); is(graph, sound_graph.SoundGraph)
	local follow_levels = graph.follow_levels
	local own = { look = function(told)
		return graph.look(function(looked)
			if looked.is ~= "done" then return told(looked) end
			local things, lines = {}, {} --: is(things, List(Thing)); is(lines, List(Line))
			for i, one in ipairs(looked.value.things) do
				things[i] = { key = one.key, gives = one.gives, kind = one.kind, name = one.name, about = one.about, icon_name = one.icon_name, process_number = one.process_number, application_id = one.application_id, program_file = one.program_file, other_side = one.other_side, is_busy = one.is_busy }
			end
			for i, one in ipairs(looked.value.lines) do lines[i] = { from = one.from, to = one.to, is_busy = one.is_busy, made_by = one.made_by } end
			local graph_now = { things = things, lines = lines } --: is(graph_now, Graph)
			told(results.done(graph_now))
		end)
	end, follow = function(follower)
		return graph.follow({ started = follower.started, interrupted = follower.interrupted, heard = function() follower.heard({}) end })
	end,
		connect = function(pair, told) return graph.connect(pair.from, pair.to, told) end,
		disconnect = function(pair, told) return graph.disconnect(pair.from, pair.to, told) end,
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
--: is_function(M.of, { results.Tools, sound_graph.SoundGraph }, { SoundViews })

return M
