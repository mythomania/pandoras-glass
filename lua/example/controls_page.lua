-- What there is to see of examples/controls.lua: one of each control. How it looks is in example.controls_look.
--
--   controls_page.new(model) -> page(look), for ui.shown and ui.page
local elements = require("ui.elements")
local fields = require("ui.field")
local looks = require("ui.looks")
local things = require("ui.things")

local M = {}


--: Values = { wrap = Boolean, size = String, number = String, naming = Boolean }
-- did(what): it was done; what is said at the top. set(what): the same, after values have been changed. read(name): of "last"
-- and "values", so that the page is described again when they change.
--: Model = { values = Values, last = Function({}, { String }), did = Function({ String }, {}), set = Function({ String }, {}), read = Function({ String }, {}), name = fields.Field, text = fields.Field, sizes = elements.Source, numbers = elements.Source }

function M.new(model)
	--: is(model, Model)
	local values = model.values

	local function doing(name)
		--: is(name, String)
		return { key = name, text = name, press = function() model.did(name) end }
	end
	--: is_function(doing, { String }, { things.Item })
	local function wrap()
		values.wrap = not values.wrap
		model.set("Wrap is " .. (values.wrap and "on" or "off"))
	end
	local function naming(open)
		--: is(open, Boolean)
		values.naming = open
		model.set(open and "Rename…" or "Closed the dialog")
	end
	local function file()
		model.read("values")
		return {
			doing("New"),
			{ key = "share", text = "Share", items = function() return { doing("As text"), doing("As picture"), doing("By mail") } end },
			{ key = "rename", text = "Rename…", opens = "naming", press = function() naming(true) end },
			{ key = "wrap", text = "Wrap", checked = values.wrap and "true" or "false", press = wrap, line = true },
			{ key = "print", text = "Print", off = true },
		}
	end
	--: is_function(file, {}, { List(things.Item) })
	local function here() return { doing("Look at it"), doing("Leave it") } end
	--: is_function(here, {}, { List(things.Item) })

	-- look: "last", "actions", "place" and "answers" are the names of rules that lie over those of the kinds.
	local function page(look)
		--: is(look, looks.Sheet)
		model.read("last")
		model.read("values")
		return { title = "Controls", look = look, top = {
			{ kind = "text", key = "last", look = look.last, text = model.last() },
			{ kind = "group", key = "actions", look = look.actions, children = {
				{ kind = "button", key = "file", text = "File", menu = file },
				{ kind = "one_of", key = "size", label = "Size", source = model.sizes, value = values.size, set = function(key)
					values.size = key
					model.set("Size is " .. key)
				end },
				{ kind = "one_of", key = "number", label = "Number", source = model.numbers, value = values.number, set = function(key)
					values.number = key
					model.set("Number is " .. key)
				end },
				{ kind = "check", key = "wrap", text = "Wrap", checked = values.wrap and "true" or "false", set = wrap },
				{ kind = "button", key = "rename", text = "Rename…", opens = "naming", press = function() naming(true) end },
			} },
			{ kind = "group", key = "place", look = look.place, label = "A place", menu = here, children = {
				{ kind = "text", key = "hint", text = "The right button, the menu key or Shift+F10 opens a menu here." },
			} },
		}, main = { kind = "field", key = "text", label = "Text", field = model.text }, dialogs = {
			{ kind = "dialog", key = "naming", name = "Rename", open = values.naming, close = function() naming(false) end, children = {
				{ kind = "text", key = "question", text = "What is it called?" },
				{ kind = "field", key = "name", label = "Name", field = model.name },
				{ kind = "group", key = "answers", look = look.answers, children = {
					{ kind = "button", key = "cancel", text = "Cancel", closes = "naming", press = function() naming(false) end },
					{ kind = "button", key = "rename", text = "Rename", closes = "naming", press = function()
						values.naming = false
						model.set("It is called “" .. model.name.editor.text .. "”")
					end },
				} },
			} },
		} }
	end
	--: is_function(page, { looks.Sheet }, { things.Page })
	return page
end

return M
