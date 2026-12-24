-- How menus, selects, dialogs and buttons look in the examples, as plainly as can be. What they do is in lua/ui.
--
--   parts.new(person) -> parts, whose functions return elements
local arrange = require("ui.arrange")
local bars = require("ui.bar")
local behaviors = require("ui.behaviors")
local elements = require("ui.elements")
local fields = require("ui.field")
local menus = require("ui.menu")
local selects = require("ui.select")

local M = {}

local INK, PALE, LINE, ACCENT, SOFT = 0xff20242b, 0xff6b7280, 0xffc3c9d4, 0xff2f6fde, 0xffb9d3ff
local BAR, THUMB = 14, 28

-- args: color, corner radius, width of the border
local function plate(list, w, h, args)
	list:round_rect(0, 0, w, h, args[2] or 0, args[1] or 0, args[3] or 0, LINE)
end
--: is(plate, elements.Draw)

-- args: 1 if the button does nothing
local function button_plate(list, w, h, args, status)
	local color = args[1] == 1 and 0xfff4f5f8 or status.pressed and 0xffd3d9e4 or status.hovered and 0xffeef1f6 or 0xffffffff
	local ring = status.focused and status.by_key
	list:round_rect(0, 0, w, h, 8, color, ring and 2 or 1, ring and ACCENT or LINE)
end
--: is(button_plate, elements.Draw)

local function box(list, w, h, args, status)
	local ring = status.focused and status.by_key
	list:round_rect(0, 0, w, h, 3, args[1] == 1 and ACCENT or 0xffffffff, ring and 2 or 1, ring and INK or LINE)
end
--: is(box, elements.Draw)

-- Behind an item of a menu or select; args: 1 with a line above it, 1 if it is the value
local function item_plate(list, w, h, args, status)
	if status.focused then list:fill(0, 0, w, h, 0xffdbe7ff) end
	if args[1] == 1 then list:fill(0, 0, w, 1, LINE) end
	if args[2] == 1 then list:fill(0, 4, 3, h - 8, ACCENT) end
end
--: is(item_plate, elements.Draw)

-- args: what of the whole is seen, from and to
local function thumb(list, w, h, args, status)
	local from, to = args[1] or 0, args[2] or 1
	if to - from >= 1 then return end
	local y, size = bars.thumb(from, to, h, THUMB)
	list:round_rect(3, y, w - 6, size, 4, status.pressed and 0xff7d8694 or status.hovered and 0xff9aa2af or 0xffb9c0ca)
end
--: is(thumb, elements.Draw)

local BUTTON, ITEM, SHEET, ROOM = arrange.behind(12, 6), arrange.behind(14, 6), arrange.behind(1, 5), arrange.behind(20, 16)
local ITEMS, WORDS, BESIDE, CHECK = arrange.column(0), arrange.row(24, { 1 }), arrange.row(0, { 1 }), arrange.row(8)

-- A list of options, high enough for all, but no higher than HIGH.
local HIGH = 240
local OPTIONS = { widths = function() return 160, 200 end, place = function(children, room)
	local h = math.min(HIGH, room.h or HIGH)
	children.at(1):measure(room.w, h)
	children.at(1):put(0, 0)
	return room.w, h
end }
--: is(OPTIONS, elements.Arrange)

local Parts = {}
Parts.__index = Parts

function M.new(person)
	--: is(person, elements.Person)
	local by_menu = {}
	--: is(by_menu, Map(menus.Menu, elements.Element))
	return setmetatable({ person = person, style = person.style(14), menus = by_menu }, Parts)
end

function Parts:words(text, color)
	--: is(text, String)
	--: is(color, Optional(Number))
	return { kind = "text", text = text, style = self.style, color = color or INK }
end
--: is_function(Parts.words, { Parts, String, Optional(Number) }, { elements.Element })

local function on(draw, args, el)
	--: is(draw, elements.Draw)
	--: is(args, List(Number))
	--: is(el, elements.Element)
	local children = { { kind = "drawing", w = 0, h = 0, draw = draw, args = args }, el }
	--: is(children, List(elements.Element))
	return children
end
--: is_function(on, { elements.Draw, List(Number), elements.Element }, { List(elements.Element) })

-- above: what is above the others and belongs to it, such as a dialog.
function Parts:button(name, press, disabled, above)
	--: is(name, String)
	--: is(press, Function({}, {}))
	--: is(disabled, Optional(Boolean))
	--: is(above, Optional(elements.Element))
	local children = on(button_plate, { disabled and 1 or 0 }, self:words(name, disabled and PALE or INK))
	children[3] = above
	return { kind = "group", key = name, arrange = BUTTON, is = behaviors.button({ name = name, press = press, disabled = disabled }),
		children = children }
end
--: is_function(Parts.button, { Parts, String, Function({}, {}), Optional(Boolean), Optional(elements.Element) }, { elements.Element })

function Parts:checkbox(name, checked, set)
	--: is(name, String)
	--: is(checked, Boolean)
	--: is(set, Function({ Boolean }, {}))
	return { kind = "group", key = name, arrange = CHECK,
		is = behaviors.checkbox({ name = name, checked = checked and "true" or "false", set = set }), children = {
			{ kind = "drawing", w = 18, h = 18, draw = box, args = { checked and 1 or 0 } }, self:words(name) } }
end
--: is_function(Parts.checkbox, { Parts, String, Boolean, Function({ Boolean }, {}) }, { elements.Element })

