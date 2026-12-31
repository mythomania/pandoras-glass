-- What a look (ui.style_sheets) means in a window: which conditions hold, how large the box of a thing is, and what is drawn behind and
-- in front of it. It doesn't know what the things are; ui.window_renderer does. ui.page says the same in CSS.
--
--   dress.new({ person, state, pictures }) -> dresser
--     state: ui.interaction_state of the window; pictures(name): the picture that a look names, or nil
--   dresser.of(sheet) -> dress: a look, prepared
--   dresser.wear(dress, kind, rule) -> worn: what holds for things of that kind that name that rule
--   dresser.met(worn, near) -> mask, may; dresser.rule(worn, mask) -> the rule at the moment
--   dresser.box(worn, mask, may, ink, dressed) -> element: children in a box with all that the rule says
--   dresser.scrolls(worn, mask, may, ink, scrolled) -> element: the same around a view, with a scroll bar where it doesn't fit, or two
--   dresser.ink(size, color, weight, align, halo), dresser.inked(ink, rule), dresser.style(ink, letters, tab, hangs): what is passed on to texts inside
--   dresser.text(words, ink, key, is) -> element
local bars = require("ui.bar")
local display = require("draw.display_list")
local controls = require("ui.control")
local elements = require("ui.elements")
local filling = require("ui.object_fit")
local lays = require("ui.lays")
local layouts = require("text.layout")
local looks = require("ui.style_sheets")
local paints = require("draw.paint")
local pixel_images = require("draw.pixel_image")
local shapes = require("draw.shape")
local shifted = require("ui.offset_drawing")
local states = require("ui.interaction_state")
local types = require("ui.layouts.layout_interface")

local M = {}

local floor, max, min, huge, rad = math.floor, math.max, math.min, math.huge, math.rad

--: Options = {
--:   person = elements.UserPreferences, state = states.InteractionState, pictures = Optional(Function({ String }, { Optional(pixel_images.PixelImage) })),
--: }

-- What is passed on to what is inside.
--: Ink = { size = Number, color = looks.Color, weight = Number, align = String, halo = Optional(display.Halo) }
-- What conditions ask about a thing, and about those around it. name: of the rule that it names itself. path: its name for
-- ui.interaction_state.
--: Near = {
--:   kind = String, name = Optional(String), path = String, chosen = Boolean, open = Boolean, off = Boolean,
--:   states = Optional(List(String)), above = Optional(Near),
--: }

-- A condition of a rule. fluid: it is only about the pointer and the focus and changes no size, so that the drawing can
-- see to it by itself, and nothing is described anew when the pointer moves.
--: Condition = { when = looks.ConditionalStyle, fluid = Boolean }
-- names: of the rules of what is in it. more: what else its place depends on. bar: of what scrolls; size: of what scrolls both ways (Across).
--: Box = { names = List(String), more = String, bar = Optional(bars.ScrollBarState), size = Optional(Size), arrange = elements.LayoutManager }
-- A rule with the conditions that are met. boxes: its arrangements, one for each row of names. bare: how wide it is with nothing in
-- it, logical pixels; least: how narrow it can be, if it says so.
--: Now = {
--:   rule = looks.StyleRule, boxes = List(Box), as = Optional(elements.GroupEffects), clip = elements.ClipBorder, bare = Number, least = Optional(Number),
--: }
-- nows: by the numbers of the conditions that are met, as bits.
--: Rules = { rule = looks.StyleRule, conditions = List(Condition), nows = Map(Number, Now) }
-- A rule as things of one kind wear it. plate: whether it can have anything behind it; front: or in front; boxed: whether it has any use for
-- a box; felt: whether it asks for the pointer. rings: whether it can have a ring; full: which always lies over what is inside.
-- shows: whether it says itself that the keys go there.
--: Worn = {
--:   rules = Rules, name = Optional(String), plate = Boolean, front = Boolean, rings = Boolean, full = Boolean, boxed = Boolean,
--:   felt = Boolean, shows = Boolean, draw = elements.DrawFunction, ring = elements.DrawFunction, over = elements.DrawFunction,
--: }
-- A look, prepared. watched: the names of rules around that something inside asks about, and whether for the pointer. blends:
-- something can blend with what is behind it.
--: Dress = { sheet = looks.StyleSheet, worn = Map(String, Map(looks.StyleRule, Worn)), watched = Map(String, Boolean), blends = Boolean }

-- One element around children. own: widths of its own, whatever is in it; mark: what a mark takes up in it in any case. middle: what stands alone in it is in the middle of
-- its height. start: what is in it stays as high as it is where there is more room. least: how narrow it can be made, if that isn't as its rule says. ring: it can have the focus itself, though
-- its kind usually doesn't. full: something in it would hide a ring that it has. names: of the rules of the children, for arrangements that go by them; none: only the first
-- child counts.
--: Dressed = {
--:   key = Optional(String), is = Optional(controls.ControlProperties), names = List(String), children = List(elements.Element),
--:   middle = Optional(Boolean), start = Optional(Boolean), one = Optional(Boolean), own = Optional(List(Number)), mark = Optional(Number),
--:   least = Optional(Number), above = Optional(elements.OverlayPlacement), ring = Optional(Boolean), full = Optional(Boolean),
--:   last = Optional(Boolean), alone = Optional(Boolean), behind = Optional(elements.GroupBackdrop),
--: }
-- alone: what blends in it sees nothing of what is behind it, as in a page, but for `behind` if its rule has no fill.
-- view: what scrolls; its rule's room around is seen to: at the sides by this, above and below by what is in it.
-- most: how high it gets if the rule doesn't say it, logical pixels. sides: whether there is room at the sides.
-- across: it can also be scrolled from side to side; thumb: of the bar for that; size: how large all of it is in so much room.
-- below: the thumb of a bar below the view, for a view whose content scrolls sideways by itself. It always has its room, so that nothing moves
-- when a wide line comes into view.
-- high: how high it is if nobody says it. within: whether it is never wider than the room, whatever its rule says. over: what is open there, above everything else.
--: Size = Function({ Number, Number }, { Number, Number })
-- lies_over: the bars are drawn over what is seen instead of beside it, so that its room is always the same.
--: Across = { thumb = elements.Element, size = Size, lies_over = Optional(Boolean) }
--: Scrolled = {
--:   across = Optional(Across), below = Optional(elements.Element), key = Optional(String), is = Optional(controls.ControlProperties),
--:   view = elements.Element, bar = bars.ScrollBarState, thumb = elements.Element, one = Optional(Boolean), own = Optional(List(Number)),
--:   most = Optional(Number), high = Optional(Number), over = Optional(elements.Element), sides = Boolean, within = Optional(Boolean),
--:   above = Optional(elements.OverlayPlacement), ring = Optional(Boolean), alone = Optional(Boolean),
--: }

-- How wide the scroll bar of a window is.
M.BAR = 14
local BAR = M.BAR

local NONE = {}
--: is(NONE, looks.StyleRule)
local NO_NAMES = {}
--: is(NO_NAMES, List(String))
M.NO_NAMES = NO_NAMES

local function bit(mask, i)
	--: is(mask, Number)
	--: is(i, Number)
	--: returns(Boolean)
	return floor(mask / 2 ^ (i - 1)) % 2 == 1
end

local function same_names(a, b)
	--: is(a, List(String))
	--: is(b, List(String))
	--: returns(Boolean)
	if #a ~= #b then return false end
	for i, name in ipairs(a) do
		if b[i] ~= name then return false end
	end
	return true
