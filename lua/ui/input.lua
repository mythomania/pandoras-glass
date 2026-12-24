-- Who gets a press, a scroll and a key.
--
-- A gesture begins when a button or finger goes down, with all that lies under it, from the inside out. The first that
-- claims it has it until it ends, and nobody else hears of it. Selecting text and scrolling by finger claim once the
-- pointer has moved far enough, an element with `drag` at once, a press only when it is let go; so whoever is scrolled was not pressed. What the gesture
-- belongs to is a path and not a node: the UI can be made again in between. If that element is gone, the gesture is over.
--
--   input.new(ui, now_ms, clipboard) -> input; coordinates are logical pixels in the UI
--   input:down(x, y, button, how), input:move(x, y), input:up(x, y), input:cancel(), input:leave()
--   input:wheel(x, y, dy) -> whether something scrolled; input:key(e) -> whether somebody took it
--   input:hover(): after drawing, as another element may lie under the pointer now; -> whether one does
--   input:field() -> the field that has the focus, and where its text starts on the screen; or nil
local elements = require("ui.elements")
local fields = require("ui.field")
local tree = require("ui.tree")

local abs, floor, max, huge = math.abs, math.floor, math.max, math.huge

local M = {}

-- How far a pointer moves before it is a drag, and a finger before it scrolls, in logical pixels.
local SLOP = { mouse = 4, pen = 6, touch = 10 }
--: is(SLOP, Map(String, Number))
local AGAIN_MS, HOLD_SCROLL_MS = 400, 150

-- which: "clipboard" or "primary", the selection that a middle click pastes.
--: Clipboard = { set = Function({ String, String }, {}), get = Function({ String, Function({ Optional(String) }, {}) }, {}) }
--: How = { device = String, shift = Boolean, ctrl = Boolean }

local Input = {}
Input.__index = Input

-- paths: what lay under the pointer, from the inside out. selecting: the field; scrolling: the view; dragging: who has drag.
--: Gesture = { how = How, x = Number, y = Number, last_y = Number, paths = List(String), selecting = Optional(String), scrolling = Optional(String), dragging = Optional(String), over = Boolean, count = Number }

function M.new(ui, now_ms, clipboard)
	--: is(ui, tree.UI)
	--: is(now_ms, Function({}, { Number }))
	--: is(clipboard, Clipboard)
	return setmetatable({ ui = ui, now_ms = now_ms, clipboard = clipboard, gesture = nil, last_at = -huge, last_x = 0,
		last_y = 0, last_count = 0, scroll_path = nil, scroll_at = -huge, inside = false, x = 0, y = 0, over = nil }, Input)
end

local function lies_in(node, x, y)
	--: is(node, tree.Node)
	--: is(x, Number)
	--: is(y, Number)
	-- By where it was drawn last: one hits what one sees.
	return x >= node.sx and y >= node.sy and x < node.sx + node.w and y < node.sy + node.h
end