-- For the last child of whom it belongs to. A press beside it only closes it.
function Parts:menu(menu)
	--: is(menu, menus.Menu)
	local known = self.menus[menu]
	if known then return known end
	local function item(key)
		local found = nil
		--: is(found, Optional(menus.Item))
		for _, one in ipairs(menu.items()) do
			if one.key == key then found = one end
		end
		if not found then return self:words("") end
		local mark = found.items and (self.person.rtl and "‹" or "›") or found.checked == "true" and "✓" or ""
		local color = found.disabled and PALE or INK
		local children = on(item_plate, { found.line and 1 or 0, 0 },
			{ kind = "group", arrange = WORDS, children = { self:words(found.name, color), self:words(mark, color) } })
		local sub = found.items and menu:sub(found)
		if sub and sub:opened() then children[3] = self:menu(sub) end
		return { kind = "group", arrange = ITEM, is = menu:item(found), children = children }
	end
	--: is_function(item, { String }, { elements.Element })
	local function away()
		menu:hide()
		return false
	end
	local made = elements.part("menu " .. menu.o.name, function()
		local items, _, x, y = {}, menu:opened()
		--: is(items, List(elements.Element))
		for i, one in ipairs(menu.items()) do items[i] = elements.part(one.key, item, one.key) end
		return { kind = "group", key = "menu", arrange = SHEET, is = menu:is(),
			above = { put = menu.above and arrange.beside or x and y and arrange.at(x, y) or arrange.below, away = not menu.above and away or nil },
			children = on(plate, { 0xffffffff, 6, 1 }, { kind = "group", arrange = ITEMS, children = items }) }
	end)
	self.menus[menu] = made
	return made
end
--: is_function(Parts.menu, { Parts, menus.Menu }, { elements.Element })

function Parts:menu_button(menu)
	--: is(menu, menus.Menu)
	return elements.part(menu.o.name, function()
		local children = on(button_plate, { 0 }, self:words(menu.o.name .. " ▾"))
		if menu:opened() then children[3] = self:menu(menu) end
		return { kind = "group", arrange = BUTTON, is = menu:button(), children = children }
	end)
end
--: is_function(Parts.menu_button, { Parts, menus.Menu }, { elements.Element })

function Parts:select(select)
	--: is(select, selects.Select)
	local source, bar = select.source, bars.new()
	local function option(key)
		local is = select:option(key)
		return { kind = "group", arrange = ITEM, is = is,
			children = on(item_plate, { 0, is.selected and 1 or 0 },
				{ kind = "group", arrange = WORDS, children = { self:words(source.name(key)) } }) }
	end
	--: is_function(option, { String }, { elements.Element })
	local function options()
		return { kind = "view", key = "view", source = source, item = option, fill = arrange.lines, bar = bar, is = select:list() }
	end
	--: is_function(options, { String }, { elements.Element })
	local function beside() return self:scroll_bar(select.o.name, bar) end
	--: is_function(beside, { String }, { elements.Element })
	return elements.part(select.o.name, function()
		local is = select:is()
		local children = on(button_plate, { 0 }, self:words((is.value or "") .. " ▾"))
		if select:opened() then
			children[3] = { kind = "group", key = "options", arrange = SHEET, above = { put = arrange.below, away = function()
				select:hide()
				return false
			end }, children = on(plate, { 0xffffffff, 6, 1 }, { kind = "group", arrange = OPTIONS, children = {
				{ kind = "group", arrange = BESIDE, children = { elements.part("list", options), elements.part("bar", beside) } } } }) }
		end
		return { kind = "group", arrange = BUTTON, is = is, children = children }
	end)
end
--: is_function(Parts.select, { Parts, selects.Select }, { elements.Element })

function Parts:dialog(name, close, content)
	--: is(name, String)
	--: is(close, Function({}, {}))
	--: is(content, elements.Element)
	return { kind = "group", key = name, arrange = ROOM, is = behaviors.dialog({ name = name, close = close }),
		above = { put = arrange.middle, away = nil }, children = on(plate, { 0xffffffff, 10, 1 }, content) }
end
--: is_function(Parts.dialog, { Parts, String, Function({}, {}), elements.Element }, { elements.Element })

function Parts:scroll_bar(name, bar)
	--: is(name, String)
	--: is(bar, bars.Bar)
	local from, to = bar:shows()
	return { kind = "drawing", draw = thumb, args = { from, to }, w = BAR, h = 0,
		is = behaviors.scroll_bar({ name = name, bar = bar, least = THUMB, track = function(at)
			bar:go(at)
			return true
		end }) }
end
--: is_function(Parts.scroll_bar, { Parts, String, bars.Bar }, { elements.Element })

function Parts:typing(name, field)
	--: is(name, String)
	--: is(field, fields.Field)
	return { kind = "text", key = name, text = field.editor.text, style = self.style, color = INK, editor = field.editor,
		stamp = field:shown(), selection = SOFT, caret = 0xffd0402b, is = behaviors.edit({ name = name, field = field }) }
end
--: is_function(Parts.typing, { Parts, String, fields.Field }, { elements.Element })

-- One line, with a frame around it.
function Parts:field(name, field)
	--: is(name, String)
	--: is(field, fields.Field)
	return { kind = "group", arrange = BUTTON, children = on(plate, { 0xffffffff, 8, 1 }, self:typing(name, field)) }
end
--: is_function(Parts.field, { Parts, String, fields.Field }, { elements.Element })

M.Parts = Parts

return M
