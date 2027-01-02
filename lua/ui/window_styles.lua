-- Applies style sheets (ui.style_sheets) in a window: evaluates conditions, computes the sizes of boxes, and draws their backgrounds and
-- foregrounds. It only knows the kinds of elements, and ui.window_renderer creates the elements. ui.style_sheet_css does the same for
-- pages, in CSS.
local scroll_bars = require("ui.bar")
local display_lists = require("draw.display_list")
local controls = require("ui.control")
local elements = require("ui.elements")
local object_fit = require("ui.object_fit")
local layout_styles = require("ui.layout_styles")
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
--: is_data_type(WindowStylerOptions)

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
--: is_data_type(HorizontalScrolling)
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
	local new_resolved_style = { rule = rule, cached_layouts = {}, group_effects = create_group_effects(rule, em_px), clip_border = clip, empty_width_px = bare, min_width_px = rule.min_width_rem and max(rule.min_width_rem * em_px, bare) }
	--: is(new_resolved_style, ResolvedStyle)
	conditional_rule.resolved_styles_by_mask[mask] = new_resolved_style
	return new_resolved_style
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
		local background = children.get_child(1)
		background:measure(width, height)
		background:set_position(0, 0)
	end
	for i = children.count - box_structure.overlay_count + 1, children.count do
		local overlay = children.get_child(i)
		overlay:measure(width, height)
		overlay:set_position(0, 0)
	end
end