local function hits(node, x, y, found)
	--: is(node, tree.Node)
	--: is(x, Number)
	--: is(y, Number)
	--: is(found, List(tree.Node))
	if node.sx == -huge or node.y == -huge then return end
	local inside, is_view = lies_in(node, x, y), node.el.kind == "view"
	if is_view and not inside then return end
	for i = #node.nodes, 1, -1 do
		local before, child = #found, node.nodes[i]
		if child and not tree.above_of(child.el) then hits(child, x, y, found) end
		-- What lies behind a sibling that takes something is covered by it.
		if #found > before then break end
	end
	if not inside then return end
	local last = found[#found]
	if tree.is_one(node.el) and not (last and last.el.is) then found[#found + 1] = tree.speaker(node) end
	if node.el.is or is_view or tree.is_felt(node.el) then found[#found + 1] = node end
end
--: is_function(hits, { tree.Node, Number, Number, List(tree.Node) }, {})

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
--: is_function(is_of, { Optional(tree.Node) }, { Optional(elements.Is) })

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
--: is_function(pressable, { Input, List(String) }, { Optional(String), Optional(elements.Is) })

function Input:hover()
	local gesture, hub = self.gesture, self.ui.hub
	local hovered, pressed, over = nil, nil, nil
	--: is(over, Optional(String))
	if gesture and not gesture.over and not gesture.scrolling and not gesture.selecting then
		local path = pressable(self, gesture.paths)
		local node = node_of(self, path)
		if node and (gesture.dragging or lies_in(node, self.x, self.y)) then hovered, pressed, over = path, path, path end
	elseif not gesture and self.inside then
		local paths = {}
		--: is(paths, List(String))
		for _, node in ipairs(self:at(self.x, self.y)) do paths[#paths + 1] = node.path end
		hovered, over = pressable(self, paths), paths[1]
	end
	if hovered == hub.hovered and pressed == hub.pressed and over == self.over then return false end
	self.over = over
	self.ui:point(hovered, pressed, over)
	return true
end

local function drag(node, x, y, start, device)
	--: is(node, Optional(tree.Node))
	--: is(x, Number)
	--: is(y, Number)
	--: is(start, Boolean)
	--: is(device, String)
	local is = is_of(node)
	local to = is and is.drag
	if not node or not to then return end
	to({ x = x - node.sx, y = y - node.sy, w = node.w, h = node.h, start = start, device = device })
end

-- Several events can come between two frames. Each meets the UI as the one before has left it.
local function catch_up(self)
	--: is(self, Input)
	self.ui:update()
end

local function press_field(node, field, x, y, count, extend)
	--: is(node, tree.Node)
	--: is(field, fields.Field)
	--: is(x, Number)
	--: is(y, Number)
	--: is(count, Number)
	--: is(extend, Boolean)
	field.editor:press(x - node.sx + tree.slide_of(node), y - node.sy, count == 2 and "word" or count > 2 and "paragraph" or "char", extend)
	field:touched()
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
			context({ x = x - node.sx, y = y - node.sy, w = node.w, h = node.h, count = 1, shift = false, ctrl = false, device = device })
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
	local now, paths = self.now_ms(), {}
	--: is(paths, List(String))
	self.x, self.y, self.inside = x, y, how.device ~= "touch"
	if not leave_tops(self, x, y) then return end
	for _, node in ipairs(self:at(x, y)) do paths[#paths + 1] = node.path end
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
	if button == "right" then ask_menu(self:at(x, y)[1], x, y, how.device) end
	if button ~= "left" then return end
	local again = now - self.last_at < AGAIN_MS and abs(x - self.last_x) < 4 and abs(y - self.last_y) < 4
	self.last_count = again and self.last_count + 1 or 1
	self.last_at, self.last_x, self.last_y = now, x, y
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
	if node and field then press_field(node, field, x, y, self.last_count, how.shift) end
	local gesture = { how = how, x = x, y = y, last_y = y, paths = paths, selecting = nil, scrolling = nil,
		dragging = is and is.drag and not is.disabled and path or nil, over = false,
		count = self.last_count }
	--: is(gesture, Gesture)
	self.gesture = gesture
	if gesture.dragging then drag(node, x, y, true, how.device) end
	self:hover()
end

local function claim(self, gesture, x, y)
	--: is(self, Input)
	--: is(gesture, Gesture)
	--: is(x, Number)
	--: is(y, Number)
	local touch = gesture.how.device == "touch"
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
end

function Input:move(x, y)
	--: is(x, Number)
	--: is(y, Number)
	self.x, self.y = x, y
	local gesture = self.gesture
	if not gesture then
		self.inside = true
		self:hover()
		local is = is_of(node_of(self, self.ui.hub.hovered))
		if is and is.entered then is.entered() end
		return
	end
	if gesture.over then return end
	catch_up(self)
	if gesture.dragging then
		drag(node_of(self, gesture.dragging), x, y, false, gesture.how.device)
		self:hover()
		return
	end
	if not gesture.selecting and not gesture.scrolling
		and max(abs(x - gesture.x), abs(y - gesture.y)) >= (SLOP[gesture.how.device] or 4) then
		claim(self, gesture, x, y)
	end
	local scrolling, node = gesture.scrolling, node_of(self, gesture.selecting)
	local is = is_of(node)
	local field = is and is.edit
	if scrolling then
		self.ui:scroll(scrolling, gesture.last_y - y)
	elseif node and field then
		field.editor:drag(x - node.sx + tree.slide_of(node), y - node.sy)
		field:touched()
	elseif gesture.selecting then
		gesture.over = true
	end
	gesture.last_y = y
	self:hover()
end

function Input:up(x, y)
	--: is(x, Number)
	--: is(y, Number)
	catch_up(self)
	local gesture = self.gesture
	self.gesture = nil
	if not gesture or gesture.over or gesture.scrolling or gesture.dragging then
		self:hover()
		return
	end
	local path, is = pressable(self, gesture.paths)
	local node, press, copy = node_of(self, path), is and is.press, is and is.copy
	if is and is.edit then
		local text = copy and copy(false)
		if text then self.clipboard.set("primary", text) end
	elseif node and is and press and not is.disabled and lies_in(node, x, y) then
		-- Let go elsewhere, nobody was pressed.
		press({ x = x - node.sx, y = y - node.sy, w = node.w, h = node.h, count = gesture.count, shift = gesture.how.shift,
			ctrl = gesture.how.ctrl, device = gesture.how.device })
	end
	self:hover()
end

-- The system took the gesture away.
function Input:cancel()
	self.gesture = nil
	self:hover()
end

function Input:leave()
	self.inside = false
	self:hover()
end

-- A wheel or two fingers. The innermost view that can still go there gets it, and keeps it until there was a pause: at
-- its end, what surrounds it doesn't take off.
function Input:wheel(x, y, dy)
	--: is(x, Number)
	--: is(y, Number)
	--: is(dy, Number)
	catch_up(self)
	local now, path = self.now_ms(), self.scroll_path
	if path and now - self.scroll_at < HOLD_SCROLL_MS and node_of(self, path) then
		self.scroll_at = now
		return self.ui:scroll(path, dy)
	end
	self.scroll_path = nil
	for _, node in ipairs(self:at(x, y)) do
		local is = node.el.is
		local bar = is and is.bar
		local view = node.el.kind == "view" and node.path or bar and bar.view
		if view and self.ui:scroll(view, dy) then
			self.scroll_path, self.scroll_at = view, now
			return true
		end
	end
	return false
end

-- Keys and focus --------------------------------------------------------------------------

-- To the next element that takes the focus, in the order of the description, or the one before.
function Input:tab(back)
	--: is(back, Boolean)
	-- The key may have closed something on its way here.
	catch_up(self)
	local found, focus = {}, self.ui.hub.focus
	--: is(found, List(String))
	tree.stops(self.ui:blocking() or self.ui.root, found)
	if #found == 0 then return end
	local at = back and 1 or 0
	for i, path in ipairs(found) do
		if path == focus then at = i end
	end
	at = at + (back and -1 or 1)
	self.ui:set_focus(found[(at - 1) % #found + 1], true)
end

-- Ctrl with C, X or V, and the older keys for the same.
local function common_key(self, e)
	--: is(self, Input)
	--: is(e, elements.Key)
	local ctrl, shift, key = e.ctrl and not e.alt and not e.super, e.shift, e.key
	local cut = ctrl and key == "x" or shift and key == "delete"
	local copy = ctrl and (key == "c" or key == "insert")
	local paste = ctrl and key == "v" or shift and key == "insert"
	if not cut and not copy and not paste then return false end
	local node = node_of(self, self.ui.hub.focus)
	while node do
		local is = node.el.is
		local give, take = is and is.copy, is and is.paste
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
--: is_function(common_key, { Input, elements.Key }, { Boolean })

-- How many items further key goes, if node is a view and its arrangement knows that key.
local function steps(node, key, rtl)
	--: is(node, tree.Node)
	--: is(key, Optional(String))
	--: is(rtl, Boolean)
	local el, seen, is = node.el, node.seen, node.el.is
	local on = is and is.edit and is.edit.editor
	if on and on.multiline then
		local line, view = on.layout.lines[1], node.parent
		while view and not view.seen do view = view.parent end
		local page = view and line and max(1, floor(view.h / line.height) - 1) or 1
		return key == "up" and -1 or key == "down" and 1 or key == "page_up" and -page or key == "page_down" and page or nil
	end
	if el.kind ~= "view" or not seen or not key then return nil end
	local active = is and is.active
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

-- From who has the focus outwards, until somebody takes it; without a focus, only the outermost is asked, as the body of a
-- page is.
function Input:key(e)
	--: is(e, elements.Key)
	catch_up(self)
	if common_key(self, e) then return true end
	local top, node = self.ui:blocking(), node_of(self, self.ui.hub.focus)
	if not node or top and not tree.lies_inside(node, top) then node = outermost(top or self.ui.root) end
	if node and (e.key == "menu" or e.key == "f10" and e.shift) and not e.again then
		-- Under the active item, or whoever has the focus.
		local is, items = node.el.is, node.seen and node.seen.items
		local item = is and is.active and items and items[is.active] or node
		while not item.el.is and #item.nodes == 1 do item = item.nodes[1] or item end
		if ask_menu(item, item.sx, item.sy + item.h, "keyboard") then return true end
	end
	while node do
		local is = node.el.is
		local key = is and is.key
		e.by = steps(node, e.key, self.ui.hub.person.rtl)
		if key and is and not is.disabled and key(e) then return true end
		if not e.ctrl and not e.alt and not e.super and node.el.kind == "view" then
			-- As in browsers: what nobody inside has a use for scrolls.
			local by = SCROLLS[e.key or ""]
			if by and self.ui:scroll(node.path, by * (abs(by) == 1 and node.h * 0.9 or 1)) then return true end
		end
		node = node.parent
	end
	if e.key == "tab" and not e.ctrl then
		self:tab(e.shift)
		return true
	end
	return false
end

function Input:field()
	local node = node_of(self, self.ui.hub.focus)
	local is = is_of(node)
	if node and is and is.edit then return is.edit, node.sx - tree.slide_of(node), node.sy end
	return nil, 0, 0
end

M.Input = Input

return M