end

-- A color, seen through: how much of it is left, 0 to 1.
function M.thin(value, part)
	--: is(value, Number)
	--: is(part, Number)
	--: returns(Number)
	return floor(255 * part + 0.5) * 2 ^ 24 + value % 2 ^ 24
end

-- Whether it is drawn as one picture.
local function is_whole(w)
	--: is(w, looks.ConditionalStyle)
	--: returns(Boolean)
	return (w.opacity or w.rotation_degrees or w.scale or w.blend_mode or w.clip_shape or w.foreground_layers) ~= nil
end

-- Whether something other than what is painted behind or in front of it can change.
local function moves(w, rule)
	--: is(w, looks.ConditionalStyle)
	--: is(rule, looks.StyleRule)
	--: returns(Boolean)
	return (w.layout or w.padding_inline_rem or w.padding_block_rem or w.padding_inline_start_rem or w.padding_inline_end_rem or w.padding_top_rem or w.padding_bottom_rem or w.min_width_rem or w.max_width_rem or w.min_height_rem or w.max_height_rem or w.font_size_rem
		or w.font_weight or w.text_color or w.text_halo or w.text_align) ~= nil or is_whole(w)
		-- A border takes up room, but another color of it doesn't.
		or w.border_color ~= nil and rule.border_color == nil
end

local function paints_on(w)
	--: is(w, looks.ConditionalStyle)
	--: returns(Boolean)
	return (w.background_color or w.border_color or w.outline_color or w.background_layers or w.shadows) ~= nil
end

local function boxes(w)
	--: is(w, looks.ConditionalStyle)
	--: returns(Boolean)
	return paints_on(w) or is_whole(w) or (w.layout or w.padding_inline_rem or w.padding_block_rem or w.padding_inline_start_rem or w.padding_inline_end_rem or w.padding_top_rem or w.padding_bottom_rem or w.min_width_rem or w.max_width_rem
		or w.min_height_rem or w.max_height_rem) ~= nil
end

local function in_pixels(cut, em)
	--: is(cut, looks.ClipShape)
	--: is(em, Number)
	--: returns(looks.ClipShape)
	if cut.discriminator == "round" then return { discriminator = "round", corner_radius_rem = cut.corner_radius_rem * em } else return cut end
end

local function as_of(rule, em)
	--: is(rule, looks.StyleRule)
	--: is(em, Number)
	--: returns(Optional(elements.GroupEffects))
	if not is_whole(looks.get_declarations(rule)) then return nil end
	local turned = rule.rotation_degrees
	return { opacity = rule.opacity, rotation_radians = turned and rad(turned), scale = rule.scale, blend_mode = rule.blend_mode, clip_shape = rule.clip_shape and in_pixels(rule.clip_shape, em) }
end

local function now_of(rules, mask, em)
	--: is(rules, Rules)
	--: is(mask, Number)
	--: is(em, Number)
	--: returns(Now)
	local known = rules.nows[mask]
	if known then return known end
	local rule = looks.resolve_conditions(rules.rule, function(i) return bit(mask, i) end)
	local bare = ((rule.padding_inline_start_rem or rule.padding_inline_rem or 0) + (rule.padding_inline_end_rem or rule.padding_inline_rem or 0)) * em + (rule.border_color and 2 or 0)
	local border = rule.border_color and 1 or 0
	local clip = { border_width_px = border, corner_radius_px = max(0, (rule.corner_radius_rem or 0) * em - border) }
	--: is(clip, elements.ClipBorder)
	local now = { rule = rule, boxes = {}, as = as_of(rule, em), clip = clip, bare = bare, least = rule.min_width_rem and max(rule.min_width_rem * em, bare) }
	--: is(now, Now)
	rules.nows[mask] = now
	return now
end

local ALONE = { opacity = 1 }
--: is(ALONE, elements.GroupEffects)
local function whole_of(now, alone, behind)
	--: is(now, Now)
	--: is(alone, Optional(Boolean))
	--: is(behind, Optional(elements.GroupBackdrop))
	--: returns(Optional(elements.GroupEffects))
	if now.as then return now.as end
	if alone and behind and not now.rule.background_color then return { opacity = 1, backdrop = behind } end
	return alone and ALONE or nil
end

-- Sizes -------------------------------------------------------------------------------------------

-- What a rule says about the size of a box, in logical pixels.
--: Sizes = {
--:   border = Number, before = Number, after = Number, top = Number, bottom = Number, least_w = Number, most_w = Number, least_h = Number,
--:   most_h = Number,
--: }
local function sizes_of(rule, em, own)
	--: is(rule, looks.StyleRule)
	--: is(em, Number)
	--: is(own, Optional(List(Number)))
	--: returns(Sizes)
	local border = rule.border_color and 1 or 0
	return { border = border, before = (rule.padding_inline_start_rem or rule.padding_inline_rem or 0) * em + border, after = (rule.padding_inline_end_rem or rule.padding_inline_rem or 0) * em + border,
		top = (rule.padding_top_rem or rule.padding_block_rem or 0) * em + border, bottom = (rule.padding_bottom_rem or rule.padding_block_rem or 0) * em + border,
		least_w = rule.min_width_rem and rule.min_width_rem * em or own and own[1] or 0, most_w = rule.max_width_rem and rule.max_width_rem * em or huge,
		least_h = (rule.min_height_rem or 0) * em, most_h = rule.max_height_rem and rule.max_height_rem * em or huge }
end

-- plate: whether the first child is drawn behind the others. overs: how many of the last ones are drawn over them.
--: Shape = {
--:   em = Number, rtl = Boolean, plate = Boolean, overs = Number, middle = Boolean, start = Optional(Boolean),
--:   own = Optional(List(Number)), mark = Optional(Number),
--: }

-- The drawings before and after the others.
local function put_drawings(children, w, h, o)
	--: is(children, elements.LayoutChildren)
	--: is(w, Number)
	--: is(h, Number)
	--: is(o, Shape)
	--: returns()
	if o.plate then
		local plate = children.get_child(1)
		plate:measure(w, h)
		plate:set_position(0, 0)
	end
	for i = children.count - o.overs + 1, children.count do
		local over = children.get_child(i)
		over:measure(w, h)
		over:set_position(0, 0)
	end
end

