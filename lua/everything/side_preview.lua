-- The preview beside what a folder's window shows: what is chosen there, shown by its own Way (everything.nested). Hidden, it does nothing.
--
--   It's an everything.presentation's preview_beside.
--   One chosen thing fills it. Up to MOST of them are each shown like that, side by side or below each other, whichever keeps them nearer to square; of more, the view's tiles are shown
--   instead (way.Several). Below either: how many they are, what the view says of them together, and the actions that the menu has for them, as buttons.
local changes = require("things.changes")
local elements = require("ui.elements")
local json = require("web.json")
local keeping = require("ui.kept")
local many = require("everything.many")
local nested = require("everything.nested")
local arranging = require("everything.arranging")
local things = require("ui.things")
local way = require("everything.way")
local presentations = require("everything.presentation")
local shown = require("ui.shown")
local thing = require("everything.thing")
local timers = require("ui.timer")
local controls = require("ui.control")

--: local Thing = thing.Thing

-- What is chosen has to stay so for this long until it's opened (ms), so that moving through a folder with the arrow keys opens nothing on the way.
local SETTLED_MS = 120
-- Logical pixels. EDGE: how wide what is dragged between the two is.
local LEAST, EDGE = 80, 7
-- The name, in what a window remembers (presentation.REMEMBERED), of what it grew by for a preview.
local GREW = "preview_grew"
-- So many chosen things are each shown by their Way; more are shown as tiles.
local MOST = 4
-- Of several things: how much of the height what is said below their previews may take.
local MOST_BELOW = 0.5
-- One that is shown: at: its address. why: why it couldn't be opened, as a fragment.
--: Current = {
--:   at = String,
--:   one = nested.Nested,
--:   why = Optional(String),
--: }
-- What is said of several chosen things, as it was when they had last stayed the same for SETTLED_MS.
--: Facts = {
--:   count = Number,
--:   summed = arranging.Summed,
--:   actions = List(presentations.Offer),
--: }

local function line(list, w, h, args, status) list:fill(status.hovered and w / 2 - 1.5 or w / 2 - 0.5, 0, status.hovered and 3 or 1, h, args[1] or 0) end
--: is(line, elements.Draw)

local FULL = { widths = function() return 0, 0 end, place = function(children, room)
	for i = 1, children.count do
		children.at(i):measure(room.w, room.h)
		children.at(i):put(0, 0)
	end
	return room.w, room.h or 0
end } --: is(FULL, elements.Arrange)
-- The last child is at the lower edge: as high as it needs if is_tight is false, and MOST_BELOW of the height if it's true or if it needs more, which too_high() is then told.
-- The others share the rest in a grid of cells that are as near to square as it goes.
local function split(is_tight, too_high)
	--: is(is_tight, Boolean); is(too_high, Function({}, {}))
	local own = { widths = function() return 0, 0 end, place = function(children, room)
		local w, h, count = room.w, room.h or 0, children.count - 1
		local below, most = children.at(children.count), math.floor((room.h or 0) * MOST_BELOW)
		local low = most
		if not is_tight then
			local _, needed = below:measure(w, nil)
			if needed > most then too_high() else low = needed end
		end
		below:measure(w, low)
		below:put(0, h - low)
		local high = math.max(0, h - low)
		local columns = math.max(1, math.min(count, math.floor(math.sqrt(count * w / math.max(high, 1)) + 0.5)))
		local lines = math.ceil(count / columns)
		local cell_w, cell_h = math.floor(w / columns), math.floor(high / lines)
		for i = 1, count do
			local column = (i - 1) % columns
			children.at(i):measure(cell_w, cell_h)
			children.at(i):put((room.rtl and columns - 1 - column or column) * cell_w, math.floor((i - 1) / columns) * cell_h)
		end
		return w, h
	end } --: is(own, elements.Arrange)
	return own
end
--: is_function(split, { Boolean, Function({}, {}) }, { elements.Arrange })
local EMPTY = { kind = "group", arrange = FULL, children = {} } --: is(EMPTY, elements.Element)

