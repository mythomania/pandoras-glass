-- Settable properties (finding.settable) kept in a store (things.store), for things that can't keep them themselves: by a key that says which thing, such as its address.
-- The store keeps what a field said before, so every earlier state of a thing's properties is still there (docs/store.md).
--
--   settable_in_store({ store, tools }) -> InStore. store: a things.store Store. tools: results.Tools
--   InStore:
--     of(key) -> the Settable of the thing with this key
--     carry(moves, says, told): one change, after which what each `from` had here is with what `to` has, and `from` has nothing: for a thing that has another key now,
--       such as one that was moved or renamed
--     follow(hear) -> stops it. hear(keys): what the things with these keys have here is different now. Every change that is made through this is told, whoever makes
--       it, so nobody who changes something has to remember who wants to know
--     list_all(told): told(all): key and properties of each thing that has some here
--     held(key) -> what the thing with this key has here now
--     put_all(all, says, with, told): one change, after which each of these things has exactly these properties. says: what the change is called.
--       with(): run inside it, for what else belongs to the same change; nil for nothing
--     note_used(property): it was set just now, here or elsewhere. recent() -> the last MOST_RECENT that were, the newest first, each once
local lines = require("marks.lines")
local property = require("finding.property")
local results = require("results")
local settable = require("finding.settable")
local stores = require("things.store")

--: local Running = results.Running
--: local Nothing = results.Nothing
--: Options = {
--:   store = stores.Store,
--:   tools = results.Tools,
--: }
--: Held = {
--:   key = String,
--:   properties = List(property.Property),
--: }
--: Move = {
--:   from = String,
--:   to = String,
--: }
--: InStore = {
--:   of = Function({ String }, { settable.Settable }),
--:   list_all = Function({ Function({ List(Held) }, {}) }, {}),
--:   held = Function({ String }, { List(property.Property) }),
--:   put_all = Function({ List(Held), String, Optional(Function({}, {})), results.Told(Nothing) }, { Running }),
--:   carry = Function({ List(Move), String, results.Told(Nothing) }, { Running }),
--:   follow = Function({ Function({ List(String) }, {}) }, { Function({}, {}) }),
--:   note_used = Function({ property.Property }, {}),
--:   recent = Function({}, { List(property.Property) }),
--: }

local KIND, RECENT = "settable properties", "recently set properties"
local MOST_RECENT = 40
-- How often a result is looked at until it's complete (ms).
local AGAIN_MS = 8

local function read(text)
	--: is(text, Optional(String))
	local entries = lines.read(text or "")
	local first = entries[1]
	return first and first.properties or {}
end
--: is_function(read, { Optional(String) }, { List(property.Property) })

