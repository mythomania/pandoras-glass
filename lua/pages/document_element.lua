-- A document as a part of a UI that is drawn by ourselves (ui.elements), wherever that stands and as often as somebody wants; it scrolls by itself: scrolled piece by piece, so a long one costs no more than what is seen of it.
--
--   part.new(viewing, options) -> Part. options.name: what it's called. options.kept: ui.persistent_state's, for where it is scrolled to and for time. options.screen(): the screen's size and
--     density. options.ring: the color around a link that has the focus.
--   part:ask(): it wants the keyboard, as soon as it's there
--   part:element(key, grows) -> the element. grows: it is only as high as what is in it, if there is more room. What it takes: Tab goes to its links, Enter follows them; Ctrl+A and Ctrl+C; Shift with an arrow, Home or End changes what is selected; Escape unselects; dragging, a double and a triple press select;
--     Home and End go to its beginning and end. Everything else that scrolls comes with the view
--   part.bar: a scroll bar's (ui.bar). ui.window_renderer takes a Part as it is
--   options.reveal_piece(key, is_start): then it doesn't scroll by itself but is as high as all that is in it, whatever room there is, and this scrolls what is around it until that piece is seen; is_start: at the top
--   part:show(key): brings a piece into view, as little as that takes. part.searched: for ui.search, which ui.window_renderer opens with Ctrl+F
--   options.borrowed: pages.engine_element's, if a web engine may show it: then that is shown as soon as it's there, and Ctrl+F searches there
--   part:go(name) -> whether the document has that place: goes there
local arrange = require("ui.layout_functions")
local bars = require("ui.bar")
local borrowing = require("pages.engine_element")
local controls = require("ui.control")
local elements = require("ui.elements")
local kept = require("ui.persistent_state")
local lists = require("draw.list")
local placed = require("pages.layout_boxes")
local places = require("ui.scroll_position")
local searching = require("ui.search")
local timers = require("ui.timer")
local tree = require("pages.dom_tree")
local viewings = require("pages.document_view")

local M = {}

local huge, max, min = math.huge, math.max, math.min

-- How often it scrolls on while something is dragged beyond its edge (ms), and how much of that way at once.
local STEP_MS, STEP_PART = 30, 0.2
-- With more cells than this, a table is told as one text to who can't see it, as each cell is an element.
local MOST_CELLS = 400

--: Screen = { w = Number, h = Number, density = Number }
--: Options = { name = Function({}, { String }), ui_state = kept.Kept, scroll_position_key = String, screen = Function({}, { Screen }), ring = Number, reveal_piece = Optional(Function({ String, Boolean }, {})), borrowed = Optional(borrowing.Borrowed) }
--: Spot = { y = Number, h = Number }
-- Something in a piece that somebody who can't see it is told of, with where it is.
--: Arranged = { of = Optional(viewings.Piece), made = Map(String, elements.LayoutManager) }
--: Cell = { name = String, is_heading = Boolean, x = Number, y = Number, w = Number, h = Number }
--: Row = { cells = List(Cell), x = Number, y = Number, w = Number, h = Number }

local Part = {}
Part.__index = Part

local searched

function M.new(viewing, options)
	--: is(viewing, viewings.Viewing); is(options, Options)
	--: returns(Part)
	local spots, draws, arranges, fills = {}, {}, {}, {}
	--: is(spots, Map(String, Spot)); is(draws, Map(String, elements.Draw)); is(arranges, Map(String, Arranged)); is(fills, Map(String, elements.ScrollingLayout))
	local known = {}
	--: is(known, Map(String, elements.Element))
	local all = {} --: is(all, List(controls.ControlProperties))
	local self = setmetatable({ has_fixed_size = false, asks = false, controls = all, bar = options.borrowed and options.borrowed.bar or bars.new(), known = known, viewing = viewing, options = options, spots = spots, draws = draws, arranges = arranges, fills = fills, h = 0, start = nil, timer = nil, seeks = nil, origin = nil, looking = nil, searched = nil }, Part)
	--: is(self.has_fixed_size, Optional(Boolean)); is(self.start, Optional(viewings.Point)); is(self.timer, Optional(timers.Timer)); is(self.seeks, Optional(viewings.Point)); is(self.origin, Optional(viewings.Point)); is(self.looking, Optional(timers.Timer)); is(self.searched, Optional(searching.Searched))
	self.searched = searched(self)
	return self
