-- Shows a folder as its items with previews, not as a table of names.
--
--   folder({ blank, draw_table }) -> a Way. blank: an empty picture. draw_table(table, options): a small drawing of a table's first rows; nil: not supported here
local arranging = require("everything.arranging")
local changes = require("things.changes")
local choosers = require("ui.chooser")
local controls = require("ui.control")

local elements = require("ui.elements")
local invoking = require("actions.invoking")
local json = require("web.json")
local kinds = require("files.kinds")
local keeping = require("ui.kept")
local listed = require("everything.listed")
local lists = require("ui.list")
local looks = require("ui.looks")
local paced = require("everything.paced")
local paints = require("draw.paint")
local percent = require("web.percent")
local property = require("finding.property")
local seens = require("everything.seen")
local shown = require("ui.shown")
local tables = require("tables.table")
local thing = require("everything.thing")
local things = require("ui.things")
local way = require("everything.way")

--: local Json = json.Json
--: Compared = { mark = String, all = List(property.Property) }
--: local Thing = thing.Thing
-- key: the name for its state in `kept`. size: of the letters. high: the height. Both in logical pixels
--: Small = { person = elements.Person, kept = keeping.Kept, key = String, size = Number, high = Number, seen = Function({}, { seens.Seen }) }
-- search: finding and replacing in files (everything.finding_in_files); nil: not supported here
--: extends(Small, way.Drawing)
--: Options = { search = Optional(Function({ way.Around, way.Files, Optional(Json), Function({}, {}) }, { way.Searching })), blank = paints.Image, draw_table = Optional(Function({ tables.Table, Small }, { shown.Shown })) }

-- Logical pixels.
local WIDE, HIGH, CELLS = 760, 540, 8.5
-- What the matches in files need, so that a line of code usually fits beside its number and several files are visible.
local SEARCH_WIDE, SEARCH_HIGH = 1000, 800
local NONE = {} --: is(NONE, looks.Rule)
-- HELD: not dropped yet. AWAY: it would go into a folder that is here, but keeps its space, as otherwise that folder would move away from the pointer.
local OVER, CUT, HELD, AWAY, NO_STATES = { "over" }, { "cut" }, { "held" }, { "away" }, {} --: is(HELD, List(String)); is(AWAY, List(String)); is(OVER, List(String)); is(CUT, List(String)); is(NO_STATES, List(String))

local BEGINS_DOWN = {} --: is(BEGINS_DOWN, Set(String))
for _, one in ipairs(arranging.orders) do if one.begins_down then BEGINS_DOWN[one.id] = true end end

local function copy_of(map)
	--: is(map, Map(String, String))
	local out = {} --: is(out, Map(String, String))
	for key, one in pairs(map) do out[key] = one end
	return out
end
--: is_function(copy_of, { Map(String, String) }, { Map(String, String) })
local function is_same(one, other)
	--: is(one, Map(String, String)); is(other, Map(String, String))
	for key, value in pairs(one) do if other[key] ~= value then return false end end
	for key in pairs(other) do if one[key] == nil then return false end end
	return true
end
--: is_function(is_same, { Map(String, String), Map(String, String) }, { Boolean })