return function(o)
	--: is(o, presentations.Beside)
	local options, side, noted = o.options, o.side, changes.new()
	local all_timers = options.kept:timers()
	local dragged = nil --: is(dragged, Optional(Number))
	-- currents: those that are shown, in the order of what is chosen. currents_at: their addresses, each followed by a line break.
	local currents, currents_at = {}, "" --: is(currents, List(Current))
	-- wanted: what is chosen now, and is shown soon.
	local wanted, wanted_at, waiting = {}, "", nil --: is(wanted, List(Thing)); is(waiting, Optional(timers.Timer))
	-- Whether what is said below several previews needs more room than it gets, so that it scrolls. Until the chosen things are others.
	local is_tight = false
	local says = "" --: is(says, String)
	local function tell(text)
		--: is(text, String)
		if text == says then return end
		says = text
		noted:wrote("says")
	end
	local function follow()
		waiting = nil
		if wanted_at == currents_at then return end
		-- What stays chosen stays open.
		local before, all = {}, {} --: is(before, Map(String, Current)); is(all, List(Current))
		for _, each in ipairs(currents) do before[each.at] = each end
		local new = {} --: is(new, List({ thing = Thing, own = Current }))
		for _, one in ipairs(wanted) do
			local there = before[one.at]
			if there then
				before[one.at], all[#all + 1] = nil, there
			else
				local own = { at = one.at, one = nested.new({ person = o.person, is_quiet = true, window = o.window, close = o.close }), why = nil } --: is(own, Current)
				new[#new + 1], all[#all + 1] = { thing = one, own = own }, own
			end
		end
		currents, currents_at = all, wanted_at
		for _, gone in pairs(before) do gone.one.close(false) end
		noted:wrote("current")
		for _, each in ipairs(new) do
			local own = each.own
			o.open(each.thing, own.one.presentation, function(is_open, why)
				if is_open then return end
				own.why = why
				noted:wrote("current")
			end)
		end
	end
	local function want(all)
		--: is(all, List(Thing))
		local ats = {} --: is(ats, List(String))
		for i, one in ipairs(all) do ats[i] = one.at .. "\n" end
		local at = table.concat(ats)
		wanted = all
		if at == wanted_at then return end
		wanted_at = at
		if is_tight then
			is_tight = false
			noted:wrote("tight")
		end
		if waiting then all_timers:stop(waiting) end
		waiting = all_timers:after(SETTLED_MS, follow)
	end
	--: is_function(want, { List(Thing) }, {})
	-- What is said of several: made again SETTLED_MS after anything of it was different, as moving through a folder with Shift and the arrow keys changes it at each step.
	local facts, facts_due = nil, nil --: is(facts, Optional(Facts)); is(facts_due, Optional(timers.Timer))
	-- The one that the page was last made of, for the pictures of its tiles.
	local several_shown = nil --: is(several_shown, Optional(way.Several))
	local function gather()
		facts_due = nil
		local ask = side.wide() and side.several
		local several = ask and ask()
		facts = several and { count = several.count, summed = several.summed(), actions = o.actions() } or nil
		noted:wrote("facts")
	end
	local function gather_soon()
		if facts_due then all_timers:stop(facts_due) end
		facts_due = all_timers:after(SETTLED_MS, gather)
	end

	-- The window grows by the width of the preview, and gives that back afterwards if nobody has changed its size.
	-- What it grew by is the window's (GREW in options.remembered: w: how wide it was then; by: of that, what it grew by; false: nothing), not this folder's: the next folder
	-- that is shown in the window has it too, so that a preview there takes that room instead of more, and hiding one gives it back.
	local was_shown = side.wide() ~= nil
	local function grown()
		local kept = options.remembered[GREW]
		if type(kept) == "table" and kept.is == "object" then
			local w, by = kept.fields.w, kept.fields.by
			if type(w) == "number" and type(by) == "number" then return { w = w, by = by } end
		else end
		return nil
	end
	--: is_function(grown, {}, { Optional({ w = Number, by = Number }) })
	local function resize(by)
		--: is(by, Number)
		local window = o.window()
		if not window then return end
		local before_w, before_h = window.size()
		local last = grown()
		local has_room = last ~= nil and math.abs(last.w - before_w) <= 1
		if by > 0 and has_room then return end
		if last then options.remember(GREW, false) end
		if by < 0 then
			if not last or not has_room then return end
			by = -last.by
		end
		window.reshape(function(room)
			local w = by < 0 and before_w + by or math.max(before_w, math.min(before_w + by, room.w))
			if w == before_w then return nil end
			if by > 0 then options.remember(GREW, { is = "object", fields = { w = w, by = w - before_w } }) end
			return { x = by > 0 and math.min(0, math.max(room.x, room.x + room.w - w)) or 0, y = 0, w = w, h = before_h }
		end, function() end)
	end

	-- is_whole: everything is always seen, and it's as high as that takes; else it scrolls in the room it gets.
	local function page(is_whole)
		--: is(is_whole, Boolean)
		noted:read("says")
		noted:read("facts")
		local ask = side.wide() and side.several
		local several = ask and ask() or nil
		if not is_whole then several_shown = several end
		if not several then return { title = "", look = options.seen().unknown, top = {}, main = { kind = "text", key = "says", text = says } } end
		local look, now = several.look, facts
		local children = {} --: is(children, List(things.Thing))
		local function whole()
			local all = { kind = "group", key = "several", look = look.several, children = children } --: is(all, things.Thing)
			return { title = "", look = look, top = is_whole and { all } or {}, main = is_whole and { kind = "text", key = "nothing", text = "" } or all }
		end
		--: is_function(whole, {}, { things.Page })
		if not is_whole and several.count > MOST then children[1] = several.tiles() end
		local said = { { kind = "text", key = "count", look = look.count, text = json.number(several.count) .. " items" } } --: is(said, List(things.Thing))
		-- Until it has stayed the same for a moment, only how many they are is said.
		if not now or now.count ~= several.count then
			children[#children + 1] = { kind = "group", key = "facts", look = look.facts, children = said }
			return whole()
		end
		local summed = now.summed
		if summed.kinds ~= "" then said[#said + 1] = { kind = "text", key = "kinds", look = look.kinds, text = summed.kinds } end
		for i, line in ipairs(summed.lines) do
			said[#said + 1] = { kind = "group", key = "fact " .. i, look = look.fact, children = { { kind = "text", key = "label", look = look.fact_label, text = line.label }, { kind = "text", key = "text", look = look.fact_text, text = line.text } } }
		end
		children[#children + 1] = { kind = "group", key = "facts", look = look.facts, children = said }
		local unread = summed.unread
		if #unread > 0 then
			children[#children + 1] = { kind = "group", key = "unread", look = look.unread, children = { { kind = "text", key = "count", look = look.fact_label, text = #unread == 1 and "1 file not read" or json.number(#unread) .. " files not read" },
				{ kind = "button", key = "read", look = look.action, text = "Read all", press = function() several.read(unread) end } } }
		end
		local buttons = {} --: is(buttons, List(things.Thing))
		for i, one in ipairs(now.actions) do
			local id = one.id
			buttons[i] = { kind = "button", key = "do " .. id, look = look.action, states = one.is_destructive and { "destructive" } or nil, text = one.label, press = function() o.run(id) end }
		end
		if #buttons > 0 then children[#children + 1] = { kind = "group", key = "actions", look = look.actions, label = "Actions", children = buttons } end
		return whole()
	end
	--: is_function(page, { Boolean }, { things.Page })
	-- Below several previews, where all of it has room. Another one than what scrolls, as that is never asked how high it would be.
	local ground_whole = shown.new({ person = o.person, kept = keeping.new(nil), page = function() return page(true) end })
	local NEEDED = split(false, function()
		all_timers:after(0, function()
			if is_tight then return end
			is_tight = true
			noted:wrote("tight")
		end)
	end)
	local TIGHT = split(true, function() end)
	local ground = shown.new({ person = o.person, kept = keeping.new(nil), page = function() return page(false) end, pictures = function(name)
		local several = several_shown
		return several and several.pictures(name)
	end, documents = function(name)
		local several = several_shown
		if not several then error("there is no document " .. name, 0) end
		return several.documents(name)
	end })
	local function pane()
		noted:read("current")
		noted:read("tight")
		local chosen = o.things.chosen()
		-- Asked also for what it reads: this is described again when something of the chosen things is different.
		local several = side.several and side.several() or nil
		local count = several and several.count or many.count(chosen)
		want(count <= MOST and chosen or {})
		if count ~= 1 then tell(count == 0 and "Select an item to preview it" or json.number(count) .. " items") end
		if count > 1 or facts then gather_soon() end
		local says_part = elements.part("says", ground)
		if #currents == 0 then return { kind = "group", arrange = FULL, clip = { border = 0, round = 0 }, children = { says_part } } end
		local children = {} --: is(children, List(elements.Element))
		for i, each in ipairs(currents) do
			local inside = each.one.element()
			if #currents == 1 then
				if each.why then tell(each.why) elseif count == 1 then tell("") end
				return { kind = "group", arrange = FULL, clip = { border = 0, round = 0 }, children = { inside or says_part } }
			end
			children[i] = { kind = "group", arrange = FULL, clip = { border = 0, round = 0 }, children = { inside or EMPTY } }
		end
		children[#children + 1] = is_tight and says_part or elements.part("says_whole", ground_whole)
		return { kind = "group", arrange = is_tight and TIGHT or NEEDED, children = children }
	end
	--: is_function(pane, { String }, { elements.Element })
	local function width_in(w)
		--: is(w, Number)
		return math.floor(math.max(math.min(LEAST, w / 2), math.min(dragged or side.wide() or 0, w - EDGE - math.min(LEAST, w / 2))))
	end
	--: is_function(width_in, { Number }, { Number })
	local arrange = { widths = function() return 0, 0 end, place = function(children, room)
		local w, h, wide = room.w, room.h or 0, 0
		local content, edge, preview = children.at(1), children.count > 1 and children.at(2) or nil, children.count > 2 and children.at(3) or nil
		if edge and preview then
			wide = width_in(w)
			preview:measure(wide, h)
			preview:put(room.rtl and 0 or w - wide, 0)
			edge:measure(EDGE, h)
			edge:put(room.rtl and wide or w - wide - EDGE, 0)
			wide = wide + EDGE
		end
		content:measure(w - wide, h)
		content:put(room.rtl and wide or 0, 0)
		return w, h
	end } --: is(arrange, elements.Arrange)
	-- Another one for another width, as only that has it arranged again.
	local function arrange_now()
		return { widths = arrange.widths, place = arrange.place }
	end
	--: is_function(arrange_now, {}, { elements.Arrange })
	local held_x = 0
	-- Its own box moves along while it's dragged, so the pointer is where that is now, and as far from its left edge as it was pressed.
	local function drag(d)
		--: is(d, controls.Drag)
		local window = o.window()
		if not window then return end
		if d.start then held_x = d.x end
		local box = window.box(function(path) return path:match("[^/]*$") == "side_preview_edge" end)
		if not box then return end
		local w, x = (window.size()), box.x + d.x - held_x
		local wide = math.floor(math.max(LEAST, math.min(w - EDGE - LEAST, o.person.rtl and x or w - x - EDGE)) + 0.5)
		if d.ends then
			dragged = nil
			if not d.start then side.set_wide(wide) end
		else dragged = wide end
		noted:wrote("wide")
	end
	--: is_function(drag, { controls.Drag }, {})
	local function around(root)
		--: is(root, Function({ String }, { elements.Element }))
		local content = elements.part("content", root)
		content.key = nil
		return function()
			noted:read("wide")
			local wide = side.wide()
			if (wide ~= nil) ~= was_shown then
				was_shown = wide ~= nil
				all_timers:after(0, function() resize(wide or -1) end)
			end
			local children = { content } --: is(children, List(elements.Element))
			if wide then
				children[2] = { kind = "group", key = "side_preview_edge", arrange = FULL, is = { role = "separator", name = "Width of the preview", cursor = "col_resize", stays = true, drag = drag }, children = { { kind = "drawing", w = 0, h = 0, draw = line, args = { options.seen().colors.line } } } }
				children[3] = elements.part("side_preview", pane)
			elseif #currents > 0 or wanted_at ~= "" then
				wanted, wanted_at = {}, ""
				if waiting then all_timers:stop(waiting) end
				waiting = all_timers:after(0, follow)
			end
			return { kind = "group", arrange = arrange_now(), children = children }
		end
	end
	--: is_function(around, { Function({ String }, { elements.Element }) }, { Function({ String }, { elements.Element }) })
	local out = nested.route(options, function()
		local all = {} --: is(all, List(nested.Nested))
		for i, each in ipairs(currents) do all[i] = each.one end
		return all
	end)
	out.around = { root = around, is_part = function(path)
		local last = path:match("[^/]*$")
		return last == "side_preview" or last == "side_preview_edge"
	end }
	return out
end