end

local function nothing() end
--: is(nothing, elements.Draw)
local function canvas(list, w, h, args) list:fill(0, 0, w, h, args[1] or 0xFFFFFFFF) end
--: is(canvas, elements.Draw)

-- An element of the view that says where it was put.
local Noted = {}
Noted.__index = Noted
function Noted:measure_intrinsic_widths() return self.child:measure_intrinsic_widths() end
function Noted:get_min_and_empty_width() return self.child:get_min_and_empty_width() end
function Noted:content() return self.child:content() end
function Noted:measure(w, h)
	--: is(w, Number); is(h, Optional(Number))
	--: returns(Number, Number)
	local wide, high = self.child:measure(w, h)
	self.spot.h = high
	return wide, high
end
function Noted:set_position(x, y)
	--: is(x, Number); is(y, Number)
	--: returns()
	self.spot.y = y
	self.child:set_position(x, y)
end
local function noted(child, spot)
	--: is(child, elements.Child); is(spot, Spot)
	--: returns(Noted)
	return setmetatable({ child = child, spot = spot }, Noted)
end
--: extends(Noted, elements.Child)

local function move(self, key, index, offset)
	--: is(self, Part); is(key, Optional(String)); is(index, Number); is(offset, Number)
	--: returns()
	local place, at = self.options.ui_state:get_scroll_position(self.options.scroll_position_key), { key = key, index = index, offset = offset, x = nil }
	--: is(at, places.ScrollAnchor)
	place:set(at)
	place.changes:record_change("")
end

-- All of a piece, or without what is around it.
local function drawer(self, key, is_behind, is_body)
	--: is(self, Part); is(key, String); is(is_behind, Boolean); is(is_body, Boolean)
	--: returns(elements.Draw)
	local name = key .. (is_behind and "b" or "") .. (is_body and "c" or "")
	local made = self.draws[name]
	if not made then
		made = function(list)
			--: is(list, lists.DisplayList)
			self.viewing:draw(key, list, is_behind, is_body)
		end
		--: is(made, elements.Draw)
		self.draws[name] = made
	end
	return made
end

-- Selecting -----------------------------------------------------------------------------------------------------------------------

local function stop_timer(self)
	--: is(self, Part)
	--: returns()
	local timer = self.timer
	if timer then
		self.options.ui_state:timers():cancel_timer(timer)
		self.timer = nil
	end
end

-- The letter at a height of the view; x: from the piece's edge.
local function point_at(self, x, y)
	--: is(self, Part); is(x, Number); is(y, Number)
	--: returns(Optional(viewings.Point))
	local best, nearest, at = nil, huge, 0
	--: is(best, Optional(String))
	for key, spot in pairs(self.spots) do
		local far = max(spot.y - y, y - spot.y - spot.h, 0)
		if far < nearest and self.viewing:has_text(key) then best, nearest, at = key, far, y - spot.y end
	end
	return best and self.viewing:point(best, x, at)
end

local function scroll(self, by)
	--: is(self, Part); is(by, Number)
	--: returns()
	local place = self.options.ui_state:get_scroll_position(self.options.scroll_position_key)
	local at = place:get_scroll_anchor()
	at.offset = at.offset - by
	place:set(at)
	place.changes:record_change("")
end

local function drag(self, key, d)
	--: is(self, Part); is(key, String); is(d, controls.Drag)
	--: returns()
	stop_timer(self)
	if d.device == "touch" then return end
	local spot = self.spots[key]
	local x, y = d.x, (spot and spot.y or 0) + d.y
	if d.start then self.start = self.viewing:point(key, d.x, d.y) end
	local start = self.start
	if not start then return end
	local function extend()
		local to = point_at(self, x, y)
		if to then self.viewing:select(start, to) end
	end
	extend()
	if d.is_end then
		self.start = nil
		return
	end
	-- Beyond the edge it scrolls on, faster the farther away.
	local function go_on()
		local beyond = y < 0 and y or y > self.h and y - self.h or 0
		if beyond == 0 then return end
		scroll(self, beyond * STEP_PART)
		extend()
		self.timer = self.options.ui_state:timers():schedule_after(STEP_MS, go_on)
	end
	if y < 0 or y > self.h then self.timer = self.options.ui_state:timers():schedule_after(STEP_MS, go_on) end
