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
	return {
		role = "button", name = o.name, disabled = o.disabled, focusable = true, stays = o.stays,
		press = function() o.press() end,
		key = function(e)
			if e.key ~= "enter" and e.text ~= " " then return false end
			-- Ignores key repeat.
			if not e.again then o.press() end
			return true
		end,
	}
end
--: is_function(M.button, { ButtonOptions }, { controls.Is })

-- go(): the link was activated.
--: LinkOptions = { name = String, go = Function({}, {}) }

function M.link(o)
	--: is(o, LinkOptions)
	return {
		role = "link", name = o.name, focusable = true,
		press = function() o.go() end,
		key = function(e)
			if e.key ~= "enter" then return false end
			if not e.again then o.go() end
			return true
		end,
	}
end
--: is_function(M.link, { LinkOptions }, { controls.Is })

-- A button that shows or hides the content below it. set(open): called with the new state.
--: UnfoldOptions = { name = String, open = Boolean, set = Function({ Boolean }, {}) }

function M.unfold(o)
	--: is(o, UnfoldOptions)
	local is = M.button({ name = o.name, press = function() o.set(not o.open) end })
	is.expanded = o.open
	return is
end
--: is_function(M.unfold, { UnfoldOptions }, { controls.Is })

-- checked: "true", "false", or "mixed" if it represents several different values. set is called with the new state.
--: CheckboxOptions = { name = String, checked = String, set = Function({ Boolean }, {}), disabled = Optional(Boolean) }

function M.checkbox(o)
	--: is(o, CheckboxOptions)
	local function change() o.set(o.checked ~= "true") end
	return {
		role = "checkbox", name = o.name, checked = o.checked, disabled = o.disabled, focusable = true,
		press = change, set = o.set,
		key = function(e)
			if e.text ~= " " then return false end
			if not e.again then change() end
			return true
		end,
	}
end
--: is_function(M.checkbox, { CheckboxOptions }, { controls.Is })

-- A modal dialog. Its first control gets the focus unless another one
-- requests it. close(): called for Escape.
--: DialogOptions = { name = String, close = Function({}, {}) }

function M.dialog(o)
	--: is(o, DialogOptions)
	return { role = "dialog", name = o.name, modal = true, key = function(e)
		if e.key ~= "escape" then return false end
		if not e.again then o.close() end
		return true
	end }
end
--: is_function(M.dialog, { DialogOptions }, { controls.Is })

-- bar: the one that was given to the view. least: the minimum size of the thumb, as when drawing it (bar.thumb). track(from, before):
-- called when the track beside the thumb is pressed, since desktops differ in what this does. from: the scroll position that would center the
-- thumb there; before: whether that is before the thumb. Returns whether the pointer holds the center of the thumb
-- from now on. across: it's horizontal.
--: BarOptions = { across = Optional(Boolean), name = String, bar = bars.Bar, least = Number, track = Function({ Number, Boolean }, { Boolean }) }

function M.scroll_bar(o)
	--: is(o, BarOptions)
	local bar = o.bar
	return {
		role = "scrollbar", name = o.name, bar = bar, stays = true, across = o.across,
		drag = function(d)
			local from, to = bar.from, bar.to
			local seen = to - from
			if seen >= 1 or d.ends then return end
			local at, long = o.across and d.x or d.y, o.across and d.w or d.h
			local start, size = bars.thumb(from, to, long, o.least)
			local free = max(1e-9, long - size)
			if d.start then
				bar.held = nil
				if at >= start and at < start + size then bar.held = at - start
				elseif o.track(max(0, min((at - size / 2) / free, 1)) * (1 - seen), at < start) then bar.held = size / 2 end
			else
				local held = bar.held
				if held then bar:go(max(0, min((at - held) / free, 1)) * (1 - seen)) end
			end
		end,
	}
end
--: is_function(M.scroll_bar, { BarOptions }, { controls.Is })

return M
