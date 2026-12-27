-- Setting and removing properties of things, as actions: any name with any value, on one thing or on all that are chosen, each as one step that Undo takes back
-- (finding.settable; docs/properties.md).
--
--   set_properties.new(options) -> SetProperties; options:
--     kept: a finding.settable_in_store InStore, which has the properties of what can't keep them itself, and what was set recently
--     path_of(at) -> the path on a disk of this computer, or nil. at_of(path) -> the address of what is at a path. folder(path): the folder there (folders.folder)
--     kinds: the kinds declared for names (finding.kinds_in_store); nil: every value is a text
--     where(at) -> what a found row says of where the thing at an address is: its folder, the trash, a list, a web address; nil: the rows don't say
--     find(at, told): everything.things_at's. With it, the source calls a found thing that has no path and no title as what is at its address is called now, and
--       notes one that isn't there any more as missing; nil: it's called by the end of its address
--     today() -> the day it is where the person is, for offering days; nil: none are offered
--   SetProperties:
--     key_of(at) -> what the properties of the thing at this address are kept under: the same for all addresses of a thing. What is on a disk has many addresses
--       (as an item of its folder, or of a folder further out), so its key is the one address that its path has; anything else has its address
--     of(thing) -> its Settable: of a file on a disk its own properties, and the kept ones for what the file doesn't take; of anything else the kept ones, by its key
--     moved(from, to, told): what was at the path `from` is at `to` now, with all that is in it: the kept properties of each are from then on under its new key.
--       Whoever moves or renames calls it, also to take a move back, so the properties are part of that step. told(why): only if it failed
--     actions_of(things, told) -> "set_property" and "remove_property" for these things. told: everything.doing's Done
--       set_property takes `name` and `value`. Without a value the property is only there, which finding.property calls a tag with this name; one that is there stays.
--       With a value it replaces what the thing has under that name, but a "tag", of which a thing has any number
--       remove_property takes `name`: every property of that name goes, and the one without a value that is called so
--       With `kinds`: the value of a name with a declared kind is asked and read as that kind says, and "set_property_kind" declares one (everything.property_kinds)
--     kind_of(name) -> the declared Kind, or nil. names() -> the names that a person may want to see of things: those with a kind, and those that were set lately
--     suggest(knows_metadata, scopes) -> how a condition about them that is being typed could go on (everything.typed_conditions.new, with these names)
--     follow(hear) -> stops it. hear(keys): the properties of the things with these keys (key_of) are different now, whoever changed them here: an action, Undo, an
--       import, a move. nil: of any, such as after a kind was declared
--     source(id, label, scope, open) -> a Source of the search window (everything.sources): the things whose properties are kept in the store, found by them as typed
--       (everything.typed_search). open(at, name): shows what is at an address
--     find_kept(words, told, among): told(all): the address and name of each thing whose properties in the store fit the words, as that source finds them, without a limit.
--       name: its title if it has one, else the end of its address. among: only of the things with these keys; nil: of all that the store has
local days = require("times.days")
local doing = require("everything.doing")
local folders = require("folders.folder")
local invoking = require("actions.invoking")
local palettes = require("ui.palette")
local percent = require("web.percent")
local kinds_in_store = require("finding.kinds_in_store")
local property = require("finding.property")
local property_kind = require("finding.property_kind")
local property_kinds = require("everything.property_kinds")
local results = require("results")
local settable = require("finding.settable")
local settable_as_text = require("finding.settable_as_text")
local settable_in_store = require("finding.settable_in_store")
local sorted_texts = require("finding.sorted_texts")
local sources = require("everything.sources")
local thing = require("everything.thing")
local things_at = require("everything.things_at")
local finders = require("everything.finder")
local typed_conditions = require("everything.typed_conditions")
local typed_search = require("everything.typed_search")

local M = {}

