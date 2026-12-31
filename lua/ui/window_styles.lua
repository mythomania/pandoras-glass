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
local scroll_bars = require("ui.bar")
local display_lists = require("draw.display_list")
local controls = require("ui.control")
local elements = require("ui.elements")
local object_fit = require("ui.object_fit")
local layout_styles = require("ui.lays")
local text_layouts = require("text.layout")
local style_sheets = require("ui.style_sheets")
local paints = require("draw.paint")
local pixel_images = require("draw.pixel_image")
local shapes = require("draw.shape")
local draw_with_offset = require("ui.offset_drawing")
local interaction_states = require("ui.interaction_state")
local layout_interface = require("ui.layouts.layout_interface")

local M = {}

local floor, max, min, huge, rad = math.floor, math.max, math.min, math.huge, math.rad

--: WindowStylerOptions = {
--:   user_preferences = elements.UserPreferences, interaction_state = interaction_states.InteractionState, find_picture = Optional(Function({ String }, { Optional(pixel_images.PixelImage) })),
--: }

-- What is passed on to what is inside.
--: InheritedTextStyle = { font_size_rem = Number, text_color = style_sheets.Color, font_weight = Number, text_align = String, text_halo = Optional(display_lists.Halo) }
-- What conditions ask about a thing, and about those around it. name: of the rule that it names itself. path: its name for
-- ui.interaction_state.
--: StyleContext = {
--:   element_kind = String, style_name = Optional(String), path = String, is_selected_or_checked = Boolean, is_open = Boolean, is_disabled = Boolean,
--:   state_names = Optional(List(String)), parent_context = Optional(StyleContext),
--: }

-- A condition of a rule. fluid: it is only about the pointer and the focus and changes no size, so that the drawing can
-- see to it by itself, and nothing is described anew when the pointer moves.
--: StyleCondition = { conditional_style = style_sheets.ConditionalStyle, is_resolved_when_drawn = Boolean }
-- names: of the rules of what is in it. more: what else its place depends on. bar: of what scrolls; size: of what scrolls both ways (Across).
--: CachedLayout = { child_style_names = List(String), variant_key = String, scroll_bar_state = Optional(scroll_bars.ScrollBarState), compute_content_size = Optional(ComputeContentSizeFunction), layout_manager = elements.LayoutManager }
-- A rule with the conditions that are met. boxes: its arrangements, one for each row of names. bare: how wide it is with nothing in
-- it, logical pixels; least: how narrow it can be, if it says so.
--: ResolvedStyle = {
--:   rule = style_sheets.StyleRule, cached_layouts = List(CachedLayout), group_effects = Optional(elements.GroupEffects), clip_border = elements.ClipBorder, empty_width_px = Number, min_width_px = Optional(Number),
--: }
-- nows: by the numbers of the conditions that are met, as bits.
--: ConditionalStyleRule = { rule = style_sheets.StyleRule, conditions = List(StyleCondition), resolved_styles_by_mask = Map(Number, ResolvedStyle) }
-- A rule as things of one kind wear it. plate: whether it can have anything behind it; front: or in front; boxed: whether it has any use for
-- a box; felt: whether it asks for the pointer. rings: whether it can have a ring; full: which always lies over what is inside.
-- shows: whether it says itself that the keys go there.
--: ElementStyle = {
--:   conditional_rule = ConditionalStyleRule, style_name = Optional(String), has_background = Boolean, has_foreground = Boolean, has_outline = Boolean, is_outline_above_content = Boolean, needs_box = Boolean,
--:   is_hover_tracked = Boolean, has_custom_focus_style = Boolean, draw_background = elements.DrawFunction, draw_outline = elements.DrawFunction, draw_foreground = elements.DrawFunction,
--: }
-- A look, prepared. watched: the names of rules around that something inside asks about, and whether for the pointer. blends:
-- something can blend with what is behind it.
--: PreparedStyleSheet = { style_sheet = style_sheets.StyleSheet, element_styles_by_kind = Map(String, Map(style_sheets.StyleRule, ElementStyle)), tracks_pointer_by_style_name = Map(String, Boolean), has_blend_modes = Boolean }

-- One element around children. own: widths of its own, whatever is in it; mark: what a mark takes up in it in any case. middle: what stands alone in it is in the middle of
-- its height. start: what is in it stays as high as it is where there is more room. least: how narrow it can be made, if that isn't as its rule says. ring: it can have the focus itself, though
-- its kind usually doesn't. full: something in it would hide a ring that it has. names: of the rules of the children, for arrangements that go by them; none: only the first
-- child counts.
--: BoxOptions = {
--:   key = Optional(String), control = Optional(controls.ControlProperties), child_style_names = List(String), children = List(elements.Element),
--:   is_vertically_centered = Optional(Boolean), should_keep_content_height = Optional(Boolean), is_merged_with_inner_control = Optional(Boolean), intrinsic_widths = Optional(List(Number)), reserved_width = Optional(Number),
--:   min_width_px = Optional(Number), overlay = Optional(elements.OverlayPlacement), is_focusable = Optional(Boolean), has_opaque_content = Optional(Boolean),
--:   is_drawn_last = Optional(Boolean), is_blending_isolated = Optional(Boolean), backdrop = Optional(elements.GroupBackdrop),
--: }
-- alone: what blends in it sees nothing of what is behind it, as in a page, but for `behind` if its rule has no fill.
-- view: what scrolls; its rule's room around is seen to: at the sides by this, above and below by what is in it.
-- most: how high it gets if the rule doesn't say it, logical pixels. sides: whether there is room at the sides.
-- across: it can also be scrolled from side to side; thumb: of the bar for that; size: how large all of it is in so much room.
-- below: the thumb of a bar below the view, for a view whose content scrolls sideways by itself. It always has its room, so that nothing moves
-- when a wide line comes into view.
-- high: how high it is if nobody says it. within: whether it is never wider than the room, whatever its rule says. over: what is open there, above everything else.
--: ComputeContentSizeFunction = Function({ Number, Number }, { Number, Number })
-- lies_over: the bars are drawn over what is seen instead of beside it, so that its room is always the same.
--: HorizontalScrolling = { scroll_bar_thumb = elements.Element, compute_content_size = ComputeContentSizeFunction, has_overlaid_scroll_bars = Optional(Boolean) }
--: ScrollingBoxOptions = {
--:   horizontal_scrolling = Optional(HorizontalScrolling), bottom_scroll_bar_thumb = Optional(elements.Element), key = Optional(String), control = Optional(controls.ControlProperties),
--:   scrolling_view = elements.Element, scroll_bar_state = scroll_bars.ScrollBarState, scroll_bar_thumb = elements.Element, is_merged_with_inner_control = Optional(Boolean), intrinsic_widths = Optional(List(Number)),
--:   max_height = Optional(Number), default_height = Optional(Number), popup_element = Optional(elements.Element), has_side_padding = Boolean, is_limited_to_available_width = Optional(Boolean),
--:   overlay = Optional(elements.OverlayPlacement), is_focusable = Optional(Boolean), is_blending_isolated = Optional(Boolean),
--: }

--: WindowStyler = {
--:   em_px = Number, find_picture = Function({ String }, { Optional(pixel_images.PixelImage) }), prepare_style_sheet = Function({ style_sheets.StyleSheet }, { PreparedStyleSheet }),
--:   get_element_style = Function({ PreparedStyleSheet, String, Optional(style_sheets.StyleRule) }, { ElementStyle }), evaluate_conditions = Function({ ElementStyle, StyleContext }, { Number, Number }),
--:   get_resolved_rule = Function({ ElementStyle, Number }, { style_sheets.StyleRule }), create_box = Function({ ElementStyle, Number, Number, InheritedTextStyle, BoxOptions }, { elements.Element }),
--:   create_scrolling_box = Function({ ElementStyle, Number, Number, InheritedTextStyle, ScrollingBoxOptions }, { elements.Element }),
--:   create_picture_box = Function({ ElementStyle, Number, Number, InheritedTextStyle, PictureBoxOptions }, { elements.Element }),
--:   create_square_box = Function({ ElementStyle, Number, Number, InheritedTextStyle, Number, elements.Element }, { elements.Element }),
--:   get_main_area_layout = Function({ ElementStyle, Number }, { elements.LayoutManager }),
--:   create_main_area = Function({ ElementStyle, Number, Number, InheritedTextStyle, String, List(elements.Element), elements.LayoutManager }, { elements.Element }),
--:   get_inherited_text_style = Function({ Number, style_sheets.Color, Number, String, Optional(display_lists.Halo) }, { InheritedTextStyle }), derive_text_style = Function({ InheritedTextStyle, style_sheets.StyleRule }, { InheritedTextStyle }),
--:   get_layout_text_style = Function({ InheritedTextStyle, Optional(String), Optional(Number), Optional(Boolean) }, { text_layouts.TextStyle }),
--:   create_text_element = Function({ String, InheritedTextStyle, Optional(String), Optional(controls.ControlProperties), Optional(String) }, { elements.Element }),
--: }
-- How wide the scroll bar of a window is.
M.SCROLL_BAR_WIDTH_PX = 14
local SCROLL_BAR_WIDTH_PX = M.SCROLL_BAR_WIDTH_PX

