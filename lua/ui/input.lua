-- Dispatches pointer, wheel and key events to elements.
--
-- A gesture starts when a button or finger goes down. Candidates are all elements at that point, from the inside out. The first one that
-- claims the gesture gets it until it ends, and no others are notified. Text selection and scrolling by finger claim it once the
-- pointer has moved far enough. An element with `drag` claims it immediately, or once the pointer has moved that far if it can also be pressed. A press only happens on release,
-- so scrolling never presses anything. Gestures
-- refer to elements by path and not by node, because the UI can be updated in the meantime. If the element disappears, the gesture ends.
--
--   input.new(ui, now_ms, clipboard, dragged) -> input; coordinates are logical pixels in the UI
--     dragged(what): called when the pointer was moved while pressed and no element here uses that; or when it was pressed on selected text and moved. what: { text } with
--     that text, or { paths } of the elements where it was pressed. Returns true if the system handles the drag from now on. nil: not needed
--   input:down(x, y, button, how) -> whether a menu was opened for the right button; input:move(x, y), input:up(x, y, button), input:cancel(), input:leave()
--   input:keeps(e) -> whether the focused element wants this key before key bindings are checked (controls.Is)
--   input:uses(e) -> whether the focused element has its own function for this key, so that it shouldn't be used outside of the window's content
--   input:wheel(x, y, dy, dx, ctrl) -> whether something scrolled; input:key(e) -> whether the key was handled
--   input:give_up() -> whether a selection frame or a stroke that paints a value was going on, which is given up: for Escape, before anything else gets the key
--   input:pans(is_on): from now on a drag with the left button moves what is shown instead of doing what it does otherwise, or no longer; one that is going on goes on. -> is_on: whether something
--     under the pointer can be moved, and nothing is different if not; otherwise whether there was such a drag
--   input:hover(): has to be called after drawing, because a different element may be under the pointer; -> whether that's the case
--   input:field() -> the focused field and the position of its text on the screen; or nil
local controls = require("ui.control")
local fields = require("ui.text_field")
local tree = require("ui.element_tree")
local timers = require("ui.timer")
local typing = require("ui.text_field_renderer")
local selections = require("window.data_exchange")

local abs, floor, max, min, huge = math.abs, math.floor, math.max, math.min, math.huge

local M = {}

-- How far a pointer has to move to start a drag, and a finger to start scrolling, in logical pixels.
local SLOP = { mouse = 4, pen = 6, touch = 10 }
--: is(SLOP, Map(String, Number))
local AGAIN_MS, HOLD_SCROLL_MS = 400, 150

-- which: "clipboard" or "primary", the selection that a middle click pastes.
--: Clipboard = {
--:   set = Function({ String, String }, {}), get = Function({ String, Function({ Optional(String) }, {}) }, {}),
--:   offer = Optional(Function({ String, selections.DataSource }, {})),
--:   given = Optional(Function({ String }, { Optional(selections.DataOffer) })),
--: }
-- time: as for keys.
--: How = { device = String, shift = Boolean, ctrl = Boolean, alt = Optional(Boolean), time = Number }
-- paths: from the inside out.
--: Dragged = { text = Optional(String), paths = List(String) }

-- The element that gets raw pointer events until the button is released.
--: Held = { path = String, button = String, how = How }

-- What a drag moves: paths, from the inside out, of which the first that can gets each movement.
--: Panned = { paths = List(String), x = Number, y = Number }

local Input = {}
Input.__index = Input

-- paths: the elements under the pointer, from the inside out. selecting: the field; scrolling: the view; dragging: the element with `drag`.
-- was: the initial position of the pressed element, nil if it wasn't there. is_loose: it can move among its siblings, like an item;
-- the press then only counts while the element is at `at`, the position after the press took effect.
-- lifting: the field whose selected text was pressed. The selection is only changed on release if the pointer hasn't moved.
-- Items are being chosen with a frame. x, y: where it began, which moves along with the items. boxes: where they were the last time. has: those that it touches; one that has been scrolled out of sight stays as it was.
--: Framing = {
--:   path = String, x = Number, y = Number, boxes = Map(String, controls.Box), has = Map(String, Boolean), timer = Optional(timers.Timer),
--: }
-- A value is being painted (below, "Painting a value"). path: the element that was pressed; so: the value. within: the element whose rows it goes by, once the pointer has reached one, and rest: the path of the pressed element
-- from its row on. x, y: where the pointer was last. was: what those that were changed had, by path, and order: these in the order of their change. stroke: ui.persistent_state's, of where it's made.
--: Painting = {
--:   path = String, so = Boolean, within = Optional(String), rest = String, x = Number, y = Number, was = Map(String, String),
--:   order = List(String), stroke = Function({ controls.StrokePhase }, {}),
--: }
--: Gesture = {
--:   painting = Optional(Painting), framing = Optional(Framing), lifting = Optional(String), how = How, x = Number, y = Number,
--:   last_y = Number, paths = List(String), selecting = Optional(String), scrolling = Optional(String), dragging = Optional(String),
--:   over = Boolean, count = Number, was = Optional(controls.Box), at = Optional(controls.Box), is_loose = Boolean,
--: }

function M.new(ui, now_ms, clipboard, dragged)
	--: is(ui, tree.UI)
	--: is(now_ms, Function({}, { Number }))
	--: is(clipboard, Clipboard)
	--: is(dragged, Optional(Function({ Dragged }, { Boolean })))
	--: returns(Input)
	-- lifted: the field whose selected text was dragged last, and what was in it. dropping: the text over which something is held
	return setmetatable({ lifted = nil, dropping = nil, dragged = dragged, ui = ui, now_ms = now_ms, clipboard = clipboard, gesture = nil, last_at = -huge, last_x = 0,
		last_y = 0, last_count = 0, panning = nil, panned = nil, scroll_path = nil, scroll_at = -huge, inside = false, x = 0, y = 0, over = nil, held = nil, pointing = nil }, Input)
end

-- x, y: from tree.place_in.
local function lies_in(node, x, y)
	--: is(node, tree.Node)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Boolean)
	-- Uses the last drawn position, because users react to what they see.
	return x >= node.sx and y >= node.sy and x < node.sx + node.w and y < node.sy + node.h
end