-- The arrangement of a thing with room, border and drawings.
local function box_of(rule, names, o)
	--: is(rule, looks.StyleRule)
	--: is(names, List(String))
	--: is(o, Shape)
	--: returns(elements.LayoutManager)
	local em, rtl, first, own, others = o.em, o.rtl, o.plate and 1 or 0, o.own, (o.plate and 1 or 0) + o.overs
	local s = sizes_of(rule, em, own)
	local before, after, top, bottom, least_w, most_w, least_h, most_h = s.before, s.after, s.top, s.bottom, s.least_w, s.most_w, s.least_h, s.most_h
	local left = rtl and after or before
	-- What stands alone in it needs none.
	local lay = rule.layout and #names > 0 and lays.get_layout(rule.layout) or #names > 0 and lays.DEFAULT_LAYOUT or nil

	local function kids_of(children, w)
		--: is(children, elements.LayoutChildren)
		--: is(w, Number)
		--: returns(types.LayoutChildren)
		local owns = {}
		--: is(owns, List(Number))
		local kids = { count = children.count - others, style_names = names,
			get_intrinsic_widths = function(i)
				local a, b = children.get_child(first + i):measure_intrinsic_widths()
				return a / em, b / em
			end,
			get_min_and_empty_width = function(i)
				local a, bare = children.get_child(first + i):get_min_and_empty_width()
				return a and a / em, bare / em
			end,
			measure_height = function(i, width)
				local got, h = children.get_child(first + i):measure(width * em, nil)
				owns[i] = got
				return h / em
			end,
			place_child = function(i, x, y, width, h)
				local child = children.get_child(first + i)
				if h then owns[i] = child:measure(width * em, h * em) end
				child:set_position(left + (rtl and w - x * em - (owns[i] or 0) or x * em), top + y * em)
			end }
		--: is(kids, types.LayoutChildren)
		return kids
	end

	local room = before + after
	local limits = { min_width = rule.min_width_rem and (least_w - room) / em, max_width = rule.max_width_rem and (most_w - room) / em }
	--: is(limits, types.ContainerWidthLimits)
	local arrangement = {
		measure_intrinsic_widths = function(children)
			local a, b = 0, 0
			if own then a, b = own[1] or 0, own[2] or 0 else
				if lay then
					a, b = lay.compute_intrinsic_widths(kids_of(children, 0), limits)
					a, b = a * em, b * em
				elseif children.count > others then a, b = children.get_child(first + 1):measure_intrinsic_widths() end
				a, b = a + before + after, b + before + after
			end
			a = max(least_w, min(most_w, a))
			return a, max(a, min(most_w, b))
		end,
		place_children = function(children, room)
			local w = max(least_w, min(most_w, room.width), before + after + (o.mark or 0))
			local inside, height = max(0, w - before - after), max(least_h, min(most_h, room.height or 0))
			local inner, h = max(0, height - top - bottom), 0
			if lay then
				h = lay.place_children({ width = inside / em, height = not o.start and inner > 0 and inner / em or nil }, kids_of(children, inside)) * em
			elseif children.count > others then
				local child = children.get_child(first + 1)
				local got, ch = child:measure(inside, not o.middle and room.height and inner or nil)
				child:set_position(rtl and left + inside - got or left, top + (o.middle and max(0, inner - ch) / 2 or 0))
				h = ch
			end
			height = max(least_h, min(most_h, max(height, h + top + bottom)), top + bottom)
			put_drawings(children, w, height, o)
			return w, height
		end,
	}
	--: is(arrangement, elements.LayoutManager)
	return arrangement
end

-- A view as high as what is in it, up to a limit; beyond that with a scroll bar, which takes up room then, as in browsers on
-- a desktop. children: the plate if there is one, the view, the bar, what is in front.
local function around_view(rule, bar, o, d)
	--: is(rule, looks.StyleRule)
	--: is(bar, bars.ScrollBarState)
	--: is(o, Shape)
	--: is(d, Scrolled)
	--: returns(elements.LayoutManager)
	local first, own, sides, natural = o.plate and 1 or 0, o.own, d.sides, d.high
	local s = sizes_of(rule, o.em, own)
	local border, most_h = s.border, rule.max_height_rem and s.most_h or d.most or huge
	local before, after = sides and s.before or border, sides and s.after or border
	local arrangement = {
		measure_intrinsic_widths = function(children)
			local a, b = 0, 0
			if own then a, b = own[1] or 0, own[2] or 0 else
				a, b = children.get_child(first + 1):measure_intrinsic_widths()
				a, b = a + before + after, b + before + after
			end
			a = max(s.least_w, min(s.most_w, a))
			return a, max(a, min(s.most_w, b))
		end,
		place_children = function(children, room)
			local w, view, thumb = max(s.least_w, min(s.most_w, room.width), before + after), children.get_child(first + 1), children.get_child(first + 2)
			if d.within then w = min(w, room.width) end
			local wanted = natural or room.height
			local height = wanted and max(s.least_h, min(most_h, wanted)) or max(s.least_h, most_h)
			local inside, below = max(0, w - before - after), d.below and BAR or 0
			local inner = max(0, height - 2 * border - below)
			local limit, h = inner < huge and inner or nil, 0 --: is(limit, Optional(Number))
			local function tries(with_bar)
				--: is(with_bar, Boolean)
				--: returns(Boolean)
				local _, high_ = view:measure(with_bar and inside - BAR or inside, limit)
				h = high_
				return bar.visible_end - bar.visible_start < 1 and inside > BAR
			end
			-- First as it was the last time: in another width a text has another height, and a view at its end would be scrolled to the end of that.
			local before_ = bar.visible_end - bar.visible_start < 1 and inside > BAR
			local scrolls = tries(before_)
			if scrolls ~= before_ then
				local still = tries(scrolls)
				if still and not scrolls then
					tries(true)
					scrolls = true
				end
			end
			if not wanted then height = max(s.least_h, h + 2 * border + below) end
			view:set_position(o.rtl and after + (scrolls and BAR or 0) or before, border)
			if scrolls then
				thumb:measure(BAR, height - 2 * border - below)
				thumb:set_position(o.rtl and border or w - border - BAR, border)
			else thumb:set_position(0, -huge) end
			if d.below then
				local across, seen = children.get_child(first + 3), scrolls and inside - BAR or inside
				across:measure(seen, BAR)
				across:set_position(o.rtl and w - before - seen or before, height - border - BAR)
			end
			put_drawings(children, w, height, o)
			return w, height
		end,
	}
	--: is(arrangement, elements.LayoutManager)
	return arrangement
end

-- The same around what is scrolled both ways: the plate if there is one, the view, both bars, what is in front.
local function around_both(rule, o, d, size)
	--: is(rule, looks.StyleRule)
	--: is(o, Shape)
	--: is(d, Scrolled)
	--: is(size, Function({ Number, Number }, { Number, Number }))
	--: returns(elements.LayoutManager)
	local first, own, natural, s = o.plate and 1 or 0, o.own, d.high, sizes_of(rule, o.em, o.own)
	local border, lies_over = s.border, d.across ~= nil and d.across.lies_over == true
	local arrangement = {
		measure_intrinsic_widths = function()
			-- What a plane would like to have is said without its border there.
			local a = max(s.least_w, min(s.most_w, own and own[1] or 0))
			return a, max(a, min(s.most_w, (own and own[2] or 0) + 2 * border))
		end,
		place_children = function(children, room)
			local w, view, down, across = max(s.least_w, min(s.most_w, room.width), 2 * border), children.get_child(first + 1), children.get_child(first + 2), children.get_child(first + 3)
			local height = max(s.least_h, min(s.most_h, natural or room.height or 0), 2 * border)
			local inside, inner = w - 2 * border, height - 2 * border
			-- A bar takes up room, so that the other one can be needed, too.
			local beside, below = 0, 0
			if lies_over then
				local width, tall = size(inside, inner)
				beside, below = tall > inner + 0.5 and inside > BAR and BAR or 0, width > inside + 0.5 and inner > BAR and BAR or 0
			else for _ = 1, 2 do
				local _, tall = size(max(0, inside - beside), max(0, inner - below))
				if tall > inner - below + 0.01 and inside > BAR then beside = BAR end
				local width = size(max(0, inside - beside), max(0, inner - below))
				if width > inside - beside + 0.01 and inner > BAR then below = BAR end
			end end
			if lies_over then
				view:measure(inside, inner)
				view:set_position(border, border)
			else
				view:measure(inside - beside, inner - below)
				view:set_position(border + (o.rtl and beside or 0), border)
			end
			if beside > 0 then
				down:measure(BAR, inner - below)
				down:set_position(o.rtl and border or w - border - BAR, border)
			else down:set_position(0, -huge) end
			if below > 0 then
				across:measure(inside - beside, BAR)
				across:set_position(border + (o.rtl and beside or 0), height - border - BAR)
			else across:set_position(0, -huge) end
			put_drawings(children, w, height, o)
			return w, height
		end,
	}
	--: is(arrangement, elements.LayoutManager)
	return arrangement
