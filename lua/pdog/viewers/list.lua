-- Shows a list of things that aren't files (search.item_list) as a folder is shown: pdog.list_view's view, over the rows of the listing, which it follows.
--
--   list(o, of) -> a Way. o: as pdog.list_view has them. of: id: of the Way. shows: the type of the listing. row: the type of its rows. kind: what can be shown, sorted and
--     filtered (pdog.list_sorting); the id of a part is the name of the property that it shows. labels: of the actions that are worded for this kind of list, by their ids
--     (pdog.default_configuration's list_labels). is_place: its rows lead to places, such as folders, so it is a place itself: what is opened from it goes on in the same window (pdog.navigation)
--
-- A row that is opened from here steps to its neighbors in this view (pdog.list_neighbors).
--
-- A row is known by its key, which is never that of another thing, so what is done to a row goes to the one with that key as it is now, not to the version that was shown: its
-- numbers are others every few seconds.
local arranging = require("pdog.list_sorting")
local json = require("web.json")
local list_steps = require("pdog.list_neighbors")
local list_view = require("pdog.list_view")
local property = require("search.property")
local results = require("results")
local thing = require("pdog.resource")
local values = require("web.json_validation")
local way = require("pdog.viewer")

--: local Json = json.Json
--: Of = {
--:   id = String,
--:   shows = String,
--:   row = String,
--:   kind = arranging.Kind,
--:   labels = Map(String, String),
--:   is_place = Optional(Boolean),
--: }
-- What is kept of a row. row: as it came. mark: another one when it has changed. named: its properties by name, for the columns
--: Kept = {
--:   row = Json,
--:   mark = String,
--:   name = String,
--:   properties = List(property.Property),
--:   named = Map(String, OneOf(String, Number)),
--: }

return function(o, of)
	--: is(o, list_view.Options); is(of, Of)
	local function open(around, told)
		--: is(around, way.ViewerContext)
		--: is(told, Function({ Optional(way.View) }, {}))
		--: returns()
		local reach, types, at = around.resource_client, around.types, around.viewed_part.address
		local keys, places, kept = {}, {}, {} --: is(keys, List(String)); is(places, Map(String, Number)); is(kept, Map(String, Kept))
		local token, is_told, is_listed = 0, false, false --: is(token, Number)
		local hearers = {} --: is(hearers, List(Function({ Optional(String) }, {})))
		local list_at = reach.create_read_result_address(at, "list", nil) .. "/"

		-- The key, if it's a row; and whether it's another one than before.
		local function take(row)
			--: is(row, Json)
			--: returns(Optional(String), Boolean)
			if type(row) ~= "table" or row.discriminator ~= "object" then return nil, false end
			local fields = row.fields
			local key, seen, name = fields.key, fields.at, fields.name
			if type(key) ~= "string" or type(seen) ~= "string" then return nil, false end
			local before = kept[key]
			if before and before.mark == seen then return key, false end
			local all, named = {}, {} --: is(all, List(property.Property)); is(named, Map(String, OneOf(String, Number)))
			for _, one in ipairs(values.is_list(fields.properties) and values.expect_items(fields.properties) or {}) do
				local own = type(one) == "table" and one.discriminator == "object" and one.fields or nil
				local called = own and own.name
				if not own or type(called) ~= "string" then continue end
				local text, number, time, is_so = own.text, own.number, own.unix_seconds, own.is_true
				if own.discriminator == "text" and type(text) == "string" then all[#all + 1], named[called] = { discriminator = "text", name = called, text = text }, text
				elseif own.discriminator == "number" and type(number) == "number" then all[#all + 1], named[called] = { discriminator = "number", name = called, number = number }, number
				elseif own.discriminator == "time" and type(time) == "number" then all[#all + 1], named[called] = { discriminator = "time", name = called, unix_seconds = time }, time
				elseif own.discriminator == "yes or no" and type(is_so) == "boolean" then all[#all + 1], named[called] = { discriminator = "yes or no", name = called, is_true = is_so }, is_so and "Yes" or "No" end
			end
			kept[key] = { row = row, mark = seen, name = type(name) == "string" and name or key, properties = all, named = named }
			if not before then
				keys[#keys + 1] = key
				places[key] = #keys
			end
			return key, true
		end
		local function drop(key)
			--: is(key, String)
			--: returns(Boolean)
			local place, last = places[key], keys[#keys]
			if not place or not last then return false end
			keys[place], places[last] = last, place
			keys[#keys], places[key], kept[key] = nil, nil, nil
			return true
		end

		local supply = { keys = function() return keys end, mark = function(key)
			local own = kept[key]
			return own and own.mark or nil
		end, name = function(key)
			local own = kept[key]
			return own and own.name or key
		end, is_folder = function() return false end, value = function(key, part)
			local own = kept[key]
			return own and own.named[part] or nil
		end, sorts = function(key, part)
			local own = kept[key]
			return own and own.named[part] or nil
		end, said = function(key, name)
			local own = kept[key]
			local value = own and own.named[name]
			return type(value) == "string" and value or nil
		end, properties = function(key)
			local own = kept[key]
			return own and own.properties or {}
		end, text = function() return nil end } --: is(supply, arranging.Supply)
		local has = { supply = supply, thing = function(key)
			local own = kept[key]
			local one = own and thing.read(types, of.row, own.row)
			if one then one.address, one.versioned_address = list_at .. key, list_at .. key end
			return one
		end } --: is(has, list_view.Has)

		local read_all = function() end
		local shown = list_view.new(o, around, { kind = of.kind, at_of = function(key) return list_at .. key end, key_of = function(one) return one.address:sub(#list_at + 1) end, sample = nil, reload = function(done)
			hearers[#hearers + 1] = done
			read_all()
		end, ask = function() end, stays_at_beginning = true })
		-- What is opened from here can go to its neighbors here, as from a folder.
		local own_things = shown.view.things
		if own_things then own_things.steps = function()
			return list_steps.new({ order = shown.order, at_of = function(key) return list_at .. key end, key_of = function(one_at)
				local place = thing.strip_version(one_at)
				return place:sub(1, #list_at) == list_at and place:sub(#list_at + 1) or nil
			end, name_of = supply.name, is_closed = shown.is_closed })
		end end

		local function came(trouble)
			--: is(trouble, Optional(String))
			--: returns()
			is_listed = true
			shown.came(has, trouble)
			local heard = hearers
			hearers = {}
			for _, hear in ipairs(heard) do hear(trouble) end
			if is_told then return end
			is_told = true
			told(shown.view)
		end
		read_all = function()
			token = token + 1
			local mine, there = token, {} --: is(there, Set(String))
			local function ask(from, name)
				--: is(from, String); is(name, String)
				--: returns()
				reach.call(from, name, nil, function(listed)
					if shown.is_closed() or mine ~= token then return end
					if listed.discriminator ~= "done" then
						for _, key in ipairs({ unpack(keys) }) do drop(key) end
						return came(results.error_message_from_result(listed))
					end
					local fields = values.expect_fields(listed.value.value)
					for _, one in ipairs(values.expect_items(fields.items)) do
						local key = take(one)
						if key then there[key] = true end
					end
					local more = fields.more
					if type(more) == "string" then return ask(more, "list_more") end
					for _, key in ipairs({ unpack(keys) }) do if not there[key] then drop(key) end end
					came(nil)
				end)
			end
			ask(at, "list")
		end

		local following = reach.follow(at, "subscribe_to_changes", function(event)
			if shown.is_closed() then return end
			if event.discriminator == "started" then
				if event.can_have_missed_events then read_all() end
				return
			end
			if event.discriminator ~= "heard" then return end
			local changes = json.parse_surrogateescape(event.value)
			if type(changes) ~= "table" or changes.discriminator ~= "object" or not is_listed then return end
			local others = {} --: is(others, List(String))
			for _, row in ipairs(values.is_list(changes.fields.changed_rows) and values.expect_items(changes.fields.changed_rows) or {}) do
				local key, is_other = take(row)
				if key and is_other then others[#others + 1] = key end
			end
			for _, key in ipairs(values.is_list(changes.fields.removed_keys) and values.expect_items(changes.fields.removed_keys) or {}) do
				if type(key) == "string" and drop(key) then others[#others + 1] = key end
			end
			if #others > 0 then shown.changed(others) end
		end)
		local view = shown.view
		local close = view.close
		view.label = function(id) return of.labels[id] end
		if of.is_place then view.is_place = true end
		view.close = function(done)
			following.cancel()
			if close then close(done) elseif done then done() end
		end
		read_all()
	end
	local own = { id = of.id, supported_type_name = of.shows, open = open } --: is(own, way.Viewer)
	return own
end
