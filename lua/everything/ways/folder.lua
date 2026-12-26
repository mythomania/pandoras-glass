-- Shows a folder as its items with previews, not as a table of names.
--
--   folder({ blank, draw_table }) -> a Way. blank: an empty picture. draw_table(table, options): a small drawing of a table's first rows; nil: not supported here
local changes = require("things.changes")
local controls = require("ui.control")
local elements = require("ui.elements")
local json = require("web.json")
local keeping = require("ui.kept")
local lists = require("ui.list")
local looks = require("ui.looks")
local paints = require("draw.paint")
local percent = require("web.percent")
local texts = require("unicode.texts")
local seens = require("everything.seen")
local shown = require("ui.shown")
local tables = require("tables.table")
local thing = require("everything.thing")
local things = require("ui.things")
local way = require("everything.way")

--: local Thing = thing.Thing
-- key: the name for its state in `kept`. size: of the letters. high: the height. Both in logical pixels
--: Small = { person = elements.Person, kept = keeping.Kept, key = String, size = Number, high = Number, seen = Function({}, { seens.Seen }) }
--: Options = { blank = paints.Image, draw_table = Optional(Function({ tables.Table, Small }, { shown.Shown })) }

-- Logical pixels.
local WIDE, HIGH, CELLS = 760, 540, 8.5
local NONE = {} --: is(NONE, looks.Rule)
local OVER, NO_STATES = { "over" }, {} --: is(OVER, List(String)); is(NO_STATES, List(String))

local function is_before(a, b)
	--: is(a, String)
	--: is(b, String)
	local one, other = texts.fold(a), texts.fold(b)
	-- Compares without the extension first, so that a name comes before longer names that begin with it.
	local stem, other_stem = one:match("^(.+)%.[^.]*$") or one, other:match("^(.+)%.[^.]*$") or other
	if stem ~= other_stem then return stem < other_stem end
	if one == other then return a < b end
	return one < other
end

