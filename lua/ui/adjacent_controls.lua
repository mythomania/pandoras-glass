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
local behinds = require("backdrop.backdrop_renderer")
local nears = require("ui.attached_popup")
local popups = require("window.popup")
local windows = require("window.window")

local M = {}

local abs, max, min = math.abs, math.max, math.min

-- Delays in ms before they appear, so that a pointer passing over the window doesn't trigger them, and before they disappear, so that the pointer can reach them. SLOP: how far the pointer has to move to start dragging (logical pixels).
local COME_MS, GO_MS, SLOP = 180, 500, 4
-- How long the pointer has to be away from a row before its controls move again: longer than crossing the gap between two of them takes.
local THAW_MS = 400

--: Box = { x = Number, y = Number, width = Number, height = Number }
--: Control = {
--:   key = String, placement = String, anchor_box = Optional(Box), create_content = Function({ String }, { elements.Element }),
--:   raw = Boolean, is_kept = Boolean,
--: }
--: Told = Function({ String, String, Number, Number }, {})
--: PlaceOf = Function({ Control, Optional(popups.Rect), Optional(popups.Rect), Boolean, Optional(popups.Rect), Boolean }, { nears.AttachedPopupPlacement })
--: Open = Function({ Control, nears.AttachedPopupPlacement, nears.Pointer }, { Optional(nears.Near) })
--: Options = {
--:   gap_px = Number, controls = Function({}, { List(Control) }), compute_popup_placement = PlaceOf,
--:   find_inner_row = Function({ Control }, { Optional(String) }), open = Open, on_pointer_event = Told, now_ms = Function({}, { Number }),
--:   has_open_popup = Function({}, { Boolean }),
--: }
-- no_room: those that it stands below leave no room for it; above_y, above_h: where they were then. line: it begins a line: "after" those before it, or "back" on their other side.
-- is_fit: it's where it can stay, so it's drawn. is_seen: it has been drawn.
--: One = {
--:   above_y = Optional(Number), above_h = Optional(Number), no_room = Boolean, line = Optional(String), is_fit = Boolean,
--:   is_seen = Boolean, near = nears.Near, side = String, dx = Number, dy = Number, gravity = String,
--: }
--: Pressed = { key = String, x = Number, y = Number, is_dragged = Boolean }
-- The row that the pointer is in. keys: its controls in their order, with those that are no longer asked for. was: each as it was asked for last. away_ms: since when the pointer isn't in it.
--: Frozen = { row = String, keys = List(String), was = Map(String, Control), away_ms = Optional(Number) }

-- The controls are asked for once in this time at most: the main loop can turn thousands of times a second, and asking takes up to a millisecond.
local FRESH_MS = 16

-- The rows that begin at the left.
local FROM_LEFT = { top_left = true, bottom_left = true } --: is(FROM_LEFT, Set(String))

-- An unfitted one is looked at again after this time, as a compositor may never say where a moved one is (ms).
local UNFIT_MS = 100

local Beside = {}
Beside.__index = Beside

-- Whether one lies on the other, by more than the pixel that rounding can give.
local function covers(a, b)
	--: is(a, popups.Rect); is(b, popups.Rect)
	--: returns(Boolean)
	return a.x + 1 < b.x + b.w and b.x + 1 < a.x + a.w and a.y + 1 < b.y + b.h and b.y + 1 < a.y + a.h
end

-- The box around both.
local function joined(a, b)
	--: is(a, Optional(popups.Rect)); is(b, popups.Rect)
	--: returns(popups.Rect)
	if not a then return b end
	local x, y = min(a.x, b.x), min(a.y, b.y)
	return { x = x, y = y, w = max(a.x + a.w, b.x + b.w) - x, h = max(a.y + a.h, b.y + b.h) - y }
end

