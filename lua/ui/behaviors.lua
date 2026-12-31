-- The behavior of controls, without their appearance. Each function returns the `is` of an element.
--
-- Sources of the keyboard behavior: ARIA Authoring Practices for buttons, checkboxes and lists; for text fields, what GTK, Qt and
-- browsers have in common on Linux.
local bars = require("ui.bar")
local controls = require("ui.control")

local M = {}

local max, min = math.max, math.min

-- stays: pressing it doesn't move the focus.
--: ButtonOptions = { name = String, press = Function({}, {}), disabled = Optional(Boolean), stays = Optional(Boolean) }

function M.button(o)
	--: is(o, ButtonOptions)
	--: returns(controls.ControlProperties)
	return {
		role = "button", name = o.name, disabled = o.disabled, focusable = true, should_preserve_focus = o.stays,
		press = function() o.press() end,
		key = function(e)
			if e.key ~= "enter" and e.text ~= " " then return false end
			-- Ignores key repeat.
			if not e.is_repeat then o.press() end
			return true
		end,
	}
end

-- go(): the link was activated.
--: LinkOptions = { name = String, go = Function({}, {}) }

function M.link(o)
	--: is(o, LinkOptions)
	--: returns(controls.ControlProperties)
	return {
		role = "link", name = o.name, focusable = true,
		press = function() o.go() end,
		key = function(e)
			if e.key ~= "enter" then return false end
			if not e.is_repeat then o.go() end
			return true
		end,
	}
end

-- A button that shows or hides the content below it. set(open): called with the new state.
--: UnfoldOptions = { name = String, open = Boolean, set = Function({ Boolean }, {}) }

function M.unfold(o)
	--: is(o, UnfoldOptions)
	--: returns(controls.ControlProperties)
	local is = M.button({ name = o.name, press = function() o.set(not o.open) end })
	is.expanded = o.open
	return is
end

-- checked: "true", "false", or "mixed" if it represents several different values. set is called with the new state.
--: CheckboxOptions = { name = String, checked = String, set = Function({ Boolean }, {}), disabled = Optional(Boolean) }

function M.checkbox(o)
	--: is(o, CheckboxOptions)
	--: returns(controls.ControlProperties)
	local function change() o.set(o.checked ~= "true") end
	return {
		role = "checkbox", name = o.name, checked = o.checked, disabled = o.disabled, focusable = true,
		press = change, set = o.set,
		key = function(e)
			if e.text ~= " " then return false end
			if not e.is_repeat then change() end
			return true
		end,
	}
end

-- A modal dialog. Its first control gets the focus unless another one
-- requests it. close(): called for Escape.
--: DialogOptions = { name = String, close = Function({}, {}) }

function M.dialog(o)
	--: is(o, DialogOptions)
	--: returns(controls.ControlProperties)
	return { role = "dialog", name = o.name, modal = true, key = function(e)
		if e.key ~= "escape" then return false end
		if not e.is_repeat then o.close() end
		return true
	end }
end

-- bar: the one that was given to the view. least: the minimum size of the thumb, as when drawing it (bar.thumb). track(from, before):
-- called when the track beside the thumb is pressed, since desktops differ in what this does. from: the scroll position that would center the
-- thumb there; before: whether that is before the thumb. Returns whether the pointer holds the center of the thumb
-- from now on. across: it's horizontal.
--: BarOptions = {
--:   across = Optional(Boolean), name = String, bar = bars.ScrollBarState, least = Number, track = Function({ Number, Boolean }, { Boolean }),
--: }

function M.scroll_bar(o)
	--: is(o, BarOptions)
	--: returns(controls.ControlProperties)
	local bar = o.bar
	return {
		role = "scrollbar", name = o.name, bar = bar, should_preserve_focus = true, across = o.across,
		drag = function(d)
			local from, to = bar.visible_start, bar.visible_end
			local seen = to - from
			if seen >= 1 or d.is_end then return end
			local at, long = o.across and d.x or d.y, o.across and d.w or d.h
			local start, size = bars.compute_thumb_extent(from, to, long, o.least)
			local free = max(1e-9, long - size)
			if d.start then
				bar.grab_offset_px = nil
				if at >= start and at < start + size then bar.grab_offset_px = at - start
				elseif o.track(max(0, min((at - size / 2) / free, 1)) * (1 - seen), at < start) then bar.grab_offset_px = size / 2 end
			else
				local held = bar.grab_offset_px
				if held then bar:scroll_to_fraction(max(0, min((at - held) / free, 1)) * (1 - seen)) end
			end
		end,
	}
end

return M
