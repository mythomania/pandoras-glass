-- Settable properties (search.editable_properties) kept in a store (object_store.store), for things that can't keep them themselves: by a key that says which thing, such as its address.
-- The store keeps what a field said before, so every earlier state of a thing's properties is still there (docs/store.md).
--
--   settable_in_store({ store, tools }) -> InStore. store: a object_store.store Store. tools: results.Tools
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
local lines = require("resource_annotations.json_lines")
local property = require("search.property")
local results = require("results")
local settable = require("search.editable_properties")
local stores = require("object_store.store")

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: Options = {
--:   store = stores.Store,
--:   event_loop = results.EventLoop,
--: }
--: ItemProperties = {
--:   key = String,
--:   properties = List(property.Property),
--: }
--: Move = {
--:   source_key = String,
--:   destination_key = String,
--: }
--: EditablePropertyStore = {
--:   get_editable_properties = Function({ String }, { settable.EditableProperties }),
--:   list_all = Function({ Function({ List(ItemProperties) }, {}) }, {}),
--:   get_properties = Function({ String }, { List(property.Property) }),
--:   put_all = Function({ List(ItemProperties), String, Optional(Function({}, {})), results.ResultCallback(Nothing) }, { Running }),
--:   move_properties = Function({ List(Move), String, results.ResultCallback(Nothing) }, { Running }),
--:   follow = Function({ Function({ List(String) }, {}) }, { Function({}, {}) }),
--:   note_used = Function({ property.Property }, {}),
--:   list_recent_properties = Function({}, { List(property.Property) }),
--: }

local KIND, RECENT = "settable properties", "recently set properties"
local MOST_RECENT = 40
-- How often a result is looked at until it's complete (ms).
local AGAIN_MS = 8

local function read(text)
	--: is(text, Optional(String))
	--: returns(List(property.Property))
	local entries = lines.read(text or "")
	local first = entries[1]
	return first and first.properties or {}
end

return function(o)
	--: is(o, Options)
	local store, tools = o.store, o.event_loop

	local hearers = {} --: is(hearers, Map(Function({ List(String) }, {}), Boolean))
	-- The one way in which what things have here changes. run(): sets it, inside the change. keys: of the things that it's about
	local function change(keys, says, run, told)
		--: is(keys, List(String)); is(says, String); is(run, Function({}, {})); is(told, results.ResultCallback(Nothing))
		--: returns(Running)
		local function tell()
			--: returns()
			local all = {} --: is(all, List(Function({ List(String) }, {})))
			for hear in pairs(hearers) do all[#all + 1] = hear end
			for _, hear in ipairs(all) do hear(keys) end
		end
		local function ended(why)
			--: is(why, Optional(String))
			if not why then tell() end
			told(why and results.failed(why) or results.success_without_value)
		end
		--: is(ended, stores.CompletionCallback)
		if store.change({ says }, run, ended) then
			tell()
			return results.deliver_later(tools, told, results.success_without_value)
		end
		return { cancel = function() end }
	end
	local function set(key, all)
		--: is(key, String); is(all, List(property.Property))
		--: returns()
		local thing = store.named("properties\0" .. key)
		thing.set("kind", KIND)
		thing.set("about", key)
		thing.set("properties", #all > 0 and lines.write(key, all) or nil)
	end
	local function held(key)
		--: is(key, String)
		--: returns(List(property.Property))
		return read(store.named("properties\0" .. key).text("properties"))
	end
	local function write(key, all, says, told)
		--: is(key, String); is(all, List(property.Property)); is(says, String); is(told, results.ResultCallback(Nothing))
		--: returns(Running)
		return change({ key }, says, function() set(key, all) end, told)
	end

	local function of(key)
		--: is(key, String)
		--: returns(settable.EditableProperties)
		local function now()
			--: returns(List(property.Property))
			return held(key)
		end
		local own = { list = function(told) return results.deliver_later(tools, told, results.success(now())) end, set = function(this_property, told)
			local all = {} --: is(all, List(property.Property))
			for _, one in ipairs(now()) do if one.name ~= this_property.name then all[#all + 1] = one end end
			all[#all + 1] = this_property
			return write(key, all, "Set a property", told)
		end, add_another = function(this_property, told)
			local all = now()
			for _, one in ipairs(all) do if settable.is_same(one, this_property) then return results.deliver_later(tools, told, results.success_without_value) end end
			all[#all + 1] = this_property
			return write(key, all, "Set a property", told)
		end, remove = function(this_property, told)
			local all, has = {}, false --: is(all, List(property.Property))
			for _, one in ipairs(now()) do if settable.is_same(one, this_property) then has = true else all[#all + 1] = one end end
			if not has then return results.deliver_later(tools, told, results.success_without_value) end
			return write(key, all, "Remove a property", told)
		end } --: is(own, settable.EditableProperties)
		return own
	end

	local used = store.named(RECENT)
	local function recent()
		--: returns(List(property.Property))
		return read(used.text("properties"))
	end

	local own = { get_editable_properties = of, list_all = function(told)
		local result = store.find_objects({ object_type = KIND })
		local function look()
			if not result.is_complete() then return tools.schedule(look, tools.now_ms() + AGAIN_MS) end
			local out = {} --: is(out, List(ItemProperties))
			for _, id in ipairs(result.ids()) do
				local thing = store.find_object(id)
				local key, all = thing and thing.text("about"), thing and read(thing.text("properties")) or {}
				if key and #all > 0 then out[#out + 1] = { key = key, properties = all } end
			end
			told(out)
		end
		look()
	end, get_properties = held, put_all = function(all, says, with, told)
		local keys = {} --: is(keys, List(String))
		for i, one in ipairs(all) do keys[i] = one.key end
		return change(keys, says, function()
			for _, one in ipairs(all) do set(one.key, one.properties) end
			if with then with() end
		end, told)
	end, move_properties = function(moves, says, told)
		local keys = {} --: is(keys, List(String))
		for _, one in ipairs(moves) do keys[#keys + 1], keys[#keys + 2] = one.source_key, one.destination_key end
		return change(keys, says, function()
			for _, one in ipairs(moves) do
				local all = held(one.destination_key)
				for _, each in ipairs(held(one.source_key)) do
					local is_there = false
					for _, other in ipairs(all) do is_there = is_there or settable.is_same(each, other) end
					if not is_there then all[#all + 1] = each end
				end
				set(one.destination_key, all)
				set(one.source_key, {})
			end
		end, told)
	end, follow = function(hear)
		hearers[hear] = true
		return function() hearers[hear] = nil end
	end, note_used = function(this_property)
		local all = { this_property } --: is(all, List(property.Property))
		for _, one in ipairs(recent()) do if #all < MOST_RECENT and not settable.is_same(one, this_property) then all[#all + 1] = one end end
		store.change({ "Note a property that was set" }, function() used.set("properties", lines.write(RECENT, all)) end, nil)
	end, list_recent_properties = recent } --: is(own, EditablePropertyStore)
	return own
end
