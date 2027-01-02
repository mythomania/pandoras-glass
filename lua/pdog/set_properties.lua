-- Setting and removing properties of things, as actions: any name with any value, on one thing or on all that are chosen, each as one step that Undo takes back
-- (search.editable_properties; docs/properties.md).
--
--   set_properties.new(options) -> SetProperties; options:
--     kept: a search.stored_editable_properties InStore, which has the properties of what can't keep them itself, and what was set recently
--     path_of(at) -> the path on a disk of this computer, or nil. at_of(path) -> the address of what is at a path. folder(path): the folder there (folders.folder)
--     kinds: the kinds declared for names (search.stored_property_types); nil: every value is a text
--     where(at) -> what a found row says of where the thing at an address is: its folder, the trash, a list, a web address; nil: the rows don't say
--     find(at, told): pdog.address_resolution's. With it, the source calls a found thing that has no path and no title as what is at its address is called now, and
--       notes one that isn't there any more as missing; nil: it's called by the end of its address
--     today() -> the day it is where the person is, for offering days; nil: none are offered
--   SetProperties:
--     key_of(at) -> what the properties of the thing at this address are kept under: the same for all addresses of a thing. What is on a disk has many addresses
--       (as an item of its folder, or of a folder further out), so its key is the one address that its path has; anything else has its address
--     of(thing) -> its Settable: of a file on a disk its own properties, and the kept ones for what the file doesn't take; of anything else the kept ones, by its key
--       Nobody tells this of a move: `kept` has them by what a thing is (pdog.address_references), so they're with the thing wherever it is
--     actions_of(things, told) -> "set_property" and "remove_property" for these things. told: pdog.undoable_actions's Done
--       set_property takes `name` and `value`. Without a value the property is only there, which search.property calls a tag with this name; one that is there stays.
--       With a value it replaces what the thing has under that name, but a "tag", of which a thing has any number
--       remove_property takes `name`: every property of that name goes, and the one without a value that is called so
--       With `kinds`: the value of a name with a declared kind is asked and read as that kind says, and "set_property_kind" declares one (pdog.property_kinds)
--     kind_of(name) -> the declared Kind, or nil. names() -> the names that a person may want to see of things: those with a kind, and those that were set lately
--     suggest(knows_metadata, scopes) -> how a condition about them that is being typed could go on (pdog.typed_conditions.new, with these names)
--     follow(hear) -> stops it. hear(keys): the properties of the things with these keys (key_of) are different now, whoever changed them here: an action, Undo, an
--       import, a move. nil: of any, such as after a kind was declared
--     source(id, label, scope, open) -> a Source of the search window (pdog.palette_sources): the things whose properties are kept in the store, found by them as typed
--       (pdog.search_query). open(at, name): shows what is at an address
--     find_kept(words, told, among): told(all): the address and name of each thing whose properties in the store fit the words, as that source finds them, without a limit.
--       name: its title if it has one, else the end of its address. among: only of the things with these keys; nil: of all that the store has
local days = require("times.days")
local doing = require("pdog.undoable_actions")
local folders = require("folders.folder")
local invoking = require("actions.action")
local palettes = require("ui.palette")
local percent = require("web.percent_encoding")
local kinds_in_store = require("search.stored_property_types")
local property = require("search.property")
local property_kind = require("search.property_type")
local property_kinds = require("pdog.property_kinds")
local results = require("results")
local settable = require("search.editable_properties")
local settable_as_text = require("search.text_editable_properties")
local settable_in_store = require("search.stored_editable_properties")
local sources = require("pdog.palette_sources")
local thing = require("pdog.resource")
local things_at = require("pdog.address_resolution")
local finders = require("pdog.command_palette")
local typed_conditions = require("pdog.condition_input")
local typed_search = require("pdog.search_query")

local M = {}

--: local Thing = thing.Resource
--: local Running = results.Operation
--: local Nothing = results.NoValue
--: Options = {
--:   kept = settable_in_store.EditablePropertyStore,
--:   path_of = Function({ String }, { Optional(String) }),
--:   at_of = Function({ String }, { String }),
--:   folder = Function({ String }, { folders.Folder }),
--:   kinds = Optional(kinds_in_store.PropertyTypeStore),
--:   find = Optional(Function({ String, Function({ things_at.Found }, {}) }, {})),
--:   where = Optional(Function({ String }, { String })),
--:   today = Optional(Function({}, { days.Day })),
--: }
--: is_data_type(Options)
-- A result of the source whose name is still to be asked for.
--: Unnamed = {
--:   item = palettes.PaletteItem,
--:   at = String,
--: }
--: Kept = {
--:   at = String,
--:   name = String,
--: }
local SetProperties = {} --: is_interface(SetProperties)
function SetProperties.find_kept(search_text, on_kept_things_found, property_names)
	--: is(search_text, String); is(on_kept_things_found, Function({ List(Kept) }, {})); is(property_names, Optional(List(String)))
	--: returns()