local NONE = {}
--: is(NONE, style_sheets.StyleRule)
local NO_STYLE_NAMES = {}
--: is(NO_STYLE_NAMES, List(String))
M.NO_STYLE_NAMES = NO_STYLE_NAMES

local function is_bit_set(mask, bit_index)
	--: is(mask, Number)
	--: is(bit_index, Number)
	--: returns(Boolean)
	return floor(mask / 2 ^ (bit_index - 1)) % 2 == 1
end

local function same_names(names, other_names)
	--: is(names, List(String))
	--: is(other_names, List(String))
	--: returns(Boolean)
	if #names ~= #other_names then return false end
	for i, name in ipairs(names) do
		if other_names[i] ~= name then return false end
	end
	return true
end

-- A color, seen through: how much of it is left, 0 to 1.
function M.apply_opacity(color, opacity)
	--: is(color, Number)
	--: is(opacity, Number)
	--: returns(Number)
	return floor(255 * opacity + 0.5) * 2 ^ 24 + color % 2 ^ 24
end

-- Whether it is drawn as one picture.
local function needs_group_effects(declarations)
	--: is(declarations, style_sheets.ConditionalStyle)
	--: returns(Boolean)
	return (declarations.opacity or declarations.rotation_degrees or declarations.scale or declarations.blend_mode or declarations.clip_shape or declarations.foreground_layers) ~= nil
end

-- Whether something other than what is painted behind or in front of it can change.
local function affects_more_than_background(declarations, rule)
	--: is(declarations, style_sheets.ConditionalStyle)
	--: is(rule, style_sheets.StyleRule)
	--: returns(Boolean)
	return (declarations.layout or declarations.padding_inline_rem or declarations.padding_block_rem or declarations.padding_inline_start_rem or declarations.padding_inline_end_rem or declarations.padding_top_rem or declarations.padding_bottom_rem or declarations.min_width_rem or declarations.max_width_rem or declarations.min_height_rem or declarations.max_height_rem or declarations.font_size_rem
		or declarations.font_weight or declarations.text_color or declarations.text_halo or declarations.text_align) ~= nil or needs_group_effects(declarations)
		-- A border takes up room, but another color of it doesn't.
		or declarations.border_color ~= nil and rule.border_color == nil
end

local function affects_background(declarations)
	--: is(declarations, style_sheets.ConditionalStyle)
	--: returns(Boolean)
	return (declarations.background_color or declarations.border_color or declarations.outline_color or declarations.background_layers or declarations.shadows) ~= nil
end

local function affects_box(declarations)
	--: is(declarations, style_sheets.ConditionalStyle)
	--: returns(Boolean)
	return affects_background(declarations) or needs_group_effects(declarations) or (declarations.layout or declarations.padding_inline_rem or declarations.padding_block_rem or declarations.padding_inline_start_rem or declarations.padding_inline_end_rem or declarations.padding_top_rem or declarations.padding_bottom_rem or declarations.min_width_rem or declarations.max_width_rem
		or declarations.min_height_rem or declarations.max_height_rem) ~= nil
end

local function scale_clip_shape_to_px(clip_shape, em_px)
	--: is(clip_shape, style_sheets.ClipShape)
	--: is(em_px, Number)
	--: returns(style_sheets.ClipShape)
	if clip_shape.discriminator == "round" then return { discriminator = "round", corner_radius_rem = clip_shape.corner_radius_rem * em_px } else return clip_shape end
end

local function create_group_effects(rule, em_px)
	--: is(rule, style_sheets.StyleRule)
	--: is(em_px, Number)
	--: returns(Optional(elements.GroupEffects))
	if not needs_group_effects(style_sheets.get_declarations(rule)) then return nil end
	local turned = rule.rotation_degrees
	return { opacity = rule.opacity, rotation_radians = turned and rad(turned), scale = rule.scale, blend_mode = rule.blend_mode, clip_shape = rule.clip_shape and scale_clip_shape_to_px(rule.clip_shape, em_px) }
end

local function resolve_rule(conditional_rule, mask, em_px)
	--: is(conditional_rule, ConditionalStyleRule)
	--: is(mask, Number)
	--: is(em_px, Number)
	--: returns(ResolvedStyle)
	local known = conditional_rule.resolved_styles_by_mask[mask]
	if known then return known end
	local rule = style_sheets.resolve_conditions(conditional_rule.rule, function(i) return is_bit_set(mask, i) end)
	local bare = ((rule.padding_inline_start_rem or rule.padding_inline_rem or 0) + (rule.padding_inline_end_rem or rule.padding_inline_rem or 0)) * em_px + (rule.border_color and 2 or 0)
	local border = rule.border_color and 1 or 0
	local clip = { border_width_px = border, corner_radius_px = max(0, (rule.corner_radius_rem or 0) * em_px - border) }
	--: is(clip, elements.ClipBorder)
	local now = { rule = rule, cached_layouts = {}, group_effects = create_group_effects(rule, em_px), clip_border = clip, empty_width_px = bare, min_width_px = rule.min_width_rem and max(rule.min_width_rem * em_px, bare) }
	--: is(now, ResolvedStyle)
	conditional_rule.resolved_styles_by_mask[mask] = now
	return now
end

local ISOLATED_EFFECTS = { opacity = 1 }
--: is(ISOLATED_EFFECTS, elements.GroupEffects)
local function get_group_effects(resolved_style, is_blending_isolated, backdrop)
	--: is(resolved_style, ResolvedStyle)
	--: is(is_blending_isolated, Optional(Boolean))
	--: is(backdrop, Optional(elements.GroupBackdrop))
	--: returns(Optional(elements.GroupEffects))
	if resolved_style.group_effects then return resolved_style.group_effects end
	if is_blending_isolated and backdrop and not resolved_style.rule.background_color then return { opacity = 1, backdrop = backdrop } end
	return is_blending_isolated and ISOLATED_EFFECTS or nil
end

-- Sizes -------------------------------------------------------------------------------------------

-- What a rule says about the size of a box, in logical pixels.
--: BoxMetrics = {
--:   border_width = Number, start_inset = Number, end_inset = Number, top_inset = Number, bottom_inset = Number, min_width = Number, max_width = Number, min_height = Number,
--:   max_height = Number,
--: }
local function compute_box_metrics(rule, em_px, intrinsic_widths)
	--: is(rule, style_sheets.StyleRule)
	--: is(em_px, Number)
	--: is(intrinsic_widths, Optional(List(Number)))
	--: returns(BoxMetrics)
	local border = rule.border_color and 1 or 0
	return { border_width = border, start_inset = (rule.padding_inline_start_rem or rule.padding_inline_rem or 0) * em_px + border, end_inset = (rule.padding_inline_end_rem or rule.padding_inline_rem or 0) * em_px + border,
		top_inset = (rule.padding_top_rem or rule.padding_block_rem or 0) * em_px + border, bottom_inset = (rule.padding_bottom_rem or rule.padding_block_rem or 0) * em_px + border,
		min_width = rule.min_width_rem and rule.min_width_rem * em_px or intrinsic_widths and intrinsic_widths[1] or 0, max_width = rule.max_width_rem and rule.max_width_rem * em_px or huge,
		min_height = (rule.min_height_rem or 0) * em_px, max_height = rule.max_height_rem and rule.max_height_rem * em_px or huge }
end

-- plate: whether the first child is drawn behind the others. overs: how many of the last ones are drawn over them.
--: BoxStructure = {
--:   em_px = Number, is_right_to_left = Boolean, has_background = Boolean, overlay_count = Number, is_vertically_centered = Boolean, should_keep_content_height = Optional(Boolean),
--:   intrinsic_widths = Optional(List(Number)), reserved_width = Optional(Number),
--: }

