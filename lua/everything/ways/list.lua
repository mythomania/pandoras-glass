-- Shows a list of things that aren't files (finding.listing) as a folder is shown: everything.list_view's view, over the rows of the listing, which it follows.
--
--   list(o, of) -> a Way. o: as everything.list_view has them. of: id: of the Way. shows: the type of the listing. row: the type of its rows. kind: what can be shown, sorted and
--     filtered (everything.arranging); the id of a part is the name of the property that it shows. labels: of the actions that are worded for this kind of list, by their ids
--     (everything.shipped's list_labels). is_place: its rows lead to places, such as folders, so it is a place itself: what is opened from it goes on in the same window (everything.travel)
--
-- A row that is opened from here steps to its neighbors in this view (everything.list_steps).
--
-- A row is known by its key, which is never that of another thing, so what is done to a row goes to the one with that key as it is now, not to the version that was shown: its
-- numbers are others every few seconds.
local arranging = require("everything.arranging")
local json = require("web.json")
local list_steps = require("everything.list_steps")
local list_view = require("everything.list_view")
local property = require("finding.property")
local results = require("results")
local thing = require("everything.thing")
local values = require("web.values")
local way = require("everything.way")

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
		--: is(around, way.Around)
		--: is(told, Function({ Optional(way.View) }, {}))
		local reach, types, at = around.reach, around.types, around.part.at
		local keys, places, kept = {}, {}, {} --: is(keys, List(String)); is(places, Map(String, Number)); is(kept, Map(String, Kept))
		local token, is_told, is_listed = 0, false, false --: is(token, Number)
		local hearers = {} --: is(hearers, List(Function({ Optional(String) }, {})))
		local list_at = reach.way_of(at, "list", nil) .. "/"

		-- The key, if it's a row; and whether it's another one than before.
		local function take(row)
			--: is(row, Json)
			if type(row) ~= "table" or row.is ~= "object" then return nil, false end
			local fields = row.fields
			local key, seen, name = fields.key, fields.at, fields.name
			if type(key) ~= "string" or type(seen) ~= "string" then return nil, false end
			local before = kept[key]
			if before and before.mark == seen then return key, false end
			local all, named = {}, {} --: is(all, List(property.Property)); is(named, Map(String, OneOf(String, Number)))
			for _, one in ipairs(values.is_list(fields.properties) and values.items(fields.properties) or {}) do
				local own = type(one) == "table" and one.is == "object" and one.fields or nil
				local called = own and own.name
				if not own or type(called) ~= "string" then continue end
				local text, number, time, is_so = own.text, own.number, own.unix_seconds, own.is_so
				if own.is == "text" and type(text) == "string" then all[#all + 1], named[called] = { is = "text", name = called, text = text }, text
				elseif own.is == "number" and type(number) == "number" then all[#all + 1], named[called] = { is = "number", name = called, number = number }, number
				elseif own.is == "time" and type(time) == "number" then all[#all + 1], named[called] = { is = "time", name = called, unix_seconds = time }, time
				elseif own.is == "yes or no" and type(is_so) == "boolean" then all[#all + 1], named[called] = { is = "yes or no", name = called, is_so = is_so }, is_so and "Yes" or "No" end
			end
			kept[key] = { row = row, mark = seen, name = type(name) == "string" and name or key, properties = all, named = named }
			if not before then
				keys[#keys + 1] = key
				places[key] = #keys
			end
			return key, true
		end
		--: is_function(take, { Json }, { Optional(String), Boolean })
		local function drop(key)
			--: is(key, String)
			local place, last = places[key], keys[#keys]
			if not place or not last then return false end
			keys[place], places[last] = last, place
			keys[#keys], places[key], kept[key] = nil, nil, nil
			return true
		end
		--: is_function(drop, { String }, { Boolean })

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
			if one then one.at, one.seen = list_at .. key, list_at .. key end
			return one
		end } --: is(has, list_view.Has)

		local read_all = function() end
		local shown = list_view.new(o, around, { kind = of.kind, at_of = function(key) return list_at .. key end, key_of = function(one) return one.at:sub(#list_at + 1) end, sample = nil, reload = function(done)
			hearers[#hearers + 1] = done
			read_all()
		end, ask = function() end, stays_at_beginning = true })
		-- What is opened from here can go to its neighbors here, as from a folder.
		local own_things = shown.view.things
		if own_things then own_things.steps = function()
			return list_steps.new({ order = shown.order, at_of = function(key) return list_at .. key end, key_of = function(one_at)
				local place = thing.place(one_at)
				return place:sub(1, #list_at) == list_at and place:sub(#list_at + 1) or nil
			end, name_of = supply.name, is_closed = shown.is_closed })
		end end

		local function came(trouble)
			--: is(trouble, Optional(String))
			is_listed = true
			shown.came(has, trouble)
			local heard = hearers
			hearers = {}
			for _, hear in ipairs(heard) do hear(trouble) end
			if is_told then return end
			is_told = true
			told(shown.view)
		end
		--: is_function(came, { Optional(String) }, {})
		read_all = function()
			token = token + 1
			local mine, there = token, {} --: is(there, Set(String))
			local function ask(from, name)
				--: is(from, String); is(name, String)
				reach.call(from, name, nil, function(listed)
					if shown.is_closed() or mine ~= token then return end
					if listed.is ~= "done" then
						for _, key in ipairs({ unpack(keys) }) do drop(key) end
						return came(results.why(listed))
					end
					local fields = values.fields(listed.value.value)
					for _, one in ipairs(values.items(fields.items)) do
						local key = take(one)
						if key then there[key] = true end
					end
					local more = fields.more
					if type(more) == "string" then return ask(more, "list_more") end
					for _, key in ipairs({ unpack(keys) }) do if not there[key] then drop(key) end end
					came(nil)
				end)
			end
			--: is_function(ask, { String, String }, {})
			ask(at, "list")
		end

		local following = reach.follow(at, "follow_changes", function(event)
			if shown.is_closed() then return end
			if event.is == "started" then
				if event.can_have_missed_some then read_all() end
				return
			end
			if event.is ~= "heard" then return end
			local changes = json.read_any(event.value)
			if type(changes) ~= "table" or changes.is ~= "object" or not is_listed then return end
			local others = {} --: is(others, List(String))
			for _, row in ipairs(values.is_list(changes.fields.rows) and values.items(changes.fields.rows) or {}) do
				local key, is_other = take(row)
				if key and is_other then others[#others + 1] = key end
			end
			for _, key in ipairs(values.is_list(changes.fields.gone) and values.items(changes.fields.gone) or {}) do
				if type(key) == "string" and drop(key) then others[#others + 1] = key end
			end
			if #others > 0 then shown.changed(others) end
		end)
		local view = shown.view
		local close = view.close
		view.label = function(id) return of.labels[id] end
		if of.is_place then view.is_place = true end
		view.close = function(done)
			following.stop()
			if close then close(done) elseif done then done() end
		end
		read_all()
	end
	local own = { id = of.id, shows = of.shows, open = open } --: is(own, way.Way)
	return own
end