-- Returns the layout for a box with padding, a border, a background and overlays.
local function create_box_layout(rule, child_style_names, box_structure)
	--: is(rule, style_sheets.StyleRule)
	--: is(child_style_names, List(String))
	--: is(box_structure, BoxStructure)
	--: returns(elements.LayoutManager)
	local em, is_right_to_left, background_count, intrinsic_widths, decoration_count = box_structure.em_px, box_structure.is_right_to_left, box_structure.has_background and 1 or 0, box_structure.intrinsic_widths, (box_structure.has_background and 1 or 0) + box_structure.overlay_count
	local box_metrics = compute_box_metrics(rule, em, intrinsic_widths)
	local start_inset, end_inset, top_inset, bottom_inset, min_width, max_width, min_height, max_height = box_metrics.start_inset, box_metrics.end_inset, box_metrics.top_inset, box_metrics.bottom_inset, box_metrics.min_width, box_metrics.max_width, box_metrics.min_height, box_metrics.max_height
	local left_inset = is_right_to_left and end_inset or start_inset
	-- A single child doesn't need a layout of its own.
	local layout = rule.layout and #child_style_names > 0 and layout_styles.get_layout(rule.layout) or #child_style_names > 0 and layout_styles.DEFAULT_LAYOUT or nil

	local function create_layout_children(children, content_width)
		--: is(children, elements.LayoutChildren)
		--: is(content_width, Number)
		--: returns(layout_interface.LayoutChildren)
		local child_widths = {}
		--: is(child_widths, List(Number))
		local layout_children = { count = children.count - decoration_count, style_names = child_style_names,
			get_intrinsic_widths = function(i)
				local a, b = children.get_child(background_count + i):measure_intrinsic_widths()
				return a / em, b / em
			end,
			get_min_and_empty_width = function(i)
				local a, bare = children.get_child(background_count + i):get_min_and_empty_width()
				return a and a / em, bare / em
			end,
			measure_height = function(i, width)
				local child_width, child_height = children.get_child(background_count + i):measure(width * em, nil)
				child_widths[i] = child_width
				return child_height / em
			end,
			place_child = function(i, x, y, width, height)
				local child = children.get_child(background_count + i)
				if height then child_widths[i] = child:measure(width * em, height * em) end
				child:set_position(left_inset + (is_right_to_left and content_width - x * em - (child_widths[i] or 0) or x * em), top_inset + y * em)
			end }
		--: is(layout_children, layout_interface.LayoutChildren)
		return layout_children
	end

	local horizontal_insets = start_inset + end_inset
	local limits = { min_width = rule.min_width_rem and (min_width - horizontal_insets) / em, max_width = rule.max_width_rem and (max_width - horizontal_insets) / em }
	--: is(limits, layout_interface.ContainerWidthLimits)
	local arrangement = {
		measure_intrinsic_widths = function(children)
			local a, b = 0, 0
			if intrinsic_widths then a, b = intrinsic_widths[1] or 0, intrinsic_widths[2] or 0 else
				if layout then
					a, b = layout.compute_intrinsic_widths(create_layout_children(children, 0), limits)
					a, b = a * em, b * em
				elseif children.count > decoration_count then a, b = children.get_child(background_count + 1):measure_intrinsic_widths() end
				a, b = a + start_inset + end_inset, b + start_inset + end_inset
			end
			a = max(min_width, min(max_width, a))
			return a, max(a, min(max_width, b))
		end,
		place_children = function(children, available_space)
			local width = max(min_width, min(max_width, available_space.width), start_inset + end_inset + (box_structure.reserved_width or 0))
			local inner_width, height = max(0, width - start_inset - end_inset), max(min_height, min(max_height, available_space.height or 0))
			local inner_height, content_height = max(0, height - top_inset - bottom_inset), 0
			if layout then
				content_height = layout.place_children({ width = inner_width / em, height = not box_structure.should_keep_content_height and inner_height > 0 and inner_height / em or nil }, create_layout_children(children, inner_width)) * em
			elseif children.count > decoration_count then
				local child = children.get_child(background_count + 1)
				local child_width, child_height = child:measure(inner_width, not box_structure.is_vertically_centered and available_space.height and inner_height or nil)
				child:set_position(is_right_to_left and left_inset + inner_width - child_width or left_inset, top_inset + (box_structure.is_vertically_centered and max(0, inner_height - child_height) / 2 or 0))
				content_height = child_height
			end
			height = max(min_height, min(max_height, max(height, content_height + top_inset + bottom_inset)), top_inset + bottom_inset)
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
	local background_count, intrinsic_widths, has_side_padding, default_height = box_structure.has_background and 1 or 0, box_structure.intrinsic_widths, options.has_side_padding, options.default_height
	local box_metrics = compute_box_metrics(rule, box_structure.em_px, intrinsic_widths)
	local border, most_h = box_metrics.border_width, rule.max_height_rem and box_metrics.max_height or options.max_height or huge
	local start_inset, end_inset = has_side_padding and box_metrics.start_inset or border, has_side_padding and box_metrics.end_inset or border
	local arrangement = {
		measure_intrinsic_widths = function(children)
			local a, b = 0, 0
			if intrinsic_widths then a, b = intrinsic_widths[1] or 0, intrinsic_widths[2] or 0 else
				a, b = children.get_child(background_count + 1):measure_intrinsic_widths()
				a, b = a + start_inset + end_inset, b + start_inset + end_inset
			end
			a = max(box_metrics.min_width, min(box_metrics.max_width, a))
			return a, max(a, min(box_metrics.max_width, b))
		end,
		place_children = function(children, available_space)
			local width, view, thumb = max(box_metrics.min_width, min(box_metrics.max_width, available_space.width), start_inset + end_inset), children.get_child(background_count + 1), children.get_child(background_count + 2)
			if options.is_limited_to_available_width then width = min(width, available_space.width) end
			local requested_height = default_height or available_space.height
			local height = requested_height and max(box_metrics.min_height, min(most_h, requested_height)) or max(box_metrics.min_height, most_h)
			local inner_width, bottom_bar_height = max(0, width - start_inset - end_inset), options.bottom_scroll_bar_thumb and SCROLL_BAR_WIDTH_PX or 0
			local inner_height = max(0, height - 2 * border - bottom_bar_height)
			local height_limit, content_height = inner_height < huge and inner_height or nil, 0 --: is(height_limit, Optional(Number))
			local function measure_content(has_scroll_bar)
				--: is(has_scroll_bar, Boolean)
				--: returns(Boolean)
				local _, measured_height = view:measure(has_scroll_bar and inner_width - SCROLL_BAR_WIDTH_PX or inner_width, height_limit)
				content_height = measured_height
				return scroll_bar_state.visible_end - scroll_bar_state.visible_start < 1 and inner_width > SCROLL_BAR_WIDTH_PX
			end
			-- Start with the previous result. In a different width the text has a different height, and a view at its end would scroll to
			-- the end of that.
			local had_scroll_bar = scroll_bar_state.visible_end - scroll_bar_state.visible_start < 1 and inner_width > SCROLL_BAR_WIDTH_PX
			local needs_scroll_bar = measure_content(had_scroll_bar)
			if needs_scroll_bar ~= had_scroll_bar then
				local still_needs_scroll_bar = measure_content(needs_scroll_bar)
				if still_needs_scroll_bar and not needs_scroll_bar then
					measure_content(true)
					needs_scroll_bar = true
				end
			end
			if not requested_height then height = max(box_metrics.min_height, content_height + 2 * border + bottom_bar_height) end
			view:set_position(box_structure.is_right_to_left and end_inset + (needs_scroll_bar and SCROLL_BAR_WIDTH_PX or 0) or start_inset, border)
			if needs_scroll_bar then
				thumb:measure(SCROLL_BAR_WIDTH_PX, height - 2 * border - bottom_bar_height)
				thumb:set_position(box_structure.is_right_to_left and border or width - border - SCROLL_BAR_WIDTH_PX, border)
			else thumb:set_position(0, -huge) end
			if options.bottom_scroll_bar_thumb then
				local horizontal_scroll_bar, visible_width = children.get_child(background_count + 3), needs_scroll_bar and inner_width - SCROLL_BAR_WIDTH_PX or inner_width
				horizontal_scroll_bar:measure(visible_width, SCROLL_BAR_WIDTH_PX)
				horizontal_scroll_bar:set_position(box_structure.is_right_to_left and width - start_inset - visible_width or start_inset, height - border - SCROLL_BAR_WIDTH_PX)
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
	local background_count, intrinsic_widths, default_height, box_metrics = box_structure.has_background and 1 or 0, box_structure.intrinsic_widths, options.default_height, compute_box_metrics(rule, box_structure.em_px, box_structure.intrinsic_widths)
	local border, lies_over = box_metrics.border_width, options.horizontal_scrolling ~= nil and options.horizontal_scrolling.has_overlaid_scroll_bars == true
	local arrangement = {
		measure_intrinsic_widths = function()
			-- The width that a plane wants doesn't include its border.
			local a = max(box_metrics.min_width, min(box_metrics.max_width, intrinsic_widths and intrinsic_widths[1] or 0))
			return a, max(a, min(box_metrics.max_width, (intrinsic_widths and intrinsic_widths[2] or 0) + 2 * border))
		end,
		place_children = function(children, available_space)
			local width, view, vertical_scroll_bar, horizontal_scroll_bar = max(box_metrics.min_width, min(box_metrics.max_width, available_space.width), 2 * border), children.get_child(background_count + 1), children.get_child(background_count + 2), children.get_child(background_count + 3)
			local height = max(box_metrics.min_height, min(box_metrics.max_height, default_height or available_space.height or 0), 2 * border)
			local inner_width, inner_height = width - 2 * border, height - 2 * border
			-- Each scroll bar takes up space, so one can make the other necessary.
			local vertical_bar_width, horizontal_bar_height = 0, 0
			if lies_over then
				local content_width, content_height = compute_content_size(inner_width, inner_height)
				vertical_bar_width, horizontal_bar_height = content_height > inner_height + 0.5 and inner_width > SCROLL_BAR_WIDTH_PX and SCROLL_BAR_WIDTH_PX or 0, content_width > inner_width + 0.5 and inner_height > SCROLL_BAR_WIDTH_PX and SCROLL_BAR_WIDTH_PX or 0
			else for _ = 1, 2 do
				local _, content_height = compute_content_size(max(0, inner_width - vertical_bar_width), max(0, inner_height - horizontal_bar_height))
				if content_height > inner_height - horizontal_bar_height + 0.01 and inner_width > SCROLL_BAR_WIDTH_PX then vertical_bar_width = SCROLL_BAR_WIDTH_PX end
				local content_width = compute_content_size(max(0, inner_width - vertical_bar_width), max(0, inner_height - horizontal_bar_height))
				if content_width > inner_width - vertical_bar_width + 0.01 and inner_height > SCROLL_BAR_WIDTH_PX then horizontal_bar_height = SCROLL_BAR_WIDTH_PX end
			end end
			if lies_over then
				view:measure(inner_width, inner_height)
				view:set_position(border, border)
			else
				view:measure(inner_width - vertical_bar_width, inner_height - horizontal_bar_height)
				view:set_position(border + (box_structure.is_right_to_left and vertical_bar_width or 0), border)
			end
			if vertical_bar_width > 0 then
				vertical_scroll_bar:measure(SCROLL_BAR_WIDTH_PX, inner_height - horizontal_bar_height)
				vertical_scroll_bar:set_position(box_structure.is_right_to_left and border or width - border - SCROLL_BAR_WIDTH_PX, border)
			else vertical_scroll_bar:set_position(0, -huge) end
			if horizontal_bar_height > 0 then
				horizontal_scroll_bar:measure(inner_width - vertical_bar_width, SCROLL_BAR_WIDTH_PX)
				horizontal_scroll_bar:set_position(border + (box_structure.is_right_to_left and vertical_bar_width or 0), height - border - SCROLL_BAR_WIDTH_PX)
			else horizontal_scroll_bar:set_position(0, -huge) end
			place_decorations(children, width, height, box_structure)
			return width, height
		end,
	}
	--: is(arrangement, elements.LayoutManager)
	return arrangement
end

-- Returns the size of a picture within limits for its width and height. Keeps its aspect ratio as far as the limits allow (CSS 2.2, 10.4).
local function constrain_picture_size(width, height, min_width, max_width, min_height, max_height)
	--: is(width, Number)
	--: is(height, Number)
	--: is(min_width, Number)
	--: is(max_width, Number)
	--: is(min_height, Number)
	--: is(max_height, Number)
	--: returns(Number, Number)
	max_width, max_height = max(min_width, max_width), max(min_height, max_height)
	if width > max_width and height > max_height then
		if max_width / width <= max_height / height then return max_width, max(min_height, max_width * height / width) end
		return max(min_width, max_height * width / height), max_height
	elseif width < min_width and height < min_height then
		if min_width / width <= min_height / height then return min(max_width, min_height * width / height), min_height end
		return min_width, min(max_height, min_width * height / width)
	elseif width > max_width then return max_width, max(min_height, min(max_height, max_width * height / width))
	elseif width < min_width then return min_width, max(min_height, min(max_height, min_width * height / width))
	elseif height > max_height then return max(min_width, min(max_width, max_height * width / height)), max_height
	elseif height < min_height then return max(min_width, min(max_width, min_height * width / height)), min_height end
	return width, height
end

-- Returns the layout for a picture with this size in logical pixels. It's never wider than the available space.
local function create_picture_layout(rule, picture_width, picture_height, box_structure)
	--: is(rule, style_sheets.StyleRule)
	--: is(picture_width, Number)
	--: is(picture_height, Number)
	--: is(box_structure, BoxStructure)
	--: returns(elements.LayoutManager)
	local box_metrics, background_count = compute_box_metrics(rule, box_structure.em_px, nil), box_structure.has_background and 1 or 0
	local horizontal_insets, vertical_insets = box_metrics.start_inset + box_metrics.end_inset, box_metrics.top_inset + box_metrics.bottom_inset
	local function compute_picture_size(available_width)
		--: is(available_width, Number)
		--: returns(Number, Number)
		return constrain_picture_size(picture_width, picture_height, max(0, box_metrics.min_width - horizontal_insets), max(0, min(box_metrics.max_width, available_width) - horizontal_insets), max(0, box_metrics.min_height - vertical_insets), max(0, box_metrics.max_height - vertical_insets))
	end
	local arrangement = {
		measure_intrinsic_widths = function()
			local width = compute_picture_size(huge)
			return max(box_metrics.min_width, horizontal_insets), width + horizontal_insets
		end,
		place_children = function(children, available_space)
			local width, height = compute_picture_size(available_space.width)
			local picture = children.get_child(background_count + 1)
			picture:measure(width, height)
			picture:set_position(box_structure.is_right_to_left and box_metrics.end_inset or box_metrics.start_inset, box_metrics.top_inset)
			place_decorations(children, width + horizontal_insets, height + vertical_insets, box_structure)
			return width + horizontal_insets, height + vertical_insets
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
	local box_metrics, background_count = compute_box_metrics(rule, box_structure.em_px, nil), box_structure.has_background and 1 or 0
	local width, height = max(box_metrics.min_width, min(box_metrics.max_width, size)), max(box_metrics.min_height, min(box_metrics.max_height, size))
	local arrangement = {
		measure_intrinsic_widths = function() return width, width end,
		place_children = function(children)
			local content = children.get_child(background_count + 1)
			content:measure(max(0, width - 2 * box_metrics.border_width), max(0, height - 2 * box_metrics.border_width))
			content:set_position(box_metrics.border_width, box_metrics.border_width)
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
	local box_metrics, background_count = compute_box_metrics(rule, box_structure.em_px, nil), box_structure.has_background and 1 or 0
	local start_inset, end_inset = box_metrics.start_inset, box_metrics.end_inset
	local arrangement = {
		measure_intrinsic_widths = function() return SCROLL_BAR_WIDTH_PX + start_inset + end_inset, SCROLL_BAR_WIDTH_PX + start_inset + end_inset end,
		place_children = function(children, available_space)
			local view_width, available_height = available_space.width - SCROLL_BAR_WIDTH_PX, available_space.height or 0
			local width = max(box_metrics.min_width, min(box_metrics.max_width, view_width))
			local view, bar, x = children.get_child(background_count + 1), children.get_child(background_count + 2), box_structure.is_right_to_left and SCROLL_BAR_WIDTH_PX + view_width - width or 0
			view:measure(max(0, width - start_inset - end_inset), max(0, available_height - 2 * box_metrics.border_width))
			local content = view:get_content_height()
			local height = max(box_metrics.min_height, content and content + 2 * box_metrics.border_width or available_height)
			if background_count == 1 then
				children.get_child(1):measure(width, height)
				children.get_child(1):set_position(x, 0)
			end
			view:set_position(x + (box_structure.is_right_to_left and end_inset or start_inset), box_metrics.border_width)
			bar:measure(SCROLL_BAR_WIDTH_PX, available_height)
			bar:set_position(box_structure.is_right_to_left and 0 or view_width, 0)
			for i = children.count - box_structure.overlay_count + 1, children.count do
				local overlay = children.get_child(i)
				overlay:measure(width, height)
				overlay:set_position(x, 0)
			end
			return available_space.width, available_height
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
	local points = {}
	--: is(points, paints.ColorStops)
	for i, gradient_stop in ipairs(gradient_stops) do points[i] = { gradient_stop.offset, resolve_color(gradient_stop.color, text_color) } end
	return points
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
	local fit_mode, natural_width, natural_height = layer.fit_mode, layer.natural_size and layer.natural_size[1] or image.width, layer.natural_size and layer.natural_size[2] or image.height
	local scale = layer.image_width_rem and layer.image_width_rem * em_px / natural_width or layer.scale or 1
	if object_fit.is_nine_patch(fit_mode) then
		local slice_insets, border_widths = {}, {}
		--: is(slice_insets, List(Number)); is(border_widths, List(Number))
		for i, inset in ipairs(layer.slice_insets_px or {}) do
			-- The image can have a lower resolution than the size of the picture.
			slice_insets[i], border_widths[i] = floor(inset * (i % 2 == 0 and image.width / natural_width or image.height / natural_height) + 0.5), inset * scale
		end
		for i, side in ipairs(layer.border_widths_rem or {}) do border_widths[i] = side * em_px end
		return display_list:shape({ x = 0, y = 0, width = box_width, height = box_height }, { discriminator = "image", image = image, x = 0, y = 0, width = box_width, height = box_height, nine_slice_insets = slice_insets, nine_slice_border_widths = border_widths, is_tiled = fit_mode == "tiled_nine_patch" })
	end
	local x, y, width, height = object_fit.compute_image_rect(fit_mode, natural_width, natural_height, box_width, box_height, scale)
	local paint = { discriminator = "image", image = image, x = x, y = y, width = width, height = height, is_tiled = object_fit.is_tiled(fit_mode) or nil }
	--: is(paint, paints.Paint)
	if fit_mode ~= "fit" and fit_mode ~= "center" then return display_list:shape(painted_shape, paint) end
	-- The picture ends here, but its last pixels continue to the edge.
	local picture_list = display_lists.new()
	picture_list:shape({ x = x, y = y, width = width, height = height }, paint)
	display_list:group(picture_list, { clip_shape = painted_shape })
end

-- Returns a shape that is smaller by a distance on each side.
local function inset_shape(shape, distance)
	--: is(shape, shapes.FilledShape)
	--: is(distance, Number)
	--: returns(shapes.Shape)
	local inset_box = shapes.inset_box(shape, distance)
	return { x = inset_box.x, y = inset_box.y, width = inset_box.width, height = inset_box.height, corners = inset_box.corners }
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
	local shadow_box = shapes.inset_box({ x = x, y = y, width = width, height = height, corner_radius = corner_radius, blur = blur }, -spread)
	if (shadow_box.width or 0) <= 0 or (shadow_box.height or 0) <= 0 then return end
	display_list:shape({ x = shadow_box.x, y = shadow_box.y, width = shadow_box.width, height = shadow_box.height, corners = shadow_box.corners, blur = blur, hole = is_below_opaque_box and shapes.inset_box(box, 1) or box },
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
	local corner_radius, border_width = (rule.corner_radius_rem or 0) * em_px, rule.border_color and 1 or 0
	local fill, line, background_layers, shadows = rule.background_color and resolve_color(rule.background_color, text_color), rule.border_color and resolve_color(rule.border_color, text_color), rule.background_layers or {}, rule.shadows or {}
	local is_below_opaque_box = fill ~= nil and is_opaque(fill) and (not line or is_opaque(line))
	for _, shadow in ipairs(shadows) do
		if not shadow.is_inset then draw_shadow(display_list, shadow, width, height, corner_radius, border_width, em_px, text_color, is_below_opaque_box) end
	end
	local has_inset_shadow = false
	for _, shadow in ipairs(shadows) do has_inset_shadow = has_inset_shadow or shadow.is_inset == true end
	if #background_layers == 0 and not has_inset_shadow then
		if fill or line then display_list:round_rect(0, 0, width, height, corner_radius, fill or 0, border_width, line or 0) end
	else
		local box = { x = 0, y = 0, width = width, height = height, corner_radius = corner_radius }
		--: is(box, shapes.Shape)
		-- An opaque border covers the edge of the background.
		local base = line and is_opaque(line) and inset_shape(box, 0.5) or box
		if fill then display_list:shape(base, fill) end
		local function shade()
			for _, shadow in ipairs(shadows) do
				if shadow.is_inset then draw_shadow(display_list, shadow, width, height, corner_radius, border_width, em_px, text_color, false) end
			end
		end
		-- A nine-patch picture replaces the border, so the inner shadow is below it.
		local bottom_layer = background_layers[#background_layers]
		local framed = bottom_layer ~= nil and style_sheets.is_nine_patch_layer(bottom_layer)
		for i, layer in ipairs(background_layers) do
			if framed and i == #background_layers then shade() end
			draw_layer(display_list, layer, base, width, height, em_px, text_color, find_picture)
		end
		if not framed then shade() end
		if line then display_list:shape({ x = 0, y = 0, width = width, height = height, corner_radius = corner_radius, border = 1 }, line) end
	end
	if should_draw_outline and rule.outline_color and rule.outline_color ~= style_sheets.NONE then display_list:round_rect(0, 0, width, height, corner_radius, 0, 2, resolve_color(rule.outline_color, text_color)) end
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
	place_children = function(children, available_space)
		local width, height, child = available_space.width, available_space.height or 0, children.get_child(1)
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
	for _, known_name in ipairs(names or NO_STYLE_NAMES) do
		if known_name == name then return true end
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
	local user_preferences, state, is_right_to_left, pictures = options.user_preferences, options.interaction_state, options.user_preferences.is_right_to_left, options.find_picture or find_no_picture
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
	local function get_layout_text_style(inherited_style, font_family, tab_width, should_indent_wrapped_lines)
		--: is(inherited_style, InheritedTextStyle)
		--: is(font_family, Optional(String))
		--: is(tab_width, Optional(Number))
		--: is(should_indent_wrapped_lines, Optional(Boolean))
		--: returns(text_layouts.TextStyle)
		local align = inherited_style.text_align == "center" and "center" or (inherited_style.text_align == "end") == is_right_to_left and "left" or "right"
		local name = inherited_style.font_size_rem .. " " .. inherited_style.font_weight .. " " .. align .. " " .. (tab_width or "") .. " " .. (font_family or "") .. (should_indent_wrapped_lines and " hangs" or "")
		local find_text_style_in_font = user_preferences.find_text_style_in_font
		local base = font_family and find_text_style_in_font and find_text_style_in_font(inherited_style.font_size_rem * 16, font_family) or user_preferences.get_text_style(inherited_style.font_size_rem * 16, inherited_style.font_weight)
		local cached_style = styles[name]
		if cached_style and cached_style.base == base then return cached_style.style end
		local style = { fonts = base.fonts, size = base.size, alignment = align, direction = base.direction, language = base.language, tab_spaces = tab_width, should_indent_wrapped_lines = should_indent_wrapped_lines }
		--: is(style, text_layouts.TextStyle)
		styles[name] = { base = base, style = style }
		return style
	end

	local function prepare_style_sheet(sheet)
		--: is(sheet, style_sheets.StyleSheet)
		--: returns(PreparedStyleSheet)
		local prepared_style_sheet = dresses[sheet]
		if prepared_style_sheet then return prepared_style_sheet end
		local tracks_pointer_by_style_name, element_styles_by_kind = {}, {}
		--: is(tracks_pointer_by_style_name, Map(String, Boolean))
		--: is(element_styles_by_kind, Map(String, Map(style_sheets.StyleRule, ElementStyle)))
		local has_blend_modes = false
		for _, rule in pairs(style_sheets.create_style_sheet(sheet)) do
			has_blend_modes = has_blend_modes or rule.blend_mode ~= nil
			for _, conditional_style in ipairs(rule.conditional_styles or {}) do
				has_blend_modes = has_blend_modes or conditional_style.blend_mode ~= nil
				if conditional_style.ancestor_style_name then tracks_pointer_by_style_name[conditional_style.ancestor_style_name] = tracks_pointer_by_style_name[conditional_style.ancestor_style_name] or conditional_style.is_hovered or conditional_style.is_pressed or false end
			end
		end
		local new_style_sheet = { style_sheet = sheet, tracks_pointer_by_style_name = tracks_pointer_by_style_name, element_styles_by_kind = element_styles_by_kind, has_blend_modes = has_blend_modes }
		--: is(new_style_sheet, PreparedStyleSheet)
		dresses[sheet] = new_style_sheet
		return new_style_sheet
	end

	-- Returns the style of an element kind with a rule. The properties of the rule take precedence over those of the kind.
	local function get_element_style(prepared_style_sheet, kind, style_rule)
		--: is(prepared_style_sheet, PreparedStyleSheet)
		--: is(kind, String)
		--: is(style_rule, Optional(style_sheets.StyleRule))
		--: returns(ElementStyle)
		local element_styles_by_kind = prepared_style_sheet.element_styles_by_kind
		if not element_styles_by_kind[kind] then element_styles_by_kind[kind] = {} end
		local element_styles_by_rule = element_styles_by_kind[kind]
		local element_style = element_styles_by_rule[style_rule or NONE]
		if element_style then return element_style end
		local kind_rule, merged_rule = prepared_style_sheet.style_sheet[kind] or kind == "draft" and style_sheets.DRAFT or nil, style_rule
		local default_focus_style = style_sheets.create_default_focus_style(kind, kind_rule, merged_rule)
		if default_focus_style then
			local conditional_styles = {}
			--: is(conditional_styles, List(style_sheets.ConditionalStyle))
			for i, conditional_style in ipairs(merged_rule and merged_rule.conditional_styles or {}) do conditional_styles[i] = conditional_style end
			table.insert(conditional_styles, default_focus_style.condition_index, default_focus_style.conditional_style)
			merged_rule = style_sheets.merge_rules(merged_rule, nil)
			merged_rule.name, merged_rule.conditional_styles = style_rule and style_rule.name, conditional_styles
		end
		local rule = style_sheets.merge_rules(kind_rule, merged_rule)
		style_sheets.validate_rule(kind, rule)
		local conditions, name = {}, style_rule and style_rule.name or kind_rule and kind
		--: is(conditions, List(StyleCondition))
		local declarations, is_outline_above_content = style_sheets.get_declarations(rule), OUTLINE_ABOVE_CONTENT_KINDS[kind] == true
		local has_background, has_foreground, has_outline, needs_box = affects_background(declarations), declarations.foreground_layers ~= nil, declarations.outline_color ~= nil, affects_box(declarations)
		local is_hover_tracked = prepared_style_sheet.tracks_pointer_by_style_name[name or kind] == true or prepared_style_sheet.tracks_pointer_by_style_name[kind] == true
		for i, conditional_style in ipairs(rule.conditional_styles or {}) do
			local depends_on_pointer, is_hover_drawn = conditional_style.is_hovered or conditional_style.is_pressed, HOVER_DRAWN_KINDS[kind] == true
			-- Drawings don't know the state of the elements inside.
			local is_resolved_when_drawn = not conditional_style.ancestor_style_name and not (conditional_style.is_focused and CONTAINER_KINDS[kind]) and (depends_on_pointer and is_hover_drawn or conditional_style.is_focused and not depends_on_pointer) and (not conditional_style.is_focused or FOCUS_DRAWN_KINDS[kind] or is_hover_drawn) and not affects_more_than_background(conditional_style, rule)
			conditions[i] = { conditional_style = conditional_style, is_resolved_when_drawn = is_resolved_when_drawn or false }
			has_background, has_foreground, has_outline, needs_box = has_background or affects_background(conditional_style), has_foreground or conditional_style.foreground_layers ~= nil, has_outline or conditional_style.outline_color ~= nil, needs_box or affects_box(conditional_style)
			if depends_on_pointer and not conditional_style.ancestor_style_name then is_hover_tracked = true end
		end
		local always_shows_focus = ALWAYS_SHOWS_FOCUS[kind] == true
		local conditional_rule = { rule = rule, conditions = conditions, resolved_styles_by_mask = {} }
		--: is(conditional_rule, ConditionalStyleRule)
		-- args: the met conditions, the conditions that are met if the pointer or the focus is there, and the text color.
		local function resolve_rule_when_drawn(args, status)
			--: is(args, List(Number))
			--: is(status, elements.DrawingStatus)
			--: returns(style_sheets.StyleRule)
			local active_conditions, deferred_conditions = args[1] or 0, args[2] or 0
			if deferred_conditions > 0 then
				for i, condition in ipairs(conditions) do
					local conditional_style = condition.conditional_style
					if is_bit_set(deferred_conditions, i) and (not conditional_style.is_hovered or status.is_hovered) and (not conditional_style.is_pressed or status.is_pressed)
						and (not conditional_style.is_focused or status.is_focused and (always_shows_focus or status.is_focused_by_keyboard)) then
						active_conditions = active_conditions + 2 ^ (i - 1)
					end
				end
			end
			return resolve_rule(conditional_rule, active_conditions, em).rule
		end
		-- args[4]: 1 if the outline is drawn separately, above the content.
		local function draw(display_list, width, height, args, status) draw_background(display_list, resolve_rule_when_drawn(args, status), width, height, em, args[3] or 0, pictures, args[4] ~= 1) end
		--: is(draw, elements.DrawFunction)
		-- args[4]: 1 if the element itself can have the focus.
		local function draw_outline(display_list, width, height, args, status)
			local resolved_rule = resolve_rule_when_drawn(args, status)
			local outline_color = resolved_rule.outline_color or args[4] == 1 and status.is_focused and status.is_focused_by_keyboard and style_sheets.INK or nil
			if outline_color and outline_color ~= style_sheets.NONE then display_list:round_rect(0, 0, width, height, (resolved_rule.corner_radius_rem or 0) * em, 0, 2, resolve_color(outline_color, args[3] or 0)) end
		end
		--: is(draw_outline, elements.DrawFunction)
		local function draw_foreground(display_list, width, height, args, status)
			local resolved_rule, text_color = resolve_rule_when_drawn(args, status), args[3] or 0
			local corner_radius = (resolved_rule.corner_radius_rem or 0) * em
			local foreground_layers = resolved_rule.foreground_layers
			if foreground_layers then
				local border_width = resolved_rule.border_color and 1 or 0
				local inner_list, inner_width, inner_height = border_width == 0 and display_list or display_lists.new(), max(0, width - 2 * border_width), max(0, height - 2 * border_width)
				for _, layer in ipairs(foreground_layers) do
					draw_layer(inner_list, layer, { x = 0, y = 0, width = inner_width, height = inner_height, corner_radius = corner_radius }, inner_width, inner_height, em, text_color, pictures)
				end
				if border_width > 0 then offset_drawing.draw_with_offset(display_list, inner_list, border_width, border_width) end
			end
		end
		--: is(draw_foreground, elements.DrawFunction)
		local new_element_style = { conditional_rule = conditional_rule, style_name = name, has_background = has_background, has_foreground = has_foreground, has_outline = has_outline, is_outline_above_content = is_outline_above_content or has_foreground, needs_box = needs_box, is_hover_tracked = is_hover_tracked,
			has_custom_focus_style = default_focus_style == nil, draw_background = draw, draw_outline = draw_outline, draw_foreground = draw_foreground }
		--: is(new_element_style, ElementStyle)
		element_styles_by_rule[style_rule or NONE] = new_element_style
		return new_element_style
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
		local is_focused, is_focused_by_keyboard = state:is_focused(style_context.path)
		return is_focused and (is_focused_by_keyboard or ALWAYS_SHOWS_FOCUS[style_context.element_kind] == true)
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
		local active_conditions, deferred_conditions = 0, 0
		for i, condition in ipairs(element_style.conditional_rule.conditions) do
			if is_condition_met(condition.conditional_style, style_context, not condition.is_resolved_when_drawn) then
				if condition.is_resolved_when_drawn then deferred_conditions = deferred_conditions + 2 ^ (i - 1) else active_conditions = active_conditions + 2 ^ (i - 1) end
			end
		end
		return active_conditions, deferred_conditions
	end

	local function get_resolved_rule(element_style, active_conditions)
		--: is(element_style, ElementStyle)
		--: is(active_conditions, Number)
		--: returns(style_sheets.StyleRule)
		return resolve_rule(element_style.conditional_rule, active_conditions, em).rule
	end

	-- Returns a cached layout for these children, or creates it.
	local function get_cached_layout(resolved_style, child_style_names, variant_key, scroll_bar_state, create_layout, compute_content_size)
		--: is(resolved_style, ResolvedStyle)
		--: is(child_style_names, List(String))
		--: is(variant_key, String)
		--: is(scroll_bar_state, Optional(scroll_bars.ScrollBarState))
		--: is(create_layout, Function({}, { elements.LayoutManager }))
		--: is(compute_content_size, Optional(ComputeContentSizeFunction))
		--: returns(elements.LayoutManager)
		for _, cached_layout in ipairs(resolved_style.cached_layouts) do
			if cached_layout.variant_key == variant_key and cached_layout.scroll_bar_state == scroll_bar_state and cached_layout.compute_content_size == compute_content_size and same_names(cached_layout.child_style_names, child_style_names) then return cached_layout.layout_manager end
		end
		local new_layout = create_layout()
		resolved_style.cached_layouts[#resolved_style.cached_layouts + 1] = { child_style_names = child_style_names, variant_key = variant_key, scroll_bar_state = scroll_bar_state, compute_content_size = compute_content_size, layout_manager = new_layout }
		return new_layout
	end

	-- Returns how many drawings are above the content. is_focusable: whether the element can have the focus itself.
	-- has_opaque_content: whether the content would cover the outline.
	local function count_overlays(element_style, is_focusable, has_opaque_content)
		--: is(element_style, ElementStyle)
		--: is(is_focusable, Boolean)
		--: is(has_opaque_content, Boolean)
		--: returns(Number)
		return (element_style.has_foreground and 1 or 0) + ((is_focusable or element_style.has_outline and (has_opaque_content or element_style.is_outline_above_content)) and 1 or 0)
	end
	local function add_decorations(element_style, active_conditions, deferred_conditions, inherited_style, is_focusable, children, has_opaque_content)
		--: is(element_style, ElementStyle)
		--: is(active_conditions, Number)
		--: is(deferred_conditions, Number)
		--: is(inherited_style, InheritedTextStyle)
		--: is(is_focusable, Boolean)
		--: is(children, List(elements.Element))
		--: is(has_opaque_content, Boolean)
		--: returns()
		local has_separate_outline = is_focusable or element_style.has_outline and (has_opaque_content or element_style.is_outline_above_content)
		if element_style.has_background then
			table.insert(children, 1, { discriminator = "drawing", width = 0, height = 0, draw = element_style.draw_background, draw_arguments = { active_conditions, deferred_conditions, inherited_style.text_color.value, has_separate_outline and 1 or 0 } })
		end
		if has_separate_outline then
			children[#children + 1] = { discriminator = "drawing", width = 0, height = 0, draw = element_style.draw_outline, draw_arguments = { active_conditions, deferred_conditions, inherited_style.text_color.value, is_focusable and 1 or 0 } }
		end
		if element_style.has_foreground then
			-- The content is also drawn as a picture of its own, so draw this last.
			children[#children + 1] = { discriminator = "group", layout_manager = FILL_LAYOUT, is_drawn_last = true, children = {
				{ discriminator = "drawing", width = 0, height = 0, draw = element_style.draw_foreground, draw_arguments = { active_conditions, deferred_conditions, inherited_style.text_color.value } } } }
		end
	end

	-- Returns an element with a box around children. inherited_style: the text properties for the content.
	local function create_box(element_style, active_conditions, deferred_conditions, inherited_style, box_options)
		--: is(element_style, ElementStyle)
		--: is(active_conditions, Number)
		--: is(deferred_conditions, Number)
		--: is(inherited_style, InheritedTextStyle)
		--: is(box_options, BoxOptions)
		--: returns(elements.Element)
		local resolved_style, intrinsic_widths, is_vertically_centered, is_focusable, has_opaque_content = resolve_rule(element_style.conditional_rule, active_conditions, em), box_options.intrinsic_widths, box_options.is_vertically_centered == true, box_options.is_focusable == true, box_options.has_opaque_content == true
		local rule = resolved_style.rule
		local overlay_count = count_overlays(element_style, is_focusable, has_opaque_content)
		-- The widths depend on other style rules, so there can be several layouts for the same names.
		local layout_manager = get_cached_layout(resolved_style, box_options.child_style_names, (intrinsic_widths and table.concat(intrinsic_widths, " ") .. (is_vertically_centered and " m" or "") or is_vertically_centered and "m" or box_options.should_keep_content_height and "s" or "") .. (OVERLAY_COUNT_SUFFIXES[overlay_count + 1] or ""), nil, function()
			return create_box_layout(rule, box_options.child_style_names, { em_px = em, is_right_to_left = is_right_to_left, has_background = element_style.has_background, overlay_count = overlay_count, is_vertically_centered = is_vertically_centered, should_keep_content_height = box_options.should_keep_content_height, intrinsic_widths = intrinsic_widths, reserved_width = box_options.reserved_width })
		end)
		add_decorations(element_style, active_conditions, deferred_conditions, inherited_style, is_focusable, box_options.children, has_opaque_content)
		return { discriminator = "group", key = box_options.key, control = box_options.control, layout_manager = layout_manager, children = box_options.children, is_merged_with_inner_control = box_options.is_merged_with_inner_control, is_hover_tracked = element_style.is_hover_tracked, overlay = box_options.overlay,
			min_width_px = resolved_style.min_width_px or box_options.min_width_px or intrinsic_widths and max(intrinsic_widths[1] or 0, resolved_style.empty_width_px), empty_width_px = resolved_style.empty_width_px, clip_border = rule.max_height_rem and resolved_style.clip_border, effects = get_group_effects(resolved_style, box_options.is_blending_isolated, box_options.backdrop), is_drawn_last = box_options.is_drawn_last }
	end

	local function create_scrolling_box(element_style, active_conditions, deferred_conditions, inherited_style, box_options)
		--: is(element_style, ElementStyle)
		--: is(active_conditions, Number)
		--: is(deferred_conditions, Number)
		--: is(inherited_style, InheritedTextStyle)
		--: is(box_options, ScrollingBoxOptions)
		--: returns(elements.Element)
		local resolved_style, intrinsic_widths, is_focusable = resolve_rule(element_style.conditional_rule, active_conditions, em), box_options.intrinsic_widths, box_options.is_focusable == true
		local rule, scroll_bar_state, horizontal_scrolling = resolved_style.rule, box_options.scroll_bar_state, box_options.horizontal_scrolling
		-- The layout reads the scroll bar and the content size, so each combination needs its own.
		local layout_manager = get_cached_layout(resolved_style, NO_STYLE_NAMES, (intrinsic_widths and table.concat(intrinsic_widths, " ") or "") .. (box_options.bottom_scroll_bar_thumb and " below" or "") .. (OVERLAY_COUNT_SUFFIXES[count_overlays(element_style, is_focusable, false) + 1] or ""), scroll_bar_state, function()
			local box_structure = { em_px = em, is_right_to_left = is_right_to_left, has_background = element_style.has_background, overlay_count = count_overlays(element_style, is_focusable, false), is_vertically_centered = false, intrinsic_widths = intrinsic_widths }
			--: is(box_structure, BoxStructure)
			if horizontal_scrolling then return create_two_way_scrolling_box_layout(rule, box_structure, box_options, horizontal_scrolling.compute_content_size) end
			return create_scrolling_box_layout(rule, scroll_bar_state, box_structure, box_options)
		end, horizontal_scrolling and horizontal_scrolling.compute_content_size)
		local children = { box_options.scrolling_view, box_options.scroll_bar_thumb, horizontal_scrolling and horizontal_scrolling.scroll_bar_thumb or box_options.bottom_scroll_bar_thumb }
		--: is(children, List(elements.Element))
		add_decorations(element_style, active_conditions, deferred_conditions, inherited_style, is_focusable, children, false)
		children[#children + 1] = box_options.popup_element
		return { discriminator = "group", key = box_options.key, control = box_options.control, layout_manager = layout_manager, children = children, is_merged_with_inner_control = box_options.is_merged_with_inner_control, is_hover_tracked = element_style.is_hover_tracked, overlay = box_options.overlay,
			-- As in a page, scrolling content can be as narrow as the available space.
			min_width_px = resolved_style.min_width_px or max(intrinsic_widths and intrinsic_widths[1] or 0, resolved_style.empty_width_px), empty_width_px = resolved_style.empty_width_px, clip_border = resolved_style.clip_border, effects = get_group_effects(resolved_style, box_options.is_blending_isolated, nil) }
	end

	local SHARP = {}
	--: is(SHARP, List(Number))
	-- A picture with this size in logical pixels. draw_picture: receives the corner radii as arguments, in the format of draw.shape, or
	-- nothing if the corners aren't rounded.
	--: PictureBoxOptions = { key = String, control = Optional(controls.ControlProperties), width = Number, height = Number, draw_picture = elements.DrawFunction }
	--: is_data_type(PictureBoxOptions)
	local function create_picture_box(element_style, active_conditions, deferred_conditions, inherited_style, box_options)
		--: is(element_style, ElementStyle)
		--: is(active_conditions, Number)
		--: is(deferred_conditions, Number)
		--: is(inherited_style, InheritedTextStyle)
		--: is(box_options, PictureBoxOptions)
		--: returns(elements.Element)
		local resolved_style = resolve_rule(element_style.conditional_rule, active_conditions, em)
		local layout_manager = get_cached_layout(resolved_style, NO_STYLE_NAMES, "picture " .. box_options.width .. " " .. box_options.height, nil, function()
			return create_picture_layout(resolved_style.rule, box_options.width, box_options.height, { em_px = em, is_right_to_left = is_right_to_left, has_background = element_style.has_background, overlay_count = count_overlays(element_style, false, false), is_vertically_centered = false, intrinsic_widths = nil })
		end)
		local corner_radius, children = (resolved_style.rule.corner_radius_rem or 0) * em, { { discriminator = "drawing", width = 0, height = 0, draw = box_options.draw_picture, draw_arguments = SHARP } }
		--: is(children, List(elements.Element))
		if corner_radius > 0 then
			local box_metrics = compute_box_metrics(resolved_style.rule, em, nil)
			local left_radius, right_radius = max(0, corner_radius - (is_right_to_left and box_metrics.end_inset or box_metrics.start_inset)), max(0, corner_radius - (is_right_to_left and box_metrics.start_inset or box_metrics.end_inset))
			local top_radius, bottom_radius = max(0, corner_radius - box_metrics.top_inset), max(0, corner_radius - box_metrics.bottom_inset)
			children[1] = { discriminator = "drawing", width = 0, height = 0, draw = box_options.draw_picture, draw_arguments = { left_radius, top_radius, right_radius, top_radius, right_radius, bottom_radius, left_radius, bottom_radius } }
		end
		add_decorations(element_style, active_conditions, deferred_conditions, inherited_style, false, children, false)
		return { discriminator = "group", key = box_options.key, control = box_options.control, layout_manager = layout_manager, children = children, is_hover_tracked = element_style.is_hover_tracked, clip_border = resolved_style.rule.max_height_rem and resolved_style.clip_border, effects = resolved_style.group_effects,
			min_width_px = resolved_style.min_width_px or resolved_style.empty_width_px, empty_width_px = resolved_style.empty_width_px }
	end

	-- Returns a square element. size: in logical pixels. drawing: its content.
	local function create_square_box(element_style, active_conditions, deferred_conditions, inherited_style, size, drawing)
		--: is(element_style, ElementStyle)
		--: is(active_conditions, Number)
		--: is(deferred_conditions, Number)
		--: is(inherited_style, InheritedTextStyle)
		--: is(size, Number)
		--: is(drawing, elements.Element)
		--: returns(elements.Element)
		local resolved_style = resolve_rule(element_style.conditional_rule, active_conditions, em)
		local layout_manager = get_cached_layout(resolved_style, NO_STYLE_NAMES, "square " .. size, nil, function()
			return create_square_layout(resolved_style.rule, size, { em_px = em, is_right_to_left = is_right_to_left, has_background = element_style.has_background, overlay_count = count_overlays(element_style, false, false), is_vertically_centered = false, intrinsic_widths = nil })
		end)
		local children = { drawing }
		--: is(children, List(elements.Element))
		add_decorations(element_style, active_conditions, deferred_conditions, inherited_style, false, children, false)
		local box_metrics = compute_box_metrics(resolved_style.rule, em, nil)
		return { discriminator = "group", layout_manager = layout_manager, children = children, is_hover_tracked = element_style.is_hover_tracked, effects = resolved_style.group_effects,
			-- Never make it narrower.
			min_width_px = max(box_metrics.min_width, min(box_metrics.max_width, size)) }
	end

	-- Returns the layout for the main area of a page. Its children are the background if there is one, the view, its scroll bar, and the
	-- overlays.
	local function get_main_area_layout(element_style, active_conditions)
		--: is(element_style, ElementStyle)
		--: is(active_conditions, Number)
		--: returns(elements.LayoutManager)
		local resolved_style = resolve_rule(element_style.conditional_rule, active_conditions, em)
		return get_cached_layout(resolved_style, NO_STYLE_NAMES, "main", nil, function()
			return create_main_area_layout(resolved_style.rule, { em_px = em, is_right_to_left = is_right_to_left, has_background = element_style.has_background, overlay_count = count_overlays(element_style, false, false), is_vertically_centered = false, intrinsic_widths = nil })
		end)
	end

	-- Returns the main area of a page. children: the view and its scroll bar.
	local function create_main_area(element_style, active_conditions, deferred_conditions, inherited_style, key, children, layout_manager)
		--: is(element_style, ElementStyle)
		--: is(active_conditions, Number)
		--: is(deferred_conditions, Number)
		--: is(inherited_style, InheritedTextStyle)
		--: is(key, String)
		--: is(children, List(elements.Element))
		--: is(layout_manager, elements.LayoutManager)
		--: returns(elements.Element)
		add_decorations(element_style, active_conditions, deferred_conditions, inherited_style, false, children, false)
		return { discriminator = "group", key = key, layout_manager = layout_manager, children = children, is_hover_tracked = element_style.is_hover_tracked, effects = resolve_rule(element_style.conditional_rule, active_conditions, em).group_effects }
	end

	local function create_text_element(text, inherited_style, key, control, font_family)
		--: is(text, String)
		--: is(inherited_style, InheritedTextStyle)
		--: is(key, Optional(String)); is(font_family, Optional(String))
		--: is(control, Optional(controls.ControlProperties))
		--: returns(elements.Element)
		return { discriminator = "text", key = key, control = control, text = text, style = get_layout_text_style(inherited_style, font_family), color = inherited_style.text_color.value, text_halo = inherited_style.text_halo, should_fill_width = true }
	end

	local styler = { em_px = em, prepare_style_sheet = prepare_style_sheet, get_element_style = get_element_style, evaluate_conditions = evaluate_conditions, get_resolved_rule = get_resolved_rule, create_box = create_box, create_scrolling_box = create_scrolling_box, get_inherited_text_style = get_inherited_text_style, derive_text_style = derive_text_style, get_layout_text_style = get_layout_text_style,
		create_text_element = create_text_element, find_picture = pictures, create_picture_box = create_picture_box, create_square_box = create_square_box, get_main_area_layout = get_main_area_layout, create_main_area = create_main_area } --: is(styler, WindowStyler)
	return styler
end

return M
