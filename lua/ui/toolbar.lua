-- A row of controls for something that goes on in a window, such as a film that plays: buttons, sliders and texts. It doesn't know what they do. A Way offers it as View.toolbars, and the presentation decides where it is.
--
--   toolbar.shown(toolbar, options) -> an element, `wide` logical pixels wide. Options: person, colors (ui.marking's), wide, run(id): runs that action,
--     over(tip): the pointer is over a slider that says something about the place, or no longer over it (nil)
--     wheel(id): the wheel was turned over that slider
--   Toolbar: id, label: as of an action. is_idle_hidden(): whether the controls go away when the pointer rests on the content, as while a film plays
--     parts(): what is in it now, from left to right
--   Part: least: how wide the toolbar has to be for it to be shown, in logical pixels; nil: it always is
--     button: id: of the action. sign: one of ui.signs'. label: the action's, with its key
--     slider: from 0 to 1. wide: in logical pixels; nil: the remaining space. value(), text(): the current value, and as text. set(value, is_dragged): called while it's dragged, and at the end with false
--       tip(value): what is at that place; nil: nothing is shown while pointing at it
--     text: widest: one that is as wide as it can get, so that nothing moves when it changes
--     levels: something that moves with the sound, `wide` logical pixels wide. kind: "spectrum": values() are bars from 0 to 1, from left to right, followed by as many marks of
--       their peaks; "oscilloscope": values() are samples from -1 to 1. A click runs the action `id`
--   Tip: text, picture: optional
--   toolbar.groove, toolbar.value_at(p): how a slider is drawn, and the value under the pointer, for other sliders
local arranges = require("ui.arrange")
local behaviors = require("ui.behaviors")
local controls = require("ui.control")
local display_lists = require("draw.list")
local elements = require("ui.elements")
local markings = require("ui.marking")
local paints = require("draw.paint")
local signs = require("ui.signs")

local M = {}

local max, min = math.max, math.min

--: Tip = { text = String, picture = Optional(paints.Image) }
--: Button = { is = "button", id = String, sign = String, label = String, least = Optional(Number) }
--: Slider = { is = "slider", id = String, label = String, wide = Optional(Number), value = Function({}, { Number }), text = Function({}, { String }), set = Function({ Number, Boolean }, {}), tip = Optional(Function({ Number }, { Tip })), left = Optional(Function({}, {})), least = Optional(Number) }
--: Text = { is = "text", id = String, text = String, widest = String, least = Optional(Number) }
--: Levels = {
--:   is = "levels",
--:   id = String,
--:   label = String,
--:   kind = String,
--:   wide = Number,
--:   values = Function({}, { List(Number) }),
--:   least = Optional(Number),
--: }
--: Part = OneOf(Button, Slider, Text, Levels)
--: Toolbar = { id = String, label = String, is_idle_hidden = Function({}, { Boolean }), parts = Function({}, { List(Part) }) }
--: Options = { person = elements.Person, colors = markings.Colors, wide = Number, run = Function({ String }, {}), over = Function({ Optional(Function({}, { Tip })) }, {}), wheel = Function({ String }, {}) }

-- Logical pixels. LEAST: the slider that gets the remaining space. KNOB: the radius of what is dragged; the ends of the groove are that far from the ends of the slider.
local LETTERS, HIGH, SIGN, LEAST, KNOB, GROOVE = 13, 30, 16, 60, 6, 4

local function plate(list, w, h, args) list:round_rect(0, 0, w, h, args[3] or 0, args[1], 1, args[2]) end
--: is(plate, elements.Draw)
local function back(list, w, h, args, status)
	if status.hovered then list:round_rect(0, 0, w, h, args[1] or 0, args[2]) end
end
--: is(back, elements.Draw)

-- args: the color, and that of the outline or 0. In a square of SIGN. solid: closed shapes, that are filled by strokes from side to side.
local function lines(strokes, wide)
	--: is(strokes, List(List(Number))); is(wide, Number)
	return function(list, _, _, args)
		local color, outline = args[1] or 0, args[2] or 0
		if outline ~= 0 then for _, one in ipairs(strokes) do list:stroke(one, wide + 2.5, outline) end end
		for _, one in ipairs(strokes) do list:stroke(one, wide, color) end
	end
end
--: is_function(lines, { List(List(Number)), Number }, { elements.Draw })
local SIGNS = {} --: is(SIGNS, Map(String, elements.Draw))
for name, one in pairs(signs.SIGNS) do SIGNS[name] = lines(one.strokes, one.wide) end

-- args: the value, its color, that of the rest, and that of the outline or 0.
local function groove(list, w, h, args, status)
	local value, color, line, outline, y = args[1] or 0, args[2] or 0, args[3] or 0, args[4] or 0, h / 2 - GROOVE / 2
	local long = max(0, w - 2 * KNOB)
	local at = KNOB + long * value
	if outline ~= 0 then list:round_rect(KNOB - 1.5, y - 1.5, long + 3, GROOVE + 3, GROOVE / 2 + 1.5, outline) end
	list:round_rect(KNOB, y, long, GROOVE, GROOVE / 2, line)
	list:round_rect(KNOB, y, max(GROOVE, at - KNOB), GROOVE, GROOVE / 2, color)
	local r = (status.hovered or status.pressed) and KNOB or KNOB - 1.5
	if outline ~= 0 then list:round_rect(at - r - 1.5, h / 2 - r - 1.5, 2 * r + 3, 2 * r + 3, r + 1.5, outline) end
	list:round_rect(at - r, h / 2 - r, 2 * r, 2 * r, r, color)
end
--: is(groove, elements.Draw)
M.groove = groove

-- Draws what moves with a sound at x, y: kind: "spectrum": values are bars from 0 to 1 followed by as many marks of their peaks; else: the samples of a line. The values begin after values[from].
function M.draw_levels(list, x, y, w, h, kind, color, peak_color, values, from)
	--: is(list, display_lists.DisplayList); is(x, Number); is(y, Number); is(w, Number); is(h, Number); is(kind, String); is(color, Number); is(peak_color, Number); is(values, List(Number)); is(from, Number)
	local count = #values - from
	if kind == "spectrum" then
		local bars = count / 2
		local each = w / max(1, bars)
		for i = 1, bars do
			local level, peak = values[from + i] or 0, values[from + bars + i] or 0
			local left, high = x + (i - 1) * each, max(1, level * h)
			list:fill(left, y + h - high, max(1, each - 1), high, color)
			if peak > level then list:fill(left, y + h - max(1, peak * h), max(1, each - 1), 1, peak_color) end
		end
	elseif count > 1 then
		local line = {} --: is(line, List(Number))
		for i = 1, count do
			line[#line + 1] = x + (i - 1) * w / (count - 1)
			line[#line + 1] = y + h / 2 - (values[from + i] or 0) * h / 2
		end
		list:stroke(line, 1.2, color)
	end
end
--: is_function(M.draw_levels, { display_lists.DisplayList, Number, Number, Number, Number, String, Number, Number, List(Number), Number }, {})
-- args: 1 for a spectrum and 0 for an oscilloscope, the color, that of the peaks, then the values.
local function levels(list, w, h, args) M.draw_levels(list, 0, 0, w, h, args[1] == 1 and "spectrum" or "oscilloscope", args[2] or 0, args[3] or 0, args, 3) end
--: is(levels, elements.Draw)

local function fixed(w, h, most)
	--: is(w, Number); is(h, Number); is(most, Boolean)
	return { widths = function() return w, w end, place = function(children, room)
		local wide = most and max(w, room.w) or w
		for i = 1, children.count do
			local child = children.at(i)
			local own_w, own_h = child:measure(wide, h)
			child:put((wide - own_w) / 2, (h - own_h) / 2)
		end
		return wide, h
	end }
end
--: is_function(fixed, { Number, Number, Boolean }, { elements.Arrange })
local BUTTON, FLEXIBLE = fixed(28, HIGH - 4, false), fixed(LEAST, HIGH - 4, true)
local slid = {} --: is(slid, Map(Number, elements.Arrange))
local rows = {} --: is(rows, Map(Number, elements.Arrange))
-- As wide as the second child, which isn't drawn.
local WIDEST = { widths = function(children) return children.at(2):widths() end, place = function(children)
	local _, wide = children.at(2):widths()
	local w, h = children.at(1):measure(wide, nil)
	children.at(1):put(wide - w, 0)
	return wide, h
end } --: is(WIDEST, elements.Arrange)

local function whole(wide)
	--: is(wide, Number)
	return { widths = function() return wide, wide end, place = function(children)
		children.at(1):measure(wide, HIGH)
		children.at(1):put(0, 0)
		local _, h = children.at(2):measure(wide - 12, HIGH)
		children.at(2):put(6, (HIGH - h) / 2)
		return wide, HIGH
	end }
end
--: is_function(whole, { Number }, { elements.Arrange })
local wholes = {} --: is(wholes, Map(Number, elements.Arrange))

-- Which value is under the pointer.
function M.value_at(p)
	--: is(p, controls.Pointing)
	return max(0, min(1, (p.x - KNOB) / max(1, p.w - 2 * KNOB)))
end
--: is_function(M.value_at, { controls.Pointing }, { Number })

local function slider(part, o)
	--: is(part, Slider); is(o, Options)
	local colors, wide = o.colors, part.wide
	local tip, left = part.tip, part.left
	local is = { role = "slider", name = part.label, value = part.text(), cursor = "pointer", point = function(p)
		if p.is == "wheel" then
			o.wheel(part.id)
			return true
		end
		if p.is == "press" and p.button ~= "left" then return false end
		local value = M.value_at(p)
		if p.is == "press" or p.is == "move" and p.button == "left" then part.set(value, true) elseif p.is == "release" then part.set(value, false) end
		if tip then o.over(function() return tip(value) end) end
		return true
	end, left = tip and function()
		o.over(nil)
		if left then left() end
	end or nil } --: is(is, controls.Is)
	local arrange = FLEXIBLE --: is(arrange, elements.Arrange)
	if wide then
		arrange = slid[wide] or fixed(wide, HIGH - 4, false)
		slid[wide] = arrange
	end
	return { kind = "group", key = part.id, is = is, arrange = arrange, children = { { kind = "drawing", w = 0, h = 0, draw = groove, args = { part.value(), colors.ink, colors.line, colors.halo and colors.halo.color or 0 } } } }
end
--: is_function(slider, { Slider, Options }, { elements.Element })

function M.shown(bar, o)
	--: is(bar, Toolbar); is(o, Options)
	local colors, children, flexible = o.colors, {}, 0 --: is(children, List(elements.Element)); is(flexible, Number)
	local function text(which)
		--: is(which, String)
		return { kind = "text", text = which, style = o.person.style(LETTERS), color = colors.ink, halo = colors.halo, whole = true }
	end
	--: is_function(text, { String }, { elements.Element })
	for _, part in ipairs(bar.parts()) do
		if part.least and o.wide < part.least then continue end
		if part.is == "button" then
			local id = part.id
			local is = behaviors.button({ name = part.label, press = function() o.run(id) end }) --: is(is, controls.Is)
			is.cursor = "pointer"
			children[#children + 1] = { kind = "group", key = id, is = is, arrange = BUTTON, children = { { kind = "drawing", w = 0, h = 0, draw = back, args = { colors.round, colors.active } },
				{ kind = "drawing", w = SIGN, h = SIGN, draw = SIGNS[part.sign] or plate, args = { colors.ink, colors.halo and colors.halo.color or 0 } } } }
		elseif part.is == "slider" then
			children[#children + 1] = slider(part, o)
			if not part.wide then flexible = #children end
		elseif part.is == "levels" then
			local id, wide = part.id, part.wide
			local is = behaviors.button({ name = part.label, press = function() o.run(id) end }) --: is(is, controls.Is)
			is.cursor = "pointer"
			local args = { part.kind == "spectrum" and 1 or 0, colors.ink, colors.line } --: is(args, List(Number))
			for _, value in ipairs(part.values()) do args[#args + 1] = value end
			local arrange = slid[wide] or fixed(wide, HIGH - 4, false)
			slid[wide] = arrange
			children[#children + 1] = { kind = "group", key = id, is = is, arrange = arrange, children = { { kind = "drawing", w = wide, h = HIGH - 10, draw = levels, args = args } } }
		else
			children[#children + 1] = { kind = "group", key = part.id, arrange = WIDEST, children = { text(part.text), text(part.widest) } }
		end
	end
	local row = rows[flexible] or arranges.row(4, { [flexible] = 1 })
	rows[flexible] = row
	local arrange = wholes[o.wide] or whole(o.wide)
	wholes = { [o.wide] = arrange }
	return { kind = "group", key = bar.id, is = { role = "toolbar", name = bar.label }, arrange = arrange, children = { { kind = "drawing", w = 0, h = 0, draw = plate, args = { colors.fill, colors.line, colors.round }, ground = colors.round }, { kind = "group", key = "", arrange = row, children = children } } }
end
--: is_function(M.shown, { Toolbar, Options }, { elements.Element })

M.HIGH = HIGH

return M
