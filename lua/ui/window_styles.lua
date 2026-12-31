-- Applies style sheets (ui.style_sheets) in a window: evaluates conditions, computes the sizes of boxes, and draws their backgrounds and
-- foregrounds. It only knows the kinds of elements, and ui.window_renderer creates the elements. ui.style_sheet_css does the same for
-- pages, in CSS.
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
local offset_drawing = require("ui.offset_drawing")
local interaction_states = require("ui.interaction_state")
local layout_interface = require("ui.layouts.layout_interface")

local M = {}

local floor, max, min, huge, rad = math.floor, math.max, math.min, math.huge, math.rad

-- interaction_state: that of the window. find_picture: returns the image with a name that a style sheet uses.
--: WindowStylerOptions = {
--:   user_preferences = elements.UserPreferences, interaction_state = interaction_states.InteractionState, find_picture = Optional(Function({ String }, { Optional(pixel_images.PixelImage) })),
--: }

-- The text properties that an element passes on to the elements inside of it.
--: InheritedTextStyle = { font_size_rem = Number, text_color = style_sheets.Color, font_weight = Number, text_align = String, text_halo = Optional(display_lists.Halo) }
-- What conditions can ask about an element and the elements around it. style_name: the name of its style rule. path: identifies it in
-- ui.interaction_state.
--: StyleContext = {
--:   element_kind = String, style_name = Optional(String), path = String, is_selected_or_checked = Boolean, is_open = Boolean, is_disabled = Boolean,
--:   state_names = Optional(List(String)), parent_context = Optional(StyleContext),
--: }

-- A condition of a style rule. is_resolved_when_drawn: the condition only depends on the pointer or the focus and doesn't change any sizes.
-- It's evaluated while drawing, so that pointer movements don't create the elements again.
--: StyleCondition = { conditional_style = style_sheets.ConditionalStyle, is_resolved_when_drawn = Boolean }
-- A layout for children with these style names. variant_key: the other options that the layout depends on. scroll_bar_state: for scrolling
-- boxes. compute_content_size: for boxes that scroll in both directions.
--: CachedLayout = { child_style_names = List(String), variant_key = String, scroll_bar_state = Optional(scroll_bars.ScrollBarState), compute_content_size = Optional(ComputeContentSizeFunction), layout_manager = elements.LayoutManager }
-- A style rule with the conditions that are met. empty_width_px: the width without any content. min_width_px: nil if the rule doesn't
-- specify it. In logical pixels.
--: ResolvedStyle = {
--:   rule = style_sheets.StyleRule, cached_layouts = List(CachedLayout), group_effects = Optional(elements.GroupEffects), clip_border = elements.ClipBorder, empty_width_px = Number, min_width_px = Optional(Number),
--: }
-- resolved_styles_by_mask: by the met conditions, as a bit mask.
--: ConditionalStyleRule = { rule = style_sheets.StyleRule, conditions = List(StyleCondition), resolved_styles_by_mask = Map(Number, ResolvedStyle) }
-- A style rule applied to a kind of element.
-- has_background, has_foreground, has_outline: whether it can have them under some condition.
-- is_outline_above_content: the outline is always drawn above the content.
-- needs_box: whether any property needs a box around the content.
-- is_hover_tracked: whether it depends on the pointer.
-- has_custom_focus_style: whether the rule itself defines how the element shows the focus.
--: ElementStyle = {
--:   conditional_rule = ConditionalStyleRule, style_name = Optional(String), has_background = Boolean, has_foreground = Boolean, has_outline = Boolean, is_outline_above_content = Boolean, needs_box = Boolean,
--:   is_hover_tracked = Boolean, has_custom_focus_style = Boolean, draw_background = elements.DrawFunction, draw_outline = elements.DrawFunction, draw_foreground = elements.DrawFunction,
--: }
-- A style sheet with its cached styles. tracks_pointer_by_style_name: the names of the style rules that conditions of inner elements refer
-- to, and whether these conditions depend on the pointer. has_blend_modes: whether anything is blended with what is behind it.
--: PreparedStyleSheet = { style_sheet = style_sheets.StyleSheet, element_styles_by_kind = Map(String, Map(style_sheets.StyleRule, ElementStyle)), tracks_pointer_by_style_name = Map(String, Boolean), has_blend_modes = Boolean }

-- A box around children.
-- child_style_names: the names of the children's style rules, for layouts that place children by name. If it's empty, only the first child
-- is laid out.
-- intrinsic_widths: the minimum and preferred width, regardless of the content. reserved_width: the width that a symbol always needs.
-- min_width_px: only used if the style rule doesn't specify one.
-- is_vertically_centered: center an only child vertically. should_keep_content_height: don't stretch the content if there is more space.
-- is_focusable: the element can have the focus, although its kind usually can't. has_opaque_content: a child would cover the outline.
--: BoxOptions = {
--:   key = Optional(String), control = Optional(controls.ControlProperties), child_style_names = List(String), children = List(elements.Element),
--:   is_vertically_centered = Optional(Boolean), should_keep_content_height = Optional(Boolean), is_merged_with_inner_control = Optional(Boolean), intrinsic_widths = Optional(List(Number)), reserved_width = Optional(Number),
--:   min_width_px = Optional(Number), overlay = Optional(elements.OverlayPlacement), is_focusable = Optional(Boolean), has_opaque_content = Optional(Boolean),
--:   is_drawn_last = Optional(Boolean), is_blending_isolated = Optional(Boolean), backdrop = Optional(elements.GroupBackdrop),
--: }
-- Receives the available width and height, and returns those of the content.
--: ComputeContentSizeFunction = Function({ Number, Number }, { Number, Number })
-- For boxes that scroll in both directions. has_overlaid_scroll_bars: draw the scroll bars over the content instead of beside it, so that
-- the available space is always the same.
--: HorizontalScrolling = { scroll_bar_thumb = elements.Element, compute_content_size = ComputeContentSizeFunction, has_overlaid_scroll_bars = Optional(Boolean) }
-- A box around a view.
-- scrolling_view: the content that scrolls. The box applies the horizontal padding of the style rule, and the content applies the vertical
-- padding.
-- horizontal_scrolling: set if the box also scrolls horizontally.
-- bottom_scroll_bar_thumb: for a view whose content scrolls horizontally by itself. Always reserves the space of the scroll bar, so that
-- nothing moves when a wide line appears.
-- max_height, default_height: in logical pixels, used if the style rule doesn't specify them.
-- has_side_padding: whether there is space for the horizontal padding.
-- is_limited_to_available_width: never make it wider than the available space, even if the style rule does.
-- popup_element: an open popup, drawn above everything else.
-- is_blending_isolated: content with a blend mode isn't blended with what is behind the box, as in a page.
--: ScrollingBoxOptions = {
--:   horizontal_scrolling = Optional(HorizontalScrolling), bottom_scroll_bar_thumb = Optional(elements.Element), key = Optional(String), control = Optional(controls.ControlProperties),
--:   scrolling_view = elements.Element, scroll_bar_state = scroll_bars.ScrollBarState, scroll_bar_thumb = elements.Element, is_merged_with_inner_control = Optional(Boolean), intrinsic_widths = Optional(List(Number)),
--:   max_height = Optional(Number), default_height = Optional(Number), popup_element = Optional(elements.Element), has_side_padding = Boolean, is_limited_to_available_width = Optional(Boolean),
--:   overlay = Optional(elements.OverlayPlacement), is_focusable = Optional(Boolean), is_blending_isolated = Optional(Boolean),
--: }