end

local function follow(self, lead)
	--: is(self, Part); is(lead, viewings.Lead)
	--: returns()
	local key = self.viewing:press(lead)
	if key then self:start_at(key) end
end

local function press(self, key, p)
	--: is(self, Part); is(key, String); is(p, controls.PressEvent)
	local viewing = self.viewing
	local lead = viewing:link_at(key, p.x, p.y)
	if lead and p.count == 1 and not p.shift then return follow(self, lead) end
	local at = viewing:point(key, p.x, p.y)
	if not at then return viewing:unselect() end
	if p.count == 2 then viewing:select_word(at) elseif p.count > 2 then viewing:select_block(at)
	elseif p.shift and viewing.from then viewing:select(viewing.from, at) else viewing:select(at, at) end
end

-- One letter or line further, from where the selection ends.
local function extend(self, how)
	--: is(self, Part); is(how, String)
	--: returns(Boolean)
	local viewing = self.viewing
	local from, to = viewing.from, viewing.to
	if not from or not to then return false end
	local next_to = viewing:beside(to, how)
	if next_to then
		viewing:select(from, next_to)
		local key = viewing:key_with(next_to.text)
		if key then self:show(key) end
	end
	return true
end

local function set_asks(self, so)
	--: is(self, Part); is(so, Boolean)
	--: returns()
	self.asks = so
	for _, one in ipairs(self.controls) do one.is_focus_requested = so end
end
function Part:ask() set_asks(self, true) end
function Part:let_go() set_asks(self, false) end

function Part:start_at(key)
	--: is(key, String)
	--: returns()
	local reveal = self.options.reveal_piece
	if reveal then return reveal(key, true) end
	local index = self.viewing:index_of(key)
	move(self, key, index, 0)
end

function Part:show(key)
	--: is(key, String)
	--: returns()
	local reveal = self.options.reveal_piece
	if reveal then return reveal(key, false) end
	local spot = self.spots[key]
	if spot and spot.y >= 0 and spot.y + spot.h <= self.h then return end
	local index = self.viewing:index_of(key)
	-- A piece above comes in at the top, one below at the bottom, and what is farther away where the eye is.
	local offset = spot and spot.y < 0 and 0 or spot and max(0, self.h - spot.h) or self.h / 3
	move(self, key, index, offset)
end

-- What Ctrl+F does with it (ui.search) --------------------------------------------------------------------------------------------

-- Where one is: at what is selected, or else at the first text that is seen.
local function here(self)
	--: is(self, Part)
	--: returns(viewings.Point)
	local viewing = self.viewing
	local point = viewing:begins() or { text = 1, byte = 0 }
	--: is(point, viewings.Point)
	if viewing:begins() then return point end
	local place = self.options.ui_state:get_scroll_position(self.options.scroll_position_key)
	local keys, first = viewing:keys(), place.key and viewing:index_of(place.key) or 1
	for i = first, #keys do
		local key = keys[i] or ""
		if viewing:has_text(key) then
			local piece = viewing:get_block_layout(key)
			if piece then point.text = piece.from end
			return point
		end
	end
	return point
end

-- Looks through some more of it, now and in what follows, and goes to the first from where one was as soon as that is known.
local function look(self)
	--: is(self, Part)
	--: returns()
	self.looking = nil
	local viewing = self.viewing
	local is_done, from = viewing:find_more(), self.seeks
	if from and (is_done or viewing:has_found_from(from)) then
		self.seeks = nil
		local key = viewing:next(0, from)
		if key then self:show(key) end
	end
	if not is_done then self.looking = self.options.ui_state:timers():schedule_after(0, function() look(self) end) end
end

