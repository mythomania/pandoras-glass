-- What controls do, without what they look like. Each returns what goes in an element's `is`.
local editor = require("text.editor")
local elements = require("ui.elements")
local field = require("ui.field")
local here = require("ui.here")

local M = {}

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

-- A text field of one line. undo: what undo means in it; M.typing for the typing. done(save): Enter and going elsewhere
-- save, Escape doesn't; without it, those keys go to whoever is around the field.
--: FieldOptions = { name = String, field = field.Field, undo = Optional(here.Undo), done = Optional(Function({ Boolean }, {})) }

-- Undo is about what was typed in this field.
function M.typing(of)
	--: is(of, field.Field)
	of:shown()
	local back, forth = of:says()
	return { back = back, forth = forth, run = function(redo) of:undo(redo) end }
end
--: is_function(M.typing, { field.Field }, { here.Undo })

local function edit_key(on, e)
	--: is(on, editor.Editor)
	--: is(e, elements.Key)
	local move = (e.ctrl and WORDS or PLAIN)[e.key or ""]
	if move then move(on, e.shift)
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
	local function finish(save)
		--: is(save, Boolean)
		if done and not over then
			over = true
			done(save)
		end
	end
	return {
		role = "textbox", name = o.name, value = on.password and "" or on.text, focusable = true, edit = of, asks = of.asks,
		undo = o.undo,
		focused = function(got)
			of.asks = false
			if not got then
				on:drop_preedit()
				finish(true)
			end
			of:touched()
		end,
		key = function(e)
			if done and e.key == "enter" and not e.again then finish(true)
			elseif done and e.key == "escape" then finish(false)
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