return function(o)
	--: is(o, Options)
	local store, tools = o.store, o.tools

	local hearers = {} --: is(hearers, Map(Function({ List(String) }, {}), Boolean))
	-- The one way in which what things have here changes. run(): sets it, inside the change. keys: of the things that it's about
	local function change(keys, says, run, told)
		--: is(keys, List(String)); is(says, String); is(run, Function({}, {})); is(told, results.Told(Nothing))
		local function tell()
			local all = {} --: is(all, List(Function({ List(String) }, {})))
			for hear in pairs(hearers) do all[#all + 1] = hear end
			for _, hear in ipairs(all) do hear(keys) end
		end
		--: is_function(tell, {}, {})
		local function ended(why)
			--: is(why, Optional(String))
			if not why then tell() end
			told(why and results.failed(why) or results.nothing)
		end
		--: is(ended, stores.Ended)
		if store.change({ says }, run, ended) then
			tell()
			return results.later(tools, told, results.nothing)
		end
		return { stop = function() end }
	end
	--: is_function(change, { List(String), String, Function({}, {}), results.Told(Nothing) }, { Running })
	local function set(key, all)
		--: is(key, String); is(all, List(property.Property))
		local thing = store.named("properties\0" .. key)
		thing.set("kind", KIND)
		thing.set("about", key)
		thing.set("properties", #all > 0 and lines.write(key, all) or nil)
	end
	--: is_function(set, { String, List(property.Property) }, {})
	local function held(key)
		--: is(key, String)
		return read(store.named("properties\0" .. key).text("properties"))
	end
	--: is_function(held, { String }, { List(property.Property) })
	local function write(key, all, says, told)
		--: is(key, String); is(all, List(property.Property)); is(says, String); is(told, results.Told(Nothing))
		return change({ key }, says, function() set(key, all) end, told)
	end
	--: is_function(write, { String, List(property.Property), String, results.Told(Nothing) }, { Running })

	local function of(key)
		--: is(key, String)
		local function now() return held(key) end
		--: is_function(now, {}, { List(property.Property) })
		local own = { list = function(told) return results.later(tools, told, results.done(now())) end, set = function(this_property, told)
			local all = {} --: is(all, List(property.Property))
			for _, one in ipairs(now()) do if one.name ~= this_property.name then all[#all + 1] = one end end
			all[#all + 1] = this_property
			return write(key, all, "Set a property", told)
		end, add_another = function(this_property, told)
			local all = now()
			for _, one in ipairs(all) do if settable.is_same(one, this_property) then return results.later(tools, told, results.nothing) end end
			all[#all + 1] = this_property
			return write(key, all, "Set a property", told)
		end, remove = function(this_property, told)
			local all, has = {}, false --: is(all, List(property.Property))
			for _, one in ipairs(now()) do if settable.is_same(one, this_property) then has = true else all[#all + 1] = one end end
			if not has then return results.later(tools, told, results.nothing) end
			return write(key, all, "Remove a property", told)
		end } --: is(own, settable.Settable)
		return own
	end
	--: is_function(of, { String }, { settable.Settable })

	local used = store.named(RECENT)
	local function recent() return read(used.text("properties")) end
	--: is_function(recent, {}, { List(property.Property) })

	local own = { of = of, list_all = function(told)
		local result = store.find({ kind = KIND })
		local function look()
			if not result.is_done() then return tools.wake(look, tools.now_ms() + AGAIN_MS) end
			local out = {} --: is(out, List(Held))
			for _, id in ipairs(result.ids()) do
				local thing = store.thing(id)
				local key, all = thing and thing.text("about"), thing and read(thing.text("properties")) or {}
				if key and #all > 0 then out[#out + 1] = { key = key, properties = all } end
			end
			told(out)
		end
		look()
	end, held = held, put_all = function(all, says, with, told)
		local keys = {} --: is(keys, List(String))
		for i, one in ipairs(all) do keys[i] = one.key end
		return change(keys, says, function()
			for _, one in ipairs(all) do set(one.key, one.properties) end
			if with then with() end
		end, told)
	end, carry = function(moves, says, told)
		local keys = {} --: is(keys, List(String))
		for _, one in ipairs(moves) do keys[#keys + 1], keys[#keys + 2] = one.from, one.to end
		return change(keys, says, function()
			for _, one in ipairs(moves) do
				local all = held(one.to)
				for _, each in ipairs(held(one.from)) do
					local is_there = false
					for _, other in ipairs(all) do is_there = is_there or settable.is_same(each, other) end
					if not is_there then all[#all + 1] = each end
				end
				set(one.to, all)
				set(one.from, {})
			end
		end, told)
	end, follow = function(hear)
		hearers[hear] = true
		return function() hearers[hear] = nil end
	end, note_used = function(this_property)
		local all = { this_property } --: is(all, List(property.Property))
		for _, one in ipairs(recent()) do if #all < MOST_RECENT and not settable.is_same(one, this_property) then all[#all + 1] = one end end
		store.change({ "Note a property that was set" }, function() used.set("properties", lines.write(RECENT, all)) end, nil)
	end, recent = recent } --: is(own, InStore)
	return own
end
