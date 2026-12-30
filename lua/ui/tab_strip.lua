-- A row of tabs, as the ARIA Authoring Practices have them: one of them is selected, a press selects another. It doesn't know what they show.
--
--   tab_strip.row(options) -> an element. Options: label, tabs, person, colors (ui.marking_menu's). show(index): that one was pressed. close(index): its close button, or the middle button on it. drag(index): it's dragged away
--     hovered: the index of the tab under the pointer, which alone has a close button besides the selected one; over(index): it's another one now, nil: none
--   Tab: label. is_shown: it's the selected one. is_unsaved: it has changes that aren't saved, marked with a dot before its label
local behaviors = require("ui.behaviors")
local controls = require("ui.control")
local control_height = require("ui.control_height")
local elements = require("ui.elements")
local markings = require("ui.marking_menu")
local arranges = require("ui.layout_functions")

local M = {}

local max = math.max

--: Tab = { label = String, is_active = Boolean, is_unsaved = Boolean }
--: Options = {
--:   label = String,
--:   tabs = List(Tab),
--:   person = elements.Person,
--:   colors = markings.Colors,
--:   on_tab_selected = Function({ Number }, {}),
--:   close = Function({ Number }, {}),
--:   drag = Function({ Number }, {}),
--:   hovered = Optional(Number),
--:   on_hovered_tab_changed = Function({ Optional(Number) }, {}),
--: }

-- Logical pixels: the size of the letters and the space around them, the size of the close button, and the space between two tabs. LONGEST: bytes of a label that are shown.
local LETTERS, ACROSS, CLOSE, GAP, LONGEST = 14, 10, 16, 3, 40

-- args: the fill, the line, the roundness, the line under the pointer, the color of the focus. Only the selected tab has the other fill, so the pointer changes the line.
local function plate(list, w, h, args, status)
	list:round_rect(0, 0, w, h, args[3] or 0, args[1], 1, status.hovered and args[4] or args[2])
	if status.focused and status.is_focused_by_keyboard then list:round_rect(2, 2, w - 4, h - 4, max(0, (args[3] or 0) - 2), nil, 1.5, args[5]) end
end
--: is(plate, elements.Draw)

-- args: the color of the cross, of its outline (0: none), the fill under the pointer, the roundness.
local function cross(list, w, h, args, status)
	if status.hovered then list:round_rect(0, 0, w, h, args[4] or 0, args[3]) end
	local x, y, color, outline = w / 2, h / 2, args[1] or 0, args[2] or 0
	local one, other = { x - 3.5, y - 3.5, x + 3.5, y + 3.5 }, { x + 3.5, y - 3.5, x - 3.5, y + 3.5 }
	if outline ~= 0 then
		list:stroke(one, 4, outline)
		list:stroke(other, 4, outline)
	end
	list:stroke(one, 1.5, color)
	list:stroke(other, 1.5, color)
end
--: is(cross, elements.Draw)

-- The plate, the label, and the close button, for which there is room also while it isn't there, so that no tab moves under the pointer.
local TAB = { measure_intrinsic_widths = function(children)
	local _, wide = children.get_child(2):measure_intrinsic_widths()
	return wide + 2 * ACROSS + CLOSE, wide + 2 * ACROSS + CLOSE
end, place_children = function(children)
	local text = children.get_child(2)
	local _, wide = text:measure_intrinsic_widths()
	local _, h = text:measure(wide, nil)
	local high, top = control_height.get_height_and_content_top(h)
	text:set_position(ACROSS, top)
	if children.count > 2 then
		children.get_child(3):measure(CLOSE, CLOSE)
		children.get_child(3):set_position(ACROSS + wide + ACROSS / 2, (high - CLOSE) / 2)
	end
	children.get_child(1):measure(wide + 2 * ACROSS + CLOSE, high)
	children.get_child(1):set_position(0, 0)
	return wide + 2 * ACROSS + CLOSE, high
end } --: is(TAB, elements.LayoutManager)
local ROW = arranges.row(GAP)

local function short(label)
	--: is(label, String)
	--: returns(String)
	if #label <= LONGEST then return label end
	-- Not within a character.
	return (label:sub(1, LONGEST):gsub("[\192-\255]?[\128-\191]*$", "")) .. "…"
end

function M.row(o)
	--: is(o, Options)
	--: returns(elements.Element)
	local colors, children = o.colors, {} --: is(children, List(elements.Element))
	for i, one in ipairs(o.tabs) do
		local name = (one.is_unsaved and "• " or "") .. one.label
		local is = behaviors.button({ name = name, press = function() o.on_tab_selected(i) end, stays = true }) --: is(is, controls.ControlProperties)
		is.role, is.selected, is.cursor = "tab", one.is_active, "pointer"
		is.entered = function() o.on_hovered_tab_changed(i) end
		is.on_pointer_leave = function() o.on_hovered_tab_changed(nil) end
		is.drag = function(dragged) if dragged.start then o.drag(i) end end
		is.on_pointer_input = function(p)
			if p.discriminator ~= "press" or p.button ~= "middle" then return false end
			o.close(i)
			return true
		end
		local parts = {
			{ discriminator = "drawing", w = 0, h = 0, draw = plate, args = { one.is_active and colors.active or colors.fill, one.is_active and (colors.active_line or colors.ink) or colors.line, colors.corner_radius_px, colors.active_line or colors.ink, colors.ink }, background_corner_radius = colors.corner_radius_px },
			{ discriminator = "text", text = (one.is_unsaved and "• " or "") .. short(one.label), style = o.person.style(LETTERS), color = one.is_active and colors.ink or colors.secondary_text_color, halo = colors.text_halo, is_single_line = true },
		} --: is(parts, List(elements.Element))
		if one.is_active or o.hovered == i then
			local closes = behaviors.button({ name = "Close tab", press = function() o.close(i) end, stays = true }) --: is(closes, controls.ControlProperties)
			closes.cursor = "pointer"
			parts[3] = { discriminator = "drawing", key = "close", w = CLOSE, h = CLOSE, draw = cross, args = { colors.ink, colors.text_halo and colors.text_halo.color or 0, colors.active, colors.corner_radius_px }, is = closes }
		end
		children[i] = { discriminator = "group", key = "tab " .. i, is = is, arrange = TAB, children = parts }
	end
	return { discriminator = "group", key = o.label, is = { role = "tablist", name = o.label }, arrange = ROW, children = children }
end

return M