-- how: as One's line. span: the box around those before it on its side.
local function place_of(self, control, before, above, span, how, no_room)
	--: is(self, Beside); is(control, Control); is(before, Optional(popups.Rect)); is(above, Optional(popups.Rect))
	--: is(span, Optional(popups.Rect)); is(how, Optional(String)); is(no_room, Boolean)
	--: returns(nears.AttachedPopupPlacement)
	if not how or not span then return self.o.compute_popup_placement(control, before, above, no_room, nil, false) end
	-- Back from all that is on that side of the window.
	return self.o.compute_popup_placement(control, nil, above, no_room, how == "back" and above and joined(above, span) or span, how == "back")
end

local function differs(one, place)
	--: is(one, One); is(place, nears.AttachedPopupPlacement)
	--: returns(Boolean)
	return one.dx ~= (place.dx or 0) or one.dy ~= (place.dy or 0) or one.gravity ~= place.gravity
end

function M.new(o)
	--: is(o, Options)
	--: returns(Beside)
	local self = setmetatable({ o = o, all = {}, is_pointer_over_content = false, hovered_control_key = nil, since = 0, is_called = false, is_hidden = false, pressed_control = nil, are_shown = false, is_resting = false, was_open = false, controls = {}, placed = {}, spans = {}, waited = {}, frozen = nil, fresh_until = 0, is_due = false }, Beside)
	-- spans, waited: as run() left its `spans` and `waits`.
	--: is(self.spans, Map(String, popups.Rect)); is(self.waited, Set(String))
	--: is(self.controls, List(Control)); is(self.placed, List(Control)); is(self.frozen, Optional(Frozen)); is(self.fresh_until, Number)
	--: is(self.all, Map(String, One)); is(self.hovered_control_key, Optional(String)); is(self.since, Number)
	--: is(self.pressed_control, Optional(Pressed))
	return self
end

-- With a box of its own, a control has nothing to do with those of the window.
local function row_of(control)
	--: is(control, Control)
	--: returns(String)
	local at = control.anchor_box
	return at and ("%s %d %d"):format(control.placement, at.x, at.y) or control.placement
end

local function thaw(self)
	--: is(self, Beside)
	--: returns()
	local frozen = self.frozen
	if not frozen then return end
	for _, key in ipairs(frozen.keys) do
		local one = self.all[key]
		if one then one.near:hold(false) end
	end
	self.frozen = nil
end

