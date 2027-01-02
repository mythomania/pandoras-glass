-- Shows the trash as a folder is shown: pdog.list_view's view over the rows of files.trash_rows, each with the file or folder that it is in the trash, so that an item
-- opens, previews, is dragged and is deleted as anywhere else. It has what a folder has no column for: where an item was, and when it was trashed.
--
--   trash(disk_addresses, o, of) -> a Way. o: as pdog.list_view has them. of: id: of the Way. shows: the type of the listing. kind: what can be shown, sorted and filtered
--     (list_kinds.trash). labels: of the actions that are worded for this kind of list, by their ids (pdog.default_configuration's list_labels). shown(path): as a path is written for people
--     origin: the name of the rows' property that says where an item was (files.trash_rows's ORIGIN). nil: the rows only say where the items are (pdog.search_rows): an
--       item is called as it is there, and the part "folder" is the path of the folder that it's in
--     elsewhere: for rows that say an address instead of a path (pdog.search_rows' AT), of things that are in no folder; nil: there are no such rows.
--       things: pdog.address_resolution's, which says what is at each address. where(at) -> what the part "folder" says of where a thing is, for every row: its folder,
--       the trash, a list, a web address
--
-- A row with an address is shown as what is there now, with all that can be done with it; a web address, and what isn't there any more, as a link to the address under the
-- name that the row has, which the list view marks as missing if it leads nowhere. Such a row has no size and no date. It's looked for each time the rows are read.
-- The rows say where the items are; the folders of the trash that have them are listed as folders (with what is hidden, as a name with a dot is an item like any other),
-- and a row whose item isn't in its folder isn't shown. Everything is read again when the listing says that something changed, paced as a folder's.
-- Not here, of what a folder's view has: columns of what is inside files, the size of a folder with its contents, the squares, and playing an audio file in the list.
local arranging = require("pdog.list_sorting")
local json = require("web.json")
local kinds = require("files.file_categories")
local list_steps = require("pdog.list_neighbors")
local list_view = require("pdog.list_view")
local listed = require("pdog.folder_snapshot")
local paced = require("pdog.rate_limiter")
local property = require("search.property")
local results = require("results")
local thing = require("pdog.resource")
local things_at = require("pdog.address_resolution")
local links = require("pdog.link_targets")
local search_rows = require("pdog.search_rows")
local texts = require("unicode.text_operations")
local trashed = require("files.trash_rows")
local values = require("web.json_validation")
local way = require("pdog.viewer")
--: local disk = require("pdog.disk")

--: Of = {
--:   id = String,
--:   shows = String,
--:   kind = arranging.Kind,
--:   labels = Map(String, String),
--:   shown = Function({ String }, { String }),
--:   origin = Optional(String),
--:   elsewhere = Optional(Elsewhere),
--: }
--: is_data_type(Of)
--: Elsewhere = {
--:   things = things_at.ThingsAt,
--:   where = Function({ String }, { String }),
--: }
--: is_data_type(Elsewhere)
-- One item. folder, name: where it is. origin: the path that it had; its path, if the rows don't say where it was. called: its name there. at: its address. mark: of the row
-- is_elsewhere: it's in no folder, and `thing` is what stands for it, once it was looked for; folder and name are "" then, and origin is its address.
--: Item = {
--:   is_elsewhere = Boolean,
--:   thing = Optional(thing.Resource),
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
	--: returns(Optional(String), Optional(String))
	local place, name = path:match("^(.*)/([^/]+)/*$")
	return place == "" and "/" or place, name
end

return function(disk_addresses, o, of)
	--: is(disk_addresses, disk.DiskAddresses); is(o, list_view.Options); is(of, Of)
	local function open(around, told)
		--: is(around, way.ViewerContext)
		--: is(told, Function({ Optional(way.View) }, {}))
		--: returns()
		local reach, types, at = around.resource_client, around.types, around.viewed_part.address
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
			--: returns()
			if type(row) ~= "table" or row.discriminator ~= "object" then return end
			local fields = row.fields
			local key, seen, path, origin, time, elsewhere = fields.key, fields.at, nil, nil, nil, nil
			--: is(path, Optional(String)); is(origin, Optional(String)); is(time, Optional(Number)); is(elsewhere, Optional(String))
			if type(key) ~= "string" then return end
			for _, one in ipairs(values.is_list(fields.properties) and values.expect_items(fields.properties) or {}) do
				local own = type(one) == "table" and one.discriminator == "object" and one.fields or nil
				local name, text, number = own and own.name, own and own.text, own and own.unix_seconds
				if name == trashed.PATH and type(text) == "string" then path = text
				elseif name == of.origin and type(text) == "string" then origin = text
				elseif name == search_rows.AT and type(text) == "string" then elsewhere = text
				elseif name == trashed.TRASHED and type(number) == "number" then time = number end
			end
			if elsewhere and of.elsewhere then
				local called = type(fields.name) == "string" and fields.name or elsewhere
				into[key] = { is_elsewhere = true, thing = nil, folder = "", name = "", origin = elsewhere, called = called, trashed = nil, at = elsewhere, mark = type(seen) == "string" and seen or "" }
				return
			end
			local folder, name = split(path or "")
			if not of.origin then origin = path end
			if not path or not origin or not folder or not name then return end
			local _, called = split(origin)
			into[key] = { is_elsewhere = false, thing = nil, folder = folder, name = name, origin = origin, called = called or name, trashed = time, at = disk_addresses.entry_address_from_path(reach, path), mark = type(seen) == "string" and seen or "" }
		end

		-- The number that an item has in the list of its folder; 0: it isn't there.
		local function number_of(item)
			--: is(item, Optional(Item))
			--: returns(Optional(listed.Listed), Number)
			local all = item and folders[item.folder]
			return all, item and all and all.index[item.name] or 0
		end
		local function kind_of(key)
			--: is(key, String)
			--: returns(String)
			local item = items[key]
			local all, i = number_of(item)
			if item and item.is_elsewhere then return "other" end
			return all and all.is_folder(i) and "folder" or kinds.category_id_from_file_name(item and item.called or key)
		end
		local function value(key, part)
			--: is(key, String); is(part, String)
			--: returns(Optional(OneOf(String, Number)))
			local item = items[key]
			local all, i = number_of(item)
			local elsewhere = of.elsewhere
			if item and item.is_elsewhere and elsewhere then
				if part == "folder" then return elsewhere.where(item.at) elseif part == "type" then return links.is_web(item.at) and "URL" or "" end
				return nil
			end
			if not item or not all then return nil end
			if part == "size" then return all.size(i) elseif part == "date" then return all.changed_at(i) elseif part == "type" then return all.is_folder(i) and "Folder" or kinds.type_label_from_file_name(item.called)
			elseif part == "origin" then return of.shown((split(item.origin)) or "") elseif part == "folder" then return elsewhere and elsewhere.where(item.at) or of.shown(item.folder) elseif part == "trashed" then return item.trashed end
			return nil
		end
		-- A supply of its own for each time the rows come: the list view finds the rows that are gone by the keys that the one before had.
		local function supply_of(own_keys)
			--: is(own_keys, List(String))
			--: returns(arranging.Supply)
			local supply = { keys = function() return own_keys end, mark = function(key)
			local item = items[key]
			local all, i = number_of(item)
			local own = item and item.thing
			if item and own then return own.versioned_address .. " " .. own.type_name .. " " .. item.mark end
			return item and all and i > 0 and all.mark(i) .. " " .. item.mark or nil
		end, name = function(key)
			local item = items[key]
			return item and item.called or called_then[key] or key
		end, is_folder = function(key)
			local all, i = number_of(items[key])
			return all ~= nil and all.is_folder(i)
		end, value = value, sorts = function(key, part)
			local own = value(key, part)
			return type(own) == "string" and texts.lowercase_ascii(own) or own
		end, said = function(key, name) return name == "kind" and kind_of(key) or nil end, properties = function(key)
			local item = items[key]
			local all, i = number_of(item)
			if item and item.is_elsewhere then return { property.create_title_property(item.called), { discriminator = "text", name = "kind", text = "other" }, { discriminator = "text", name = search_rows.AT, text = item.at } } end
			if not item or not all then return {} end
			local out, size, changed, time = { property.create_title_property(item.called), { discriminator = "text", name = "kind", text = kind_of(key) } }, all.size(i), all.changed_at(i), item.trashed
			--: is(out, List(property.Property))
			if of.origin then out[#out + 1] = { discriminator = "text", name = trashed.ORIGIN, text = item.origin } end
			if size then out[#out + 1] = { discriminator = "number", name = "size_bytes", number = size } end
			if changed then out[#out + 1] = { discriminator = "time", name = "changed_at", unix_seconds = changed } end
			if time then out[#out + 1] = { discriminator = "time", name = "trashed_at", unix_seconds = time } end
			return out
		end, text = function(key, part, count)
			local all, i = number_of(items[key])
			if part ~= "size" or not all or not all.is_folder(i) then return nil end
			return count and (count == 1 and "1 item" or json.serialize_number(count) .. " items") or ""
			end } --: is(supply, arranging.Supply)
			return supply
		end
		local function thing_of(key)
			--: is(key, String)
			--: returns(Optional(thing.Resource))
			local item = items[key]
			local all = number_of(item)
			if item and item.is_elsewhere then return item.thing end
			return item and all and all.thing(item.name) or nil
		end

		local pace = nil --: is(pace, Optional(paced.Paced))
		local shown = list_view.new(o, around, { kind = of.kind, at_of = function(key)
			local item = items[key]
			return item and item.at or at
		end, key_of = function(one) return by_at[one.address] or one.name end, sample = nil, reload = function(done)
			hearers[#hearers + 1] = done
			if pace then pace.ask() end
		end, ask = function() if pace then pace.ask() end end })
		-- What is opened from here can go to its neighbors here, as from a folder.
		local own_things = shown.view.things
		if own_things then own_things.steps = function()
			return list_steps.new({ order = shown.order, at_of = function(key)
				local item = items[key]
				return item and item.at or at
			end, key_of = function(one_at) return by_at[thing.strip_version(one_at)] end, name_of = function(key)
				local item = items[key]
				return item and item.called or key
			end, is_closed = shown.is_closed })
		end end

		local function came(now, lists, trouble)
			--: is(now, Map(String, Item)); is(lists, Map(String, listed.Listed)); is(trouble, Optional(String))
			--: returns()
			keys, items, by_at, folders = {}, now, {}, lists
			for key, item in pairs(now) do
				called_then[key] = item.called
				local _, i = number_of(item)
				if i > 0 or item.thing then keys[#keys + 1], by_at[item.at] = key, key end
			end
			shown.came({ supply = supply_of(keys), thing = thing_of }, trouble)
			local heard = hearers
			hearers = {}
			for _, hear in ipairs(heard) do hear(trouble) end
			if is_told then return end
			is_told = true
			told(shown.view)
		end
		local function read_all(done)
			--: is(done, Function({}, {}))
			--: returns()
			token = token + 1
			local mine, now = token, {} --: is(now, Map(String, Item))
			local function is_old()
				--: returns(Boolean)
				if not shown.is_closed() and mine == token then return false end
				done()
				return true
			end
			-- Each folder of the trash that a row names, one after the other.
			local function list_folders()
				local paths, lists, is_taken = {}, {}, {} --: is(paths, List(String)); is(lists, Map(String, listed.Listed)); is(is_taken, Set(String))
				local others = {} --: is(others, List(Item))
				for _, item in pairs(now) do
					if item.is_elsewhere then others[#others + 1] = item
					elseif not is_taken[item.folder] then paths[#paths + 1], is_taken[item.folder] = item.folder, true end
				end
				-- Then what is in no folder, each looked for at its address.
				local function find_others(i)
					--: is(i, Number)
					--: returns()
					local elsewhere = of.elsewhere
					if is_old() then return end
					-- A web address isn't asked about: thousands of them are one loop.
					local asked = nil --: is(asked, Optional(Item))
					for j = i, #others do
						local one = others[j]
						if not one then break end
						i = j
						if not links.is_web(one.at) then
							asked = one
							break
						end
						one.thing = things_at.link(one.at, one.called)
					end
					if not asked or not elsewhere then
						came(now, lists, nil)
						return done()
					end
					local item = asked
					elsewhere.things.find(item.at, function(found)
						local there = found.thing
						if there and found.name ~= "" then item.called = found.name end
						item.thing = there or things_at.link(item.at, item.called)
						find_others(i + 1)
					end)
				end
				local function go_on(i)
					--: is(i, Number)
					--: returns()
					local path = paths[i]
					if is_old() then return end
					if not path then return find_others(1) end
					list_folder(disk_addresses.folder_address_from_path(reach, path), folders[path], function(all)
						-- One that can't be listed, as of a disk that was taken away meanwhile, has nothing to show.
						if all then lists[path] = all end
						go_on(i + 1)
					end, true)
				end
				go_on(1)
			end
			local function ask(from, name)
				--: is(from, String); is(name, String)
				--: returns()
				reach.call(from, name, nil, function(found)
					if is_old() then return end
					if found.discriminator ~= "done" then
						came({}, {}, results.error_message_from_result(found))
						return done()
					end
					local fields = values.expect_fields(found.value.value)
					for _, one in ipairs(values.expect_items(fields.items)) do take(one, now) end
					local more = fields.more
					if type(more) == "string" then return ask(more, "list_more") end
					list_folders()
				end)
			end
			ask(at, "list")
		end
		local pacing = paced.new({ now_ms = around.now_ms, after = function(ms, run) around.timers:schedule_after(ms, run) end }, read_all)
		pace = pacing

		local following = reach.follow(at, "subscribe_to_changes", function(event)
			if shown.is_closed() then return end
			if event.discriminator == "heard" then pacing.ask()
			elseif event.discriminator == "started" then
				if event.can_have_missed_events then pacing.ask() end
			else return end
		end)
		local view = shown.view
		local close = view.close
		-- Folders in it are gone into in the same window, and it is gone to from a folder (pdog.navigation).
		view.is_place = true
		view.label = function(id) return of.labels[id] end
		view.close = function(done)
			following.cancel()
			pacing.stop()
			if close then close(done) elseif done then done() end
		end
		pacing.ask()
	end
	local own = { id = of.id, supported_type_name = of.shows, open = open } --: is(own, way.Viewer)
	return own
end
