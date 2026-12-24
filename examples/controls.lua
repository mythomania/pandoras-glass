-- One of each of the layer's controls, for trying them: a menu with a submenu, a context menu, two selects, a checkbox, a
-- dialog, and a text of several lines with a scroll bar. What was done last is written at the top.
--
--   controls(options) -> { root, kept, out }; options: person, now_ms, saved: what out() gave some time
local arrange = require("ui.arrange")
local bars = require("ui.bar")
local changes = require("things.changes")
local elements = require("ui.elements")
local keeping = require("ui.kept")
local menus = require("ui.menu")
local parts_of = require("example.parts")
local selects = require("ui.select")

--: Values = { wrap = Boolean, size = String, number = String, naming = Boolean }
--: Saved = { values = Values, ui = keeping.Saved }
--: Options = { person = elements.Person, now_ms = Function({}, { Number }), saved = Optional(Saved) }

local PAGE, PARTS, ROW = arrange.behind(16, 16), arrange.column(12, { 0, 0, 0, 1 }), arrange.row(12)
local BESIDE, LINES, FIELD = arrange.row(0, { 1 }), arrange.column(12), arrange.behind(8, 6)

local function plate(list, w, h, args) list:round_rect(0, 0, w, h, args[2] or 0, args[1] or 0, args[3] or 0, 0xffc3c9d4) end
--: is(plate, elements.Draw)

local SIZES = { "Small", "Medium", "Large" }

