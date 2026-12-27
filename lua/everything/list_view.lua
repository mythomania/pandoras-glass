-- Shows a list of things as tiles with previews or as a list with columns, sorted and filtered: the view of a folder, and of every other list. What kind of list it is, and what is in it, comes
-- from the Way that uses it; this file knows neither folders nor where things come from.
--
--   list_view.new(o, around, feed) -> Shown. o: blank: an empty picture. draw_table(table, options): a small drawing of a table's first rows; nil: not supported here.
--       search: finding and replacing in files (everything.finding_in_files); nil: not supported here
--       values: what is read from inside files for their columns (files.read_values), for a Way that lists files; nil: nothing is
--       most_read(): to sort by what is inside files, more files than this are only read when the person asks for it ("read_all")
--     feed: what the Way says of its list:
--       kind: as everything.arranging has it. Its sort, filter and layout are the settings' for lists of this kind (everything.seen's lists), written by the window (way.Around's arrange). at_of(key): the address of the thing with this key. key_of(thing): the key of a thing of this list; nil: its name is. sample(keys): a list that stands for many things (way.Manys); nil: things are there anyway
--       reload(done): reads everything again; done(nil), or done(why). ask(): something may have changed
--       control(key): something to press on the row of this item, such as what plays it: a sign of SIGNS, what it's called, and what a press does, which neither chooses nor opens the item.
--         It's seen while the pointer is over the row, the row is chosen, or it's on (is_on); nil: this row has none. is_going: what it controls runs now. Over a
--         row's picture in the list layout, the control is then seen only while the pointer is over the row, and a small mark on the picture otherwise; there
--         it isn't seen for a chosen row either, so that the picture is
--       sign(key): a small sign before the name of this item that says how it stands, such as changed in its repository: text: one character. label: the same for who can't
--         see it. state: the state by which the look colors it; nil: this item has none
--       progress(key): how far something has come with this item, from 0 to 1, shown on its row; seek(share, is_dragged): the person wants it elsewhere; nil: nothing goes on
--       find(key, got): got(the thing with a key that isn't directly in the list, as those of the squares that are in others), or got(nil); nil: there are none
--       measured: what the things take up with all that they contain (everything.measuring), for a kind with parts that are `measured`. It's asked to measure once such a part is shown or sorted by; nil: nothing is
--       stays_at_beginning: a view that shows the beginning of the list goes on showing it when rows come before the first, as in a list whose rows change places by themselves.
--         Else what is seen stays where it is, and what comes before it is above
--   Has: what the list has now. supply: as everything.arranging has it. thing(key): made when it's asked for, so ask again rather than keep many
--   Shown:
--     view: the way.View. Hand it on once came() was called
--     came(has, trouble): this is all there is now. trouble: why it couldn't be read, with a `has` of nothing
--     changed(keys): in the `has` that came last, these are different, new or gone
--     is_closed()
--     order: what is shown, in the order it's shown in: count(), key_at(i), index_of(key)
--     how() -> the sort and the filter that it's shown with now, as everything.arranging has them: copies
--     redraw(key): its row is drawn again, where it is; for what a Way shows of a thing that isn't in the supply
--   What a change costs is in everything.arranged; rows are made for what is seen.
local arranged = require("everything.arranged")
local arranging = require("everything.arranging")
local bindings = require("ui.bindings")
local read_values = require("files.read_values")
local changes = require("things.changes")
local choosers = require("ui.chooser")
local controls = require("ui.control")

local elements = require("ui.elements")
local invoking = require("actions.invoking")
local json = require("web.json")
local editors = require("text.editor")
local keeping = require("ui.kept")
local listed = require("everything.listed")
local lists = require("ui.list")
local measuring = require("everything.measuring")
local looks = require("ui.looks")
local paints = require("draw.paint")
local percent = require("web.percent")
local seens = require("everything.seen")
local shown = require("ui.shown")
local squares = require("everything.squares")
local tables = require("tables.table")
local thing = require("everything.thing")
local things = require("ui.things")
local toolbars = require("ui.toolbar")
local way = require("everything.way")

local M = {}

--: local Json = json.Json
--: local Thing = thing.Thing
-- key: the name for its state in `kept`. size: of the letters. high: the height. Both in logical pixels
--: Small = {
--:   person = elements.Person,
--:   kept = keeping.Kept,
--:   key = String,
--:   size = Number,
--:   high = Number,
--:   seen = Function({}, { seens.Seen }),
--: }
--: extends(Small, way.Drawing)
--: Options = {
--:   search = Optional(Function({ way.Around, way.Files, Optional(Json), Function({}, {}) }, { way.Searching })),
--:   blank = paints.Image,
--:   draw_table = Optional(Function({ tables.Table, Small }, { shown.Shown })),
--:   values = Optional(read_values.Named),
--:   most_read = Optional(Function({}, { Number })),
--: }
--: Feed = {
--:   kind = arranging.Kind,
--:   at_of = Function({ String }, { String }),
--:   key_of = Optional(Function({ Thing }, { String })),
--:   sample = Optional(Function({ List(String) }, { List(Thing) })),
--:   reload = Function({ Function({ Optional(String) }, {}) }, {}),
--:   ask = Function({}, {}),
--:   stays_at_beginning = Optional(Boolean),
--:   measured = Optional(measuring.Measured),
--:   find = Optional(Function({ String, Function({ Optional(Thing) }, {}) }, {})),
--:   control = Optional(Function({ String }, { Optional(RowControl) })),
--:   progress = Optional(Function({ String }, { Optional(RowProgress) })),
--:   sign = Optional(Function({ String }, { Optional(RowSign) })),
--: }
--: RowSign = { text = String, label = String, state = String }
--: RowControl = {
--:   sign = String,
--:   label = String,
--:   is_on = Boolean,
--:   is_going = Boolean,
--:   press = Function({}, {}),
--: }
--: RowProgress = {
--:   share = Number,
--:   seek = Function({ Number, Boolean }, {}),
--:   wave = Optional(toolbars.Wave),
--:   live = Optional(Function({}, { Number })),
--: }
--: Said = {
--:   sort = Map(String, String),
--:   filter = Map(String, String),
--:   layout = Map(String, String),
--: }
--: Has = {
--:   supply = arranging.Supply,
--:   thing = Function({ String }, { Optional(Thing) }),
--: }
--: Order = {
--:   count = Function({}, { Number }),
--:   key_at = Function({ Number }, { Optional(String) }),
--:   index_of = Function({ String }, { Optional(Number) }),
--: }
--: Shown = {
--:   view = way.View,
--:   came = Function({ Has, Optional(String) }, {}),
--:   changed = Function({ List(String) }, {}),
--:   is_closed = Function({}, { Boolean }),
--:   order = Order,
--:   how = Function({}, { Map(String, String), Map(String, String) }),
--:   redraw = Function({ String }, {}),
--: }

-- Logical pixels.
local WIDE, HIGH, CELLS = 760, 540, 8.5
-- What the matches in files need, so that a line of code usually fits beside its number and several files are visible.
local SEARCH_WIDE, SEARCH_HIGH = 1000, 800
local NONE = {} --: is(NONE, looks.Rule)
-- How wide a character in a square is on average, in sizes of the usual text: the look writes them at 0.6875 of that, and a character is about half as wide as high.
local SQUARE_LETTER = 0.6875 * 0.55
-- HELD: not dropped yet. AWAY: it would go into a folder that is here, but keeps its space, as otherwise that folder would move away from the pointer.
local ON, GOING = { "on" }, { "on", "going" } --: is(ON, List(String)); is(GOING, List(String))
local OVER, CUT, HELD, AWAY, NO_STATES = { "over" }, { "cut" }, { "held" }, { "away" }, {} --: is(HELD, List(String)); is(AWAY, List(String)); is(OVER, List(String)); is(CUT, List(String)); is(NO_STATES, List(String))
-- What a control shows. TODO: ui.toolbar's drawn signs, once a ui.things Button can have one.
local SIGNS = { play = "▶", pause = "⏸", again = "↻" } --: is(SIGNS, Map(String, String))
local NOTHING = { supply = arranging.supply(listed.of({})), thing = function() return nil end } --: is(NOTHING, Has)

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

function M.new(o, around, feed)
	--: is(o, Options); is(around, way.Around); is(feed, Feed)
	local types, kept, noted, kind = around.types, around.kept, changes.new(), feed.kind
	local BEGINS_DOWN = {} --: is(BEGINS_DOWN, Set(String))
	for _, one in ipairs(kind.parts) do if one.begins_down then BEGINS_DOWN[one.id] = true end end
	local function said_now()
		local own = around.seen(kind.id, around.thing).lists[kind.id]
		return { sort = own and own.sort or kind.sort, filter = own and own.filter or {}, layout = own and own.layout or kind.layout }
	end
	--: is_function(said_now, {}, { Said })
	local saved = around.saved
	local was, scale = type(saved) == "table" and saved.is == "object" and saved.fields.scale or nil, 1
	if type(was) == "number" then scale = was end
	-- has: all that is in the list. order: what of it is shown, and where. version: another one whenever `has` has something else.
	local has, order, version, trouble, is_closed = NOTHING, arranged.new(), 0, nil, false
	--: is(has, Has); is(trouble, Optional(String)); is(version, Number)
	-- While the person has a button down in the list or a menu of it open (way.View's keep_still), no row changes its place: changed_still are those that are different,
	-- new or gone since, all_changed_still: nobody knows which; they're filed when it ends. names_still: what the rows that were seen were called, for one that is gone meanwhile.
	local is_still, changed_still, all_changed_still, names_still = false, {}, false, {} --: is(changed_still, Set(String)); is(names_still, Map(String, String))
	-- The things that aren't directly in the list and were pointed at or chosen in the squares, by key.
	local deep, deep_count = {}, 0 --: is(deep, Map(String, Thing))
	-- Whether the layout is "squares" (everything.squares), where what is chosen needn't be in the list.
	local is_squared = false
	local function thing_at(key) return has.thing(key) or deep[key] end
	--: is_function(thing_at, { String }, { Optional(Thing) })
	local function key_of(one)
		--: is(one, Thing)
		local own = feed.key_of
		return own and own(one) or one.name
	end
	--: is_function(key_of, { Thing }, { String })
	local function is_there(key)
		--: is(key, String)
		return has.supply.mark(key) ~= nil
	end
	--: is_function(is_there, { String }, { Boolean })
	-- sort, midnight: what the order was made with.
	local sort, filing, midnight = {}, nil, 0 --: is(sort, Map(String, String)); is(filing, Optional(arranged.Filing))
	local filter = {} --: is(filter, Map(String, String))
	local saved_filter = type(saved) == "table" and saved.is == "object" and saved.fields.filter or nil
	if type(saved_filter) == "table" and saved_filter.is == "object" then
		for key, one in pairs(saved_filter.fields) do if type(one) == "string" then filter[key] = one end end
	else filter = copy_of(said_now().filter) end
	-- held: what is dragged over it, as an item that isn't there yet. held_key: its name, and a number if there is one of that name.
	local held, held_key = nil, nil --: is(held, Optional(way.Held)); is(held_key, Optional(String))
	local over = nil --: is(over, Optional(String))

	-- Whether the view is still to be told what stays in place after the last change (ui.control, Source).
	local stays_due = false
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
		return ask ~= nil and is_there(key) and ask(feed.at_of(key))
	end
	--: is_function(is_cut, { String }, { Boolean })
	local source = { count = function()
		noted:read("all")
		return order.count()
	end, key_at = function(i) return order.key_at(i) end, index_of = function(key) return order.index_of(key) end, name = function(key) return has.supply.name(key) .. (is_cut(key) and ", cut" or "") end, stays = function(key)
		if not stays_due then return nil, false end
		stays_due = false
		-- Sorted by what is read from the files, rows come before the first as they are read, as in a list that changes by itself.
		local is_read = false
		for _, one in ipairs(kind.parts) do if one.id == sort.by and one.of then is_read = true end end
		return order.stays(key, feed.stays_at_beginning == true or is_read)
	end } --: is(source, controls.Source)
	local choice = kept:choice("all")
	local list = nil --: is(list, Optional(lists.ListBox))
	-- From so many on, a few stand for all of them (way.Many). Making that many takes about 40 ms.
	local MANY = 200
	-- The last answer, since it's asked for several times in a row, and making thousands of things takes seconds.
	local last_version, last_keys, last_chosen, last_marks = -1, {}, {}, {} --: is(last_marks, Map(String, String)); is(last_keys, List(String)); is(last_chosen, List(Thing))
	local function chosen()
		local keys = list and list:chosen() or {}
		if is_squared then
			keys = {}
			for key in pairs(choice:all()) do keys[#keys + 1] = key end
			table.sort(keys)
		end
		local is_known = last_version == version and #keys == #last_keys
		if is_known then for i, key in ipairs(keys) do if last_keys[i] ~= key then is_known = false end end end
		if is_known then return last_chosen end
		local sample = feed.sample
		if sample and #keys >= MANY then
			local names = {} --: is(names, List(String))
			for i, key in ipairs(keys) do names[i] = key end
			last_version, last_keys, last_chosen, last_marks = version, names, sample(names), {}
			return last_chosen
		end
		-- After the list was read again, those that are still the same needn't be made again.
		local before = {} --: is(before, Map(String, Thing))
		for _, one in ipairs(last_chosen) do before[key_of(one)] = one end
		local out, names, marks = {}, {}, {} --: is(out, List(Thing)); is(names, List(String)); is(marks, Map(String, String))
		for _, key in ipairs(keys) do
			local mark, there = has.supply.mark(key), before[key]
			local one = there and mark and mark == last_marks[key] and there or thing_at(key)
			if one then out[#out + 1] = one end
			marks[key], names[#names + 1] = mark, key
		end
		last_version, last_keys, last_chosen, last_marks = version, names, out, marks
		return out
	end
	--: is_function(chosen, {}, { List(Thing) })
	local made = lists.new({ name = around.thing.name, source = source, asked = kept:asking():of(source), choice = choice, frames = function(how) return around.drag_of("content:" .. how .. "drag", { "select area" }) ~= nil end, opens = around.opens, does = function(key, p)
		local id, one = around.drag_of(bindings.of_press(p), nil), thing_at(key)
		if not id or not one then return false end
		around.run(id, { one })
		return true
	end, open = function(keys)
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
		local wanted = said_now().layout
		if layout and is_same(layout, wanted) then return end
		local was_squares = layout ~= nil and layout.as == "squares"
		layout, parts, wides = copy_of(wanted), arranging.shown(kind, wanted), nil
		is_squared = feed.measured ~= nil and kind.squares_by ~= nil and wanted.as == "squares"
		if was_squares and wanted.as ~= "squares" then
			-- What was chosen inside other things isn't in the list.
			local still = {} --: is(still, List(String))
			for key in pairs(choice:all()) do if has.thing(key) then still[#still + 1] = key end end
			choice:choose(still)
		end
		if (wanted.as or kind.layout.as) ~= "list" then return end
		local all = {} --: is(all, List(Number))
		for i, one in ipairs(parts) do all[i] = one.wide end
		wides = all
	end
	lay_out()
	-- Measuring: of what takes up the space (feed.measured), which begins when something is shown or sorted by that needs it.
	local measured, MEASURED = feed.measured, {} --: is(MEASURED, Set(String))
	for _, one in ipairs(kind.parts) do if one.measured then MEASURED[one.id] = true end end
	local function is_squares() return is_squared end
	--: is_function(is_squares, {}, { Boolean })
	-- Whether something that is shown now needs it; by_sort: the order does.
	local function needs_measured()
		local by_sort, is_needed = MEASURED[said_now().sort.by or ""] == true, is_squares()
		for _, one in ipairs(parts) do is_needed = is_needed or MEASURED[one.id] == true end
		return is_needed or by_sort, by_sort
	end
	--: is_function(needs_measured, {}, { Boolean, Boolean })
	-- is_asked: the person has just chosen what needs it.
	local function measure_if_needed(is_asked)
		--: is(is_asked, Boolean)
		if measured and needs_measured() then measured.want(is_asked) end
	end
	--: is_function(measure_if_needed, { Boolean }, {})
	local function sheet() return around.seen(kind.id, around.thing).folder(scale, wides) end
	--: is_function(sheet, {}, { looks.Sheet })
	local function rule(name)
		--: is(name, String)
		return sheet()[name] or NONE
	end
	--: is_function(rule, { String }, { looks.Rule })
	local function find_deep(key, got)
		--: is(key, String); is(got, Optional(Function({ Thing }, {})))
		local known, find = thing_at(key), feed.find
		if known then
			if got then got(known) end
			return
		end
		if not find or key == "" then return end
		find(key, function(one)
			if not one or is_closed then return end
			if deep_count >= 200 then deep, deep_count = {}, 0 end
			if not deep[key] then deep[key], deep_count = one, deep_count + 1 end
			version = version + 1
			noted:wrote("page")
			if got then got(one) end
		end)
	end
	--: is_function(find_deep, { String, Optional(Function({ Thing }, {})) }, {})
	-- The layout "squares", once it's used.
	local squared = nil --: is(squared, Optional(squares.Squares))
	local function squares_now()
		local now, areas, by = squared, measured, nil --: is(by, Optional(arranging.Part))
		for _, one in ipairs(kind.parts) do if one.id == kind.squares_by then by = one end end
		if now or not areas or not by then return now end
		local root, written, name = type(saved) == "table" and saved.is == "object" and saved.fields.squares_root or nil, around.written, by.name
		local new = nil --: is(new, Optional(squares.Squares))
		new = squares.new({ areas = areas, plane = kept:plane("squares"), choice = choice, list = made, rule = rule, label = around.thing.name, root = type(root) == "string" and root or nil,
			written = function(size) return written and written(name, size) or tostring(size) end, letter = SQUARE_LETTER * around.person.style(16).size,
			changed = function()
				local at = new and new.pointed()
				if at then find_deep(at, nil) end
				for key in pairs(choice:all()) do find_deep(key, nil) end
				noted:wrote("page")
			end, open = function(key) find_deep(key, function(one) around.run("open", { one }) end) end, size = function()
				local w, h, size = 0, 0, around.window_size
				if size then w, h = size() end
				if w < 1 or h < 1 then return WIDE, HIGH end
				return w, h
			end })
		squared = new
		return new
	end
	--: is_function(squares_now, {}, { Optional(squares.Squares) })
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
	local function name_of(key)
		--: is(key, String)
		return not is_there(key) and names_still[key] or has.supply.name(key)
	end
	--: is_function(name_of, { String }, { String })
	local function is_missing(key)
		--: is(key, String)
		local ask, one = around.is_missing, thing_at(key)
		return ask ~= nil and one ~= nil and ask(one)
	end
	--: is_function(is_missing, { String }, { Boolean })
	local function states_of(key)
		--: is(key, String)
		if over == key then return OVER elseif is_cut(key) or is_missing(key) then return CUT elseif key ~= held_key or is_there(key) then return NO_STATES end
		return (over or "") ~= "" and AWAY or HELD
	end
	--: is_function(states_of, { String }, { List(String) })
	local function text_of(part, key, small)
		--: is(part, arranging.Part); is(key, String); is(small, Optional(way.Small))
		if not is_there(key) then return "" end
		local want = has.supply.want
		if want then want(key, part.id) end
		return arranging.text(part, has.supply, key, around.written, small and small.count)
	end
	--: is_function(text_of, { arranging.Part, String, Optional(way.Small) }, { String })
	-- look: of its rule; nil: "control". Also: whether it is_going.
	local function control_of(key, look)
		--: is(key, String); is(look, Optional(String))
		local control = feed.control and feed.control(key)
		if not control then return nil, false end
		local button = { kind = "button", key = "control", look = rule(look or "control"), states = control.is_going and GOING or control.is_on and ON or nil, text = SIGNS[control.sign] or control.sign, label = control.label, press = control.press } --: is(button, things.Thing)
		return button, control.is_going
	end
	--: is_function(control_of, { String, Optional(String) }, { Optional(things.Thing), Boolean })
	local function progress_of(key)
		--: is(key, String)
		local progress = feed.progress and feed.progress(key)
		if not progress then return nil end
		local bar = { kind = "range", key = "progress", look = rule("progress"), label = "Progress", value = progress.share, text = math.floor(progress.share * 100 + 0.5) .. "%", set = progress.seek, wave = progress.wave, live = progress.live } --: is(bar, things.Thing)
		return bar
	end
	--: is_function(progress_of, { String }, { Optional(things.Thing) })
	-- The name of a thing as its cell, with the sign of the feed before it, if it has one. to: where the name leads as a link; nil: it's no link.
	local function title_of(key, to)
		--: is(key, String); is(to, Optional(String))
		local ask = feed.sign
		local sign = ask and is_there(key) and ask(key) or nil
		if not sign then
			local plain = { look = rule("title"), text = name_of(key) } --: is(plain, things.Cell)
			if to then plain = { look = rule("title"), thing = { kind = "link", key = "open", text = has.supply.name(key), to = to } } end
			return plain
		end
		local mark = { kind = "text", key = "sign", look = rule("sign"), states = { sign.state }, text = sign.text, label = sign.label } --: is(mark, things.Thing)
		local named = { kind = "text", key = "name", look = rule("signed_name"), text = name_of(key) } --: is(named, things.Thing)
		if to then named = { kind = "link", key = "open", look = rule("signed_link"), text = has.supply.name(key), to = to } end
		local signed = { look = rule("title"), thing = { kind = "group", key = "signed", look = rule("signed"), children = { mark, named } } } --: is(signed, things.Cell)
		return signed
	end
	--: is_function(title_of, { String, Optional(String) }, { things.Cell })
	-- What a tile shows of a thing: its picture, or what stands for one. look(name): the rule of that name in the sheet of the tiles; size: theirs, as that sheet was made for.
	local function seen_of(key, small, look, size)
		--: is(key, String); is(small, Optional(way.Small)); is(look, Function({ String }, { looks.Rule })); is(size, Number)
		local one = thing_at(key)
		if small and small.picture then
			local whose = small.way
			local rounded = not small.is_shaped and whose and one and around.seen(whose, one).seen_in(size) or nil --: is(rounded, Optional(looks.Rule))
			return { look = look("small"), thing = { kind = "group", key = "middle", look = look(rounded and "middle_rounded" or "middle"), children = { { kind = "picture", key = "picture", look = rounded or look("seen"), picture = key, label = "" } } } }
		elseif one and thing.part(types, one, "folders.folder.Folder") then return { look = look("place"), text = small and small.text or "" }
		elseif small and (small.table and o.draw_table or small.drawn) then return { look = look("card"), thing = { kind = "document", key = "cells", document = key, label = "" } }
		elseif small and small.text then return { look = look("words"), text = small.text } end
		return { look = look("other"), text = key:match("%.(%w+)$") or "" }
	end
	--: is_function(seen_of, { String, Optional(way.Small), Function({ String }, { looks.Rule }), Number }, { things.Cell })
	local function row(key, is_unseen)
		--: is(key, String); is(is_unseen, Boolean)
		noted:read("entry " .. key)
		local one = thing_at(key)
		local small = nil --: is(small, Optional(way.Small))
		if not is_unseen then small = small_of(key) end
		local seen = seen_of(key, small, rule, scale)
		local link_to = around.link_to
		local title = title_of(key, link_to and one and link_to(one) or nil)
		local cells = { seen, title } --: is(cells, List(things.Cell))
		local texts = {} --: is(texts, List(String))
		for _, part in ipairs(parts) do
			local text = text_of(part, key, small)
			if text ~= "" then texts[#texts + 1] = text end
		end
		if is_missing(key) then texts = { "Missing" } end
		if #parts > 0 or texts[1] then cells[3] = { look = rule("note"), text = table.concat(texts, " · ") } end
		local control = control_of(key)
		if control then
			local extras, progress = { control }, progress_of(key) --: is(extras, List(things.Thing))
			if progress then extras[2] = progress end
			cells[#cells + 1] = { look = rule("extras"), thing = { kind = "group", key = "extras", look = rule("extras_group"), children = extras } }
		end
		return cells
	end
	--: is_function(row, { String, Boolean }, { List(things.Cell) })
	local function list_row(key, is_unseen)
		--: is(key, String); is(is_unseen, Boolean)
		noted:read("entry " .. key)
		local one, icon = thing_at(key), { kind = "group", key = "box", look = rule("icon_other"), children = {} } --: is(icon, things.Thing)
		local small = nil --: is(small, Optional(way.Small))
		if not is_unseen then small = small_of(key) end
		local pictured, progress = small ~= nil and small.picture ~= nil, progress_of(key)
		local control, is_going = control_of(key, pictured and "icon_over" or nil)
		if pictured then
			-- The control is over the picture, where the arrangement of icon_middle has it, and so is the mark, below the control.
			local layers = { { kind = "picture", key = "picture", look = rule("icon_seen"), picture = key, label = "" } } --: is(layers, List(things.Thing))
			if is_going then layers[2] = { kind = "group", key = "going", look = rule("icon_going"), children = { { kind = "group", key = "sign", look = rule("icon_going_sign"), children = {
				{ kind = "group", key = "low", look = rule("icon_going_low"), children = {} }, { kind = "group", key = "high", look = rule("icon_going_high"), children = {} }, { kind = "group", key = "middle", look = rule("icon_going_middle"), children = {} } } } } } end
			if control then layers[#layers + 1] = control end
			icon = { kind = "group", key = "middle", look = rule("icon_middle"), children = layers }
		elseif control then icon = { kind = "group", key = "box", look = rule("icon_control"), children = { control } }
		elseif one and thing.part(types, one, "folders.folder.Folder") then icon = { kind = "group", key = "box", look = rule("icon_place"), children = {} } end
		local link_to = around.link_to
		local title = title_of(key, link_to and one and link_to(one) or nil) --: is(title, things.Cell)
		if progress then
			local name = link_to and one and { kind = "link", key = "open", text = has.supply.name(key), to = link_to(one) } or { kind = "text", key = "name", text = has.supply.name(key) } --: is(name, things.Thing)
			title = { look = rule("title"), thing = { kind = "group", key = "going", look = rule("title_group"), children = { name, progress } } }
		end
		local cells = { { look = rule("icon"), thing = icon }, title } --: is(cells, List(things.Cell))
		for i, part in ipairs(parts) do
			-- A share of something is a bar that nobody can move, and says the share as text to who can't see it.
			local share = part.bar and is_there(key) and has.supply.value(key, part.id) or nil
			if type(share) == "number" then
				cells[#cells + 1] = { look = rule("part_" .. i), thing = { kind = "meter", key = "bar_" .. part.id, label = part.label, value = math.max(0, math.min(1, share)), text = text_of(part, key, small) } }
			else cells[#cells + 1] = { look = rule("part_" .. i), text = text_of(part, key, small) } end
		end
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
			if is_there(name) then continue end
			waits = waits - 1
			if waits < 0 then brought = nil end
			return
		end
		brought = nil
		-- What the filter hides can't be chosen, and came() has said that it's hidden.
		local seen, at = {}, {} --: is(seen, List(String)); is(at, Map(String, Number))
		for _, name in ipairs(names) do
			if order.has(name) then seen[#seen + 1], at[name] = name, order.index_of(name) end
		end
		if #seen == 0 then return end
		names = seen
		table.sort(names, function(a, b) return (at[a] or 0) < (at[b] or 0) end)
		local first = names[1]
		choice:choose(names)
		if first then choice:activate(first) end
		made:ask()
		if brought_told then brought_told() end
	end
	local function clock() return around.clock and around.clock() or { now = 0, midnight = 0 } end
	--: is_function(clock, {}, { arranging.Clock })
	-- What is dragged over it is shown where it would be, under a name that nothing here has.
	local function hold()
		local now_held = held
		local how = filing
		if not now_held or not how then
			held_key = nil
			return order.hold(nil, false, nil, "")
		end
		local key, n = now_held.name, 1
		while is_there(key) do
			n = n + 1
			key = now_held.name .. " " .. n
		end
		held_key = key
		order.hold(key, how.filed_of(key))
	end
	-- Sorts and filters all that is there. is_chosen: the person has chosen another order or filter, which is shown from its beginning, or where the selection is.
	local function arrange(is_chosen)
		--: is(is_chosen, Boolean)
		local now = clock()
		sort, midnight = copy_of(said_now().sort), now.midnight
		local how = arranging.filing(kind, function() return has.supply end, sort, filter, now)
		filing = how
		-- What isn't shown can't stay chosen. Those that stay, in the order they had.
		local still, at = {}, {} --: is(still, List(String)); is(at, Map(String, Number))
		if is_chosen then
			for key in pairs(choice:all()) do
				if order.has(key) then still[#still + 1], at[key] = key, order.index_of(key) end
			end
			table.sort(still, function(a, b) return (at[a] or 0) < (at[b] or 0) end)
		end
		order.show(has.supply, how)
		hold()
		if is_chosen then
			local left = {} --: is(left, List(String))
			for _, key in ipairs(still) do if order.has(key) then left[#left + 1] = key end end
			choice:choose(left)
			local first = left[1]
			if first then choice:activate(first) end
		end
		stays_due = is_chosen
		noted:wrote("all")
	end
	--: is_function(arrange, { Boolean }, {})
	-- While all files are read to sort or filter them: how many there were to read, and about how many are left. to_read 0: nothing is being read.
	local to_read, left_to_read = 0, 0
	-- How many files the filter hides because they aren't read, and won't be unless somebody asks.
	local not_read = 0
	local function stop_reading()
		local reading, wanted = has.supply.reading, arranging.read_kinds(kind, { by = "name" }, filter)
		if reading then reading.stop() end
		to_read, left_to_read = 0, 0
		not_read = reading and wanted ~= "" and reading.left(wanted) or 0
		noted:wrote("all")
	end
	-- The kinds of files that the sort and the filter need read.
	local function kinds_to_read() return arranging.read_kinds(kind, sort, filter) end
	--: is_function(kinds_to_read, {}, { String })
	-- Sorting or filtering by what is inside the files needs all of them read: that is said, and above o.most_read only done when asked (is_asked).
	local function read_to_sort(is_asked)
		--: is(is_asked, Boolean)
		local reading, wanted = has.supply.reading, kinds_to_read()
		local left = reading and wanted ~= "" and reading.left(wanted) or 0
		not_read = 0
		if not reading or left == 0 then
			to_read, left_to_read = 0, 0
			return
		end
		local files_text = left == 1 and "1 file" or json.number(left) .. " files"
		-- to_read > 0: somebody asked for all of them, and the folder was listed again meanwhile.
		if is_asked or to_read > 0 or left <= (o.most_read and o.most_read() or 0) then
			reading.all(wanted)
			to_read, left_to_read = math.max(to_read - left_to_read + left, left), left
		else
			local for_filter = arranging.read_kinds(kind, { by = "name" }, filter)
			not_read = for_filter ~= "" and reading.left(for_filter) or 0
			local label = nil --: is(label, Optional(String))
			for _, one in ipairs(kind.parts) do if one.id == sort.by and one.of then label = one.label end end
			around.say((label and "Sorted by “" .. label .. "”" or "Filtered") .. " as far as it's known. “Read all” reads the other " .. files_text)
		end
	end
	--: is_function(read_to_sort, { Boolean }, {})
	local is_first = true
	-- keys: what is different, new or gone; nil: nobody knows, so all of it is compared.
	local function took(keys)
		--: is(keys, Optional(List(String)))
		version = version + 1
		-- What is said of several chosen ones is of what they have now.
		noted:wrote("taken")
		if is_still then
			-- Each is drawn again where it is, with what it has now; what is gone keeps its row until the order is made again.
			for _, key in ipairs(keys or {}) do
				changed_still[key] = true
				noted:wrote("entry " .. key)
			end
			all_changed_still = all_changed_still or keys == nil
			return
		end
		for name in pairs(drawn) do if not is_there(name) then drawn[name] = nil end end
		local new, is_listed = {}, keys == nil --: is(new, List(String))
		if keys and to_read > 0 then
			-- Each row that is told as changed may be one that was read; when none seem left, they are counted.
			left_to_read = left_to_read - #keys
			if left_to_read <= 0 then
				local reading, wanted = has.supply.reading, kinds_to_read()
				left_to_read = reading and wanted ~= "" and reading.left(wanted) or 0
				if left_to_read == 0 then to_read = 0 end
			end
		end
		if keys and not_read > 0 then
			-- Rows that somebody looked at were read.
			local reading, wanted = has.supply.reading, arranging.read_kinds(kind, { by = "name" }, filter)
			not_read = reading and wanted ~= "" and reading.left(wanted) or 0
		end
		if filing ~= nil and is_same(sort, said_now().sort) and midnight == clock().midnight then
			if keys then new = order.changed(keys) else keys, new = order.came(has.supply) end
			if held and held_key and is_there(held_key) then hold() end
			stays_due = true
			noted:wrote("all")
		else
			keys = keys or has.supply.keys()
			for _, name in ipairs(keys) do if is_there(name) and not order.knows(name) then new[#new + 1] = name end end
			arrange(false)
			is_listed = true
		end
		if is_listed then read_to_sort(false) end
		-- A different item with the same name, or changed content.
		for _, name in ipairs(keys) do noted:wrote("entry " .. name) end
		if not is_first then
			local count, first = 0, nil --: is(first, Optional(String))
			for _, name in ipairs(new) do if not order.has(name) then count, first = count + 1, name end end
			if first then around.say(count == 1 and "“" .. has.supply.name(first) .. "” is hidden by the filter" or count .. " new items are hidden by the filter") end
		end
		-- It went while the window was closed, so its place isn't known. As the active one it would scroll to the beginning.
		local active = choice.active
		if is_first and active and not is_there(active) then choice:activate(nil) end
		is_first = false
		choose_brought()
	end
	--: is_function(took, { Optional(List(String)) }, {})

	-- Sorting and filtering ----------------------------------------------------------------------------------------

	-- Not among the texts of the thing, which are kept with it.
	local words = keeping.new(nil):field("words", { text = filter.text, now_ms = around.now_ms, changed = function(text)
		local now = text()
		if (filter.text or "") == now then return end
		filter.text = now ~= "" and now or nil
		arrange(true)
		around.keep()
	end })
	-- A name with its value that the filter compares is shown as a token; the text stays what is typed and kept.
	words:mark_tokens(function(text)
		local pieces, out = has.supply.pieces, {} --: is(out, List(editors.Token))
		for _, piece in ipairs(pieces and pieces(text) or {}) do
			local colon = piece.colon
			if colon then out[#out + 1] = { from = piece.from - 1, colon = colon - 1, to = piece.to - 1 } end
		end
		return out
	end)
	-- How the piece at the caret could go on, as the filter's panel listed it last.
	local offered = {} --: is(offered, List(arranging.Suggestion))
	local function filter_by(new)
		--: is(new, Map(String, String))
		filter = new
		if words:text() ~= (new.text or "") then
			words.on:set_text(new.text or "")
			words:touched()
		end
		arrange(true)
		read_to_sort(false)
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
	local write, write_all = around.arrange, around.arrange_all
	local arrange_here, arrange_all = write and function(new) write(kind.id, new) end or nil, write_all and function(what) write_all(kind.id, what) end or nil
	--: is(arrange_here, Optional(Function({ arranging.Arranged }, {}))); is(arrange_all, Optional(Function({ OneOf("sort", "filter", "layout") }, {})))
	local function sort_by(f)
		--: is(f, Function({ Map(String, String) }, {}))
		if not arrange_here then return end
		local new = {} --: is(new, Map(String, String))
		for key, one in pairs(kind.sort) do new[key] = sort[key] or one end
		f(new)
		arrange_here({ sort = new, filter = nil, layout = nil })
		arrange(true)
		read_to_sort(false)
		measure_if_needed(true)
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
		return sort[key] or kind.sort[key] or ""
	end
	--: is_function(said, { String }, { String })
	local function change_layout(f)
		--: is(f, Function({ Map(String, String) }, {}))
		if not arrange_here then return end
		local new = {} --: is(new, Map(String, String))
		for key, one in pairs(kind.layout) do new[key] = layout and layout[key] or one end
		f(new)
		arrange_here({ sort = nil, filter = nil, layout = new })
		lay_out()
		measure_if_needed(true)
		noted:wrote("page")
		noted:wrote("all")
	end
	--: is_function(change_layout, { Function({ Map(String, String) }, {}) }, {})
	local function layout_do(id)
		--: is(id, String)
		local as, part = id:match("^layout_(.*)$"), id:match("^show_(.*)$")
		if id == "layout_for_all" then
			if arrange_all then arrange_all("layout") end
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
		local how = is_squares() and "Squares" or wides and "List" or "Tiles"
		return how
	end, is_kept = function()
		noted:read("all")
		local is_needed, by_sort = needs_measured()
		return measured ~= nil and is_needed and not by_sort and measured.is_running()
	end, clear = function() if measured then measured.stop() end end, groups = function()
		noted:read("page")
		local is_on, choices = {}, {} --: is(is_on, Set(String)); is(choices, List(choosers.Choice))
		for _, one in ipairs(parts) do is_on[one.id] = true end
		for i, one in ipairs(arranging.offered(kind, has.supply)) do choices[i] = { id = "show_" .. one.id, label = one.label, is_on = is_on[one.id] == true } end
		local beside = {} --: is(beside, List(choosers.Choice))
		if around.has_side_preview then beside[1] = { id = "side_preview", label = around.label("side_preview"), is_on = layout ~= nil and layout.preview == "true" } end
		local views = { { id = "layout_list", label = "List", is_on = wides ~= nil }, { id = "layout_tiles", label = "Tiles", is_on = not wides and not is_squares() } } --: is(views, List(choosers.Choice))
		if measured and kind.squares_by then views[3] = { id = "layout_squares", label = "Squares", is_on = is_squares() } end
		for _, one in ipairs(views) do one.sign, one.hint = around.sign(one.id), around.key(one.id) end
		if is_squares() then choices = {} end
		return { { label = "View", is = "one", is_segmented = true, choices = views },
			{ label = wides and "Columns" or "Below the name", is = "any", choices = choices }, { label = "", is = "any", choices = beside }, { label = "", is = "do", choices = arrange_all and { { id = "layout_for_all", label = around.label("layout_for_all"), is_on = false } } or {} } }
	end, pick = layout_do } --: is(laying, choosers.Chooser)
	local SAYS = { sort_ascending = { "direction", "ascending" }, sort_descending = { "direction", "descending" }, names_natural = { "names", "natural" }, names_plain = { "names", "plain" },
		folders_first = { "folders", "first" }, folders_mixed = { "folders", "mixed" } } --: is(SAYS, Map(String, List(String)))
	local function sort_do(id)
		--: is(id, String)
		local by, says = id:match("^sort_by_(.*)$"), SAYS[id]
		if by then order_by(by)
		elseif says then sort_by(function(new) new[says[1] or ""] = says[2] end)
		elseif id == "sort_for_all" and arrange_all then arrange_all("sort") end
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
		local how = around.label("sort_by_" .. said("by")) .. (said("direction") == "descending" and " ↓" or " ↑")
		return how
	end, is_kept = function()
		noted:read("all")
		return to_read > 0 or measured ~= nil and MEASURED[said("by")] == true and measured.is_running()
	end, clear = function()
		if to_read > 0 then stop_reading() end
		if measured then measured.stop() end
	end, groups = function()
		noted:read("all")
		local by = {} --: is(by, List(choosers.Choice))
		for i, id in ipairs(arranging.orders(kind, has.supply)) do by[i] = { id = "sort_by_" .. id, label = around.label("sort_by_" .. id), is_on = said("by") == id } end
		local out = { { label = "", is = "one", choices = by }, { label = "", is = "one", choices = choices_of({ "sort_ascending", "sort_descending" }) },
			{ label = "", is = "one", choices = choices_of({ "names_natural", "names_plain" }) } } --: is(out, List(choosers.Group))
		if kind.has_folders then out[#out + 1] = { label = "", is = "one", choices = choices_of({ "folders_mixed", "folders_first" }) } end
		if arrange_all then out[#out + 1] = { label = "", is = "do", choices = choices_of({ "sort_for_all" }) } end
		return out
	end, pick = sort_do } --: is(sorting, choosers.Chooser)
	local function toggled(all, id)
		--: is(all, String); is(id, String)
		local out, was_there = {}, false --: is(out, List(String))
		for one in all:gmatch("%S+") do if one == id then was_there = true else out[#out + 1] = one end end
		if not was_there then out[#out + 1] = id end
		return #out > 0 and table.concat(out, " ") or nil
	end
	--: is_function(toggled, { String, String }, { Optional(String) })
	local function is_usual() return is_same(filter, said_now().filter) end
	--: is_function(is_usual, {}, { Boolean })
	local filtering = { id = "filter", label = around.label("filter"), field = words, says = function()
		noted:read("all")
		if not next(filter) then return nil end
		local says = order.count() .. " of " .. order.total() .. " · " .. arranging.says(kind, filter)
		-- The sort control counts if the files are read for it too.
		local by_read = false
		for _, one in ipairs(kind.parts) do by_read = by_read or one.id == said("by") and one.of ~= nil end
		if to_read == 0 and not_read > 0 then return says .. " · " .. (not_read == 1 and "1 file not read" or json.number(not_read) .. " files not read") end
		if to_read == 0 or by_read then return says end
		return says .. " · read " .. json.number(to_read - left_to_read) .. " of " .. json.number(to_read) .. " files"
	end, is_kept = function()
		noted:read("all")
		return next(filter) ~= nil
	end, clear = function()
		-- What was only read for the filter isn't needed any more.
		local by_read = false
		for _, one in ipairs(kind.parts) do by_read = by_read or one.id == said("by") and one.of ~= nil end
		if to_read > 0 and not by_read then stop_reading() end
		filter_by({})
	end, fills = function()
		words:shown()
		local suggest, _, caret = has.supply.suggest, words:selection()
		offered = suggest and suggest(words:text(), caret) or {}
		local out = {} --: is(out, List(choosers.Choice))
		for i, one in ipairs(offered) do out[i] = { id = tostring(i), label = one.label, note = one.note, is_on = false } end
		return out
	end, fill = function(id)
		for i, one in ipairs(offered) do if tostring(i) == id and words:replace(one.from_byte, one.to_byte, one.text) then words:ask() end end
	end, groups = function()
		noted:read("all")
		local out = {} --: is(out, List(choosers.Group))
		for _, group in ipairs(kind.groups) do
			local choices, inside, there = {}, group.of, has.supply.there --: is(choices, List(choosers.Choice))
			if inside then
				if not filter[group.id] and not (there and there(inside)) then continue end
				-- Counted once every such file is read: a count of those read so far would look like the folder's.
				local reading = has.supply.reading
				local counts = (not reading or reading.left(inside) == 0) and arranging.counts(group, has.supply) or nil
				for i, one in ipairs(group.choices) do choices[i] = { id = group.id .. " " .. one.id, label = one.label, note = counts and tostring(counts[one.id] or 0) or nil, is_on = filter[group.id] == one.id } end
			elseif group.is == "text" then
				local counts, wanted = {}, {} --: is(counts, Map(String, Number)); is(wanted, Set(String))
				for _, key in ipairs(has.supply.keys()) do
					local text = has.supply.said(key, group.name)
					if text then counts[text] = (counts[text] or 0) + 1 end
				end
				for id in (filter[group.id] or ""):gmatch("%S+") do wanted[id] = true end
				for _, one in ipairs(group.choices) do
					local count, is_on = counts[one.id] or 0, wanted[one.id] == true
					if count > 0 or is_on then choices[#choices + 1] = { id = group.id .. " " .. one.id, label = one.label, note = tostring(count), is_on = is_on } end
				end
			elseif group.is == "time" and not around.clock then continue
			else for i, one in ipairs(group.choices) do choices[i] = { id = group.id .. " " .. one.id, label = one.label, is_on = filter[group.id] == one.id } end end
			out[#out + 1] = { label = group.label, is = "any", choices = choices }
		end
		if arrange_all and not is_usual() then out[#out + 1] = { label = "", is = "do", choices = choices_of({ "filter_always" }) } end
		return out
	end, pick = function(id)
		local what, one = id:match("^(%S+) (.*)$")
		local group = nil --: is(group, Optional(arranging.Group))
		for _, each in ipairs(kind.groups) do if each.id == what then group = each end end
		if not group or not one then return around.run(id, { around.thing }) end
		local new = copy_of(filter)
		if group.is == "text" then new[group.id] = toggled(new[group.id] or "", one)
		else new[group.id] = new[group.id] ~= one and one or nil end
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
		local reading = has.supply.reading
		if reading then
			add("read_all", function() read_to_sort(true) end)
			add("stop_reading", stop_reading)
		end
		if measured and measured.is_running() then add("stop_measuring", measured.stop) end
		if arrange_here then
			add("sort_by_name", function() order_by("name") end)
			for _, one in ipairs(kind.parts) do local id = one.id; add("sort_by_" .. id, function() order_by(id) end) end
			for _, id in ipairs({ "sort_ascending", "sort_descending", "names_natural", "names_plain", "folders_mixed", "folders_first", "sort_for_all" }) do
				local says = SAYS[id]
				if says and says[1] == "folders" and not kind.has_folders or id == "sort_for_all" and not arrange_all then continue end
				if not says or said(says[1] or "") ~= says[2] then add(id, function() sort_do(id) end) end
			end
			add(wides and "layout_tiles" or "layout_list", function() layout_do(wides and "layout_tiles" or "layout_list") end)
			local now_squares = is_squares() and squares_now() or nil
			if now_squares then
				add("layout_tiles", function() layout_do("layout_tiles") end)
				add("go_into", function() now_squares.go_into() end)
				add("go_out", function() now_squares.go_out() end)
			elseif measured and kind.squares_by then add("layout_squares", function() layout_do("layout_squares") end) end
			for _, one in ipairs(kind.parts) do add("show_" .. one.id, function() layout_do("show_" .. one.id) end) end
			if around.has_side_preview then add("side_preview", function() layout_do("side_preview") end) end
			if arrange_all then add("layout_for_all", function() layout_do("layout_for_all") end) end
			if arrange_all and not is_usual() then
				add("filter_always", function()
					local own = copy_of(filter)
					arrange_here({ sort = nil, filter = own, layout = nil })
					noted:wrote("all")
					around.say("“" .. around.thing.name .. "” now opens " .. (next(own) and "with this filter" or "without a filter"))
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
	local function picture_of(name)
		--: is(name, String)
		local small = small_of(name)
		return small and small.picture or o.blank
	end
	--: is_function(picture_of, { String }, { Optional(paints.Image) })
	local function document_of(name)
		--: is(name, String)
		local small = small_of(name)
		local cells = small and cells_of(name, small)
		if cells then return cells end
		local known = drawn[name]
		if not known then error("there is no table " .. name, 0) end
		return known.shown
	end
	--: is_function(document_of, { String }, { shown.Shown })
	-- Beside the list: what is said of the chosen things while they're several (way.Several). BESIDE: the size of their tiles, in sizes of the list's own at 100%.
	local BESIDE = 0.5
	local function beside_rule(name)
		--: is(name, String)
		return around.seen(kind.id, around.thing).folder(BESIDE, nil, true)[name] or NONE
	end
	--: is_function(beside_rule, { String }, { looks.Rule })
	local function beside_row(key, is_unseen)
		--: is(key, String); is(is_unseen, Boolean)
		noted:read("entry " .. key)
		local small = nil --: is(small, Optional(way.Small))
		if not is_unseen then small = small_of(key) end
		return { seen_of(key, small, beside_rule, BESIDE) }
	end
	--: is_function(beside_row, { String, Boolean }, { List(things.Cell) })
	-- The chosen keys that the tiles beside the list were last made for, and their source: another one for other keys, as a source says by what it reads when it's different.
	local beside_keys, beside_source = {}, nil --: is(beside_keys, List(String)); is(beside_source, Optional(controls.Source))
	local function several()
		noted:read("page")
		noted:read("all")
		noted:read("taken")
		if searching or is_squares() then return nil end
		local keys = made:chosen()
		if #keys < 2 then return nil end
		local is_same, tiled = #keys == #beside_keys, beside_source
		if is_same then for i, key in ipairs(keys) do is_same = is_same and beside_keys[i] == key end end
		if not is_same or not tiled then
			local index = {} --: is(index, Map(String, Number))
			for i, key in ipairs(keys) do index[key] = i end
			local new = { count = function() return #keys end, key_at = function(i) return keys[i] end, index_of = function(key)
				local i = index[key]
				return i or #keys + 1, i ~= nil
			end, name = function(key) return has.supply.name(key) end } --: is(new, controls.Source)
			beside_keys, beside_source, tiled = keys, new, new
		end
		local supply, source = has.supply, tiled
		local own = { count = #keys, look = around.seen(kind.id, around.thing).folder(BESIDE, nil, true), pictures = picture_of, documents = document_of, tiles = function()
			return { kind = "table", key = "chosen", look = beside_rule("table"), row_look = beside_rule("row"), name = "Selected items", columns = { { name = "Preview" } }, shows = "tiles", source = source, row = beside_row }
		end, summed = function() return arranging.summed(kind, supply, keys, around.written) end, read = function(unread)
			local want = supply.want
			if not want then return end
			for _, key in ipairs(unread) do
				for _, part in ipairs(kind.parts) do if part.of then want(key, part.id) end end
			end
		end } --: is(own, way.Several)
		return own
	end
	--: is_function(several, {}, { Optional(way.Several) })
	local is_due = false
	local view = { page = function()
		noted:read("page")
		local in_search = searching
		if in_search then return in_search.page(around.seen(kind.id, around.thing).search(scale)) end
		noted:read("all")
		lay_out()
		measure_if_needed(false)
		-- The settings were changed elsewhere, such as for all lists of this kind.
		if not is_first and not is_due and not is_same(sort, said_now().sort) then
			is_due = true
			kept:timers():after(0, function()
				is_due = false
				arrange(true)
			end)
		end
		local now_squares, areas = is_squares() and squares_now() or nil, measured
		if now_squares and areas then
			local main = { kind = "text", key = "nothing", look = rule("nothing"), text = trouble or areas.says() or areas.notes() or "", live = "status" } --: is(main, things.Thing)
			if not trouble and areas.area("") then main = now_squares.thing() end
			return { title = around.thing.name, look = sheet(), top = {}, main = main }
		end
		if squared then squared.leave() end
		local columns = { { name = "Preview" }, { name = "Name" } } --: is(columns, List(things.Column))
		if wides then for _, one in ipairs(parts) do columns[#columns + 1] = { name = one.label } end elseif #parts > 0 then columns[3] = { name = "Properties" } end
		local main = { kind = "table", key = "all", look = rule("table"), row_look = rule("row"), states = over == "" and OVER or nil, name = around.thing.name, columns = columns, shows = wides and "list" or "tiles",
			source = source, row = wides and list_row or row, row_states = states_of, list = made, can_drag = true } --: is(main, things.Thing)
		if order.count() == 0 then main = { kind = "text", key = "nothing", look = rule("nothing"), text = trouble or order.total() > 0 and "No items match the filter" or around.empty_text or "Empty folder", live = "status" } end
		return { title = around.thing.name, look = sheet(), top = wides and order.count() > 0 and { head() } or {}, main = main }
	end, keep_still = function(now)
		if now == is_still then return end
		is_still = now
		if squared then squared.keep_still(now) end
		if now then
			for key in pairs(shown_now) do if is_there(key) then names_still[key] = has.supply.name(key) end end
			return
		end
		local keys, is_all = {}, all_changed_still --: is(keys, List(String))
		for key in pairs(changed_still) do keys[#keys + 1] = key end
		changed_still, all_changed_still, names_still = {}, false, {}
		if is_closed then return end
		if is_all then took(nil) elseif #keys > 0 then took(keys) end
	end, notes = function()
		noted:read("page")
		noted:read("all")
		-- How far reading and measuring are is said here and not in the controls that started them: a control keeps its width while the window loads, so that what is
		-- right of it stays where it's clicked.
		if to_read > 0 then return "Read " .. json.number(to_read - left_to_read) .. " of " .. json.number(to_read) .. " files", true end
		if not measured or searching or not needs_measured() then return nil, false end
		local going = measured.says()
		if going then return going, true end
		return measured.notes(), false
	end, find_in_files = find_text, size = function() return WIDE, HIGH end, close = function(done)
		is_closed = true
		if measured then measured.stop() end
		local now = searching
		if now then now.close() end
		done()
	end, cancel = end_search, out = function()
		local own = {} --: is(own, Map(String, Json))
		for key, one in pairs(filter) do own[key] = one end
		local fields = { scale = scale, filter = { is = "object", fields = own } } --: is(fields, Map(String, Json))
		if squared then fields.squares_root = squared.root() end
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
		end, pictures = picture_of, documents = document_of, zoom = function(by)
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
			feed.ask()
		end, reload = function(done)
			local now = searching
			if now then now.again() end
			local all = {} --: is(all, List(Thing))
			-- Those that are shown; previews of others are made when they're shown.
			for name in pairs(shown_now) do
				local one = thing_at(name)
				if one then all[#all + 1] = one end
			end
			shown_now = {}
			around.small_again(all)
			feed.reload(done)
		end, is_paper = true, takes = function()
			noted:read("page")
			noted:read("all")
			-- An empty folder takes the pointer everywhere, otherwise the window could not be dragged.
			if searching or order.count() == 0 or is_squares() or around.seen(kind.id, around.thing).window > 0 then return nil end
			return { is_part = function(path)
				local outer, last = path:match("^(.*)/([^/]+)$")
				if not outer or not last then return false end
				-- The box of each item including its name, and the scroll bar.
				return last == "bar" or is_there(percent.decoded(last)) and not is_there(percent.decoded(outer:match("[^/]*$") or ""))
			end }
		end,
		side_preview = around.has_side_preview and { wide = function()
			noted:read("page")
			local wide = layout and layout.preview == "true" and json.read(layout.preview_wide or kind.layout.preview_wide or "") or nil
			return type(wide) == "number" and wide or nil
		end, set_wide = function(wide) change_layout(function(new) new.preview_wide = tostring(wide) end) end, several = several } or nil,
		things = { chosen = function() return searching and {} or chosen() end, has = function(one) return choice:has(key_of(one)) end, choose = function(one) choice:only({ key_of(one) }) end, came = function(names, told)
			-- It can take two listings until all of them are included.
			brought, chosen_then, waits, brought_told = names, choice_now(), 2, told
			choose_brought()
		end, held = function(now)
			if now == held then return end
			held = now
			hold()
			stays_due = false
			noted:wrote("all")
			if held_key then noted:wrote("entry " .. held_key) end
		end, renamed = function(from, to) if choice:has(from) then choice:only({ to }) end end, over = function(paths)
			local now = nil --: is(now, Optional(String))
			if searching then paths = nil end
			if paths then
				now = ""
				for _, path in ipairs(paths) do
					for part in path:gmatch("[^/]+") do
						local name = percent.decoded(part)
						if is_there(name) and has.supply.is_folder(name) then now = name end
					end
				end
			end
			if now == over then return end
			over = now
			noted:wrote("page")
		end, hover = function(paths)
			local now = layout
			-- Tiles show their previews themselves.
			if searching or held or over or not wides or now and (now.hover == "false" or now.preview == "true" and around.has_side_preview) then return nil end
			for _, path in ipairs(paths) do
				for part in path:gmatch("[^/]+") do
					local key = percent.decoded(part)
					if thing_at(key) then
						local small = small_of(key)
						if not small or not small.text and not small.picture then return nil end
						return { key = key, small = small }
					end
				end
			end
			return nil
		end, at = function(paths)
			if searching then return nil end
			local now_squares = is_squares() and squared or nil
			if now_squares then
				-- A square is the last part of its path, and can be in a thing that isn't in the list.
				for _, path in ipairs(paths) do
					local key = now_squares.key_of(percent.decoded(path:match("[^/]*$") or ""))
					local one = key ~= "" and thing_at(key) or nil
					if one then return one end
					find_deep(key, nil)
				end
				return nil
			end
			for _, path in ipairs(paths) do
				for part in path:gmatch("[^/]+") do
					local one = thing_at(percent.decoded(part))
					if one then return one end
				end
			end
			return nil
		end } } --: is(view, way.View)

	local is_begun = false
	local function begin()
		if is_begun then return end
		is_begun = true
		if was_searching then find_in_files() end
	end
	local own = { view = view, came = function(new, why)
		has, trouble = new, why
		took(nil)
		begin()
	end, changed = took, is_closed = function() return is_closed end, order = { count = order.count, key_at = order.key_at, index_of = function(key) return (order.index_of(key)) end },
		how = function() return copy_of(sort), copy_of(filter) end, redraw = function(key) noted:wrote("entry " .. key) end } --: is(own, Shown)
	return own
end
--: is_function(M.new, { Options, way.Around, Feed }, { Shown })

return M