-- The pointer has come onto a control.
local function freeze(self, key)
	--: is(self, Beside); is(key, String)
	--: returns()
	local frozen, row = self.frozen, nil --: is(row, Optional(String))
	for _, control in ipairs(self.placed) do if control.key == key then row = row_of(control) end end
	if not row then return end
	if frozen and frozen.row == row then
		frozen.away_ms = nil
		return
	end
	thaw(self)
	local new = { row = row, keys = {}, was = {}, away_ms = nil } --: is(new, Frozen)
	for _, control in ipairs(self.placed) do
		if row_of(control) == row and self.all[control.key] then new.keys[#new.keys + 1], new.was[control.key] = control.key, control end
	end
	self.frozen = new
end

-- The controls to place: those that are asked for, and for the row that the pointer is in, those that were there, in the order they had, and of the new ones only those after them.
local function hold_row(self)
	--: is(self, Beside)
	--: returns(List(Control))
	local frozen = self.frozen
	if not frozen then return self.controls end
	local now, last = {}, 0 --: is(now, Map(String, Control))
	for i, control in ipairs(self.controls) do
		if row_of(control) == frozen.row then
			now[control.key] = control
			if frozen.was[control.key] then last = i end
		end
	end
	local controls = {} --: is(controls, List(Control))
	for _, key in ipairs(frozen.keys) do
		local control = now[key] or frozen.was[key]
		if control then frozen.was[key], controls[#controls + 1] = control, control end
	end
	for i, control in ipairs(self.controls) do
		if row_of(control) ~= frozen.row then controls[#controls + 1] = control
		elseif i > last and not frozen.was[control.key] then
			frozen.keys[#frozen.keys + 1], frozen.was[control.key], controls[#controls + 1] = control.key, control, control
		end
	end
	return controls
end

local function wants(self)
	--: is(self, Beside)
	--: returns(Boolean)
	return self.are_shown and self.o.has_open_popup() or not self.is_hidden and (self.is_pointer_over_content or self.hovered_control_key ~= nil or self.is_called or self.pressed_control ~= nil)
end

function Beside:set_pointer_over_content(is_over)
	--: is(is_over, Boolean)
	--: returns()
	if self.is_resting then self.is_resting, self.is_hidden = false, false end
	if self.is_pointer_over_content == is_over then return end
	self.is_pointer_over_content, self.since = is_over, self.o.now_ms()
	if is_over then self.is_hidden = false end
end

function Beside:hide() self.is_hidden, self.is_called, self.are_shown = true, false, false end

function Beside:hide_until_pointer_moves()
	if self.is_hidden then return end
	self:hide()
	self.is_resting = true
end

function Beside:call() self.is_hidden, self.is_called, self.are_shown = false, true, true end

function Beside:find_attached_popup(key)
	--: is(key, String)
	--: returns(Optional(nears.Near))
	local one = self.all[key]
	return one and one.near or nil
end

local function pointer_of(self, key)
	--: is(self, Beside)
	--: is(key, String)
	--: returns(nears.Pointer)
	return function(what, x, y, e)
		--: is(e, windows.WindowEvent)
		local pressed = self.pressed_control
		if what == "enter" or what == "leave" then
			if what == "enter" then self.hovered_control_key, self.since = key, self.o.now_ms()
			elseif self.hovered_control_key == key then self.hovered_control_key, self.since = nil, self.o.now_ms() end
			self.o.on_pointer_event(what, key, x, y)
		end
		local is_raw = false
		for _, control in ipairs(self.o.controls()) do if control.key == key then is_raw = control.raw end end
		if not is_raw then
			if what == "move" then self.o.on_pointer_event("over", key, x, y) end
			return false
		end
		if what == "press" and e.discriminator == "pointer_button" and e.button == 1 then
			local new = { key = key, x = x, y = y, is_dragged = false } --: is(new, Pressed)
			self.pressed_control = new
			self.o.on_pointer_event("press", key, x, y)
			return true
		elseif what == "press" then return true
		elseif what == "move" and pressed then
			if not pressed.is_dragged then
				if max(abs(x - pressed.x), abs(y - pressed.y)) < SLOP then return true end
				pressed.is_dragged = true
				self.o.on_pointer_event("drag", pressed.key, pressed.x, pressed.y)
			end
			-- The callback may have called let_go.
			if self.pressed_control then self.o.on_pointer_event("move", pressed.key, x, y) end
			return true
		elseif what == "release" and pressed then
			self.pressed_control = nil
			self.o.on_pointer_event(pressed.is_dragged and "drop" or "click", pressed.key, x, y)
			return true
		end
		return false
	end
end

-- Has to be called when the system takes over the drag.
function Beside:cancel_press()
	self.pressed_control, self.hovered_control_key = nil, nil
	thaw(self)
end

function Beside:backs(out)
	--: is(out, List(behinds.BackdropArea))
	--: returns()
	local keys = {} --: is(keys, List(String))
	for key in pairs(self.all) do keys[#keys + 1] = key end
	table.sort(keys)
	for _, key in ipairs(keys) do
		local one = self.all[key]
		if one then one.near:backs(out) end
	end
end

function Beside:event(e)
	--: is(e, windows.WindowEvent)
	--: returns(Boolean)
	for _, one in pairs(self.all) do
		if one.near:event(e) then return true end
	end
	return false
end

function Beside:close_all_popups()
	for _, one in pairs(self.all) do one.near:close() end
	self.all, self.frozen, self.spans, self.waited = {}, nil, {}, {}
end

function Beside:run()
	-- What was opened has just been closed: from now on it counts whether the pointer is over the window or the controls.
	local is_open = self.o.has_open_popup()
	if self.was_open and not is_open then self.since = self.o.now_ms() end
	self.was_open = is_open
	local wanted, waited = wants(self), self.o.now_ms() - self.since
	if wanted ~= self.are_shown and waited >= (wanted and COME_MS or GO_MS) then self.are_shown = wanted end
	local still, last = {}, {} --: is(still, Set(String)); is(last, Map(String, One))
	local is_new = {} --: is(is_new, Set(String))
	-- Of each row, as far as the loop has come. spans: the box around all of it; lines: around its last line. moves: one of it isn't where it stays yet, so nothing is known of what
	-- follows it. waits: not all of it is drawn, so what stands beyond the row waits.
	local spans, lines = {}, {} --: is(spans, Map(String, popups.Rect)); is(lines, Map(String, popups.Rect))
	local moves, waits = {}, {} --: is(moves, Set(String)); is(waits, Set(String))
	local was_spans, was_waited = self.spans, self.waited --: is(was_spans, Map(String, popups.Rect)); is(was_waited, Set(String))
	local now = self.o.now_ms()
	if now >= self.fresh_until then
		self.controls, self.fresh_until, self.is_due = self.o.controls(), now + FRESH_MS, false
	else self.is_due = true end
	local frozen, on = self.frozen, self.hovered_control_key
	if frozen and (is_open or self.is_hidden or frozen.away_ms and now - frozen.away_ms >= THAW_MS) then thaw(self) end
	if on and not is_open and not self.is_hidden then freeze(self, on) end
	frozen = self.frozen
	if frozen and not on and not frozen.away_ms then frozen.away_ms = now end
	self.placed = hold_row(self)
	for _, control in ipairs(self.placed) do
		if self.are_shown or control.is_kept or frozen and frozen.row == row_of(control) then
			still[control.key] = true
			local there = self.all[control.key]
			if there and (there.side ~= control.placement or there.near.is_closed) then
				there.near:close()
				there = nil
			end
			local at, row = control.anchor_box, row_of(control)
			-- A control's popup reaches over those that follow it in its row (near's lead), and Hyprland gives the pointer to the popup that was opened last wherever its box is,
			-- whatever its input region says. So one that follows a new one is opened anew, after it: otherwise a control that was there first, as one that is kept while the
			-- window loads, lies under its neighbors and takes no clicks.
			if there and is_new[row] and not at then
				there.near:close()
				self.all[control.key], there = nil, nil
				if self.hovered_control_key == control.key then self.hovered_control_key = nil end
			end
			local before, box = last[row], nil --: is(box, Optional(popups.Rect))
			if before then
				box = before.near:box()
				-- It goes next to where the other one really is, as the screen's edge can have moved that: so once that one is drawn.
				if not box or not at and not before.is_seen then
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
				local inner = self.o.find_inner_row(control)
				if inner and was_waited[inner] then
					waits[row] = true
					continue
				end
				above = inner and was_spans[inner] or nil
			end
			if there and above and (there.above_y ~= above.y or there.above_h ~= above.h) then there.above_y, there.above_h, there.no_room = above.y, above.h, false end
			local span, line = spans[row], lines[row]
			local how, no_room = nil, false --: is(how, Optional(String))
			if there then how, no_room = there.line, there.no_room end
			-- What follows another one in its line is on the same side of the rows between as that one.
			if before and not at and not how then no_room = before.no_room end
			local place = place_of(self, control, box, above, span, how, no_room)
			local is_other = there ~= nil and differs(there, place)
			if there and at then there.is_fit = true
			elseif there and not is_other and not moves[row] and there.near:is_placed() then
				local rect = there.near:box()
				-- One that was drawn stays in its line while the pointer is in the row.
				if rect and not (frozen and frozen.row == row and there.is_seen) then
					local against = how and span or line
					local is_on_above = above ~= nil and not no_room and covers(rect, above)
					-- What begins its row or a line goes to the other side of the rows between it and the window; another one begins a line first.
					if is_on_above and (how or not box) then no_room = true
					elseif how ~= "back" and (is_on_above or against and covers(rect, against)) then how = how and "back" or "after" end
				end
				if no_room ~= there.no_room or how ~= there.line then
					there.no_room, there.line = no_room, how
					place = place_of(self, control, box, above, span, how, no_room)
					is_other = differs(there, place)
				elseif rect then there.is_fit = true end
			end
			if there and is_other then
				moves[row] = true
				if there.is_seen then
					there.dx, there.dy, there.gravity = place.dx or 0, place.dy or 0, place.gravity
					there.near:set_placement(place)
				else
					-- A popup that wasn't drawn yet can't be moved (xdg_popup.reposition), and needn't be: it's opened where it belongs.
					there.near:close()
					self.all[control.key], there = nil, nil
					if self.hovered_control_key == control.key then self.hovered_control_key = nil end
				end
			end
			if not there then
				local near = self.o.open(control, place, pointer_of(self, control.key))
				if near then
					is_new[row] = true
					local new = { above_y = above and above.y, above_h = above and above.h, no_room = no_room, line = how, is_fit = false, is_seen = false, near = near, side = control.placement, dx = place.dx or 0, dy = place.dy or 0, gravity = place.gravity } --: is(new, One)
					there = new
					self.all[control.key] = there
				end
			end
			if not (there and there.is_seen) then waits[row] = true end
			if there then
				last[row] = there
				local rect = there.near:box()
				if not there.is_fit or not there.near:is_placed() then moves[row] = true end
				-- While its size changes it has no box, and what stands beyond its row keeps its place.
				if not rect then waits[row] = true end
				if rect and not at then
					spans[row] = joined(span, rect)
					lines[row] = how and rect or joined(line, rect)
				end
			end
		end
	end
	if frozen then
		-- The last one moves nothing when its width changes.
		for i, key in ipairs(frozen.keys) do
			local one = self.all[key]
			if one then one.near:hold(i < #frozen.keys) end
		end
	end
	for key, one in pairs(self.all) do
		if not still[key] then
			one.near:close()
			self.all[key] = nil
			if self.hovered_control_key == key then self.hovered_control_key = nil end
		end
	end
	self.spans, self.waited = spans, waits
	-- The edge of the screen has to move a whole row, instead of one control onto the other.
	local taken = {} --: is(taken, Map(String, Number))
	for i = #self.placed, 1, -1 do
		local control = self.placed[i]
		local one = control and self.all[control.key]
		if control and one and FROM_LEFT[control.placement] and not control.anchor_box then
			local by = taken[control.placement] or 0
			if one.is_seen then one.near:lead(by) end
			-- What begins a line has its own room, and leaves the line before it alone.
			taken[control.placement] = one.line and 0 or by + one.near.w + self.o.gap_px
		end
	end
end

function Beside:show_popups()
	self:run()
	for _, one in pairs(self.all) do
		if one.is_fit then
			one.near:draw_if_changed()
			if not one.is_seen and one.near:box() then one.is_seen = true end
		end
	end
end

function Beside:is_drawn()
	for _, one in pairs(self.all) do if one.is_fit and not one.near:is_drawn() then return false end end
	return true
end

function Beside:next_ms()
	--: returns(Optional(Number))
	local least = nil --: is(least, Optional(Number))
	local wanted = wants(self)
	if wanted ~= self.are_shown then least = max(0, self.since + (wanted and COME_MS or GO_MS) - self.o.now_ms()) end
	if self.is_due then least = min(least or FRESH_MS, max(0, self.fresh_until - self.o.now_ms())) end
	local frozen = self.frozen
	local away_ms = frozen and frozen.away_ms
	if away_ms then least = min(least or THAW_MS, max(0, away_ms + THAW_MS - self.o.now_ms())) end
	for _, one in pairs(self.all) do
		local other = one.near:next_ms()
		if not one.is_fit then other = min(other or UNFIT_MS, UNFIT_MS) end
		if other then least = min(least or other, other) end
	end
	return least
end

function Beside:close() self:close_all_popups() end

M.Beside = Beside

return M