end
function SetProperties.key_of(thing_address)
	--: is(thing_address, String)
	--: returns(String)
end
function SetProperties.of(thing_resource)
	--: is(thing_resource, Thing)
	--: returns(settable.EditableProperties)
end
function SetProperties.actions_of(thing_resources, on_action_done)
	--: is(thing_resources, List(Thing)); is(on_action_done, doing.Done)
	--: returns(List(invoking.Action))
end
function SetProperties.source(source_id, source_label, property_names, open_thing_at)
	--: is(source_id, String); is(source_label, String); is(property_names, List(String)); is(open_thing_at, Function({ String, String }, {}))
	--: returns(sources.Source)
end
function SetProperties.kind_of(property_name)
	--: is(property_name, String)
	--: returns(Optional(property_kind.PropertyType))
end
function SetProperties.names()
	--: returns(List(String))
end
function SetProperties.follow(on_kept_properties_changed)
	--: is(on_kept_properties_changed, Function({ Optional(List(String)) }, {}))
	--: returns(Function({}, {}))
end
function SetProperties.suggest(suggests_for_search, list_more_property_names)
	--: is(suggests_for_search, Boolean); is(list_more_property_names, Optional(Function({}, { List(String) })))
	--: returns(finders.Conditions)
end

-- One thing's part of a step: what it lost and what it got.
--: Step = {
--:   key = String,
--:   on = settable.EditableProperties,
--:   taken = List(property.Property),
--:   put = List(property.Property),
--: }

local TAG = property.names.tag
local NO_FILE = "it can't keep properties itself"
-- So many of what the store keeps are offered for a text.
local MOST_FOUND = 20

-- As people read one: "to read", "for: the harbor project".
function M.format_property(one)
	--: is(one, property.Property)
	--: returns(String)
	if one.discriminator == "text" and one.name == TAG then return one.text end
	return one.name .. ": " .. property_kind.display_text_from_property(one)
end

-- The property that a name and a value mean, and whether a thing can have several of that name.
function M.meant(name, value)
	--: is(name, String); is(value, String)
	--: returns(property.Property, Boolean)
	if value == "" then return property.create_tag_property(name), true end
	return { discriminator = "text", name = name, text = value }, name == TAG
end