-- The drawings before and after the others.
local function place_decorations(children, width, height, box_structure)
	--: is(children, elements.LayoutChildren)
	--: is(width, Number)
	--: is(height, Number)
	--: is(box_structure, BoxStructure)
	--: returns()
	if box_structure.has_background then
		local plate = children.get_child(1)
		plate:measure(width, height)
		plate:set_position(0, 0)
	end
	for i = children.count - box_structure.overlay_count + 1, children.count do
		local over = children.get_child(i)
		over:measure(width, height)
		over:set_position(0, 0)
	end
end

-- The arrangement of a thing with room, border and drawings.
local function create_box_layout(rule, child_style_names, box_structure)
	--: is(rule, style_sheets.StyleRule)
	--: is(child_style_names, List(String))
	--: is(box_structure, BoxStructure)
	--: returns(elements.LayoutManager)
	local em, rtl, first, own, others = box_structure.em_px, box_structure.is_right_to_left, box_structure.has_background and 1 or 0, box_structure.intrinsic_widths, (box_structure.has_background and 1 or 0) + box_structure.overlay_count
	local s = compute_box_metrics(rule, em, own)
	local before, after, top, bottom, least_w, most_w, least_h, most_h = s.start_inset, s.end_inset, s.top_inset, s.bottom_inset, s.min_width, s.max_width, s.min_height, s.max_height
	local left = rtl and after or before
	-- What stands alone in it needs none.
	local lay = rule.layout and #child_style_names > 0 and layout_styles.get_layout(rule.layout) or #child_style_names > 0 and layout_styles.DEFAULT_LAYOUT or nil

	local function kids_of(children, w)
		--: is(children, elements.LayoutChildren)
		--: is(w, Number)
		--: returns(layout_interface.LayoutChildren)
		local owns = {}
		--: is(owns, List(Number))
		local kids = { count = children.count - others, style_names = child_style_names,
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
		--: is(kids, layout_interface.LayoutChildren)
		return kids
	end

	local room = before + after
	local limits = { min_width = rule.min_width_rem and (least_w - room) / em, max_width = rule.max_width_rem and (most_w - room) / em }
	--: is(limits, layout_interface.ContainerWidthLimits)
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
			local w = max(least_w, min(most_w, room.width), before + after + (box_structure.reserved_width or 0))
			local inside, height = max(0, w - before - after), max(least_h, min(most_h, room.height or 0))
			local inner, h = max(0, height - top - bottom), 0
			if lay then
				h = lay.place_children({ width = inside / em, height = not box_structure.should_keep_content_height and inner > 0 and inner / em or nil }, kids_of(children, inside)) * em
			elseif children.count > others then
				local child = children.get_child(first + 1)
				local got, ch = child:measure(inside, not box_structure.is_vertically_centered and room.height and inner or nil)
				child:set_position(rtl and left + inside - got or left, top + (box_structure.is_vertically_centered and max(0, inner - ch) / 2 or 0))
				h = ch
			end
			height = max(least_h, min(most_h, max(height, h + top + bottom)), top + bottom)
			place_decorations(children, w, height, box_structure)
			return w, height
		end,
	}
	--: is(arrangement, elements.LayoutManager)
	return arrangement
end

-- A view as high as what is in it, up to a limit; beyond that with a scroll bar, which takes up room then, as in browsers on
-- a desktop. children: the plate if there is one, the view, the bar, what is in front.
local function create_scrolling_box_layout(rule, scroll_bar_state, box_structure, options)
	--: is(rule, style_sheets.StyleRule)
	--: is(scroll_bar_state, scroll_bars.ScrollBarState)
	--: is(box_structure, BoxStructure)
	--: is(options, ScrollingBoxOptions)
	--: returns(elements.LayoutManager)
	local first, own, sides, natural = box_structure.has_background and 1 or 0, box_structure.intrinsic_widths, options.has_side_padding, options.default_height
	local s = compute_box_metrics(rule, box_structure.em_px, own)
	local border, most_h = s.border_width, rule.max_height_rem and s.max_height or options.max_height or huge
	local before, after = sides and s.start_inset or border, sides and s.end_inset or border
	local arrangement = {
		measure_intrinsic_widths = function(children)
			local a, b = 0, 0
			if own then a, b = own[1] or 0, own[2] or 0 else
				a, b = children.get_child(first + 1):measure_intrinsic_widths()
				a, b = a + before + after, b + before + after
			end
			a = max(s.min_width, min(s.max_width, a))
			return a, max(a, min(s.max_width, b))
		end,
		place_children = function(children, room)
			local w, view, thumb = max(s.min_width, min(s.max_width, room.width), before + after), children.get_child(first + 1), children.get_child(first + 2)
			if options.is_limited_to_available_width then w = min(w, room.width) end
			local wanted = natural or room.height
			local height = wanted and max(s.min_height, min(most_h, wanted)) or max(s.min_height, most_h)
			local inside, below = max(0, w - before - after), options.bottom_scroll_bar_thumb and SCROLL_BAR_WIDTH_PX or 0
			local inner = max(0, height - 2 * border - below)
			local limit, h = inner < huge and inner or nil, 0 --: is(limit, Optional(Number))
			local function tries(with_bar)
				--: is(with_bar, Boolean)
				--: returns(Boolean)
				local _, high_ = view:measure(with_bar and inside - SCROLL_BAR_WIDTH_PX or inside, limit)
				h = high_
				return scroll_bar_state.visible_end - scroll_bar_state.visible_start < 1 and inside > SCROLL_BAR_WIDTH_PX
			end
			-- First as it was the last time: in another width a text has another height, and a view at its end would be scrolled to the end of that.
			local before_ = scroll_bar_state.visible_end - scroll_bar_state.visible_start < 1 and inside > SCROLL_BAR_WIDTH_PX
			local scrolls = tries(before_)
			if scrolls ~= before_ then
				local still = tries(scrolls)
				if still and not scrolls then
					tries(true)
					scrolls = true
				end
			end
			if not wanted then height = max(s.min_height, h + 2 * border + below) end
			view:set_position(box_structure.is_right_to_left and after + (scrolls and SCROLL_BAR_WIDTH_PX or 0) or before, border)
			if scrolls then
				thumb:measure(SCROLL_BAR_WIDTH_PX, height - 2 * border - below)
				thumb:set_position(box_structure.is_right_to_left and border or w - border - SCROLL_BAR_WIDTH_PX, border)
			else thumb:set_position(0, -huge) end
			if options.bottom_scroll_bar_thumb then
				local across, seen = children.get_child(first + 3), scrolls and inside - SCROLL_BAR_WIDTH_PX or inside
				across:measure(seen, SCROLL_BAR_WIDTH_PX)
				across:set_position(box_structure.is_right_to_left and w - before - seen or before, height - border - SCROLL_BAR_WIDTH_PX)
			end
			place_decorations(children, w, height, box_structure)
			return w, height
		end,
	}
	--: is(arrangement, elements.LayoutManager)
	return arrangement
end

