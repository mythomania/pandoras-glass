-- Passes pointer, wheel and key events to the elements of a UI (ui.element_tree). Coordinates are logical pixels in the UI.
--
-- A gesture starts when a button or finger goes down. Every element at that point can claim it, from the inside out. The first element that
-- does gets the whole gesture, and the others aren't notified. Text selection and scrolling with a finger claim it when the pointer has
-- moved far enough. An element with `on_drag` claims it immediately, or if it can also be pressed, when the pointer has moved that far. A
-- press only happens on release, so scrolling never presses anything.
-- Gestures identify elements by path and not by node, because the UI can be updated in the meantime. If the element disappears, the gesture
-- ends.
local controls = require("ui.control")
local text_fields = require("ui.text_field")
local element_tree = require("ui.element_tree")
local timers = require("ui.timer")
local text_field_renderer = require("ui.text_field_renderer")
local data_exchange = require("window.data_exchange")

local abs, floor, max, min, huge = math.abs, math.floor, math.max, math.min, math.huge

local M = {}

-- How far a pointer has to move to start a drag, or a finger to start scrolling, in logical pixels.
local DRAG_THRESHOLDS_PX = { mouse = 4, pen = 6, touch = 10 }
--: is(DRAG_THRESHOLDS_PX, Map(String, Number))
local MULTI_PRESS_INTERVAL_MS, WHEEL_TARGET_HOLD_MS = 400, 150

-- The first parameter of each function is "clipboard" or "primary", the selection that a middle click pastes.
--: ClipboardAccess = {
--:   set_text = Function({ String, String }, {}), read_text = Function({ String, Function({ Optional(String) }, {}) }, {}),
--:   set_data_source = Optional(Function({ String, data_exchange.DataSource }, {})),
--:   get_data_offer = Optional(Function({ String }, { Optional(data_exchange.DataOffer) })),
--: }
-- time_ms: as for keys.
--: PointerModifiers = { device = String, is_shift_pressed = Boolean, is_ctrl_pressed = Boolean, is_alt_pressed = Optional(Boolean), time_ms = Number }
-- text: the selected text that is dragged. element_paths: the elements where the pointer was pressed, from the inside out.
--: DraggedContent = { text = Optional(String), element_paths = List(String) }

-- The element that receives raw pointer events until the button is released.
--: RawPointerPress = { path = String, button = String, modifiers = PointerModifiers }

-- A drag that moves the content. paths: from the inside out. Each movement goes to the first of them that can move.
--: PanGesture = { paths = List(String), x = Number, y = Number }

local Input = {}
Input.__index = Input

-- A selection frame that is being drawn. start_x, start_y: where it started. This point moves along with the items when they scroll.
-- item_boxes_by_path: the last known boxes of the items. is_touched_by_path: whether the frame touches them. An item that was scrolled out
-- of view keeps its state.
--: SelectionFrameGesture = {
--:   path = String, start_x = Number, start_y = Number, item_boxes_by_path = Map(String, controls.Box), is_touched_by_path = Map(String, Boolean), scroll_timer = Optional(timers.Timer),
--: }
-- A stroke that sets a value ("Painting a value" below).
-- pressed_path: the element that was pressed. painted_value: the value that it got.
-- row_container_path: the element whose rows are used, known when the pointer has reached one. path_from_row: the path of the pressed
-- element from its row on.
-- previous_values_by_path: the previous values of the changed elements. changed_paths: these elements in the order of their change.
-- set_stroke_phase: that of ui.persistent_state for the pressed element.
--: PaintGesture = {
--:   pressed_path = String, painted_value = Boolean, row_container_path = Optional(String), path_from_row = String, last_x = Number, last_y = Number, previous_values_by_path = Map(String, String),
--:   changed_paths = List(String), set_stroke_phase = Function({ controls.StrokePhase }, {}),
--: }
-- paths: the elements under the pointer when it was pressed, from the inside out.
-- selecting_field_path, scrolling_view_path, dragging_path: set if the gesture selects text, scrolls a view, or drags an element with
-- `on_drag`.
-- field_path_with_pressed_selection: the field whose selected text was pressed. The selection only changes on release, if the pointer
-- hasn't moved.
-- box_at_start: the box of the pressed element, nil if it wasn't there. box_after_press: its box after the press took effect.
-- can_move_among_siblings: the pressed element can change its position, like an item of a list. Then the press only counts if the element
-- is still at box_after_press.
--: Gesture = {
--:   paint_gesture = Optional(PaintGesture), selection_frame_gesture = Optional(SelectionFrameGesture), field_path_with_pressed_selection = Optional(String), modifiers = PointerModifiers, x = Number, y = Number,
--:   last_y = Number, paths = List(String), selecting_field_path = Optional(String), scrolling_view_path = Optional(String), dragging_path = Optional(String),
--:   is_finished = Boolean, press_count = Number, box_at_start = Optional(controls.Box), box_after_press = Optional(controls.Box), can_move_among_siblings = Boolean,
--: }

-- start_drag: called when the pointer moves while pressed and no element uses the movement, or when it drags selected text. Returns true if
-- the system handles the drag from then on. nil: nothing can be dragged out of the UI.
function M.new(ui, now_ms, clipboard, start_drag)
	--: is(ui, element_tree.UI)
	--: is(now_ms, Function({}, { Number }))
	--: is(clipboard, ClipboardAccess)
	--: is(start_drag, Optional(Function({ DraggedContent }, { Boolean })))
	--: returns(Input)
	-- dragged_text_source: the field whose selected text was last dragged, and its content. drop_target_path: the text over which something
	-- is being dragged.
	local self = setmetatable({ dragged_text_source = nil, drop_target_path = nil, start_drag = start_drag, ui = ui, now_ms = now_ms, clipboard = clipboard, gesture = nil, last_press_time_ms = -huge, last_press_x = 0,
		last_press_y = 0, last_press_count = 0, panning_mode = nil, pan_gesture = nil, wheel_target_path = nil, last_wheel_time_ms = -huge, is_pointer_inside = false, x = 0, y = 0, innermost_hovered_path = nil, innermost_pressed_path = nil, raw_pointer_press = nil }, Input)
	--: is(self.pan_gesture, Optional(PanGesture))
	return self
end

-- x, y: as returned by element_tree.point_to_node_coordinates().
local function is_point_in_node(node, x, y)
	--: is(node, element_tree.Node)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Boolean)
	-- Use the position that was last drawn, because users react to what they see.
	return x >= node.drawn_x and y >= node.drawn_y and x < node.drawn_x + node.width and y < node.drawn_y + node.height
end