function searched(self)
	--: is(self, Part)
	--: returns(searching.Searched)
	local wanted = ""
	-- What is searched is what is seen: our own, or an engine's.
	local function engine()
		--: returns(Optional(searching.Searched))
		local borrowed = self.options.borrowed
		return borrowed and borrowed:is_shown() and borrowed.searched or nil
	end
	local before = nil
	--: is(before, Optional(searching.Searched))
	local function find(text)
		--: is(text, String)
		--: returns()
		local other = engine()
		wanted, before = text, other
		if other then return other.set_search_text(text) end
		-- While somebody types, each letter counts from where they were at the first.
		local origin = text ~= "" and (self.origin or here(self)) or nil
		self.origin, self.seeks = origin, origin
		self.viewing:find(text, true)
		local looking = self.looking
		if looking then self.options.ui_state:timers():cancel_timer(looking) end
		look(self)
	end
	return { set_search_text = find, move_by_matches = function(by)
		local other = engine()
		if other then return other.move_by_matches(by) end
		self.origin = nil
		local key = self.viewing:next(by, here(self))
		if key then self:show(key) end
	end, state = function()
		local borrowed, other = self.options.borrowed, engine()
		if borrowed then borrowed.changes:read("") end
		if other ~= before then
			-- An engine has taken over, or is gone.
			before = other
			self.options.ui_state:timers():schedule_after(0, function() find(wanted) end)
		end
		if other then return other.state() end
		local count, at, is_done = self.viewing:found_now()
		-- The document has changed since.
		if not is_done and not self.looking then self.looking = self.options.ui_state:timers():schedule_after(0, function() look(self) end) end
		return { count = count, current_match_index = at, is_complete = is_done, current_match_text = at and self.viewing:around_found(at) or "" }
	end }
end

function Part:scroll_to_element_id(name)
	--: is(name, String)
	--: returns(Boolean)
	local key = self.viewing:go(name)
	if key then self:start_at(key) end
	return key ~= nil
end

-- Its elements --------------------------------------------------------------------------------------------------------------------

