-- Who gets a press, a scroll and a key.
--
-- A gesture begins when a button or finger goes down, with all that lies under it, from the inside out. The first that
-- claims it has it until it ends, and nobody else hears of it. Selecting text and scrolling by finger claim once the
-- pointer has moved far enough, an element with `drag` at once, or if it can be pressed, too, once the pointer has moved so far; a press only when it is let go.
-- So whoever is scrolled was not pressed. What the gesture
-- belongs to is a path and not a node: the UI can be made again in between. If that element is gone, the gesture is over.
--
--   input.new(ui, now_ms, clipboard, dragged) -> input; coordinates are logical pixels in the UI
--     dragged(what): the pointer that is down has moved, and nobody here has a use for that; or it was put down on a selected text. what: { text } of
--     that, or { paths } of what it was put down on. True if the system has the pointer from here on. nil: nobody asks
--   input:down(x, y, button, how) -> whether somebody opened a menu for the right button; input:move(x, y), input:up(x, y, button), input:cancel(), input:leave()
--   input:keeps(e) -> whether what has the focus wants this key before anybody makes something of it (controls.Is)
--   input:uses(e) -> whether it has a use of its own for it, so that it is for nobody around the content of the window
--   input:wheel(x, y, dy, dx, ctrl) -> whether something scrolled; input:key(e) -> whether somebody took it
--   input:hover(): after drawing, as another element may lie under the pointer now; -> whether one does
--   input:field() -> the field that has the focus, and where its text starts on the screen; or nil
local controls = require("ui.control")
local fields = require("ui.field")
local tree = require("ui.tree")
local typing = require("ui.typing")
local selections = require("window.selections")

local abs, floor, max, huge = math.abs, math.floor, math.max, math.huge

local M = {}

-- How far a pointer moves before it is a drag, and a finger before it scrolls, in logical pixels.
local SLOP = { mouse = 4, pen = 6, touch = 10 }
--: is(SLOP, Map(String, Number))
local AGAIN_MS, HOLD_SCROLL_MS = 400, 150

-- which: "clipboard" or "primary", the selection that a middle click pastes.
--: Clipboard = { set = Function({ String, String }, {}), get = Function({ String, Function({ Optional(String) }, {}) }, {}), offer = Optional(Function({ String, selections.Offered }, {})), given = Optional(Function({ String }, { Optional(selections.Given) })) }
-- time: as for keys.
--: How = { device = String, shift = Boolean, ctrl = Boolean, alt = Optional(Boolean), time = Number }
-- paths: from the inside out.
--: Dragged = { text = Optional(String), paths = List(String) }

-- Who has the pointer as it is, until that button is let go.
--: Held = { path = String, button = String, how = How }

local Input = {}
Input.__index = Input

-- paths: what lay under the pointer, from the inside out. selecting: the field; scrolling: the view; dragging: who has drag.
-- was: where what was pressed was then, nil if it wasn't there. is_loose: it can go elsewhere among others like it, as an item can;
-- it is held only as long as it is at `at`, where the press itself has moved it.
-- lifting: the field whose selected text was pressed, which only a press that doesn't move does something to.
--: Gesture = { lifting = Optional(String), how = How, x = Number, y = Number, last_y = Number, paths = List(String), selecting = Optional(String), scrolling = Optional(String), dragging = Optional(String), over = Boolean, count = Number, was = Optional(controls.Box), at = Optional(controls.Box), is_loose = Boolean }

function M.new(ui, now_ms, clipboard, dragged)
	--: is(ui, tree.UI)
	--: is(now_ms, Function({}, { Number }))
	--: is(clipboard, Clipboard)
	--: is(dragged, Optional(Function({ Dragged }, { Boolean })))
	return setmetatable({ dragged = dragged, ui = ui, now_ms = now_ms, clipboard = clipboard, gesture = nil, last_at = -huge, last_x = 0,
		last_y = 0, last_count = 0, scroll_path = nil, scroll_at = -huge, inside = false, x = 0, y = 0, over = nil, held = nil, pointing = nil }, Input)
end

-- x, y: from tree.place_in.
local function lies_in(node, x, y)
	--: is(node, tree.Node)
	--: is(x, Number)
	--: is(y, Number)
	-- By where it was drawn last: one hits what one sees.
	return x >= node.sx and y >= node.sy and x < node.sx + node.w and y < node.sy + node.h
end