-- Creates elements from style sheets. The two numbers after an ElementStyle are the results of evaluate_conditions().
-- em_px: the unit of lengths in style sheets.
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

-- Returns a color whose opacity is multiplied by a factor from 0 to 1.
function M.apply_opacity(color, opacity)
	--: is(color, Number)
	--: is(opacity, Number)
	--: returns(Number)
	return floor(255 * opacity + 0.5) * 2 ^ 24 + color % 2 ^ 24
end

-- Returns whether an element with these properties is drawn as one picture.
local function needs_group_effects(declarations)
	--: is(declarations, style_sheets.ConditionalStyle)
	--: returns(Boolean)
	return (declarations.opacity or declarations.rotation_degrees or declarations.scale or declarations.blend_mode or declarations.clip_shape or declarations.foreground_layers) ~= nil
end

-- Returns whether a condition changes more than the background and the foreground.
local function affects_more_than_background(declarations, rule)
	--: is(declarations, style_sheets.ConditionalStyle)
	--: is(rule, style_sheets.StyleRule)
	--: returns(Boolean)
	return (declarations.layout or declarations.padding_inline_rem or declarations.padding_block_rem or declarations.padding_inline_start_rem or declarations.padding_inline_end_rem or declarations.padding_top_rem or declarations.padding_bottom_rem or declarations.min_width_rem or declarations.max_width_rem or declarations.min_height_rem or declarations.max_height_rem or declarations.font_size_rem
		or declarations.font_weight or declarations.text_color or declarations.text_halo or declarations.text_align) ~= nil or needs_group_effects(declarations)
		-- Adding a border takes up space, but changing its color doesn't.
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
	local resolved_style = conditional_rule.resolved_styles_by_mask[mask]
	if resolved_style then return resolved_style end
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

-- The sizes of a box in logical pixels, as specified by a style rule.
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

-- has_background: the first child is the background. overlay_count: how many of the last children are drawn above the others.
--: BoxStructure = {
--:   em_px = Number, is_right_to_left = Boolean, has_background = Boolean, overlay_count = Number, is_vertically_centered = Boolean, should_keep_content_height = Optional(Boolean),
--:   intrinsic_widths = Optional(List(Number)), reserved_width = Optional(Number),
--: }

-- Places the background and the overlays.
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

-- Returns the layout for a box with padding, a border, a background and overlays.
local function create_box_layout(rule, child_style_names, box_structure)
	--: is(rule, style_sheets.StyleRule)
	--: is(child_style_names, List(String))
	--: is(box_structure, BoxStructure)
	--: returns(elements.LayoutManager)
	local em, rtl, first, own, others = box_structure.em_px, box_structure.is_right_to_left, box_structure.has_background and 1 or 0, box_structure.intrinsic_widths, (box_structure.has_background and 1 or 0) + box_structure.overlay_count
	local box_metrics = compute_box_metrics(rule, em, own)
	local start_inset, end_inset, top, bottom, least_w, most_w, least_h, most_h = box_metrics.start_inset, box_metrics.end_inset, box_metrics.top_inset, box_metrics.bottom_inset, box_metrics.min_width, box_metrics.max_width, box_metrics.min_height, box_metrics.max_height
	local left = rtl and end_inset or start_inset
	-- A single child doesn't need a layout of its own.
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
				local got, height = children.get_child(first + i):measure(width * em, nil)
				owns[i] = got
				return height / em
			end,
			place_child = function(i, x, y, width, h)
				local child = children.get_child(first + i)
				if h then owns[i] = child:measure(width * em, h * em) end
				child:set_position(left + (rtl and w - x * em - (owns[i] or 0) or x * em), top + y * em)
			end }
		--: is(kids, layout_interface.LayoutChildren)
		return kids
	end

	local room = start_inset + end_inset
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
				a, b = a + start_inset + end_inset, b + start_inset + end_inset
			end
			a = max(least_w, min(most_w, a))
			return a, max(a, min(most_w, b))
		end,
		place_children = function(children, room)
			local width = max(least_w, min(most_w, room.width), start_inset + end_inset + (box_structure.reserved_width or 0))
			local inside, height = max(0, width - start_inset - end_inset), max(least_h, min(most_h, room.height or 0))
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
			place_decorations(children, width, height, box_structure)
			return width, height
		end,
	}
	--: is(arrangement, elements.LayoutManager)
	return arrangement
end

-- Returns the layout for a view that is as high as its content up to a limit, and then shows a scroll bar that takes up space, as in
-- desktop browsers. children: the background if there is one, the view, the scroll bar, the overlays.
local function create_scrolling_box_layout(rule, scroll_bar_state, box_structure, options)
	--: is(rule, style_sheets.StyleRule)
	--: is(scroll_bar_state, scroll_bars.ScrollBarState)
	--: is(box_structure, BoxStructure)
	--: is(options, ScrollingBoxOptions)
	--: returns(elements.LayoutManager)
	local first, own, sides, natural = box_structure.has_background and 1 or 0, box_structure.intrinsic_widths, options.has_side_padding, options.default_height
	local box_metrics = compute_box_metrics(rule, box_structure.em_px, own)
	local border, most_h = box_metrics.border_width, rule.max_height_rem and box_metrics.max_height or options.max_height or huge
	local before, after = sides and box_metrics.start_inset or border, sides and box_metrics.end_inset or border
	local arrangement = {
		measure_intrinsic_widths = function(children)
			local a, b = 0, 0
			if own then a, b = own[1] or 0, own[2] or 0 else
				a, b = children.get_child(first + 1):measure_intrinsic_widths()
				a, b = a + before + after, b + before + after
			end
			a = max(box_metrics.min_width, min(box_metrics.max_width, a))
			return a, max(a, min(box_metrics.max_width, b))
		end,
		place_children = function(children, room)
			local width, view, thumb = max(box_metrics.min_width, min(box_metrics.max_width, room.width), before + after), children.get_child(first + 1), children.get_child(first + 2)
			if options.is_limited_to_available_width then width = min(width, room.width) end
			local wanted = natural or room.height
			local height = wanted and max(box_metrics.min_height, min(most_h, wanted)) or max(box_metrics.min_height, most_h)
			local inside, below = max(0, width - before - after), options.bottom_scroll_bar_thumb and SCROLL_BAR_WIDTH_PX or 0
			local inner = max(0, height - 2 * border - below)
			local limit, h = inner < huge and inner or nil, 0 --: is(limit, Optional(Number))
			local function tries(with_bar)
				--: is(with_bar, Boolean)
				--: returns(Boolean)
				local _, high_ = view:measure(with_bar and inside - SCROLL_BAR_WIDTH_PX or inside, limit)
				h = high_
				return scroll_bar_state.visible_end - scroll_bar_state.visible_start < 1 and inside > SCROLL_BAR_WIDTH_PX
			end
			-- Start with the previous result. In a different width the text has a different height, and a view at its end would scroll to
			-- the end of that.
			local before_ = scroll_bar_state.visible_end - scroll_bar_state.visible_start < 1 and inside > SCROLL_BAR_WIDTH_PX
			local scrolls = tries(before_)
			if scrolls ~= before_ then
				local still = tries(scrolls)
				if still and not scrolls then
					tries(true)
					scrolls = true
				end
			end
			if not wanted then height = max(box_metrics.min_height, h + 2 * border + below) end
			view:set_position(box_structure.is_right_to_left and after + (scrolls and SCROLL_BAR_WIDTH_PX or 0) or before, border)
			if scrolls then
				thumb:measure(SCROLL_BAR_WIDTH_PX, height - 2 * border - below)
				thumb:set_position(box_structure.is_right_to_left and border or width - border - SCROLL_BAR_WIDTH_PX, border)
			else thumb:set_position(0, -huge) end
			if options.bottom_scroll_bar_thumb then
				local across, seen = children.get_child(first + 3), scrolls and inside - SCROLL_BAR_WIDTH_PX or inside
				across:measure(seen, SCROLL_BAR_WIDTH_PX)
				across:set_position(box_structure.is_right_to_left and width - before - seen or before, height - border - SCROLL_BAR_WIDTH_PX)
			end
			place_decorations(children, width, height, box_structure)
			return width, height
		end,
	}
	--: is(arrangement, elements.LayoutManager)
	return arrangement