end

-- What a picture is as large as when its width and height each have to be within limits: its shape is kept as long as they
-- allow it (CSS 2.2, 10.4).
local function kept_shape(w, h, least_w, most_w, least_h, most_h)
	--: is(w, Number)
	--: is(h, Number)
	--: is(least_w, Number)
	--: is(most_w, Number)
	--: is(least_h, Number)
	--: is(most_h, Number)
	--: returns(Number, Number)
	most_w, most_h = max(least_w, most_w), max(least_h, most_h)
	if w > most_w and h > most_h then
		if most_w / w <= most_h / h then return most_w, max(least_h, most_w * h / w) end
		return max(least_w, most_h * w / h), most_h
	elseif w < least_w and h < least_h then
		if least_w / w <= least_h / h then return min(most_w, least_h * w / h), least_h end
		return least_w, min(most_h, least_w * h / w)
	elseif w > most_w then return most_w, max(least_h, min(most_h, most_w * h / w))
	elseif w < least_w then return least_w, max(least_h, min(most_h, least_w * h / w))
	elseif h > most_h then return max(least_w, min(most_w, most_h * w / h)), most_h
	elseif h < least_h then return max(least_w, min(most_w, least_h * w / h)), least_h end
	return w, h
end

-- A picture of w by h logical pixels, never wider than there is room.
local function around_picture(rule, w, h, o)
	--: is(rule, looks.StyleRule)
	--: is(w, Number)
	--: is(h, Number)
	--: is(o, Shape)
	--: returns(elements.LayoutManager)
	local s, first = sizes_of(rule, o.em, nil), o.plate and 1 or 0
	local across, down = s.before + s.after, s.top + s.bottom
	local function fit(room)
		--: is(room, Number)
		--: returns(Number, Number)
		return kept_shape(w, h, max(0, s.least_w - across), max(0, min(s.most_w, room) - across), max(0, s.least_h - down), max(0, s.most_h - down))
	end
	local arrangement = {
		measure_intrinsic_widths = function()
			local width = fit(huge)
			return max(s.least_w, across), width + across
		end,
		place_children = function(children, room)
			local width, height = fit(room.width)
			local picture = children.get_child(first + 1)
			picture:measure(width, height)
			picture:set_position(o.rtl and s.after or s.before, s.top)
			put_drawings(children, width + across, height + down, o)
			return width + across, height + down
		end,
	}
	--: is(arrangement, elements.LayoutManager)
	return arrangement
end

-- A box that is as wide as it is high, whatever is in it, unless its rule says something else.
local function around_square(rule, size, o)
	--: is(rule, looks.StyleRule)
	--: is(size, Number)
	--: is(o, Shape)
	--: returns(elements.LayoutManager)
	local s, first = sizes_of(rule, o.em, nil), o.plate and 1 or 0
	local w, h = max(s.least_w, min(s.most_w, size)), max(s.least_h, min(s.most_h, size))
	local arrangement = {
		measure_intrinsic_widths = function() return w, w end,
		place_children = function(children)
			local mark = children.get_child(first + 1)
			mark:measure(max(0, w - 2 * s.border), max(0, h - 2 * s.border))
			mark:set_position(s.border, s.border)
			put_drawings(children, w, h, o)
			return w, h
		end,
	}
	--: is(arrangement, elements.LayoutManager)
	return arrangement
end

-- What the page is about: a view that is as high as there is room, and its bar at the edge of the window, however wide the rule
-- lets it be. Room above and below is in the view. What is drawn behind it and in front ends where its content does.
local function around_whole(rule, o)
	--: is(rule, looks.StyleRule)
	--: is(o, Shape)
	--: returns(elements.LayoutManager)
	local s, first = sizes_of(rule, o.em, nil), o.plate and 1 or 0
	local before, after = s.before, s.after
	local arrangement = {
		measure_intrinsic_widths = function() return BAR + before + after, BAR + before + after end,
		place_children = function(children, room)
			local all, h = room.width - BAR, room.height or 0
			local w = max(s.least_w, min(s.most_w, all))
			local view, bar, x = children.get_child(first + 1), children.get_child(first + 2), o.rtl and BAR + all - w or 0
			view:measure(max(0, w - before - after), max(0, h - 2 * s.border))
			local content = view:get_content_height()
			local height = max(s.least_h, content and content + 2 * s.border or h)
			if first == 1 then
				children.get_child(1):measure(w, height)
				children.get_child(1):set_position(x, 0)
			end
			view:set_position(x + (o.rtl and after or before), s.border)
			bar:measure(BAR, h)
			bar:set_position(o.rtl and 0 or all, 0)
			for i = children.count - o.overs + 1, children.count do
				local over = children.get_child(i)
				over:measure(w, height)
				over:set_position(x, 0)
			end
			return room.width, h
		end,
	}
	--: is(arrangement, elements.LayoutManager)
	return arrangement
end

-- Drawing ------------------------------------------------------------------------------------------

local function value_of(color, ink)
	--: is(color, looks.Color)
	--: is(ink, Number)
	--: returns(Number)
	return color == looks.INK and ink or color.value
end

local function is_solid(value)
	--: is(value, Number)
	--: returns(Boolean)
	return value >= 0xff000000
end

local function stops_of(stops, ink)
	--: is(stops, List(looks.GradientStop))
	--: is(ink, Number)
	--: returns(paints.ColorStops)
	local out = {}
	--: is(out, paints.ColorStops)
	for i, one in ipairs(stops) do out[i] = { one.offset, value_of(one.color, ink) } end
	return out
end