return function(o)
	--: is(o, Options)
	local function open(around, told)
		--: is(around, way.Around)
		--: is(told, Function({ Optional(way.View) }, {}))
		local reach, types, folder_at, kept, noted = around.reach, around.types, around.part.at, around.kept, changes.new()
		local saved = around.saved
		local was, scale = type(saved) == "table" and saved.is == "object" and saved.fields.scale or nil, 1
		if type(was) == "number" then scale = was end
		local by_name, order, trouble, is_closed, token = {}, {}, nil, false, 0
		--: is(by_name, Map(String, Thing)); is(order, List(String)); is(trouble, Optional(String)); is(token, Number)
		local over = nil --: is(over, Optional(String))
		local look_again, is_told = nil, false
		--: is(look_again, Optional(Function({}, {})))
		local hearers = {} --: is(hearers, List(Function({ Optional(String) }, {})))

		local source = { count = function()
			noted:read("all")
			return #order
		end, key_at = function(i) return order[i] end, index_of = function(key)
			local first, last = 1, #order + 1
			while first < last do
				local middle = math.floor((first + last) / 2)
				if is_before(order[middle] or "", key) then first = middle + 1 else last = middle end
			end
			return first, order[first] == key
		end, name = function(key) return key end } --: is(source, controls.Source)
		local choice = kept:choice("all")
		local list = nil --: is(list, Optional(lists.ListBox))
		local function chosen()
			local out = {} --: is(out, List(Thing))
			for _, key in ipairs(list and list:chosen() or {}) do
				local one = by_name[key]
				if one then out[#out + 1] = one end
			end
			return out
		end
		--: is_function(chosen, {}, { List(Thing) })
		local made = lists.new({ name = around.thing.name, source = source, asked = kept:asking():of(source), choice = choice, opens = around.opens, open = function(keys)
			local all = {} --: is(all, List(Thing))
			for _, key in ipairs(keys) do
				local one = by_name[key]
				if one then all[#all + 1] = one end
			end
			around.run("open", all)
		end })
		list = made
		made:ask()

		local function rule(name)
			--: is(name, String)
			return around.seen("folder", around.thing).folder(scale)[name] or NONE
		end
		--: is_function(rule, { String }, { looks.Rule })
		-- The grids of table previews, by name. They're recreated when the table changes.
		local drawn = {} --: is(drawn, Map(String, { small = way.Small, size = Number, shown = shown.Shown }))
		local function cells_of(key, small)
			--: is(key, String); is(small, way.Small)
			local known, first, draw = drawn[key], small.table, o.draw_table
			if known and known.small == small and known.size == scale then return known.shown end
			if not first or not draw then return nil end
			local new = draw(first, { person = around.person, kept = kept, key = key, size = CELLS * scale, high = seens.SIDE * scale * around.person.style(16).size - 2, seen = function() return around.seen("table", around.thing) end })
			drawn[key] = { small = small, size = scale, shown = new }
			return new
		end
		--: is_function(cells_of, { String, way.Small }, { Optional(shown.Shown) })
		local function row(key)
			--: is(key, String)
			noted:read("entry " .. key)
			local one, seen = by_name[key], nil
			--: is(seen, Optional(things.Cell))
			local small = one and around.small(one)
			if small and small.picture then
				local whose = small.way
				local rounded = not small.is_shaped and whose and one and around.seen(whose, one).seen_in(scale) or nil --: is(rounded, Optional(looks.Rule))
				seen = { look = rule("small"), thing = { kind = "group", key = "middle", look = rule(rounded and "middle_rounded" or "middle"), children = { { kind = "picture", key = "picture", look = rounded or rule("seen"), picture = key, label = "" } } } }
			elseif one and thing.part(types, one, "folders.folder.Folder") then seen = { look = rule("place"), text = small and small.text or "" }
			elseif small and small.table and o.draw_table then seen = { look = rule("card"), thing = { kind = "document", key = "cells", document = key, label = "" } }
			elseif small and small.text then seen = { look = rule("words"), text = small.text }
			else seen = { look = rule("other"), text = key:match("%.(%w+)$") or "" } end
			local link_to, title = around.link_to, { look = rule("title"), text = key } --: is(title, things.Cell)
			if link_to and one then title = { look = rule("title"), thing = { kind = "link", key = "open", text = key, to = link_to(one) } } end
			return { seen, title }
		end
		--: is_function(row, { String }, { List(things.Cell) })

		-- Items that the user has just added, until they appear in the listing, and the selection at that time, which may change before then.
		local brought, chosen_then, waits = nil, "", 0 --: is(brought, Optional(List(String))); is(waits, Number)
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
				if by_name[name] then continue end
				waits = waits - 1
				if waits < 0 then brought = nil end
				return
			end
			brought = nil
			table.sort(names, is_before)
			local first = names[1]
			choice:choose(names)
			if first then choice:activate(first) end
			made:ask()
		end
		local function came(all)
			--: is(all, Map(String, Thing))
			local before = by_name
			by_name, order = all, {}
			for name in pairs(drawn) do if not all[name] then drawn[name] = nil end end
			for name, one in pairs(all) do
				order[#order + 1] = name
				local old = before[name]
				-- A different item with the same name, or changed content.
				if old and old.seen ~= one.seen then noted:wrote("entry " .. name) end
			end
			table.sort(order, is_before)
			noted:wrote("all")
			choose_brought()
		end
		local view = { page = function()
			noted:read("page")
			noted:read("all")
			local main = { kind = "table", key = "all", look = rule("table"), row_look = rule("row"), states = over == "" and OVER or nil, name = around.thing.name, columns = { { name = "Preview" }, { name = "Name" } },
				source = source, row = row, row_states = function(key) return over == key and OVER or NO_STATES end, list = made } --: is(main, things.Thing)
			if #order == 0 then main = { kind = "text", key = "nothing", look = rule("nothing"), text = trouble or "Empty folder", live = "status" } end
			return { title = around.thing.name, look = around.seen("folder", around.thing).folder(scale), top = {}, main = main }
		end, size = function() return WIDE, HIGH end, close = function(done)
			is_closed = true
			done()
		end, out = function() return { is = "object", fields = { scale = scale } } end,
			actions = way.no_actions, pictures = function(name)
				local one = by_name[name]
				local small = one and around.small(one)
				return small and small.picture or o.blank
			end, documents = function(name)
				local one = by_name[name]
				local small = one and around.small(one)
				local cells = small and cells_of(name, small)
				if cells then return cells end
				local known = drawn[name]
				if not known then error("there is no table " .. name, 0) end
				return known.shown
			end, zoom = function(by)
				scale = by and math.max(0.5, math.min(4, scale * by)) or 1
				noted:wrote("page")
				around.keep()
			end, looked = function() if look_again then look_again() end end, reload = function(done)
				hearers[#hearers + 1] = done
				local all = {} --: is(all, List(Thing))
				for _, one in pairs(by_name) do all[#all + 1] = one end
				around.small_again(all)
				if look_again then look_again() end
			end, is_paper = true, takes = function()
				noted:read("page")
				noted:read("all")
				-- An empty folder takes the pointer everywhere, otherwise the window could not be dragged.
				if #order == 0 or around.seen("folder", around.thing).window > 0 then return nil end
				return { is_part = function(path)
					local outer, last = path:match("^(.*)/([^/]+)$")
					if not outer or not last then return false end
					-- The box of each item including its name, and the scroll bar.
					return last == "bar" or by_name[percent.decoded(last)] ~= nil and by_name[percent.decoded(outer:match("[^/]*$") or "")] == nil
				end }
			end,
			things = { chosen = chosen, choose = function(one) choice:only({ one.name }) end, came = function(names)
				-- It can take two listings until all of them are included.
				brought, chosen_then, waits = names, choice_now(), 2
				choose_brought()
			end, renamed = function(from, to) if choice:has(from) then choice:only({ to }) end end, over = function(paths)
				local now = nil --: is(now, Optional(String))
				if paths then
					now = ""
					for _, path in ipairs(paths) do
						for part in path:gmatch("[^/]+") do
							local one = by_name[percent.decoded(part)]
							if one and thing.part(types, one, "folders.folder.Folder") then now = one.name end
						end
					end
				end
				if now == over then return end
				over = now
				noted:wrote("page")
			end, at = function(paths)
				for _, path in ipairs(paths) do
					for part in path:gmatch("[^/]+") do
						local one = by_name[percent.decoded(part)]
						if one then return one end
					end
				end
				return nil
			end } } --: is(view, way.View)

		look_again = function()
			token = token + 1
			local mine = token
			thing.list(reach, types, folder_at, function(listed, why)
				if is_closed or mine ~= token then return end
				local all = {} --: is(all, Map(String, Thing))
				trouble = not listed and why or nil
				for _, one in ipairs(listed or {}) do if not thing.is_hidden(one) then all[one.name] = one end end
				came(all)
				local heard = hearers
				hearers = {}
				for _, hear in ipairs(heard) do hear(trouble) end
				if is_told then return end
				is_told = true
				told(view)
			end)
		end
		look_again()
		around.follow(folder_at, nil, function() if look_again then look_again() end end)
	end
	local own = { id = "folder", shows = "folders.folder.Folder", open = open } --: is(own, way.Way)
	return own
end
