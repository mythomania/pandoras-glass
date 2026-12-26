-- A field in a window: how its text (ui.field) is laid out, and what the keys do in it. Only what draws a text needs this, as it
-- needs fonts; a page has the browser's own fields.
--
--   typing.wear(field, style) -> its text.editor, laid out in this style. A field is shown by one window at a time.
--   typing.of(field) -> its text.editor; it has to have one
--   typing.edit(options): what the field is for the person; it has to wear a style by then
local code_colors = require("ui.code_colors")
local controls = require("ui.control")
local editor = require("text.editor")
local field = require("ui.field")
local layouts = require("text.layout")

local M = {}

--: Worn = { style = layouts.Wanted, editor = editor.Editor }
local worn = weak_map()
--: is(worn, Map(field.Field, Worn))

function M.of(one)
	--: is(one, field.Field)
	local known = worn[one]
	if not known then error("nobody has said yet what this field looks like", 0) end
	return known.editor
end
--: is_function(M.of, { field.Field }, { editor.Editor })

function M.wear(one, style)
	--: is(one, field.Field)
	--: is(style, layouts.Wanted)
	local known = worn[one]
	if not known then
		local ed = editor.new(one.on, style)
		ed.coloring, ed.emphasis = one.coloring, code_colors.emphasis
		worn[one] = { style = style, editor = ed }
		return ed
	elseif known.style ~= style then
		known.style = style
		known.editor:restyle(style)
		one:touched()
	end
	known.editor.coloring, known.editor.emphasis = one.coloring, code_colors.emphasis
	return known.editor
end
--: is_function(M.wear, { field.Field, layouts.Wanted }, { editor.Editor })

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

-- A text field, of one line or several, as its text is. done(how): "enter" (only of one line), "escape", or "left" when the focus goes elsewhere; only the first of them.
-- Without it, those keys go to whoever is around the field.
--: FieldOptions = { name = String, field = field.Field, done = Optional(Function({ String }, {})) }

local function edit_key(ed, e)
	--: is(ed, editor.Editor)
	--: is(e, controls.Key)
	local move = (e.ctrl and WORDS or PLAIN)[e.key or ""]
	local on = ed.on
	if move then move(ed, e.shift)
	elseif e.by and on.multiline and not e.ctrl then ed:move_lines(e.by, e.shift)
	elseif e.ctrl and e.key == "a" then on:select_all()
	elseif not on.can_change then return false
	elseif e.key == "enter" and on.multiline and not e.ctrl then on:type("\n")
	elseif e.key == "backspace" then ed:delete(-1, e.ctrl and "word" or "char")
	elseif e.key == "delete" then ed:delete(1, e.ctrl and "word" or "char")
	elseif e.text and e.key ~= "enter" and e.key ~= "tab" and e.key ~= "escape" and not e.ctrl and not e.alt and not e.super then
		on:type(e.text)
	else return false end
	return true
end
--: is_function(edit_key, { editor.Editor, controls.Key }, { Boolean })

function M.edit(o)
	--: is(o, FieldOptions)
	local of, done = o.field, o.done
	local ed, on, over = M.of(of), of.on, false
	of:shown()
	local function finish(how)
		--: is(how, String)
		if done and not over then
			over = true
			done(how)
		end
	end
	return {
		role = "textbox", name = o.name, value = (on.password or on.multiline) and "" or on:text(), focusable = true, edit = of, asks = of.asks,
		focused = function(got)
			of.asks = false
			if not got then
				ed:drop_preedit()
				finish("left")
			end
			of:touched()
		end,
		key = function(e)
			if done and e.key == "enter" and not on.multiline and not e.again then finish("enter")
			elseif done and e.key == "escape" then finish("escape")
			elseif e.ctrl and not e.alt and not e.super and (e.key == "z" or e.key == "y") then
				-- With nothing left, it's about what is around the field.
				local forth = e.shift or e.key == "y"
				if not on.can_change or #(forth and on.undone or on.done) == 0 then return false end
				if forth then on:redo() else on:undo() end
			elseif not edit_key(ed, e) then return false end
			of:touched()
			return true
		end,
		copy = function(cut)
			if cut and not on.can_change then return nil end
			local text = on:selected_text()
			if text and cut then
				ed:delete(-1, "char")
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
--: is_function(M.edit, { FieldOptions }, { controls.Is })

return M
