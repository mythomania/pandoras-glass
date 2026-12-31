-- Controls that are shown next to a window's content, because they're easier to use there and don't cover anything. If there's no space, such as at the edge of the
-- screen, they are placed over the edge instead. They appear when the pointer is over the content or when requested, and stay while the pointer moves to them or is on them (WCAG 1.4.13).
--
--   beside.new({ controls, place, open, told, is_open }) -> beside. is_open(): whether something that was opened from a control is open, such as a menu; as long as it is, all controls stay that are there. controls(): the current ones, in order: those on the same side stand next to each other
--     place(control, before, above, no_room, past, is_back) -> its ui.attached_popup Place. before: the box of the one before it on that side, or in the same box `at`, as near:box() has it. above: for a corner at the bottom, the box around those on the side "bottom", which are between it and the window. no_room: below those there was none, so the compositor has put it on them
--       past: it begins a line of its own, and this is the box around all that are before it on its side: it goes beyond that, away from the window. is_back: to the other side of that box instead, as beyond it there was no room either
--     inside(control) -> the row that is between this control's and the window, as "tabs", or nil: its box is `above` then, as for the bottom
--   No two on a side cover each other, and none covers the row between it and the window: where the compositor has put one onto those, as the screen ends there, it begins a new line (`past`), and what begins a row goes to the other side of the row between (`no_room`). That is found out before it's drawn first, and
--     one that was drawn isn't moved to another line while the pointer is in its row. Those with a box `at` are outside of this: they stand in a column anyway
--     gap: between two in a row (logical pixels)
--     open(control, place, pointer) -> a ui.attached_popup for it, or nil
--     told(what, key, x, y): pointer events on a control: "enter", "over" when it moves and "leave"; for `raw` controls also "press", then "drag" when it has moved far enough and "move" from then on, and at the end "drop", or "click" if it hasn't been dragged
--   Control: key. side: "top", "right", "bottom", "left", or a corner such as "top_right". at: the box in the window that `side` refers to, instead of the whole window (logical pixels). make: creates its content. is_kept: it's shown wherever the pointer is
--   beside:over(is_over): whether the pointer is over the content, each time that it moves. beside:rest(): they disappear until it moves again. beside:hide(): until the pointer enters again. beside:call(): shows the controls without a pointer
--   While the pointer is in a row, and until it has been away from it for THAW_MS, no control of that row changes its place or its width, so that what the pointer is on, or goes to, is still there
--     when the button is pressed: one that is no longer among controls() keeps its room, one whose content takes another width keeps its own (ui.attached_popup's hold) unless nothing follows it, and a new one
--     comes at once only if it's after all that are there. Not while is_open(): then the person is at work there, as typing a filter, and sees what that does
--   beside:event(e) -> whether it was for one of them. beside:moved(): has to be called when the window's size has changed. beside:near(key)
--   beside:run(): opens and closes controls that are due. show(), is_drawn(), next_ms(), close(): for all of them
local elements = require("ui.elements")
local backdrop_renderer = require("backdrop.backdrop_renderer")
local attached_popup = require("ui.attached_popup")
local popups = require("window.popup")
local windows = require("window.window")

local M = {}

local abs, max, min = math.abs, math.max, math.min

-- Delays in ms before they appear, so that a pointer passing over the window doesn't trigger them, and before they disappear, so that the pointer can reach them. SLOP: how far the pointer has to move to start dragging (logical pixels).
local SHOW_DELAY_MS, HIDE_DELAY_MS, DRAG_THRESHOLD_PX = 180, 500, 4
-- How long the pointer has to be away from a row before its controls move again: longer than crossing the gap between two of them takes.
local ROW_RELEASE_DELAY_MS = 400

--: Box = { x = Number, y = Number, width = Number, height = Number }
--: AdjacentControl = {
--:   key = String, placement = String, anchor_box = Optional(Box), create_content = Function({ String }, { elements.Element }),
--:   receives_raw_pointer_input = Boolean, is_always_visible = Boolean,
--: }
--: ControlPointerCallback = Function({ String, String, Number, Number }, {})
--: ComputePopupPlacement = Function({ AdjacentControl, Optional(popups.Rect), Optional(popups.Rect), Boolean, Optional(popups.Rect), Boolean }, { attached_popup.AttachedPopupPlacement })
--: OpenAttachedPopup = Function({ AdjacentControl, attached_popup.AttachedPopupPlacement, attached_popup.PointerEventCallback }, { Optional(attached_popup.AttachedPopup) })
--: AdjacentControlsOptions = {
--:   gap_px = Number, list_controls = Function({}, { List(AdjacentControl) }), compute_popup_placement = ComputePopupPlacement,
--:   find_inner_row = Function({ AdjacentControl }, { Optional(String) }), open_popup = OpenAttachedPopup, on_pointer_event = ControlPointerCallback, now_ms = Function({}, { Number }),
--:   has_open_popup = Function({}, { Boolean }),
--: }
-- no_room: those that it stands below leave no room for it; above_y, above_h: where they were then. line: it begins a line: "after" those before it, or "back" on their other side.
-- is_fit: it's where it can stay, so it's drawn. is_seen: it has been drawn.
--: PlacedPopup = {
--:   inner_row_y = Optional(Number), inner_row_height = Optional(Number), has_no_room_below = Boolean, line_start = Optional(String), is_position_final = Boolean,
--:   was_drawn = Boolean, popup = attached_popup.AttachedPopup, placement = String, offset_x = Number, offset_y = Number, gravity = String,
--: }
--: PressedControl = { key = String, x = Number, y = Number, is_dragged = Boolean }
-- The row that the pointer is in. keys: its controls in their order, with those that are no longer asked for. was: each as it was asked for last. away_ms: since when the pointer isn't in it.
--: FrozenRow = { row_key = String, control_keys = List(String), last_controls = Map(String, AdjacentControl), pointer_left_at_ms = Optional(Number) }

-- The controls are asked for once in this time at most: the main loop can turn thousands of times a second, and asking takes up to a millisecond.
local MIN_REFRESH_INTERVAL_MS = 16

-- The rows that begin at the left.
local LEFT_ALIGNED_PLACEMENTS = { top_left = true, bottom_left = true } --: is(LEFT_ALIGNED_PLACEMENTS, Set(String))

-- An unfitted one is looked at again after this time, as a compositor may never say where a moved one is (ms).
local UNPLACED_CHECK_INTERVAL_MS = 100

local AdjacentControls = {}
AdjacentControls.__index = AdjacentControls

-- Whether one lies on the other, by more than the pixel that rounding can give.
local function overlaps(a, b)
	--: is(a, popups.Rect); is(b, popups.Rect)
	--: returns(Boolean)
	return a.x + 1 < b.x + b.w and b.x + 1 < a.x + a.w and a.y + 1 < b.y + b.h and b.y + 1 < a.y + a.h
end

-- The box around both.
local function unite_rects(a, b)
	--: is(a, Optional(popups.Rect)); is(b, popups.Rect)
	--: returns(popups.Rect)
	if not a then return b end
	local x, y = min(a.x, b.x), min(a.y, b.y)
	return { x = x, y = y, w = max(a.x + a.w, b.x + b.w) - x, h = max(a.y + a.h, b.y + b.h) - y }
end

-- how: as One's line. span: the box around those before it on its side.
local function compute_placement(self, control, before, above, span, how, no_room)
	--: is(self, AdjacentControls); is(control, AdjacentControl); is(before, Optional(popups.Rect)); is(above, Optional(popups.Rect))
	--: is(span, Optional(popups.Rect)); is(how, Optional(String)); is(no_room, Boolean)
	--: returns(attached_popup.AttachedPopupPlacement)
	if not how or not span then return self.options.compute_popup_placement(control, before, above, no_room, nil, false) end
	-- Back from all that is on that side of the window.
	return self.options.compute_popup_placement(control, nil, above, no_room, how == "back" and above and unite_rects(above, span) or span, how == "back")
end

local function has_different_placement(one, place)
	--: is(one, PlacedPopup); is(place, attached_popup.AttachedPopupPlacement)
	--: returns(Boolean)
	return one.offset_x ~= (place.offset_x or 0) or one.offset_y ~= (place.offset_y or 0) or one.gravity ~= place.gravity
end

function M.new(o)
	--: is(o, AdjacentControlsOptions)
	--: returns(AdjacentControls)
	local self = setmetatable({ options = o, popups_by_key = {}, is_pointer_over_content = false, hovered_control_key = nil, pointer_changed_at_ms = 0, is_shown_by_request = false, is_hidden = false, pressed_control = nil, are_controls_visible = false, is_hidden_until_pointer_moves = false, had_open_popup = false, controls = {}, placed_controls = {}, row_boxes = {}, undrawn_rows = {}, frozen_row = nil, next_refresh_at_ms = 0, is_refresh_pending = false }, AdjacentControls)
	-- spans, waited: as run() left its `spans` and `waits`.
	--: is(self.row_boxes, Map(String, popups.Rect)); is(self.undrawn_rows, Set(String))
	--: is(self.controls, List(AdjacentControl)); is(self.placed_controls, List(AdjacentControl)); is(self.frozen_row, Optional(FrozenRow)); is(self.next_refresh_at_ms, Number)
	--: is(self.popups_by_key, Map(String, PlacedPopup)); is(self.hovered_control_key, Optional(String)); is(self.pointer_changed_at_ms, Number)
	--: is(self.pressed_control, Optional(PressedControl))
	return self
end

-- With a box of its own, a control has nothing to do with those of the window.
local function get_row_key(control)
	--: is(control, AdjacentControl)
	--: returns(String)
	local at = control.anchor_box
	return at and ("%s %d %d"):format(control.placement, at.x, at.y) or control.placement
end

local function release_row(self)
	--: is(self, AdjacentControls)
	--: returns()
	local frozen = self.frozen_row
	if not frozen then return end
	for _, key in ipairs(frozen.control_keys) do
		local one = self.popups_by_key[key]
		if one then one.popup:hold_width(false) end
	end
	self.frozen_row = nil
end

-- The pointer has come onto a control.
local function freeze_row(self, key)
	--: is(self, AdjacentControls); is(key, String)
	--: returns()
	local frozen, row = self.frozen_row, nil --: is(row, Optional(String))
	for _, control in ipairs(self.placed_controls) do if control.key == key then row = get_row_key(control) end end
	if not row then return end
	if frozen and frozen.row_key == row then
		frozen.pointer_left_at_ms = nil
		return
	end
	release_row(self)
	local new = { row_key = row, control_keys = {}, last_controls = {}, pointer_left_at_ms = nil } --: is(new, FrozenRow)
	for _, control in ipairs(self.placed_controls) do
		if get_row_key(control) == row and self.popups_by_key[control.key] then new.control_keys[#new.control_keys + 1], new.last_controls[control.key] = control.key, control end
	end
	self.frozen_row = new
end

-- The controls to place: those that are asked for, and for the row that the pointer is in, those that were there, in the order they had, and of the new ones only those after them.
local function list_controls_to_place(self)
	--: is(self, AdjacentControls)
	--: returns(List(AdjacentControl))
	local frozen = self.frozen_row
	if not frozen then return self.controls end
	local now, last = {}, 0 --: is(now, Map(String, AdjacentControl))
	for i, control in ipairs(self.controls) do
		if get_row_key(control) == frozen.row_key then
			now[control.key] = control
			if frozen.last_controls[control.key] then last = i end
		end
	end
	local controls = {} --: is(controls, List(AdjacentControl))
	for _, key in ipairs(frozen.control_keys) do
		local control = now[key] or frozen.last_controls[key]
		if control then frozen.last_controls[key], controls[#controls + 1] = control, control end
	end
	for i, control in ipairs(self.controls) do
		if get_row_key(control) ~= frozen.row_key then controls[#controls + 1] = control
		elseif i > last and not frozen.last_controls[control.key] then
			frozen.control_keys[#frozen.control_keys + 1], frozen.last_controls[control.key], controls[#controls + 1] = control.key, control, control
		end
	end
	return controls
end

local function should_be_visible(self)
	--: is(self, AdjacentControls)
	--: returns(Boolean)
	return self.are_controls_visible and self.options.has_open_popup() or not self.is_hidden and (self.is_pointer_over_content or self.hovered_control_key ~= nil or self.is_shown_by_request or self.pressed_control ~= nil)
end

function AdjacentControls:set_pointer_over_content(is_over)
	--: is(is_over, Boolean)
	--: returns()
	if self.is_hidden_until_pointer_moves then self.is_hidden_until_pointer_moves, self.is_hidden = false, false end
	if self.is_pointer_over_content == is_over then return end
	self.is_pointer_over_content, self.pointer_changed_at_ms = is_over, self.options.now_ms()
	if is_over then self.is_hidden = false end
end

function AdjacentControls:hide() self.is_hidden, self.is_shown_by_request, self.are_controls_visible = true, false, false end

function AdjacentControls:hide_until_pointer_moves()
	if self.is_hidden then return end
	self:hide()
	self.is_hidden_until_pointer_moves = true
end

function AdjacentControls:show_without_pointer() self.is_hidden, self.is_shown_by_request, self.are_controls_visible = false, true, true end

function AdjacentControls:find_attached_popup(key)
	--: is(key, String)
	--: returns(Optional(attached_popup.AttachedPopup))
	local one = self.popups_by_key[key]
	return one and one.popup or nil
end

local function create_pointer_callback(self, key)
	--: is(self, AdjacentControls)
	--: is(key, String)
	--: returns(attached_popup.PointerEventCallback)
	return function(what, x, y, e)
		--: is(e, windows.WindowEvent)
		local pressed = self.pressed_control
		if what == "enter" or what == "leave" then
			if what == "enter" then self.hovered_control_key, self.pointer_changed_at_ms = key, self.options.now_ms()
			elseif self.hovered_control_key == key then self.hovered_control_key, self.pointer_changed_at_ms = nil, self.options.now_ms() end
			self.options.on_pointer_event(what, key, x, y)
		end
		local is_raw = false
		for _, control in ipairs(self.options.list_controls()) do if control.key == key then is_raw = control.receives_raw_pointer_input end end
		if not is_raw then
			if what == "move" then self.options.on_pointer_event("over", key, x, y) end
			return false
		end
		if what == "press" and e.discriminator == "pointer_button" and e.button == 1 then
			local new = { key = key, x = x, y = y, is_dragged = false } --: is(new, PressedControl)
			self.pressed_control = new
			self.options.on_pointer_event("press", key, x, y)
			return true
		elseif what == "press" then return true
		elseif what == "move" and pressed then
			if not pressed.is_dragged then
				if max(abs(x - pressed.x), abs(y - pressed.y)) < DRAG_THRESHOLD_PX then return true end
				pressed.is_dragged = true
				self.options.on_pointer_event("drag", pressed.key, pressed.x, pressed.y)
			end
			-- The callback may have called let_go.
			if self.pressed_control then self.options.on_pointer_event("move", pressed.key, x, y) end
			return true
		elseif what == "release" and pressed then
			self.pressed_control = nil
			self.options.on_pointer_event(pressed.is_dragged and "drop" or "click", pressed.key, x, y)
			return true
		end
		return false
	end
end

-- Has to be called when the system takes over the drag.
function AdjacentControls:cancel_press()
	self.pressed_control, self.hovered_control_key = nil, nil
	release_row(self)
end

function AdjacentControls:add_backdrop_areas(out)
	--: is(out, List(backdrop_renderer.BackdropArea))
	--: returns()
	local keys = {} --: is(keys, List(String))
	for key in pairs(self.popups_by_key) do keys[#keys + 1] = key end
	table.sort(keys)
	for _, key in ipairs(keys) do
		local one = self.popups_by_key[key]
		if one then one.popup:add_backdrop_areas(out) end
	end
end

function AdjacentControls:handle_event(e)
	--: is(e, windows.WindowEvent)
	--: returns(Boolean)
	for _, one in pairs(self.popups_by_key) do
		if one.popup:handle_event(e) then return true end
	end
	return false
end

function AdjacentControls:close_all_popups()
	for _, one in pairs(self.popups_by_key) do one.popup:close() end
	self.popups_by_key, self.frozen_row, self.row_boxes, self.undrawn_rows = {}, nil, {}, {}
end

function AdjacentControls:update()
	-- What was opened has just been closed: from now on it counts whether the pointer is over the window or the controls.
	local is_open = self.options.has_open_popup()
	if self.had_open_popup and not is_open then self.pointer_changed_at_ms = self.options.now_ms() end
	self.had_open_popup = is_open
	local wanted, waited = should_be_visible(self), self.options.now_ms() - self.pointer_changed_at_ms
	if wanted ~= self.are_controls_visible and waited >= (wanted and SHOW_DELAY_MS or HIDE_DELAY_MS) then self.are_controls_visible = wanted end
	local still, last = {}, {} --: is(still, Set(String)); is(last, Map(String, PlacedPopup))
	local is_new = {} --: is(is_new, Set(String))
	-- Of each row, as far as the loop has come. spans: the box around all of it; lines: around its last line. moves: one of it isn't where it stays yet, so nothing is known of what
	-- follows it. waits: not all of it is drawn, so what stands beyond the row waits.
	local spans, lines = {}, {} --: is(spans, Map(String, popups.Rect)); is(lines, Map(String, popups.Rect))
	local moves, waits = {}, {} --: is(moves, Set(String)); is(waits, Set(String))
	local was_spans, was_waited = self.row_boxes, self.undrawn_rows --: is(was_spans, Map(String, popups.Rect)); is(was_waited, Set(String))
	local now = self.options.now_ms()
	if now >= self.next_refresh_at_ms then
		self.controls, self.next_refresh_at_ms, self.is_refresh_pending = self.options.list_controls(), now + MIN_REFRESH_INTERVAL_MS, false
	else self.is_refresh_pending = true end
	local frozen, on = self.frozen_row, self.hovered_control_key
	if frozen and (is_open or self.is_hidden or frozen.pointer_left_at_ms and now - frozen.pointer_left_at_ms >= ROW_RELEASE_DELAY_MS) then release_row(self) end
	if on and not is_open and not self.is_hidden then freeze_row(self, on) end
	frozen = self.frozen_row
	if frozen and not on and not frozen.pointer_left_at_ms then frozen.pointer_left_at_ms = now end
	self.placed_controls = list_controls_to_place(self)
	for _, control in ipairs(self.placed_controls) do
		if self.are_controls_visible or control.is_always_visible or frozen and frozen.row_key == get_row_key(control) then
			still[control.key] = true
			local there = self.popups_by_key[control.key]
			if there and (there.placement ~= control.placement or there.popup.is_closed) then
				there.popup:close()
				there = nil
			end
			local at, row = control.anchor_box, get_row_key(control)
			-- A control's popup reaches over those that follow it in its row (near's lead), and Hyprland gives the pointer to the popup that was opened last wherever its box is,
			-- whatever its input region says. So one that follows a new one is opened anew, after it: otherwise a control that was there first, as one that is kept while the
			-- window loads, lies under its neighbors and takes no clicks.
			if there and is_new[row] and not at then
				there.popup:close()
				self.popups_by_key[control.key], there = nil, nil
				if self.hovered_control_key == control.key then self.hovered_control_key = nil end
			end
			local before, box = last[row], nil --: is(box, Optional(popups.Rect))
			if before then
				box = before.popup:get_box()
				-- It goes next to where the other one really is, as the screen's edge can have moved that: so once that one is drawn.
				if not box or not at and not before.was_drawn then
					waits[row] = true
					continue
				end
			end
			local above = nil --: is(above, Optional(popups.Rect))
			if control.placement ~= "bottom" and control.placement:find("^bottom") and not at then
				-- As the run before this one left them if this one hasn't come to them: the row that the pointer is in comes first.
				local is_reached = last.bottom ~= nil or waits.bottom
				if waits.bottom or not is_reached and was_waited.bottom then
					waits[row] = true
					continue
				end
				above = is_reached and spans.bottom or was_spans.bottom
			elseif not at then
				-- A row that is between its own and the window, as the tab strip: as the run before this one left it, since it may come later in the order.
				local inner = self.options.find_inner_row(control)
				if inner and was_waited[inner] then
					waits[row] = true
					continue
				end
				above = inner and was_spans[inner] or nil
			end
			if there and above and (there.inner_row_y ~= above.y or there.inner_row_height ~= above.h) then there.inner_row_y, there.inner_row_height, there.has_no_room_below = above.y, above.h, false end
			local span, line = spans[row], lines[row]
			local how, no_room = nil, false --: is(how, Optional(String))
			if there then how, no_room = there.line_start, there.has_no_room_below end
			-- What follows another one in its line is on the same side of the rows between as that one.
			if before and not at and not how then no_room = before.has_no_room_below end
			local place = compute_placement(self, control, box, above, span, how, no_room)
			local is_other = there ~= nil and has_different_placement(there, place)
			if there and at then there.is_position_final = true
			elseif there and not is_other and not moves[row] and there.popup:is_placement_confirmed() then
				local rect = there.popup:get_box()
				-- One that was drawn stays in its line while the pointer is in the row.
				if rect and not (frozen and frozen.row_key == row and there.was_drawn) then
					local against = how and span or line
					local is_on_above = above ~= nil and not no_room and overlaps(rect, above)
					-- What begins its row or a line goes to the other side of the rows between it and the window; another one begins a line first.
					if is_on_above and (how or not box) then no_room = true
					elseif how ~= "back" and (is_on_above or against and overlaps(rect, against)) then how = how and "back" or "after" end
				end
				if no_room ~= there.has_no_room_below or how ~= there.line_start then
					there.has_no_room_below, there.line_start = no_room, how
					place = compute_placement(self, control, box, above, span, how, no_room)
					is_other = has_different_placement(there, place)
				elseif rect then there.is_position_final = true end
			end
			if there and is_other then
				moves[row] = true
				if there.was_drawn then
					there.offset_x, there.offset_y, there.gravity = place.offset_x or 0, place.offset_y or 0, place.gravity
					there.popup:set_placement(place)
				else
					-- A popup that wasn't drawn yet can't be moved (xdg_popup.reposition), and needn't be: it's opened where it belongs.
					there.popup:close()
					self.popups_by_key[control.key], there = nil, nil
					if self.hovered_control_key == control.key then self.hovered_control_key = nil end
				end
			end
			if not there then
				local near = self.options.open_popup(control, place, create_pointer_callback(self, control.key))
				if near then
					is_new[row] = true
					local new = { inner_row_y = above and above.y, inner_row_height = above and above.h, has_no_room_below = no_room, line_start = how, is_position_final = false, was_drawn = false, popup = near, placement = control.placement, offset_x = place.offset_x or 0, offset_y = place.offset_y or 0, gravity = place.gravity } --: is(new, PlacedPopup)
					there = new
					self.popups_by_key[control.key] = there
				end
			end
			if not (there and there.was_drawn) then waits[row] = true end
			if there then
				last[row] = there
				local rect = there.popup:get_box()
				if not there.is_position_final or not there.popup:is_placement_confirmed() then moves[row] = true end
				-- While its size changes it has no box, and what stands beyond its row keeps its place.
				if not rect then waits[row] = true end
				if rect and not at then
					spans[row] = unite_rects(span, rect)
					lines[row] = how and rect or unite_rects(line, rect)
				end
			end
		end
	end
	if frozen then
		-- The last one moves nothing when its width changes.
		for i, key in ipairs(frozen.control_keys) do
			local one = self.popups_by_key[key]
			if one then one.popup:hold_width(i < #frozen.control_keys) end
		end
	end
	for key, one in pairs(self.popups_by_key) do
		if not still[key] then
			one.popup:close()
			self.popups_by_key[key] = nil
			if self.hovered_control_key == key then self.hovered_control_key = nil end
		end
	end
	self.row_boxes, self.undrawn_rows = spans, waits
	-- The edge of the screen has to move a whole row, instead of one control onto the other.
	local taken = {} --: is(taken, Map(String, Number))
	for i = #self.placed_controls, 1, -1 do
		local control = self.placed_controls[i]
		local one = control and self.popups_by_key[control.key]
		if control and one and LEFT_ALIGNED_PLACEMENTS[control.placement] and not control.anchor_box then
			local by = taken[control.placement] or 0
			if one.was_drawn then one.popup:set_trailing_space(by) end
			-- What begins a line has its own room, and leaves the line before it alone.
			taken[control.placement] = one.line_start and 0 or by + one.popup.w + self.options.gap_px
		end
	end
end

function AdjacentControls:show_popups()
	self:update()
	for _, one in pairs(self.popups_by_key) do
		if one.is_position_final then
			one.popup:draw_if_changed()
			if not one.was_drawn and one.popup:get_box() then one.was_drawn = true end
		end
	end
end

function AdjacentControls:is_drawn()
	for _, one in pairs(self.popups_by_key) do if one.is_position_final and not one.popup:is_drawn() then return false end end
	return true
end

function AdjacentControls:get_ms_until_next_event()
	--: returns(Optional(Number))
	local least = nil --: is(least, Optional(Number))
	local wanted = should_be_visible(self)
	if wanted ~= self.are_controls_visible then least = max(0, self.pointer_changed_at_ms + (wanted and SHOW_DELAY_MS or HIDE_DELAY_MS) - self.options.now_ms()) end
	if self.is_refresh_pending then least = min(least or MIN_REFRESH_INTERVAL_MS, max(0, self.next_refresh_at_ms - self.options.now_ms())) end
	local frozen = self.frozen_row
	local away_ms = frozen and frozen.pointer_left_at_ms
	if away_ms then least = min(least or ROW_RELEASE_DELAY_MS, max(0, away_ms + ROW_RELEASE_DELAY_MS - self.options.now_ms())) end
	for _, one in pairs(self.popups_by_key) do
		local other = one.popup:get_ms_until_next_event()
		if not one.is_position_final then other = min(other or UNPLACED_CHECK_INTERVAL_MS, UNPLACED_CHECK_INTERVAL_MS) end
		if other then least = min(least or other, other) end
	end
	return least
end

function AdjacentControls:close() self:close_all_popups() end

M.AdjacentControls = AdjacentControls

return M
