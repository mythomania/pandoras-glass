-- Controls that are shown next to a window's content, because they're easier to use there and don't cover anything. If there's no space, such as at the edge of the
-- screen, they are placed over the edge instead. They appear when the pointer is over the content or when requested, and stay while the pointer moves to them or is on them (WCAG 1.4.13).
--
--   beside.new({ controls, place, open, told, is_open }) -> beside. is_open(): whether something that was opened from a control is open, such as a menu; as long as it is, all controls stay that are there. controls(): the current ones, in order: those on the same side stand next to each other
--     place(control, before, above, no_room) -> its ui.near Place. before: the box of the one before it on that side, or in the same box `at`, as near:box() has it. above: for a corner at the bottom, that of the one on the side "bottom", which is between it and the window. no_room: below that one there was none, so the compositor has put it on that one
--     gap: between two in a row (logical pixels)
--     open(control, place, pointer) -> a ui.near for it, or nil
--     told(what, key, x, y): pointer events on a control: "enter", "over" when it moves and "leave"; for `raw` controls also "press", then "drag" when it has moved far enough and "move" from then on, and at the end "drop", or "click" if it hasn't been dragged
--   Control: key. side: "top", "right", "bottom", "left", or a corner such as "top_right". at: the box in the window that `side` refers to, instead of the whole window (logical pixels). make: creates its content. is_kept: it's shown wherever the pointer is
--   beside:over(is_over): whether the pointer is over the content, each time that it moves. beside:rest(): they disappear until it moves again. beside:hide(): until the pointer enters again. beside:call(): shows the controls without a pointer
--   While the pointer is in a row, and until it has been away from it for THAW_MS, no control of that row changes its place or its width, so that what the pointer is on, or goes to, is still there
--     when the button is pressed: one that is no longer among controls() keeps its room, one whose content takes another width keeps its own (ui.near's hold) unless nothing follows it, and a new one
--     comes at once only if it's after all that are there. Not while is_open(): then the person is at work there, as typing a filter, and sees what that does
--   beside:event(e) -> whether it was for one of them. beside:moved(): has to be called when the window's size has changed. beside:near(key)
--   beside:run(): opens and closes controls that are due. show(), is_drawn(), next_ms(), close(): for all of them
local elements = require("ui.elements")
local behinds = require("backdrop.behind")
local nears = require("ui.near")
local popups = require("window.popup")
local windows = require("window.window")

local M = {}

local abs, max, min = math.abs, math.max, math.min

-- Delays in ms before they appear, so that a pointer passing over the window doesn't trigger them, and before they disappear, so that the pointer can reach them. SLOP: how far the pointer has to move to start dragging (logical pixels).
local COME_MS, GO_MS, SLOP = 180, 500, 4
-- How long the pointer has to be away from a row before its controls move again: longer than crossing the gap between two of them takes.
local THAW_MS = 400

--: Box = { x = Number, y = Number, w = Number, h = Number }
--: Control = { key = String, side = String, at = Optional(Box), make = Function({ String }, { elements.Element }), raw = Boolean, is_kept = Boolean }
--: Told = Function({ String, String, Number, Number }, {})
--: PlaceOf = Function({ Control, Optional(popups.Rect), Optional(popups.Rect), Boolean }, { nears.Place })
--: Open = Function({ Control, nears.Place, nears.Pointer }, { Optional(nears.Near) })
--: Options = { gap = Number, controls = Function({}, { List(Control) }), place = PlaceOf, open = Open, told = Told, now_ms = Function({}, { Number }), is_open = Function({}, { Boolean }) }
-- no_room: the one that it stands below leaves no room for it; above_y: where that was then.
--: One = { above_y = Optional(Number), no_room = Boolean, near = nears.Near, side = String, dx = Number, dy = Number }
--: Pressed = { key = String, x = Number, y = Number, is_dragged = Boolean }
-- The row that the pointer is in. keys: its controls in their order, with those that are no longer asked for. was: each as it was asked for last. away_ms: since when the pointer isn't in it.
--: Frozen = { row = String, keys = List(String), was = Map(String, Control), away_ms = Optional(Number) }

-- The controls are asked for once in this time at most: the main loop can turn thousands of times a second, and asking takes up to a millisecond.
local FRESH_MS = 16

-- The rows that begin at the left.
local FROM_LEFT = { top_left = true, bottom_left = true } --: is(FROM_LEFT, Set(String))

local Beside = {}
Beside.__index = Beside

function M.new(o)
	--: is(o, Options)
	local self = setmetatable({ o = o, all = {}, is_over = false, on = nil, since = 0, is_called = false, is_hidden = false, pressed = nil, are_shown = false, is_resting = false, was_open = false, controls = {}, placed = {}, frozen = nil, fresh_until = 0, is_due = false }, Beside)
	--: is(self.controls, List(Control)); is(self.placed, List(Control)); is(self.frozen, Optional(Frozen)); is(self.fresh_until, Number)
	--: is(self.all, Map(String, One)); is(self.on, Optional(String)); is(self.since, Number); is(self.pressed, Optional(Pressed))
	return self
end

-- With a box of its own, a control has nothing to do with those of the window.
local function row_of(control)
	--: is(control, Control)
	local at = control.at
	return at and ("%s %d %d"):format(control.side, at.x, at.y) or control.side
end
--: is_function(row_of, { Control }, { String })

local function thaw(self)
	--: is(self, Beside)
	local frozen = self.frozen
	if not frozen then return end
	for _, key in ipairs(frozen.keys) do
		local one = self.all[key]
		if one then one.near:hold(false) end
	end
	self.frozen = nil
end
--: is_function(thaw, { Beside }, {})

-- The pointer has come onto a control.
local function freeze(self, key)
	--: is(self, Beside); is(key, String)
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
--: is_function(freeze, { Beside, String }, {})

-- The controls to place: those that are asked for, and for the row that the pointer is in, those that were there, in the order they had, and of the new ones only those after them.
local function hold_row(self)
	--: is(self, Beside)
	local frozen = self.frozen
	if not frozen then return self.controls end
	local now, last = {}, 0 --: is(now, Map(String, Control))
	for i, control in ipairs(self.controls) do
		if row_of(control) == frozen.row then
			now[control.key] = control
			if frozen.was[control.key] then last = i end
		end
	end
	local out = {} --: is(out, List(Control))
	for _, key in ipairs(frozen.keys) do
		local control = now[key] or frozen.was[key]
		if control then frozen.was[key], out[#out + 1] = control, control end
	end
	for i, control in ipairs(self.controls) do
		if row_of(control) ~= frozen.row then out[#out + 1] = control
		elseif i > last and not frozen.was[control.key] then
			frozen.keys[#frozen.keys + 1], frozen.was[control.key], out[#out + 1] = control.key, control, control
		end
	end
	return out
end
--: is_function(hold_row, { Beside }, { List(Control) })

local function wants(self) return self.are_shown and self.o.is_open() or not self.is_hidden and (self.is_over or self.on ~= nil or self.is_called or self.pressed ~= nil) end
--: is_function(wants, { Beside }, { Boolean })

function Beside:over(is_over)
	--: is(is_over, Boolean)
	if self.is_resting then self.is_resting, self.is_hidden = false, false end
	if self.is_over == is_over then return end
	self.is_over, self.since = is_over, self.o.now_ms()
	if is_over then self.is_hidden = false end
end

function Beside:hide() self.is_hidden, self.is_called, self.are_shown = true, false, false end

function Beside:rest()
	if self.is_hidden then return end
	self:hide()
	self.is_resting = true
end

function Beside:call() self.is_hidden, self.is_called, self.are_shown = false, true, true end

function Beside:near(key)
	--: is(key, String)
	local one = self.all[key]
	return one and one.near or nil
end
--: is_function(Beside.near, { Beside, String }, { Optional(nears.Near) })

local function pointer_of(self, key)
	--: is(self, Beside)
	--: is(key, String)
	return function(what, x, y, e)
		--: is(e, windows.Event)
		local pressed = self.pressed
		if what == "enter" or what == "leave" then
			if what == "enter" then self.on, self.since = key, self.o.now_ms()
			elseif self.on == key then self.on, self.since = nil, self.o.now_ms() end
			self.o.told(what, key, x, y)
		end
		local is_raw = false
		for _, one in ipairs(self.o.controls()) do if one.key == key then is_raw = one.raw end end
		if not is_raw then
			if what == "move" then self.o.told("over", key, x, y) end
			return false
		end
		if what == "press" and e.type == "pointer_button" and e.button == 1 then
			local new = { key = key, x = x, y = y, is_dragged = false } --: is(new, Pressed)
			self.pressed = new
			self.o.told("press", key, x, y)
			return true
		elseif what == "press" then return true
		elseif what == "move" and pressed then
			if not pressed.is_dragged then
				if max(abs(x - pressed.x), abs(y - pressed.y)) < SLOP then return true end
				pressed.is_dragged = true
				self.o.told("drag", pressed.key, pressed.x, pressed.y)
			end
			-- The callback may have called let_go.
			if self.pressed then self.o.told("move", pressed.key, x, y) end
			return true
		elseif what == "release" and pressed then
			self.pressed = nil
			self.o.told(pressed.is_dragged and "drop" or "click", pressed.key, x, y)
			return true
		end
		return false
	end
end
--: is_function(pointer_of, { Beside, String }, { nears.Pointer })

-- Has to be called when the system takes over the drag.
function Beside:let_go()
	self.pressed, self.on = nil, nil
	thaw(self)
end

function Beside:backs(out)
	--: is(out, List(behinds.Back))
	local keys = {} --: is(keys, List(String))
	for key in pairs(self.all) do keys[#keys + 1] = key end
	table.sort(keys)
	for _, key in ipairs(keys) do
		local one = self.all[key]
		if one then one.near:backs(out) end
	end
end

function Beside:event(e)
	--: is(e, windows.Event)
	for _, one in pairs(self.all) do
		if one.near:event(e) then return true end
	end
	return false
end

function Beside:moved()
	for _, one in pairs(self.all) do one.near:close() end
	self.all, self.frozen = {}, nil
end

function Beside:run()
	-- What was opened has just been closed: from now on it counts whether the pointer is over the window or the controls.
	local is_open = self.o.is_open()
	if self.was_open and not is_open then self.since = self.o.now_ms() end
	self.was_open = is_open
	local wanted, waited = wants(self), self.o.now_ms() - self.since
	if wanted ~= self.are_shown and waited >= (wanted and COME_MS or GO_MS) then self.are_shown = wanted end
	local still, last = {}, {} --: is(still, Set(String)); is(last, Map(String, nears.Near))
	local is_new = {} --: is(is_new, Set(String))
	local now = self.o.now_ms()
	if now >= self.fresh_until then
		self.controls, self.fresh_until, self.is_due = self.o.controls(), now + FRESH_MS, false
	else self.is_due = true end
	local frozen, on = self.frozen, self.on
	if frozen and (is_open or self.is_hidden or frozen.away_ms and now - frozen.away_ms >= THAW_MS) then thaw(self) end
	if on and not is_open and not self.is_hidden then freeze(self, on) end
	frozen = self.frozen
	if frozen and not on and not frozen.away_ms then frozen.away_ms = now end
	self.placed = hold_row(self)
	for _, control in ipairs(self.placed) do
		if self.are_shown or control.is_kept or frozen and frozen.row == row_of(control) then
			still[control.key] = true
			local there = self.all[control.key]
			if there and (there.side ~= control.side or there.near.gone) then
				there.near:close()
				there = nil
			end
			local at, row = control.at, row_of(control)
			-- A control's popup reaches over those that follow it in its row (near's lead), and Hyprland gives the pointer to the popup that was opened last wherever its box is,
			-- whatever its input region says. So one that follows a new one is opened anew, after it: otherwise a control that was there first, as one that is kept while the
			-- window loads, lies under its neighbors and takes no clicks.
			if there and is_new[row] and not at then
				there.near:close()
				self.all[control.key], there = nil, nil
				if self.on == control.key then self.on = nil end
			end
			local before, box = last[row], nil --: is(box, Optional(popups.Rect))
			if before then
				box = before:box()
				-- It goes next to where the other one really is, as the screen's edge can have moved that.
				if not box then continue end
			end
			local bottom, above = control.side ~= "bottom" and control.side:find("^bottom") and not control.at and last.bottom or nil, nil --: is(above, Optional(popups.Rect))
			if bottom then
				above = bottom:box()
				if not above then continue end
			end
			local own = there and above and there.near:box()
			if there and above and there.above_y ~= above.y then there.above_y, there.no_room = above.y, false end
			if there and above and own and own.y < above.y + above.h and own.y + own.h > above.y and own.x < above.x + above.w and own.x + own.w > above.x then there.no_room = true end
			local place = self.o.place(control, box, above, there ~= nil and there.no_room)
			if there and (there.dx ~= (place.dx or 0) or there.dy ~= (place.dy or 0)) then
				there.dx, there.dy = place.dx or 0, place.dy or 0
				there.near:put(place)
			elseif not there then
				local near = self.o.open(control, place, pointer_of(self, control.key))
				if near then
					is_new[row] = true
					local new = { above_y = above and above.y, no_room = false, near = near, side = control.side, dx = place.dx or 0, dy = place.dy or 0 } --: is(new, One)
					there = new
					self.all[control.key] = there
				end
			end
			if there then last[row] = there.near end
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
			if self.on == key then self.on = nil end
		end
	end
	-- The edge of the screen has to move a whole row, instead of one control onto the other.
	local taken = {} --: is(taken, Map(String, Number))
	for i = #self.placed, 1, -1 do
		local control = self.placed[i]
		local one = control and self.all[control.key]
		if control and one and FROM_LEFT[control.side] and not control.at then
			local by = taken[control.side] or 0
			one.near:lead(by)
			taken[control.side] = by + one.near.w + self.o.gap
		end
	end
end

function Beside:show()
	self:run()
	for _, one in pairs(self.all) do one.near:show() end
end

function Beside:is_drawn()
	for _, one in pairs(self.all) do if not one.near:is_drawn() then return false end end
	return true
end

function Beside:next_ms()
	local least = nil --: is(least, Optional(Number))
	local wanted = wants(self)
	if wanted ~= self.are_shown then least = max(0, self.since + (wanted and COME_MS or GO_MS) - self.o.now_ms()) end
	if self.is_due then least = min(least or FRESH_MS, max(0, self.fresh_until - self.o.now_ms())) end
	local frozen = self.frozen
	local away_ms = frozen and frozen.away_ms
	if away_ms then least = min(least or THAW_MS, max(0, away_ms + THAW_MS - self.o.now_ms())) end
	for _, one in pairs(self.all) do
		local other = one.near:next_ms()
		if other then least = min(least or other, other) end
	end
	return least
end
--: is_function(Beside.next_ms, { Beside }, { Optional(Number) })

function Beside:close() self:moved() end

M.Beside = Beside

return M
