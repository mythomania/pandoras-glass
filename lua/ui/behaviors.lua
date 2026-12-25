-- What controls do, without what they look like. Each returns what goes in an element's `is`.
--
-- Where the keys come from: ARIA Authoring Practices for buttons, checkboxes and lists; for text fields what GTK, Qt and
-- browsers do alike on Linux.
local bars = require("ui.bar")
local controls = require("ui.control")

local M = {}

local max, min = math.max, math.min

-- stays: pressing it leaves the focus where it is.
--: ButtonOptions = { name = String, press = Function({}, {}), disabled = Optional(Boolean), stays = Optional(Boolean) }

function M.button(o)
	--: is(o, ButtonOptions)
	return {
		role = "button", name = o.name, disabled = o.disabled, focusable = true, stays = o.stays,
		press = function() o.press() end,
		key = function(e)
			if e.key ~= "enter" and e.text ~= " " then return false end
			-- Whoever keeps the key down hasn't pressed it again.
			if not e.again then o.press() end
			return true
		end,
	}
end
--: is_function(M.button, { ButtonOptions }, { controls.Is })

-- go(): it was followed.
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

-- A button that shows or hides what stands below it. set(open): what it is to be.
--: UnfoldOptions = { name = String, open = Boolean, set = Function({ Boolean }, {}) }

function M.unfold(o)
	--: is(o, UnfoldOptions)
	local is = M.button({ name = o.name, press = function() o.set(not o.open) end })
	is.expanded = o.open
	return is
end
--: is_function(M.unfold, { UnfoldOptions }, { controls.Is })

-- checked: "true", "false", or "mixed" when it stands for several that differ; set is given what it is to be.
--: CheckboxOptions = { name = String, checked = String, set = Function({ Boolean }, {}), disabled = Optional(Boolean) }

function M.checkbox(o)
	--: is(o, CheckboxOptions)
	local function change() o.set(o.checked ~= "true") end
	return {
		role = "checkbox", name = o.name, checked = o.checked, disabled = o.disabled, focusable = true,
		press = change,
		key = function(e)
			if e.text ~= " " then return false end
			if not e.again then change() end
			return true
		end,
	}
end
--: is_function(M.checkbox, { CheckboxOptions }, { controls.Is })

-- A dialog that has to be answered before anything else can be used. Its first control gets the focus unless another one
-- asks for it. close(): Escape.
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

-- bar: the one that the view was given. least: how small the thumb gets, as it is drawn (bar.thumb). track(from, before):
-- the track was pressed beside the thumb. from: where the view would begin with the thumb's middle there; before: whether
-- that is before the thumb. Desktops differ in what this does, so it is up to the program.
-- It says whether the pointer holds the thumb by its middle from then on. across: it goes from side to side.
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