-- The rows and cells of a table, with their places in the piece; nil: it isn't one, or too large.
local function rows_of(one)
	--: is(one, viewings.Piece)
	--: returns(Optional(List(Row)))
	if one.said.role ~= "table" then return nil end
	local rows, count = {}, 0
	--: is(rows, List(Row))
	local function walk(own, x, y, row)
		--: is(own, placed.Placed); is(x, Number); is(y, Number); is(row, Optional(Row))
		--: returns()
		x, y = x + own.x, y + own.y
		local element = own.element
		if element and element.name == "tr" then
			row = { cells = {}, x = x, y = y, w = own.w, h = own.h }
			--: is(row, Row)
			rows[#rows + 1] = row
		elseif element and (element.name == "td" or element.name == "th") then
			count = count + 1
			-- Rows can be beside their cells in what is laid out, so they are found by where they are.
			local parent = row or rows[#rows]
			for _, other in ipairs(rows) do if y >= other.y - 0.5 and y < other.y + other.h then parent = other end end
			if parent then parent.cells[#parent.cells + 1] = { name = tree.get_text_content(element):gsub("%s+", " "):match("^%s*(.-)%s*$") or "", is_heading = element.name == "th", x = x, y = y, w = own.w, h = own.h } end
			return
		end
		for _, child in ipairs(own.children) do walk(child, x, y, row) end
	end
	walk(one.body, 0, one.space_above, nil)
	if count == 0 or count > MOST_CELLS then return nil end
	return rows
end

--: Area = { x = Number, y = Number, w = Number, h = Number }
-- Each at its place; the size is that of the first.
local function at_places(areas)
	--: is(areas, Function({}, { List(Area) }))
	--: returns(elements.LayoutManager)
	return {
		measure_intrinsic_widths = function() return 0, 0 end,
		place_children = function(children, room)
			--: is(children, elements.Items); is(room, elements.AvailableSpace)
			local all = areas()
			local first = all[1]
			for i = 1, children.count do
				local child, at = children.get_child(i), all[i]
				if at then
					child:measure(at.w, at.h)
					child:set_position(at.x, at.y)
				end
			end
			return first and first.w or room.w, first and first.h or 0
		end,
	}
end

-- One for each as long as the piece is the same, as an element that is given another one is arranged anew: so it's higher as soon as a picture in it has arrived.
local function arranged(self, key, name, areas)
	--: is(self, Part); is(key, String); is(name, String); is(areas, Function({}, { List(Area) }))
	--: returns(elements.LayoutManager)
	local one, arranges = self.viewing:get_block_layout(key), self.arranges
	local own = arranges[key]
	if not own or own.of ~= one then
		local new = { of = one, made = {} } --: is(new, Arranged)
		arranges[key] = new
		own = arranges[key]
	end
	local made = own.made[name]
	if not made then
		made = at_places(areas)
		own.made[name] = made
	end
	return made
end

-- What is wider than its room can be moved from side to side by itself.
local function sideways(wide, high)
	--: is(wide, Function({}, { Number })); is(high, Function({}, { Number }))
	--: returns(elements.ScrollingLayout)
	return { fill = function(items, room)
		--: is(items, elements.Items); is(room, elements.AvailableSpace)
		local w, h = max(room.w, wide()), high()
		-- From the side where the person begins to read; a page has its own, which is the left one for what reaches beyond.
		local x = max(min(room.x or 0, 0), room.w - w)
		if room.rtl then x = -max(min(-(room.x or 0), 0), room.w - w) end
		room.x = x
		if items.count > 0 then
			local child = items.get_child(1)
			child:measure(w, h)
			child:set_position(room.rtl and -x or x, 0)
		end
		return 1, 0
	end, find_item_delta_for_key = function() return nil end }
end

-- For a view of a single thing.
-- What is in such a view is given to it as `only`.
local function nobody()
	--: returns(elements.Element)
	return { discriminator = "drawing", w = 0, h = 0, draw = nothing, args = {} }
end
local ONE = { count = function() return 1 end, key_at = function() return "all" end, index_of = function() return 1, true end, name = function() return "" end }
--: is(ONE, controls.Source)

-- The box that all of a link is in.
local function around(lead)
	--: is(lead, Optional(viewings.Lead))
	--: returns(Area)
	local x0, y0, x1, y1 = huge, huge, 0, 0
	for _, rect in ipairs(lead and lead.rects or {}) do x0, y0, x1, y1 = min(x0, rect.x), min(y0, rect.y), max(x1, rect.x + rect.w), max(y1, rect.y + rect.h) end
	if x0 == huge then return { x = 0, y = 0, w = 0, h = 0 } end
	return { x = x0, y = y0, w = x1 - x0, h = y1 - y0 }
end

local function item(self, key)
	--: is(self, Part); is(key, String)
	--: returns(elements.Element)
	local viewing = self.viewing
	local one = viewing:get_block_layout(key)
	if not one then return { discriminator = "drawing", w = 0, h = 0, draw = nothing, args = {} } end
	local stamp, room = viewing:stamp(key), viewing.room.w
	local is_wide = one.wide > room + 1
	-- Whatever is kept from here has to go by what the piece is then.
	local function now()
		--: returns(viewings.Piece)
		return viewing:get_block_layout(key) or one
	end
	local function whole()
		--: returns(Area)
		local own = now()
		return { x = 0, y = 0, w = viewing.room.w, h = own.h }
	end
	local children = {}
	--: is(children, List(elements.Element))
	if is_wide then
		local across = self.fills[key]
		if not across then
			across = sideways(function() return now().wide end, function() return now().h end)
			self.fills[key] = across
		end
		local inner = { discriminator = "drawing", w = 0, h = 0, draw = drawer(self, key, false, true), args = stamp }
		--: is(inner, elements.Drawing)
		children[1] = { discriminator = "drawing", w = 0, h = 0, draw = drawer(self, key, true, false), args = stamp }
		children[2] = { discriminator = "view", key = "wide", single_element = inner, source = ONE, item = nobody, grows = true, fill = across }
	else children[1] = { discriminator = "drawing", w = 0, h = 0, draw = drawer(self, key, true, true), args = stamp } end
	local rows = rows_of(one)
	if rows then
		local lines = {}
		--: is(lines, List(elements.Element))
		for r, row in ipairs(rows) do
			local cells = {}
			--: is(cells, List(elements.Element))
			for c, cell in ipairs(row.cells) do
				cells[c] = { discriminator = "drawing", w = 0, h = 0, draw = nothing, args = {}, is = { role = cell.is_heading and "columnheader" or "cell", name = cell.name } }
			end
			lines[r] = { discriminator = "group", is = { role = "row", name = "" }, children = cells, arrange = arranged(self, key, "row " .. r, function()
				local own = rows_of(now())
				local line, out = own and own[r], {}
				--: is(out, List(Area))
				for c, cell in ipairs(line and line.cells or {}) do out[c] = { x = cell.x - (line and line.x or 0), y = cell.y - (line and line.y or 0), w = cell.w, h = cell.h } end
				return out
			end) }
		end
		children[#children + 1] = { discriminator = "group", is = { role = "table", name = "" }, children = lines, arrange = arranged(self, key, "table", function()
			local out = {}
			--: is(out, List(Area))
			for r, row in ipairs(rows_of(now()) or {}) do out[r] = { x = row.x, y = row.y, w = row.w, h = row.h } end
			return out
		end) }
	end
	for i, lead in ipairs(one.leads) do
		local function area()
			--: returns(Area)
			return around(now().leads[i])
		end
		local name = key .. "\0" .. i
		local ring = self.draws[name]
		if not ring then
			ring = function(list, _, _, _, status)
				--: is(list, lists.DisplayList); is(status, elements.Status)
				if not status.focused or not status.is_focused_by_keyboard then return end
				local own, at = (viewing:get_block_layout(key) or one).leads[i], area()
				for _, rect in ipairs(own and own.rects or {}) do list:shape({ x = rect.x - at.x - 2, y = rect.y - at.y - 2, w = rect.w + 4, h = rect.h + 4, corner_radius = 3, border = 2 }, self.options.ring) end
			end
			--: is(ring, elements.Draw)
			self.draws[name] = ring
		end
		children[#children + 1] = { discriminator = "drawing", key = "link " .. i, w = 0, h = 0, draw = ring, args = { viewing.version }, is = { role = lead.to and "link" or "button", name = lead.name, expanded = lead.is_open, focusable = true, should_preserve_focus = nil, cursor = "pointer",
			press = function(p)
				--: is(p, controls.PressEvent)
				local own = now().leads[i] or lead
				if p.device == "keyboard" or p.device == "reader" then return follow(self, own) end
				-- Its box also has what stands beside it in the same lines.
				local at = area()
				press(self, key, { x = p.x + at.x, y = p.y + at.y, w = p.w, h = p.h, count = p.count, shift = p.shift, ctrl = p.ctrl, device = p.device })
			end,
			key = function(e)
				--: is(e, controls.Key)
				if e.key ~= "enter" and (lead.to or e.key ~= " " and e.key ~= "space") or e.ctrl or e.alt or e.super then return false end
				if not e.is_repeat then follow(self, now().leads[i] or lead) end
				return true
			end } }
	end
	return { discriminator = "group", children = children, arrange = arranged(self, key, (is_wide and "wide" or "") .. (rows and " rows" or ""), function()
		local out = { whole() }
		--: is(out, List(Area))
		if is_wide then out[#out + 1] = whole() end
		if rows then out[#out + 1] = whole() end
		for _, lead in ipairs(now().leads) do out[#out + 1] = around(lead) end
		return out
	end), is = { role = rows and "group" or one.said.role, name = rows and "" or one.said.name, cursor = one.to >= one.from and "text" or nil,
		press = function(p) press(self, key, p) end, drag = function(d) drag(self, key, d) end } }
end

local EXTENDS = { left = "before", right = "after", up = "above", down = "below", home = "first", ["end"] = "last" }
--: is(EXTENDS, Map(String, String))

function Part:element(key, grows)
	--: is(key, String); is(grows, Boolean)
	--: returns(elements.Element)
	-- Always the same one for a key: what's in it is made anew by itself.
	local name = key .. (grows and "\0grows" or "")
	local known = self.known[name]
	if known then return known end
	local viewing, options = self.viewing, self.options
	local source = { count = function() return #viewing:keys() end, key_at = function(i) return viewing:keys()[i] end, index_of = function(name) return viewing:index_of(name) end, name = function() return "" end }
	--: is(source, controls.Source)
	-- Notes where each piece is, for what reaches over several of them.
	local lines = { fill = function(items, room, index, offset)
		--: is(items, elements.Items); is(room, elements.AvailableSpace); is(index, Number); is(offset, Number)
		self.spots, self.h = {}, options.reveal_piece and huge or room.h or 0
		local names = viewing:keys()
		local own = { count = items.count, get_child = function(i)
			--: is(i, Number)
			local child, name = items.get_child(i), names[i] or ""
			local spot = { y = huge, h = 0 }
			--: is(spot, Spot)
			self.spots[name] = spot
			return noted(child, spot)
		end }
		--: is(own, elements.Items)
		if not options.reveal_piece then return arrange.lines.fill(own, room, index, offset) end
		local y = 0
		for i = 1, own.count do
			local child = own.get_child(i)
			local _, h = child:measure(room.w, nil)
			child:set_position(0, y)
			y = y + h
		end
		return 1, 0
	end, find_item_delta_for_key = function() return nil end }
	--: is(lines, elements.ScrollingLayout)
	local fitted = {
		measure_intrinsic_widths = function() return 0, 600 end,
		place_children = function(children, room)
			--: is(children, elements.Items); is(room, elements.AvailableSpace)
			if options.reveal_piece then
				viewing:fit(room.w, 0, 0, 0, 1)
				local pieces = children.get_child(2)
				local _, high = pieces:measure(room.w, nil)
				pieces:set_position(0, 0)
				children.get_child(1):measure(room.w, high)
				children.get_child(1):set_position(0, 0)
				return room.w, high
			end
			local screen = options.screen()
			viewing:fit(room.w, room.h or 0, screen.w, screen.h, screen.density)
			local canvas_of, pieces = children.get_child(1), children.get_child(2)
			local _, high = pieces:measure(room.w, room.h or 0)
			if not grows then high = room.h or 0 end
			pieces:set_position(0, 0)
			canvas_of:measure(room.w, high)
			canvas_of:set_position(0, 0)
			return room.w, high
		end,
	}
	--: is(fitted, elements.LayoutManager)
	local is = { role = "document", name = options.name(), focusable = true, is_focus_requested = self.asks,
		focused = function() self:let_go() end,
		copy = function()
			local text = viewing:selected()
			return text ~= "" and text or nil
		end,
		key = function(e)
			--: is(e, controls.Key)
			if e.alt or e.super then return false end
			if e.ctrl then
				if e.key == "a" and not e.shift then
					viewing:select_all()
					return true
				end
				if e.key ~= "home" and e.key ~= "end" then return false end
			end
			if e.key == "escape" and viewing.from then
				viewing:unselect()
				return true
			end
			local how = e.shift and EXTENDS[e.key or ""]
			if how then return extend(self, how) end
			if not options.reveal_piece and (e.key == "home" or e.key == "end") then
				local count = #viewing:keys()
				if e.key == "home" then move(self, nil, 1, 0) else move(self, viewing:keys()[count], max(1, count), -huge) end
				return true
			end
			return false
		end } --: is(is, controls.ControlProperties)
	self.controls[#self.controls + 1] = is
	local view = { discriminator = "view", key = "pieces", scroll_position = options.ui_state:get_scroll_position(options.scroll_position_key), bar = self.bar, grows = grows, source = source, fill = lines, item = function(name) return item(self, name) end, is = is }
	--: is(view, elements.View)
	local whole = { discriminator = "group", key = key, arrange = fitted, children = { elements.create_part("canvas", function()
		return { discriminator = "drawing", w = 0, h = 0, draw = canvas, args = { viewing:canvas() } }
	end, ""), view } }
	--: is(whole, elements.Group)
	local borrowed, shown = options.borrowed, whole
	--: is(shown, elements.Element)
	if borrowed then
		local fits = { measure_intrinsic_widths = fitted.measure_intrinsic_widths, place_children = function(children, room)
			--: is(children, elements.Items); is(room, elements.AvailableSpace)
			local child = children.get_child(1)
			borrowed:fit(room.w, room.h or 0, options.screen().density)
			local _, high = child:measure(room.w, room.h or 0)
			child:set_position(0, 0)
			return room.w, high
		end }
		--: is(fits, elements.LayoutManager)
		shown = { discriminator = "group", key = key, arrange = fits, children = { elements.create_part("way", function() return borrowed:element() or whole end, "") } }
	end
	self.known[name] = shown
	return shown
end

M.Part = Part

return M
