-- Settable properties (finding.settable) kept in a store (things.store), for things that can't keep them themselves: by a key that says which thing, such as its address.
-- The store keeps what a field said before, so every earlier state of a thing's properties is still there (docs/store.md).
--
--   settable_in_store({ store, tools }) -> InStore. store: a things.store Store. tools: results.Tools
--   InStore:
--     of(key) -> the Settable of the thing with this key. A thing that is moved or renamed has another key, and its properties stay under the old one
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
--: InStore = {
--:   of = Function({ String }, { settable.Settable }),
--:   list_all = Function({ Function({ List(Held) }, {}) }, {}),
--:   held = Function({ String }, { List(property.Property) }),
--:   put_all = Function({ List(Held), String, Optional(Function({}, {})), results.Told(Nothing) }, { Running }),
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

	local function write(thing, key, all, says, told)
		--: is(thing, stores.Thing); is(key, String); is(all, List(property.Property)); is(says, String); is(told, results.Told(Nothing))
		local function ended(why)
			--: is(why, Optional(String))
			told(why and results.failed(why) or results.nothing)
		end
		--: is(ended, stores.Ended)
		local text = #all > 0 and lines.write(key, all) or nil
		if store.change({ says }, function()
			thing.set("kind", KIND)
			thing.set("about", key)
			thing.set("properties", text)
		end, ended) then return results.later(tools, told, results.nothing) end
		return { stop = function() end }
	end
	--: is_function(write, { stores.Thing, String, List(property.Property), String, results.Told(Nothing) }, { Running })

	local function of(key)
		--: is(key, String)
		local thing = store.named("properties\0" .. key)
		local function now() return read(thing.text("properties")) end
		--: is_function(now, {}, { List(property.Property) })
		local own = { list = function(told) return results.later(tools, told, results.done(now())) end, set = function(this_property, told)
			local all = {} --: is(all, List(property.Property))
			for _, one in ipairs(now()) do if one.name ~= this_property.name then all[#all + 1] = one end end
			all[#all + 1] = this_property
			return write(thing, key, all, "Set a property", told)
		end, add_another = function(this_property, told)
			local all = now()
			for _, one in ipairs(all) do if settable.is_same(one, this_property) then return results.later(tools, told, results.nothing) end end
			all[#all + 1] = this_property
			return write(thing, key, all, "Set a property", told)
		end, remove = function(this_property, told)
			local all, has = {}, false --: is(all, List(property.Property))
			for _, one in ipairs(now()) do if settable.is_same(one, this_property) then has = true else all[#all + 1] = one end end
			if not has then return results.later(tools, told, results.nothing) end
			return write(thing, key, all, "Remove a property", told)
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
	end, held = function(key) return read(store.named("properties\0" .. key).text("properties")) end, put_all = function(all, says, with, told)
		local function ended(why)
			--: is(why, Optional(String))
			told(why and results.failed(why) or results.nothing)
		end
		--: is(ended, stores.Ended)
		if store.change({ says }, function()
			for _, one in ipairs(all) do
				local thing = store.named("properties\0" .. one.key)
				thing.set("kind", KIND)
				thing.set("about", one.key)
				thing.set("properties", #one.properties > 0 and lines.write(one.key, one.properties) or nil)
			end
			if with then with() end
		end, ended) then return results.later(tools, told, results.nothing) end
		return { stop = function() end }
	end, note_used = function(this_property)
		local all = { this_property } --: is(all, List(property.Property))
		for _, one in ipairs(recent()) do if #all < MOST_RECENT and not settable.is_same(one, this_property) then all[#all + 1] = one end end
		store.change({ "Note a property that was set" }, function() used.set("properties", lines.write(RECENT, all)) end, nil)
	end, recent = recent } --: is(own, InStore)
	return own
end