return function(o)
	--: is(o, Options)
	local person, saved, noted, last = o.person, o.saved, changes.new(), "Nothing yet"
	local values = saved and saved.values or { wrap = true, size = "Medium", number = "50", naming = false }
	--: is(values, Values)
	local kept, parts = keeping.new(saved and saved.ui), parts_of.new(person)

	local function did(what)
		--: is(what, String)
		last = what
		noted:wrote("last")
	end
	local function changed(what)
		--: is(what, String)
		noted:wrote("values")
		did(what)
	end

	local function doing(name)
		--: is(name, String)
		return { key = name, name = name, run = function() did(name) end }
	end
	--: is_function(doing, { String }, { menus.Item })
	local function wrap()
		values.wrap = not values.wrap
		changed("Wrap is " .. (values.wrap and "on" or "off"))
	end
	local function naming(open)
		--: is(open, Boolean)
		values.naming = open
		changed(open and "Rename…" or "Closed the dialog")
	end
	local function items()
		noted:read("values")
		return {
			doing("New"),
			{ key = "share", name = "Share", items = function() return { doing("As text"), doing("As picture"), doing("By mail") } end },
			{ key = "rename", name = "Rename…", run = function() naming(true) end },
			{ key = "wrap", name = "Wrap", checked = values.wrap and "true" or "false", run = wrap, line = true },
			{ key = "print", name = "Print", disabled = true },
		}
	end
	--: is_function(items, {}, { List(menus.Item) })
	local file = menus.new({ name = "File", items = items, now_ms = o.now_ms, rtl = person.rtl })
	local context = menus.new({ name = "For this place", now_ms = o.now_ms, rtl = person.rtl,
		items = function() return { doing("Look at it"), doing("Leave it") } end })

	local function one_of(name, count, key_at, value, set)
		--: is(name, String)
		--: is(count, Number)
		--: is(key_at, Function({ Number }, { Optional(String) }))
		--: is(value, Function({}, { String }))
		--: is(set, Function({ String }, {}))
		local source = { count = function() return count end, key_at = key_at, index_of = function(key)
			for i = 1, count do
				if key_at(i) == key then return i, true end
			end
			return 1, false
		end, name = function(key) return key end }
		--: is(source, elements.Source)
		return selects.new({ name = name, source = source, now_ms = o.now_ms, value = function()
			noted:read("values")
			return value()
		end, set = function(key)
			set(key)
			changed(name .. " is " .. key)
		end })
	end
	--: is_function(one_of, { String, Number, Function({ Number }, { Optional(String) }), Function({}, { String }), Function({ String }, {}) }, { selects.Select })
	local size = one_of("Size", #SIZES, function(i) return SIZES[i] end, function() return values.size end,
		function(key) values.size = key end)
	local number = one_of("Number", 200, function(i) return tostring(i) end, function() return values.number end,
		function(key) values.number = key end)
	local size_select, number_select = parts:select(size), parts:select(number)

	local name = kept:field("name", { style = parts.style, now_ms = o.now_ms, text = "Untitled" })
	local text = kept:field("text", { style = parts.style, now_ms = o.now_ms, multiline = true,
		text = ("A text of several lines. It breaks where the window ends.\n"):rep(40) })
	local bar = bars.new()

	local function heading()
		noted:read("last")
		return parts:words(last)
	end
	--: is_function(heading, { String }, { elements.Element })
	local function dialog()
		return parts:dialog("Rename", function() naming(false) end, { kind = "group", arrange = LINES, children = {
			parts:words("What is it called?"),
			parts:field("Name", name),
			{ kind = "group", arrange = ROW, children = {
				parts:button("Cancel", function() naming(false) end),
				parts:button("Rename", function()
					values.naming = false
					changed("It is called “" .. name.editor.text .. "”")
				end) } },
		} })
	end
	--: is_function(dialog, { String }, { elements.Element })
	-- The dialog belongs to the button that also opens it.
	local function rename()
		noted:read("values")
		return parts:button("Rename…", function() naming(true) end, false, values.naming and elements.part("dialog", dialog) or nil)
	end
	--: is_function(rename, { String }, { elements.Element })
	local function wrapping()
		noted:read("values")
		return parts:checkbox("Wrap", values.wrap, wrap)
	end
	--: is_function(wrapping, { String }, { elements.Element })
	local function place()
		local children = { { kind = "drawing", w = 0, h = 0, draw = plate, args = { 0xffe4e8ef, 8, 0 } },
			parts:words("The right button, the menu key or Shift+F10 opens a menu here.") }
		--: is(children, List(elements.Element))
		if context:opened() then children[3] = parts:menu(context) end
		return { kind = "group", arrange = FIELD, children = children, is = { role = "group", name = "A place", focusable = true,
			context = function(p) context:show_at(p.x, p.y) end } }
	end
	--: is_function(place, { String }, { elements.Element })

	local whole = { count = function() return 1 end, key_at = function() return "text" end, index_of = function() return 1, true end,
		name = function() return "" end }
	--: is(whole, elements.Source)
	local function writing() return parts:typing("Text", text) end
	--: is_function(writing, { String }, { elements.Element })
	local function text_bar() return parts:scroll_bar("Text", bar) end
	--: is_function(text_bar, { String }, { elements.Element })

	local menu = parts:menu_button(file)
	local function root()
		return { kind = "group", arrange = PAGE, children = {
			{ kind = "drawing", w = 0, h = 0, draw = plate, args = { 0xfff4f5f8, 0, 0 } },
			{ kind = "group", arrange = PARTS, is = { role = "group", name = "Controls" }, children = {
				elements.part("last", heading),
				{ kind = "group", arrange = ROW, children = { menu, size_select, number_select, elements.part("wrap", wrapping),
					elements.part("naming", rename) } },
				elements.part("place", place),
				{ kind = "group", arrange = FIELD, children = {
					{ kind = "drawing", w = 0, h = 0, draw = plate, args = { 0xffffffff, 8, 1 } },
					{ kind = "group", arrange = BESIDE, children = {
						{ kind = "view", key = "writing", source = whole, item = writing, fill = arrange.whole, bar = bar },
						elements.part("bar", text_bar) } },
				} },
			} },
		} }
	end
	--: is_function(root, { String }, { elements.Element })
	return { root = root, kept = kept, out = function() return { values = values, ui = kept:out() } end }
end
