-- Who gets a press, a scroll and a key.
--
-- A gesture begins when a button or finger goes down, with all that lies under it, from the inside out. The first that
-- claims it has it until it ends, and nobody else hears of it. Selecting text and scrolling by finger claim once the
-- pointer has moved far enough, a press only when it is let go; so whoever is scrolled was not pressed. What the gesture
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

local abs, max, huge = math.abs, math.max, math.huge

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

-- paths: what lay under the pointer, from the inside out. selecting: the field; scrolling: the view.
--: Gesture = { how = How, x = Number, y = Number, last_y = Number, paths = List(String), selecting = Optional(String), scrolling = Optional(String), over = Boolean, count = Number }

function M.new(ui, now_ms, clipboard)
	--: is(ui, tree.UI)
	--: is(now_ms, Function({}, { Number }))
	--: is(clipboard, Clipboard)
	return setmetatable({ ui = ui, now_ms = now_ms, clipboard = clipboard, gesture = nil, last_at = -huge, last_x = 0,
		last_y = 0, last_count = 0, scroll_path = nil, scroll_at = -huge, inside = false, x = 0, y = 0 }, Input)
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
		if child then hits(child, x, y, found) end
		-- What lies behind a sibling that takes something is covered by it.
		if #found > before then break end
	end
	if inside and (node.el.is or is_view) then found[#found + 1] = node end
end
--: is_function(hits, { tree.Node, Number, Number, List(tree.Node) }, {})

-- What lies at x, y and takes input or says something, from the inside out.
function Input:at(x, y)
	--: is(x, Number)
	--: is(y, Number)
	local found = {}
	--: is(found, List(tree.Node))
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
		if is and (is.press or is.edit or is.disabled) then return path, is end
	end
	return nil, nil
end
--: is_function(pressable, { Input, List(String) }, { Optional(String), Optional(elements.Is) })

function Input:hover()
	local gesture, hub = self.gesture, self.ui.hub
	local hovered, pressed = nil, nil
	if gesture and not gesture.over and not gesture.scrolling and not gesture.selecting then
		local path = pressable(self, gesture.paths)
		local node = node_of(self, path)
		if node and lies_in(node, self.x, self.y) then hovered, pressed = path, path end
	elseif not gesture and self.inside then
		local paths = {}
		--: is(paths, List(String))
		for _, node in ipairs(self:at(self.x, self.y)) do paths[#paths + 1] = node.path end
		hovered = pressable(self, paths)
	end
	if hovered == hub.hovered and pressed == hub.pressed then return false end
	self.ui:point(hovered, pressed)
	return true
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
	field.editor:press(x - node.sx + node.slide, y - node.sy, count == 2 and "word" or count > 2 and "paragraph" or "char", extend)
	field:touched()
end

function Input:down(x, y, button, how)
	--: is(x, Number)
	--: is(y, Number)
	--: is(button, String)
	--: is(how, How)
	catch_up(self)
	local now, paths = self.now_ms(), {}
	--: is(paths, List(String))
	self.x, self.y, self.inside = x, y, how.device ~= "touch"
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
	local gesture = { how = how, x = x, y = y, last_y = y, paths = paths, selecting = nil, scrolling = nil, over = false,
		count = self.last_count }
	--: is(gesture, Gesture)
	self.gesture = gesture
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
		return
	end
	if gesture.over then return end
	catch_up(self)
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
		field.editor:drag(x - node.sx + node.slide, y - node.sy)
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
	if not gesture or gesture.over or gesture.scrolling then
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
		if node.el.kind == "view" and self.ui:scroll(node.path, dy) then
			self.scroll_path, self.scroll_at = node.path, now
			return true
		end
	end
	return false
end

-- Keys and focus --------------------------------------------------------------------------

local function stops(node, found)
	--: is(node, tree.Node)
	--: is(found, List(String))
	local is = node.el.is
	if is and is.focusable and not is.disabled then found[#found + 1] = node.path end
	for _, child in ipairs(node.nodes) do stops(child, found) end
end
--: is_function(stops, { tree.Node, List(String) }, {})

-- To the next element that takes the focus, in the order of the description, or the one before.
function Input:tab(back)
	--: is(back, Boolean)
	local found, focus = {}, self.ui.hub.focus
	--: is(found, List(String))
	stops(self.ui.root, found)
	if #found == 0 then return end
	local at = back and 1 or 0
	for i, path in ipairs(found) do
		if path == focus then at = i end
	end
	at = at + (back and -1 or 1)
	self.ui:set_focus(found[(at - 1) % #found + 1], true)
end

-- Ctrl with C, X, V, Z or Y, and the older keys for the same.
local function common_key(self, e)
	--: is(self, Input)
	--: is(e, elements.Key)
	local ctrl, shift, key = e.ctrl and not e.alt and not e.super, e.shift, e.key
	if ctrl and key == "z" or ctrl and key == "y" then
		self.ui.here:run(shift or key == "y")
		return true
	end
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
	local el, seen = node.el, node.seen
	if el.kind ~= "view" or not seen or not key then return nil end
	return el.fill.by(key, { w = node.w, h = node.h, rtl = rtl }, max(1, seen.last - seen.first))
end

-- From who has the focus outwards, until somebody takes it.
function Input:key(e)
	--: is(e, elements.Key)
	catch_up(self)
	if common_key(self, e) then return true end
	local node = node_of(self, self.ui.hub.focus)
	while node do
		local is = node.el.is
		local key = is and is.key
		e.by = steps(node, e.key, self.ui.hub.person.rtl)
		if key and is and not is.disabled and key(e) then return true end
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
	if node and is and is.edit then return is.edit, node.sx - node.slide, node.sy end
	return nil, 0, 0
end

M.Input = Input

return M
