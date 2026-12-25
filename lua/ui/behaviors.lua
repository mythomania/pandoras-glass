-- What controls do, without what they look like. Each returns what goes in an element's `is`.
--
-- Where the keys come from: ARIA Authoring Practices for buttons, checkboxes and lists; for text fields what GTK, Qt and
-- browsers do alike on Linux.
local bars = require("ui.bar")
local editor = require("text.editor")
local elements = require("ui.elements")
local field = require("ui.field")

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
--: is_function(M.button, { ButtonOptions }, { elements.Is })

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
--: is_function(M.link, { LinkOptions }, { elements.Is })

-- A button that shows or hides what stands below it. set(open): what it is to be.
--: UnfoldOptions = { name = String, open = Boolean, set = Function({ Boolean }, {}) }

function M.unfold(o)
	--: is(o, UnfoldOptions)
	local is = M.button({ name = o.name, press = function() o.set(not o.open) end })
	is.expanded = o.open
	return is
end
--: is_function(M.unfold, { UnfoldOptions }, { elements.Is })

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
--: is_function(M.checkbox, { CheckboxOptions }, { elements.Is })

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
--: is_function(M.dialog, { DialogOptions }, { elements.Is })

--: Move = Function({ editor.Editor, Boolean }, {})
local PLAIN = {
	left = function(on, extend) on:move_left(extend) end,
	right = function(on, extend) on:move_right(extend) end,
	home = function(on, extend) on:move_line_start(extend) end,
	["end"] = function(on, extend) on:move_line_end(extend) end,
}
--: is(PLAIN, Map(String, Move))
local WORDS = {
	left = function(on, extend) on:move_word_left(extend) end,
	right = function(on, extend) on:move_word_right(extend) end,
	home = function(on, extend) on:move_start(extend) end,
	["end"] = function(on, extend) on:move_end(extend) end,
}
--: is(WORDS, Map(String, Move))

-- bar: the one that the view was given. least: how small the thumb gets, as it is drawn (bar.thumb). track(from, before):
-- the track was pressed beside the thumb. from: where the view would begin with the thumb's middle there; before: whether
-- that is before the thumb. Desktops differ in what this does, so it is up to the program.
-- It says whether the pointer holds the thumb by its middle from then on.
--: BarOptions = { name = String, bar = bars.Bar, least = Number, track = Function({ Number, Boolean }, { Boolean }) }

function M.scroll_bar(o)
	--: is(o, BarOptions)
	local bar = o.bar
	return {
		role = "scrollbar", name = o.name, bar = bar, stays = true,
		drag = function(d)
			local from, to = bar.from, bar.to
			local seen = to - from
			if seen >= 1 then return end
			local start, size = bars.thumb(from, to, d.h, o.least)
			local free = max(1e-9, d.h - size)
			if d.start then
				bar.held = nil
				if d.y >= start and d.y < start + size then bar.held = d.y - start
				elseif o.track(max(0, min((d.y - size / 2) / free, 1)) * (1 - seen), d.y < start) then bar.held = size / 2 end
			else
				local held = bar.held
				if held then bar:go(max(0, min((d.y - held) / free, 1)) * (1 - seen)) end
			end
		end,
	}
end
--: is_function(M.scroll_bar, { BarOptions }, { elements.Is })

-- A text field, of one line or several, as its editor is. done(how): "enter" (only of one line), "escape", or "left" when the focus goes elsewhere; only the first of them.
-- Without it, those keys go to whoever is around the field.
--: FieldOptions = { name = String, field = field.Field, done = Optional(Function({ String }, {})) }

local function edit_key(on, e)
	--: is(on, editor.Editor)
	--: is(e, elements.Key)
	local move = (e.ctrl and WORDS or PLAIN)[e.key or ""]
	if move then move(on, e.shift)
	elseif e.by and on.multiline and not e.ctrl then on:move_lines(e.by, e.shift)
	elseif e.key == "enter" and on.multiline and not e.ctrl then on:type("\n")
	elseif e.key == "backspace" then on:delete(-1, e.ctrl and "word" or "char")
	elseif e.key == "delete" then on:delete(1, e.ctrl and "word" or "char")
	elseif e.ctrl and e.key == "a" then on:select_all()
	elseif e.text and e.key ~= "enter" and e.key ~= "tab" and e.key ~= "escape" and not e.ctrl and not e.alt and not e.super then
		on:type(e.text)
	else return false end
	return true
end
--: is_function(edit_key, { editor.Editor, elements.Key }, { Boolean })

function M.edit(o)
	--: is(o, FieldOptions)
	local of, done = o.field, o.done
	local on, over = of.editor, false
	of:shown()
	local function finish(how)
		--: is(how, String)
		if done and not over then
			over = true
			done(how)
		end
	end
	return {
		role = "textbox", name = o.name, value = on.password and "" or on.text, focusable = true, edit = of, asks = of.asks,
		focused = function(got)
			of.asks = false
			if not got then
				on:drop_preedit()
				finish("left")
			end
			of:touched()
		end,
		key = function(e)
			if done and e.key == "enter" and not on.multiline and not e.again then finish("enter")
			elseif done and e.key == "escape" then finish("escape")
			elseif e.ctrl and not e.alt and not e.super and (e.key == "z" or e.key == "y") then
				if e.shift or e.key == "y" then on:redo() else on:undo() end
			elseif not edit_key(on, e) then return false end
			of:touched()
			return true
		end,
		copy = function(cut)
			local text = on:selected_text()
			if text and cut then
				on:delete(-1, "char")
				of:touched()
			end
			return text
		end,
		paste = function(text)
			on:paste(text)
			of:touched()
		end,
	}
end
--: is_function(M.edit, { FieldOptions }, { elements.Is })

return M