return function(o)
	--: is(o, Options)
	local function open(around, told)
		--: is(around, way.Around)
		--: is(told, Function({ Optional(way.View) }, {}))
		local reach, types, folder_at, kept, noted = around.reach, around.types, around.part.at, around.kept, changes.new()
		local saved = around.saved
		local was, scale = type(saved) == "table" and saved.is == "object" and saved.fields.scale or nil, 1
		if type(was) == "number" then scale = was end
		-- all_now: all that is in the folder; total: how many. order: the names of what is shown; places: the position of each in it; spots: the position that what isn't shown any more would have.
		local all_now, total, order, places, spots, trouble, is_closed, token = listed.of({}), 0, {}, {}, {}, nil, false, 0
		local function thing_at(name) return all_now.thing(name) end
		--: is_function(thing_at, { String }, { Optional(Thing) })
		--: is(all_now, listed.Listed); is(order, List(String)); is(places, Map(String, Number)); is(spots, Map(String, Number)); is(trouble, Optional(String)); is(token, Number)
		local sort, sorter = {}, nil --: is(sort, Map(String, String)); is(sorter, Optional(Function({ listed.Listed, List(Number) }, {})))
		-- properties: what the filter compares, by name.
		local filter, properties = {}, {} --: is(filter, Map(String, String)); is(properties, Map(String, Compared))
		local saved_filter = type(saved) == "table" and saved.is == "object" and saved.fields.filter or nil
		if type(saved_filter) == "table" and saved_filter.is == "object" then
			for key, one in pairs(saved_filter.fields) do if type(one) == "string" then filter[key] = one end end
		else filter = copy_of(around.seen("folder", around.thing).filter) end
		-- held: what is dragged over it, as an item that isn't there yet. held_key: its name, and a number if there is one of that name.
		local held, held_key = nil, nil --: is(held, Optional(way.Held)); is(held_key, Optional(String))
		local over = nil --: is(over, Optional(String))
		local look_again, ask_again, is_told = nil, nil, false
		--: is(ask_again, Optional(Function({}, {})))
		--: is(look_again, Optional(Function({ Optional(Function({}, {})) }, {})))
		local list_folder = around.list or function(at, _, done) listed.list(reach, types, at, done) end
		--: is_function(list_folder, { String, Optional(listed.Listed), Function({ Optional(listed.Listed), String }, {}) }, {})
		local hearers = {} --: is(hearers, List(Function({ Optional(String) }, {})))

		-- What the view keeps in place after the next change (ui.control, Source).
		local stays = nil --: is(stays, Optional(Function({ String }, { Optional(String), Boolean })))
		-- The names whose previews were asked for since they were last made again.
		local shown_now = {} --: is(shown_now, Set(String))
		local function small_of(key)
			--: is(key, String)
			shown_now[key] = true
			local one, now = thing_at(key), held
			if not one and now and key == held_key then return now.small end
			return one and around.small(one)
		end
		--: is_function(small_of, { String }, { Optional(way.Small) })
		local function is_cut(key)
			--: is(key, String)
			local ask = around.is_cut
			return ask ~= nil and all_now.index[key] ~= nil and ask(thing.in_folder(reach, folder_at, key))
		end
		--: is_function(is_cut, { String }, { Boolean })
		local source = { count = function()
			noted:read("all")
			return #order
		end, key_at = function(i) return order[i] end, index_of = function(key)
			local at = places[key]
			if at then return at, true end
			return math.min(spots[key] or 1, #order + 1), false
		end, name = function(key) return is_cut(key) and key .. ", cut" or key end, stays = function(key)
			local ask = stays
			stays = nil
			if not ask then return nil, false end
			return ask(key)
		end } --: is(source, controls.Source)
		local choice = kept:choice("all")
		local list = nil --: is(list, Optional(lists.ListBox))
		-- From so many on, a few stand for all of them (way.Many). Making that many takes about 40 ms.
		local MANY = 200
		-- The last answer, since it's asked for several times in a row, and making thousands of things takes seconds.
		local last_all, last_keys, last_chosen, last_marks = nil, {}, {}, {} --: is(last_all, Optional(listed.Listed)); is(last_marks, Map(String, String)); is(last_keys, List(String)); is(last_chosen, List(Thing))
		local function chosen()
			local keys = list and list:chosen() or {}
			local is_known = last_all == all_now and #keys == #last_keys
			if is_known then for i, key in ipairs(keys) do if last_keys[i] ~= key then is_known = false end end end
			if is_known then return last_chosen end
			local sample = around.sample
			if sample and #keys >= MANY then
				local names = {} --: is(names, List(String))
				for i, key in ipairs(keys) do names[i] = key end
				last_all, last_keys, last_chosen, last_marks = all_now, names, sample(names, all_now, folder_at), {}
				return last_chosen
			end
			-- After the folder was read again, those that are still the same needn't be made again.
			local before = {} --: is(before, Map(String, Thing))
			for _, one in ipairs(last_chosen) do before[one.name] = one end
			local out, names, marks = {}, {}, {} --: is(out, List(Thing)); is(names, List(String)); is(marks, Map(String, String))
			for _, key in ipairs(keys) do
				local at, there = all_now.index[key], before[key]
				local mark = at and all_now.mark(at)
				local one = there and mark and mark == last_marks[key] and there or thing_at(key)
				if one then out[#out + 1] = one end
				marks[key], names[#names + 1] = mark, key
			end
			last_all, last_keys, last_chosen, last_marks = all_now, names, out, marks
			return out
		end
		--: is_function(chosen, {}, { List(Thing) })
		local made = lists.new({ name = around.thing.name, source = source, asked = kept:asking():of(source), choice = choice, opens = around.opens, open = function(keys)
			local all = {} --: is(all, List(Thing))
			for _, key in ipairs(keys) do
				local one = thing_at(key)
				if one then all[#all + 1] = one end
			end
			around.run("open", all)
		end })
		list = made
		made:ask()

		-- layout, parts and wides are as the settings say: what is shown of each item, and how wide its columns are; wides: nil as tiles.
		local layout, parts, wides = nil, {}, nil --: is(layout, Optional(Map(String, String))); is(parts, List(arranging.Part)); is(wides, Optional(List(Number)))
		local function lay_out()
			local wanted = around.seen("folder", around.thing).layout
			if layout and is_same(layout, wanted) then return end
			layout, parts, wides = copy_of(wanted), arranging.shown(wanted), nil
			if (wanted.as or arranging.LAYOUT.as) ~= "list" then return end
			local all = {} --: is(all, List(Number))
			for i, one in ipairs(parts) do all[i] = one.wide end
			wides = all
		end
		lay_out()
		local function sheet() return around.seen("folder", around.thing).folder(scale, wides) end
		--: is_function(sheet, {}, { looks.Sheet })
		local function rule(name)
			--: is(name, String)
			return sheet()[name] or NONE
		end
		--: is_function(rule, { String }, { looks.Rule })
		-- The grids of table previews, by name. They're recreated when the table changes.
		local drawn = {} --: is(drawn, Map(String, { small = way.Small, size = Number, shown = shown.Shown }))
		local function cells_of(key, small)
			--: is(key, String); is(small, way.Small)
			local known, first, draw, draw_itself = drawn[key], small.table, o.draw_table, small.drawn
			if known and known.small == small and known.size == scale then return known.shown end
			local own = { person = around.person, kept = kept, key = key, size = CELLS * scale, high = seens.SIDE * scale * around.person.style(16).size - 2, seen = function() return around.seen(first and "table" or "document", around.thing) end } --: is(own, Small)
			local new = first and draw and draw(first, own) or draw_itself and draw_itself(own) or nil
			if not new then return nil end
			drawn[key] = { small = small, size = scale, shown = new }
			return new
		end
		--: is_function(cells_of, { String, way.Small }, { Optional(shown.Shown) })
		local function is_missing(key)
			--: is(key, String)
			local ask, one = around.is_missing, thing_at(key)
			return ask ~= nil and one ~= nil and ask(one)
		end
		--: is_function(is_missing, { String }, { Boolean })
		local function states_of(key)
			--: is(key, String)
			if over == key then return OVER elseif is_cut(key) or is_missing(key) then return CUT elseif key ~= held_key or all_now.index[key] then return NO_STATES end
			return (over or "") ~= "" and AWAY or HELD
		end
		--: is_function(states_of, { String }, { List(String) })
		local function row(key, is_unseen)
			--: is(key, String); is(is_unseen, Boolean)
			noted:read("entry " .. key)
			local one, seen, at = thing_at(key), nil, all_now.index[key]
			--: is(seen, Optional(things.Cell))
			local small = nil --: is(small, Optional(way.Small))
			if not is_unseen then small = small_of(key) end
			if small and small.picture then
				local whose = small.way
				local rounded = not small.is_shaped and whose and one and around.seen(whose, one).seen_in(scale) or nil --: is(rounded, Optional(looks.Rule))
				seen = { look = rule("small"), thing = { kind = "group", key = "middle", look = rule(rounded and "middle_rounded" or "middle"), children = { { kind = "picture", key = "picture", look = rounded or rule("seen"), picture = key, label = "" } } } }
			elseif one and thing.part(types, one, "folders.folder.Folder") then seen = { look = rule("place"), text = small and small.text or "" }
			elseif small and (small.table and o.draw_table or small.drawn) then seen = { look = rule("card"), thing = { kind = "document", key = "cells", document = key, label = "" } }
			elseif small and small.text then seen = { look = rule("words"), text = small.text }
			else seen = { look = rule("other"), text = key:match("%.(%w+)$") or "" } end
			local link_to, title = around.link_to, { look = rule("title"), text = key } --: is(title, things.Cell)
			if link_to and one then title = { look = rule("title"), thing = { kind = "link", key = "open", text = key, to = link_to(one) } } end
			local cells = { seen, title } --: is(cells, List(things.Cell))
			local texts = {} --: is(texts, List(String))
			for _, part in ipairs(parts) do
				local text = at and arranging.text(part, all_now, at, around.written, small and small.count) or ""
				if text ~= "" then texts[#texts + 1] = text end
			end
			if is_missing(key) then texts = { "Missing" } end
			if #parts > 0 or texts[1] then cells[3] = { look = rule("note"), text = table.concat(texts, " · ") } end
			return cells
		end
		--: is_function(row, { String, Boolean }, { List(things.Cell) })
		local function list_row(key, is_unseen)
			--: is(key, String); is(is_unseen, Boolean)
			noted:read("entry " .. key)
			local one, at, icon = thing_at(key), all_now.index[key], { kind = "group", key = "box", look = rule("icon_other"), children = {} } --: is(icon, things.Thing)
			local small = nil --: is(small, Optional(way.Small))
			if not is_unseen then small = small_of(key) end
			if small and small.picture then icon = { kind = "group", key = "middle", look = rule("icon_middle"), children = { { kind = "picture", key = "picture", look = rule("icon_seen"), picture = key, label = "" } } }
			elseif one and thing.part(types, one, "folders.folder.Folder") then icon = { kind = "group", key = "box", look = rule("icon_place"), children = {} } end
			local link_to, title = around.link_to, { look = rule("title"), text = key } --: is(title, things.Cell)
			if link_to and one then title = { look = rule("title"), thing = { kind = "link", key = "open", text = key, to = link_to(one) } } end
			local cells = { { look = rule("icon"), thing = icon }, title } --: is(cells, List(things.Cell))
			for i, part in ipairs(parts) do cells[#cells + 1] = { look = rule("part_" .. i), text = at and arranging.text(part, all_now, at, around.written, small and small.count) or "" } end
			if parts[1] and is_missing(key) then cells[3] = { look = rule("part_1"), text = "Missing" } end
			return cells
		end
		--: is_function(list_row, { String, Boolean }, { List(things.Cell) })

		-- Items that the user has just added, until they appear in the listing, and the selection at that time, which may change before then.
		local brought, chosen_then, waits, brought_told = nil, "", 0, nil --: is(brought, Optional(List(String))); is(waits, Number); is(brought_told, Optional(Function({}, {})))
		local function choice_now()
			local all = {} --: is(all, List(String))
			for key in pairs(choice:all()) do all[#all + 1] = key end
			table.sort(all)
			return table.concat(all, "/")
		end
		--: is_function(choice_now, {}, { String })
		local function choose_brought()
			local names = brought
			if not names then return end
			if choice_now() ~= chosen_then then brought = nil return end
			for _, name in ipairs(names) do
				if all_now.index[name] then continue end
				waits = waits - 1
				if waits < 0 then brought = nil end
				return
			end
			brought = nil
			-- What the filter hides can't be chosen, and came() has said that it's hidden.
			local seen = {} --: is(seen, List(String))
			for _, name in ipairs(names) do if places[name] then seen[#seen + 1] = name end end
			if #seen == 0 then return end
			names = seen
			table.sort(names, function(a, b) return (places[a] or 0) < (places[b] or 0) end)
			local first = names[1]
			choice:choose(names)
			if first then choice:activate(first) end
			made:ask()
			if brought_told then brought_told() end
		end
		-- Sorts and filters what is there. before: what was there until now; nil: the person has chosen another order or filter, which is shown from its beginning, or where the selection is.
		local function arrange(before)
			--: is(before, Optional(listed.Listed))
			local wanted, sort_now = around.seen("folder", around.thing).sort, sorter
			if not sort_now or not is_same(sort, wanted) then
				sort = copy_of(wanted)
				sort_now = arranging.sorter(sort)
				sorter = sort_now
			end
			local conditions = arranging.conditions(filter, around.clock and around.clock() or { now = 0, midnight = 0 })
			local list, old_order, old_places, all = {}, order, places, all_now --: is(list, List(Number))
			total = #all.names
			for i, name in ipairs(all.names) do
				if #conditions > 0 then
					local known = properties[name]
					if not known or known.mark ~= all.mark(i) then
						known = { mark = all.mark(i), all = property.folded(arranging.properties(all, i)) } --: is(known, Compared)
						properties[name] = known
					end
					if not property.fits_folded(known.all, conditions) then continue end
				end
				list[#list + 1] = i
			end
			if #conditions == 0 then properties = {} end
			local now_held = held
			if now_held then
				local key, n = now_held.name, 1
				while all.index[key] do
					n = n + 1
					key = now_held.name .. " " .. n
				end
				held_key = key
				-- Only while it's sorted.
				all.names[#all.names + 1], list[#list + 1] = key, total + 1
			end
			sort_now(all, list)
			order, places, spots = {}, {}, {}
			for i, number in ipairs(list) do
				local name = all.names[number] or ""
				order[i], places[name] = name, i
			end
			if now_held then table.remove(all.names) end
			local next_ = #order + 1
			for i = #old_order, 1, -1 do
				local name = old_order[i] or ""
				local now = places[name]
				if now then next_ = now else spots[name] = next_ end
			end
			if before then
				local was = before
				local function is_unchanged(name)
					--: is(name, String)
					local one, other = all.index[name], was.index[name]
					return one ~= nil and other ~= nil and all.mark(one) == was.mark(other)
				end
				--: is_function(is_unchanged, { String }, { Boolean })
				-- What has changed itself can be elsewhere by now, so the next one that hasn't stays in place.
				stays = function(key)
					--: is(key, String)
					local at = old_places[key]
					if not at or not all.index[key] or is_unchanged(key) then return nil, false end
					for i = at + 1, #old_order do
						local name = old_order[i] or ""
						if places[name] and is_unchanged(name) then return name, false end
					end
					return nil, false
				end
			else
				-- What isn't shown can't stay chosen.
				local still = {} --: is(still, List(String))
				for _, name in ipairs(old_order) do if places[name] and choice:has(name) then still[#still + 1] = name end end
				choice:choose(still)
				local first = still[1]
				if first then choice:activate(first) end
				stays = function() return nil, true end
			end
			noted:wrote("all")
		end
		--: is_function(arrange, { Optional(listed.Listed) }, {})
		local is_first = true
		local function came(all)
			--: is(all, listed.Listed)
			local before = all_now
			all_now = all
			for name in pairs(drawn) do if not all.index[name] then drawn[name] = nil end end
			for name in pairs(properties) do if not all.index[name] then properties[name] = nil end end
			for i, name in ipairs(all.names) do
				local old = before.index[name]
				-- A different item with the same name, or changed content.
				if old and before.mark(old) ~= all.mark(i) then noted:wrote("entry " .. name) end
			end
			arrange(before)
			if not is_first then
				local count, first = 0, nil --: is(first, Optional(String))
				for _, name in ipairs(all.names) do if not before.index[name] and not places[name] then count, first = count + 1, name end end
				if first then around.say(count == 1 and "“" .. first .. "” is hidden by the filter" or count .. " new items are hidden by the filter") end
			end
			-- It went while the window was closed, so its place isn't known. As the active one it would scroll to the beginning.
			local active = choice.active
			if is_first and active and not all.index[active] then choice:activate(nil) end
			is_first = false
			choose_brought()
		end
		--: is_function(came, { listed.Listed }, {})

		-- Sorting and filtering ----------------------------------------------------------------------------------------

		-- Not among the texts of the thing, which are kept with it.
		local words = keeping.new(nil):field("words", { text = filter.text, now_ms = around.now_ms, changed = function(text)
			local now = text()
			if (filter.text or "") == now then return end
			filter.text = now ~= "" and now or nil
			arrange(nil)
			around.keep()
		end })
		local function filter_by(new)
			--: is(new, Map(String, String))
			filter = new
			if words:text() ~= (new.text or "") then
				words.on:set_text(new.text or "")
				words:touched()
			end
			arrange(nil)
			around.keep()
		end
		--: is_function(filter_by, { Map(String, String) }, {})
		-- Finding in files ---------------------------------------------------------------------------------------------

		local searching, search_was = nil, type(saved) == "table" and saved.is == "object" and saved.fields.search or nil
		--: is(searching, Optional(way.Searching)); is(search_was, Optional(Json))
		local was_searching = type(saved) == "table" and saved.is == "object" and saved.fields.is_searching == true
		local give_back = function() end --: is_function(give_back, {}, {})
		local function end_search()
			local now = searching
			if not now then return false end
			search_was, searching = now.out(), nil
			now.close()
			give_back()
			noted:wrote("page")
			made:ask()
			-- At once, as the program can end right after.
			around.note()
			return true
		end
		local begin_search, in_files = o.search, around.files
		local function find_in_files()
			local now = searching
			if now then return now.ask() end
			if not begin_search or not in_files then return end
			if around.make_room then give_back = around.make_room(SEARCH_WIDE, SEARCH_HIGH) end
			searching = begin_search(around, in_files, search_was, function() end_search() end)
			noted:wrote("page")
			around.note()
		end
		local function find_text(text)
			--: is(text, Optional(String))
			find_in_files()
			local now = searching
			if now and text then now.set_text(text) end
		end
		local arrange_here, look_for_folders = around.arrange, around.look_for_folders
		local function sort_by(f)
			--: is(f, Function({ Map(String, String) }, {}))
			if not arrange_here then return end
			local new = {} --: is(new, Map(String, String))
			for key, one in pairs(arranging.SORT) do new[key] = sort[key] or one end
			f(new)
			arrange_here({ sort = new, filter = nil, layout = nil })
			arrange(nil)
		end
		--: is_function(sort_by, { Function({ Map(String, String) }, {}) }, {})
		-- What it's sorted by already goes the other way.
		local function order_by(id)
			--: is(id, String)
			sort_by(function(new)
				if new.by == id then
					new.direction = new.direction == "ascending" and "descending" or "ascending"
					return
				end
				new.by, new.direction = id, BEGINS_DOWN[id] and "descending" or "ascending"
			end)
		end
		--: is_function(order_by, { String }, {})
		local function said(key)
			--: is(key, String)
			return sort[key] or arranging.SORT[key] or ""
		end
		--: is_function(said, { String }, { String })
		local function change_layout(f)
			--: is(f, Function({ Map(String, String) }, {}))
			if not arrange_here then return end
			local new = {} --: is(new, Map(String, String))
			for key, one in pairs(arranging.LAYOUT) do new[key] = layout and layout[key] or one end
			f(new)
			arrange_here({ sort = nil, filter = nil, layout = new })
			lay_out()
			noted:wrote("page")
			noted:wrote("all")
		end
		--: is_function(change_layout, { Function({ Map(String, String) }, {}) }, {})
		local function layout_do(id)
			--: is(id, String)
			local as, part = id:match("^layout_(.*)$"), id:match("^show_(.*)$")
			if id == "layout_for_all" then
				if look_for_folders then look_for_folders("layout") end
			elseif id == "side_preview" then change_layout(function(new) new.preview = new.preview == "true" and "false" or "true" end)
			elseif as then change_layout(function(new) new.as = as end)
			elseif part then
				change_layout(function(new)
					local now, was_there = {}, false --: is(now, List(String))
					for one in (new[new.as or ""] or ""):gmatch("%S+") do if one == part then was_there = true else now[#now + 1] = one end end
					if not was_there then now[#now + 1] = part end
					new[new.as or ""] = table.concat(now, " ")
				end)
			end
		end
		--: is_function(layout_do, { String }, {})
		local laying = { id = "layout", label = around.label("layout"), says = function()
			noted:read("page")
			return wides and "List" or "Tiles"
		end, is_kept = function() return false end, groups = function()
			noted:read("page")
			local is_on, choices = {}, {} --: is(is_on, Set(String)); is(choices, List(choosers.Choice))
			for _, one in ipairs(parts) do is_on[one.id] = true end
			for i, one in ipairs(arranging.parts) do choices[i] = { id = "show_" .. one.id, label = one.label, is_on = is_on[one.id] == true } end
			local beside = {} --: is(beside, List(choosers.Choice))
			if around.has_side_preview then beside[1] = { id = "side_preview", label = around.label("side_preview"), is_on = layout ~= nil and layout.preview == "true" } end
			return { { label = "View", is = "one", choices = { { id = "layout_tiles", label = "Tiles", is_on = not wides }, { id = "layout_list", label = "List", is_on = wides ~= nil } } },
				{ label = wides and "Columns" or "Below the name", is = "any", choices = choices }, { label = "", is = "any", choices = beside }, { label = "", is = "do", choices = { { id = "layout_for_all", label = around.label("layout_for_all"), is_on = false } } } }
		end, pick = layout_do } --: is(laying, choosers.Chooser)
		local SAYS = { sort_ascending = { "direction", "ascending" }, sort_descending = { "direction", "descending" }, names_natural = { "names", "natural" }, names_plain = { "names", "plain" },
			folders_first = { "folders", "first" }, folders_mixed = { "folders", "mixed" } } --: is(SAYS, Map(String, List(String)))
		local function sort_do(id)
			--: is(id, String)
			local by, says = id:match("^sort_by_(.*)$"), SAYS[id]
			if by then order_by(by)
			elseif says then sort_by(function(new) new[says[1] or ""] = says[2] end)
			elseif id == "sort_for_all" and look_for_folders then look_for_folders("sort") end
		end
		--: is_function(sort_do, { String }, {})
		local function choices_of(ids)
			--: is(ids, List(String))
			local out = {} --: is(out, List(choosers.Choice))
			for i, id in ipairs(ids) do
				local says = SAYS[id]
				out[i] = { id = id, label = around.label(id), is_on = says ~= nil and said(says[1] or "") == says[2] }
			end
			return out
		end
		--: is_function(choices_of, { List(String) }, { List(choosers.Choice) })
		local sorting = { id = "sort", label = around.label("sort"), says = function()
			noted:read("all")
			return around.label("sort_by_" .. said("by")) .. (said("direction") == "descending" and " ↓" or " ↑")
		end, is_kept = function() return false end, groups = function()
			noted:read("all")
			local by = {} --: is(by, List(choosers.Choice))
			for i, one in ipairs(arranging.orders) do by[i] = { id = "sort_by_" .. one.id, label = around.label("sort_by_" .. one.id), is_on = said("by") == one.id } end
			return { { label = "", is = "one", choices = by }, { label = "", is = "one", choices = choices_of({ "sort_ascending", "sort_descending" }) },
				{ label = "", is = "one", choices = choices_of({ "names_natural", "names_plain" }) }, { label = "", is = "one", choices = choices_of({ "folders_mixed", "folders_first" }) },
				{ label = "", is = "do", choices = choices_of({ "sort_for_all" }) } }
		end, pick = sort_do } --: is(sorting, choosers.Chooser)
		local function toggled(all, id)
			--: is(all, String); is(id, String)
			local out, was_there = {}, false --: is(out, List(String))
			for one in all:gmatch("%S+") do if one == id then was_there = true else out[#out + 1] = one end end
			if not was_there then out[#out + 1] = id end
			return #out > 0 and table.concat(out, " ") or nil
		end
		--: is_function(toggled, { String, String }, { Optional(String) })
		local function is_usual() return is_same(filter, around.seen("folder", around.thing).filter) end
		--: is_function(is_usual, {}, { Boolean })
		local filtering = { id = "filter", label = around.label("filter"), field = words, says = function()
			noted:read("all")
			return next(filter) and #order .. " of " .. total .. " · " .. arranging.says(filter) or nil
		end, is_kept = function()
			noted:read("all")
			return next(filter) ~= nil
		end, clear = function() filter_by({}) end, groups = function()
			noted:read("all")
			local counts, wanted, of_kinds, dates, sizes = {}, {}, {}, {}, {}
			--: is(counts, Map(String, Number)); is(wanted, Set(String)); is(of_kinds, List(choosers.Choice)); is(dates, List(choosers.Choice)); is(sizes, List(choosers.Choice))
			for i in ipairs(all_now.names) do
				local kind = arranging.kind_of(all_now, i)
				counts[kind] = (counts[kind] or 0) + 1
			end
			for id in (filter.kinds or ""):gmatch("%S+") do wanted[id] = true end
			for _, one in ipairs(kinds.all) do
				local count, is_on = counts[one.id] or 0, wanted[one.id] == true
				if count > 0 or is_on then of_kinds[#of_kinds + 1] = { id = "kind " .. one.id, label = one.label, note = tostring(count), is_on = is_on } end
			end
			for i, one in ipairs(arranging.TIMES) do dates[i] = { id = "date " .. one.id, label = one.label, is_on = filter.modified == one.id } end
			for i, one in ipairs(arranging.SIZES) do sizes[i] = { id = "size " .. one.id, label = one.label, is_on = filter.size == one.id } end
			local out = { { label = "Type", is = "any", choices = of_kinds } } --: is(out, List(choosers.Group))
			if around.clock then out[#out + 1] = { label = "Date modified", is = "any", choices = dates } end
			out[#out + 1] = { label = "Size", is = "any", choices = sizes }
			if arrange_here and not is_usual() then out[#out + 1] = { label = "", is = "do", choices = choices_of({ "filter_always" }) } end
			return out
		end, pick = function(id)
			local what, one = id:match("^(%a+) (.*)$")
			if not what then return around.run(id, { around.thing }) end
			local new = copy_of(filter)
			if what == "kind" then new.kinds = toggled(new.kinds or "", one or "")
			elseif what == "date" then new.modified = new.modified ~= one and one or nil
			else new.size = new.size ~= one and one or nil end
			filter_by(new)
		end } --: is(filtering, choosers.Chooser)
		local function actions()
			local out = {} --: is(out, List(invoking.Action))
			local function add(id, run)
				--: is(id, String); is(run, Function({}, {}))
				out[#out + 1] = { id = id, needs = {}, run = function(_, context)
					run()
					context.finish()
				end }
			end
			--: is_function(add, { String, Function({}, {}) }, {})
			local files = in_files
			if files and files.texts.unsaved(files.path) > 0 then
				add("save_all", function()
					files.texts.save(files.path, function(count, why)
						around.say(why and "Not saved: " .. why or count == 1 and "Saved 1 file" or "Saved " .. count .. " files")
					end)
				end)
			end
			local now = searching
			if now then
				for _, one in ipairs(now.actions()) do out[#out + 1] = one end
				return out
			end
			if files and begin_search then add("find_in_files", find_in_files) end
			if arrange_here then
				for _, one in ipairs(arranging.orders) do add("sort_by_" .. one.id, function() order_by(one.id) end) end
				for _, id in ipairs({ "sort_ascending", "sort_descending", "names_natural", "names_plain", "folders_mixed", "folders_first", "sort_for_all" }) do
					local says = SAYS[id]
					if not says or said(says[1] or "") ~= says[2] then add(id, function() sort_do(id) end) end
				end
				add(wides and "layout_tiles" or "layout_list", function() layout_do(wides and "layout_tiles" or "layout_list") end)
				for _, one in ipairs(arranging.parts) do add("show_" .. one.id, function() layout_do("show_" .. one.id) end) end
				if around.has_side_preview then add("side_preview", function() layout_do("side_preview") end) end
				add("layout_for_all", function() layout_do("layout_for_all") end)
				if not is_usual() then
					add("filter_always", function()
						local own = copy_of(filter)
						arrange_here({ sort = nil, filter = own, layout = nil })
						noted:wrote("all")
						around.say(next(own) and "This folder will open with this filter" or "This folder will open without a filter")
					end)
				end
			end
			if next(filter) then add("filter_none", function() filter_by({}) end) end
			return out
		end
		--: is_function(actions, {}, { List(invoking.Action) })
		-- Above the list: the names of the columns. Pressing one sorts by it.
		local function head()
			local function named(name, id, label)
				--: is(name, String); is(id, String); is(label, String)
				local is_by = said("by") == id
				return { kind = "button", key = name, look = rule(name), text = label .. (is_by and (said("direction") == "descending" and " ↓" or " ↑") or ""), label = around.label("sort_by_" .. id), press = arrange_here and function() order_by(id) end or nil }
			end
			--: is_function(named, { String, String, String }, { things.Thing })
			local all = { named("head_title", "name", "Name") } --: is(all, List(things.Thing))
			for i, one in ipairs(parts) do all[#all + 1] = named("head_" .. i, one.id, one.label) end
			return { kind = "group", key = "head", look = rule("head"), label = "Columns", children = all }
		end
		--: is_function(head, {}, { things.Thing })
		local is_due = false
		local view = { page = function()
			noted:read("page")
			local in_search = searching
			if in_search then return in_search.page(around.seen("folder", around.thing).search(scale)) end
			noted:read("all")
			lay_out()
			-- The settings were changed elsewhere, such as for all folders.
			if not is_first and not is_due and not is_same(sort, around.seen("folder", around.thing).sort) then
				is_due = true
				kept:timers():after(0, function()
					is_due = false
					arrange(nil)
				end)
			end
			local columns = { { name = "Preview" }, { name = "Name" } } --: is(columns, List(things.Column))
			if wides then for _, one in ipairs(parts) do columns[#columns + 1] = { name = one.label } end elseif #parts > 0 then columns[3] = { name = "Properties" } end
			local main = { kind = "table", key = "all", look = rule("table"), row_look = rule("row"), states = over == "" and OVER or nil, name = around.thing.name, columns = columns, shows = wides and "list" or "tiles",
				source = source, row = wides and list_row or row, row_states = states_of, list = made, can_drag = true } --: is(main, things.Thing)
			if #order == 0 then main = { kind = "text", key = "nothing", look = rule("nothing"), text = trouble or total > 0 and "No items match the filter" or around.empty_text or "Empty folder", live = "status" } end
			return { title = around.thing.name, look = sheet(), top = wides and #order > 0 and { head() } or {}, main = main }
		end, find_in_files = find_text, size = function() return WIDE, HIGH end, close = function(done)
			is_closed = true
			local now = searching
			if now then now.close() end
			done()
		end, cancel = end_search, out = function()
			local own = {} --: is(own, Map(String, Json))
			for key, one in pairs(filter) do own[key] = one end
			local fields = { scale = scale, filter = { is = "object", fields = own } } --: is(fields, Map(String, Json))
			local now = searching
			if now then search_was, fields.is_searching = now.out(), true end
			if search_was ~= nil then fields.search = search_was end
			return { is = "object", fields = fields }
		end,
			actions = actions, choosers = function()
				noted:read("page")
				if searching then return {} end
				if arrange_here then return { sorting, filtering, laying } end
				return { filtering }
			end, pictures = function(name)
				local small = small_of(name)
				return small and small.picture or o.blank
			end, documents = function(name)
				local small = small_of(name)
				local cells = small and cells_of(name, small)
				if cells then return cells end
				local known = drawn[name]
				if not known then error("there is no table " .. name, 0) end
				return known.shown
			end, zoom = function(by)
				scale = by and math.max(0.5, math.min(4, scale * by)) or 1
				noted:wrote("page")
				around.keep()
			end, looked = function()
				local links = {} --: is(links, List(Thing))
				for name in pairs(shown_now) do
					local one = thing_at(name)
					if one and one.type == thing.LINK then links[#links + 1] = one end
				end
				if #links > 0 then around.small_again(links) end
				-- Called after each of thousands of files that are moved.
				if ask_again then ask_again() end
			end, reload = function(done)
				local now = searching
				if now then now.again() end
				hearers[#hearers + 1] = done
				local all = {} --: is(all, List(Thing))
				-- Those that are shown; previews of others are made when they're shown.
				for name in pairs(shown_now) do
					local one = thing_at(name)
					if one then all[#all + 1] = one end
				end
				shown_now = {}
				around.small_again(all)
				if look_again then look_again() end
			end, is_paper = true, takes = function()
				noted:read("page")
				noted:read("all")
				-- An empty folder takes the pointer everywhere, otherwise the window could not be dragged.
				if searching or #order == 0 or around.seen("folder", around.thing).window > 0 then return nil end
				return { is_part = function(path)
					local outer, last = path:match("^(.*)/([^/]+)$")
					if not outer or not last then return false end
					-- The box of each item including its name, and the scroll bar.
					return last == "bar" or all_now.index[percent.decoded(last)] ~= nil and all_now.index[percent.decoded(outer:match("[^/]*$") or "")] == nil
				end }
			end,
			side_preview = around.has_side_preview and { wide = function()
				noted:read("page")
				local wide = layout and layout.preview == "true" and json.read(layout.preview_wide or arranging.LAYOUT.preview_wide or "") or nil
				return type(wide) == "number" and wide or nil
			end, set_wide = function(wide) change_layout(function(new) new.preview_wide = tostring(wide) end) end } or nil,
			things = { chosen = function() return searching and {} or chosen() end, has = function(one) return choice:has(one.name) end, choose = function(one) choice:only({ one.name }) end, came = function(names, told)
				-- It can take two listings until all of them are included.
				brought, chosen_then, waits, brought_told = names, choice_now(), 2, told
				choose_brought()
			end, held = function(now)
				if now == held then return end
				held, held_key = now, nil
				arrange(all_now)
				if held_key then noted:wrote("entry " .. held_key) end
			end, renamed = function(from, to) if choice:has(from) then choice:only({ to }) end end, over = function(paths)
				local now = nil --: is(now, Optional(String))
				if searching then paths = nil end
				if paths then
					now = ""
					for _, path in ipairs(paths) do
						for part in path:gmatch("[^/]+") do
							local name = percent.decoded(part)
							local at = all_now.index[name]
							if at and all_now.is_folder(at) then now = name end
						end
					end
				end
				if now == over then return end
				over = now
				noted:wrote("page")
			end, at = function(paths)
				if searching then return nil end
				for _, path in ipairs(paths) do
					for part in path:gmatch("[^/]+") do
						local one = thing_at(percent.decoded(part))
						if one then return one end
					end
				end
				return nil
			end } } --: is(view, way.View)

		look_again = function(done)
			token = token + 1
			local mine = token
			list_folder(folder_at, all_now, function(all, why)
				if is_closed or mine ~= token then
					if done then done() end
					return
				end
				trouble = not all and why or nil
				came(all or listed.of({}))
				if done then done() end
				local heard = hearers
				hearers = {}
				for _, hear in ipairs(heard) do hear(trouble) end
				if is_told then return end
				is_told = true
				if was_searching then find_in_files() end
				told(view)
			end)
		end
		local pace = paced.new({ now_ms = around.now_ms, after = function(ms, run) around.timers:after(ms, run) end }, function(done) if look_again then look_again(done) end end)
		ask_again = pace.ask
		pace.ask()
		around.follow(folder_at, nil, pace.ask)
	end
	local own = { id = "folder", shows = "folders.folder.Folder", open = open } --: is(own, way.Way)
	return own
end