--: local Thing = thing.Thing
--: local Running = results.Running
--: local Nothing = results.Nothing
--: Options = {
--:   kept = settable_in_store.InStore,
--:   path_of = Function({ String }, { Optional(String) }),
--:   at_of = Function({ String }, { String }),
--:   folder = Function({ String }, { folders.Folder }),
--:   kinds = Optional(kinds_in_store.Kinds),
--:   find = Optional(Function({ String, Function({ things_at.Found }, {}) }, {})),
--:   where = Optional(Function({ String }, { String })),
--:   today = Optional(Function({}, { days.Day })),
--: }
-- A result of the source whose name is still to be asked for.
--: Unnamed = {
--:   item = palettes.Item,
--:   at = String,
--: }
--: Kept = {
--:   at = String,
--:   name = String,
--: }
--: SetProperties = {
--:   find_kept = Function({ String, Function({ List(Kept) }, {}), Optional(List(String)) }, {}),
--:   key_of = Function({ String }, { String }),
--:   moved = Function({ String, String, Function({ String }, {}) }, {}),
--:   of = Function({ Thing }, { settable.Settable }),
--:   actions_of = Function({ List(Thing), doing.Done }, { List(invoking.Action) }),
--:   source = Function({ String, String, List(String), Function({ String, String }, {}) }, { sources.Source }),
--:   kind_of = Function({ String }, { Optional(property_kind.Kind) }),
--:   names = Function({}, { List(String) }),
--:   follow = Function({ Function({ Optional(List(String)) }, {}) }, { Function({}, {}) }),
--:   suggest = Function({ Boolean, Optional(Function({}, { List(String) })) }, { finders.Conditions }),
--: }
-- One thing's part of a step: what it lost and what it got.
--: Step = {
--:   key = String,
--:   on = settable.Settable,
--:   taken = List(property.Property),
--:   put = List(property.Property),
--: }

local TAG = property.names.tag
local NO_FILE = "it can't keep properties itself"
-- So many of what the store keeps are offered for a text.
local MOST_FOUND = 20

-- As people read one: "to read", "for: the harbor project".
function M.said(one)
	--: is(one, property.Property)
	if one.is == "text" and one.name == TAG then return one.text end
	return one.name .. ": " .. property_kind.said(one)
end
--: is_function(M.said, { property.Property }, { String })

-- The property that a name and a value mean, and whether a thing can have several of that name.
function M.meant(name, value)
	--: is(name, String); is(value, String)
	if value == "" then return property.tag(name), true end
	return { is = "text", name = name, text = value }, name == TAG
end
--: is_function(M.meant, { String, String }, { property.Property, Boolean })

