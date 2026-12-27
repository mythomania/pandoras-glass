-- Shows the trash as a folder is shown: everything.list_view's view over the rows of files.trashed, each with the file or folder that it is in the trash, so that an item
-- opens, previews, is dragged and is deleted as anywhere else. It has what a folder has no column for: where an item was, and when it was trashed.
--
--   trash(o, of) -> a Way. o: as everything.list_view has them. of: id: of the Way. shows: the type of the listing. kind: what can be shown, sorted and filtered
--     (list_kinds.trash). labels: of the actions that are worded for this kind of list, by their ids (everything.shipped's list_labels). shown(path): as a path is written for people
--     origin: the name of the rows' property that says where an item was (files.trashed's ORIGIN). nil: the rows only say where the items are (everything.search_rows): an
--       item is called as it is there, and the part "folder" is the path of the folder that it's in
--
-- The rows say where the items are; the folders of the trash that have them are listed as folders (with what is hidden, as a name with a dot is an item like any other),
-- and a row whose item isn't in its folder isn't shown. Everything is read again when the listing says that something changed, paced as a folder's.
-- Not here, of what a folder's view has: columns of what is inside files, the size of a folder with its contents, the squares, and playing an audio file in the list.
local arranging = require("everything.arranging")
local disk = require("everything.disk")
local json = require("web.json")
local kinds = require("files.kinds")
local list_steps = require("everything.list_steps")
local list_view = require("everything.list_view")
local listed = require("everything.listed")
local paced = require("everything.paced")
local property = require("finding.property")
local results = require("results")
local thing = require("everything.thing")
local texts = require("unicode.texts")
local trashed = require("files.trashed")
local values = require("web.values")
local way = require("everything.way")

--: Of = {
--:   id = String,
--:   shows = String,
--:   kind = arranging.Kind,
--:   labels = Map(String, String),
--:   shown = Function({ String }, { String }),
--:   origin = Optional(String),
--: }
-- One item. folder, name: where it is. origin: the path that it had; its path, if the rows don't say where it was. called: its name there. at: its address. mark: of the row
--: Item = {
--:   folder = String,
--:   name = String,
--:   origin = String,
--:   called = String,
--:   trashed = Optional(Number),
--:   at = String,
--:   mark = String,
--: }

local function split(path)
	--: is(path, String)
	local place, name = path:match("^(.*)/([^/]+)/*$")
	return place == "" and "/" or place, name
end
--: is_function(split, { String }, { Optional(String), Optional(String) })