-- Adds a node after the nodes inside of it.
local function add_node_after_descendants(node, nodes)
	--: is(node, element_tree.Node)
	--: is(nodes, List(element_tree.Node))
	--: returns()
	local last = nodes[#nodes]
	if element_tree.is_merged_with_inner_control(node.element) and not (last and last.element.control) then nodes[#nodes + 1] = element_tree.find_outermost_control_element(node) end
	if node.element.control or node.element.discriminator == "view" or element_tree.is_hover_tracked(node.element) then nodes[#nodes + 1] = node end
end

local add_nodes_in_picture

-- Adds the nodes at a point, except for those in groups that are drawn as one picture.
local function add_nodes_outside_pictures(node, x, y, nodes)
	--: is(node, element_tree.Node)
	--: is(x, Number)
	--: is(y, Number)
	--: is(nodes, List(element_tree.Node))
	--: returns()
	if node.drawn_x == -huge or node.y == -huge then return end
	local inside = is_point_in_node(node, x, y)
	if element_tree.clips_its_content(node.element) and not inside then return end
	for i = #node.children, 1, -1 do
		local before, child = #nodes, node.children[i]
		if child and not element_tree.get_overlay_placement(child.element) and not element_tree.get_group_effects(child.element) then add_nodes_outside_pictures(child, x, y, nodes) end
		-- A sibling that takes input covers those behind it.
		if #nodes > before then break end
	end
	if inside then add_node_after_descendants(node, nodes) end
end

-- Adds the nodes at a point in groups that are drawn as one picture. These are above everything else in the node, the last one on top.
-- Returns whether there is one at the point. As in browsers, it covers everything behind it, even if nothing inside of it takes input.
local function add_nodes_in_pictures(node, x, y, nodes)
	--: is(node, element_tree.Node)
	--: is(x, Number)
	--: is(y, Number)
	--: is(nodes, List(element_tree.Node))
	--: returns(Boolean)
	if node.tree_state.picture_count == 0 then return false end
	local wholes = element_tree.list_pictures_in(node)
	for i = #wholes, 1, -1 do
		local whole = wholes[i]
		local parent, seen = whole and whole.parent, true
		while parent and parent ~= node.parent do
			if element_tree.clips_its_content(parent.element) and not is_point_in_node(parent, x, y) then seen = false end
			parent = parent.parent
		end
		if whole and seen and add_nodes_in_picture(whole, x, y, nodes) then
			parent = whole.parent
			while parent and parent ~= node do
				add_node_after_descendants(parent, nodes)
				parent = parent.parent
			end
			return true
		end
	end
	return false
end

local function add_nodes_at(node, x, y, nodes)
	--: is(node, element_tree.Node)
	--: is(x, Number)
	--: is(y, Number)
	--: is(nodes, List(element_tree.Node))
	--: returns()
	if element_tree.get_group_effects(node.element) then add_nodes_in_picture(node, x, y, nodes)
	elseif add_nodes_in_pictures(node, x, y, nodes) then add_node_after_descendants(node, nodes) else add_nodes_outside_pictures(node, x, y, nodes) end
end

function add_nodes_in_picture(node, x, y, nodes)
	--: is(node, element_tree.Node)
	--: is(x, Number)
	--: is(y, Number)
	--: is(nodes, List(element_tree.Node))
	--: returns(Boolean)
	x, y = element_tree.point_to_picture_coordinates(node, x, y)
	if not element_tree.is_inside_clip_shape(node, x, y) then return false end
	local covered = add_nodes_in_pictures(node, x, y, nodes)
	for i = #node.children, 1, -1 do
		local child = node.children[i]
		if child and not covered and #nodes == 0 and not element_tree.get_overlay_placement(child.element) and not element_tree.get_group_effects(child.element) then add_nodes_outside_pictures(child, x, y, nodes) end
	end
	local inside = x >= 0 and y >= 0 and x < node.width and y < node.height
	if inside then add_node_after_descendants(node, nodes) end
	return covered or inside or #nodes > 0
end

-- x, y: in coordinates of the UI.
local function is_ui_point_in_node(node, x, y)
	--: is(node, element_tree.Node)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Boolean)
	x, y = element_tree.point_to_node_coordinates(node, x, y)
	return is_point_in_node(node, x, y)
end

-- Returns the elements at a point that take input or have a `control`, from the inside out.
function Input:list_nodes_at(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(List(element_tree.Node))
	local nodes, overlays = {}, self.ui.tree_state.overlays
	--: is(nodes, List(element_tree.Node))
	for i = #overlays, 1, -1 do
		local top = overlays[i]
		if top then
			add_nodes_at(top, x, y, nodes)
			if #nodes > 0 or top.y ~= -huge and element_tree.blocks_outside_input(top) then return nodes end
		end
	end
	add_nodes_at(self.ui.root, x, y, nodes)
	return nodes
end

local function find_node(self, path)
	--: is(self, Input)
	--: is(path, Optional(String))
	--: returns(Optional(element_tree.Node))
	return path and self.ui.tree_state.nodes_by_path[path]
end

local function get_control(node)
	--: is(node, Optional(element_tree.Node))
	--: returns(Optional(controls.ControlProperties))
	return node and node.element.control
end

-- Returns whether a release at x, y presses the element: the pointer must be on the element or on its original position. The press can have
-- moved the element, for example because a change of the focus changed its surroundings. An item of a list may have moved because a
-- different item is there now, so the press doesn't count then.
local function does_press_count(node, gesture, x, y)
	--: is(node, element_tree.Node)
	--: is(gesture, Gesture)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Boolean)
	if is_ui_point_in_node(node, x, y) then return true end
	local now, box_at_start, box_after_press = element_tree.compute_node_box(node), gesture.box_at_start, gesture.box_after_press
	if not now or not box_at_start or gesture.can_move_among_siblings and not (box_after_press and box_after_press.x == now.x and box_after_press.y == now.y) then return false end
	return is_ui_point_in_node(node, x + now.x - box_at_start.x, y + now.y - box_at_start.y)
end

-- Returns the first element of the paths that handles presses.
local function find_pressable_node(self, paths)
	--: is(self, Input)
	--: is(paths, List(String))
	--: returns(Optional(String), Optional(controls.ControlProperties))
	for _, path in ipairs(paths) do
		local control = get_control(find_node(self, path))
		if control and (control.press or control.on_drag or control.text_field or control.on_pointer_leave or control.is_disabled) then return path, control end
	end
	return nil, nil
end

-- Presses an element. p.x, p.y: in coordinates of the UI. Returns whether the element handled it.
local function press_node_at(node, pointer_input)
	--: is(node, Optional(element_tree.Node))
	--: is(pointer_input, controls.PointerInput)
	--: returns(Boolean)
	local control = get_control(node)
	local point = control and control.on_pointer_input
	if not node or not control or not point or control.is_disabled then return false end
	local x, y = element_tree.point_to_node_coordinates(node, pointer_input.x, pointer_input.y)
	pointer_input.x, pointer_input.y, pointer_input.element_width, pointer_input.element_height = x - node.drawn_x, y - node.drawn_y, node.width, node.height
	return point(pointer_input)
end

local function create_pointer_input(what, x, y, button, modifiers, count, dx, dy)
	--: is(what, controls.PointerInputType); is(x, Number); is(y, Number); is(button, Optional(String)); is(modifiers, Optional(PointerModifiers))
	--: is(count, Number); is(dx, Number); is(dy, Number)
	--: returns(controls.PointerInput)
	return { discriminator = what, button = button, x = x, y = y, element_width = 0, element_height = 0, scroll_dx = dx, scroll_dy = dy, press_count = count, is_shift_pressed = modifiers ~= nil and modifiers.is_shift_pressed, is_ctrl_pressed = modifiers ~= nil and modifiers.is_ctrl_pressed, device = modifiers and modifiers.device or "mouse" }
end

-- Returns the innermost element that takes raw pointer events, unless an element inside of it handles presses.
local function find_raw_pointer_node(self, nodes)
	--: is(self, Input)
	--: is(nodes, List(element_tree.Node))
	--: returns(Optional(element_tree.Node))
	for _, node in ipairs(nodes) do
		local control = get_control(node)
		if control and control.on_pointer_input then return node end
		if node.element.discriminator == "view" or control and (control.press or control.on_drag or control.text_field or control.wheel_scroll_bar) then return nil end
	end
	return nil
end

-- Must be called after drawing, because a different element may be under the pointer. Returns whether that is the case.
function Input:update_hover()
	--: returns(Boolean)
	local gesture, tree_state = self.gesture, self.ui.tree_state
	local hovered, pressed, over, held = nil, nil, nil, nil
	--: is(over, Optional(String))
	--: is(held, Optional(String))
	if gesture and not gesture.is_finished and not gesture.scrolling_view_path and not gesture.selecting_field_path then
		local path = find_pressable_node(self, gesture.paths)
		local node = find_node(self, path)
		if node and (gesture.dragging_path or does_press_count(node, gesture, self.x, self.y)) then hovered, pressed = path, path end
		if gesture.dragging_path then held = pressed else
			-- The innermost element that is still under the pointer, including parts that extend beyond its box.
			local here = {}
			--: is(here, Map(String, Boolean))
			for _, node in ipairs(self:list_nodes_at(self.x, self.y)) do here[node.path] = true end
			for _, inner in ipairs(gesture.paths) do
				local one = find_node(self, inner)
				if one and (here[inner] or does_press_count(one, gesture, self.x, self.y)) then
					held = inner
					break
				end
			end
		end
		over = held
	elseif not gesture and self.is_pointer_inside then
		local paths = {}
		--: is(paths, List(String))
		for _, node in ipairs(self:list_nodes_at(self.x, self.y)) do paths[#paths + 1] = node.path end
		hovered, over = find_pressable_node(self, paths), paths[1]
	end
	if hovered == tree_state.hovered_path and pressed == tree_state.pressed_path and over == self.innermost_hovered_path and held == self.innermost_pressed_path then return false end
	self.innermost_hovered_path, self.innermost_pressed_path = over, held
	local was = tree_state.hovered_path ~= hovered and get_control(find_node(self, tree_state.hovered_path)) or nil
	self.ui:set_pointer_state(hovered, pressed, over, held)
	if was and was.on_pointer_leave then was.on_pointer_leave() end
	return true
end

local function send_drag_event(node, x, y, start, modifiers, ends)
	--: is(modifiers, PointerModifiers)
	--: is(node, Optional(element_tree.Node))
	--: is(x, Number)
	--: is(y, Number)
	--: is(start, Boolean)
	--: is(ends, Optional(Boolean))
	--: returns()
	local control = get_control(node)
	local to = control and control.on_drag
	if not node or not to then return end
	x, y = element_tree.point_to_node_coordinates(node, x, y)
	to({ x = x - node.drawn_x, y = y - node.drawn_y, element_width = node.width, element_height = node.height, is_start = start, is_end = ends or false, is_ctrl_pressed = modifiers.is_ctrl_pressed, device = modifiers.device })
end

-- Several events can arrive between two frames. Each of them must find the UI as updated by the previous one.
local function process_pending_updates(self)
	--: is(self, Input)
	--: returns()
	self.ui:update()
end

local function press_text_field(node, field, x, y, count, extend, adds)
	--: is(node, element_tree.Node)
	--: is(field, text_fields.Field)
	--: is(x, Number)
	--: is(y, Number)
	--: is(count, Number)
	--: is(extend, Boolean)
	--: returns()
	x, y = element_tree.point_to_node_coordinates(node, x, y)
	local opens = count == 2 and not extend and not field.edited_text.can_change and field.try_begin_editing
	if opens then
		text_field_renderer.get_editor(field):press(x - node.drawn_x + element_tree.get_hidden_start_width(node), y - node.drawn_y, "char", false, false)
		if opens() then return field:record_change() end
	end
	text_field_renderer.get_editor(field):press(x - node.drawn_x + element_tree.get_hidden_start_width(node), y - node.drawn_y, count == 2 and "word" or count > 2 and "paragraph" or "char", extend, adds)
	field:record_change()
end

-- Returns whether there is selected text at a point.
local function is_on_selected_text(node, field, x, y)
	--: is(node, element_tree.Node)
	--: is(field, text_fields.Field)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Boolean)
	local from, to = field.edited_text:selection()
	if from == to or field.edited_text.password then return false end
	x, y = element_tree.point_to_node_coordinates(node, x, y)
	local own = x - node.drawn_x + element_tree.get_hidden_start_width(node)
	if text_field_renderer.get_editor(field):is_in_base(own) then return false end
	local at = text_field_renderer.get_editor(field):position_at(own, y - node.drawn_y)
	return at >= from and at < to
end

-- Tells the overlays that something outside of them was pressed, starting with the newest. Returns whether the press should have its usual
-- effect too.
local function notify_overlays_of_outside_press(self, x, y)
	--: is(self, Input)
	--: is(x, Number)
	--: is(y, Number)
	--: returns(Boolean)
	local tops = {}
	--: is(tops, List(element_tree.Node))
	for i, top in ipairs(self.ui.tree_state.overlays) do tops[i] = top end
	for i = #tops, 1, -1 do
		local top = tops[i]
		local above = top and top.parent and top.y ~= -huge and element_tree.get_overlay_placement(top.element)
		if top and above then
			local nodes = {}
			--: is(nodes, List(element_tree.Node))
			add_nodes_at(top, x, y, nodes)
			if #nodes > 0 then return true end
			if element_tree.blocks_outside_input(top) then
				local away = above.on_outside_press
				local goes_on = away and away()
				process_pending_updates(self)
				if not goes_on then return false end
			end
		end
	end
	return true
end

-- Asks the innermost element that has a context menu to open it. x, y: in coordinates of the UI.
local function open_context_menu(node, x, y, device)
	--: is(node, Optional(element_tree.Node))
	--: is(x, Number)
	--: is(y, Number)
	--: is(device, String)
	--: returns(Boolean)
	while node do
		local control = node.element.control
		local context = control and control.open_context_menu
		if context and control and not control.is_disabled then
			local at_x, at_y = element_tree.point_to_node_coordinates(node, x, y)
			context({ x = at_x - node.drawn_x, y = at_y - node.drawn_y, element_width = node.width, element_height = node.height, press_count = 1, is_shift_pressed = false, is_ctrl_pressed = false, device = device })
			return true
		end
		if element_tree.get_overlay_placement(node.element) then return false end
		node = node.parent
	end
	return false
end

local function list_pannable_paths(self, nodes)
	--: is(self, Input); is(nodes, List(element_tree.Node))
	--: returns(Boolean)
	for _, node in ipairs(nodes) do
		local control = node.element.control
		local can = control and control.can_pan
		if control and control.pan_by and (not can or can()) or node.element.discriminator == "view" then return true end
	end
	return false
end

-- Turns a mode on or off in which dragging with the left button moves the content instead of its usual effect. Turning it off doesn't end a
-- drag that has started. When turned on, returns whether something under the pointer can be moved, and does nothing if not. When turned
-- off, returns whether the user dragged anything.
function Input:set_panning(is_on)
	--: is(is_on, Boolean)
	--: returns(Boolean)
	process_pending_updates(self)
	if is_on then
		if not self.is_pointer_inside or self.gesture or self.raw_pointer_press or not list_pannable_paths(self, self:list_nodes_at(self.x, self.y)) then return false end
		self.panning_mode = { is_used = false }
		self:update_hover()
		return true
	end
	local panning_mode = self.panning_mode
	self.panning_mode = nil
	self:update_hover()
	return panning_mode ~= nil and panning_mode.is_used
end

-- Handles a button press. Returns whether an element received it as a raw pointer event or opened a context menu. Otherwise, the caller can
-- open a menu of its own for the right button.
function Input:press_button(x, y, button, modifiers)
	--: is(x, Number)
	--: is(y, Number)
	--: is(button, String)
	--: is(modifiers, PointerModifiers)
	--: returns(Boolean)
	process_pending_updates(self)
	local time_ms, paths = modifiers.time_ms, {}
	--: is(paths, List(String))
	self.x, self.y, self.is_pointer_inside = x, y, modifiers.device ~= "touch"
	if not notify_overlays_of_outside_press(self, x, y) then return false end
	local under = self:list_nodes_at(x, y)
	for _, node in ipairs(under) do paths[#paths + 1] = node.path end
	local panning = self.panning_mode
	if panning and button == "left" and modifiers.device ~= "touch" and list_pannable_paths(self, under) then
		local pan_gesture = { paths = paths, x = x, y = y } --: is(pan_gesture, PanGesture)
		panning.is_used, self.pan_gesture = true, pan_gesture
		return false
	end
	local again = time_ms >= self.last_press_time_ms and time_ms - self.last_press_time_ms < MULTI_PRESS_INTERVAL_MS and abs(x - self.last_press_x) < 4 and abs(y - self.last_press_y) < 4
	local count, taker = again and self.last_press_count + 1 or 1, find_raw_pointer_node(self, under)
	if taker and not self.raw_pointer_press and press_node_at(taker, create_pointer_input("press", x, y, button, modifiers, count, 0, 0)) then
		self.last_press_count, self.last_press_time_ms, self.last_press_x, self.last_press_y = count, time_ms, x, y
		local held = { path = taker.path, button = button, modifiers = modifiers }
		--: is(held, RawPointerPress)
		self.raw_pointer_press = held
		if taker.element.control and taker.element.control.is_focusable then self.ui:set_focus(taker.path, false) end
		return true
	end
	if button == "middle" then
		local path, is = find_pressable_node(self, paths)
		local node = find_node(self, path)
		local field, paste = is and is.text_field, is and is.paste_text
		if path and node and field and paste then
			self.ui:set_focus(path, false)
			press_text_field(node, field, x, y, 1, false)
			self.clipboard.read_text("primary", function(text)
				if text then paste(text) end
			end)
		end
		return false
	end
	if button == "right" then return open_context_menu(self:list_nodes_at(x, y)[1], x, y, modifiers.device) end
	if button ~= "left" then return false end
	self.last_press_count = count
	self.last_press_time_ms, self.last_press_x, self.last_press_y = time_ms, x, y
	local pressed = find_node(self, (find_pressable_node(self, paths)))
	local before = pressed and element_tree.compute_node_box(pressed)
	for _, path in ipairs(paths) do
		local control = get_control(find_node(self, path))
		if control and control.should_preserve_focus then break end
		if control and control.is_focusable and not control.is_disabled then
			self.ui:set_focus(path, false)
			break
		end
	end
	local path, is = find_pressable_node(self, paths)
	local node = find_node(self, path)
	local field = is and is.text_field
	local lifts = node and field and self.start_drag and self.last_press_count == 1 and not modifiers.is_shift_pressed and is_on_selected_text(node, field, x, y)
	if node and field and not lifts then press_text_field(node, field, x, y, self.last_press_count, modifiers.is_shift_pressed, modifiers.is_alt_pressed) end
	local new = { paint_gesture = nil, selection_frame_gesture = nil, field_path_with_pressed_selection = lifts and path or nil, modifiers = modifiers, x = x, y = y, last_y = y, paths = paths, selecting_field_path = nil, scrolling_view_path = nil,
		dragging_path = is and is.on_drag and not is.press and not is.is_disabled and path or nil, is_finished = false,
		press_count = self.last_press_count, box_at_start = before, box_after_press = nil, can_move_among_siblings = false }
	--: is(new, Gesture)
	self.gesture = new
	local gesture = self.gesture
	if gesture.dragging_path then send_drag_event(node, x, y, true, modifiers) end
	process_pending_updates(self)
	local now = find_node(self, path)
	gesture.box_after_press = now and element_tree.compute_node_box(now)
	while now do
		gesture.can_move_among_siblings = gesture.can_move_among_siblings or now.view_state ~= nil
		now = now.parent
	end
	self:update_hover()
	return false
end

-- Painting a value --------------------------------------------------------------------------
--
-- When the user presses a control that is on or off (`set_checked`) and moves on with the button pressed, every similar control that the
-- pointer crosses gets the same value.
--
-- The pressed control changes immediately, to the value that a normal press would give it. Similar controls are those at the same place in
-- a sibling of an element around the pressed one. These are either the other controls of its group, or the same control in the other rows
-- of a list. The first sibling that the pointer reaches decides which of these it is, starting with the innermost. Only elements with a key
-- are considered, because the others aren't part of paths.
--
-- The pointer doesn't have to be on the control itself. Its row is enough, and if no other row is beside it, so is everything beside the
-- row in the container. Controls that represent different values ("mixed") aren't changed, because `set_checked` couldn't restore them.
--
-- Escape restores all values (cancel_selection_frame_or_painting). `set_stroke_phase` in ui.persistent_state tells the code that records
-- undo steps about the stroke.

--: SiblingRow = { path = String, x = Number, y = Number, width = Number, height = Number }

local function has_paintable_value(node)
	--: is(node, Optional(element_tree.Node))
	--: returns(Optional(controls.ControlProperties))
	local control = get_control(node)
	if control and control.set_checked and control.press and not control.is_disabled and (control.checked_state == "true" or control.checked_state == "false") then return control end
	return nil
end

-- Returns the nearest element with a key around a node, or nil if there is none within the same overlay.
local function find_keyed_ancestor(node)
	--: is(node, element_tree.Node)
	--: returns(Optional(element_tree.Node))
	if element_tree.get_overlay_placement(node.element) then return nil end
	local parent = node.parent
	while parent and parent.path ~= parent.name do
		if element_tree.get_overlay_placement(parent.element) then return nil end
		parent = parent.parent
	end
	return parent
end

local function add_keyed_descendants(node, nodes)
	--: is(node, element_tree.Node); is(nodes, List(element_tree.Node))
	--: returns()
	for _, child in ipairs(node.children) do
		if child.path == child.name then nodes[#nodes + 1] = child else add_keyed_descendants(child, nodes) end
	end
end

-- Returns whether the line from x0, y0 to x1, y1 touches a box (Liang–Barsky algorithm).
local function does_line_touch_box(x0, y0, x1, y1, x, y, width, height)
	--: is(x0, Number); is(y0, Number); is(x1, Number); is(y1, Number); is(x, Number); is(y, Number); is(width, Number); is(height, Number)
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
	return cut(-dx, x0 - x) and cut(dx, x + width - x0) and cut(-dy, y0 - y) and cut(dy, y + height - y0)
end

-- Returns the paths of the similar controls that the pointer has crossed from x0, y0 to x1, y1, in the siblings of `row` in `within`. rest:
-- the path of the pressed control from its row on.
local function list_crossed_paths(self, within, row, rest, x0, y0, x1, y1)
	--: is(self, Input); is(within, element_tree.Node); is(row, element_tree.Node); is(rest, String); is(x0, Number); is(y0, Number); is(x1, Number)
	--: is(y1, Number)
	--: returns(List(String))
	local rows, siblings, out = {}, {}, {} --: is(rows, List(SiblingRow)); is(siblings, List(element_tree.Node)); is(out, List(String))
	add_keyed_descendants(within, siblings)
	local sibling_row = nil --: is(sibling_row, Optional(SiblingRow))
	for _, child in ipairs(siblings) do
		local node = rest == "" and child or find_node(self, child.path .. rest)
		if child.drawn_x ~= -huge and element_tree.compute_node_box(child) and (child == row or has_paintable_value(node)) then
			local x, y, width, height = element_tree.compute_visible_box(child)
			-- Only use the visible part.
			local parent = child.parent
			while parent and parent ~= within.parent do
				if element_tree.clips_its_content(parent.element) and parent.drawn_x ~= -huge then
					local ax, ay, aw, ah = element_tree.compute_visible_box(parent)
					local right, bottom = min(x + width, ax + aw), min(y + height, ay + ah)
					x, y = max(x, ax), max(y, ay)
					width, height = right - x, bottom - y
				end
				parent = parent.parent
			end
			local one = { path = node and node.path or "", x = x, y = y, width = width, height = height } --: is(one, SiblingRow)
			if child == row then sibling_row = one elseif width > 0 and height > 0 then rows[#rows + 1] = one end
		end
	end
	local left, _, width = element_tree.compute_visible_box(within)
	local top, bottom = min(y0, y1), max(y0, y1)
	for _, one in ipairs(rows) do
		if one.y <= bottom and one.y + one.height >= top then
			local x, w = left, width
			-- If another row is beside it, only the row itself counts.
			if sibling_row and sibling_row.y < one.y + one.height and sibling_row.y + sibling_row.height > one.y then x, w = one.x, one.width end
			for _, other_row in ipairs(rows) do
				if w ~= width then break end
				if other_row ~= one and other_row.y < one.y + one.height and other_row.y + other_row.height > one.y then x, w = one.x, one.width end
			end
			if does_line_touch_box(x0, y0, x1, y1, x, one.y, w, one.height) then out[#out + 1] = one.path end
		end
	end
	return out
end

-- Starts painting if the pressed element is on or off. Returns whether it did.
local function start_stroke(self, gesture, path)
	--: is(self, Input); is(gesture, Gesture); is(path, Optional(String))
	--: returns(Boolean)
	local node, tree_state = find_node(self, path), self.ui.tree_state
	local is = has_paintable_value(node)
	local set_checked = is and is.set_checked
	if not path or not node or not is or not set_checked or node.path ~= node.name then return false end
	local ui_state = tree_state.ui_state
	local stroke = function(how) ui_state:set_stroke_phase(how) end --: is(stroke, Function({ controls.StrokePhase }, {}))
	local around = node --: is(around, Optional(element_tree.Node))
	while around do
		local guest = tree_state.nested_ui_contexts_by_path[around.path]
		local set_stroke_phase = guest and guest.set_stroke_phase
		if set_stroke_phase then
			stroke = set_stroke_phase
			break
		end
		around = around.parent
	end
	local so = is.checked_state ~= "true"
	gesture.paint_gesture = { pressed_path = path, painted_value = so, row_container_path = nil, path_from_row = "", last_x = gesture.x, last_y = gesture.y, previous_values_by_path = { [path] = is.checked_state or "" }, changed_paths = { path }, set_stroke_phase = stroke }
	stroke("started")
	set_checked(so)
	self.ui:process_item_queries()
	return true
end

local function end_stroke(self, gesture)
	--: is(self, Input); is(gesture, Gesture)
	--: returns()
	local painting = gesture.paint_gesture
	gesture.paint_gesture, gesture.is_finished = nil, true
	if painting then painting.set_stroke_phase("finished") end
	self.ui:process_item_queries()
end

-- Handles a movement of the pointer to x, y while painting.
local function continue_stroke(self, gesture, painting, x, y)
	--: is(self, Input); is(gesture, Gesture); is(painting, PaintGesture); is(x, Number); is(y, Number)
	--: returns()
	process_pending_updates(self)
	local x0, y0, first, row_container_path = painting.last_x, painting.last_y, find_node(self, painting.pressed_path), painting.row_container_path
	painting.last_x, painting.last_y = x, y
	if not first then return end_stroke(self, gesture) end
	local hit = {} --: is(hit, List(String))
	if row_container_path then
		local all, row = find_node(self, row_container_path), first --: is(row, Optional(element_tree.Node))
		while row and all and find_keyed_ancestor(row) ~= all do row = find_keyed_ancestor(row) end
		if not all or not row then return end_stroke(self, gesture) end
		hit = list_crossed_paths(self, all, row, painting.path_from_row, x0, y0, x, y)
	else
		local row = first
		local all = find_keyed_ancestor(row)
		while all do
			local rest = painting.pressed_path:sub(#row.path + 1)
			hit = list_crossed_paths(self, all, row, rest, x0, y0, x, y)
			if #hit > 0 then
				painting.row_container_path, painting.path_from_row = all.path, rest
				break
			end
			row, all = all, find_keyed_ancestor(all)
		end
	end
	local so = tostring(painting.painted_value)
	for _, path in ipairs(hit) do
		local is = has_paintable_value(find_node(self, path))
		local set_checked = is and is.set_checked
		if is and set_checked and is.checked_state ~= so then
			if not painting.previous_values_by_path[path] then painting.previous_values_by_path[path], painting.changed_paths[#painting.changed_paths + 1] = is.checked_state or "", path end
			set_checked(painting.painted_value)
			self.ui:process_item_queries()
			process_pending_updates(self)
		end
	end
end

local function claim_gesture(self, gesture, x, y)
	--: is(self, Input)
	--: is(gesture, Gesture)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	local touch, dragged = gesture.modifiers.device == "touch", self.start_drag
	local lifted, lifting = find_node(self, gesture.field_path_with_pressed_selection), gesture.field_path_with_pressed_selection
	local field = lifted and lifted.element.control and lifted.element.control.text_field
	if lifting and lifted and field and dragged then
		gesture.field_path_with_pressed_selection = nil
		local what = { text = field.edited_text:selected_text(), element_paths = gesture.paths }
		--: is(what, DraggedContent)
		if dragged(what) then
			self.gesture, self.dragged_text_source = nil, { path = lifting, version = field:get_content() }
			return
		end
		press_text_field(lifted, field, gesture.x, gesture.y, 1, false)
	end
	for _, path in ipairs(gesture.paths) do
		local node = find_node(self, path)
		local control = get_control(node)
		if control and control.text_field and not touch then
			gesture.selecting_field_path = path
			return
		elseif node and node.element.discriminator == "view" and touch and abs(y - gesture.y) > abs(x - gesture.x) then
			gesture.scrolling_view_path = path
			return
		end
	end
	local path, is = find_pressable_node(self, gesture.paths)
	-- A drag that starts beside the content of an item counts as one between the items, if the view allows that
	-- (controls.SelectionFrame.can_start_in_items).
	local pressed = find_node(self, path)
	local item = pressed and pressed.parent
	if item and item.element.discriminator == "part" then item = item.parent end
	local view_is = get_control(item)
	local view_frame = view_is and view_is.selection_frame
	if pressed and item and item.element.discriminator == "view" and view_is and view_frame and view_frame.can_start_in_items and not touch and not element_tree.has_content_at_x(pressed, gesture.x) then path, is = item.path, view_is end
	local frame, can, what = is and is.selection_frame, is and is.can_drag, { text = nil, element_paths = gesture.paths }
	--: is(what, DraggedContent)
	if is and is.on_drag and not is.is_disabled and not (can and not can()) then
		gesture.dragging_path = path
		send_drag_event(find_node(self, path), gesture.x, gesture.y, true, gesture.modifiers)
	elseif start_stroke(self, gesture, path) then
		process_pending_updates(self)
	elseif path and frame and not touch and frame.should_start(gesture.modifiers.is_ctrl_pressed and "ctrl+" or gesture.modifiers.is_shift_pressed and "shift+" or "") then
		gesture.selection_frame_gesture = { path = path, start_x = gesture.x, start_y = gesture.y, item_boxes_by_path = {}, is_touched_by_path = {}, scroll_timer = nil }
		frame.on_keys_changed({}, true)
	elseif dragged and not touch and dragged(what) then
		self.gesture = nil
	end
end

-- How far beyond the edge of a view the pointer has to be for a selection frame to scroll it, and how often it scrolls.
local FRAME_SCROLL_MARGIN_PX, FRAME_SCROLL_INTERVAL_MS = 24, 16

local function end_frame(self, framing)
	--: is(self, Input); is(framing, SelectionFrameGesture)
	--: returns()
	local node, timer = find_node(self, framing.path), framing.scroll_timer
	if timer then self.ui.tree_state.ui_state:get_timer_queue():cancel_timer(timer) end
	framing.scroll_timer = nil
	if node then element_tree.set_selection_frame(node, nil, 0, 0, 0, 0) end
end
local function update_selection_frame(self, framing)
	--: is(self, Input); is(framing, SelectionFrameGesture)
	--: returns()
	process_pending_updates(self)
	local node = find_node(self, framing.path)
	local control, view_state, x, y = get_control(node), node and node.view_state, self.x, self.y
	local frame = control and control.selection_frame
	if not node or not view_state or not frame then return end
	local boxes, moved = {}, false --: is(boxes, Map(String, controls.Box)); is(moved, Boolean)
	for key, item in pairs(view_state.nodes_by_item_key) do
		local at = element_tree.compute_node_box(item)
		if at then
			local before = framing.item_boxes_by_path[key]
			if before and not moved then framing.start_x, framing.start_y, moved = framing.start_x + at.x - before.x, framing.start_y + at.y - before.y, true end
			boxes[key] = at
		end
	end
	framing.item_boxes_by_path = boxes
	local left, top, right, bottom = min(framing.start_x, x), min(framing.start_y, y), max(framing.start_x, x), max(framing.start_y, y)
	for key, box in pairs(boxes) do framing.is_touched_by_path[key] = box.x < right and box.x + box.width > left and box.y < bottom and box.y + box.height > top or nil end
	element_tree.set_selection_frame(node, frame, framing.start_x, framing.start_y, x, y)
	local keys = {} --: is(keys, List(String))
	for key in pairs(framing.is_touched_by_path) do keys[#keys + 1] = key end
	frame.on_keys_changed(keys, false)
	local beyond = y < node.drawn_y + FRAME_SCROLL_MARGIN_PX and y - node.drawn_y - FRAME_SCROLL_MARGIN_PX or y > node.drawn_y + node.height - FRAME_SCROLL_MARGIN_PX and y - node.drawn_y - node.height + FRAME_SCROLL_MARGIN_PX or 0
	if beyond ~= 0 and not framing.scroll_timer then
		framing.scroll_timer = self.ui.tree_state.ui_state:get_timer_queue():schedule_after(FRAME_SCROLL_INTERVAL_MS, function()
			framing.scroll_timer = nil
			if self.ui:scroll_by(framing.path, max(-60, min(60, beyond / 2))) then update_selection_frame(self, framing) end
		end)
	end
end

function Input:move_pointer(x, y)
	--: is(x, Number)
	--: is(y, Number)
	--: returns()
	self.x, self.y = x, y
	local gesture, pointing, panned = self.gesture, self.raw_pointer_press, self.pan_gesture
	if panned then
		local dx, dy = x - panned.x, y - panned.y
		panned.x, panned.y = x, y
		process_pending_updates(self)
		for _, path in ipairs(panned.paths) do
			local node = find_node(self, path)
			local control = get_control(node)
			if control and control.pan_by then return control.pan_by(dx, dy) end
			if node and node.element.discriminator == "view" and self.ui:scroll_by(path, -dy, -dx) then return end
		end
		return
	end
	if pointing then
		press_node_at(find_node(self, pointing.path), create_pointer_input("move", x, y, pointing.button, pointing.modifiers, 0, 0, 0))
		return
	end
	if not gesture then
		self.is_pointer_inside = true
		press_node_at(find_raw_pointer_node(self, self:list_nodes_at(x, y)), create_pointer_input("move", x, y, nil, nil, 0, 0, 0))
		local hovered_path = self.ui.tree_state.hovered_path
		self:update_hover()
		local control = get_control(find_node(self, self.ui.tree_state.hovered_path))
		local entered = control and control.on_pointer_enter
		if entered then
			local above = {}
			--: is(above, List(controls.Box))
			for i, node in ipairs(self.ui.tree_state.overlays) do
				local left, top, width, height = element_tree.compute_visible_box(node)
				above[i] = { x = left, y = top, width = width, height = height }
			end
			local node, in_x, in_y = find_node(self, self.ui.tree_state.hovered_path), x, y
			if node then
				in_x, in_y = element_tree.point_to_node_coordinates(node, x, y)
				in_x, in_y = in_x - node.drawn_x, in_y - node.drawn_y
				if control and control.text_field then in_x = in_x + element_tree.get_hidden_start_width(node) end
			end
			entered({ x = x, y = y, element_x = in_x, element_y = in_y, open_overlay_boxes = above, was_over_element = self.ui.tree_state.hovered_path == hovered_path })
		end
		return
	end
	if gesture.is_finished then return end
	process_pending_updates(self)
	if not gesture.selecting_field_path and not gesture.scrolling_view_path and not gesture.dragging_path and not gesture.selection_frame_gesture and not gesture.paint_gesture
		and max(abs(x - gesture.x), abs(y - gesture.y)) >= (DRAG_THRESHOLDS_PX[gesture.modifiers.device] or 4) then
		claim_gesture(self, gesture, x, y)
		-- The system handles the drag from now on, so the UI ignores it.
		if not self.gesture then return self:leave_window() end
	end
	if gesture.selection_frame_gesture then return update_selection_frame(self, gesture.selection_frame_gesture) end
	local painting = gesture.paint_gesture
	if painting then
		continue_stroke(self, gesture, painting, x, y)
		self:update_hover()
		return
	end
	if gesture.dragging_path then
		send_drag_event(find_node(self, gesture.dragging_path), x, y, false, gesture.modifiers)
		self:update_hover()
		return
	end
	local scrolling, node = gesture.scrolling_view_path, find_node(self, gesture.selecting_field_path)
	local control = get_control(node)
	local field = control and control.text_field
	if scrolling then
		self.ui:scroll_by(scrolling, gesture.last_y - y)
	elseif node and field then
		local at_x, at_y = element_tree.point_to_node_coordinates(node, x, y)
		text_field_renderer.get_editor(field):drag(at_x - node.drawn_x + element_tree.get_hidden_start_width(node), at_y - node.drawn_y)
		field:record_change()
	elseif gesture.selecting_field_path then
		gesture.is_finished = true
	end
	gesture.last_y = y
	self:update_hover()
end

-- button: nil for the left button or a finger.
function Input:release_button(x, y, button)
	--: is(x, Number)
	--: is(y, Number)
	--: is(button, Optional(String))
	--: returns()
	process_pending_updates(self)
	if self.pan_gesture and (button or "left") == "left" then
		self.pan_gesture = nil
		self:update_hover()
		return
	end
	local pointing = self.raw_pointer_press
	if pointing then
		if (button or "left") ~= pointing.button then return end
		self.raw_pointer_press = nil
		press_node_at(find_node(self, pointing.path), create_pointer_input("release", x, y, pointing.button, pointing.modifiers, 0, 0, 0))
		self:update_hover()
		return
	end
	if button and button ~= "left" then return end
	local gesture = self.gesture
	self.gesture = nil
	if gesture and gesture.selection_frame_gesture then
		end_frame(self, gesture.selection_frame_gesture)
		self:update_hover()
		return
	end
	if gesture and gesture.paint_gesture then end_stroke(self, gesture) end
	if gesture and gesture.dragging_path and not gesture.is_finished then send_drag_event(find_node(self, gesture.dragging_path), x, y, false, gesture.modifiers, true) end
	if not gesture or gesture.is_finished or gesture.scrolling_view_path or gesture.dragging_path then
		self:update_hover()
		return
	end
	local path, is = find_pressable_node(self, gesture.paths)
	local node, press, copy = find_node(self, path), is and is.press, is and is.get_copied_text
	if is and is.text_field then
		if node and gesture.field_path_with_pressed_selection then press_text_field(node, is.text_field, x, y, 1, false) end
		local text = copy and copy(false)
		if text then self.clipboard.set_text("primary", text) end
	elseif node and is and press and not is.is_disabled and does_press_count(node, gesture, x, y) then
		-- A release somewhere else doesn't press anything.
		local at_x, at_y = element_tree.point_to_node_coordinates(node, x, y)
		press({ x = at_x - node.drawn_x, y = at_y - node.drawn_y, element_width = node.width, element_height = node.height, press_count = gesture.press_count, is_shift_pressed = gesture.modifiers.is_shift_pressed,
			is_ctrl_pressed = gesture.modifiers.is_ctrl_pressed, device = gesture.modifiers.device })
		self.ui:process_item_queries()
	end
	self:update_hover()
end

-- Ends the gesture without an effect, because the system canceled it.
function Input:cancel_gesture()
	--: returns()
	local pointing, gesture = self.raw_pointer_press, self.gesture
	if gesture and gesture.selection_frame_gesture then end_frame(self, gesture.selection_frame_gesture) end
	if gesture and gesture.paint_gesture then end_stroke(self, gesture) end
	self.gesture, self.raw_pointer_press, self.pan_gesture = nil, nil, nil
	-- An element that has received the press would otherwise wait for its release.
	if pointing then press_node_at(find_node(self, pointing.path), create_pointer_input("release", self.x, self.y, pointing.button, pointing.modifiers, 0, 0, 0)) end
	self:update_hover()
end

-- Returns the shape of the pointer: that of the innermost element that can be pressed there. During a gesture, such as selecting text, the
-- shape of its element is kept.
function Input:get_cursor_shape()
	--: returns(String)
	if self.pan_gesture then return "grabbing" elseif self.panning_mode then return "grab" end
	local node = find_node(self, self.ui.tree_state.hovered_path)
	local control = get_control(node)
	if not node or not control then return "default" end
	local cursor_shape_at, own = control.find_cursor_shape_at, control.cursor_shape or control.text_field and "text" or "default"
	local gesture = self.gesture
	if not cursor_shape_at or gesture and gesture.selecting_field_path then return own end
	local x, y = element_tree.point_to_node_coordinates(node, self.x, self.y)
	return cursor_shape_at(x - node.drawn_x + (control.text_field and element_tree.get_hidden_start_width(node) or 0), y - node.drawn_y) or own
end

-- Must be called when the pointer leaves the window.
function Input:leave_window()
	--: returns()
	self.is_pointer_inside = false
	self:update_hover()
end

-- Returns whether an element at a point handles zooming with Ctrl and the wheel itself.
function Input:can_zoom_at(x, y)
	--: is(x, Number); is(y, Number)
	--: returns(Boolean)
	process_pending_updates(self)
	for _, node in ipairs(self:list_nodes_at(x, y)) do
		local control = node.element.control
		if control and control.zoom_at then return true end
	end
	return false
end

-- Returns whether anything scrolled.
function Input:scroll_wheel(x, y, dy, dx, is_ctrl_pressed)
	--: is(x, Number)
	--: is(y, Number)
	--: is(dy, Number)
	--: is(dx, Optional(Number))
	--: is(is_ctrl_pressed, Optional(Boolean))
	--: returns(Boolean)
	process_pending_updates(self)
	if is_ctrl_pressed then
		for _, node in ipairs(self:list_nodes_at(x, y)) do
			local control = node.element.control
			local zoom = control and control.zoom_at
			if zoom then
				local at_x, at_y = element_tree.point_to_node_coordinates(node, x, y)
				zoom(dy, at_x - node.drawn_x, at_y - node.drawn_y)
				return true
			end
		end
	end
	local now_ms, path = self.now_ms(), self.wheel_target_path
	if path and now_ms - self.last_wheel_time_ms < WHEEL_TARGET_HOLD_MS and find_node(self, path) then
		self.last_wheel_time_ms = now_ms
		if press_node_at(find_node(self, path), create_pointer_input("wheel", x, y, nil, nil, 0, dx or 0, dy)) then return true end
		return self.ui:scroll_by(path, dy, dx)
	end
	self.wheel_target_path = nil
	for _, node in ipairs(self:list_nodes_at(x, y)) do
		if press_node_at(node, create_pointer_input("wheel", x, y, nil, nil, 0, dx or 0, dy)) then
			self.wheel_target_path, self.last_wheel_time_ms = node.path, now_ms
			return true
		end
		local control = node.element.control
		local bar = control and control.wheel_scroll_bar
		local view = node.element.discriminator == "view" and node.path or bar and bar.view_path
		if view and self.ui:scroll_by(view, dy, dx) then
			self.wheel_target_path, self.last_wheel_time_ms = view, now_ms
			return true
		end
	end
	return false
end

-- Keys and focus --------------------------------------------------------------------------

-- Moves the focus to the next or previous focusable element, in the order of the description. Also works if the current element isn't
-- focusable anymore.
function Input:move_focus(is_backward)
	--: is(is_backward, Boolean)
	--: returns()
	-- The key may already have closed something.
	process_pending_updates(self)
	local found, focus = {}, self.ui.tree_state.focused_path
	--: is(found, List(String))
	element_tree.collect_tab_stops(self.ui:find_blocking_overlay() or self.ui.root, found, focus)
	if #found == 0 then return end
	local at = is_backward and 1 or 0
	for i, path in ipairs(found) do
		if path == focus then at = i end
	end
	at = at + (is_backward and -1 or 1)
	self.ui:set_focus(found[(at - 1) % #found + 1], true)
end

-- Returns the command if the key event is for cut, copy or paste: Ctrl with X, C or V, or the older equivalents.
local function find_clipboard_command(key_event)
	--: is(key_event, controls.Key)
	--: returns(Boolean, Boolean, Boolean)
	local ctrl, shift, key = key_event.is_ctrl_pressed and not key_event.is_alt_pressed and not key_event.is_super_pressed, key_event.is_shift_pressed, key_event.key_name
	return ctrl and key == "x" or shift and key == "delete", ctrl and (key == "c" or key == "insert"), ctrl and key == "v" or shift and key == "insert"
end

local function run_clipboard_command(self, key_event)
	--: is(self, Input)
	--: is(key_event, controls.Key)
	--: returns(Boolean)
	local clipboard_command, copy, paste = find_clipboard_command(key_event)
	if not clipboard_command and not copy and not paste then return false end
	local node = find_node(self, self.ui.tree_state.focused_path)
	while node do
		local control = node.element.control
		local give, take, offers, paste_data_offer = control and control.get_copied_text, control and control.paste_text, control and control.create_data_source, control and control.paste_data_offer
		local offer, data_offer = self.clipboard.set_data_source, self.clipboard.get_data_offer
		if paste and paste_data_offer and data_offer then
			local now = data_offer("clipboard")
			if now then paste_data_offer(now) end
			return true
		elseif not paste and offers and offer then
			local now = offers(clipboard_command or false)
			if now then offer("clipboard", now) end
			return true
		end
		if paste and take then
			self.clipboard.read_text("clipboard", function(text)
				if text then take(text) end
			end)
			return true
		elseif not paste and give then
			local text = give(clipboard_command or false)
			if text then self.clipboard.set_text("clipboard", text) end
			return true
		end
		if element_tree.get_overlay_placement(node.element) then return false end
		node = node.parent
	end
	return false
end

-- Pastes this data at the focus, instead of the content of the clipboard. Returns whether anything accepted it.
function Input:paste_data_offer(data_offer)
	--: is(data_offer, data_exchange.DataOffer)
	--: returns(Boolean)
	local node = find_node(self, self.ui.tree_state.focused_path)
	while node do
		local control = node.element.control
		local paste_data_offer, take = control and control.paste_data_offer, control and control.paste_text
		if paste_data_offer then
			paste_data_offer(data_offer)
			return true
		elseif take and data_exchange.find_text_type(data_offer.types) then
			data_exchange.read_text(data_offer, function(text) if text then take(text) end end)
			return true
		end
		if element_tree.get_overlay_placement(node.element) then return false end
		node = node.parent
	end
	return false
end

-- Returns the text field at a point into which something can be dropped, and the position in its text.
local function find_text_drop_target(self, x, y)
	--: is(self, Input); is(x, Number); is(y, Number)
	--: returns(Optional(element_tree.Node), Optional(text_fields.Field), Number)
	local paths = {} --: is(paths, List(String))
	for i, node in ipairs(self:list_nodes_at(x, y)) do paths[i] = node.path end
	local path, is = find_pressable_node(self, paths)
	local node, field = find_node(self, path), is and is.text_field
	if not node or not is or not field or not is.paste_text or not field.edited_text.can_change then return nil, nil, 0 end
	local at_x, at_y = element_tree.point_to_node_coordinates(node, x, y)
	local own = at_x - node.drawn_x + element_tree.get_hidden_start_width(node)
	if text_field_renderer.get_editor(field):is_in_base(own) then return nil, nil, 0 end
	return node, field, (text_field_renderer.get_editor(field):position_at(own, at_y - node.drawn_y))
end

-- Must be called while something is dragged over the UI. If the point is over a text field that accepts text, shows where it would be
-- inserted. Returns the accepted media type, or nil.
function Input:drag_over(x, y, data_offer)
	--: is(x, Number); is(y, Number); is(data_offer, data_exchange.DataOffer)
	--: returns(Optional(String))
	local as = data_exchange.find_text_type(data_offer.types)
	local node, _, at = nil, nil, 0 --: is(node, Optional(element_tree.Node))
	if as then node, _, at = find_text_drop_target(self, x, y) end
	local before = find_node(self, self.drop_target_path)
	if before and before ~= node then element_tree.set_drop_position(before, nil) end
	self.drop_target_path = node and node.path or nil
	if not node then return nil end
	element_tree.set_drop_position(node, at)
	return as
end

-- Must be called when nothing is dragged over the UI anymore.
function Input:end_drag_over()
	--: returns()
	local before = find_node(self, self.drop_target_path)
	if before then element_tree.set_drop_position(before, nil) end
	self.drop_target_path = nil
end

-- Inserts what was dropped into the text at a point. If it comes from the same text, moves it.
function Input:drop_data_offer(x, y, data_offer)
	--: is(x, Number); is(y, Number); is(data_offer, data_exchange.DataOffer)
	--: returns()
	local node, field, at = find_text_drop_target(self, x, y)
	local lifted = self.dragged_text_source
	self.dragged_text_source = nil
	self:end_drag_over()
	if not node or not field then return data_offer.finish_reading() end
	local paste = node.element.control and node.element.control.paste_text
	self.ui:set_focus(node.path, false)
	if lifted and lifted.path == node.path and field:has_content(lifted.version) then
		field.edited_text:move(at)
		field:record_change()
		return data_offer.finish_reading()
	end
	field.edited_text:select(at, at)
	field:record_change()
	data_exchange.read_text(data_offer, function(text)
		data_offer.finish_reading()
		if text and paste then paste(text) end
	end)
end

-- Returns by how many items a key moves, or nil if the node isn't a view whose layout supports this key.
-- active: the active item. nil: the one that was active when the view was last drawn.
local function find_item_delta(node, key, rtl, active)
	--: is(node, element_tree.Node)
	--: is(key, Optional(String))
	--: is(rtl, Boolean)
	--: is(active, Optional(String))
	local element, view_state, control = node.element, node.view_state, node.element.control
	local field = control and control.text_field
	if field and field.edited_text.multiline then
		local line, view = text_field_renderer.get_editor(field).layout.lines[1], node.parent
		while view and not view.view_state do view = view.parent end
		local page = view and line and max(1, floor(view.height / line.height) - 1) or 1
		return key == "up" and -1 or key == "down" and 1 or key == "page_up" and -page or key == "page_down" and page or nil
	end
	if element.discriminator ~= "view" or not view_state or not key then return nil end
	active = active or control and control.active_item_key
	return element.scrolling_layout.find_item_delta_for_key(key, { width = node.width, height = node.height, is_right_to_left = rtl }, max(1, view_state.last_index - view_state.first_index),
		active and element.item_source.find_index_of(active) or 0, element.item_source.count_items())
end

-- Returns the outermost element with a `control`.
local function find_outermost_control_node(node)
	--: is(node, element_tree.Node)
	--: returns(Optional(element_tree.Node))
	if node.element.control then return node end
	for _, child in ipairs(node.children) do
		local outermost_control_node = find_outermost_control_node(child)
		if outermost_control_node then return outermost_control_node end
	end
	return nil
end

-- In logical pixels. 1 and -1 stand for almost the height of the view.
local SCROLL_DISTANCE_BY_KEY = { up = -40, down = 40, page_up = -1, page_down = 1 }
--: is(SCROLL_DISTANCE_BY_KEY, Map(String, Number))
local HORIZONTAL_SCROLL_DISTANCE_BY_KEY = { left = -40, right = 40 }
--: is(HORIZONTAL_SCROLL_DISTANCE_BY_KEY, Map(String, Number))

-- Passes a key event to the focused element, and then outward until an element handles it. Without a focus, only the outermost element gets
-- it, like the body of a web page.
local function dispatch_key(self, key_event)
	--: is(self, Input)
	--: is(key_event, controls.Key)
	--: returns(Boolean)
	process_pending_updates(self)
	local is_kept = self:does_focused_element_capture_key(key_event)
	if not is_kept and run_clipboard_command(self, key_event) then return true end
	local top, node = self.ui:find_blocking_overlay(), find_node(self, self.ui.tree_state.focused_path)
	if not node or top and not element_tree.is_node_inside(node, top) then
		node = find_outermost_control_node(top or self.ui.root)
		-- Without a focus, Tab moves the focus into a text field instead of being entered into it.
		local control = get_control(node)
		if control and control.text_field and key_event.key_name == "tab" then node = nil end
	end
	if node and not is_kept and (key_event.key_name == "menu" or key_event.key_name == "f10" and key_event.is_shift_pressed) and not key_event.is_repeat then
		-- Opens the context menu below the active item or the focused element.
		local control, items = node.element.control, node.view_state and node.view_state.nodes_by_item_key
		local item = control and control.active_item_key and items and items[control.active_item_key] or node
		while not item.element.control and #item.children == 1 do item = item.children[1] or item end
		local x, y, _, height = element_tree.compute_visible_box(item)
		if open_context_menu(item, x, y + height, "keyboard") then return true end
	end
	while node do
		local control = node.element.control
		local key = control and control.on_key
		local path = node.path
		key_event.item_delta = find_item_delta(node, key_event.key_name, self.ui.tree_state.person.is_right_to_left, nil)
		key_event.compute_item_delta_from = key_event.item_delta and function(active)
			local now = find_node(self, path)
			return now and find_item_delta(now, key_event.key_name, self.ui.tree_state.person.is_right_to_left, active)
		end or nil
		if key and control and not control.is_disabled and key(key_event) then return true end
		local view = node.element.discriminator == "view" and node or find_node(self, control and control.key_scroll_bar and control.key_scroll_bar.view_path)
		if view and not key_event.is_ctrl_pressed and not key_event.is_alt_pressed and not key_event.is_super_pressed then
			-- As in browsers, keys that no element handles scroll the view.
			local by = SCROLL_DISTANCE_BY_KEY[key_event.key_name or ""]
			if by and self.ui:scroll_by(view.path, by * (abs(by) == 1 and view.height * 0.9 or 1)) then return true end
			local across = HORIZONTAL_SCROLL_DISTANCE_BY_KEY[key_event.key_name or ""]
			if across and self.ui:scroll_by(view.path, 0, across) then return true end
		end
		if node.element.discriminator == "group" and node.element.should_block_key_propagation then break end
		node = node.parent
	end
	local focus = get_control(find_node(self, self.ui.tree_state.focused_path))
	if key_event.key_name == "tab" and (not key_event.is_ctrl_pressed or focus and focus.should_capture_key) then
		self:move_focus(key_event.is_shift_pressed)
		return true
	end
	return false
end

-- Returns whether the focused element receives a key before shortcuts are checked (controls.ControlProperties.should_capture_key).
function Input:does_focused_element_capture_key(key_event)
	--: is(key_event, controls.Key)
	--: returns(Boolean)
	local control = get_control(find_node(self, self.ui.tree_state.focused_path))
	local keeps = control and control.should_capture_key
	return keeps ~= nil and keeps(key_event)
end

-- Returns whether the focused element uses a key: as a key that it captures, or to copy or paste. The key must not trigger anything outside
-- of the window's content then.
function Input:can_focused_element_handle_key(key_event)
	--: is(key_event, controls.Key)
	--: returns(Boolean)
	if self:does_focused_element_capture_key(key_event) then return true end
	local control, clipboard_command, copy, paste = get_control(find_node(self, self.ui.tree_state.focused_path)), find_clipboard_command(key_event)
	return control ~= nil and ((clipboard_command or copy) and control.get_copied_text ~= nil or paste and control.paste_text ~= nil)
end

-- Cancels the current selection frame and restores the previous selection, or cancels painting and restores all values. Returns whether
-- there was one of these. Must be called for Escape before anything else handles the key.
function Input:cancel_selection_frame_or_painting()
	--: returns(Boolean)
	local gesture = self.gesture
	local framing, painting = gesture and gesture.selection_frame_gesture, gesture and gesture.paint_gesture
	if painting then
		self.gesture = nil
		-- The code that records undo steps restores its state first. `set_checked` is only called for values that still differ after that.
		painting.set_stroke_phase("canceled")
		process_pending_updates(self)
		for i = #painting.changed_paths, 1, -1 do
			local path = painting.changed_paths[i] or ""
			local is = has_paintable_value(find_node(self, path))
			local set_checked = is and is.set_checked
			if is and set_checked and is.checked_state ~= painting.previous_values_by_path[path] then
				set_checked(painting.previous_values_by_path[path] == "true")
				self.ui:process_item_queries()
				process_pending_updates(self)
			end
		end
		self.ui:process_item_queries()
		self:update_hover()
		return true
	end
	if not framing then return false end
	local control = get_control(find_node(self, framing.path))
	local canceled = control and control.selection_frame and control.selection_frame.on_cancel
	end_frame(self, framing)
	self.gesture = nil
	if canceled then canceled() end
	self.ui:process_item_queries()
	return true
end

-- Returns whether the key was handled.
function Input:press_key(key_event)
	--: is(key_event, controls.Key)
	--: returns(Boolean)
	if key_event.key_name == "escape" and self:cancel_selection_frame_or_painting() then return true end
	local taken = dispatch_key(self, key_event)
	-- Like :focus-visible in browsers: the focus is only shown when the user uses the keyboard.
	local tree_state = self.ui.tree_state
	local focus = tree_state.focused_path
	local control = get_control(find_node(self, focus))
	if taken and focus and not tree_state.is_focused_by_keyboard and control and not control.text_field then self.ui:set_focus(focus, true) end
	self.ui:process_item_queries()
	return taken
end

-- Hides the focus indicator until the user uses the keyboard again. Must be called for each button press anywhere in the window.
function Input:hide_focus_indicator()
	--: returns()
	local tree_state = self.ui.tree_state
	if tree_state.focused_path and tree_state.is_focused_by_keyboard then self.ui:set_focus(tree_state.focused_path, false) end
end

-- Returns whether the focused text field uses a key, so that shortcuts for the same key must not be triggered. A field that can be edited
-- uses all keys. A read-only field uses those for copying and pasting, and those that would delete text, so that they don't delete the file
-- by mistake. e: nil if there is no key.
function Input:does_text_field_take_key(key_event)
	--: is(key_event, Optional(controls.Key))
	--: returns(Boolean)
	local control = get_control(find_node(self, self.ui.tree_state.focused_path))
	local field = control and control.text_field
	if not field then return false end
	return field.edited_text.can_change or key_event ~= nil and (key_event.key_name == "delete" or key_event.key_name == "backspace" or self:can_focused_element_handle_key(key_event))
end

-- Returns the text field with the focus and the position of its text on the screen, or nil.
function Input:get_focused_text_field()
	--: returns(Optional(text_fields.Field), Number, Number)
	local node = find_node(self, self.ui.tree_state.focused_path)
	local control = get_control(node)
	if node and control and control.text_field then
		local x, y = element_tree.compute_visible_box(node)
		return control.text_field, x - element_tree.get_hidden_start_width(node), y
	end
	return nil, 0, 0
end

M.Input = Input

return M