function M.new(o)
	--: is(o, Options)
	local kept, kinds = o.kept, o.kinds
	local hearers = {} --: is(hearers, Map(Function({ Optional(List(String)) }, {}), Boolean))
	local function changed(keys)
		--: is(keys, Optional(List(String)))
		local all = {} --: is(all, List(Function({ Optional(List(String)) }, {})))
		for hear in pairs(hearers) do all[#all + 1] = hear end
		for _, hear in ipairs(all) do hear(keys) end
	end
	--: is_function(changed, { Optional(List(String)) }, {})
	local function key_of(at)
		--: is(at, String)
		local path = o.path_of(at)
		return path and o.at_of(path) or at
	end
	--: is_function(key_of, { String }, { String })

	-- The paths of the things on a disk that have properties in the store, to find those in a folder that moves without going through all that the store has.
	local paths, is_read, waiting, early = sorted_texts.new(), false, {}, {} --: is(waiting, List(Function({}, {}))); is(early, List(String))
	local function note(keys)
		--: is(keys, List(String))
		for _, key in ipairs(keys) do
			local path = o.path_of(key)
			if path then if #kept.held(key) > 0 then paths.put(path) else paths.take(path) end end
		end
	end
	--: is_function(note, { List(String) }, {})
	kept.follow(function(keys)
		if is_read then note(keys) else for _, key in ipairs(keys) do early[#early + 1] = key end end
		changed(keys)
	end)
	kept.list_all(function(all)
		local known, others = {}, {} --: is(known, List(String)); is(others, List(settable_in_store.Move))
		for _, held in ipairs(all) do
			local path, key = o.path_of(held.key), key_of(held.key)
			if path then known[#known + 1] = path end
			-- Kept under another address of the thing, before there was one key for each.
			if key ~= held.key then others[#others + 1] = { from = held.key, to = key } end
		end
		paths.put_all(known)
		is_read = true
		-- What changed while the store was asked may not be in its answer.
		note(early)
		if #others > 0 then kept.carry(others, "Keep properties under one address of each thing", function() end) end
		local runs = waiting
		waiting = {}
		for _, run in ipairs(runs) do run() end
	end)
	local function moved(from, to, told)
		--: is(from, String); is(to, String); is(told, Function({ String }, {}))
		if not is_read then
			waiting[#waiting + 1] = function() moved(from, to, told) end
			return
		end
		local moves = {} --: is(moves, List(settable_in_store.Move))
		for _, path in ipairs(paths.from(from, from .. "/")) do moves[#moves + 1] = { from = o.at_of(path), to = o.at_of(to .. path:sub(#from + 1)) } end
		if #moves == 0 then return end
		kept.carry(moves, "Carry properties along with a move", function(done)
			local why = done.is ~= "done" and results.why(done) or nil
			if why then told(why) end
		end)
	end
	--: is_function(moved, { String, String, Function({ String }, {}) }, {})
	local function kind_of(name)
		--: is(name, String)
		return kinds and kinds.of(name) or nil
	end
	--: is_function(kind_of, { String }, { Optional(property_kind.Kind) })

	-- The file is looked up for each call: a change of its attributes makes it another version, which the one that was found before isn't.
	local function own_of(path)
		--: is(path, String)
		local place, name = path:match("^(.*)/([^/]+)/*$")
		local function with_file(told, run)
			--: is(told, Function({ results.Trouble }, {})); is(run, Function({ folders.PlacedFile }, { Running }))
			local running = { stop = function() end } --: is(running, Running)
			if not place or not name then
				told(results.failed(NO_FILE))
				return running
			end
			running = o.folder(place == "" and "/" or place).find_one(name, function(found)
				if found.is ~= "done" then return told(found) end
				local entry = found.value
				if not entry or entry.is ~= "file" then return told(results.failed(NO_FILE)) end
				running = run(entry)
			end)
			return { stop = function() running.stop() end }
		end
		--: is_function(with_file, { Function({ results.Trouble }, {}), Function({ folders.PlacedFile }, { Running }) }, { Running })
		local function changing(how)
			--: is(how, String)
			local function change(this_property, told)
				--: is(this_property, property.Property); is(told, results.Told(Nothing))
				return with_file(function(trouble) told(trouble) end, function(entry)
					local file = entry.file
					local set, add, remove = file.set_property, file.add_another_property, file.remove_property
					if how == "set" and set then return set(this_property, told) end
					if how == "add another" and add then return add(this_property, told) end
					if how == "remove" and remove then return remove(this_property, told) end
					told(results.failed(NO_FILE))
					return { stop = function() end }
				end)
			end
			--: is(change, settable.Change)
			return change
		end
		--: is_function(changing, { String }, { settable.Change })
		local own = { list = function(told)
			return with_file(function(trouble) told(trouble) end, function(entry)
				local list = entry.file.list_properties
				if not list then
					told(results.failed(NO_FILE))
					return { stop = function() end }
				end
				return list(told)
			end)
		end, set = changing("set"), add_another = changing("add another"), remove = changing("remove") } --: is(own, settable.Settable)
		return own
	end
	--: is_function(own_of, { String }, { settable.Settable })

	local function of(one)
		--: is(one, Thing)
		local path, beside = o.path_of(one.at), kept.of(key_of(one.at))
		if not path then return beside end
		return settable.either(settable_as_text(own_of(path), kind_of), beside)
	end
	--: is_function(of, { Thing }, { settable.Settable })

	local function called(things)
		--: is(things, List(Thing))
		local first = things[1]
		return #things == 1 and first and "“" .. first.name .. "”" or #things .. " items"
	end
	--: is_function(called, { List(Thing) }, { String })

	-- Does the steps one after the other, each: first what it takes, then what it puts; or the other way round and from the last to the first, to take a step back.
	local function walk(steps, is_back, ended)
		--: is(steps, List(Step)); is(is_back, Boolean); is(ended, Function({ Optional(String) }, {}))
		-- Also of those whose own storage changed, which the store doesn't tell of, and of those that were changed before one failed.
		local function hear(why)
			--: is(why, Optional(String))
			local keys = {} --: is(keys, List(String))
			for i, step in ipairs(steps) do keys[i] = step.key end
			changed(keys)
			ended(why)
		end
		--: is_function(hear, { Optional(String) }, {})
		local function go_on(i)
			--: is(i, Number)
			local step = steps[is_back and #steps + 1 - i or i]
			if not step then return hear(nil) end
			local gone, come = is_back and step.put or step.taken, is_back and step.taken or step.put
			local function put(j)
				--: is(j, Number)
				local one = come[j]
				if not one then return go_on(i + 1) end
				step.on.add_another(one, function(done) if done.is == "done" then put(j + 1) else hear(results.why(done)) end end)
			end
			--: is_function(put, { Number }, {})
			local function take(j)
				--: is(j, Number)
				local one = gone[j]
				if not one then return put(1) end
				step.on.remove(one, function(done) if done.is == "done" then take(j + 1) else hear(results.why(done)) end end)
			end
			--: is_function(take, { Number }, {})
			take(1)
		end
		--: is_function(go_on, { Number }, {})
		go_on(1)
	end
	--: is_function(walk, { List(Step), Boolean, Function({ Optional(String) }, {}) }, {})

	-- plan(now) -> what a thing with these properties loses and gets. text: what the step is called, for Undo.
	local function run(things, text, plan, told, finish)
		--: is(things, List(Thing)); is(text, String); is(told, doing.Done); is(finish, Function({}, {}))
		--: is(plan, Function({ List(property.Property) }, { List(property.Property), List(property.Property) }))
		local steps = {} --: is(steps, List(Step))
		local function read(i)
			--: is(i, Number)
			local one = things[i]
			if not one then
				return walk(steps, false, function(why)
					if why then told(nil, "Can't " .. text .. ": " .. why) else told({ text = text, back = function(hear) walk(steps, true, hear) end, forth = function(hear) walk(steps, false, hear) end }, "") end
					finish()
				end)
			end
			local on = of(one)
			on.list(function(listed)
				if listed.is ~= "done" then
					told(nil, "Can't read the properties of “" .. one.name .. "”: " .. results.why(listed))
					return finish()
				end
				local taken, put = plan(listed.value)
				if #taken + #put > 0 then steps[#steps + 1] = { key = key_of(one.at), on = on, taken = taken, put = put } end
				read(i + 1)
			end)
		end
		--: is_function(read, { Number }, {})
		read(1)
	end
	--: is_function(run, { List(Thing), String, Function({ List(property.Property) }, { List(property.Property), List(property.Property) }), doing.Done, Function({}, {}) }, {})

	local function as_typed(words)
		--: is(words, String)
		local text = words:match("^%s*(.-)%s*$") or ""
		local out = {} --: is(out, List(invoking.Choice))
		if text ~= "" then out[1] = { value = text, label = text } end
		return out
	end
	--: is_function(as_typed, { String }, { List(invoking.Choice) })

	local function actions_of(things, told)
		--: is(things, List(Thing)); is(told, doing.Done)
		local out = {} --: is(out, List(invoking.Action))
		if #things == 0 then return out end
		local names, values, is_name, is_value = {}, { { value = "", label = "No value" } }, {}, {}
		--: is(names, List(invoking.Choice)); is(values, List(invoking.Choice)); is(is_name, Set(String)); is(is_value, Set(String))
		for _, one in ipairs(kept.recent()) do
			if one.is ~= "text" then continue
			else
				local name = one.name == TAG and one.text or one.name
				if not is_name[name] then names[#names + 1], is_name[name] = { value = name, label = name, note = one.name == TAG and "No value" or nil }, true end
				if one.name ~= TAG and not is_value[one.text] then values[#values + 1], is_value[one.text] = { value = one.text, label = one.text, note = one.name }, true end
			end
		end
		out[1] = { id = "set_property", needs = { { name = "name", wants = "property name", label = "Property name", choices = names, typed = as_typed }, { name = "value", wants = "property value", label = "Value", choices = values, typed = as_typed, for_given = function(given)
			local name = given.name
			local kind = type(name) == "string" and kind_of(name) or nil
			return kind and type(name) == "string" and property_kinds.value_param(kind, name, kept.recent()) or nil
		end } }, run = function(given, context)
			local name, value = given.name, given.value
			if type(name) ~= "string" or name == "" or type(value) ~= "string" then return context.finish() end
			local kind = value ~= "" and kind_of(name) or nil
			local new, is_one_of_many = M.meant(name, value)
			local all, why = { new }, nil --: is(all, List(property.Property)); is(why, Optional(String))
			if kind then
				local of_kind, no = property_kind.value(kind, name, value)
				all, why, is_one_of_many = of_kind or {}, no, false
			end
			if why then
				told(nil, "Can't set “" .. name .. "”: " .. why .. ".")
				return context.finish()
			end
			local said = {} --: is(said, List(String))
			for i, one in ipairs(all) do
				kept.note_used(one)
				said[i] = i == 1 and M.said(one) or property_kind.said(one)
			end
			run(things, "set “" .. table.concat(said, ", ") .. "” on " .. called(things), function(now)
				local taken, put = {}, {} --: is(taken, List(property.Property)); is(put, List(property.Property))
				for _, one in ipairs(now) do
					local stays = one.name ~= name or is_one_of_many
					for _, each in ipairs(all) do stays = stays or settable.is_same(one, each) end
					if not stays then taken[#taken + 1] = one end
				end
				for _, each in ipairs(all) do
					local is_there = false
					for _, one in ipairs(now) do is_there = is_there or settable.is_same(one, each) end
					if not is_there then put[#put + 1] = each end
				end
				return taken, put
			end, told, context.finish)
		end }
		out[2] = { id = "remove_property", needs = { { name = "name", wants = "property name", label = "Property name", choices = names, typed = as_typed } }, run = function(given, context)
			local name = given.name
			if type(name) ~= "string" or name == "" then return context.finish() end
			run(things, "remove “" .. name .. "” from " .. called(things), function(now)
				local taken = {} --: is(taken, List(property.Property))
				for _, one in ipairs(now) do if one.name == name and one.name ~= TAG or one.name == TAG and M.said(one) == name then taken[#taken + 1] = one end end
				return taken, {}
			end, told, context.finish)
		end }
		if kinds then out[3] = property_kinds.action(kinds, names, told, function() changed(nil) end) end
		return out
	end
	--: is_function(actions_of, { List(Thing), doing.Done }, { List(invoking.Action) })

	-- Files on a disk are found by their own properties where files are searched (everything.looking). What the store keeps isn't on any file, so it's asked here.
	local function source(id, label, scope, open)
		--: is(id, String); is(label, String); is(scope, List(String)); is(open, Function({ String, String }, {}))
		local found = { id = id, label = label, scope = scope, asked = "always", open = function(_)
			return { ask = function(words, add, ended)
				--: is(words, String); is(add, Function({ List(sources.Entry) }, {})); is(ended, Function({ Optional(String) }, {}))
				local conditions = typed_search(words, kind_of)
				if #conditions == 0 then
					ended()
					return nil
				end
				local is_stopped = false
				kept.list_all(function(all)
					if is_stopped then return end
					local out, unnamed = {}, {} --: is(out, List(sources.Entry)); is(unnamed, List(Unnamed))
					for _, held in ipairs(all) do
						local at = held.key
						local _, last = thing.place_of(at)
						local name = percent.decoded(last or at:match("([^/]*)$") or at)
						-- What has a title is called that: the end of a web address says little.
						local title = property.texts(held.properties, property.names.title)[1]
						if title then name = title end
						local known, said = { property.title(name) }, {} --: is(known, List(property.Property)); is(said, List(String))
						-- First where it is, as every found row says it, whatever place that is.
						local where = o.where and o.where(at) or ""
						if where ~= "" then said[1] = where end
						for _, one in ipairs(held.properties) do if not (title and one.name == property.names.title) then said[#said + 1] = M.said(one) end end
						for _, one in ipairs(property_kind.readings(held.properties)) do known[#known + 1] = one end
						if title and where ~= at then said[#said + 1] = at end
						if #out < MOST_FOUND and property.fits(known, conditions) == true then
							local item = { key = "set " .. at, label = name, note = table.concat(said, " · "), run = function() end } --: is(item, palettes.Item)
							item.run = function() open(at, item.label) end
							out[#out + 1] = { item = item, fit = 5, opens = at }
							if not title and not o.path_of(at) then unnamed[#unnamed + 1] = { item = item, at = at } end
						end
					end
					local function name_from(i)
						--: is(i, Number)
						local one, find = unnamed[i], o.find
						if is_stopped then return end
						if not one or not find then
							add(out)
							return ended()
						end
						find(one.at, function(found)
							if found.is == "there" and found.name ~= "" then one.item.label = found.name
							elseif found.is == "gone" then one.item.note = "Missing · " .. (one.item.note or "") end
							name_from(i + 1)
						end)
					end
					--: is_function(name_from, { Number }, {})
					name_from(1)
				end)
				return { stop = function() is_stopped = true end }
			end }, nil
		end } --: is(found, sources.Source)
		return found
	end
	--: is_function(source, { String, String, List(String), Function({ String, String }, {}) }, { sources.Source })

	local function find_kept(words, told, among)
		--: is(words, String); is(told, Function({ List(Kept) }, {})); is(among, Optional(List(String)))
		local conditions = typed_search(words, kind_of)
		if #conditions == 0 then return told({}) end
		local function fitting(all)
			--: is(all, List(settable_in_store.Held))
			local out = {} --: is(out, List(Kept))
			for _, held in ipairs(all) do
				local at = held.key
				local _, last = thing.place_of(at)
				local name = percent.decoded(last or at:match("([^/]*)$") or at)
				local known = { property.title(name) } --: is(known, List(property.Property))
				-- A text that was set before its name got a kind is still a text here, and is compared as what it's written as, like a file's.
				for _, one in ipairs(property_kind.readings(held.properties)) do known[#known + 1] = one end
				-- Called by its title, as the source calls it.
				if property.fits(known, conditions) == true then out[#out + 1] = { at = at, name = property.texts(held.properties, property.names.title)[1] or name } end
			end
			told(out)
		end
		--: is_function(fitting, { List(settable_in_store.Held) }, {})
		if not among then return kept.list_all(fitting) end
		local some = {} --: is(some, List(settable_in_store.Held))
		for _, key in ipairs(among) do
			local properties = kept.held(key)
			if #properties > 0 then some[#some + 1] = { key = key, properties = properties } end
		end
		fitting(some)
	end
	--: is_function(find_kept, { String, Function({ List(Kept) }, {}), Optional(List(String)) }, {})

	local function names()
		local out, has = kinds and kinds.names() or {}, {} --: is(has, Set(String))
		for _, name in ipairs(out) do has[name] = true end
		for _, one in ipairs(kept.recent()) do if not has[one.name] then out[#out + 1], has[one.name] = one.name, true end end
		if not has[TAG] then out[#out + 1] = TAG end
		table.sort(out)
		return out
	end
	--: is_function(names, {}, { List(String) })
	local own = { of = of, key_of = key_of, moved = moved, actions_of = actions_of, source = source, find_kept = find_kept, kind_of = kind_of, names = names, follow = function(hear)
		hearers[hear] = true
		return function() hearers[hear] = nil end
	end, suggest = function(knows_metadata, scopes) return typed_conditions.new({ names = names, kind_of = kind_of, recent = kept.recent, today = o.today, knows_metadata = knows_metadata, scopes = scopes }) end } --: is(own, SetProperties)
	return own
end
--: is_function(M.new, { Options }, { SetProperties })

return M