-- node itself, after what was found in it.
local function add(node, found)
	--: is(node, tree.Node)
	--: is(found, List(tree.Node))
	local last = found[#found]
	if tree.is_one(node.el) and not (last and last.el.is) then found[#found + 1] = tree.speaker(node) end
	if node.el.is or node.el.kind == "view" or tree.is_felt(node.el) then found[#found + 1] = node end
end

local hits_whole

-- What is drawn as one picture is left out.
local function hits_beside(node, x, y, found)
	--: is(node, tree.Node)
	--: is(x, Number)
	--: is(y, Number)
	--: is(found, List(tree.Node))
	if node.sx == -huge or node.y == -huge then return end
	local inside = lies_in(node, x, y)
	if tree.clips(node.el) and not inside then return end
	for i = #node.nodes, 1, -1 do
		local before, child = #found, node.nodes[i]
		if child and not tree.above_of(child.el) and not tree.as_of(child.el) then hits_beside(child, x, y, found) end
		-- What lies behind a sibling that takes something is covered by it.
		if #found > before then break end
	end
	if inside then add(node, found) end
end
--: is_function(hits_beside, { tree.Node, Number, Number, List(tree.Node) }, {})

-- What is drawn as one picture in node, which lies over all that is beside it in there, the last over the others. True if there is
-- one at x, y: it covers what is behind it, also if nothing in it takes anything, as in browsers.
local function hits_over(node, x, y, found)
	--: is(node, tree.Node)
	--: is(x, Number)
	--: is(y, Number)
	--: is(found, List(tree.Node))
	if node.hub.wholes == 0 then return false end
	local wholes = tree.wholes_in(node)
	for i = #wholes, 1, -1 do
		local whole = wholes[i]
		local around, seen = whole and whole.parent, true
		while around and around ~= node.parent do
			if tree.clips(around.el) and not lies_in(around, x, y) then seen = false end
			around = around.parent
		end
		if whole and seen and hits_whole(whole, x, y, found) then
			around = whole.parent
			while around and around ~= node do
				add(around, found)
				around = around.parent
			end
			return true
		end
	end
	return false
end
--: is_function(hits_over, { tree.Node, Number, Number, List(tree.Node) }, { Boolean })

local function hits(node, x, y, found)
	--: is(node, tree.Node)
	--: is(x, Number)
	--: is(y, Number)
	--: is(found, List(tree.Node))
	if tree.as_of(node.el) then hits_whole(node, x, y, found)
	elseif hits_over(node, x, y, found) then add(node, found) else hits_beside(node, x, y, found) end
end
--: is_function(hits, { tree.Node, Number, Number, List(tree.Node) }, {})

function hits_whole(node, x, y, found)
	--: is(node, tree.Node)
	--: is(x, Number)
	--: is(y, Number)
	--: is(found, List(tree.Node))
	x, y = tree.inward(node, x, y)
	if not tree.in_cut(node, x, y) then return false end
	local covered = hits_over(node, x, y, found)
	for i = #node.nodes, 1, -1 do
		local child = node.nodes[i]
		if child and not covered and #found == 0 and not tree.above_of(child.el) and not tree.as_of(child.el) then hits_beside(child, x, y, found) end
	end
	local inside = x >= 0 and y >= 0 and x < node.w and y < node.h
	if inside then add(node, found) end
	return covered or inside or #found > 0
end
--: is_function(hits_whole, { tree.Node, Number, Number, List(tree.Node) }, { Boolean })

-- x, y: in the UI.
local function is_at(node, x, y)
	--: is(node, tree.Node)
	--: is(x, Number)
	--: is(y, Number)
	x, y = tree.place_in(node, x, y)
	return lies_in(node, x, y)
end

-- What lies at x, y and takes input or says something, from the inside out.
function Input:at(x, y)
	--: is(x, Number)
	--: is(y, Number)
	local found, tops = {}, self.ui.hub.tops
	--: is(found, List(tree.Node))
	for i = #tops, 1, -1 do
		local top = tops[i]
		if top then
			hits(top, x, y, found)
			if #found > 0 or top.y ~= -huge and tree.blocks(top) then return found end
		end
	end
	hits(self.ui.root, x, y, found)
	return found
end

local function node_of(self, path)
	--: is(self, Input)
	--: is(path, Optional(String))
	return path and self.ui.hub.by_path[path]
end
--: is_function(node_of, { Input, Optional(String) }, { Optional(tree.Node) })

local function is_of(node)
	--: is(node, Optional(tree.Node))
	return node and node.el.is
end
--: is_function(is_of, { Optional(tree.Node) }, { Optional(controls.Is) })

-- Whether the pointer is on what was pressed, or on where that was as it went down: the press itself can have moved it, as going
-- elsewhere can change what is beside it, or something that somebody else did. But a press belongs to an item and not to its place, so
-- on one that has gone elsewhere since it does nothing.
local function holds(node, gesture, x, y)
	--: is(node, tree.Node)
	--: is(gesture, Gesture)
	--: is(x, Number)
	--: is(y, Number)
	if is_at(node, x, y) then return true end
	local now, was, at = tree.laid(node), gesture.was, gesture.at
	if not now or not was or gesture.is_loose and not (at and at.x == now.x and at.y == now.y) then return false end
	return is_at(node, x + now.x - was.x, y + now.y - was.y)
end

-- The first of paths that says what happens to a press there.
local function pressable(self, paths)
	--: is(self, Input)
	--: is(paths, List(String))
	for _, path in ipairs(paths) do
		local is = is_of(node_of(self, path))
		if is and (is.press or is.drag or is.edit or is.disabled) then return path, is end
	end
	return nil, nil
end
--: is_function(pressable, { Input, List(String) }, { Optional(String), Optional(controls.Is) })

-- p.x, p.y: in the UI. Whether node took it.
local function point_at(node, p)
	--: is(node, Optional(tree.Node))
	--: is(p, controls.Pointing)
	local is = is_of(node)
	local point = is and is.point
	if not node or not is or not point or is.disabled then return false end
	local x, y = tree.place_in(node, p.x, p.y)
	p.x, p.y, p.w, p.h = x - node.sx, y - node.sy, node.w, node.h
	return point(p)
end
--: is_function(point_at, { Optional(tree.Node), controls.Pointing }, { Boolean })

local function pointing_of(what, x, y, button, how, count, dx, dy)
	--: is(what, controls.PointingKind); is(x, Number); is(y, Number); is(button, Optional(String)); is(how, Optional(How)); is(count, Number); is(dx, Number); is(dy, Number)
	return { is = what, button = button, x = x, y = y, w = 0, h = 0, dx = dx, dy = dy, count = count, shift = how ~= nil and how.shift, ctrl = how ~= nil and how.ctrl, device = how and how.device or "mouse" }
end
--: is_function(pointing_of, { controls.PointingKind, Number, Number, Optional(String), Optional(How), Number, Number, Number }, { controls.Pointing })

-- The innermost that takes the pointer as it is, if nobody in it has a use for a press.
local function pointed(self, nodes)
	--: is(self, Input)
	--: is(nodes, List(tree.Node))
	for _, node in ipairs(nodes) do
		local is = is_of(node)
		if is and is.point then return node end
		if node.el.kind == "view" or is and (is.press or is.drag or is.edit or is.bar) then return nil end
	end
	return nil
end
--: is_function(pointed, { Input, List(tree.Node) }, { Optional(tree.Node) })

function Input:hover()
	local gesture, hub = self.gesture, self.ui.hub
	local hovered, pressed, over, held = nil, nil, nil, nil
	--: is(over, Optional(String))
	--: is(held, Optional(String))
	if gesture and not gesture.over and not gesture.scrolling and not gesture.selecting then
		local path = pressable(self, gesture.paths)
		local node = node_of(self, path)
		if node and (gesture.dragging or holds(node, gesture, self.x, self.y)) then hovered, pressed = path, path end
		if gesture.dragging then held = pressed else
			-- The innermost that the pointer is still on, or on what sticks out of it.
			local here = {}
			--: is(here, Map(String, Boolean))
			for _, node in ipairs(self:at(self.x, self.y)) do here[node.path] = true end
			for _, inner in ipairs(gesture.paths) do
				local one = node_of(self, inner)
				if one and (here[inner] or holds(one, gesture, self.x, self.y)) then
					held = inner
					break
				end
			end
		end
		over = held
	elseif not gesture and self.inside then
		local paths = {}
		--: is(paths, List(String))
		for _, node in ipairs(self:at(self.x, self.y)) do paths[#paths + 1] = node.path end
		hovered, over = pressable(self, paths), paths[1]
	end
	if hovered == hub.hovered and pressed == hub.pressed and over == self.over and held == self.held then return false end
	self.over, self.held = over, held
	local was = hub.hovered ~= hovered and is_of(node_of(self, hub.hovered)) or nil
	self.ui:point(hovered, pressed, over, held)
	if was and was.left then was.left() end
	return true
end

local function drag(node, x, y, start, device, ends)
	--: is(node, Optional(tree.Node))
	--: is(x, Number)
	--: is(y, Number)
	--: is(start, Boolean)
	--: is(device, String)
	--: is(ends, Optional(Boolean))
	local is = is_of(node)
	local to = is and is.drag
	if not node or not to then return end
	x, y = tree.place_in(node, x, y)
	to({ x = x - node.sx, y = y - node.sy, w = node.w, h = node.h, start = start, ends = ends or false, device = device })
end

-- Several events can come between two frames. Each meets the UI as the one before has left it.
local function catch_up(self)
	--: is(self, Input)
	self.ui:update()
end

local function press_field(node, field, x, y, count, extend, adds)
	--: is(node, tree.Node)
	--: is(field, fields.Field)
	--: is(x, Number)
	--: is(y, Number)
	--: is(count, Number)
	--: is(extend, Boolean)
	x, y = tree.place_in(node, x, y)
	typing.of(field):press(x - node.sx + tree.slide_of(node), y - node.sy, count == 2 and "word" or count > 2 and "paragraph" or "char", extend, adds)
	field:touched()
end

-- Whether a selected text lies there.
local function is_on_selected(node, field, x, y)
	--: is(node, tree.Node)
	--: is(field, fields.Field)
	--: is(x, Number)
	--: is(y, Number)
	local from, to = field.on:selection()
	if from == to or field.on.password then return false end
	x, y = tree.place_in(node, x, y)
	local at = typing.of(field):position_at(x - node.sx + tree.slide_of(node), y - node.sy)
	return at >= from and at < to
end

-- Tells those above the others that something outside of them was pressed, from the newest on. Whether the press goes on.
local function leave_tops(self, x, y)
	--: is(self, Input)
	--: is(x, Number)
	--: is(y, Number)
	local tops = {}
	--: is(tops, List(tree.Node))
	for i, top in ipairs(self.ui.hub.tops) do tops[i] = top end
	for i = #tops, 1, -1 do
		local top = tops[i]
		local above = top and top.parent and top.y ~= -huge and tree.above_of(top.el)
		if top and above then
			local found = {}
			--: is(found, List(tree.Node))
			hits(top, x, y, found)
			if #found > 0 then return true end
			if tree.blocks(top) then
				local away = above.away
				local goes_on = away and away()
				catch_up(self)
				if not goes_on then return false end
			end
		end
	end
	return true
end
--: is_function(leave_tops, { Input, Number, Number }, { Boolean })

-- The first of nodes that have a menu gets it asked for at x, y in the UI.
local function ask_menu(node, x, y, device)
	--: is(node, Optional(tree.Node))
	--: is(x, Number)
	--: is(y, Number)
	--: is(device, String)
	while node do
		local is = node.el.is
		local context = is and is.context
		if context and is and not is.disabled then
			local at_x, at_y = tree.place_in(node, x, y)
			context({ x = at_x - node.sx, y = at_y - node.sy, w = node.w, h = node.h, count = 1, shift = false, ctrl = false, device = device })
			return true
		end
		if tree.above_of(node.el) then return false end
		node = node.parent
	end
	return false
end
--: is_function(ask_menu, { Optional(tree.Node), Number, Number, String }, { Boolean })

function Input:down(x, y, button, how)
	--: is(x, Number)
	--: is(y, Number)
	--: is(button, String)
	--: is(how, How)
	catch_up(self)
	local now, paths = how.time, {}
	--: is(paths, List(String))
	self.x, self.y, self.inside = x, y, how.device ~= "touch"
	if not leave_tops(self, x, y) then return end
	local under = self:at(x, y)
	for _, node in ipairs(under) do paths[#paths + 1] = node.path end
	local again = now >= self.last_at and now - self.last_at < AGAIN_MS and abs(x - self.last_x) < 4 and abs(y - self.last_y) < 4
	local count, taker = again and self.last_count + 1 or 1, pointed(self, under)
	if taker and not self.pointing and point_at(taker, pointing_of("press", x, y, button, how, count, 0, 0)) then
		self.last_count, self.last_at, self.last_x, self.last_y = count, now, x, y
		local held = { path = taker.path, button = button, how = how }
		--: is(held, Held)
		self.pointing = held
		if taker.el.is and taker.el.is.focusable then self.ui:set_focus(taker.path, false) end
		return true
	end
	if button == "middle" then
		local path, is = pressable(self, paths)
		local node = node_of(self, path)
		local field, paste = is and is.edit, is and is.paste
		if path and node and field and paste then
			self.ui:set_focus(path, false)
			press_field(node, field, x, y, 1, false)
			self.clipboard.get("primary", function(text)
				if text then paste(text) end
			end)
		end
		return
	end
	if button == "right" then return ask_menu(self:at(x, y)[1], x, y, how.device) end
	if button ~= "left" then return end
	self.last_count = count
	self.last_at, self.last_x, self.last_y = now, x, y
	local pressed = node_of(self, (pressable(self, paths)))
	local before = pressed and tree.laid(pressed)
	for _, path in ipairs(paths) do
		local is = is_of(node_of(self, path))
		if is and is.stays then break end
		if is and is.focusable and not is.disabled then
			self.ui:set_focus(path, false)
			break
		end
	end
	local path, is = pressable(self, paths)
	local node = node_of(self, path)
	local field = is and is.edit
	local lifts = node and field and self.dragged and self.last_count == 1 and not how.shift and is_on_selected(node, field, x, y)
	if node and field and not lifts then press_field(node, field, x, y, self.last_count, how.shift, how.alt) end
	local gesture = { lifting = lifts and path or nil, how = how, x = x, y = y, last_y = y, paths = paths, selecting = nil, scrolling = nil,
		dragging = is and is.drag and not is.press and not is.disabled and path or nil, over = false,
		count = self.last_count, was = before, at = nil, is_loose = false }
	--: is(gesture, Gesture)
	self.gesture = gesture
	if gesture.dragging then drag(node, x, y, true, how.device) end
	catch_up(self)
	local now = node_of(self, path)
	gesture.at = now and tree.laid(now)
	while now do
		gesture.is_loose = gesture.is_loose or now.seen ~= nil
		now = now.parent
	end
	self:hover()
end

local function claim(self, gesture, x, y)
	--: is(self, Input)
	--: is(gesture, Gesture)
	--: is(x, Number)
	--: is(y, Number)
	local touch, dragged = gesture.how.device == "touch", self.dragged
	local lifted, lifting = node_of(self, gesture.lifting), gesture.lifting
	local field = lifted and lifted.el.is and lifted.el.is.edit
	if lifting and lifted and field and dragged then
		gesture.lifting = nil
		local what = { text = field.on:selected_text(), paths = gesture.paths }
		--: is(what, Dragged)
		if dragged(what) then
			self.gesture = nil
			return
		end
		press_field(lifted, field, gesture.x, gesture.y, 1, false)
	end
	for _, path in ipairs(gesture.paths) do
		local node = node_of(self, path)
		local is = is_of(node)
		if is and is.edit and not touch then
			gesture.selecting = path
			return
		elseif node and node.el.kind == "view" and touch and abs(y - gesture.y) > abs(x - gesture.x) then
			gesture.scrolling = path
			return
		end
	end
	local path, is = pressable(self, gesture.paths)
	local can, what = is and is.can_drag, { text = nil, paths = gesture.paths }
	--: is(what, Dragged)
	if is and is.drag and not is.disabled and not (can and not can()) then
		gesture.dragging = path
		drag(node_of(self, path), gesture.x, gesture.y, true, gesture.how.device)
	elseif dragged and not touch and dragged(what) then
		self.gesture = nil
	end
end

function Input:move(x, y)
	--: is(x, Number)
	--: is(y, Number)
	self.x, self.y = x, y
	local gesture, pointing = self.gesture, self.pointing
	if pointing then
		point_at(node_of(self, pointing.path), pointing_of("move", x, y, pointing.button, pointing.how, 0, 0, 0))
		return
	end
	if not gesture then
		self.inside = true
		point_at(pointed(self, self:at(x, y)), pointing_of("move", x, y, nil, nil, 0, 0, 0))
		local before = self.ui.hub.hovered
		self:hover()
		local is = is_of(node_of(self, self.ui.hub.hovered))
		local entered = is and is.entered
		if entered then
			local above = {}
			--: is(above, List(controls.Box))
			for i, node in ipairs(self.ui.hub.tops) do
				local left, top, w, h = tree.box_of(node)
				above[i] = { x = left, y = top, w = w, h = h }
			end
			entered({ x = x, y = y, above = above, there = self.ui.hub.hovered == before })
		end
		return
	end
	if gesture.over then return end
	catch_up(self)
	if not gesture.selecting and not gesture.scrolling and not gesture.dragging
		and max(abs(x - gesture.x), abs(y - gesture.y)) >= (SLOP[gesture.how.device] or 4) then
		claim(self, gesture, x, y)
		-- What is dragged elsewhere is no business of this UI any more.
		if not self.gesture then return self:leave() end
	end
	if gesture.dragging then
		drag(node_of(self, gesture.dragging), x, y, false, gesture.how.device)
		self:hover()
		return
	end
	local scrolling, node = gesture.scrolling, node_of(self, gesture.selecting)
	local is = is_of(node)
	local field = is and is.edit
	if scrolling then
		self.ui:scroll(scrolling, gesture.last_y - y)
	elseif node and field then
		local at_x, at_y = tree.place_in(node, x, y)
		typing.of(field):drag(at_x - node.sx + tree.slide_of(node), at_y - node.sy)
		field:touched()
	elseif gesture.selecting then
		gesture.over = true
	end
	gesture.last_y = y
	self:hover()
end

-- button: nil for the left one, or a finger.
function Input:up(x, y, button)
	--: is(x, Number)
	--: is(y, Number)
	--: is(button, Optional(String))
	catch_up(self)
	local pointing = self.pointing
	if pointing then
		if (button or "left") ~= pointing.button then return end
		self.pointing = nil
		point_at(node_of(self, pointing.path), pointing_of("release", x, y, pointing.button, pointing.how, 0, 0, 0))
		return self:hover()
	end
	if button and button ~= "left" then return end
	local gesture = self.gesture
	self.gesture = nil
	if gesture and gesture.dragging and not gesture.over then drag(node_of(self, gesture.dragging), x, y, false, gesture.how.device, true) end
	if not gesture or gesture.over or gesture.scrolling or gesture.dragging then
		self:hover()
		return
	end
	local path, is = pressable(self, gesture.paths)
	local node, press, copy = node_of(self, path), is and is.press, is and is.copy
	if is and is.edit then
		if node and gesture.lifting then press_field(node, is.edit, x, y, 1, false) end
		local text = copy and copy(false)
		if text then self.clipboard.set("primary", text) end
	elseif node and is and press and not is.disabled and holds(node, gesture, x, y) then
		-- Let go elsewhere, nobody was pressed.
		local at_x, at_y = tree.place_in(node, x, y)
		press({ x = at_x - node.sx, y = at_y - node.sy, w = node.w, h = node.h, count = gesture.count, shift = gesture.how.shift,
			ctrl = gesture.how.ctrl, device = gesture.how.device })
		self.ui:answer()
	end
	self:hover()
end

-- The system took the gesture away.
function Input:cancel()
	local pointing = self.pointing
	self.gesture, self.pointing = nil, nil
	-- Whoever was told of the press would wait for the end of it.
	if pointing then point_at(node_of(self, pointing.path), pointing_of("release", self.x, self.y, pointing.button, pointing.how, 0, 0, 0)) end
	self:hover()
end

function Input:leave()
	self.inside = false
	self:hover()
end

-- Whether what is there is zoomed by the wheel with Ctrl by itself.
function Input:zooms(x, y)
	--: is(x, Number); is(y, Number)
	catch_up(self)
	for _, node in ipairs(self:at(x, y)) do
		local is = node.el.is
		if is and is.zoom then return true end
	end
	return false
end
--: is_function(Input.zooms, { Input, Number, Number }, { Boolean })

-- A wheel or two fingers. The innermost view that can still go there gets it, and keeps it until there was a pause: at
-- its end, what surrounds it doesn't take off. dx: to the right. ctrl: what can be shown larger is.
function Input:wheel(x, y, dy, dx, ctrl)
	--: is(x, Number)
	--: is(y, Number)
	--: is(dy, Number)
	--: is(dx, Optional(Number))
	--: is(ctrl, Optional(Boolean))
	catch_up(self)
	if ctrl then
		for _, node in ipairs(self:at(x, y)) do
			local is = node.el.is
			local zoom = is and is.zoom
			if zoom then
				local at_x, at_y = tree.place_in(node, x, y)
				zoom(dy, at_x - node.sx, at_y - node.sy)
				return true
			end
		end
	end
	local now, path = self.now_ms(), self.scroll_path
	if path and now - self.scroll_at < HOLD_SCROLL_MS and node_of(self, path) then
		self.scroll_at = now
		if point_at(node_of(self, path), pointing_of("wheel", x, y, nil, nil, 0, dx or 0, dy)) then return true end
		return self.ui:scroll(path, dy, dx)
	end
	self.scroll_path = nil
	for _, node in ipairs(self:at(x, y)) do
		if point_at(node, pointing_of("wheel", x, y, nil, nil, 0, dx or 0, dy)) then
			self.scroll_path, self.scroll_at = node.path, now
			return true
		end
		local is = node.el.is
		local bar = is and is.bar
		local view = node.el.kind == "view" and node.path or bar and bar.view
		if view and self.ui:scroll(view, dy, dx) then
			self.scroll_path, self.scroll_at = view, now
			return true
		end
	end
	return false
end

-- Keys and focus --------------------------------------------------------------------------

-- To the next element that takes the focus, in the order of the description, or the one before. What has it may be disabled
-- since; it goes on from there.
function Input:tab(back)
	--: is(back, Boolean)
	-- The key may have closed something on its way here.
	catch_up(self)
	local found, focus = {}, self.ui.hub.focus
	--: is(found, List(String))
	tree.stops(self.ui:blocking() or self.ui.root, found, focus)
	if #found == 0 then return end
	local at = back and 1 or 0
	for i, path in ipairs(found) do
		if path == focus then at = i end
	end
	at = at + (back and -1 or 1)
	self.ui:set_focus(found[(at - 1) % #found + 1], true)
end

-- Ctrl with C, X or V, and the older keys for the same: whether it cuts, copies, pastes.
local function common_of(e)
	--: is(e, controls.Key)
	local ctrl, shift, key = e.ctrl and not e.alt and not e.super, e.shift, e.key
	return ctrl and key == "x" or shift and key == "delete", ctrl and (key == "c" or key == "insert"), ctrl and key == "v" or shift and key == "insert"
end
--: is_function(common_of, { controls.Key }, { Boolean, Boolean, Boolean })

local function common_key(self, e)
	--: is(self, Input)
	--: is(e, controls.Key)
	local cut, copy, paste = common_of(e)
	if not cut and not copy and not paste then return false end
	local node = node_of(self, self.ui.hub.focus)
	while node do
		local is = node.el.is
		local give, take, offers, takes = is and is.copy, is and is.paste, is and is.offers, is and is.takes
		local offer, given = self.clipboard.offer, self.clipboard.given
		if paste and takes and given then
			local now = given("clipboard")
			if now then takes(now) end
			return true
		elseif not paste and offers and offer then
			local now = offers(cut or false)
			if now then offer("clipboard", now) end
			return true
		end
		if paste and take then
			self.clipboard.get("clipboard", function(text)
				if text then take(text) end
			end)
			return true
		elseif not paste and give then
			local text = give(cut or false)
			if text then self.clipboard.set("clipboard", text) end
			return true
		end
		if tree.above_of(node.el) then return false end
		node = node.parent
	end
	return false
end
--: is_function(common_key, { Input, controls.Key }, { Boolean })

-- How many items further key goes, if node is a view and its arrangement knows that key.
-- active: nil for the one that was active when it was drawn.
local function steps(node, key, rtl, active)
	--: is(node, tree.Node)
	--: is(key, Optional(String))
	--: is(rtl, Boolean)
	--: is(active, Optional(String))
	local el, seen, is = node.el, node.seen, node.el.is
	local field = is and is.edit
	if field and field.on.multiline then
		local line, view = typing.of(field).layout.lines[1], node.parent
		while view and not view.seen do view = view.parent end
		local page = view and line and max(1, floor(view.h / line.height) - 1) or 1
		return key == "up" and -1 or key == "down" and 1 or key == "page_up" and -page or key == "page_down" and page or nil
	end
	if el.kind ~= "view" or not seen or not key then return nil end
	active = active or is and is.active
	return el.fill.by(key, { w = node.w, h = node.h, rtl = rtl }, max(1, seen.last - seen.first),
		active and el.source.index_of(active) or 0, el.source.count())
end

-- The first from the outside in that has an `is`.
local function outermost(node)
	--: is(node, tree.Node)
	if node.el.is then return node end
	for _, child in ipairs(node.nodes) do
		local found = outermost(child)
		if found then return found end
	end
	return nil
end
--: is_function(outermost, { tree.Node }, { Optional(tree.Node) })

-- Logical pixels, or 1 for most of the view.
local SCROLLS = { up = -40, down = 40, page_up = -1, page_down = 1 }
--: is(SCROLLS, Map(String, Number))
local ACROSS = { left = -40, right = 40 }
--: is(ACROSS, Map(String, Number))

-- From who has the focus outwards, until somebody takes it; without a focus, only the outermost is asked, as the body of a
-- page is.
local function hand_on(self, e)
	--: is(self, Input)
	--: is(e, controls.Key)
	catch_up(self)
	local is_kept = self:keeps(e)
	if not is_kept and common_key(self, e) then return true end
	local top, node = self.ui:blocking(), node_of(self, self.ui.hub.focus)
	if not node or top and not tree.lies_inside(node, top) then
		node = outermost(top or self.ui.root)
		-- Tab gives a text the focus before it does anything in it.
		local is = is_of(node)
		if is and is.edit and e.key == "tab" then node = nil end
	end
	if node and not is_kept and (e.key == "menu" or e.key == "f10" and e.shift) and not e.again then
		-- Under the active item, or whoever has the focus.
		local is, items = node.el.is, node.seen and node.seen.items
		local item = is and is.active and items and items[is.active] or node
		while not item.el.is and #item.nodes == 1 do item = item.nodes[1] or item end
		local x, y, _, h = tree.box_of(item)
		if ask_menu(item, x, y + h, "keyboard") then return true end
	end
	while node do
		local is = node.el.is
		local key = is and is.key
		local path = node.path
		e.by = steps(node, e.key, self.ui.hub.person.rtl, nil)
		e.by_then = e.by and function(active)
			local now = node_of(self, path)
			return now and steps(now, e.key, self.ui.hub.person.rtl, active)
		end or nil
		if key and is and not is.disabled and key(e) then return true end
		local view = node.el.kind == "view" and node or node_of(self, is and is.scrolls and is.scrolls.view)
		if view and not e.ctrl and not e.alt and not e.super then
			-- As in browsers: what nobody inside has a use for scrolls.
			local by = SCROLLS[e.key or ""]
			if by and self.ui:scroll(view.path, by * (abs(by) == 1 and view.h * 0.9 or 1)) then return true end
			local across = ACROSS[e.key or ""]
			if across and self.ui:scroll(view.path, 0, across) then return true end
		end
		node = node.parent
	end
	local focus = is_of(node_of(self, self.ui.hub.focus))
	if e.key == "tab" and (not e.ctrl or focus and focus.keeps) then
		self:tab(e.shift)
		return true
	end
	return false
end
--: is_function(hand_on, { Input, controls.Key }, { Boolean })

function Input:keeps(e)
	--: is(e, controls.Key)
	local is = is_of(node_of(self, self.ui.hub.focus))
	local keeps = is and is.keeps
	return keeps ~= nil and keeps(e)
end
--: is_function(Input.keeps, { Input, controls.Key }, { Boolean })

-- Whether what has the focus has a use of its own for this key, so that it isn't for whoever is around the window's content: it keeps it, or can copy or paste itself.
function Input:uses(e)
	--: is(e, controls.Key)
	if self:keeps(e) then return true end
	local is, cut, copy, paste = is_of(node_of(self, self.ui.hub.focus)), common_of(e)
	return is ~= nil and ((cut or copy) and is.copy ~= nil or paste and is.paste ~= nil)
end
--: is_function(Input.uses, { Input, controls.Key }, { Boolean })

function Input:key(e)
	--: is(e, controls.Key)
	local taken = hand_on(self, e)
	-- As browsers have :focus-visible: who goes on with the keys sees where they go, and who only presses doesn't.
	local hub = self.ui.hub
	local focus = hub.focus
	local is = is_of(node_of(self, focus))
	if taken and focus and not hub.by_key and is and not is.edit then self.ui:set_focus(focus, true) end
	self.ui:answer()
	return taken
end

-- A button goes down, whoever that is for: what has the keys isn't shown until they are used again.
function Input:by_pointer()
	local hub = self.ui.hub
	if hub.focus and hub.by_key then self.ui:set_focus(hub.focus, false) end
end

function Input:field()
	local node = node_of(self, self.ui.hub.focus)
	local is = is_of(node)
	if node and is and is.edit then
		local x, y = tree.box_of(node)
		return is.edit, x - tree.slide_of(node), y
	end
	return nil, 0, 0
end

M.Input = Input

return M