-- The same around what is scrolled both ways: the plate if there is one, the view, both bars, what is in front.
local function create_two_way_scrolling_box_layout(rule, box_structure, options, compute_content_size)
	--: is(rule, style_sheets.StyleRule)
	--: is(box_structure, BoxStructure)
	--: is(options, ScrollingBoxOptions)
	--: is(compute_content_size, Function({ Number, Number }, { Number, Number }))
	--: returns(elements.LayoutManager)
	local first, own, natural, s = box_structure.has_background and 1 or 0, box_structure.intrinsic_widths, options.default_height, compute_box_metrics(rule, box_structure.em_px, box_structure.intrinsic_widths)
	local border, lies_over = s.border_width, options.horizontal_scrolling ~= nil and options.horizontal_scrolling.has_overlaid_scroll_bars == true
	local arrangement = {
		measure_intrinsic_widths = function()
			-- What a plane would like to have is said without its border there.
			local a = max(s.min_width, min(s.max_width, own and own[1] or 0))
			return a, max(a, min(s.max_width, (own and own[2] or 0) + 2 * border))
		end,
		place_children = function(children, room)
			local w, view, down, across = max(s.min_width, min(s.max_width, room.width), 2 * border), children.get_child(first + 1), children.get_child(first + 2), children.get_child(first + 3)
			local height = max(s.min_height, min(s.max_height, natural or room.height or 0), 2 * border)
			local inside, inner = w - 2 * border, height - 2 * border
			-- A bar takes up room, so that the other one can be needed, too.
			local beside, below = 0, 0
			if lies_over then
				local width, tall = compute_content_size(inside, inner)
				beside, below = tall > inner + 0.5 and inside > SCROLL_BAR_WIDTH_PX and SCROLL_BAR_WIDTH_PX or 0, width > inside + 0.5 and inner > SCROLL_BAR_WIDTH_PX and SCROLL_BAR_WIDTH_PX or 0
			else for _ = 1, 2 do
				local _, tall = compute_content_size(max(0, inside - beside), max(0, inner - below))
				if tall > inner - below + 0.01 and inside > SCROLL_BAR_WIDTH_PX then beside = SCROLL_BAR_WIDTH_PX end
				local width = compute_content_size(max(0, inside - beside), max(0, inner - below))
				if width > inside - beside + 0.01 and inner > SCROLL_BAR_WIDTH_PX then below = SCROLL_BAR_WIDTH_PX end
			end end
			if lies_over then
				view:measure(inside, inner)
				view:set_position(border, border)
			else
				view:measure(inside - beside, inner - below)
				view:set_position(border + (box_structure.is_right_to_left and beside or 0), border)
			end
			if beside > 0 then
				down:measure(SCROLL_BAR_WIDTH_PX, inner - below)
				down:set_position(box_structure.is_right_to_left and border or w - border - SCROLL_BAR_WIDTH_PX, border)
			else down:set_position(0, -huge) end
			if below > 0 then
				across:measure(inside - beside, SCROLL_BAR_WIDTH_PX)
				across:set_position(border + (box_structure.is_right_to_left and beside or 0), height - border - SCROLL_BAR_WIDTH_PX)
			else across:set_position(0, -huge) end
			place_decorations(children, w, height, box_structure)
			return w, height
		end,
	}
	--: is(arrangement, elements.LayoutManager)
	return arrangement
end

-- What a picture is as large as when its width and height each have to be within limits: its shape is kept as long as they
-- allow it (CSS 2.2, 10.4).
local function constrain_picture_size(w, h, least_w, most_w, least_h, most_h)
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
local function create_picture_layout(rule, w, h, box_structure)
	--: is(rule, style_sheets.StyleRule)
	--: is(w, Number)
	--: is(h, Number)
	--: is(box_structure, BoxStructure)
	--: returns(elements.LayoutManager)
	local s, first = compute_box_metrics(rule, box_structure.em_px, nil), box_structure.has_background and 1 or 0
	local across, down = s.start_inset + s.end_inset, s.top_inset + s.bottom_inset
	local function fit(room)
		--: is(room, Number)
		--: returns(Number, Number)
		return constrain_picture_size(w, h, max(0, s.min_width - across), max(0, min(s.max_width, room) - across), max(0, s.min_height - down), max(0, s.max_height - down))
	end
	local arrangement = {
		measure_intrinsic_widths = function()
			local width = fit(huge)
			return max(s.min_width, across), width + across
		end,
		place_children = function(children, room)
			local width, height = fit(room.width)
			local picture = children.get_child(first + 1)
			picture:measure(width, height)
			picture:set_position(box_structure.is_right_to_left and s.end_inset or s.start_inset, s.top_inset)
			place_decorations(children, width + across, height + down, box_structure)
			return width + across, height + down
		end,
	}
	--: is(arrangement, elements.LayoutManager)
	return arrangement
end

-- A box that is as wide as it is high, whatever is in it, unless its rule says something else.
local function create_square_layout(rule, size, box_structure)
	--: is(rule, style_sheets.StyleRule)
	--: is(size, Number)
	--: is(box_structure, BoxStructure)
	--: returns(elements.LayoutManager)
	local s, first = compute_box_metrics(rule, box_structure.em_px, nil), box_structure.has_background and 1 or 0
	local w, h = max(s.min_width, min(s.max_width, size)), max(s.min_height, min(s.max_height, size))
	local arrangement = {
		measure_intrinsic_widths = function() return w, w end,
		place_children = function(children)
			local mark = children.get_child(first + 1)
			mark:measure(max(0, w - 2 * s.border_width), max(0, h - 2 * s.border_width))
			mark:set_position(s.border_width, s.border_width)
			place_decorations(children, w, h, box_structure)
			return w, h
		end,
	}
	--: is(arrangement, elements.LayoutManager)
	return arrangement
end