end

-- Returns the same for a view that scrolls in both directions. children: the background if there is one, the view, both scroll bars, the
-- overlays.
local function create_two_way_scrolling_box_layout(rule, box_structure, options, compute_content_size)
	--: is(rule, style_sheets.StyleRule)
	--: is(box_structure, BoxStructure)
	--: is(options, ScrollingBoxOptions)
	--: is(compute_content_size, Function({ Number, Number }, { Number, Number }))
	--: returns(elements.LayoutManager)
	local first, own, natural, box_metrics = box_structure.has_background and 1 or 0, box_structure.intrinsic_widths, options.default_height, compute_box_metrics(rule, box_structure.em_px, box_structure.intrinsic_widths)
	local border, lies_over = box_metrics.border_width, options.horizontal_scrolling ~= nil and options.horizontal_scrolling.has_overlaid_scroll_bars == true
	local arrangement = {
		measure_intrinsic_widths = function()
			-- The width that a plane wants doesn't include its border.
			local a = max(box_metrics.min_width, min(box_metrics.max_width, own and own[1] or 0))
			return a, max(a, min(box_metrics.max_width, (own and own[2] or 0) + 2 * border))
		end,
		place_children = function(children, room)
			local w, view, down, across = max(box_metrics.min_width, min(box_metrics.max_width, room.width), 2 * border), children.get_child(first + 1), children.get_child(first + 2), children.get_child(first + 3)
			local height = max(box_metrics.min_height, min(box_metrics.max_height, natural or room.height or 0), 2 * border)
			local inside, inner = w - 2 * border, height - 2 * border
			-- Each scroll bar takes up space, so one can make the other necessary.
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

-- Returns the size of a picture within limits for its width and height. Keeps its aspect ratio as far as the limits allow (CSS 2.2, 10.4).
local function constrain_picture_size(width, height, least_w, most_w, least_h, most_h)
	--: is(width, Number)
	--: is(height, Number)
	--: is(least_w, Number)
	--: is(most_w, Number)
	--: is(least_h, Number)
	--: is(most_h, Number)
	--: returns(Number, Number)
	most_w, most_h = max(least_w, most_w), max(least_h, most_h)
	if width > most_w and height > most_h then
		if most_w / width <= most_h / height then return most_w, max(least_h, most_w * height / width) end
		return max(least_w, most_h * width / height), most_h
	elseif width < least_w and height < least_h then
		if least_w / width <= least_h / height then return min(most_w, least_h * width / height), least_h end
		return least_w, min(most_h, least_w * height / width)
	elseif width > most_w then return most_w, max(least_h, min(most_h, most_w * height / width))
	elseif width < least_w then return least_w, max(least_h, min(most_h, least_w * height / width))
	elseif height > most_h then return max(least_w, min(most_w, most_h * width / height)), most_h
	elseif height < least_h then return max(least_w, min(most_w, least_h * width / height)), least_h end
	return width, height
end

-- Returns the layout for a picture with this size in logical pixels. It's never wider than the available space.
local function create_picture_layout(rule, w, h, box_structure)
	--: is(rule, style_sheets.StyleRule)
	--: is(w, Number)
	--: is(h, Number)
	--: is(box_structure, BoxStructure)
	--: returns(elements.LayoutManager)
	local box_metrics, first = compute_box_metrics(rule, box_structure.em_px, nil), box_structure.has_background and 1 or 0
	local across, down = box_metrics.start_inset + box_metrics.end_inset, box_metrics.top_inset + box_metrics.bottom_inset
	local function fit(room)
		--: is(room, Number)
		--: returns(Number, Number)
		return constrain_picture_size(w, h, max(0, box_metrics.min_width - across), max(0, min(box_metrics.max_width, room) - across), max(0, box_metrics.min_height - down), max(0, box_metrics.max_height - down))
	end
	local arrangement = {
		measure_intrinsic_widths = function()
			local width = fit(huge)
			return max(box_metrics.min_width, across), width + across
		end,
		place_children = function(children, room)
			local width, height = fit(room.width)
			local picture = children.get_child(first + 1)
			picture:measure(width, height)
			picture:set_position(box_structure.is_right_to_left and box_metrics.end_inset or box_metrics.start_inset, box_metrics.top_inset)
			place_decorations(children, width + across, height + down, box_structure)
			return width + across, height + down
		end,
	}
	--: is(arrangement, elements.LayoutManager)
	return arrangement
end

-- Returns the layout for a box whose width and height are the same unless the style rule specifies others.
local function create_square_layout(rule, size, box_structure)
	--: is(rule, style_sheets.StyleRule)
	--: is(size, Number)
	--: is(box_structure, BoxStructure)
	--: returns(elements.LayoutManager)
	local box_metrics, first = compute_box_metrics(rule, box_structure.em_px, nil), box_structure.has_background and 1 or 0
	local width, height = max(box_metrics.min_width, min(box_metrics.max_width, size)), max(box_metrics.min_height, min(box_metrics.max_height, size))
	local arrangement = {
		measure_intrinsic_widths = function() return width, width end,
		place_children = function(children)
			local mark = children.get_child(first + 1)
			mark:measure(max(0, width - 2 * box_metrics.border_width), max(0, height - 2 * box_metrics.border_width))
			mark:set_position(box_metrics.border_width, box_metrics.border_width)
			place_decorations(children, width, height, box_structure)
			return width, height
		end,
	}
	--: is(arrangement, elements.LayoutManager)
	return arrangement
end

-- Returns the layout for the main area of a page: a view that uses the available height, with its scroll bar at the edge of the window,
-- even if the style rule limits the width. The vertical padding is inside of the view. The background and the foreground end where the
-- content ends.
local function create_main_area_layout(rule, box_structure)
	--: is(rule, style_sheets.StyleRule)
	--: is(box_structure, BoxStructure)
	--: returns(elements.LayoutManager)
	local box_metrics, first = compute_box_metrics(rule, box_structure.em_px, nil), box_structure.has_background and 1 or 0
	local start_inset, end_inset = box_metrics.start_inset, box_metrics.end_inset
	local arrangement = {
		measure_intrinsic_widths = function() return SCROLL_BAR_WIDTH_PX + start_inset + end_inset, SCROLL_BAR_WIDTH_PX + start_inset + end_inset end,
		place_children = function(children, room)
			local all, h = room.width - SCROLL_BAR_WIDTH_PX, room.height or 0
			local width = max(box_metrics.min_width, min(box_metrics.max_width, all))
			local view, bar, x = children.get_child(first + 1), children.get_child(first + 2), box_structure.is_right_to_left and SCROLL_BAR_WIDTH_PX + all - width or 0
			view:measure(max(0, width - start_inset - end_inset), max(0, h - 2 * box_metrics.border_width))
			local content = view:get_content_height()
			local height = max(box_metrics.min_height, content and content + 2 * box_metrics.border_width or h)
			if first == 1 then
				children.get_child(1):measure(width, height)
				children.get_child(1):set_position(x, 0)
			end
			view:set_position(x + (box_structure.is_right_to_left and end_inset or start_inset), box_metrics.border_width)
			bar:measure(SCROLL_BAR_WIDTH_PX, h)
			bar:set_position(box_structure.is_right_to_left and 0 or all, 0)
			for i = children.count - box_structure.overlay_count + 1, children.count do
				local over = children.get_child(i)
				over:measure(width, height)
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
	for i, gradient_stop in ipairs(gradient_stops) do out[i] = { gradient_stop.offset, resolve_color(gradient_stop.color, text_color) } end
	return out
end

-- painted_shape: the area to paint. box_width, box_height: the size of the box including its border.
local function draw_layer(display_list, layer, painted_shape, box_width, box_height, em_px, text_color, find_picture)
	--: is(display_list, display_lists.DisplayList)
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
		return display_list:shape(painted_shape, { discriminator = "linear", x0 = x0, y0 = y0, x1 = x1, y1 = y1, color_stops = create_color_stops(layer.stops, text_color), is_repeating = layer.is_repeating })
	elseif layer.discriminator == "radial" then
		return display_list:shape(painted_shape, { discriminator = "radial", x = layer.center_x * box_width, y = layer.center_y * box_height, radius_x = layer.radius_x * box_width, radius_y = layer.radius_y * box_height, color_stops = create_color_stops(layer.stops, text_color),
			is_repeating = layer.is_repeating })
	elseif layer.discriminator == "conic" then
		return display_list:shape(painted_shape, { discriminator = "conic", x = layer.center_x * box_width, y = layer.center_y * box_height, angle = rad(layer.angle_degrees), color_stops = create_color_stops(layer.stops, text_color) })
	end
	local image = find_picture(layer.picture_name)
	if not image then error("nobody handed over the picture " .. layer.picture_name, 0) end
	local mode, own_w, own_h = layer.fit_mode, layer.natural_size and layer.natural_size[1] or image.width, layer.natural_size and layer.natural_size[2] or image.height
	local scale = layer.image_width_rem and layer.image_width_rem * em_px / own_w or layer.scale or 1
	if object_fit.is_nine_patch(mode) then
		local cut, sides = {}, {}
		--: is(cut, List(Number)); is(sides, List(Number))
		for i, inset in ipairs(layer.slice_insets_px or {}) do
			-- The image can have a lower resolution than the size of the picture.
			cut[i], sides[i] = floor(inset * (i % 2 == 0 and image.width / own_w or image.height / own_h) + 0.5), inset * scale
		end
		for i, side in ipairs(layer.border_widths_rem or {}) do sides[i] = side * em_px end
		return display_list:shape({ x = 0, y = 0, width = box_width, height = box_height }, { discriminator = "image", image = image, x = 0, y = 0, width = box_width, height = box_height, nine_slice_insets = cut, nine_slice_border_widths = sides, is_tiled = mode == "tiled_nine_patch" })
	end
	local x, y, width, height = object_fit.compute_image_rect(mode, own_w, own_h, box_width, box_height, scale)
	local paint = { discriminator = "image", image = image, x = x, y = y, width = width, height = height, is_tiled = object_fit.is_tiled(mode) or nil }
	--: is(paint, paints.Paint)
	if mode ~= "fit" and mode ~= "center" then return display_list:shape(painted_shape, paint) end
	-- The picture ends here, but its last pixels continue to the edge.
	local inside = display_lists.new()
	inside:shape({ x = x, y = y, width = width, height = height }, paint)
	display_list:group(inside, { clip_shape = painted_shape })
end

-- Returns a shape that is smaller by a distance on each side.
local function inset_shape(shape, distance)
	--: is(shape, shapes.FilledShape)
	--: is(distance, Number)
	--: returns(shapes.Shape)
	local s = shapes.inset_box(shape, distance)
	return { x = s.x, y = s.y, width = s.width, height = s.height, corners = s.corners }
end

-- Draws one shadow of a box with rounded corners. is_below_opaque_box: the shadow has to extend below the edge of the box.
local function draw_shadow(display_list, shadow, width, height, corner_radius, border_width, em_px, text_color, is_below_opaque_box)
	--: is(display_list, display_lists.DisplayList)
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
		if (hole.width or 0) <= 0 or (hole.height or 0) <= 0 then return display_list:shape(inner, resolve_color(shadow.color, text_color)) end
		return display_list:shape({ x = inner.x, y = inner.y, width = inner.width, height = inner.height, corners = inner.corners, hole = hole }, resolve_color(shadow.color, text_color))
	end
	local all = shapes.inset_box({ x = x, y = y, width = width, height = height, corner_radius = corner_radius, blur = blur }, -spread)
	if (all.width or 0) <= 0 or (all.height or 0) <= 0 then return end
	display_list:shape({ x = all.x, y = all.y, width = all.width, height = all.height, corners = all.corners, blur = blur, hole = is_below_opaque_box and shapes.inset_box(box, 1) or box },
		resolve_color(shadow.color, text_color))
end

-- Draws everything that is behind the content of a box. should_draw_outline: also draw the outline, behind the content.
local function draw_background(display_list, rule, width, height, em_px, text_color, find_picture, should_draw_outline)
	--: is(display_list, display_lists.DisplayList)
	--: is(rule, style_sheets.StyleRule)
	--: is(width, Number)
	--: is(height, Number)
	--: is(em_px, Number)
	--: is(text_color, Number)
	--: is(find_picture, Function({ String }, { Optional(pixel_images.PixelImage) }))
	--: is(should_draw_outline, Boolean)
	--: returns()
	local round, border = (rule.corner_radius_rem or 0) * em_px, rule.border_color and 1 or 0
	local fill, line, background_layers, shadows = rule.background_color and resolve_color(rule.background_color, text_color), rule.border_color and resolve_color(rule.border_color, text_color), rule.background_layers or {}, rule.shadows or {}
	local under = fill ~= nil and is_opaque(fill) and (not line or is_opaque(line))
	for _, shadow in ipairs(shadows) do
		if not shadow.is_inset then draw_shadow(display_list, shadow, width, height, round, border, em_px, text_color, under) end
	end
	local inside = false
	for _, shadow in ipairs(shadows) do inside = inside or shadow.is_inset == true end
	if #background_layers == 0 and not inside then
		if fill or line then display_list:round_rect(0, 0, width, height, round, fill or 0, border, line or 0) end
	else
		local box = { x = 0, y = 0, width = width, height = height, corner_radius = round }
		--: is(box, shapes.Shape)
		-- An opaque border covers the edge of the background.
		local base = line and is_opaque(line) and inset_shape(box, 0.5) or box
		if fill then display_list:shape(base, fill) end
		local function shade()
			for _, shadow in ipairs(shadows) do
				if shadow.is_inset then draw_shadow(display_list, shadow, width, height, round, border, em_px, text_color, false) end
			end
		end
		-- A nine-patch picture replaces the border, so the inner shadow is below it.
		local last = background_layers[#background_layers]
		local framed = last ~= nil and style_sheets.is_nine_patch_layer(last)
		for i, layer in ipairs(background_layers) do
			if framed and i == #background_layers then shade() end
			draw_layer(display_list, layer, base, width, height, em_px, text_color, find_picture)
		end
		if not framed then shade() end
		if line then display_list:shape({ x = 0, y = 0, width = width, height = height, corner_radius = round, border = 1 }, line) end
	end
	if should_draw_outline and rule.outline_color and rule.outline_color ~= style_sheets.NONE then display_list:round_rect(0, 0, width, height, round, 0, 2, resolve_color(rule.outline_color, text_color)) end
end

-- The kinds that decide while they are drawn whether the pointer is over them, because nothing inside of them can be pressed.
local HOVER_DRAWN_KINDS = { link = true, button = true, field = true, item = true, check = true, box = true, one_of = true, range = true, summary = true }
--: is(HOVER_DRAWN_KINDS, Map(String, Boolean))
-- The kinds that always show the focus. The others only show it while the user is using the keyboard.
local ALWAYS_SHOWS_FOCUS = { field = true, item = true }
--: is(ALWAYS_SHOWS_FOCUS, Map(String, Boolean))
-- The kinds that decide while they are drawn whether they have the focus, because it changes with each key press.
local FOCUS_DRAWN_KINDS = { field = true, row = true, item = true }
--: is(FOCUS_DRAWN_KINDS, Map(String, Boolean))
-- The kinds that can't have the focus themselves, but can contain elements that have it.
local CONTAINER_KINDS = { group = true, table = true, plane = true, cell = true, dialog = true, unfold = true, choices = true }
--: is(CONTAINER_KINDS, Map(String, Boolean))
-- The kinds that contain other elements, over which the outline must be drawn.
local OUTLINE_ABOVE_CONTENT_KINDS = { top = true, page = true, group = true, table = true, plane = true, row = true, cell = true, dialog = true, unfold = true, choices = true, menu = true, picture = true, check = true }
--: is(OUTLINE_ABOVE_CONTENT_KINDS, Map(String, Boolean))

-- Tells cached layouts apart by their number of overlays.
local OVERLAY_COUNT_SUFFIXES = { "", " 1", " 2" }
--: is(OVERLAY_COUNT_SUFFIXES, List(String))
-- Makes its only child as large as the element that it covers.
local FILL_LAYOUT = {
	measure_intrinsic_widths = function() return 0, 0 end,
	place_children = function(children, room)
		local width, height, child = room.width, room.height or 0, children.get_child(1)
		child:measure(width, height)
		child:set_position(0, 0)
		return width, height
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
	local user_preferences, state, rtl, pictures = options.user_preferences, options.interaction_state, options.user_preferences.is_right_to_left, options.find_picture or find_no_picture
	-- The unit of lengths in style sheets is the size of the user's text.
	local em = user_preferences.em_px or user_preferences.get_text_style(16).size
	local dresses, inks, styles, halos = {}, {}, {}, {}
	--: is(halos, Map(String, display_lists.Halo))
	--: is(dresses, Map(style_sheets.StyleSheet, PreparedStyleSheet))
	--: is(inks, Map(String, InheritedTextStyle))
	--: is(styles, Map(String, { base = text_layouts.TextStyle, style = text_layouts.TextStyle }))

	-- Returns the same object for the same values, because other caches compare it by identity.
	local function get_text_halo(halo)
		--: is(halo, style_sheets.TextHalo)
		--: returns(Optional(display_lists.Halo))
		if halo.width_em <= 0 then return nil end
		local name = halo.color.value .. " " .. halo.width_em
		local cached_halo = halos[name] or { color = halo.color.value, width_em = halo.width_em }
		--: is(cached_halo, display_lists.Halo)
		halos[name] = cached_halo
		return cached_halo
	end

	local function get_inherited_text_style(size, color, weight, align, halo)
		--: is(halo, Optional(display_lists.Halo))
		--: is(size, Number)
		--: is(color, style_sheets.Color)
		--: is(weight, Number)
		--: is(align, String)
		--: returns(InheritedTextStyle)
		local name = size .. " " .. color.value .. " " .. weight .. " " .. align .. (halo and " " .. halo.color .. " " .. halo.width_em or "")
		local inherited_style = inks[name] or { font_size_rem = size, text_color = color, font_weight = weight, text_align = align, text_halo = halo }
		--: is(inherited_style, InheritedTextStyle)
		inks[name] = inherited_style
		return inherited_style
	end

	local function derive_text_style(inherited_style, rule)
		--: is(inherited_style, InheritedTextStyle)
		--: is(rule, style_sheets.StyleRule)
		--: returns(InheritedTextStyle)
		if not rule.font_size_rem and not rule.text_color and not rule.text_align and not rule.font_weight and not rule.text_halo then return inherited_style end
		local color, halo = rule.text_color, inherited_style.text_halo
		if rule.text_halo then halo = get_text_halo(rule.text_halo) end
		return get_inherited_text_style(rule.font_size_rem or inherited_style.font_size_rem, color and color ~= style_sheets.INK and color or inherited_style.text_color, rule.font_weight or inherited_style.font_weight, rule.text_align or inherited_style.text_align, halo)
	end

	-- Whether text is aligned to the left or right depends on the direction of the page and not on the language of the text.
	-- font_family, tab_width, should_indent_wrapped_lines: as in page_description.FieldElement.
	local function get_layout_text_style(inherited_style, letters, tab, hangs)
		--: is(inherited_style, InheritedTextStyle)
		--: is(letters, Optional(String))
		--: is(tab, Optional(Number))
		--: is(hangs, Optional(Boolean))
		--: returns(text_layouts.TextStyle)
		local align = inherited_style.text_align == "center" and "center" or (inherited_style.text_align == "end") == rtl and "left" or "right"
		local name = inherited_style.font_size_rem .. " " .. inherited_style.font_weight .. " " .. align .. " " .. (tab or "") .. " " .. (letters or "") .. (hangs and " hangs" or "")
		local lettered = user_preferences.find_text_style_in_font
		local base = letters and lettered and lettered(inherited_style.font_size_rem * 16, letters) or user_preferences.get_text_style(inherited_style.font_size_rem * 16, inherited_style.font_weight)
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
		local prepared_style_sheet = dresses[sheet]
		if prepared_style_sheet then return prepared_style_sheet end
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

	-- Returns the style of an element kind with a rule. The properties of the rule take precedence over those of the kind.
	local function get_element_style(prepared_style_sheet, kind, style_rule)
		--: is(prepared_style_sheet, PreparedStyleSheet)
		--: is(kind, String)
		--: is(style_rule, Optional(style_sheets.StyleRule))
		--: returns(ElementStyle)
		local all_worn = prepared_style_sheet.element_styles_by_kind
		if not all_worn[kind] then all_worn[kind] = {} end
		local by = all_worn[kind]
		local element_style = by[style_rule or NONE]
		if element_style then return element_style end
		local under, over = prepared_style_sheet.style_sheet[kind] or kind == "draft" and style_sheets.DRAFT or nil, style_rule
		local usual = style_sheets.create_default_focus_style(kind, under, over)
		if usual then
			local when = {}
			--: is(when, List(style_sheets.ConditionalStyle))
			for i, w in ipairs(over and over.conditional_styles or {}) do when[i] = w end
			table.insert(when, usual.condition_index, usual.conditional_style)
			over = style_sheets.merge_rules(over, nil)
			over.name, over.conditional_styles = style_rule and style_rule.name, when
		end
		local rule = style_sheets.merge_rules(under, over)
		style_sheets.validate_rule(kind, rule)
		local conditions, name = {}, style_rule and style_rule.name or under and kind
		--: is(conditions, List(StyleCondition))
		local plain, full = style_sheets.get_declarations(rule), OUTLINE_ABOVE_CONTENT_KINDS[kind] == true
		local plate, front, rings, boxed = affects_background(plain), plain.foreground_layers ~= nil, plain.outline_color ~= nil, affects_box(plain)
		local felt = prepared_style_sheet.tracks_pointer_by_style_name[name or kind] == true or prepared_style_sheet.tracks_pointer_by_style_name[kind] == true
		for i, w in ipairs(rule.conditional_styles or {}) do
			local pointer, alone = w.is_hovered or w.is_pressed, HOVER_DRAWN_KINDS[kind] == true
			-- Drawings don't know the state of the elements inside.
			local fluid = not w.ancestor_style_name and not (w.is_focused and CONTAINER_KINDS[kind]) and (pointer and alone or w.is_focused and not pointer) and (not w.is_focused or FOCUS_DRAWN_KINDS[kind] or alone) and not affects_more_than_background(w, rule)
			conditions[i] = { conditional_style = w, is_resolved_when_drawn = fluid or false }
			plate, front, rings, boxed = plate or affects_background(w), front or w.foreground_layers ~= nil, rings or w.outline_color ~= nil, boxed or affects_box(w)
			if pointer and not w.ancestor_style_name then felt = true end
		end
		local always = ALWAYS_SHOWS_FOCUS[kind] == true
		local rules = { rule = rule, conditions = conditions, resolved_styles_by_mask = {} }
		--: is(rules, ConditionalStyleRule)
		-- args: the met conditions, the conditions that are met if the pointer or the focus is there, and the text color.
		local function rule_at(args, status)
			--: is(args, List(Number))
			--: is(status, elements.DrawingStatus)
			--: returns(style_sheets.StyleRule)
			local mask, may = args[1] or 0, args[2] or 0
			if may > 0 then
				for i, condition in ipairs(conditions) do
					local conditional_style = condition.conditional_style
					if is_bit_set(may, i) and (not conditional_style.is_hovered or status.is_hovered) and (not conditional_style.is_pressed or status.is_pressed)
						and (not conditional_style.is_focused or status.is_focused and (always or status.is_focused_by_keyboard)) then
						mask = mask + 2 ^ (i - 1)
					end
				end
			end
			return resolve_rule(rules, mask, em).rule
		end
		-- args[4]: 1 if the outline is drawn separately, above the content.
		local function draw(list, w, h, args, status) draw_background(list, rule_at(args, status), w, h, em, args[3] or 0, pictures, args[4] ~= 1) end
		--: is(draw, elements.DrawFunction)
		-- args[4]: 1 if the element itself can have the focus.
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
				if border > 0 then offset_drawing.draw_with_offset(list, inside, border, border) end
			end
		end
		--: is(draw_over, elements.DrawFunction)
		local worn = { conditional_rule = rules, style_name = name, has_background = plate, has_foreground = front, has_outline = rings, is_outline_above_content = full or front, needs_box = boxed, is_hover_tracked = felt,
			has_custom_focus_style = usual == nil, draw_background = draw, draw_outline = draw_ring, draw_foreground = draw_over }
		--: is(worn, ElementStyle)
		by[style_rule or NONE] = worn
		return worn
	end

	-- Returns whether an element or an element around it meets a condition. pointer: also check the conditions for the pointer and the
	-- focus.
	local function does_context_meet_condition(conditional_style, style_context, pointer)
		--: is(conditional_style, style_sheets.ConditionalStyle)
		--: is(style_context, StyleContext)
		--: is(pointer, Boolean)
		--: returns(Boolean)
		if conditional_style.is_selected_or_checked and not style_context.is_selected_or_checked or conditional_style.is_open and not style_context.is_open or conditional_style.is_disabled and not style_context.is_disabled or conditional_style.state_name and not contains(style_context.state_names, conditional_style.state_name) then return false end
		if not pointer then return true end
		if conditional_style.is_hovered and not state:is_hovered(style_context.path) or conditional_style.is_pressed and not state:is_pressed(style_context.path) then return false end
		if not conditional_style.is_focused then return true end
		if CONTAINER_KINDS[style_context.element_kind] then return state:has_focus_within(style_context.path) end
		local active, by_key = state:is_focused(style_context.path)
		return active and (by_key or ALWAYS_SHOWS_FOCUS[style_context.element_kind] == true)
	end
	local function is_condition_met(conditional_style, style_context, pointer)
		--: is(conditional_style, style_sheets.ConditionalStyle)
		--: is(style_context, StyleContext)
		--: is(pointer, Boolean)
		--: returns(Boolean)
		if conditional_style.page_width_below_rem and not state:is_narrower_than(conditional_style.page_width_below_rem * em) or conditional_style.page_width_from_rem and state:is_narrower_than(conditional_style.page_width_from_rem * em) or conditional_style.prefers_dark_colors and not user_preferences.prefers_dark_colors
			or conditional_style.prefers_reduced_motion and not user_preferences.prefers_reduced_motion or conditional_style.has_no_hover and not user_preferences.has_no_hover then return false end
		if not conditional_style.ancestor_style_name then return does_context_meet_condition(conditional_style, style_context, pointer) end
		local parent_context, met = style_context.parent_context, false
		while parent_context and not met do
			met = (parent_context.style_name == conditional_style.ancestor_style_name or parent_context.element_kind == conditional_style.ancestor_style_name) and does_context_meet_condition(conditional_style, parent_context, pointer)
			parent_context = parent_context.parent_context
		end
		return met
	end

	-- Returns the met conditions as a bit mask, and those that are met if the pointer or the focus is there as another one.
	local function evaluate_conditions(element_style, style_context)
		--: is(element_style, ElementStyle)
		--: is(style_context, StyleContext)
		--: returns(Number, Number)
		local mask, may = 0, 0
		for i, condition in ipairs(element_style.conditional_rule.conditions) do
			if is_condition_met(condition.conditional_style, style_context, not condition.is_resolved_when_drawn) then
				if condition.is_resolved_when_drawn then may = may + 2 ^ (i - 1) else mask = mask + 2 ^ (i - 1) end
			end
		end
		return mask, may
	end

	local function get_resolved_rule(element_style, mask)
		--: is(element_style, ElementStyle)
		--: is(mask, Number)
		--: returns(style_sheets.StyleRule)
		return resolve_rule(element_style.conditional_rule, mask, em).rule
	end

	-- Returns a cached layout for these children, or creates it.
	local function get_cached_layout(resolved_style, names, more, bar, make, size)
		--: is(resolved_style, ResolvedStyle)
		--: is(names, List(String))
		--: is(more, String)
		--: is(bar, Optional(scroll_bars.ScrollBarState))
		--: is(make, Function({}, { elements.LayoutManager }))
		--: is(size, Optional(ComputeContentSizeFunction))
		--: returns(elements.LayoutManager)
		for _, box in ipairs(resolved_style.cached_layouts) do
			if box.variant_key == more and box.scroll_bar_state == bar and box.compute_content_size == size and same_names(box.child_style_names, names) then return box.layout_manager end
		end
		local made = make()
		resolved_style.cached_layouts[#resolved_style.cached_layouts + 1] = { child_style_names = names, variant_key = more, scroll_bar_state = bar, compute_content_size = size, layout_manager = made }
		return made
	end

	-- Returns how many drawings are above the content. ring: whether the element can have the focus itself. full: whether the content would
	-- cover the outline.
	local function count_overlays(element_style, ring, full)
		--: is(element_style, ElementStyle)
		--: is(ring, Boolean)
		--: is(full, Boolean)
		--: returns(Number)
		return (element_style.has_foreground and 1 or 0) + ((ring or element_style.has_outline and (full or element_style.is_outline_above_content)) and 1 or 0)
	end
	local function add_decorations(element_style, mask, may, inherited_style, ring, children, full)
		--: is(element_style, ElementStyle)
		--: is(mask, Number)
		--: is(may, Number)
		--: is(inherited_style, InheritedTextStyle)
		--: is(ring, Boolean)
		--: is(children, List(elements.Element))
		--: is(full, Boolean)
		--: returns()
		local apart = ring or element_style.has_outline and (full or element_style.is_outline_above_content)
		if element_style.has_background then
			table.insert(children, 1, { discriminator = "drawing", width = 0, height = 0, draw = element_style.draw_background, draw_arguments = { mask, may, inherited_style.text_color.value, apart and 1 or 0 } })
		end
		if apart then
			children[#children + 1] = { discriminator = "drawing", width = 0, height = 0, draw = element_style.draw_outline, draw_arguments = { mask, may, inherited_style.text_color.value, ring and 1 or 0 } }
		end
		if element_style.has_foreground then
			-- The content is also drawn as a picture of its own, so draw this last.
			children[#children + 1] = { discriminator = "group", layout_manager = FILL_LAYOUT, is_drawn_last = true, children = {
				{ discriminator = "drawing", width = 0, height = 0, draw = element_style.draw_foreground, draw_arguments = { mask, may, inherited_style.text_color.value } } } }
		end
	end

	-- Returns an element with a box around children. ink: the text properties for the content.
	local function create_box(element_style, mask, may, inherited_style, d)
		--: is(element_style, ElementStyle)
		--: is(mask, Number)
		--: is(may, Number)
		--: is(inherited_style, InheritedTextStyle)
		--: is(d, BoxOptions)
		--: returns(elements.Element)
		local now, own, middle, ring, full = resolve_rule(element_style.conditional_rule, mask, em), d.intrinsic_widths, d.is_vertically_centered == true, d.is_focusable == true, d.has_opaque_content == true
		local rule = now.rule
		local above = count_overlays(element_style, ring, full)
		-- The widths depend on other style rules, so there can be several layouts for the same names.
		local arranged = get_cached_layout(now, d.child_style_names, (own and table.concat(own, " ") .. (middle and " m" or "") or middle and "m" or d.should_keep_content_height and "s" or "") .. (OVERLAY_COUNT_SUFFIXES[above + 1] or ""), nil, function()
			return create_box_layout(rule, d.child_style_names, { em_px = em, is_right_to_left = rtl, has_background = element_style.has_background, overlay_count = above, is_vertically_centered = middle, should_keep_content_height = d.should_keep_content_height, intrinsic_widths = own, reserved_width = d.reserved_width })
		end)
		add_decorations(element_style, mask, may, inherited_style, ring, d.children, full)
		return { discriminator = "group", key = d.key, control = d.control, layout_manager = arranged, children = d.children, is_merged_with_inner_control = d.is_merged_with_inner_control, is_hover_tracked = element_style.is_hover_tracked, overlay = d.overlay,
			min_width_px = now.min_width_px or d.min_width_px or own and max(own[1] or 0, now.empty_width_px), empty_width_px = now.empty_width_px, clip_border = rule.max_height_rem and now.clip_border, effects = get_group_effects(now, d.is_blending_isolated, d.backdrop), is_drawn_last = d.is_drawn_last }
	end

	local function create_scrolling_box(element_style, mask, may, inherited_style, d)
		--: is(element_style, ElementStyle)
		--: is(mask, Number)
		--: is(may, Number)
		--: is(inherited_style, InheritedTextStyle)
		--: is(d, ScrollingBoxOptions)
		--: returns(elements.Element)
		local now, own, ring = resolve_rule(element_style.conditional_rule, mask, em), d.intrinsic_widths, d.is_focusable == true
		local rule, bar, horizontal_scrolling = now.rule, d.scroll_bar_state, d.horizontal_scrolling
		-- The layout reads the scroll bar and the content size, so each combination needs its own.
		local arranged = get_cached_layout(now, NO_STYLE_NAMES, (own and table.concat(own, " ") or "") .. (d.bottom_scroll_bar_thumb and " below" or "") .. (OVERLAY_COUNT_SUFFIXES[count_overlays(element_style, ring, false) + 1] or ""), bar, function()
			local shape = { em_px = em, is_right_to_left = rtl, has_background = element_style.has_background, overlay_count = count_overlays(element_style, ring, false), is_vertically_centered = false, intrinsic_widths = own }
			--: is(shape, BoxStructure)
			if horizontal_scrolling then return create_two_way_scrolling_box_layout(rule, shape, d, horizontal_scrolling.compute_content_size) end
			return create_scrolling_box_layout(rule, bar, shape, d)
		end, horizontal_scrolling and horizontal_scrolling.compute_content_size)
		local children = { d.scrolling_view, d.scroll_bar_thumb, horizontal_scrolling and horizontal_scrolling.scroll_bar_thumb or d.bottom_scroll_bar_thumb }
		--: is(children, List(elements.Element))
		add_decorations(element_style, mask, may, inherited_style, ring, children, false)
		children[#children + 1] = d.popup_element
		return { discriminator = "group", key = d.key, control = d.control, layout_manager = arranged, children = children, is_merged_with_inner_control = d.is_merged_with_inner_control, is_hover_tracked = element_style.is_hover_tracked, overlay = d.overlay,
			-- As in a page, scrolling content can be as narrow as the available space.
			min_width_px = now.min_width_px or max(own and own[1] or 0, now.empty_width_px), empty_width_px = now.empty_width_px, clip_border = now.clip_border, effects = get_group_effects(now, d.is_blending_isolated, nil) }
	end

	local SHARP = {}
	--: is(SHARP, List(Number))
	-- A picture with this size in logical pixels. draw_picture: receives the corner radii as arguments, in the format of draw.shape, or
	-- nothing if the corners aren't rounded.
	--: PictureBoxOptions = { key = String, control = Optional(controls.ControlProperties), width = Number, height = Number, draw_picture = elements.DrawFunction }
	local function create_picture_box(element_style, mask, may, inherited_style, d)
		--: is(element_style, ElementStyle)
		--: is(mask, Number)
		--: is(may, Number)
		--: is(inherited_style, InheritedTextStyle)
		--: is(d, PictureBoxOptions)
		--: returns(elements.Element)
		local now = resolve_rule(element_style.conditional_rule, mask, em)
		local arranged = get_cached_layout(now, NO_STYLE_NAMES, "picture " .. d.width .. " " .. d.height, nil, function()
			return create_picture_layout(now.rule, d.width, d.height, { em_px = em, is_right_to_left = rtl, has_background = element_style.has_background, overlay_count = count_overlays(element_style, false, false), is_vertically_centered = false, intrinsic_widths = nil })
		end)
		local round, children = (now.rule.corner_radius_rem or 0) * em, { { discriminator = "drawing", width = 0, height = 0, draw = d.draw_picture, draw_arguments = SHARP } }
		--: is(children, List(elements.Element))
		if round > 0 then
			local box_metrics = compute_box_metrics(now.rule, em, nil)
			local left, right = max(0, round - (rtl and box_metrics.end_inset or box_metrics.start_inset)), max(0, round - (rtl and box_metrics.start_inset or box_metrics.end_inset))
			local top, bottom = max(0, round - box_metrics.top_inset), max(0, round - box_metrics.bottom_inset)
			children[1] = { discriminator = "drawing", width = 0, height = 0, draw = d.draw_picture, draw_arguments = { left, top, right, top, right, bottom, left, bottom } }
		end
		add_decorations(element_style, mask, may, inherited_style, false, children, false)
		return { discriminator = "group", key = d.key, control = d.control, layout_manager = arranged, children = children, is_hover_tracked = element_style.is_hover_tracked, clip_border = now.rule.max_height_rem and now.clip_border, effects = now.group_effects,
			min_width_px = now.min_width_px or now.empty_width_px, empty_width_px = now.empty_width_px }
	end

	-- Returns a square element. size: in logical pixels. drawing: its content.
	local function create_square_box(element_style, mask, may, inherited_style, size, drawing)
		--: is(element_style, ElementStyle)
		--: is(mask, Number)
		--: is(may, Number)
		--: is(inherited_style, InheritedTextStyle)
		--: is(size, Number)
		--: is(drawing, elements.Element)
		--: returns(elements.Element)
		local now = resolve_rule(element_style.conditional_rule, mask, em)
		local arranged = get_cached_layout(now, NO_STYLE_NAMES, "square " .. size, nil, function()
			return create_square_layout(now.rule, size, { em_px = em, is_right_to_left = rtl, has_background = element_style.has_background, overlay_count = count_overlays(element_style, false, false), is_vertically_centered = false, intrinsic_widths = nil })
		end)
		local children = { drawing }
		--: is(children, List(elements.Element))
		add_decorations(element_style, mask, may, inherited_style, false, children, false)
		local box_metrics = compute_box_metrics(now.rule, em, nil)
		return { discriminator = "group", layout_manager = arranged, children = children, is_hover_tracked = element_style.is_hover_tracked, effects = now.group_effects,
			-- Never make it narrower.
			min_width_px = max(box_metrics.min_width, min(box_metrics.max_width, size)) }
	end

	-- Returns the layout for the main area of a page. Its children are the background if there is one, the view, its scroll bar, and the
	-- overlays.
	local function get_main_area_layout(element_style, mask)
		--: is(element_style, ElementStyle)
		--: is(mask, Number)
		--: returns(elements.LayoutManager)
		local now = resolve_rule(element_style.conditional_rule, mask, em)
		return get_cached_layout(now, NO_STYLE_NAMES, "main", nil, function()
			return create_main_area_layout(now.rule, { em_px = em, is_right_to_left = rtl, has_background = element_style.has_background, overlay_count = count_overlays(element_style, false, false), is_vertically_centered = false, intrinsic_widths = nil })
		end)
	end

	-- Returns the main area of a page. children: the view and its scroll bar.
	local function create_main_area(element_style, mask, may, inherited_style, key, children, layout_manager)
		--: is(element_style, ElementStyle)
		--: is(mask, Number)
		--: is(may, Number)
		--: is(inherited_style, InheritedTextStyle)
		--: is(key, String)
		--: is(children, List(elements.Element))
		--: is(layout_manager, elements.LayoutManager)
		--: returns(elements.Element)
		add_decorations(element_style, mask, may, inherited_style, false, children, false)
		return { discriminator = "group", key = key, layout_manager = layout_manager, children = children, is_hover_tracked = element_style.is_hover_tracked, effects = resolve_rule(element_style.conditional_rule, mask, em).group_effects }
	end

	local function create_text_element(words, inherited_style, key, control, letters)
		--: is(words, String)
		--: is(inherited_style, InheritedTextStyle)
		--: is(key, Optional(String)); is(letters, Optional(String))
		--: is(control, Optional(controls.ControlProperties))
		--: returns(elements.Element)
		return { discriminator = "text", key = key, control = control, text = words, style = get_layout_text_style(inherited_style, letters), color = inherited_style.text_color.value, text_halo = inherited_style.text_halo, should_fill_width = true }
	end

	local styler = { em_px = em, prepare_style_sheet = prepare_style_sheet, get_element_style = get_element_style, evaluate_conditions = evaluate_conditions, get_resolved_rule = get_resolved_rule, create_box = create_box, create_scrolling_box = create_scrolling_box, get_inherited_text_style = get_inherited_text_style, derive_text_style = derive_text_style, get_layout_text_style = get_layout_text_style,
		create_text_element = create_text_element, find_picture = pictures, create_picture_box = create_picture_box, create_square_box = create_square_box, get_main_area_layout = get_main_area_layout, create_main_area = create_main_area } --: is(styler, WindowStyler)
	return styler
end

return M