-- base: what of the box is painted, w by h with its border.
local function draw_layer(list, layer, base, w, h, em, ink, pictures)
	--: is(list, display.DisplayList)
	--: is(layer, looks.BackgroundLayer)
	--: is(base, shapes.Shape)
	--: is(w, Number)
	--: is(h, Number)
	--: is(em, Number)
	--: is(ink, Number)
	--: is(pictures, Function({ String }, { Optional(pixel_images.PixelImage) }))
	--: returns()
	if layer.discriminator == "linear" then
		local x0, y0, x1, y1 = display.calculate_css_gradient_line(0, 0, w, h, rad(layer.angle_degrees))
		return list:shape(base, { discriminator = "linear", x0 = x0, y0 = y0, x1 = x1, y1 = y1, color_stops = stops_of(layer.stops, ink), is_repeating = layer.is_repeating })
	elseif layer.discriminator == "radial" then
		return list:shape(base, { discriminator = "radial", x = layer.center_x * w, y = layer.center_y * h, radius_x = layer.radius_x * w, radius_y = layer.radius_y * h, color_stops = stops_of(layer.stops, ink),
			is_repeating = layer.is_repeating })
	elseif layer.discriminator == "conic" then
		return list:shape(base, { discriminator = "conic", x = layer.center_x * w, y = layer.center_y * h, angle = rad(layer.angle_degrees), color_stops = stops_of(layer.stops, ink) })
	end
	local image = pictures(layer.picture_name)
	if not image then error("nobody handed over the picture " .. layer.picture_name, 0) end
	local mode, own_w, own_h = layer.fit_mode, layer.natural_size and layer.natural_size[1] or image.width, layer.natural_size and layer.natural_size[2] or image.height
	local scale = layer.image_width_rem and layer.image_width_rem * em / own_w or layer.scale or 1
	if filling.is_nine_patch(mode) then
		local cut, sides = {}, {}
		--: is(cut, List(Number)); is(sides, List(Number))
		for i, inset in ipairs(layer.slice_insets_px or {}) do
			-- The image can have fewer pixels than the picture.
			cut[i], sides[i] = floor(inset * (i % 2 == 0 and image.width / own_w or image.height / own_h) + 0.5), inset * scale
		end
		for i, side in ipairs(layer.border_widths_rem or {}) do sides[i] = side * em end
		return list:shape({ x = 0, y = 0, width = w, height = h }, { discriminator = "image", image = image, x = 0, y = 0, width = w, height = h, nine_slice_insets = cut, nine_slice_border_widths = sides, is_tiled = mode == "tiled_nine_patch" })
	end
	local x, y, width, height = filling.compute_image_rect(mode, own_w, own_h, w, h, scale)
	local paint = { discriminator = "image", image = image, x = x, y = y, width = width, height = height, is_tiled = filling.is_tiled(mode) or nil }
	--: is(paint, paints.Paint)
	if mode ~= "fit" and mode ~= "center" then return list:shape(base, paint) end
	-- Beside the picture there is nothing, but its paint goes on.
	local inside = display.new()
	inside:shape({ x = x, y = y, width = width, height = height }, paint)
	list:group(inside, { clip_shape = base })
end

-- What lies in a box so much further in.
local function inside_of(shape, by)
	--: is(shape, shapes.FilledShape)
	--: is(by, Number)
	--: returns(shapes.Shape)
	local s = shapes.inset_box(shape, by)
	return { x = s.x, y = s.y, width = s.width, height = s.height, corners = s.corners }
end

-- One shadow of a box with round corners. under: whether something solid lies over it, below whose edge it has to reach.
local function draw_shadow(list, shadow, w, h, round, border, em, ink, under)
	--: is(list, display.DisplayList)
	--: is(shadow, looks.Shadow)
	--: is(w, Number)
	--: is(h, Number)
	--: is(round, Number)
	--: is(border, Number)
	--: is(em, Number)
	--: is(ink, Number)
	--: is(under, Boolean)
	--: returns()
	local x, y, blur, spread, box = shadow.offset_x_rem * em, shadow.offset_y_rem * em, shadow.blur_radius_rem * em, (shadow.spread_rem or 0) * em, { x = 0, y = 0, width = w, height = h, corner_radius = round }
	--: is(box, shapes.Shape)
	if shadow.is_inset then
		local inner = inside_of(box, border)
		local hole = shapes.inset_box({ x = x + border, y = y + border, width = w - 2 * border, height = h - 2 * border, corner_radius = max(0, round - border) }, spread)
		hole.blur = blur
		if (hole.width or 0) <= 0 or (hole.height or 0) <= 0 then return list:shape(inner, value_of(shadow.color, ink)) end
		return list:shape({ x = inner.x, y = inner.y, width = inner.width, height = inner.height, corners = inner.corners, hole = hole }, value_of(shadow.color, ink))
	end
	local all = shapes.inset_box({ x = x, y = y, width = w, height = h, corner_radius = round, blur = blur }, -spread)
	if (all.width or 0) <= 0 or (all.height or 0) <= 0 then return end
	list:shape({ x = all.x, y = all.y, width = all.width, height = all.height, corners = all.corners, blur = blur, hole = under and shapes.inset_box(box, 1) or box },
		value_of(shadow.color, ink))
end