return function(o, of)
	--: is(o, list_view.Options); is(of, Of)
	local function open(around, told)
		--: is(around, way.Around)
		--: is(told, Function({ Optional(way.View) }, {}))
		local reach, types, at = around.reach, around.types, around.part.at
		-- What is shown: the keys of the rows whose items are there, each item, and the trash's folders as they were listed last.
		local keys, items, by_at, folders = {}, {}, {}, {}
		--: is(keys, List(String)); is(items, Map(String, Item)); is(by_at, Map(String, String)); is(folders, Map(String, listed.Listed))
		-- What each row that was ever shown here was called: the list view asks for the name of one that is gone while the rows stay where they are.
		local called_then = {} --: is(called_then, Map(String, String))
		local token, is_told = 0, false --: is(token, Number)
		local hearers = {} --: is(hearers, List(Function({ Optional(String) }, {})))
		local list_folder = around.list or function(folder_at, _, done, with_hidden) listed.list(reach, types, folder_at, done, with_hidden) end
		--: is_function(list_folder, { String, Optional(listed.Listed), Function({ Optional(listed.Listed), String }, {}), Optional(Boolean) }, {})

		local function take(row, into)
			--: is(row, json.Json); is(into, Map(String, Item))
			if type(row) ~= "table" or row.is ~= "object" then return end
			local fields = row.fields
			local key, seen, path, origin, time = fields.key, fields.at, nil, nil, nil
			--: is(path, Optional(String)); is(origin, Optional(String)); is(time, Optional(Number))
			if type(key) ~= "string" then return end
			for _, one in ipairs(values.is_list(fields.properties) and values.items(fields.properties) or {}) do
				local own = type(one) == "table" and one.is == "object" and one.fields or nil
				local name, text, number = own and own.name, own and own.text, own and own.unix_seconds
				if name == trashed.PATH and type(text) == "string" then path = text
				elseif name == of.origin and type(text) == "string" then origin = text
				elseif name == trashed.TRASHED and type(number) == "number" then time = number end
			end
			local folder, name = split(path or "")
			if not of.origin then origin = path end
			if not path or not origin or not folder or not name then return end
			local _, called = split(origin)
			into[key] = { folder = folder, name = name, origin = origin, called = called or name, trashed = time, at = disk.at_of(reach, path), mark = type(seen) == "string" and seen or "" }
		end
		--: is_function(take, { json.Json, Map(String, Item) }, {})

		-- The number that an item has in the list of its folder; 0: it isn't there.
		local function number_of(item)
			--: is(item, Optional(Item))
			local all = item and folders[item.folder]
			return all, item and all and all.index[item.name] or 0
		end
		--: is_function(number_of, { Optional(Item) }, { Optional(listed.Listed), Number })
		local function kind_of(key)
			--: is(key, String)
			local item = items[key]
			local all, i = number_of(item)
			return all and all.is_folder(i) and "folder" or kinds.of(item and item.called or key)
		end
		--: is_function(kind_of, { String }, { String })
		local function value(key, part)
			--: is(key, String); is(part, String)
			local item = items[key]
			local all, i = number_of(item)
			if not item or not all then return nil end
			if part == "size" then return all.size(i) elseif part == "date" then return all.changed_at(i) elseif part == "type" then return all.is_folder(i) and "Folder" or kinds.type_text(item.called)
			elseif part == "origin" then return of.shown((split(item.origin)) or "") elseif part == "folder" then return of.shown(item.folder) elseif part == "trashed" then return item.trashed end
			return nil
		end
		--: is_function(value, { String, String }, { Optional(OneOf(String, Number)) })
		-- A supply of its own for each time the rows come: the list view finds the rows that are gone by the keys that the one before had.
		local function supply_of(own_keys)
			--: is(own_keys, List(String))
			local supply = { keys = function() return own_keys end, mark = function(key)
			local item = items[key]
			local all, i = number_of(item)
			return item and all and all.mark(i) .. " " .. item.mark or nil
		end, name = function(key)
			local item = items[key]
			return item and item.called or called_then[key] or key
		end, is_folder = function(key)
			local all, i = number_of(items[key])
			return all ~= nil and all.is_folder(i)
		end, value = value, sorts = function(key, part)
			local own = value(key, part)
			return type(own) == "string" and texts.fold(own) or own
		end, said = function(key, name) return name == "kind" and kind_of(key) or nil end, properties = function(key)
			local item = items[key]
			local all, i = number_of(item)
			if not item or not all then return {} end
			local out, size, changed, time = { property.title(item.called), { is = "text", name = "kind", text = kind_of(key) } }, all.size(i), all.changed_at(i), item.trashed
			--: is(out, List(property.Property))
			if of.origin then out[#out + 1] = { is = "text", name = trashed.ORIGIN, text = item.origin } end
			if size then out[#out + 1] = { is = "number", name = "size_bytes", number = size } end
			if changed then out[#out + 1] = { is = "time", name = "changed_at", unix_seconds = changed } end
			if time then out[#out + 1] = { is = "time", name = "trashed_at", unix_seconds = time } end
			return out
		end, text = function(key, part, count)
			local all, i = number_of(items[key])
			if part ~= "size" or not all or not all.is_folder(i) then return nil end
			return count and (count == 1 and "1 item" or json.number(count) .. " items") or ""
			end } --: is(supply, arranging.Supply)
			return supply
		end
		--: is_function(supply_of, { List(String) }, { arranging.Supply })
		local function thing_of(key)
			--: is(key, String)
			local item = items[key]
			local all = number_of(item)
			return item and all and all.thing(item.name) or nil
		end
		--: is_function(thing_of, { String }, { Optional(thing.Thing) })

		local pace = nil --: is(pace, Optional(paced.Paced))
		local shown = list_view.new(o, around, { kind = of.kind, at_of = function(key)
			local item = items[key]
			return item and item.at or at
		end, key_of = function(one) return by_at[one.at] or one.name end, sample = nil, reload = function(done)
			hearers[#hearers + 1] = done
			if pace then pace.ask() end
		end, ask = function() if pace then pace.ask() end end })
		-- What is opened from here can go to its neighbors here, as from a folder.
		local own_things = shown.view.things
		if own_things then own_things.steps = function()
			return list_steps.new({ order = shown.order, at_of = function(key)
				local item = items[key]
				return item and item.at or at
			end, key_of = function(one_at) return by_at[thing.place(one_at)] end, name_of = function(key)
				local item = items[key]
				return item and item.called or key
			end, is_closed = shown.is_closed })
		end end

		local function came(now, lists, trouble)
			--: is(now, Map(String, Item)); is(lists, Map(String, listed.Listed)); is(trouble, Optional(String))
			keys, items, by_at, folders = {}, now, {}, lists
			for key, item in pairs(now) do
				called_then[key] = item.called
				local _, i = number_of(item)
				if i > 0 then keys[#keys + 1], by_at[item.at] = key, key end
			end
			shown.came({ supply = supply_of(keys), thing = thing_of }, trouble)
			local heard = hearers
			hearers = {}
			for _, hear in ipairs(heard) do hear(trouble) end
			if is_told then return end
			is_told = true
			told(shown.view)
		end
		--: is_function(came, { Map(String, Item), Map(String, listed.Listed), Optional(String) }, {})
		local function read_all(done)
			--: is(done, Function({}, {}))
			token = token + 1
			local mine, now = token, {} --: is(now, Map(String, Item))
			local function is_old()
				if not shown.is_closed() and mine == token then return false end
				done()
				return true
			end
			--: is_function(is_old, {}, { Boolean })
			-- Each folder of the trash that a row names, one after the other.
			local function list_folders()
				local paths, lists, is_taken = {}, {}, {} --: is(paths, List(String)); is(lists, Map(String, listed.Listed)); is(is_taken, Set(String))
				for _, item in pairs(now) do
					if not is_taken[item.folder] then paths[#paths + 1], is_taken[item.folder] = item.folder, true end
				end
				local function go_on(i)
					--: is(i, Number)
					local path = paths[i]
					if is_old() then return end
					if not path then
						came(now, lists, nil)
						return done()
					end
					list_folder(disk.folder_at(reach, path), folders[path], function(all)
						-- One that can't be listed, as of a disk that was taken away meanwhile, has nothing to show.
						if all then lists[path] = all end
						go_on(i + 1)
					end, true)
				end
				--: is_function(go_on, { Number }, {})
				go_on(1)
			end
			local function ask(from, name)
				--: is(from, String); is(name, String)
				reach.call(from, name, nil, function(found)
					if is_old() then return end
					if found.is ~= "done" then
						came({}, {}, results.why(found))
						return done()
					end
					local fields = values.fields(found.value.value)
					for _, one in ipairs(values.items(fields.items)) do take(one, now) end
					local more = fields.more
					if type(more) == "string" then return ask(more, "list_more") end
					list_folders()
				end)
			end
			--: is_function(ask, { String, String }, {})
			ask(at, "list")
		end
		--: is_function(read_all, { Function({}, {}) }, {})
		local pacing = paced.new({ now_ms = around.now_ms, after = function(ms, run) around.timers:after(ms, run) end }, read_all)
		pace = pacing

		local following = reach.follow(at, "follow_changes", function(event)
			if shown.is_closed() then return end
			if event.is == "heard" then pacing.ask()
			elseif event.is == "started" then
				if event.can_have_missed_some then pacing.ask() end
			else return end
		end)
		local view = shown.view
		local close = view.close
		-- Folders in it are gone into in the same window, and it is gone to from a folder (everything.travel).
		view.is_place = true
		view.label = function(id) return of.labels[id] end
		view.close = function(done)
			following.stop()
			pacing.stop()
			if close then close(done) elseif done then done() end
		end
		pacing.ask()
	end
	local own = { id = of.id, shows = of.shows, open = open } --: is(own, way.Way)
	return own
end