function M.new(o)
	--: is(o, Options)
	--: returns(SetProperties)
	local kept, kinds = o.kept, o.kinds
	local hearers = {} --: is(hearers, Map(Function({ Optional(List(String)) }, {}), Boolean))
	local function changed(keys)
		--: is(keys, Optional(List(String)))
		--: returns()
		local all = {} --: is(all, List(Function({ Optional(List(String)) }, {})))
		for hear in pairs(hearers) do all[#all + 1] = hear end
		for _, hear in ipairs(all) do hear(keys) end
	end
	local function key_of(at)
		--: is(at, String)
		--: returns(String)
		local path = o.path_of(at)
		return path and o.at_of(path) or at
	end

	kept.subscribe_to_changed_items(changed)
	kept.list_items_with_properties(function(all)
		local others = {} --: is(others, List(settable_in_store.PropertyMove))
		for _, held in ipairs(all) do
			local key = key_of(held.key)
			-- Kept under another address of the thing, before there was one key for each.
			if key ~= held.key then others[#others + 1] = { source_key = held.key, destination_key = key } end
		end
		if #others > 0 then kept.move_properties(others, "Keep properties under one address of each thing", function() end) end
	end)
	local function kind_of(name)
		--: is(name, String)
		--: returns(Optional(property_kind.PropertyType))
		return kinds and kinds.find_property_type(name) or nil
	end

	-- The file is looked up for each call: a change of its attributes makes it another version, which the one that was found before isn't.
	local function own_of(path)
		--: is(path, String)
		--: returns(settable.EditableProperties)
		local place, name = path:match("^(.*)/([^/]+)/*$")
		local function with_file(told, run)
			--: is(told, Function({ results.ErrorResult }, {})); is(run, Function({ folders.FileEntry }, { Running }))
			--: returns(Running)
			local running = { cancel = function() end } --: is(running, Running)
			if not place or not name then
				told(results.failed(NO_FILE))
				return running
			end
			running = o.folder(place == "" and "/" or place).find_entry_by_name(name, function(found)
				if found.discriminator ~= "done" then return told(found) end
				local entry = found.value
				if not entry or entry.discriminator ~= "file" then return told(results.failed(NO_FILE)) end
				running = run(entry)
			end)
			return { cancel = function() running.cancel() end }
		end
		local function changing(how)
			--: is(how, String)
			--: returns(settable.ChangeProperty)
			local function change(this_property, told)
				--: is(this_property, property.Property); is(told, results.ResultCallback(Nothing))
				return with_file(function(trouble) told(trouble) end, function(entry)
					local file = entry.file
					local set, add, remove = file.set_property, file.add_another_property, file.remove_property
					if how == "set" and set then return set(this_property, told) end
					if how == "add another" and add then return add(this_property, told) end
					if how == "remove" and remove then return remove(this_property, told) end
					told(results.failed(NO_FILE))
					return { cancel = function() end }
				end)
			end
			--: is(change, settable.ChangeProperty)
			return change
		end
		local own = { list_properties = function(told)
			return with_file(function(trouble) told(trouble) end, function(entry)
				local list = entry.file.list_properties
				if not list then
					told(results.failed(NO_FILE))
					return { cancel = function() end }
				end
				return list(told)
			end)
		end, set_property = changing("set"), add_another_property = changing("add another"), remove_property = changing("remove") } --: is(own, settable.EditableProperties)
		return own
	end

	local function of(one)
		--: is(one, Thing)
		--: returns(settable.EditableProperties)
		local path, beside = o.path_of(one.address), kept.get_editable_properties(key_of(one.address))
		if not path then return beside end
		return settable.combine_with_fallback(settable_as_text(own_of(path), kind_of), beside)
	end

	local function called(things)
		--: is(things, List(Thing))
		--: returns(String)
		local first = things[1]
		return #things == 1 and first and "“" .. first.name .. "”" or #things .. " items"
	end

	-- Does the steps one after the other, each: first what it takes, then what it puts; or the other way round and from the last to the first, to take a step back.
	local function walk(steps, is_back, ended)
		--: is(steps, List(Step)); is(is_back, Boolean); is(ended, Function({ Optional(String) }, {}))
		--: returns()
		-- Also of those whose own storage changed, which the store doesn't tell of, and of those that were changed before one failed.
		local function hear(why)
			--: is(why, Optional(String))
			--: returns()
			local keys = {} --: is(keys, List(String))
			for i, step in ipairs(steps) do keys[i] = step.key end
			changed(keys)
			ended(why)
		end
		local function go_on(i)
			--: is(i, Number)
			--: returns()
			local step = steps[is_back and #steps + 1 - i or i]
			if not step then return hear(nil) end
			local gone, come = is_back and step.put or step.taken, is_back and step.taken or step.put
			local function put(j)
				--: is(j, Number)
				--: returns()
				local one = come[j]
				if not one then return go_on(i + 1) end
				step.on.add_another_property(one, function(done) if done.discriminator == "done" then put(j + 1) else hear(results.error_message_from_result(done)) end end)
			end
			local function take(j)
				--: is(j, Number)
				--: returns()
				local one = gone[j]
				if not one then return put(1) end
				step.on.remove_property(one, function(done) if done.discriminator == "done" then take(j + 1) else hear(results.error_message_from_result(done)) end end)
			end
			take(1)
		end
		go_on(1)
	end

	-- plan(now) -> what a thing with these properties loses and gets. text: what the step is called, for Undo.
	local function run(things, text, plan, told, finish)
		--: is(things, List(Thing)); is(text, String); is(told, doing.Done); is(finish, Function({}, {}))
		--: is(plan, Function({ List(property.Property) }, { List(property.Property), List(property.Property) }))
		--: returns()
		local steps = {} --: is(steps, List(Step))
		local function read(i)
			--: is(i, Number)
			--: returns()
			local one = things[i]
			if not one then
				return walk(steps, false, function(why)
					if why then told(nil, "Can't " .. text .. ": " .. why) else told({ text = text, back = function(hear) walk(steps, true, hear) end, forth = function(hear) walk(steps, false, hear) end }, "") end
					finish()
				end)
			end
			local on = of(one)
			on.list_properties(function(listed)
				if listed.discriminator ~= "done" then
					told(nil, "Can't read the properties of “" .. one.name .. "”: " .. results.error_message_from_result(listed))
					return finish()
				end
				local taken, put = plan(listed.value)
				if #taken + #put > 0 then steps[#steps + 1] = { key = key_of(one.address), on = on, taken = taken, put = put } end
				read(i + 1)
			end)
		end
		read(1)
	end

	local function as_typed(words)
		--: is(words, String)
		--: returns(List(invoking.ParameterChoice))
		local text = words:match("^%s*(.-)%s*$") or ""
		local out = {} --: is(out, List(invoking.ParameterChoice))
		if text ~= "" then out[1] = { value = text, label = text } end
		return out
	end

	local function actions_of(things, told)
		--: is(things, List(Thing)); is(told, doing.Done)
		--: returns(List(invoking.Action))
		local out = {} --: is(out, List(invoking.Action))
		if #things == 0 then return out end
		local names, values, is_name, is_value = {}, { { value = "", label = "No value" } }, {}, {}
		--: is(names, List(invoking.ParameterChoice)); is(values, List(invoking.ParameterChoice)); is(is_name, Set(String)); is(is_value, Set(String))
		for _, one in ipairs(kept.list_recent_properties()) do
			if one.discriminator ~= "text" then continue
			else
				local name = one.name == TAG and one.text or one.name
				if not is_name[name] then names[#names + 1], is_name[name] = { value = name, label = name, secondary_text = one.name == TAG and "No value" or nil }, true end
				if one.name ~= TAG and not is_value[one.text] then values[#values + 1], is_value[one.text] = { value = one.text, label = one.text, secondary_text = one.name }, true end
			end
		end
		out[1] = { id = "set_property", required_parameters = { { name = "name", value_type = "property name", label = "Property name", choices = names, list_choices_for_input = as_typed }, { name = "value", value_type = "property value", label = "Value", choices = values, list_choices_for_input = as_typed, resolve_with_arguments = function(given)
			local name = given.name
			local kind = type(name) == "string" and kind_of(name) or nil
			return kind and type(name) == "string" and property_kinds.value_param(kind, name, kept.list_recent_properties()) or nil
		end } }, run = function(given, context)
			local name, value = given.name, given.value
			if type(name) ~= "string" or name == "" or type(value) ~= "string" then return context.finish() end
			local kind = value ~= "" and kind_of(name) or nil
			local new, is_one_of_many = M.meant(name, value)
			local all, why = { new }, nil --: is(all, List(property.Property)); is(why, Optional(String))
			if kind then
				local of_kind, no = property_kind.properties_from_input(kind, name, value)
				all, why, is_one_of_many = of_kind or {}, no, false
			end
			if why then
				told(nil, "Can't set “" .. name .. "”: " .. why .. ".")
				return context.finish()
			end
			local said = {} --: is(said, List(String))
			for i, one in ipairs(all) do
				kept.record_recent_property(one)
				said[i] = i == 1 and M.format_property(one) or property_kind.display_text_from_property(one)
			end
			run(things, "set “" .. table.concat(said, ", ") .. "” on " .. called(things), function(now)
				local taken, put = {}, {} --: is(taken, List(property.Property)); is(put, List(property.Property))
				for _, one in ipairs(now) do
					local stays = one.name ~= name or is_one_of_many
					for _, each in ipairs(all) do stays = stays or settable.is_same_property(one, each) end
					if not stays then taken[#taken + 1] = one end
				end
				for _, each in ipairs(all) do
					local is_there = false
					for _, one in ipairs(now) do is_there = is_there or settable.is_same_property(one, each) end
					if not is_there then put[#put + 1] = each end
				end
				return taken, put
			end, told, context.finish)
		end }
		out[2] = { id = "remove_property", required_parameters = { { name = "name", value_type = "property name", label = "Property name", choices = names, list_choices_for_input = as_typed } }, run = function(given, context)
			local name = given.name
			if type(name) ~= "string" or name == "" then return context.finish() end
			run(things, "remove “" .. name .. "” from " .. called(things), function(now)
				local taken = {} --: is(taken, List(property.Property))
				for _, one in ipairs(now) do if one.name == name and one.name ~= TAG or one.name == TAG and M.format_property(one) == name then taken[#taken + 1] = one end end
				return taken, {}
			end, told, context.finish)
		end }
		if kinds then out[3] = property_kinds.action(kinds, names, told, function() changed(nil) end) end
		return out
	end

	-- Files on a disk are found by their own properties where files are searched (pdog.open_folder_search). What the store keeps isn't on any file, so it's asked here.
	local function source(id, label, scope, open)
		--: is(id, String); is(label, String); is(scope, List(String)); is(open, Function({ String, String }, {}))
		--: returns(sources.Source)
		local found = { id = id, label = label, scope = scope, activation_condition = "always", open = function(_)
			return { ask = function(words, add, ended)
				--: is(words, String); is(add, Function({ List(sources.Entry) }, {})); is(ended, Function({ Optional(String) }, {}))
				local conditions = typed_search(words, kind_of)
				if #conditions == 0 then
					ended()
					return nil
				end
				local is_stopped = false
				kept.list_items_with_properties(function(all)
					if is_stopped then return end
					local out, unnamed = {}, {} --: is(out, List(sources.Entry)); is(unnamed, List(Unnamed))
					for _, held in ipairs(all) do
						local at = held.key
						local _, last = thing.split_entry_address(at)
						local name = percent.decode(last or at:match("([^/]*)$") or at)
						-- What has a title is called that: the end of a web address says little.
						local title = property.list_texts(held.properties, property.names.title)[1]
						if title then name = title end
						local known, said = { property.create_title_property(name) }, {} --: is(known, List(property.Property)); is(said, List(String))
						-- First where it is, as every found row says it, whatever place that is.
						local where = o.where and o.where(at) or ""
						if where ~= "" then said[1] = where end
						for _, one in ipairs(held.properties) do if not (title and one.name == property.names.title) then said[#said + 1] = M.format_property(one) end end
						for _, one in ipairs(property_kind.with_values_parsed_from_texts(held.properties)) do known[#known + 1] = one end
						if title and where ~= at then said[#said + 1] = at end
						if #out < MOST_FOUND and property.matches_conditions(known, conditions) == true then
							local item = { key = "set " .. at, label = name, secondary_text = table.concat(said, " · "), run = function() end } --: is(item, palettes.PaletteItem)
							item.run = function() open(at, item.label) end
							out[#out + 1] = { item = item, fit = 5, opens = at }
							if not title and not o.path_of(at) then unnamed[#unnamed + 1] = { item = item, at = at } end
						end
					end
					local function name_from(i)
						--: is(i, Number)
						--: returns()
						local one, find = unnamed[i], o.find
						if is_stopped then return end
						if not one or not find then
							add(out)
							return ended()
						end
						find(one.at, function(found)
							if found.discriminator == "there" and found.name ~= "" then one.item.label = found.name
							elseif found.discriminator == "gone" then one.item.secondary_text = "Missing · " .. (one.item.secondary_text or "") end
							name_from(i + 1)
						end)
					end
					name_from(1)
				end)
				return { cancel = function() is_stopped = true end }
			end }, nil
		end } --: is(found, sources.Source)
		return found
	end

	local function find_kept(words, told, among)
		--: is(words, String); is(told, Function({ List(Kept) }, {})); is(among, Optional(List(String)))
		--: returns()
		local conditions = typed_search(words, kind_of)
		if #conditions == 0 then return told({}) end
		local function fitting(all)
			--: is(all, List(settable_in_store.ItemProperties))
			--: returns()
			local out = {} --: is(out, List(Kept))
			for _, held in ipairs(all) do
				local at = held.key
				local _, last = thing.split_entry_address(at)
				local name = percent.decode(last or at:match("([^/]*)$") or at)
				local known = { property.create_title_property(name) } --: is(known, List(property.Property))
				-- A text that was set before its name got a kind is still a text here, and is compared as what it's written as, like a file's.
				for _, one in ipairs(property_kind.with_values_parsed_from_texts(held.properties)) do known[#known + 1] = one end
				-- Called by its title, as the source calls it.
				if property.matches_conditions(known, conditions) == true then out[#out + 1] = { at = at, name = property.list_texts(held.properties, property.names.title)[1] or name } end
			end
			told(out)
		end
		if not among then return kept.list_items_with_properties(fitting) end
		local some = {} --: is(some, List(settable_in_store.ItemProperties))
		for _, key in ipairs(among) do
			local properties = kept.get_properties(key)
			if #properties > 0 then some[#some + 1] = { key = key, properties = properties } end
		end
		fitting(some)
	end

	local function names()
		--: returns(List(String))
		local out, has = kinds and kinds.list_names_with_type() or {}, {} --: is(has, Set(String))
		for _, name in ipairs(out) do has[name] = true end
		for _, one in ipairs(kept.list_recent_properties()) do if not has[one.name] then out[#out + 1], has[one.name] = one.name, true end end
		if not has[TAG] then out[#out + 1] = TAG end
		table.sort(out)
		return out
	end
	local own = { of = of, key_of = key_of, actions_of = actions_of, source = source, find_kept = find_kept, kind_of = kind_of, names = names, follow = function(hear)
		hearers[hear] = true
		return function() hearers[hear] = nil end
	end, suggest = function(knows_metadata, scopes) return typed_conditions.new({ names = names, kind_of = kind_of, recent = kept.list_recent_properties, today = o.today, knows_metadata = knows_metadata, scopes = scopes }) end } --: is(own, SetProperties)
	return own
end

return M