-- Adds node, after the elements found inside of it.
local function add(node, nodes)
	--: is(node, tree.Node)
	--: is(nodes, List(tree.Node))
	--: returns()
	local last = nodes[#nodes]
	if tree.is_one(node.el) and not (last and last.el.control) then nodes[#nodes + 1] = tree.speaker(node) end
	if node.el.control or node.el.discriminator == "view" or tree.is_felt(node.el) then nodes[#nodes + 1] = node end
end

local hits_whole

-- Leaves out elements that are composited as a whole.
local function hits_beside(node, x, y, nodes)
	--: is(node, tree.Node)
	--: is(x, Number)
	--: is(y, Number)
	--: is(nodes, List(tree.Node))
	--: returns()
	if node.sx == -huge or node.y == -huge then return end
	local inside = lies_in(node, x, y)
	if tree.clips(node.el) and not inside then return end
	for i = #node.nodes, 1, -1 do
		local before, child = #nodes, node.nodes[i]
		if child and not tree.above_of(child.el) and not tree.as_of(child.el) then hits_beside(child, x, y, nodes) end
		-- A sibling that takes input covers those behind it.
		if #nodes > before then break end
	end
	if inside then add(node, nodes) end
end

-- Elements in node that are composited as a whole. They are above all others in node, the last one on top. Returns true if there is
-- one at x, y: it covers everything behind it even if nothing in it takes input, as in browsers.
local function hits_over(node, x, y, nodes)
	--: is(node, tree.Node)
	--: is(x, Number)
	--: is(y, Number)
	--: is(nodes, List(tree.Node))
	--: returns(Boolean)
	if node.hub.wholes == 0 then return false end
	local wholes = tree.wholes_in(node)
	for i = #wholes, 1, -1 do
		local whole = wholes[i]
		local around, seen = whole and whole.parent, true
		while around and around ~= node.parent do
			if tree.clips(around.el) and not lies_in(around, x, y) then seen = false end
			around = around.parent
		end
		if whole and seen and hits_whole(whole, x, y, nodes) then
			around = whole.parent
			while around and around ~= node do
				add(around, nodes)
				around = around.parent
			end
			return true
		end
	end
	return false
end

local function hits(node, x, y, nodes)
	--: is(node, tree.Node)
	--: is(x, Number)
	--: is(y, Number)
	--: is(nodes, List(tree.Node))
	--: returns()
	if tree.as_of(node.el) then hits_whole(node, x, y, nodes)
	elseif hits_over(node, x, y, nodes) then add(node, nodes) else hits_beside(node, x, y, nodes) end
end

function hits_whole(node, x, y, nodes)
	--: is(node, tree.Node)
	--: is(x, Number)
	--: is(y, Number)
	--: is(nodes, List(tree.Node))
	--: returns(Boolean)
	x, y = tree.inward(node, x, y)
	if not tree.in_cut(node, x, y) then return false end
	local covered = hits_over(node, x, y, nodes)
	for i = #node.nodes, 1, -1 do
		local child = node.nodes[i]
		if child and not covered and #nodes == 0 and not tree.above_of(child.el) and not tree.as_of(child.el) then hits_beside(child, x, y, nodes) end
	end
	local inside = x >= 0 and y >= 0 and x < node.w and y < node.h
	if inside then add(node, nodes) end
	return covered or inside or #nodes > 0
end

-- x, y: in coordinates of the UI.
local function is_at(node, x, y)
	--: is(node, tree.Node)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Boolean)
	x, y = tree.place_in(node, x, y)
	return lies_in(node, x, y)
end

-- The elements at x, y that take input or have an `is`, from the inside out.
function Input:list_nodes_at(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(List(tree.Node))
	local nodes, tops = {}, self.ui.hub.tops
	--: is(nodes, List(tree.Node))
	for i = #tops, 1, -1 do
		local top = tops[i]
		if top then
			hits(top, x, y, nodes)
			if #nodes > 0 or top.y ~= -huge and tree.blocks(top) then return nodes end
		end
	end
	hits(self.ui.root, x, y, nodes)
	return nodes
end

local function node_of(self, path)
	--: is(self, Input)
	--: is(path, Optional(String))
	--: returns(Optional(tree.Node))
	return path and self.ui.hub.by_path[path]
end

local function is_of(node)
	--: is(node, Optional(tree.Node))
	--: returns(Optional(controls.ControlProperties))
	return node and node.el.control
end

-- Whether the pointer is on the pressed element, or on its initial position. The press itself can have moved the element, for example because
-- a focus change affected its surroundings, or because of an unrelated change. But a press on an item belongs to the item and not to the position,
-- so it's ignored if the item has moved since.
local function holds(node, gesture, x, y)
	--: is(node, tree.Node)
	--: is(gesture, Gesture)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Boolean)
	if is_at(node, x, y) then return true end
	local now, was, at = tree.laid(node), gesture.was, gesture.at
	if not now or not was or gesture.is_loose and not (at and at.x == now.x and at.y == now.y) then return false end
	return is_at(node, x + now.x - was.x, y + now.y - was.y)
end

-- The first of paths that handles presses.
local function pressable(self, paths)
	--: is(self, Input)
	--: is(paths, List(String))
	--: returns(Optional(String), Optional(controls.ControlProperties))
	for _, path in ipairs(paths) do
		local is = is_of(node_of(self, path))
		if is and (is.press or is.on_drag or is.text_field or is.on_pointer_leave or is.is_disabled) then return path, is end
	end
	return nil, nil
end

-- p.x, p.y: in coordinates of the UI. Returns whether node handled it.
local function point_at(node, p)
	--: is(node, Optional(tree.Node))
	--: is(p, controls.PointerInput)
	--: returns(Boolean)
	local is = is_of(node)
	local point = is and is.on_pointer_input
	if not node or not is or not point or is.is_disabled then return false end
	local x, y = tree.place_in(node, p.x, p.y)
	p.x, p.y, p.element_width, p.element_height = x - node.sx, y - node.sy, node.w, node.h
	return point(p)
end

local function pointing_of(what, x, y, button, how, count, dx, dy)
	--: is(what, controls.PointerInputType); is(x, Number); is(y, Number); is(button, Optional(String)); is(how, Optional(How))
	--: is(count, Number); is(dx, Number); is(dy, Number)
	--: returns(controls.PointerInput)
	return { discriminator = what, button = button, x = x, y = y, element_width = 0, element_height = 0, scroll_dx = dx, scroll_dy = dy, press_count = count, is_shift_pressed = how ~= nil and how.shift, is_ctrl_pressed = how ~= nil and how.ctrl, device = how and how.device or "mouse" }
end

-- The innermost element that takes raw pointer events, unless an element inside of it handles presses.
local function pointed(self, nodes)
	--: is(self, Input)
	--: is(nodes, List(tree.Node))
	--: returns(Optional(tree.Node))
	for _, node in ipairs(nodes) do
		local is = is_of(node)
		if is and is.on_pointer_input then return node end
		if node.el.discriminator == "view" or is and (is.press or is.on_drag or is.text_field or is.wheel_scroll_bar) then return nil end
	end
	return nil
end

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
			-- The innermost element that the pointer is still over, including parts that extend beyond its bounds.
			local here = {}
			--: is(here, Map(String, Boolean))
			for _, node in ipairs(self:list_nodes_at(self.x, self.y)) do here[node.path] = true end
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
		for _, node in ipairs(self:list_nodes_at(self.x, self.y)) do paths[#paths + 1] = node.path end
		hovered, over = pressable(self, paths), paths[1]
	end
	if hovered == hub.hovered and pressed == hub.pressed and over == self.over and held == self.held then return false end
	self.over, self.held = over, held
	local was = hub.hovered ~= hovered and is_of(node_of(self, hub.hovered)) or nil
	self.ui:point(hovered, pressed, over, held)
	if was and was.on_pointer_leave then was.on_pointer_leave() end
	return true
end

local function drag(node, x, y, start, how, ends)
	--: is(how, How)
	--: is(node, Optional(tree.Node))
	--: is(x, Number)
	--: is(y, Number)
	--: is(start, Boolean)
	--: is(ends, Optional(Boolean))
	--: returns()
	local is = is_of(node)
	local to = is and is.on_drag
	if not node or not to then return end
	x, y = tree.place_in(node, x, y)
	to({ x = x - node.sx, y = y - node.sy, element_width = node.w, element_height = node.h, is_start = start, is_end = ends or false, is_ctrl_pressed = how.ctrl, device = how.device })
end

-- Several events can arrive between two frames. Each has to see the UI as updated by the previous one.
local function catch_up(self)
	--: is(self, Input)
	--: returns()
	self.ui:update()
end

local function press_field(node, field, x, y, count, extend, adds)
	--: is(node, tree.Node)
	--: is(field, fields.Field)
	--: is(x, Number)
	--: is(y, Number)
	--: is(count, Number)
	--: is(extend, Boolean)
	--: returns()
	x, y = tree.place_in(node, x, y)
	local opens = count == 2 and not extend and not field.edited_text.can_change and field.try_begin_editing
	if opens then
		typing.get_editor(field):press(x - node.sx + tree.slide_of(node), y - node.sy, "char", false, false)
		if opens() then return field:touched() end
	end
	typing.get_editor(field):press(x - node.sx + tree.slide_of(node), y - node.sy, count == 2 and "word" or count > 2 and "paragraph" or "char", extend, adds)
	field:touched()
end

-- Whether there is selected text at this position.
local function is_on_selected(node, field, x, y)
	--: is(node, tree.Node)
	--: is(field, fields.Field)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Boolean)
	local from, to = field.edited_text:selection()
	if from == to or field.edited_text.password then return false end
	x, y = tree.place_in(node, x, y)
	local own = x - node.sx + tree.slide_of(node)
	if typing.get_editor(field):is_in_base(own) then return false end
	local at = typing.get_editor(field):position_at(own, y - node.sy)
	return at >= from and at < to
end

-- Notifies the groups above the others that something outside of them was pressed, newest first. Returns whether the press should be processed further.
local function leave_tops(self, x, y)
	--: is(self, Input)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Boolean)
	local tops = {}
	--: is(tops, List(tree.Node))
	for i, top in ipairs(self.ui.hub.tops) do tops[i] = top end
	for i = #tops, 1, -1 do
		local top = tops[i]
		local above = top and top.parent and top.y ~= -huge and tree.above_of(top.el)
		if top and above then
			local nodes = {}
			--: is(nodes, List(tree.Node))
			hits(top, x, y, nodes)
			if #nodes > 0 then return true end
			if tree.blocks(top) then
				local away = above.on_outside_press
				local goes_on = away and away()
				catch_up(self)
				if not goes_on then return false end
			end
		end
	end
	return true
end

-- Requests a menu at x, y in the UI from the innermost element that has one.
local function ask_menu(node, x, y, device)
	--: is(node, Optional(tree.Node))
	--: is(x, Number)
	--: is(y, Number)
	--: is(device, String)
	--: returns(Boolean)
	while node do
		local is = node.el.control
		local context = is and is.open_context_menu
		if context and is and not is.is_disabled then
			local at_x, at_y = tree.place_in(node, x, y)
			context({ x = at_x - node.sx, y = at_y - node.sy, element_width = node.w, element_height = node.h, press_count = 1, is_shift_pressed = false, is_ctrl_pressed = false, device = device })
			return true
		end
		if tree.above_of(node.el) then return false end
		node = node.parent
	end
	return false
end

local function pannable(self, nodes)
	--: is(self, Input); is(nodes, List(tree.Node))
	--: returns(Boolean)
	for _, node in ipairs(nodes) do
		local is = node.el.control
		local can = is and is.can_pan
		if is and is.pan_by and (not can or can()) or node.el.discriminator == "view" then return true end
	end
	return false
end

function Input:pans(is_on)
	--: is(is_on, Boolean)
	--: returns(Boolean)
	catch_up(self)
	if is_on then
		if not self.inside or self.gesture or self.pointing or not pannable(self, self:list_nodes_at(self.x, self.y)) then return false end
		self.panning = { is_used = false }
		self:hover()
		return true
	end
	local was = self.panning
	self.panning = nil
	self:hover()
	return was ~= nil and was.is_used
end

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
	local under = self:list_nodes_at(x, y)
	for _, node in ipairs(under) do paths[#paths + 1] = node.path end
	local panning = self.panning
	if panning and button == "left" and how.device ~= "touch" and pannable(self, under) then
		panning.is_used, self.panned = true, { paths = paths, x = x, y = y }
		return
	end
	local again = now >= self.last_at and now - self.last_at < AGAIN_MS and abs(x - self.last_x) < 4 and abs(y - self.last_y) < 4
	local count, taker = again and self.last_count + 1 or 1, pointed(self, under)
	if taker and not self.pointing and point_at(taker, pointing_of("press", x, y, button, how, count, 0, 0)) then
		self.last_count, self.last_at, self.last_x, self.last_y = count, now, x, y
		local held = { path = taker.path, button = button, how = how }
		--: is(held, Held)
		self.pointing = held
		if taker.el.control and taker.el.control.is_focusable then self.ui:set_focus(taker.path, false) end
		return true
	end
	if button == "middle" then
		local path, is = pressable(self, paths)
		local node = node_of(self, path)
		local field, paste = is and is.text_field, is and is.paste_text
		if path and node and field and paste then
			self.ui:set_focus(path, false)
			press_field(node, field, x, y, 1, false)
			self.clipboard.get("primary", function(text)
				if text then paste(text) end
			end)
		end
		return
	end
	if button == "right" then return ask_menu(self:list_nodes_at(x, y)[1], x, y, how.device) end
	if button ~= "left" then return end
	self.last_count = count
	self.last_at, self.last_x, self.last_y = now, x, y
	local pressed = node_of(self, (pressable(self, paths)))
	local before = pressed and tree.laid(pressed)
	for _, path in ipairs(paths) do
		local is = is_of(node_of(self, path))
		if is and is.should_preserve_focus then break end
		if is and is.is_focusable and not is.is_disabled then
			self.ui:set_focus(path, false)
			break
		end
	end
	local path, is = pressable(self, paths)
	local node = node_of(self, path)
	local field = is and is.text_field
	local lifts = node and field and self.dragged and self.last_count == 1 and not how.shift and is_on_selected(node, field, x, y)
	if node and field and not lifts then press_field(node, field, x, y, self.last_count, how.shift, how.alt) end
	local new = { painting = nil, framing = nil, lifting = lifts and path or nil, how = how, x = x, y = y, last_y = y, paths = paths, selecting = nil, scrolling = nil,
		dragging = is and is.on_drag and not is.press and not is.is_disabled and path or nil, over = false,
		count = self.last_count, was = before, at = nil, is_loose = false }
	--: is(new, Gesture)
	self.gesture = new
	local gesture = self.gesture
	if gesture.dragging then drag(node, x, y, true, how) end
	catch_up(self)
	local now = node_of(self, path)
	gesture.at = now and tree.laid(now)
	while now do
		gesture.is_loose = gesture.is_loose or now.seen ~= nil
		now = now.parent
	end
	self:hover()
end

-- Painting a value --------------------------------------------------------------------------
--
-- A press on an element that holds a yes or no (controls.Is' set) that is dragged on is a stroke: the element gets the value that the press would give it, at once, and so does every one like it
-- that the pointer crosses from then on, if it has the other value. Those like it are the elements that have its place in a sibling of an element around it: the others in its group, which are its
-- own siblings, or the same control in the other rows of its list, which are in the siblings of its row. Only elements with a key count as being around it, as only they are part of a path.
-- Which of these it is, is settled by the first one that the pointer reaches, the innermost first. The pointer needn't be on the control itself: its row counts, which is that sibling, and where
-- no other row is beside it, all that is beside it in what the rows are in. One that stands for several values ("mixed") is left alone, as `set` couldn't put it back.
-- Escape puts everything back (Input:give_up). What keeps undo steps hears of the stroke through ui.persistent_state's stroke.

--: Row = { path = String, x = Number, y = Number, w = Number, h = Number }

local function paintable(node)
	--: is(node, Optional(tree.Node))
	--: returns(Optional(controls.ControlProperties))
	local is = is_of(node)
	if is and is.set_checked and is.press and not is.is_disabled and (is.checked_state == "true" or is.checked_state == "false") then return is end
	return nil
end

-- The nearest element with a key around node; nil beyond a group that is above the others.
local function named_above(node)
	--: is(node, tree.Node)
	--: returns(Optional(tree.Node))
	if tree.above_of(node.el) then return nil end
	local one = node.parent
	while one and one.path ~= one.name do
		if tree.above_of(one.el) then return nil end
		one = one.parent
	end
	return one
end

local function add_named(node, nodes)
	--: is(node, tree.Node); is(nodes, List(tree.Node))
	--: returns()
	for _, child in ipairs(node.nodes) do
		if child.path == child.name then nodes[#nodes + 1] = child else add_named(child, nodes) end
	end
end

-- Whether the line from x0, y0 to x1, y1 touches the box (Liang–Barsky).
local function crosses(x0, y0, x1, y1, x, y, w, h)
	--: is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number); is(x, Number); is(y, Number); is(w, Number); is(h, Number)
	--: returns(Boolean)
	local from, to, dx, dy = 0, 1, x1 - x0, y1 - y0
	local function cut(p, q)
		--: is(p, Number); is(q, Number)
		--: returns(Boolean)
		if p == 0 then return q >= 0 end
		local t = q / p
		if p < 0 then from = max(from, t) else to = min(to, t) end
		return from <= to
	end
	return cut(-dx, x0 - x) and cut(dx, x + w - x0) and cut(-dy, y0 - y) and cut(dy, y + h - y0)
end

-- The elements like the pressed one in the siblings of `row` in `within` that the pointer has crossed on its way from x0, y0 to x1, y1. rest: the path of the pressed one from its row on.
local function crossed(self, within, row, rest, x0, y0, x1, y1)
	--: is(self, Input); is(within, tree.Node); is(row, tree.Node); is(rest, String); is(x0, Number); is(y0, Number); is(x1, Number)
	--: is(y1, Number)
	--: returns(List(String))
	local rows, siblings, out = {}, {}, {} --: is(rows, List(Row)); is(siblings, List(tree.Node)); is(out, List(String))
	add_named(within, siblings)
	local own = nil --: is(own, Optional(Row))
	for _, child in ipairs(siblings) do
		local node = rest == "" and child or node_of(self, child.path .. rest)
		if child.sx ~= -huge and tree.laid(child) and (child == row or paintable(node)) then
			local x, y, w, h = tree.box_of(child)
			-- Only what is seen of it.
			local around = child.parent
			while around and around ~= within.parent do
				if tree.clips(around.el) and around.sx ~= -huge then
					local ax, ay, aw, ah = tree.box_of(around)
					local right, bottom = min(x + w, ax + aw), min(y + h, ay + ah)
					x, y = max(x, ax), max(y, ay)
					w, h = right - x, bottom - y
				end
				around = around.parent
			end
			local one = { path = node and node.path or "", x = x, y = y, w = w, h = h } --: is(one, Row)
			if child == row then own = one elseif w > 0 and h > 0 then rows[#rows + 1] = one end
		end
	end
	local left, _, width = tree.box_of(within)
	local top, bottom = min(y0, y1), max(y0, y1)
	for _, one in ipairs(rows) do
		if one.y <= bottom and one.y + one.h >= top then
			local x, w = left, width
			-- With another row beside it, only the row itself counts.
			if own and own.y < one.y + one.h and own.y + own.h > one.y then x, w = one.x, one.w end
			for _, other_row in ipairs(rows) do
				if w ~= width then break end
				if other_row ~= one and other_row.y < one.y + one.h and other_row.y + other_row.h > one.y then x, w = one.x, one.w end
			end
			if crosses(x0, y0, x1, y1, x, one.y, w, one.h) then out[#out + 1] = one.path end
		end
	end
	return out
end

-- Begins a stroke at the pressed element, if that holds a yes or no. Whether it did.
local function begin_stroke(self, gesture, path)
	--: is(self, Input); is(gesture, Gesture); is(path, Optional(String))
	--: returns(Boolean)
	local node, hub = node_of(self, path), self.ui.hub
	local is = paintable(node)
	local set = is and is.set_checked
	if not path or not node or not is or not set or node.path ~= node.name then return false end
	local kept = hub.kept
	local stroke = function(how) kept:set_stroke_phase(how) end --: is(stroke, Function({ controls.StrokePhase }, {}))
	local around = node --: is(around, Optional(tree.Node))
	while around do
		local guest = hub.guests[around.path]
		local own = guest and guest.set_stroke_phase
		if own then
			stroke = own
			break
		end
		around = around.parent
	end
	local so = is.checked_state ~= "true"
	gesture.painting = { path = path, so = so, within = nil, rest = "", x = gesture.x, y = gesture.y, was = { [path] = is.checked_state or "" }, order = { path }, stroke = stroke }
	stroke("started")
	set(so)
	self.ui:answer()
	return true
end

local function end_stroke(self, gesture)
	--: is(self, Input); is(gesture, Gesture)
	--: returns()
	local painting = gesture.painting
	gesture.painting, gesture.over = nil, true
	if painting then painting.stroke("finished") end
	self.ui:answer()
end

-- The pointer has moved to x, y during a stroke.
local function paint_to(self, gesture, painting, x, y)
	--: is(self, Input); is(gesture, Gesture); is(painting, Painting); is(x, Number); is(y, Number)
	--: returns()
	catch_up(self)
	local x0, y0, first, within = painting.x, painting.y, node_of(self, painting.path), painting.within
	painting.x, painting.y = x, y
	if not first then return end_stroke(self, gesture) end
	local hit = {} --: is(hit, List(String))
	if within then
		local all, row = node_of(self, within), first --: is(row, Optional(tree.Node))
		while row and all and named_above(row) ~= all do row = named_above(row) end
		if not all or not row then return end_stroke(self, gesture) end
		hit = crossed(self, all, row, painting.rest, x0, y0, x, y)
	else
		local row = first
		local all = named_above(row)
		while all do
			local rest = painting.path:sub(#row.path + 1)
			hit = crossed(self, all, row, rest, x0, y0, x, y)
			if #hit > 0 then
				painting.within, painting.rest = all.path, rest
				break
			end
			row, all = all, named_above(all)
		end
	end
	local so = tostring(painting.so)
	for _, path in ipairs(hit) do
		local is = paintable(node_of(self, path))
		local set = is and is.set_checked
		if is and set and is.checked_state ~= so then
			if not painting.was[path] then painting.was[path], painting.order[#painting.order + 1] = is.checked_state or "", path end
			set(painting.so)
			self.ui:answer()
			catch_up(self)
		end
	end
end

local function claim(self, gesture, x, y)
	--: is(self, Input)
	--: is(gesture, Gesture)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	local touch, dragged = gesture.how.device == "touch", self.dragged
	local lifted, lifting = node_of(self, gesture.lifting), gesture.lifting
	local field = lifted and lifted.el.control and lifted.el.control.text_field
	if lifting and lifted and field and dragged then
		gesture.lifting = nil
		local what = { text = field.edited_text:selected_text(), paths = gesture.paths }
		--: is(what, Dragged)
		if dragged(what) then
			self.gesture, self.lifted = nil, { path = lifting, version = field:version() }
			return
		end
		press_field(lifted, field, gesture.x, gesture.y, 1, false)
	end
	for _, path in ipairs(gesture.paths) do
		local node = node_of(self, path)
		local is = is_of(node)
		if is and is.text_field and not touch then
			gesture.selecting = path
			return
		elseif node and node.el.discriminator == "view" and touch and abs(y - gesture.y) > abs(x - gesture.x) then
			gesture.scrolling = path
			return
		end
	end
	local path, is = pressable(self, gesture.paths)
	-- Beside what an item shows, a drag is one from between the items, where those reach across their view (controls.Frame's in_items).
	local pressed = node_of(self, path)
	local item = pressed and pressed.parent
	if item and item.el.discriminator == "part" then item = item.parent end
	local view_is = is_of(item)
	local view_frame = view_is and view_is.selection_frame
	if pressed and item and item.el.discriminator == "view" and view_is and view_frame and view_frame.can_start_in_items and not touch and not tree.has_at(pressed, gesture.x) then path, is = item.path, view_is end
	local frame, can, what = is and is.selection_frame, is and is.can_drag, { text = nil, paths = gesture.paths }
	--: is(what, Dragged)
	if is and is.on_drag and not is.is_disabled and not (can and not can()) then
		gesture.dragging = path
		drag(node_of(self, path), gesture.x, gesture.y, true, gesture.how)
	elseif begin_stroke(self, gesture, path) then
		catch_up(self)
	elseif path and frame and not touch and frame.should_start(gesture.how.ctrl and "ctrl+" or gesture.how.shift and "shift+" or "") then
		gesture.framing = { path = path, x = gesture.x, y = gesture.y, boxes = {}, has = {}, timer = nil }
		frame.on_keys_changed({}, true)
	elseif dragged and not touch and dragged(what) then
		self.gesture = nil
	end
end

-- How far beyond the edge of a view a frame scrolls it, and how often (ms).
local FRAME_EDGE, FRAME_EVERY = 24, 16

local function end_frame(self, framing)
	--: is(self, Input); is(framing, Framing)
	--: returns()
	local node, timer = node_of(self, framing.path), framing.timer
	if timer then self.ui.hub.kept:get_timer_queue():cancel_timer(timer) end
	framing.timer = nil
	if node then tree.show_frame(node, nil, 0, 0, 0, 0) end
end
local function frame_to(self, framing)
	--: is(self, Input); is(framing, Framing)
	--: returns()
	catch_up(self)
	local node = node_of(self, framing.path)
	local is, seen, x, y = is_of(node), node and node.seen, self.x, self.y
	local frame = is and is.selection_frame
	if not node or not seen or not frame then return end
	local boxes, moved = {}, false --: is(boxes, Map(String, controls.Box)); is(moved, Boolean)
	for key, item in pairs(seen.items) do
		local at = tree.laid(item)
		if at then
			local before = framing.boxes[key]
			if before and not moved then framing.x, framing.y, moved = framing.x + at.x - before.x, framing.y + at.y - before.y, true end
			boxes[key] = at
		end
	end
	framing.boxes = boxes
	local left, top, right, bottom = min(framing.x, x), min(framing.y, y), max(framing.x, x), max(framing.y, y)
	for key, box in pairs(boxes) do framing.has[key] = box.x < right and box.x + box.width > left and box.y < bottom and box.y + box.height > top or nil end
	tree.show_frame(node, frame, framing.x, framing.y, x, y)
	local keys = {} --: is(keys, List(String))
	for key in pairs(framing.has) do keys[#keys + 1] = key end
	frame.on_keys_changed(keys, false)
	local beyond = y < node.sy + FRAME_EDGE and y - node.sy - FRAME_EDGE or y > node.sy + node.h - FRAME_EDGE and y - node.sy - node.h + FRAME_EDGE or 0
	if beyond ~= 0 and not framing.timer then
		framing.timer = self.ui.hub.kept:get_timer_queue():schedule_after(FRAME_EVERY, function()
			framing.timer = nil
			if self.ui:scroll(framing.path, max(-60, min(60, beyond / 2))) then frame_to(self, framing) end
		end)
	end
end

function Input:move(x, y)
	--: is(x, Number)
	--: is(y, Number)
	self.x, self.y = x, y
	local gesture, pointing, panned = self.gesture, self.pointing, self.panned
	if panned then
		local dx, dy = x - panned.x, y - panned.y
		panned.x, panned.y = x, y
		catch_up(self)
		for _, path in ipairs(panned.paths) do
			local node = node_of(self, path)
			local is = is_of(node)
			if is and is.pan_by then return is.pan_by(dx, dy) end
			if node and node.el.discriminator == "view" and self.ui:scroll(path, -dy, -dx) then return end
		end
		return
	end
	if pointing then
		point_at(node_of(self, pointing.path), pointing_of("move", x, y, pointing.button, pointing.how, 0, 0, 0))
		return
	end
	if not gesture then
		self.inside = true
		point_at(pointed(self, self:list_nodes_at(x, y)), pointing_of("move", x, y, nil, nil, 0, 0, 0))
		local before = self.ui.hub.hovered
		self:hover()
		local is = is_of(node_of(self, self.ui.hub.hovered))
		local entered = is and is.on_pointer_enter
		if entered then
			local above = {}
			--: is(above, List(controls.Box))
			for i, node in ipairs(self.ui.hub.tops) do
				local left, top, w, h = tree.box_of(node)
				above[i] = { x = left, y = top, width = w, height = h }
			end
			local node, in_x, in_y = node_of(self, self.ui.hub.hovered), x, y
			if node then
				in_x, in_y = tree.place_in(node, x, y)
				in_x, in_y = in_x - node.sx, in_y - node.sy
				if is and is.text_field then in_x = in_x + tree.slide_of(node) end
			end
			entered({ x = x, y = y, element_x = in_x, element_y = in_y, open_overlay_boxes = above, was_over_element = self.ui.hub.hovered == before })
		end
		return
	end
	if gesture.over then return end
	catch_up(self)
	if not gesture.selecting and not gesture.scrolling and not gesture.dragging and not gesture.framing and not gesture.painting
		and max(abs(x - gesture.x), abs(y - gesture.y)) >= (SLOP[gesture.how.device] or 4) then
		claim(self, gesture, x, y)
		-- Once the system handles the drag, this UI ignores it.
		if not self.gesture then return self:leave() end
	end
	if gesture.framing then return frame_to(self, gesture.framing) end
	local painting = gesture.painting
	if painting then
		paint_to(self, gesture, painting, x, y)
		return self:hover()
	end
	if gesture.dragging then
		drag(node_of(self, gesture.dragging), x, y, false, gesture.how)
		self:hover()
		return
	end
	local scrolling, node = gesture.scrolling, node_of(self, gesture.selecting)
	local is = is_of(node)
	local field = is and is.text_field
	if scrolling then
		self.ui:scroll(scrolling, gesture.last_y - y)
	elseif node and field then
		local at_x, at_y = tree.place_in(node, x, y)
		typing.get_editor(field):drag(at_x - node.sx + tree.slide_of(node), at_y - node.sy)
		field:touched()
	elseif gesture.selecting then
		gesture.over = true
	end
	gesture.last_y = y
	self:hover()
end

-- button: nil for the left one or a finger.
function Input:up(x, y, button)
	--: is(x, Number)
	--: is(y, Number)
	--: is(button, Optional(String))
	catch_up(self)
	if self.panned and (button or "left") == "left" then
		self.panned = nil
		return self:hover()
	end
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
	if gesture and gesture.framing then
		end_frame(self, gesture.framing)
		return self:hover()
	end
	if gesture and gesture.painting then end_stroke(self, gesture) end
	if gesture and gesture.dragging and not gesture.over then drag(node_of(self, gesture.dragging), x, y, false, gesture.how, true) end
	if not gesture or gesture.over or gesture.scrolling or gesture.dragging then
		self:hover()
		return
	end
	local path, is = pressable(self, gesture.paths)
	local node, press, copy = node_of(self, path), is and is.press, is and is.get_copied_text
	if is and is.text_field then
		if node and gesture.lifting then press_field(node, is.text_field, x, y, 1, false) end
		local text = copy and copy(false)
		if text then self.clipboard.set("primary", text) end
	elseif node and is and press and not is.is_disabled and holds(node, gesture, x, y) then
		-- If released elsewhere, nothing is pressed.
		local at_x, at_y = tree.place_in(node, x, y)
		press({ x = at_x - node.sx, y = at_y - node.sy, element_width = node.w, element_height = node.h, press_count = gesture.count, is_shift_pressed = gesture.how.shift,
			is_ctrl_pressed = gesture.how.ctrl, device = gesture.how.device })
		self.ui:answer()
	end
	self:hover()
end

-- The system canceled the gesture.
function Input:cancel()
	local pointing, gesture = self.pointing, self.gesture
	if gesture and gesture.framing then end_frame(self, gesture.framing) end
	if gesture and gesture.painting then end_stroke(self, gesture) end
	self.gesture, self.pointing, self.panned = nil, nil, nil
	-- An element that got the press would otherwise wait for its release.
	if pointing then point_at(node_of(self, pointing.path), pointing_of("release", self.x, self.y, pointing.button, pointing.how, 0, 0, 0)) end
	self:hover()
end

-- The pointer's shape: that of the innermost element that takes a press there. What began in it, such as selecting text, keeps the element's own.
function Input:cursor()
	--: returns(String)
	if self.panned then return "grabbing" elseif self.panning then return "grab" end
	local node = node_of(self, self.ui.hub.hovered)
	local is = is_of(node)
	if not node or not is then return "default" end
	local at, own = is.find_cursor_shape_at, is.cursor_shape or is.text_field and "text" or "default"
	local gesture = self.gesture
	if not at or gesture and gesture.selecting then return own end
	local x, y = tree.place_in(node, self.x, self.y)
	return at(x - node.sx + (is.text_field and tree.slide_of(node) or 0), y - node.sy) or own
end

function Input:leave()
	self.inside = false
	self:hover()
end

-- Whether the view there handles zooming with Ctrl+wheel itself.
function Input:zooms(x, y)
	--: is(x, Number); is(y, Number)
	--: returns(Boolean)
	catch_up(self)
	for _, node in ipairs(self:list_nodes_at(x, y)) do
		local is = node.el.control
		if is and is.zoom_at then return true end
	end
	return false
end

function Input:wheel(x, y, dy, dx, ctrl)
	--: is(x, Number)
	--: is(y, Number)
	--: is(dy, Number)
	--: is(dx, Optional(Number))
	--: is(ctrl, Optional(Boolean))
	catch_up(self)
	if ctrl then
		for _, node in ipairs(self:list_nodes_at(x, y)) do
			local is = node.el.control
			local zoom = is and is.zoom_at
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
	for _, node in ipairs(self:list_nodes_at(x, y)) do
		if point_at(node, pointing_of("wheel", x, y, nil, nil, 0, dx or 0, dy)) then
			self.scroll_path, self.scroll_at = node.path, now
			return true
		end
		local is = node.el.control
		local bar = is and is.wheel_scroll_bar
		local view = node.el.discriminator == "view" and node.path or bar and bar.view_path
		if view and self.ui:scroll(view, dy, dx) then
			self.scroll_path, self.scroll_at = view, now
			return true
		end
	end
	return false
end

-- Keys and focus --------------------------------------------------------------------------

-- Moves the focus to the next or previous focusable element, in the order of the description. Also works if the current one has been
-- disabled in the meantime.
function Input:tab(back)
	--: is(back, Boolean)
	--: returns()
	-- The key may already have closed something.
	catch_up(self)
	local found, focus = {}, self.ui.hub.focus
	--: is(found, List(String))
	tree.collect_tab_stops(self.ui:blocking() or self.ui.root, found, focus)
	if #found == 0 then return end
	local at = back and 1 or 0
	for i, path in ipairs(found) do
		if path == focus then at = i end
	end
	at = at + (back and -1 or 1)
	self.ui:set_focus(found[(at - 1) % #found + 1], true)
end

-- Whether the key is for cut, copy or paste: Ctrl with X, C or V, or the older equivalents.
local function common_of(e)
	--: is(e, controls.Key)
	--: returns(Boolean, Boolean, Boolean)
	local ctrl, shift, key = e.is_ctrl_pressed and not e.is_alt_pressed and not e.is_super_pressed, e.is_shift_pressed, e.key_name
	return ctrl and key == "x" or shift and key == "delete", ctrl and (key == "c" or key == "insert"), ctrl and key == "v" or shift and key == "insert"
end

local function common_key(self, e)
	--: is(self, Input)
	--: is(e, controls.Key)
	--: returns(Boolean)
	local cut, copy, paste = common_of(e)
	if not cut and not copy and not paste then return false end
	local node = node_of(self, self.ui.hub.focus)
	while node do
		local is = node.el.control
		local give, take, offers, takes = is and is.get_copied_text, is and is.paste_text, is and is.create_data_source, is and is.paste_data_offer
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

-- Pastes `given` instead of what is on the clipboard, where the focus is. Whether something there takes it.
function Input:paste(given)
	--: is(given, selections.DataOffer)
	--: returns(Boolean)
	local node = node_of(self, self.ui.hub.focus)
	while node do
		local is = node.el.control
		local takes, take = is and is.paste_data_offer, is and is.paste_text
		if takes then
			takes(given)
			return true
		elseif take and selections.find_text_type(given.types) then
			selections.read_text(given, function(text) if text then take(text) end end)
			return true
		end
		if tree.above_of(node.el) then return false end
		node = node.parent
	end
	return false
end

-- The text there that something can be dropped into, and where.
local function drop_spot(self, x, y)
	--: is(self, Input); is(x, Number); is(y, Number)
	--: returns(Optional(tree.Node), Optional(fields.Field), Number)
	local paths = {} --: is(paths, List(String))
	for i, node in ipairs(self:list_nodes_at(x, y)) do paths[i] = node.path end
	local path, is = pressable(self, paths)
	local node, field = node_of(self, path), is and is.text_field
	if not node or not is or not field or not is.paste_text or not field.edited_text.can_change then return nil, nil, 0 end
	local at_x, at_y = tree.place_in(node, x, y)
	local own = at_x - node.sx + tree.slide_of(node)
	if typing.get_editor(field):is_in_base(own) then return nil, nil, 0 end
	return node, field, (typing.get_editor(field):position_at(own, at_y - node.sy))
end

-- Something is held over what is here: shows where it would be inserted, if that is a text and it has a text. Returns as which type.
function Input:hold(x, y, given)
	--: is(x, Number); is(y, Number); is(given, selections.DataOffer)
	--: returns(Optional(String))
	local as = selections.find_text_type(given.types)
	local node, _, at = nil, nil, 0 --: is(node, Optional(tree.Node))
	if as then node, _, at = drop_spot(self, x, y) end
	local before = node_of(self, self.dropping)
	if before and before ~= node then tree.show_drop(before, nil) end
	self.dropping = node and node.path or nil
	if not node then return nil end
	tree.show_drop(node, at)
	return as
end

-- It isn't held here any more.
function Input:let_go()
	local before = node_of(self, self.dropping)
	if before then tree.show_drop(before, nil) end
	self.dropping = nil
end

-- Inserts what is dropped into the text there. What comes from the same text is moved.
function Input:drop(x, y, given)
	--: is(x, Number); is(y, Number); is(given, selections.DataOffer)
	--: returns()
	local node, field, at = drop_spot(self, x, y)
	local lifted = self.lifted
	self.lifted = nil
	self:let_go()
	if not node or not field then return given.finish_reading() end
	local paste = node.el.control and node.el.control.paste_text
	self.ui:set_focus(node.path, false)
	if lifted and lifted.path == node.path and field:is_at(lifted.version) then
		field.edited_text:move(at)
		field:touched()
		return given.finish_reading()
	end
	field.edited_text:select(at, at)
	field:touched()
	selections.read_text(given, function(text)
		given.finish_reading()
		if text and paste then paste(text) end
	end)
end

-- How many items key moves by, if node is a view whose arrangement supports that key.
-- active: nil for the item that was active when it was last drawn.
local function steps(node, key, rtl, active)
	--: is(node, tree.Node)
	--: is(key, Optional(String))
	--: is(rtl, Boolean)
	--: is(active, Optional(String))
	local el, seen, is = node.el, node.seen, node.el.control
	local field = is and is.text_field
	if field and field.edited_text.multiline then
		local line, view = typing.get_editor(field).layout.lines[1], node.parent
		while view and not view.seen do view = view.parent end
		local page = view and line and max(1, floor(view.h / line.height) - 1) or 1
		return key == "up" and -1 or key == "down" and 1 or key == "page_up" and -page or key == "page_down" and page or nil
	end
	if el.discriminator ~= "view" or not seen or not key then return nil end
	active = active or is and is.active_item_key
	return el.scrolling_layout.find_item_delta_for_key(key, { width = node.w, height = node.h, is_right_to_left = rtl }, max(1, seen.last - seen.first),
		active and el.item_source.find_index_of(active) or 0, el.item_source.count_items())
end

-- The outermost element that has an `is`.
local function outermost(node)
	--: is(node, tree.Node)
	--: returns(Optional(tree.Node))
	if node.el.control then return node end
	for _, child in ipairs(node.nodes) do
		local found = outermost(child)
		if found then return found end
	end
	return nil
end

-- In logical pixels, or 1 for almost a full view.
local SCROLLS = { up = -40, down = 40, page_up = -1, page_down = 1 }
--: is(SCROLLS, Map(String, Number))
local ACROSS = { left = -40, right = 40 }
--: is(ACROSS, Map(String, Number))

-- Passes the key from the focused element outward until it's handled. Without a focus, only the outermost element gets it, like the body of a
-- web page.
local function hand_on(self, e)
	--: is(self, Input)
	--: is(e, controls.Key)
	--: returns(Boolean)
	catch_up(self)
	local is_kept = self:keeps(e)
	if not is_kept and common_key(self, e) then return true end
	local top, node = self.ui:blocking(), node_of(self, self.ui.hub.focus)
	if not node or top and not tree.lies_inside(node, top) then
		node = outermost(top or self.ui.root)
		-- Tab only moves the focus into a text at first.
		local is = is_of(node)
		if is and is.text_field and e.key_name == "tab" then node = nil end
	end
	if node and not is_kept and (e.key_name == "menu" or e.key_name == "f10" and e.is_shift_pressed) and not e.is_repeat then
		-- Opens the menu below the active item or the focused element.
		local is, items = node.el.control, node.seen and node.seen.items
		local item = is and is.active_item_key and items and items[is.active_item_key] or node
		while not item.el.control and #item.nodes == 1 do item = item.nodes[1] or item end
		local x, y, _, h = tree.box_of(item)
		if ask_menu(item, x, y + h, "keyboard") then return true end
	end
	while node do
		local is = node.el.control
		local key = is and is.on_key
		local path = node.path
		e.item_delta = steps(node, e.key_name, self.ui.hub.person.is_right_to_left, nil)
		e.compute_item_delta_from = e.item_delta and function(active)
			local now = node_of(self, path)
			return now and steps(now, e.key_name, self.ui.hub.person.is_right_to_left, active)
		end or nil
		if key and is and not is.is_disabled and key(e) then return true end
		local view = node.el.discriminator == "view" and node or node_of(self, is and is.key_scroll_bar and is.key_scroll_bar.view_path)
		if view and not e.is_ctrl_pressed and not e.is_alt_pressed and not e.is_super_pressed then
			-- As in browsers, keys that no element handles scroll the view.
			local by = SCROLLS[e.key_name or ""]
			if by and self.ui:scroll(view.path, by * (abs(by) == 1 and view.h * 0.9 or 1)) then return true end
			local across = ACROSS[e.key_name or ""]
			if across and self.ui:scroll(view.path, 0, across) then return true end
		end
		if node.el.discriminator == "group" and node.el.should_block_key_propagation then break end
		node = node.parent
	end
	local focus = is_of(node_of(self, self.ui.hub.focus))
	if e.key_name == "tab" and (not e.is_ctrl_pressed or focus and focus.should_capture_key) then
		self:tab(e.is_shift_pressed)
		return true
	end
	return false
end

function Input:keeps(e)
	--: is(e, controls.Key)
	--: returns(Boolean)
	local is = is_of(node_of(self, self.ui.hub.focus))
	local keeps = is and is.should_capture_key
	return keeps ~= nil and keeps(e)
end

-- Whether the focused element has its own function for this key, so that it shouldn't be used outside of the window's content: it keeps it, or can copy or paste.
function Input:can_focused_element_handle_key(e)
	--: is(e, controls.Key)
	--: returns(Boolean)
	if self:keeps(e) then return true end
	local is, cut, copy, paste = is_of(node_of(self, self.ui.hub.focus)), common_of(e)
	return is ~= nil and ((cut or copy) and is.get_copied_text ~= nil or paste and is.paste_text ~= nil)
end

-- Gives up a selection frame that is being drawn: what was chosen before it is chosen again. Or a stroke that paints a value: all that it changed is as before. Whether there was one. For Escape,
-- before anything else gets it.
function Input:cancel_selection_frame_or_painting()
	--: returns(Boolean)
	local gesture = self.gesture
	local framing, painting = gesture and gesture.framing, gesture and gesture.painting
	if painting then
		self.gesture = nil
		-- What keeps undo steps takes its own back first; `set` is for what is still different then.
		painting.stroke("canceled")
		catch_up(self)
		for i = #painting.order, 1, -1 do
			local path = painting.order[i] or ""
			local is = paintable(node_of(self, path))
			local set = is and is.set_checked
			if is and set and is.checked_state ~= painting.was[path] then
				set(painting.was[path] == "true")
				self.ui:answer()
				catch_up(self)
			end
		end
		self.ui:answer()
		self:hover()
		return true
	end
	if not framing then return false end
	local is = is_of(node_of(self, framing.path))
	local canceled = is and is.selection_frame and is.selection_frame.on_cancel
	end_frame(self, framing)
	self.gesture = nil
	if canceled then canceled() end
	self.ui:answer()
	return true
end

function Input:key(e)
	--: is(e, controls.Key)
	--: returns(Boolean)
	if e.key_name == "escape" and self:cancel_selection_frame_or_painting() then return true end
	local taken = hand_on(self, e)
	-- Like :focus-visible in browsers: the focus indicator is only shown when the keyboard is used.
	local hub = self.ui.hub
	local focus = hub.focus
	local is = is_of(node_of(self, focus))
	if taken and focus and not hub.by_key and is and not is.text_field then self.ui:set_focus(focus, true) end
	self.ui:answer()
	return taken
end

-- Has to be called for each button press, wherever it is: hides the focus indicator until the keyboard is used again.
function Input:by_pointer()
	local hub = self.ui.hub
	if hub.focus and hub.by_key then self.ui:set_focus(hub.focus, false) end
end

-- Whether the focus is in a text that gets this key before what is bound to it elsewhere: one that is edited gets all of them. One that is only read gets those for copying and pasting, and
-- those that would delete something in it, so that nobody deletes the file by mistake. e: nil: no key.
function Input:types(e)
	--: is(e, Optional(controls.Key))
	--: returns(Boolean)
	local is = is_of(node_of(self, self.ui.hub.focus))
	local field = is and is.text_field
	if not field then return false end
	return field.edited_text.can_change or e ~= nil and (e.key_name == "delete" or e.key_name == "backspace" or self:can_focused_element_handle_key(e))
end

function Input:field()
	local node = node_of(self, self.ui.hub.focus)
	local is = is_of(node)
	if node and is and is.text_field then
		local x, y = tree.box_of(node)
		return is.text_field, x - tree.slide_of(node), y
	end
	return nil, 0, 0
end

M.Input = Input

return M
