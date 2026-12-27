-- Connections that a person made, remembered by what their two ends are and not by which stream it was, and made again when both are there: a server
-- forgets a connection with either end, and a program's sound ends whenever it is restarted or stops playing.
--
--   identity_of(thing, graph) -> what is remembered of a thing. fits(identity, thing) -> whether a thing is one that was meant
--   keeper(opts) -> Keeper. opts: graph: a sounds.sound_graph.SoundGraph. tools: results.Tools. read() -> what was kept. write(all): keeps it for the next start
--     remember(from, to, graph): two things of a graph that was looked at. Nothing happens if it is remembered already
--     add(remembered): remembers what a list() had, such as one that was forgotten. Nothing happens if it is remembered already. Connections aren't made between
--       things that were both there when it was last looked at: those are as a person left them
--     forget(remembered): by what it says, not by which table it is. Connections that exist stay
--     list() -> all that is remembered, not to be changed
--     close(): it follows nothing from then on
--   Identity: gives, kind: as the thing's. application: of a program its application id, else its name, else the file it was started from; of a device its name.
--     about: what the thing said that it plays or records, kept only when the program had several things of that direction at that time ("Voice" and "Stream" of one
--       program); nil: any thing of the program
--     program_file, icon_name, said: the thing's program_file, icon_name and about, for showing it while it isn't there. Not compared: two that differ only in these
--       are the same
--
-- It follows the graph only while something is remembered. Every giver that fits is connected, so with two instances of a program both are. Of the takers that
-- fit, one for each process gets it: a program can have several streams for the same recording (Discord has one "game capture" for each thing it shares), which it
-- mixes, so more than one would make it louder. A pair of things is
-- looked at once for as long as both exist: one that a person disconnects stays so until one of the two is new, which it is after its program started its sound again.
local results = require("results")
local sound_graph = require("sounds.sound_graph")

--: local Thing = sound_graph.Thing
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
--: }
--: Options = {
--:   graph = sound_graph.SoundGraph,
--:   tools = results.Tools,
--:   read = Function({}, { List(Remembered) }),
--:   write = Function({ List(Remembered) }, {}),
--: }
--: Keeper = {
--:   remember = Function({ Thing, Thing, sound_graph.Graph }, {}),
--:   add = Function({ Remembered }, {}),
--:   forget = Function({ Remembered }, {}),
--:   list = Function({}, { List(Remembered) }),
--:   close = Function({}, {}),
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
					if not served[process] then graph.connect(giver.key, taker.key, function() end) end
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

	local keeper = { remember = function(from, to, now)
		--: is(from, Thing); is(to, Thing); is(now, sound_graph.Graph)
		local new = { from = M.identity_of(from, now), to = M.identity_of(to, now) } --: is(new, Remembered)
		for _, one in ipairs(all) do if is_same(one.from, new.from) and is_same(one.to, new.to) then return end end
		all[#all + 1] = new
		-- These two are as the person just left them.
		handled[from.key .. ">" .. to.key] = true
		opts.write(all)
		follow()
		look()
	end, add = function(remembered)
		--: is(remembered, Remembered)
		for _, one in ipairs(all) do if is_same(one.from, remembered.from) and is_same(one.to, remembered.to) then return end end
		all[#all + 1] = remembered
		opts.write(all)
		follow()
		look()
	end, forget = function(remembered)
		--: is(remembered, Remembered)
		for i = #all, 1, -1 do
			local one = all[i]
			if one and is_same(one.from, remembered.from) and is_same(one.to, remembered.to) then table.remove(all, i) end
		end
		opts.write(all)
		rest()
	end, list = function() return all end, close = function()
		is_closed = true
		local running = following
		if running then running.stop() end
		following = nil
	end } --: is(keeper, Keeper)
	return keeper
end
--: is_function(M.keeper, { Options }, { Keeper })

return M