-- What the page is about: a view that is as high as there is room, and its bar at the edge of the window, however wide the rule
-- lets it be. Room above and below is in the view. What is drawn behind it and in front ends where its content does.
local function create_main_area_layout(rule, box_structure)
	--: is(rule, style_sheets.StyleRule)
	--: is(box_structure, BoxStructure)
	--: returns(elements.LayoutManager)
	local s, first = compute_box_metrics(rule, box_structure.em_px, nil), box_structure.has_background and 1 or 0
	local before, after = s.start_inset, s.end_inset
	local arrangement = {
		measure_intrinsic_widths = function() return SCROLL_BAR_WIDTH_PX + before + after, SCROLL_BAR_WIDTH_PX + before + after end,
		place_children = function(children, room)
			local all, h = room.width - SCROLL_BAR_WIDTH_PX, room.height or 0
			local w = max(s.min_width, min(s.max_width, all))
			local view, bar, x = children.get_child(first + 1), children.get_child(first + 2), box_structure.is_right_to_left and SCROLL_BAR_WIDTH_PX + all - w or 0
			view:measure(max(0, w - before - after), max(0, h - 2 * s.border_width))
			local content = view:get_content_height()
			local height = max(s.min_height, content and content + 2 * s.border_width or h)
			if first == 1 then
				children.get_child(1):measure(w, height)
				children.get_child(1):set_position(x, 0)
			end
			view:set_position(x + (box_structure.is_right_to_left and after or before), s.border_width)
			bar:measure(SCROLL_BAR_WIDTH_PX, h)
			bar:set_position(box_structure.is_right_to_left and 0 or all, 0)
			for i = children.count - box_structure.overlay_count + 1, children.count do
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

local function resolve_color(color, text_color)
	--: is(color, style_sheets.Color)
	--: is(text_color, Number)
	--: returns(Number)
	return color == style_sheets.INK and text_color or color.value
end

local function is_opaque(color)
	--: is(color, Number)
	--: returns(Boolean)
	return color >= 0xff000000
end

local function create_color_stops(gradient_stops, text_color)
	--: is(gradient_stops, List(style_sheets.GradientStop))
	--: is(text_color, Number)
	--: returns(paints.ColorStops)
	local out = {}
	--: is(out, paints.ColorStops)
	for i, one in ipairs(gradient_stops) do out[i] = { one.offset, resolve_color(one.color, text_color) } end
	return out
end

-- base: what of the box is painted, w by h with its border.
local function draw_layer(list, layer, painted_shape, box_width, box_height, em_px, text_color, find_picture)
	--: is(list, display_lists.DisplayList)
	--: is(layer, style_sheets.BackgroundLayer)
	--: is(painted_shape, shapes.Shape)
	--: is(box_width, Number)
	--: is(box_height, Number)
	--: is(em_px, Number)
	--: is(text_color, Number)
	--: is(find_picture, Function({ String }, { Optional(pixel_images.PixelImage) }))
	--: returns()
	if layer.discriminator == "linear" then
		local x0, y0, x1, y1 = display_lists.calculate_css_gradient_line(0, 0, box_width, box_height, rad(layer.angle_degrees))
		return list:shape(painted_shape, { discriminator = "linear", x0 = x0, y0 = y0, x1 = x1, y1 = y1, color_stops = create_color_stops(layer.stops, text_color), is_repeating = layer.is_repeating })
	elseif layer.discriminator == "radial" then
		return list:shape(painted_shape, { discriminator = "radial", x = layer.center_x * box_width, y = layer.center_y * box_height, radius_x = layer.radius_x * box_width, radius_y = layer.radius_y * box_height, color_stops = create_color_stops(layer.stops, text_color),
			is_repeating = layer.is_repeating })
	elseif layer.discriminator == "conic" then
		return list:shape(painted_shape, { discriminator = "conic", x = layer.center_x * box_width, y = layer.center_y * box_height, angle = rad(layer.angle_degrees), color_stops = create_color_stops(layer.stops, text_color) })
	end
	local image = find_picture(layer.picture_name)
	if not image then error("nobody handed over the picture " .. layer.picture_name, 0) end
	local mode, own_w, own_h = layer.fit_mode, layer.natural_size and layer.natural_size[1] or image.width, layer.natural_size and layer.natural_size[2] or image.height
	local scale = layer.image_width_rem and layer.image_width_rem * em_px / own_w or layer.scale or 1
	if object_fit.is_nine_patch(mode) then
		local cut, sides = {}, {}
		--: is(cut, List(Number)); is(sides, List(Number))
		for i, inset in ipairs(layer.slice_insets_px or {}) do
			-- The image can have fewer pixels than the picture.
			cut[i], sides[i] = floor(inset * (i % 2 == 0 and image.width / own_w or image.height / own_h) + 0.5), inset * scale
		end
		for i, side in ipairs(layer.border_widths_rem or {}) do sides[i] = side * em_px end
		return list:shape({ x = 0, y = 0, width = box_width, height = box_height }, { discriminator = "image", image = image, x = 0, y = 0, width = box_width, height = box_height, nine_slice_insets = cut, nine_slice_border_widths = sides, is_tiled = mode == "tiled_nine_patch" })
	end
	local x, y, width, height = object_fit.compute_image_rect(mode, own_w, own_h, box_width, box_height, scale)
	local paint = { discriminator = "image", image = image, x = x, y = y, width = width, height = height, is_tiled = object_fit.is_tiled(mode) or nil }
	--: is(paint, paints.Paint)
	if mode ~= "fit" and mode ~= "center" then return list:shape(painted_shape, paint) end
	-- Beside the picture there is nothing, but its paint goes on.
	local inside = display_lists.new()
	inside:shape({ x = x, y = y, width = width, height = height }, paint)
	list:group(inside, { clip_shape = painted_shape })
end

-- What lies in a box so much further in.
local function inset_shape(shape, distance)
	--: is(shape, shapes.FilledShape)
	--: is(distance, Number)
	--: returns(shapes.Shape)
	local s = shapes.inset_box(shape, distance)
	return { x = s.x, y = s.y, width = s.width, height = s.height, corners = s.corners }
end

-- One shadow of a box with round corners. under: whether something solid lies over it, below whose edge it has to reach.
local function draw_shadow(list, shadow, width, height, corner_radius, border_width, em_px, text_color, is_below_opaque_box)
	--: is(list, display_lists.DisplayList)
	--: is(shadow, style_sheets.Shadow)
	--: is(width, Number)
	--: is(height, Number)
	--: is(corner_radius, Number)
	--: is(border_width, Number)
	--: is(em_px, Number)
	--: is(text_color, Number)
	--: is(is_below_opaque_box, Boolean)
	--: returns()
	local x, y, blur, spread, box = shadow.offset_x_rem * em_px, shadow.offset_y_rem * em_px, shadow.blur_radius_rem * em_px, (shadow.spread_rem or 0) * em_px, { x = 0, y = 0, width = width, height = height, corner_radius = corner_radius }
	--: is(box, shapes.Shape)
	if shadow.is_inset then
		local inner = inset_shape(box, border_width)
		local hole = shapes.inset_box({ x = x + border_width, y = y + border_width, width = width - 2 * border_width, height = height - 2 * border_width, corner_radius = max(0, corner_radius - border_width) }, spread)
		hole.blur = blur
		if (hole.width or 0) <= 0 or (hole.height or 0) <= 0 then return list:shape(inner, resolve_color(shadow.color, text_color)) end
		return list:shape({ x = inner.x, y = inner.y, width = inner.width, height = inner.height, corners = inner.corners, hole = hole }, resolve_color(shadow.color, text_color))
	end
	local all = shapes.inset_box({ x = x, y = y, width = width, height = height, corner_radius = corner_radius, blur = blur }, -spread)
	if (all.width or 0) <= 0 or (all.height or 0) <= 0 then return end
	list:shape({ x = all.x, y = all.y, width = all.width, height = all.height, corners = all.corners, blur = blur, hole = is_below_opaque_box and shapes.inset_box(box, 1) or box },
		resolve_color(shadow.color, text_color))
end

-- All that lies behind what is in a box. ring: whether that, too, lies behind it.
local function draw_background(list, rule, width, height, em_px, text_color, find_picture, should_draw_outline)
	--: is(list, display_lists.DisplayList)
	--: is(rule, style_sheets.StyleRule)
	--: is(width, Number)
	--: is(height, Number)
	--: is(em_px, Number)
	--: is(text_color, Number)
	--: is(find_picture, Function({ String }, { Optional(pixel_images.PixelImage) }))
	--: is(should_draw_outline, Boolean)
	--: returns()
	local round, border = (rule.corner_radius_rem or 0) * em_px, rule.border_color and 1 or 0
	local fill, line, behind, shadows = rule.background_color and resolve_color(rule.background_color, text_color), rule.border_color and resolve_color(rule.border_color, text_color), rule.background_layers or {}, rule.shadows or {}
	local under = fill ~= nil and is_opaque(fill) and (not line or is_opaque(line))
	for _, one in ipairs(shadows) do
		if not one.is_inset then draw_shadow(list, one, width, height, round, border, em_px, text_color, under) end
	end
	local inside = false
	for _, one in ipairs(shadows) do inside = inside or one.is_inset == true end
	if #behind == 0 and not inside then
		if fill or line then list:round_rect(0, 0, width, height, round, fill or 0, border, line or 0) end
	else
		local box = { x = 0, y = 0, width = width, height = height, corner_radius = round }
		--: is(box, shapes.Shape)
		-- Something solid over it hides where it ends.
		local base = line and is_opaque(line) and inset_shape(box, 0.5) or box
		if fill then list:shape(base, fill) end
		local function shade()
			for _, one in ipairs(shadows) do
				if one.is_inset then draw_shadow(list, one, width, height, round, border, em_px, text_color, false) end
			end
		end
		-- A frame takes the place of the line, so such a shadow falls below it.
		local last = behind[#behind]
		local framed = last ~= nil and style_sheets.is_nine_patch_layer(last)
		for i, layer in ipairs(behind) do
			if framed and i == #behind then shade() end
			draw_layer(list, layer, base, width, height, em_px, text_color, find_picture)
		end
		if not framed then shade() end
		if line then list:shape({ x = 0, y = 0, width = width, height = height, corner_radius = round, border = 1 }, line) end
	end
	if should_draw_outline and rule.outline_color and rule.outline_color ~= style_sheets.NONE then list:round_rect(0, 0, width, height, round, 0, 2, resolve_color(rule.outline_color, text_color)) end
end

-- The kinds that say themselves how they are drawn while the pointer is over them, as nothing in them can be pressed.
local HOVER_DRAWN_KINDS = { link = true, button = true, field = true, item = true, check = true, box = true, one_of = true, range = true, summary = true }
--: is(HOVER_DRAWN_KINDS, Map(String, Boolean))
-- Those that always show that the keys go there. The others only do while the keys are used, and not after a press of the pointer.
local ALWAYS_SHOWS_FOCUS = { field = true, item = true }
--: is(ALWAYS_SHOWS_FOCUS, Map(String, Boolean))
-- Those that ask while they are drawn whether the keys go there, as that changes with each key.
local FOCUS_DRAWN_KINDS = { field = true, row = true, item = true }
--: is(FOCUS_DRAWN_KINDS, Map(String, Boolean))
-- Those that can't have the focus themselves, but what is in them can.
local CONTAINER_KINDS = { group = true, table = true, plane = true, cell = true, dialog = true, unfold = true, choices = true }
--: is(CONTAINER_KINDS, Map(String, Boolean))
-- Those with other things in them, over which a ring has to lie.
local OUTLINE_ABOVE_CONTENT_KINDS = { top = true, page = true, group = true, table = true, plane = true, row = true, cell = true, dialog = true, unfold = true, choices = true, menu = true, picture = true, check = true }
--: is(OUTLINE_ABOVE_CONTENT_KINDS, Map(String, Boolean))

-- For telling arrangements apart by how many drawings lie over what they arrange.
local OVERLAY_COUNT_SUFFIXES = { "", " 1", " 2" }
--: is(OVERLAY_COUNT_SUFFIXES, List(String))
-- One thing, as large as what it lies over.
local FILL_LAYOUT = {
	measure_intrinsic_widths = function() return 0, 0 end,
	place_children = function(children, room)
		local w, h, child = room.width, room.height or 0, children.get_child(1)
		child:measure(w, h)
		child:set_position(0, 0)
		return w, h
	end,
}
--: is(FILL_LAYOUT, elements.LayoutManager)

local function contains(names, name)
	--: is(names, Optional(List(String)))
	--: is(name, String)
	--: returns(Boolean)
	for _, one in ipairs(names or NO_STYLE_NAMES) do
		if one == name then return true end
	end
	return false
end

local function find_no_picture()
	--: returns(Optional(pixel_images.PixelImage))
	return nil
end

function M.new(options)
	--: is(options, WindowStylerOptions)
	--: returns(WindowStyler)
	local person, state, rtl, pictures = options.user_preferences, options.interaction_state, options.user_preferences.is_right_to_left, options.find_picture or find_no_picture
	-- Lengths of looks are in heights of the person's text.
	local em = person.em_px or person.get_text_style(16).size
	local dresses, inks, styles, halos = {}, {}, {}, {}
	--: is(halos, Map(String, display_lists.Halo))
	--: is(dresses, Map(style_sheets.StyleSheet, PreparedStyleSheet))
	--: is(inks, Map(String, InheritedTextStyle))
	--: is(styles, Map(String, { base = text_layouts.TextStyle, style = text_layouts.TextStyle }))

	-- The same one for the same values, as others tell by that whether it is another.
	local function get_text_halo(halo)
		--: is(halo, style_sheets.TextHalo)
		--: returns(Optional(display_lists.Halo))
		if halo.width_em <= 0 then return nil end
		local name = halo.color.value .. " " .. halo.width_em
		local known = halos[name] or { color = halo.color.value, width_em = halo.width_em }
		--: is(known, display_lists.Halo)
		halos[name] = known
		return known
	end

	local function get_inherited_text_style(size, color, weight, align, halo)
		--: is(halo, Optional(display_lists.Halo))
		--: is(size, Number)
		--: is(color, style_sheets.Color)
		--: is(weight, Number)
		--: is(align, String)
		--: returns(InheritedTextStyle)
		local name = size .. " " .. color.value .. " " .. weight .. " " .. align .. (halo and " " .. halo.color .. " " .. halo.width_em or "")
		local ink = inks[name] or { font_size_rem = size, text_color = color, font_weight = weight, text_align = align, text_halo = halo }
		--: is(ink, InheritedTextStyle)
		inks[name] = ink
		return ink
	end

	local function derive_text_style(ink, rule)
		--: is(ink, InheritedTextStyle)
		--: is(rule, style_sheets.StyleRule)
		--: returns(InheritedTextStyle)
		if not rule.font_size_rem and not rule.text_color and not rule.text_align and not rule.font_weight and not rule.text_halo then return ink end
		local color, halo = rule.text_color, ink.text_halo
		if rule.text_halo then halo = get_text_halo(rule.text_halo) end
		return get_inherited_text_style(rule.font_size_rem or ink.font_size_rem, color and color ~= style_sheets.INK and color or ink.text_color, rule.font_weight or ink.font_weight, rule.text_align or ink.text_align, halo)
	end

	-- At which edge lines begin is a matter of the page and not of the language that a text is in.
	-- letters, tab, hangs: as a field has them (ui.page_description).
	local function get_layout_text_style(ink, letters, tab, hangs)
		--: is(ink, InheritedTextStyle)
		--: is(letters, Optional(String))
		--: is(tab, Optional(Number))
		--: is(hangs, Optional(Boolean))
		--: returns(text_layouts.TextStyle)
		local align = ink.text_align == "center" and "center" or (ink.text_align == "end") == rtl and "left" or "right"
		local name = ink.font_size_rem .. " " .. ink.font_weight .. " " .. align .. " " .. (tab or "") .. " " .. (letters or "") .. (hangs and " hangs" or "")
		local lettered = person.find_text_style_in_font
		local base = letters and lettered and lettered(ink.font_size_rem * 16, letters) or person.get_text_style(ink.font_size_rem * 16, ink.font_weight)
		local known = styles[name]
		if known and known.base == base then return known.style end
		local style = { fonts = base.fonts, size = base.size, align = align, direction = base.direction, language = base.language, tab = tab, should_indent_wrapped_lines = hangs }
		--: is(style, text_layouts.TextStyle)
		styles[name] = { base = base, style = style }
		return style
	end

	local function prepare_style_sheet(sheet)
		--: is(sheet, style_sheets.StyleSheet)
		--: returns(PreparedStyleSheet)
		local known = dresses[sheet]
		if known then return known end
		local watched, worn = {}, {}
		--: is(watched, Map(String, Boolean))
		--: is(worn, Map(String, Map(style_sheets.StyleRule, ElementStyle)))
		local blends = false
		for _, rule in pairs(style_sheets.create_style_sheet(sheet)) do
			blends = blends or rule.blend_mode ~= nil
			for _, w in ipairs(rule.conditional_styles or {}) do
				blends = blends or w.blend_mode ~= nil
				if w.ancestor_style_name then watched[w.ancestor_style_name] = watched[w.ancestor_style_name] or w.is_hovered or w.is_pressed or false end
			end
		end
		local dress = { style_sheet = sheet, tracks_pointer_by_style_name = watched, element_styles_by_kind = worn, has_blend_modes = blends }
		--: is(dress, PreparedStyleSheet)
		dresses[sheet] = dress
		return dress
	end

	-- look: the rule that lies over that of the kind.
	local function get_element_style(dress, kind, look)
		--: is(dress, PreparedStyleSheet)
		--: is(kind, String)
		--: is(look, Optional(style_sheets.StyleRule))
		--: returns(ElementStyle)
		local all_worn = dress.element_styles_by_kind
		if not all_worn[kind] then all_worn[kind] = {} end
		local by = all_worn[kind]
		local known = by[look or NONE]
		if known then return known end
		local under, over = dress.style_sheet[kind] or kind == "draft" and style_sheets.DRAFT or nil, look
		local usual = style_sheets.create_default_focus_style(kind, under, over)
		if usual then
			local when = {}
			--: is(when, List(style_sheets.ConditionalStyle))
			for i, w in ipairs(over and over.conditional_styles or {}) do when[i] = w end
			table.insert(when, usual.condition_index, usual.conditional_style)
			over = style_sheets.merge_rules(over, nil)
			over.name, over.conditional_styles = look and look.name, when
		end
		local rule = style_sheets.merge_rules(under, over)
		style_sheets.validate_rule(kind, rule)
		local conditions, name = {}, look and look.name or under and kind
		--: is(conditions, List(StyleCondition))
		local plain, full = style_sheets.get_declarations(rule), OUTLINE_ABOVE_CONTENT_KINDS[kind] == true
		local plate, front, rings, boxed = affects_background(plain), plain.foreground_layers ~= nil, plain.outline_color ~= nil, affects_box(plain)
		local felt = dress.tracks_pointer_by_style_name[name or kind] == true or dress.tracks_pointer_by_style_name[kind] == true
		for i, w in ipairs(rule.conditional_styles or {}) do
			local pointer, alone = w.is_hovered or w.is_pressed, HOVER_DRAWN_KINDS[kind] == true
			-- A drawing isn't told of what is inside.
			local fluid = not w.ancestor_style_name and not (w.is_focused and CONTAINER_KINDS[kind]) and (pointer and alone or w.is_focused and not pointer) and (not w.is_focused or FOCUS_DRAWN_KINDS[kind] or alone) and not affects_more_than_background(w, rule)
			conditions[i] = { conditional_style = w, is_resolved_when_drawn = fluid or false }
			plate, front, rings, boxed = plate or affects_background(w), front or w.foreground_layers ~= nil, rings or w.outline_color ~= nil, boxed or affects_box(w)
			if pointer and not w.ancestor_style_name then felt = true end
		end
		local always = ALWAYS_SHOWS_FOCUS[kind] == true
		local rules = { rule = rule, conditions = conditions, resolved_styles_by_mask = {} }
		--: is(rules, ConditionalStyleRule)
		-- args: the conditions that are met, the fluid ones that may be, and the color of the text there
		local function rule_at(args, status)
			--: is(args, List(Number))
			--: is(status, elements.DrawingStatus)
			--: returns(style_sheets.StyleRule)
			local mask, may = args[1] or 0, args[2] or 0
			if may > 0 then
				for i, c in ipairs(conditions) do
					local when = c.conditional_style
					if is_bit_set(may, i) and (not when.is_hovered or status.is_hovered) and (not when.is_pressed or status.is_pressed)
						and (not when.is_focused or status.is_focused and (always or status.is_focused_by_keyboard)) then
						mask = mask + 2 ^ (i - 1)
					end
				end
			end
			return resolve_rule(rules, mask, em).rule
		end
		-- args[4]: 1 if the ring is drawn by itself, over what is inside
		local function draw(list, w, h, args, status) draw_background(list, rule_at(args, status), w, h, em, args[3] or 0, pictures, args[4] ~= 1) end
		--: is(draw, elements.DrawFunction)
		-- args[4]: 1 if it can have the focus itself
		local function draw_ring(list, w, h, args, status)
			local r = rule_at(args, status)
			local ring = r.outline_color or args[4] == 1 and status.is_focused and status.is_focused_by_keyboard and style_sheets.INK or nil
			if ring and ring ~= style_sheets.NONE then list:round_rect(0, 0, w, h, (r.corner_radius_rem or 0) * em, 0, 2, resolve_color(ring, args[3] or 0)) end
		end
		--: is(draw_ring, elements.DrawFunction)
		local function draw_over(list, w, h, args, status)
			local r, ink = rule_at(args, status), args[3] or 0
			local round = (r.corner_radius_rem or 0) * em
			local front = r.foreground_layers
			if front then
				local border = r.border_color and 1 or 0
				local inside, inner_w, inner_h = border == 0 and list or display_lists.new(), max(0, w - 2 * border), max(0, h - 2 * border)
				for _, layer in ipairs(front) do
					draw_layer(inside, layer, { x = 0, y = 0, width = inner_w, height = inner_h, corner_radius = round }, inner_w, inner_h, em, ink, pictures)
				end
				if border > 0 then draw_with_offset(list, inside, border, border) end
			end
		end
		--: is(draw_over, elements.DrawFunction)
		local worn = { conditional_rule = rules, style_name = name, has_background = plate, has_foreground = front, has_outline = rings, is_outline_above_content = full or front, needs_box = boxed, is_hover_tracked = felt,
			has_custom_focus_style = usual == nil, draw_background = draw, draw_outline = draw_ring, draw_foreground = draw_over }
		--: is(worn, ElementStyle)
		by[look or NONE] = worn
		return worn
	end

	-- Whether what w asks about the thing itself or one around it is so. pointer: whether to ask for the pointer and the
	-- focus, too.
	local function does_context_meet_condition(w, on, pointer)
		--: is(w, style_sheets.ConditionalStyle)
		--: is(on, StyleContext)
		--: is(pointer, Boolean)
		--: returns(Boolean)
		if w.is_selected_or_checked and not on.is_selected_or_checked or w.is_open and not on.is_open or w.is_disabled and not on.is_disabled or w.state_name and not contains(on.state_names, w.state_name) then return false end
		if not pointer then return true end
		if w.is_hovered and not state:is_hovered(on.path) or w.is_pressed and not state:is_pressed(on.path) then return false end
		if not w.is_focused then return true end
		if CONTAINER_KINDS[on.element_kind] then return state:has_focus_within(on.path) end
		local active, by_key = state:is_focused(on.path)
		return active and (by_key or ALWAYS_SHOWS_FOCUS[on.element_kind] == true)
	end
	local function is_condition_met(w, near, pointer)
		--: is(w, style_sheets.ConditionalStyle)
		--: is(near, StyleContext)
		--: is(pointer, Boolean)
		--: returns(Boolean)
		if w.page_width_below_rem and not state:is_narrower_than(w.page_width_below_rem * em) or w.page_width_from_rem and state:is_narrower_than(w.page_width_from_rem * em) or w.prefers_dark_colors and not person.prefers_dark_colors
			or w.prefers_reduced_motion and not person.prefers_reduced_motion or w.has_no_hover and not person.has_no_hover then return false end
		if not w.ancestor_style_name then return does_context_meet_condition(w, near, pointer) end
		local above, met = near.parent_context, false
		while above and not met do
			met = (above.style_name == w.ancestor_style_name or above.element_kind == w.ancestor_style_name) and does_context_meet_condition(w, above, pointer)
			above = above.parent_context
		end
		return met
	end

	-- Which conditions are met, and which fluid ones may be, as bits.
	local function evaluate_conditions(worn, near)
		--: is(worn, ElementStyle)
		--: is(near, StyleContext)
		--: returns(Number, Number)
		local mask, may = 0, 0
		for i, c in ipairs(worn.conditional_rule.conditions) do
			if is_condition_met(c.conditional_style, near, not c.is_resolved_when_drawn) then
				if c.is_resolved_when_drawn then may = may + 2 ^ (i - 1) else mask = mask + 2 ^ (i - 1) end
			end
		end
		return mask, may
	end

	local function get_resolved_rule(worn, mask)
		--: is(worn, ElementStyle)
		--: is(mask, Number)
		--: returns(style_sheets.StyleRule)
		return resolve_rule(worn.conditional_rule, mask, em).rule
	end

	-- The arrangement of now for these names; make(): if there is none yet.
	local function get_cached_layout(now, names, more, bar, make, size)
		--: is(now, ResolvedStyle)
		--: is(names, List(String))
		--: is(more, String)
		--: is(bar, Optional(scroll_bars.ScrollBarState))
		--: is(make, Function({}, { elements.LayoutManager }))
		--: is(size, Optional(ComputeContentSizeFunction))
		--: returns(elements.LayoutManager)
		for _, box in ipairs(now.cached_layouts) do
			if box.variant_key == more and box.scroll_bar_state == bar and box.compute_content_size == size and same_names(box.child_style_names, names) then return box.layout_manager end
		end
		local made = make()
		now.cached_layouts[#now.cached_layouts + 1] = { child_style_names = names, variant_key = more, scroll_bar_state = bar, compute_content_size = size, layout_manager = made }
		return made
	end

	-- ring: whether it can have the focus itself. full: whether something in it would hide a ring.
	local function count_overlays(worn, ring, full)
		--: is(worn, ElementStyle)
		--: is(ring, Boolean)
		--: is(full, Boolean)
		--: returns(Number)
		return (worn.has_foreground and 1 or 0) + ((ring or worn.has_outline and (full or worn.is_outline_above_content)) and 1 or 0)
	end
	local function add_decorations(worn, mask, may, ink, ring, children, full)
		--: is(worn, ElementStyle)
		--: is(mask, Number)
		--: is(may, Number)
		--: is(ink, InheritedTextStyle)
		--: is(ring, Boolean)
		--: is(children, List(elements.Element))
		--: is(full, Boolean)
		--: returns()
		local apart = ring or worn.has_outline and (full or worn.is_outline_above_content)
		if worn.has_background then
			table.insert(children, 1, { discriminator = "drawing", width = 0, height = 0, draw = worn.draw_background, draw_arguments = { mask, may, ink.text_color.value, apart and 1 or 0 } })
		end
		if apart then
			children[#children + 1] = { discriminator = "drawing", width = 0, height = 0, draw = worn.draw_outline, draw_arguments = { mask, may, ink.text_color.value, ring and 1 or 0 } }
		end
		if worn.has_foreground then
			-- Over what in it is a picture of its own as well.
			children[#children + 1] = { discriminator = "group", layout_manager = FILL_LAYOUT, is_drawn_last = true, children = {
				{ discriminator = "drawing", width = 0, height = 0, draw = worn.draw_foreground, draw_arguments = { mask, may, ink.text_color.value } } } }
		end
	end

	-- ink: of the texts in it.
	local function create_box(worn, mask, may, ink, d)
		--: is(worn, ElementStyle)
		--: is(mask, Number)
		--: is(may, Number)
		--: is(ink, InheritedTextStyle)
		--: is(d, BoxOptions)
		--: returns(elements.Element)
		local now, own, middle, ring, full = resolve_rule(worn.conditional_rule, mask, em), d.intrinsic_widths, d.is_vertically_centered == true, d.is_focusable == true, d.has_opaque_content == true
		local rule = now.rule
		local above = count_overlays(worn, ring, full)
		-- own is as wide as other rules have it, so it can be another for the same names.
		local arranged = get_cached_layout(now, d.child_style_names, (own and table.concat(own, " ") .. (middle and " m" or "") or middle and "m" or d.should_keep_content_height and "s" or "") .. (OVERLAY_COUNT_SUFFIXES[above + 1] or ""), nil, function()
			return create_box_layout(rule, d.child_style_names, { em_px = em, is_right_to_left = rtl, has_background = worn.has_background, overlay_count = above, is_vertically_centered = middle, should_keep_content_height = d.should_keep_content_height, intrinsic_widths = own, reserved_width = d.reserved_width })
		end)
		add_decorations(worn, mask, may, ink, ring, d.children, full)
		return { discriminator = "group", key = d.key, control = d.control, layout_manager = arranged, children = d.children, is_merged_with_inner_control = d.is_merged_with_inner_control, is_hover_tracked = worn.is_hover_tracked, overlay = d.overlay,
			min_width_px = now.min_width_px or d.min_width_px or own and max(own[1] or 0, now.empty_width_px), empty_width_px = now.empty_width_px, clip_border = rule.max_height_rem and now.clip_border, effects = get_group_effects(now, d.is_blending_isolated, d.backdrop), is_drawn_last = d.is_drawn_last }
	end

	local function create_scrolling_box(worn, mask, may, ink, d)
		--: is(worn, ElementStyle)
		--: is(mask, Number)
		--: is(may, Number)
		--: is(ink, InheritedTextStyle)
		--: is(d, ScrollingBoxOptions)
		--: returns(elements.Element)
		local now, own, ring = resolve_rule(worn.conditional_rule, mask, em), d.intrinsic_widths, d.is_focusable == true
		local rule, bar, both = now.rule, d.scroll_bar_state, d.horizontal_scrolling
		-- The arrangement asks the bar and the size, so there is one for each.
		local arranged = get_cached_layout(now, NO_STYLE_NAMES, (own and table.concat(own, " ") or "") .. (d.bottom_scroll_bar_thumb and " below" or "") .. (OVERLAY_COUNT_SUFFIXES[count_overlays(worn, ring, false) + 1] or ""), bar, function()
			local shape = { em_px = em, is_right_to_left = rtl, has_background = worn.has_background, overlay_count = count_overlays(worn, ring, false), is_vertically_centered = false, intrinsic_widths = own }
			--: is(shape, BoxStructure)
			if both then return create_two_way_scrolling_box_layout(rule, shape, d, both.compute_content_size) end
			return create_scrolling_box_layout(rule, bar, shape, d)
		end, both and both.compute_content_size)
		local children = { d.scrolling_view, d.scroll_bar_thumb, both and both.scroll_bar_thumb or d.bottom_scroll_bar_thumb }
		--: is(children, List(elements.Element))
		add_decorations(worn, mask, may, ink, ring, children, false)
		children[#children + 1] = d.popup_element
		return { discriminator = "group", key = d.key, control = d.control, layout_manager = arranged, children = children, is_merged_with_inner_control = d.is_merged_with_inner_control, is_hover_tracked = worn.is_hover_tracked, overlay = d.overlay,
			-- What scrolls can be as narrow as there is room, as in a page.
			min_width_px = now.min_width_px or max(own and own[1] or 0, now.empty_width_px), empty_width_px = now.empty_width_px, clip_border = now.clip_border, effects = get_group_effects(now, d.is_blending_isolated, nil) }
	end

	local SHARP = {}
	--: is(SHARP, List(Number))
	-- key, is: as for elements; w, h: its size in logical pixels; draw: draws it; its args: the radii of its corners across and
	-- down, as draw.shape has them, if they are round.
	--: PictureBoxOptions = { key = String, control = Optional(controls.ControlProperties), width = Number, height = Number, draw_picture = elements.DrawFunction }
	local function create_picture_box(worn, mask, may, ink, d)
		--: is(worn, ElementStyle)
		--: is(mask, Number)
		--: is(may, Number)
		--: is(ink, InheritedTextStyle)
		--: is(d, PictureBoxOptions)
		--: returns(elements.Element)
		local now = resolve_rule(worn.conditional_rule, mask, em)
		local arranged = get_cached_layout(now, NO_STYLE_NAMES, "picture " .. d.width .. " " .. d.height, nil, function()
			return create_picture_layout(now.rule, d.width, d.height, { em_px = em, is_right_to_left = rtl, has_background = worn.has_background, overlay_count = count_overlays(worn, false, false), is_vertically_centered = false, intrinsic_widths = nil })
		end)
		local round, children = (now.rule.corner_radius_rem or 0) * em, { { discriminator = "drawing", width = 0, height = 0, draw = d.draw_picture, draw_arguments = SHARP } }
		--: is(children, List(elements.Element))
		if round > 0 then
			local s = compute_box_metrics(now.rule, em, nil)
			local left, right = max(0, round - (rtl and s.end_inset or s.start_inset)), max(0, round - (rtl and s.start_inset or s.end_inset))
			local top, bottom = max(0, round - s.top_inset), max(0, round - s.bottom_inset)
			children[1] = { discriminator = "drawing", width = 0, height = 0, draw = d.draw_picture, draw_arguments = { left, top, right, top, right, bottom, left, bottom } }
		end
		add_decorations(worn, mask, may, ink, false, children, false)
		return { discriminator = "group", key = d.key, control = d.control, layout_manager = arranged, children = children, is_hover_tracked = worn.is_hover_tracked, clip_border = now.rule.max_height_rem and now.clip_border, effects = now.group_effects,
			min_width_px = now.min_width_px or now.empty_width_px, empty_width_px = now.empty_width_px }
	end

	-- size: logical pixels; drawing: what is in it.
	local function create_square_box(worn, mask, may, ink, size, drawing)
		--: is(worn, ElementStyle)
		--: is(mask, Number)
		--: is(may, Number)
		--: is(ink, InheritedTextStyle)
		--: is(size, Number)
		--: is(drawing, elements.Element)
		--: returns(elements.Element)
		local now = resolve_rule(worn.conditional_rule, mask, em)
		local arranged = get_cached_layout(now, NO_STYLE_NAMES, "square " .. size, nil, function()
			return create_square_layout(now.rule, size, { em_px = em, is_right_to_left = rtl, has_background = worn.has_background, overlay_count = count_overlays(worn, false, false), is_vertically_centered = false, intrinsic_widths = nil })
		end)
		local children = { drawing }
		--: is(children, List(elements.Element))
		add_decorations(worn, mask, may, ink, false, children, false)
		local s = compute_box_metrics(now.rule, em, nil)
		return { discriminator = "group", layout_manager = arranged, children = children, is_hover_tracked = worn.is_hover_tracked, effects = now.group_effects,
			-- It never gets narrower, wherever it stands.
			min_width_px = max(s.min_width, min(s.max_width, size)) }
	end

	-- The arrangement of what the page is about: a plate if there is one, a view, its bar, and what is in front.
	local function get_main_area_layout(worn, mask)
		--: is(worn, ElementStyle)
		--: is(mask, Number)
		--: returns(elements.LayoutManager)
		local now = resolve_rule(worn.conditional_rule, mask, em)
		return get_cached_layout(now, NO_STYLE_NAMES, "main", nil, function()
			return create_main_area_layout(now.rule, { em_px = em, is_right_to_left = rtl, has_background = worn.has_background, overlay_count = count_overlays(worn, false, false), is_vertically_centered = false, intrinsic_widths = nil })
		end)
	end

	-- What the page is about, with a view and its bar as children.
	local function create_main_area(worn, mask, may, ink, key, children, arranged)
		--: is(worn, ElementStyle)
		--: is(mask, Number)
		--: is(may, Number)
		--: is(ink, InheritedTextStyle)
		--: is(key, String)
		--: is(children, List(elements.Element))
		--: is(arranged, elements.LayoutManager)
		--: returns(elements.Element)
		add_decorations(worn, mask, may, ink, false, children, false)
		return { discriminator = "group", key = key, layout_manager = arranged, children = children, is_hover_tracked = worn.is_hover_tracked, effects = resolve_rule(worn.conditional_rule, mask, em).group_effects }
	end

	local function create_text_element(words, ink, key, is, letters)
		--: is(words, String)
		--: is(ink, InheritedTextStyle)
		--: is(key, Optional(String)); is(letters, Optional(String))
		--: is(is, Optional(controls.ControlProperties))
		--: returns(elements.Element)
		return { discriminator = "text", key = key, control = is, text = words, style = get_layout_text_style(ink, letters), color = ink.text_color.value, text_halo = ink.text_halo, should_fill_width = true }
	end

	local styler = { em_px = em, prepare_style_sheet = prepare_style_sheet, get_element_style = get_element_style, evaluate_conditions = evaluate_conditions, get_resolved_rule = get_resolved_rule, create_box = create_box, create_scrolling_box = create_scrolling_box, get_inherited_text_style = get_inherited_text_style, derive_text_style = derive_text_style, get_layout_text_style = get_layout_text_style,
		create_text_element = create_text_element, find_picture = pictures, create_picture_box = create_picture_box, create_square_box = create_square_box, get_main_area_layout = get_main_area_layout, create_main_area = create_main_area } --: is(styler, WindowStyler)
	return styler
end

return M
