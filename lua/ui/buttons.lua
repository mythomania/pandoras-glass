-- A row of buttons with text or signs, such as the most used actions of a window, or the tools for editing it. It doesn't know what they do.
--
--   buttons.row(options) -> an element. Options: label, buttons, person, colors (ui.marking's), run(id): one was pressed. over(hint): the pointer is over one with this hint (also its label, if only a sign is seen), or no longer over one (nil)
--     room: how wide the row can be (logical pixels), and fits(count): called while it's laid out if only the first `count` buttons have room, so that the caller can leave the others out; nil: any width
--   Button: id, label. hint: its keys, nil: none. about: what it does, if the label doesn't say it. is_on: whether it's the current one of several; nil: it isn't one of several. is_destructive: in the colors' `danger`
--     sign: shown instead of the label: lines, each a list of x, y, x, y, … in a square of 14 logical pixels. It's always the same for an id
local arranges = require("ui.arrange")
local behaviors = require("ui.behaviors")
local controls = require("ui.control")
local elements = require("ui.elements")
local markings = require("ui.marking")

local M = {}

local max = math.max

--: Button = { about = Optional(String), is_destructive = Optional(Boolean), id = String, label = String, hint = Optional(String), is_on = Optional(Boolean), sign = Optional(List(List(Number))) }
--: Options = { label = String, buttons = List(Button), person = elements.Person, colors = markings.Colors, run = Function({ String }, {}), over = Function({ Optional(String) }, {}), room = Optional(Number), fits = Optional(Function({ Number }, {})) }

-- Logical pixels: the size of the letters, and the space around them; the size of a sign, and the space around it.
local LETTERS, ACROSS, DOWN, SIGN, SPACE = 14, 10, 5, 14, 8

-- args: the fill, the line, the roundness, the fill under the pointer, the color of the focus.
local function plate(list, w, h, args, status)
	list:round_rect(0, 0, w, h, args[3] or 0, status.hovered and args[4] or args[1], 1, args[2])
	if status.focused and status.by_key then list:round_rect(2, 2, w - 4, h - 4, max(0, (args[3] or 0) - 2), nil, 1.5, args[5]) end
end
--: is(plate, elements.Draw)

local PADDED = { widths = function(children)
	local _, wide = children.at(2):widths()
	return wide + 2 * ACROSS, wide + 2 * ACROSS
end, place = function(children)
	local text = children.at(2)
	local _, wide = text:widths()
	local _, h = text:measure(wide, nil)
	text:put(ACROSS, DOWN)
	children.at(1):measure(wide + 2 * ACROSS, h + 2 * DOWN)
	children.at(1):put(0, 0)
	return wide + 2 * ACROSS, h + 2 * DOWN
end } --: is(PADDED, elements.Arrange)
-- A sign, as high as a line of letters.
local WITH_SIGN = { widths = function() return SIGN + 2 * SPACE, SIGN + 2 * SPACE end, place = function(children)
	local wide, high = SIGN + 2 * SPACE, SIGN + 2 * SPACE
	children.at(2):measure(SIGN, SIGN)
	children.at(2):put(SPACE, SPACE)
	children.at(1):measure(wide, high)
	children.at(1):put(0, 0)
	return wide, high
end } --: is(WITH_SIGN, elements.Arrange)
local draws = {} --: is(draws, Map(String, elements.Draw))
local function sign_of(id, strokes)
	--: is(id, String); is(strokes, List(List(Number)))
	local known = draws[id]
	if known then return known end
	local function new(list, _, _, args)
		local color, halo = args[1] or 0, args[2] or 0
		if halo ~= 0 then for _, one in ipairs(strokes) do list:stroke(one, 4, halo) end end
		for _, one in ipairs(strokes) do list:stroke(one, 1.5, color) end
	end
	--: is(new, elements.Draw)
	draws[id] = new
	return new
end
--: is_function(sign_of, { String, List(List(Number)) }, { elements.Draw })
local GAP = 3
local ROW = arranges.row(GAP)
-- As ROW, but no wider than this. What doesn't fit is only cut off until the caller has left it out.
local function limited(room, fits)
	--: is(room, Number); is(fits, Function({ Number }, {}))
	return { widths = function(children)
		local narrow, wide = ROW.widths(children)
		return math.min(room, narrow), math.min(room, wide)
	end, place = function(children, within)
		local x, high, count = 0, 0, 0
		for i = 1, children.count do
			local child = children.at(i)
			local _, own = child:widths()
			local w, h = child:measure(own, nil)
			child:put(x, 0)
			if x + w <= room then count, high = i, max(high, h) end
			x = x + w + GAP
		end
		if count < children.count then fits(count) end
		return math.min(room, within.w, x - GAP), high
	end }
end
--: is_function(limited, { Number, Function({ Number }, {}) }, { elements.Arrange })

function M.row(o)
	--: is(o, Options)
	local colors, children = o.colors, {} --: is(children, List(elements.Element))
	for i, one in ipairs(o.buttons) do
		local id, hint, is_on, sign = one.id, one.hint, one.is_on, one.sign
		if sign then hint = one.label .. (hint and " · " .. hint or "") end
		if one.about then hint = (hint and hint .. "\n" or "") .. one.about end
		local is = behaviors.button({ name = one.label, press = function() o.run(id) end }) --: is(is, controls.Is)
		is.cursor = "pointer"
		if is_on ~= nil then is.role, is.checked = "radio", tostring(is_on) end
		if hint then
			is.entered = function() o.over(hint) end
			is.left = function() o.over(nil) end
		end
		local ink, halo = colors.ink, colors.halo
		if one.is_destructive then ink, halo = colors.danger, colors.danger_halo end
		children[i] = { kind = "group", key = id, is = is, arrange = sign and WITH_SIGN or PADDED, children = {
			{ kind = "drawing", w = 0, h = 0, draw = plate, args = { is_on and colors.active or colors.fill, is_on and (colors.active_line or colors.ink) or colors.line, colors.round, colors.active, colors.ink }, ground = colors.round },
			sign and { kind = "drawing", w = SIGN, h = SIGN, draw = sign_of(id, sign), args = { ink, halo and halo.color or 0 } } or { kind = "text", text = one.label, style = o.person.style(LETTERS), color = ink, halo = colors.halo, whole = true } } }
	end
	local room, fits = o.room, o.fits
	return { kind = "group", key = o.label, is = { role = "toolbar", name = o.label }, arrange = room and fits and limited(room, fits) or ROW, children = children }
end
--: is_function(M.row, { Options }, { elements.Element })

return M