-- All that lies behind what is in a box. ring: whether that, too, lies behind it.
local function draw_plate(list, r, w, h, em, ink, pictures, ring)
	--: is(list, display.DisplayList)
	--: is(r, looks.StyleRule)
	--: is(w, Number)
	--: is(h, Number)
	--: is(em, Number)
	--: is(ink, Number)
	--: is(pictures, Function({ String }, { Optional(pixel_images.PixelImage) }))
	--: is(ring, Boolean)
	--: returns()
	local round, border = (r.corner_radius_rem or 0) * em, r.border_color and 1 or 0
	local fill, line, behind, shadows = r.background_color and value_of(r.background_color, ink), r.border_color and value_of(r.border_color, ink), r.background_layers or {}, r.shadows or {}
	local under = fill ~= nil and is_solid(fill) and (not line or is_solid(line))
	for _, one in ipairs(shadows) do
		if not one.is_inset then draw_shadow(list, one, w, h, round, border, em, ink, under) end
	end
	local inside = false
	for _, one in ipairs(shadows) do inside = inside or one.is_inset == true end
	if #behind == 0 and not inside then
		if fill or line then list:round_rect(0, 0, w, h, round, fill or 0, border, line or 0) end
	else
		local box = { x = 0, y = 0, width = w, height = h, corner_radius = round }
		--: is(box, shapes.Shape)
		-- Something solid over it hides where it ends.
		local base = line and is_solid(line) and inside_of(box, 0.5) or box
		if fill then list:shape(base, fill) end
		local function shade()
			for _, one in ipairs(shadows) do
				if one.is_inset then draw_shadow(list, one, w, h, round, border, em, ink, false) end
			end
		end
		-- A frame takes the place of the line, so such a shadow falls below it.
		local last = behind[#behind]
		local framed = last ~= nil and looks.is_nine_patch_layer(last)
		for i, layer in ipairs(behind) do
			if framed and i == #behind then shade() end
			draw_layer(list, layer, base, w, h, em, ink, pictures)
		end
		if not framed then shade() end
		if line then list:shape({ x = 0, y = 0, width = w, height = h, corner_radius = round, border = 1 }, line) end
	end
	if ring and r.outline_color and r.outline_color ~= looks.NONE then list:round_rect(0, 0, w, h, round, 0, 2, value_of(r.outline_color, ink)) end
end

-- The kinds that say themselves how they are drawn while the pointer is over them, as nothing in them can be pressed.
local ALONE = { link = true, button = true, field = true, item = true, check = true, box = true, one_of = true, range = true, summary = true }
--: is(ALONE, Map(String, Boolean))
-- Those that always show that the keys go there. The others only do while the keys are used, and not after a press of the pointer.
local ALWAYS = { field = true, item = true }
--: is(ALWAYS, Map(String, Boolean))
-- Those that ask while they are drawn whether the keys go there, as that changes with each key.
local QUICK = { field = true, row = true, item = true }
--: is(QUICK, Map(String, Boolean))
-- Those that can't have the focus themselves, but what is in them can.
local HOLDS = { group = true, table = true, plane = true, cell = true, dialog = true, unfold = true, choices = true }
--: is(HOLDS, Map(String, Boolean))
-- Those with other things in them, over which a ring has to lie.
local FULL = { top = true, page = true, group = true, table = true, plane = true, row = true, cell = true, dialog = true, unfold = true, choices = true, menu = true, picture = true, check = true }
--: is(FULL, Map(String, Boolean))

-- For telling arrangements apart by how many drawings lie over what they arrange.
local OVERS = { "", " 1", " 2" }
--: is(OVERS, List(String))
-- One thing, as large as what it lies over.
local SAME = {
	measure_intrinsic_widths = function() return 0, 0 end,
	place_children = function(children, room)
		local w, h, child = room.width, room.height or 0, children.get_child(1)
		child:measure(w, h)
		child:set_position(0, 0)
		return w, h
	end,
}
--: is(SAME, elements.LayoutManager)

local function has(all, word)
	--: is(all, Optional(List(String)))
	--: is(word, String)
	--: returns(Boolean)
	for _, one in ipairs(all or NO_NAMES) do
		if one == word then return true end
	end
	return false
end

local function no_pictures()
	--: returns(Optional(pixel_images.PixelImage))
	return nil
end

function M.new(o)
	--: is(o, Options)
	local person, state, rtl, pictures = o.person, o.state, o.person.is_right_to_left, o.pictures or no_pictures
	-- Lengths of looks are in heights of the person's text.
	local em = person.em_px or person.get_text_style(16).size
	local dresses, inks, styles, halos = {}, {}, {}, {}
	--: is(halos, Map(String, display.Halo))
	--: is(dresses, Map(looks.StyleSheet, Dress))
	--: is(inks, Map(String, Ink))
	--: is(styles, Map(String, { base = layouts.TextStyle, style = layouts.TextStyle }))

	-- The same one for the same values, as others tell by that whether it is another.
	local function halo_of(halo)
		--: is(halo, looks.TextHalo)
		--: returns(Optional(display.Halo))
		if halo.width_em <= 0 then return nil end
		local name = halo.color.value .. " " .. halo.width_em
		local known = halos[name] or { color = halo.color.value, width_em = halo.width_em }
		--: is(known, display.Halo)
		halos[name] = known
		return known
	end

	local function ink_of(size, color, weight, align, halo)
		--: is(halo, Optional(display.Halo))
		--: is(size, Number)
		--: is(color, looks.Color)
		--: is(weight, Number)
		--: is(align, String)
		--: returns(Ink)
		local name = size .. " " .. color.value .. " " .. weight .. " " .. align .. (halo and " " .. halo.color .. " " .. halo.width_em or "")
		local ink = inks[name] or { size = size, color = color, weight = weight, align = align, halo = halo }
		--: is(ink, Ink)
		inks[name] = ink
		return ink
	end

	local function ink_in(ink, rule)
		--: is(ink, Ink)
		--: is(rule, looks.StyleRule)
		--: returns(Ink)
		if not rule.font_size_rem and not rule.text_color and not rule.text_align and not rule.font_weight and not rule.text_halo then return ink end
		local color, halo = rule.text_color, ink.halo
		if rule.text_halo then halo = halo_of(rule.text_halo) end
		return ink_of(rule.font_size_rem or ink.size, color and color ~= looks.INK and color or ink.color, rule.font_weight or ink.weight, rule.text_align or ink.align, halo)
	end

	-- At which edge lines begin is a matter of the page and not of the language that a text is in.
	-- letters, tab, hangs: as a field has them (ui.page_description).
	local function style_of(ink, letters, tab, hangs)
		--: is(ink, Ink)
		--: is(letters, Optional(String))
		--: is(tab, Optional(Number))
		--: is(hangs, Optional(Boolean))
		--: returns(layouts.TextStyle)
		local align = ink.align == "center" and "center" or (ink.align == "end") == rtl and "left" or "right"
		local name = ink.size .. " " .. ink.weight .. " " .. align .. " " .. (tab or "") .. " " .. (letters or "") .. (hangs and " hangs" or "")
		local lettered = person.find_text_style_in_font
		local base = letters and lettered and lettered(ink.size * 16, letters) or person.get_text_style(ink.size * 16, ink.weight)
		local known = styles[name]
		if known and known.base == base then return known.style end
		local style = { fonts = base.fonts, size = base.size, align = align, direction = base.direction, language = base.language, tab = tab, should_indent_wrapped_lines = hangs }
		--: is(style, layouts.TextStyle)
		styles[name] = { base = base, style = style }
		return style
	end

	local function dress_of(sheet)
		--: is(sheet, looks.StyleSheet)
		--: returns(Dress)
		local known = dresses[sheet]
		if known then return known end
		local watched, worn = {}, {}
		--: is(watched, Map(String, Boolean))
		--: is(worn, Map(String, Map(looks.StyleRule, Worn)))
		local blends = false
		for _, rule in pairs(looks.create_style_sheet(sheet)) do
			blends = blends or rule.blend_mode ~= nil
			for _, w in ipairs(rule.conditional_styles or {}) do
				blends = blends or w.blend_mode ~= nil
				if w.ancestor_style_name then watched[w.ancestor_style_name] = watched[w.ancestor_style_name] or w.is_hovered or w.is_pressed or false end
			end
		end
		local dress = { sheet = sheet, watched = watched, worn = worn, blends = blends }
		--: is(dress, Dress)
		dresses[sheet] = dress
		return dress
	end

	-- look: the rule that lies over that of the kind.
	local function wear(dress, kind, look)
		--: is(dress, Dress)
		--: is(kind, String)
		--: is(look, Optional(looks.StyleRule))
		--: returns(Worn)
		local all_worn = dress.worn
		if not all_worn[kind] then all_worn[kind] = {} end
		local by = all_worn[kind]
		local known = by[look or NONE]
		if known then return known end
		local under, over = dress.sheet[kind] or kind == "draft" and looks.DRAFT or nil, look
		local usual = looks.create_default_focus_style(kind, under, over)
		if usual then
			local when = {}
			--: is(when, List(looks.ConditionalStyle))
			for i, w in ipairs(over and over.conditional_styles or {}) do when[i] = w end
			table.insert(when, usual.condition_index, usual.conditional_style)
			over = looks.merge_rules(over, nil)
			over.name, over.conditional_styles = look and look.name, when
		end
		local rule = looks.merge_rules(under, over)
		looks.validate_rule(kind, rule)
		local conditions, name = {}, look and look.name or under and kind
		--: is(conditions, List(Condition))
		local plain, full = looks.get_declarations(rule), FULL[kind] == true
		local plate, front, rings, boxed = paints_on(plain), plain.foreground_layers ~= nil, plain.outline_color ~= nil, boxes(plain)
		local felt = dress.watched[name or kind] == true or dress.watched[kind] == true
		for i, w in ipairs(rule.conditional_styles or {}) do
			local pointer, alone = w.is_hovered or w.is_pressed, ALONE[kind] == true
			-- A drawing isn't told of what is inside.
			local fluid = not w.ancestor_style_name and not (w.is_focused and HOLDS[kind]) and (pointer and alone or w.is_focused and not pointer) and (not w.is_focused or QUICK[kind] or alone) and not moves(w, rule)
			conditions[i] = { when = w, fluid = fluid or false }
			plate, front, rings, boxed = plate or paints_on(w), front or w.foreground_layers ~= nil, rings or w.outline_color ~= nil, boxed or boxes(w)
			if pointer and not w.ancestor_style_name then felt = true end
		end
		local always = ALWAYS[kind] == true
		local rules = { rule = rule, conditions = conditions, nows = {} }
		--: is(rules, Rules)
		-- args: the conditions that are met, the fluid ones that may be, and the color of the text there
		local function rule_at(args, status)
			--: is(args, List(Number))
			--: is(status, elements.DrawingStatus)
			--: returns(looks.StyleRule)
			local mask, may = args[1] or 0, args[2] or 0
			if may > 0 then
				for i, c in ipairs(conditions) do
					local when = c.when
					if bit(may, i) and (not when.is_hovered or status.is_hovered) and (not when.is_pressed or status.is_pressed)
						and (not when.is_focused or status.is_focused and (always or status.is_focused_by_keyboard)) then
						mask = mask + 2 ^ (i - 1)
					end
				end
			end
			return now_of(rules, mask, em).rule
		end
		-- args[4]: 1 if the ring is drawn by itself, over what is inside
		local function draw(list, w, h, args, status) draw_plate(list, rule_at(args, status), w, h, em, args[3] or 0, pictures, args[4] ~= 1) end
		--: is(draw, elements.DrawFunction)
		-- args[4]: 1 if it can have the focus itself
		local function draw_ring(list, w, h, args, status)
			local r = rule_at(args, status)
			local ring = r.outline_color or args[4] == 1 and status.is_focused and status.is_focused_by_keyboard and looks.INK or nil
			if ring and ring ~= looks.NONE then list:round_rect(0, 0, w, h, (r.corner_radius_rem or 0) * em, 0, 2, value_of(ring, args[3] or 0)) end
		end
		--: is(draw_ring, elements.DrawFunction)
		local function draw_over(list, w, h, args, status)
			local r, ink = rule_at(args, status), args[3] or 0
			local round = (r.corner_radius_rem or 0) * em
			local front = r.foreground_layers
			if front then
				local border = r.border_color and 1 or 0
				local inside, inner_w, inner_h = border == 0 and list or display.new(), max(0, w - 2 * border), max(0, h - 2 * border)
				for _, layer in ipairs(front) do
					draw_layer(inside, layer, { x = 0, y = 0, width = inner_w, height = inner_h, corner_radius = round }, inner_w, inner_h, em, ink, pictures)
				end
				if border > 0 then shifted(list, inside, border, border) end
			end
		end
		--: is(draw_over, elements.DrawFunction)
		local worn = { rules = rules, name = name, plate = plate, front = front, rings = rings, full = full or front, boxed = boxed, felt = felt,
			shows = usual == nil, draw = draw, ring = draw_ring, over = draw_over }
		--: is(worn, Worn)
		by[look or NONE] = worn
		return worn
	end

	-- Whether what w asks about the thing itself or one around it is so. pointer: whether to ask for the pointer and the
	-- focus, too.
	local function so_of(w, on, pointer)
		--: is(w, looks.ConditionalStyle)
		--: is(on, Near)
		--: is(pointer, Boolean)
		--: returns(Boolean)
		if w.is_selected_or_checked and not on.chosen or w.is_open and not on.open or w.is_disabled and not on.off or w.state_name and not has(on.states, w.state_name) then return false end
		if not pointer then return true end
		if w.is_hovered and not state:is_hovered(on.path) or w.is_pressed and not state:is_pressed(on.path) then return false end
		if not w.is_focused then return true end
		if HOLDS[on.kind] then return state:has_focus_within(on.path) end
		local active, by_key = state:is_focused(on.path)
		return active and (by_key or ALWAYS[on.kind] == true)
	end
	local function so(w, near, pointer)
		--: is(w, looks.ConditionalStyle)
		--: is(near, Near)
		--: is(pointer, Boolean)
		--: returns(Boolean)
		if w.page_width_below_rem and not state:is_narrower_than(w.page_width_below_rem * em) or w.page_width_from_rem and state:is_narrower_than(w.page_width_from_rem * em) or w.prefers_dark_colors and not person.prefers_dark_colors
			or w.prefers_reduced_motion and not person.prefers_reduced_motion or w.has_no_hover and not person.has_no_hover then return false end
		if not w.ancestor_style_name then return so_of(w, near, pointer) end
		local above, met = near.above, false
		while above and not met do
			met = (above.name == w.ancestor_style_name or above.kind == w.ancestor_style_name) and so_of(w, above, pointer)
			above = above.above
		end
		return met
	end

	-- Which conditions are met, and which fluid ones may be, as bits.
	local function met(worn, near)
		--: is(worn, Worn)
		--: is(near, Near)
		--: returns(Number, Number)
		local mask, may = 0, 0
		for i, c in ipairs(worn.rules.conditions) do
			if so(c.when, near, not c.fluid) then
				if c.fluid then may = may + 2 ^ (i - 1) else mask = mask + 2 ^ (i - 1) end
			end
		end
		return mask, may
	end

	local function rule_of(worn, mask)
		--: is(worn, Worn)
		--: is(mask, Number)
		--: returns(looks.StyleRule)
		return now_of(worn.rules, mask, em).rule
	end

	-- The arrangement of now for these names; make(): if there is none yet.
	local function known(now, names, more, bar, make, size)
		--: is(now, Now)
		--: is(names, List(String))
		--: is(more, String)
		--: is(bar, Optional(bars.ScrollBarState))
		--: is(make, Function({}, { elements.LayoutManager }))
		--: is(size, Optional(Size))
		--: returns(elements.LayoutManager)
		for _, box in ipairs(now.boxes) do
			if box.more == more and box.bar == bar and box.size == size and same_names(box.names, names) then return box.arrange end
		end
		local made = make()
		now.boxes[#now.boxes + 1] = { names = names, more = more, bar = bar, size = size, arrange = made }
		return made
	end

	-- ring: whether it can have the focus itself. full: whether something in it would hide a ring.
	local function overs(worn, ring, full)
		--: is(worn, Worn)
		--: is(ring, Boolean)
		--: is(full, Boolean)
		--: returns(Number)
		return (worn.front and 1 or 0) + ((ring or worn.rings and (full or worn.full)) and 1 or 0)
	end
	local function drawings(worn, mask, may, ink, ring, children, full)
		--: is(worn, Worn)
		--: is(mask, Number)
		--: is(may, Number)
		--: is(ink, Ink)
		--: is(ring, Boolean)
		--: is(children, List(elements.Element))
		--: is(full, Boolean)
		--: returns()
		local apart = ring or worn.rings and (full or worn.full)
		if worn.plate then
			table.insert(children, 1, { discriminator = "drawing", width = 0, height = 0, draw = worn.draw, draw_arguments = { mask, may, ink.color.value, apart and 1 or 0 } })
		end
		if apart then
			children[#children + 1] = { discriminator = "drawing", width = 0, height = 0, draw = worn.ring, draw_arguments = { mask, may, ink.color.value, ring and 1 or 0 } }
		end
		if worn.front then
			-- Over what in it is a picture of its own as well.
			children[#children + 1] = { discriminator = "group", layout_manager = SAME, is_drawn_last = true, children = {
				{ discriminator = "drawing", width = 0, height = 0, draw = worn.over, draw_arguments = { mask, may, ink.color.value } } } }
		end
	end

	-- ink: of the texts in it.
	local function box(worn, mask, may, ink, d)
		--: is(worn, Worn)
		--: is(mask, Number)
		--: is(may, Number)
		--: is(ink, Ink)
		--: is(d, Dressed)
		--: returns(elements.Element)
		local now, own, middle, ring, full = now_of(worn.rules, mask, em), d.own, d.middle == true, d.ring == true, d.full == true
		local rule = now.rule
		local above = overs(worn, ring, full)
		-- own is as wide as other rules have it, so it can be another for the same names.
		local arranged = known(now, d.names, (own and table.concat(own, " ") .. (middle and " m" or "") or middle and "m" or d.start and "s" or "") .. (OVERS[above + 1] or ""), nil, function()
			return box_of(rule, d.names, { em = em, rtl = rtl, plate = worn.plate, overs = above, middle = middle, start = d.start, own = own, mark = d.mark })
		end)
		drawings(worn, mask, may, ink, ring, d.children, full)
		return { discriminator = "group", key = d.key, control = d.is, layout_manager = arranged, children = d.children, is_merged_with_inner_control = d.one, is_hover_tracked = worn.felt, overlay = d.above,
			min_width_px = now.least or d.least or own and max(own[1] or 0, now.bare), empty_width_px = now.bare, clip_border = rule.max_height_rem and now.clip, effects = whole_of(now, d.alone, d.behind), is_drawn_last = d.last }
	end

	local function scrolls(worn, mask, may, ink, d)
		--: is(worn, Worn)
		--: is(mask, Number)
		--: is(may, Number)
		--: is(ink, Ink)
		--: is(d, Scrolled)
		--: returns(elements.Element)
		local now, own, ring = now_of(worn.rules, mask, em), d.own, d.ring == true
		local rule, bar, both = now.rule, d.bar, d.across
		-- The arrangement asks the bar and the size, so there is one for each.
		local arranged = known(now, NO_NAMES, (own and table.concat(own, " ") or "") .. (d.below and " below" or "") .. (OVERS[overs(worn, ring, false) + 1] or ""), bar, function()
			local shape = { em = em, rtl = rtl, plate = worn.plate, overs = overs(worn, ring, false), middle = false, own = own }
			--: is(shape, Shape)
			if both then return around_both(rule, shape, d, both.size) end
			return around_view(rule, bar, shape, d)
		end, both and both.size)
		local children = { d.view, d.thumb, both and both.thumb or d.below }
		--: is(children, List(elements.Element))
		drawings(worn, mask, may, ink, ring, children, false)
		children[#children + 1] = d.over
		return { discriminator = "group", key = d.key, control = d.is, layout_manager = arranged, children = children, is_merged_with_inner_control = d.one, is_hover_tracked = worn.felt, overlay = d.above,
			-- What scrolls can be as narrow as there is room, as in a page.
			min_width_px = now.least or max(own and own[1] or 0, now.bare), empty_width_px = now.bare, clip_border = now.clip, effects = whole_of(now, d.alone, nil) }
	end

	local SHARP = {}
	--: is(SHARP, List(Number))
	-- key, is: as for elements; w, h: its size in logical pixels; draw: draws it; its args: the radii of its corners across and
	-- down, as draw.shape has them, if they are round.
	--: Pictured = { key = String, is = Optional(controls.ControlProperties), w = Number, h = Number, draw = elements.DrawFunction }
	local function pictured(worn, mask, may, ink, d)
		--: is(worn, Worn)
		--: is(mask, Number)
		--: is(may, Number)
		--: is(ink, Ink)
		--: is(d, Pictured)
		--: returns(elements.Element)
		local now = now_of(worn.rules, mask, em)
		local arranged = known(now, NO_NAMES, "picture " .. d.w .. " " .. d.h, nil, function()
			return around_picture(now.rule, d.w, d.h, { em = em, rtl = rtl, plate = worn.plate, overs = overs(worn, false, false), middle = false, own = nil })
		end)
		local round, children = (now.rule.corner_radius_rem or 0) * em, { { discriminator = "drawing", width = 0, height = 0, draw = d.draw, draw_arguments = SHARP } }
		--: is(children, List(elements.Element))
		if round > 0 then
			local s = sizes_of(now.rule, em, nil)
			local left, right = max(0, round - (rtl and s.after or s.before)), max(0, round - (rtl and s.before or s.after))
			local top, bottom = max(0, round - s.top), max(0, round - s.bottom)
			children[1] = { discriminator = "drawing", width = 0, height = 0, draw = d.draw, draw_arguments = { left, top, right, top, right, bottom, left, bottom } }
		end
		drawings(worn, mask, may, ink, false, children, false)
		return { discriminator = "group", key = d.key, control = d.is, layout_manager = arranged, children = children, is_hover_tracked = worn.felt, clip_border = now.rule.max_height_rem and now.clip, effects = now.as,
			min_width_px = now.least or now.bare, empty_width_px = now.bare }
	end

	-- size: logical pixels; drawing: what is in it.
	local function square(worn, mask, may, ink, size, drawing)
		--: is(worn, Worn)
		--: is(mask, Number)
		--: is(may, Number)
		--: is(ink, Ink)
		--: is(size, Number)
		--: is(drawing, elements.Element)
		--: returns(elements.Element)
		local now = now_of(worn.rules, mask, em)
		local arranged = known(now, NO_NAMES, "square " .. size, nil, function()
			return around_square(now.rule, size, { em = em, rtl = rtl, plate = worn.plate, overs = overs(worn, false, false), middle = false, own = nil })
		end)
		local children = { drawing }
		--: is(children, List(elements.Element))
		drawings(worn, mask, may, ink, false, children, false)
		local s = sizes_of(now.rule, em, nil)
		return { discriminator = "group", layout_manager = arranged, children = children, is_hover_tracked = worn.felt, effects = now.as,
			-- It never gets narrower, wherever it stands.
			min_width_px = max(s.least_w, min(s.most_w, size)) }
	end

	-- The arrangement of what the page is about: a plate if there is one, a view, its bar, and what is in front.
	local function around_main(worn, mask)
		--: is(worn, Worn)
		--: is(mask, Number)
		--: returns(elements.LayoutManager)
		local now = now_of(worn.rules, mask, em)
		return known(now, NO_NAMES, "main", nil, function()
			return around_whole(now.rule, { em = em, rtl = rtl, plate = worn.plate, overs = overs(worn, false, false), middle = false, own = nil })
		end)
	end

	-- What the page is about, with a view and its bar as children.
	local function main(worn, mask, may, ink, key, children, arranged)
		--: is(worn, Worn)
		--: is(mask, Number)
		--: is(may, Number)
		--: is(ink, Ink)
		--: is(key, String)
		--: is(children, List(elements.Element))
		--: is(arranged, elements.LayoutManager)
		--: returns(elements.Element)
		drawings(worn, mask, may, ink, false, children, false)
		return { discriminator = "group", key = key, layout_manager = arranged, children = children, is_hover_tracked = worn.felt, effects = now_of(worn.rules, mask, em).as }
	end

	local function text_in(words, ink, key, is, letters)
		--: is(words, String)
		--: is(ink, Ink)
		--: is(key, Optional(String)); is(letters, Optional(String))
		--: is(is, Optional(controls.ControlProperties))
		--: returns(elements.Element)
		return { discriminator = "text", key = key, control = is, text = words, style = style_of(ink, letters), color = ink.color.value, text_halo = ink.halo, should_fill_width = true }
	end

	return { em = em, of = dress_of, wear = wear, met = met, rule = rule_of, box = box, scrolls = scrolls, ink = ink_of, inked = ink_in, style = style_of,
		text = text_in, picture = pictures, pictured = pictured, square = square, around_main = around_main, main = main, drawings = drawings }
end

return M
