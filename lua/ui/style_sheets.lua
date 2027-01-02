-- Style sheets: the appearance and layout of the elements of a page, as data. ui.window_styles applies them in windows, and
-- ui.style_sheet_css creates CSS from them for pages.
--
-- A rule with the name of an element kind applies to all elements of that kind. An element can name another rule, which takes precedence
-- over that one.
-- The unit of all fields that end in `_rem` is the size of the user's text, which is 16 pixels by default. As in CSS, the elements inside
-- inherit the properties of text (size, color, halo, weight, alignment), and no others.
local blend_modes = require("draw.blend")
local highlight = require("ui.highlight")
local object_fit = require("ui.object_fit")
local layout_styles = require("ui.layout_styles")
local text_operations = require("unicode.text_operations")

local M = {}

-- name: what the color is called in the CSS of a page. value: 0xAARRGGBB.
--: Color = { name = String, value = Number }
-- A soft halo around letters that makes them readable on any background. width_em: how far it extends, relative to the font size. 0 means
-- no halo.
--: TextHalo = { color = Color, width_em = Number }

-- Gradients for the background or the foreground, in the box including its border.
-- offset: from 0 to 1, in ascending order. angle_degrees: the direction, clockwise, 0 is upward. center_x, center_y, radius_x, radius_y:
-- relative to the size of the box. is_repeating: repeat the range from the first to the last stop.
-- Gradients aren't mirrored if the user reads from right to left.
--: GradientStop = { offset = Number, color = Color }
--: LinearGradient = { discriminator = "linear", angle_degrees = Number, stops = List(GradientStop), is_repeating = Optional(Boolean) }
--: RadialGradient = { discriminator = "radial", center_x = Number, center_y = Number, radius_x = Number, radius_y = Number, stops = List(GradientStop), is_repeating = Optional(Boolean) }
--: ConicGradient = { discriminator = "conic", center_x = Number, center_y = Number, angle_degrees = Number, stops = List(GradientStop) }
-- A picture as a layer. picture_name: the program provides the picture for this name. fit_mode: how it fills the box (ui.object_fit).
-- image_width_rem: its width at its original size. scale: instead of the width, how many logical pixels a pixel of the picture is, 1 by
-- default. natural_size: its width and height in its own pixels, if they differ from those of the provided picture.
-- slice_insets_px, border_widths_rem: only for nine-patch pictures, which require the former. They are the widths of the edges at the top,
-- right, bottom and left, in pixels of the picture and as displayed. By default, the edges are displayed at the same scale.
-- A nine-patch picture replaces the border, can't be combined with rounded corners, and must be the last background layer.
--: PictureLayer = {
--:   discriminator = "picture", picture_name = String, fit_mode = String, image_width_rem = Optional(Number), scale = Optional(Number),
--:   natural_size = Optional(List(Number)), slice_insets_px = Optional(List(Number)), border_widths_rem = Optional(List(Number)),
--: }
--: BackgroundLayer = OneOf(LinearGradient, RadialGradient, ConicGradient, PictureLayer)
-- blur_radius_rem: the width of the soft edge. spread_rem: how much larger than the box the shadow is. is_inset: the shadow is inside of
-- the box, below a nine-patch picture.
--: Shadow = { offset_x_rem = Number, offset_y_rem = Number, blur_radius_rem = Number, spread_rem = Optional(Number), color = Color, is_inset = Optional(Boolean) }
-- points: relative to the size of the box, with y downward.
--: RoundedRectangleShape = { discriminator = "round", corner_radius_rem = Number }
--: EllipseShape = { discriminator = "ellipse" }
--: PolygonShape = { discriminator = "points", points = List({ Number, Number }) }
--: ClipShape = OneOf(RoundedRectangleShape, EllipseShape, PolygonShape)

-- A rule of a style sheet.
--
-- element_kind: the kind of elements that the rule is for. A page only contains the CSS for rules that are used when its style sheet is
-- created. A rule with element_kind is always included, so that elements that appear later have a style.
-- should_show_all_options: only for one_of: show all options at once, each with a radio button. Can't depend on a condition.
-- layout: the arrangement of the elements inside.
-- padding_inline_rem, padding_block_rem: the padding on both sides. padding_inline_start_rem and so on: the padding on one side. The start
-- is the side where reading starts.
-- min_width_rem, max_width_rem, min_height_rem, max_height_rem: limits for the size including padding and border. Content that is higher
-- than the maximum scrolls in a group, table, plane, dialog, menu and multiline field, and is cut off in others.
-- font_weight: from 100 to 900, 400 is normal. text_align: "start", "center" or "end", based on the reading direction of the user and not
-- on the language of the text.
-- selected_text_background_color: only for fields. By default, it's derived from the text color and the halo. selected_text_outline_color:
-- a line around selected text. In pages, it's only above and below, because CSS doesn't support outlines for selected text.
-- border_color: a border of one pixel that takes up space. outline_color: an outline of two pixels that covers the edge and takes up no
-- space.
-- background_layers: above background_color, later ones above earlier ones. foreground_layers: above the content, inside of the border.
--
-- These properties apply to the element with everything inside of it:
-- opacity: from 0 to 1. rotation_degrees: clockwise around the center. scale: the zoom factor. Rotation and scale don't change the space
-- that the element takes up. blend_mode: how it's blended with what is behind it, as in draw.display_list. clip_shape: only this area is
-- visible, including shadows and border.
-- Each of them, and foreground_layers, makes the element a group: content with a blend mode is only blended with what is inside of the
-- group, and the group is above its siblings.
--: StyleRule = {
--:   name = Optional(String), element_kind = Optional(String), should_show_all_options = Optional(Boolean), layout = Optional(layout_styles.LayoutStyle),
--:   padding_inline_rem = Optional(Number), padding_block_rem = Optional(Number), padding_inline_start_rem = Optional(Number),
--:   padding_inline_end_rem = Optional(Number), padding_top_rem = Optional(Number), padding_bottom_rem = Optional(Number), min_width_rem = Optional(Number),
--:   max_width_rem = Optional(Number), min_height_rem = Optional(Number), max_height_rem = Optional(Number), font_size_rem = Optional(Number),
--:   font_weight = Optional(Number), text_color = Optional(Color), text_halo = Optional(TextHalo), selected_text_background_color = Optional(Color),
--:   selected_text_outline_color = Optional(Color), text_align = Optional(String), background_color = Optional(Color), border_color = Optional(Color),
--:   corner_radius_rem = Optional(Number), outline_color = Optional(Color), background_layers = Optional(List(BackgroundLayer)),
--:   foreground_layers = Optional(List(BackgroundLayer)), shadows = Optional(List(Shadow)), opacity = Optional(Number), rotation_degrees = Optional(Number),
--:   scale = Optional(Number), blend_mode = Optional(blend_modes.BlendMode), clip_shape = Optional(ClipShape),
--:   conditional_styles = Optional(List(ConditionalStyle)),
--: }

-- Properties that apply while all of its conditions are met. If several conditional styles apply, later ones take precedence.
-- is_hovered, is_pressed, is_selected_or_checked: also met if this is the case for an element inside.
-- is_focused: for elements that can be pressed, only met if the focus was moved there with the keyboard, as in browsers. For a group,
-- table, cell or checkbox, also met if an element inside has the focus.
-- is_open: the menu of a button, the submenu of an item, the options of a one_of, or the content of an unfold is open. Not supported for
-- dialogs, because nothing else can be used while one is open.
-- state_name: the element has this name in its state_names. A checkbox that is partly checked has "mixed".
-- ancestor_style_name: check the conditions for an ancestor with this rule or of this kind, instead of the element itself.
-- page_width_below_rem, page_width_from_rem: the page is narrower than this, or at least this wide.
-- has_no_hover: there is no pointer that can be over an element without pressing it, as on touch screens.
-- is_default_focus_style: created by create_default_focus_style().
-- Conditions for the pointer or the focus aren't supported for page and top, because these always exist.
--: ConditionalStyle = {
--:   is_hovered = Optional(Boolean), is_pressed = Optional(Boolean), is_selected_or_checked = Optional(Boolean), is_focused = Optional(Boolean),
--:   is_open = Optional(Boolean), is_disabled = Optional(Boolean), state_name = Optional(String), ancestor_style_name = Optional(String),
--:   page_width_below_rem = Optional(Number), page_width_from_rem = Optional(Number), prefers_dark_colors = Optional(Boolean), prefers_reduced_motion = Optional(Boolean),
--:   has_no_hover = Optional(Boolean), is_default_focus_style = Optional(Boolean), layout = Optional(layout_styles.LayoutStyle), padding_inline_rem = Optional(Number),
--:   padding_block_rem = Optional(Number), padding_inline_start_rem = Optional(Number), padding_inline_end_rem = Optional(Number),
--:   padding_top_rem = Optional(Number), padding_bottom_rem = Optional(Number), min_width_rem = Optional(Number), max_width_rem = Optional(Number),
--:   min_height_rem = Optional(Number), max_height_rem = Optional(Number), font_size_rem = Optional(Number), font_weight = Optional(Number),
--:   text_color = Optional(Color), text_halo = Optional(TextHalo), selected_text_background_color = Optional(Color), selected_text_outline_color = Optional(Color),
--:   text_align = Optional(String), background_color = Optional(Color), border_color = Optional(Color), corner_radius_rem = Optional(Number),
--:   outline_color = Optional(Color), background_layers = Optional(List(BackgroundLayer)), foreground_layers = Optional(List(BackgroundLayer)), shadows = Optional(List(Shadow)),
--:   opacity = Optional(Number), rotation_degrees = Optional(Number), scale = Optional(Number), blend_mode = Optional(blend_modes.BlendMode),
--:   clip_shape = Optional(ClipShape),
--: }

-- The rules by name. The names of these kinds of ui.page_description apply to all elements of the kind: page, top, heading, text, link,
-- button, field, check, one_of, range, meter, picture, unfold, group, table, row, cell, plane, mark, dialog.
-- So do those for parts of elements: box, the box of a checkbox; summary, the line of an unfold that is always visible; menu, item and
-- separator; draft, the area that the user is drawing on a plane, DRAFT by default. `choices` is used instead of one_of if
-- should_show_all_options is set.
--: StyleSheet = Map(String, StyleRule)

function M.create_color(name, argb)
	--: is(name, String)
	--: is(argb, Number)
	--: returns(Color)
	return { name = name, value = argb }
end

local HEX_DIGITS = { "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "a", "b", "c", "d", "e", "f" } --: is(HEX_DIGITS, List(String))
local VALUE_BY_HEX_DIGIT = {} --: is(VALUE_BY_HEX_DIGIT, Map(String, Number))
for i, digit in ipairs(HEX_DIGITS) do VALUE_BY_HEX_DIGIT[digit] = i - 1 end

-- Returns a color in the format of CSS: "#20242b", or "#20242b80" if it's translucent.
function M.format_hex_color(argb)
	--: is(argb, Number)
	--: returns(String)
	local text, alpha = "#", math.floor(argb / 2 ^ 24) % 256
	for _, byte in ipairs({ math.floor(argb / 2 ^ 16) % 256, math.floor(argb / 2 ^ 8) % 256, argb % 256 }) do text = text .. (HEX_DIGITS[math.floor(byte / 16) + 1] or "") .. (HEX_DIGITS[byte % 16 + 1] or "") end
	return alpha == 255 and text or text .. (HEX_DIGITS[math.floor(alpha / 16) + 1] or "") .. (HEX_DIGITS[alpha % 16 + 1] or "")
end

-- Returns the opaque color for six hexadecimal digits.
function M.parse_hex_digits(digits)
	--: is(digits, String)
	--: returns(Number)
	local argb = 255
	for digit in digits:gmatch("%x") do argb = argb * 16 + (VALUE_BY_HEX_DIGIT[text_operations.lowercase_ascii(digit)] or 0) end
	return argb
end

-- Returns the color for a text in the format of format_hex_color(), also with spaces around it or without "#", or nil for any other text.
function M.parse_hex_color(text)
	--: is(text, String)
	--: returns(Optional(Number))
	local digits, alpha_digits = text:match("^%s*#?(%x%x%x%x%x%x)(%x%x)%s*$")
	if not digits then digits = text:match("^%s*#?(%x%x%x%x%x%x)%s*$") end
	if not digits then return nil end
	-- parse_hex_digits() puts 255 before the digits, so this only keeps the last byte.
	local alpha = alpha_digits and M.parse_hex_digits(alpha_digits) % 256 or 255
	return alpha * 2 ^ 24 + M.parse_hex_digits(digits) % 2 ^ 24
end

-- Returns the background color of selected text, and the color of a line around it or nil. halo_color: the color of the halo of the text.
-- If there is one, the background of the text isn't known, so the colors are chosen to be recognizable on any background (ui.highlight).
function M.compute_selection_colors(text_color, halo_color)
	--: is(text_color, Number); is(halo_color, Optional(Number))
	--: returns(Number, Optional(Number))
	if not halo_color then return text_color % 2 ^ 24 + 0x40 * 2 ^ 24, nil end
	local highlight_colors = highlight.create_highlight(text_color, halo_color, text_color)
	return highlight_colors.background_color, highlight_colors.outline_color
end

-- INK: the text color of the element. NONE: no color.
M.INK, M.NONE = M.create_color("currentcolor", 0xff000000), M.create_color("transparent", 0)
-- A dark line inside of a light one is visible on any picture.
M.DRAFT = { name = "draft", outline_color = M.create_color("draft-line", 0xff000000), shadows = { { offset_x_rem = 0, offset_y_rem = 0, blur_radius_rem = 0, spread_rem = 0.125, color = M.create_color("draft-around", 0xffffffff) } } }
--: is(M.DRAFT, StyleRule)

-- Adds properties to a rule, and replaces those that it already has.
local function apply_declarations(rule, declarations)
	--: is(rule, StyleRule)
	--: is(declarations, ConditionalStyle)
	--: returns()
	rule.layout, rule.padding_inline_rem, rule.padding_block_rem = declarations.layout or rule.layout, declarations.padding_inline_rem or rule.padding_inline_rem, declarations.padding_block_rem or rule.padding_block_rem
	-- Padding for both sides replaces the padding of a single side.
	if declarations.padding_inline_rem then rule.padding_inline_start_rem, rule.padding_inline_end_rem = nil, nil end
	if declarations.padding_block_rem then rule.padding_top_rem, rule.padding_bottom_rem = nil, nil end
	rule.padding_inline_start_rem, rule.padding_inline_end_rem = declarations.padding_inline_start_rem or rule.padding_inline_start_rem, declarations.padding_inline_end_rem or rule.padding_inline_end_rem
	rule.padding_top_rem, rule.padding_bottom_rem = declarations.padding_top_rem or rule.padding_top_rem, declarations.padding_bottom_rem or rule.padding_bottom_rem
	rule.min_width_rem, rule.max_width_rem = declarations.min_width_rem or rule.min_width_rem, declarations.max_width_rem or rule.max_width_rem
	rule.min_height_rem, rule.max_height_rem = declarations.min_height_rem or rule.min_height_rem, declarations.max_height_rem or rule.max_height_rem
	rule.font_size_rem, rule.font_weight, rule.text_color, rule.text_align = declarations.font_size_rem or rule.font_size_rem, declarations.font_weight or rule.font_weight, declarations.text_color or rule.text_color, declarations.text_align or rule.text_align
	rule.text_halo, rule.selected_text_background_color, rule.selected_text_outline_color = declarations.text_halo or rule.text_halo, declarations.selected_text_background_color or rule.selected_text_background_color, declarations.selected_text_outline_color or rule.selected_text_outline_color
	rule.background_color, rule.border_color, rule.corner_radius_rem, rule.outline_color = declarations.background_color or rule.background_color, declarations.border_color or rule.border_color, declarations.corner_radius_rem or rule.corner_radius_rem, declarations.outline_color or rule.outline_color
	rule.background_layers, rule.foreground_layers, rule.shadows = declarations.background_layers or rule.background_layers, declarations.foreground_layers or rule.foreground_layers, declarations.shadows or rule.shadows
	rule.opacity, rule.rotation_degrees, rule.scale = declarations.opacity or rule.opacity, declarations.rotation_degrees or rule.rotation_degrees, declarations.scale or rule.scale
	rule.blend_mode, rule.clip_shape = declarations.blend_mode or rule.blend_mode, declarations.clip_shape or rule.clip_shape
end

local function get_declarations(rule)
	--: is(rule, StyleRule)
	--: returns(ConditionalStyle)
	return { layout = rule.layout, padding_inline_rem = rule.padding_inline_rem, padding_block_rem = rule.padding_block_rem, padding_inline_start_rem = rule.padding_inline_start_rem, padding_inline_end_rem = rule.padding_inline_end_rem, padding_top_rem = rule.padding_top_rem,
		padding_bottom_rem = rule.padding_bottom_rem, min_width_rem = rule.min_width_rem, max_width_rem = rule.max_width_rem, min_height_rem = rule.min_height_rem, max_height_rem = rule.max_height_rem, font_size_rem = rule.font_size_rem,
		font_weight = rule.font_weight, text_color = rule.text_color, text_halo = rule.text_halo, selected_text_background_color = rule.selected_text_background_color, selected_text_outline_color = rule.selected_text_outline_color, text_align = rule.text_align, background_color = rule.background_color, border_color = rule.border_color, corner_radius_rem = rule.corner_radius_rem, outline_color = rule.outline_color,
		background_layers = rule.background_layers, foreground_layers = rule.foreground_layers, shadows = rule.shadows, opacity = rule.opacity, rotation_degrees = rule.rotation_degrees, scale = rule.scale,
		blend_mode = rule.blend_mode, clip_shape = rule.clip_shape }
end
M.get_declarations = get_declarations

-- Returns a rule with the properties of both. Those of other_rule take precedence.
function M.merge_rules(rule, other_rule)
	--: is(rule, Optional(StyleRule))
	--: is(other_rule, Optional(StyleRule))
	--: returns(StyleRule)
	local merged_rule, conditional_styles, rules = { name = other_rule and other_rule.name, element_kind = other_rule and other_rule.element_kind }, {}, {}
	--: is(merged_rule, StyleRule)
	--: is(conditional_styles, List(ConditionalStyle)); is(rules, List(StyleRule))
	if rule then rules[1] = rule end
	if other_rule then rules[#rules + 1] = other_rule end
	for _, applied_rule in ipairs(rules) do
		apply_declarations(merged_rule, get_declarations(applied_rule))
		merged_rule.should_show_all_options = applied_rule.should_show_all_options or merged_rule.should_show_all_options
		for _, conditional_style in ipairs(applied_rule.conditional_styles or {}) do conditional_styles[#conditional_styles + 1] = conditional_style end
	end
	if #conditional_styles > 0 then merged_rule.conditional_styles = conditional_styles end
	return merged_rule
end

-- Returns a rule without conditions that includes the conditional styles that apply. is_condition_met(i): returns whether the conditions of
-- the one at index i are met.
function M.resolve_conditions(rule, is_condition_met)
	--: is(rule, StyleRule)
	--: is(is_condition_met, Function({ Number }, { Boolean }))
	--: returns(StyleRule)
	local resolved_rule = {}
	--: is(resolved_rule, StyleRule)
	apply_declarations(resolved_rule, get_declarations(rule))
	for i, conditional_style in ipairs(rule.conditional_styles or {}) do
		if is_condition_met(i) then apply_declarations(resolved_rule, conditional_style) end
	end
	return resolved_rule
end

-- Focus indicator -----------------------------------------------------------------------------------------

-- The kinds that can have the focus.
local FOCUSABLE_KINDS = { link = true, button = true, field = true, box = true, one_of = true, range = true, summary = true, item = true, row = true }
--: is(FOCUSABLE_KINDS, Map(String, Boolean))

-- Returns whether there is any visible property.
local function has_visible_declaration(declarations)
	--: is(declarations, ConditionalStyle)
	--: returns(Boolean)
	return (declarations.font_size_rem or declarations.font_weight or declarations.text_color or declarations.text_halo or declarations.background_color or declarations.border_color or declarations.outline_color or declarations.background_layers or declarations.foreground_layers or declarations.shadows or declarations.opacity or declarations.rotation_degrees or declarations.scale
		or declarations.blend_mode or declarations.clip_shape or declarations.padding_inline_rem or declarations.padding_block_rem or declarations.padding_inline_start_rem or declarations.padding_inline_end_rem or declarations.padding_top_rem or declarations.padding_bottom_rem or declarations.min_width_rem or declarations.min_height_rem) ~= nil
end

-- Returns whether a rule has a visible conditional style that only depends on the focus.
local function has_focus_style(rule)
	--: is(rule, Optional(StyleRule))
	--: returns(Boolean)
	for _, conditional_style in ipairs(rule and rule.conditional_styles or {}) do
		if conditional_style.is_focused and not (conditional_style.ancestor_style_name or conditional_style.is_hovered or conditional_style.is_pressed or conditional_style.is_selected_or_checked or conditional_style.is_open or conditional_style.is_disabled or conditional_style.state_name or conditional_style.page_width_below_rem or conditional_style.page_width_from_rem or conditional_style.prefers_dark_colors or conditional_style.prefers_reduced_motion or conditional_style.has_no_hover) then
			if has_visible_declaration(conditional_style) then return true end
		end
	end
	return false
end

-- The focus must always be visible (WCAG 2.2, 2.4.7), even if the style sheet doesn't define an indicator. In this case, it's an outline in
-- the text color, which is visible on every background on which the text is readable.
-- condition_index: the position among the conditional styles of the element's rule. It's before the first one that depends on the focus, so
-- that all of those take precedence.
--: DefaultFocusStyle = { conditional_style = ConditionalStyle, condition_index = Number }
-- Returns the focus indicator for a kind of element, or nil if a rule defines one or the kind can't have the focus. kind_rule: the rule of
-- the kind. element_rule: the rule that the element names.
function M.create_default_focus_style(kind, kind_rule, element_rule)
	--: is(kind, String)
	--: is(kind_rule, Optional(StyleRule))
	--: is(element_rule, Optional(StyleRule))
	--: returns(Optional(DefaultFocusStyle))
	if not FOCUSABLE_KINDS[kind] or has_focus_style(kind_rule) or has_focus_style(element_rule) then return nil end
	local conditional_styles, condition_index = element_rule and element_rule.conditional_styles or {}, nil
	--: is(condition_index, Optional(Number))
	for i, conditional_style in ipairs(conditional_styles) do
		if conditional_style.is_focused and not conditional_style.ancestor_style_name then condition_index = condition_index or i end
	end
	return { conditional_style = { is_focused = true, is_default_focus_style = true, outline_color = M.INK }, condition_index = condition_index or #conditional_styles + 1 }
end

M.FOCUSABLE_KINDS = FOCUSABLE_KINDS

-- Restrictions --------------------------------------------------------------------------------------------

local ALWAYS_PRESENT_KINDS = { page = true, top = true }
--: is(ALWAYS_PRESENT_KINDS, Map(String, Boolean))
-- CSS can't draw anything above the content of these.
local KINDS_WITHOUT_FOREGROUND = { page = true, top = true, field = true, box = true, one_of = true, range = true, meter = true, picture = true, summary = true, table = true, plane = true, mark = true, draft = true, separator = true }
--: is(KINDS_WITHOUT_FOREGROUND, Map(String, Boolean))

local function is_frame(layer)
	--: is(layer, BackgroundLayer)
	--: returns(Boolean)
	return layer.discriminator == "picture" and object_fit.is_nine_patch(layer.fit_mode)
end
M.is_nine_patch_layer = is_frame

-- Raises an error if a rule has properties that aren't supported for a kind of element, in a window or in a page. kind: as in a style
-- sheet, or "main" for a table that is the main element of the page.
function M.validate_rule(kind, rule)
	--: is(kind, String)
	--: is(rule, StyleRule)
	--: returns()
	local declarations, rule_name = { get_declarations(rule) }, rule.name or kind
	--: is(declarations, List(ConditionalStyle))
	for _, declaration in ipairs(rule.conditional_styles or {}) do declarations[#declarations + 1] = declaration end
	local has_border, has_nine_patch, has_foreground, has_max_height = false, false, false, false
	for _, checked_declarations in ipairs(declarations) do
		if ALWAYS_PRESENT_KINDS[kind] and (checked_declarations.opacity or checked_declarations.rotation_degrees or checked_declarations.scale or checked_declarations.blend_mode or checked_declarations.clip_shape) then
			error(rule_name .. ": what is always there is always all there; what is in it can be turned, scaled, blended, cut or let through", 0)
		end
		if kind == "main" and (checked_declarations.background_layers or checked_declarations.opacity or checked_declarations.rotation_degrees or checked_declarations.scale or checked_declarations.blend_mode or checked_declarations.clip_shape) then
			error(rule_name .. ": a table that the page is about is as long as all its rows, of which only those that are seen are known; what lies behind can be said of the page", 0)
		end
		if (kind == "menu" or kind == "choices") and checked_declarations.layout and checked_declarations.layout.discriminator == "places" then
			error(rule_name .. ": all that is in it has the same name, so it can't have places", 0)
		end
		if (kind == "menu" or kind == "dialog") and checked_declarations.layout and checked_declarations.layout.discriminator == "tiles" then
			error(rule_name .. ": it is as wide as what is in it, so how many columns there are would be a guess", 0)
		end
		if kind == "plane" and (checked_declarations.layout or checked_declarations.padding_inline_rem or checked_declarations.padding_block_rem or checked_declarations.padding_inline_start_rem or checked_declarations.padding_inline_end_rem or checked_declarations.padding_top_rem or checked_declarations.padding_bottom_rem) then
			error(rule_name .. ": what is on a plane has its place there, up to the edge", 0)
		end
		if (kind == "mark" or kind == "draft") and (checked_declarations.layout or checked_declarations.min_width_rem or checked_declarations.max_width_rem or checked_declarations.min_height_rem or checked_declarations.max_height_rem) then
			error(rule_name .. ": it is as large as it is on its plane, and at most a text is in it", 0)
		end
		if kind == "draft" and (checked_declarations.padding_inline_rem or checked_declarations.padding_block_rem or checked_declarations.padding_inline_start_rem or checked_declarations.padding_inline_end_rem or checked_declarations.padding_top_rem or checked_declarations.padding_bottom_rem) then
			error(rule_name .. ": it is as large as it is on its plane, and there is nothing in it", 0)
		end
		if (kind == "mark" or kind == "draft") and not checked_declarations.ancestor_style_name and (checked_declarations.is_focused or checked_declarations.is_open or checked_declarations.is_disabled) then
			error(rule_name .. ": the keys are never there; the row of a mark has them, or the plane", 0)
		end
		if kind == "page" and (checked_declarations.shadows or checked_declarations.border_color or checked_declarations.outline_color or checked_declarations.corner_radius_rem) then
			error(rule_name .. ": the page has no edge that could have a shadow, a line, a ring or round corners", 0)
		end
		for i, layer in ipairs(checked_declarations.background_layers or {}) do
			if is_frame(layer) then
				has_nine_patch = true
				if i < #(checked_declarations.background_layers or {}) then error(rule_name .. ": a frame is the last of what is behind", 0) end
				if kind == "page" then error(rule_name .. ": the page has no edge that could have a frame", 0) end
			end
		end
		for _, layer in ipairs(checked_declarations.foreground_layers or {}) do
			if is_frame(layer) then error(rule_name .. ": a frame lies behind", 0) end
		end
		has_border, has_foreground, has_max_height = has_border or checked_declarations.border_color ~= nil, has_foreground or checked_declarations.foreground_layers ~= nil, has_max_height or checked_declarations.max_height_rem ~= nil
	end
	if has_nine_patch and has_border then error(rule_name .. ": a frame takes the place of the line", 0) end
	if has_foreground and KINDS_WITHOUT_FOREGROUND[kind] then error(rule_name .. ": nothing can lie in front of a " .. kind, 0) end
	if has_foreground and has_max_height then error(rule_name .. ": what scrolls or is cut off can't have anything in front of it", 0) end
end

-- Returns the rules as a style sheet. Sets their names, and raises an error if a condition isn't supported.
function M.create_style_sheet(rules)
	--: is(rules, StyleSheet)
	--: returns(StyleSheet)
	for name, rule in pairs(rules) do
		rule.name = name
		for _, conditional_style in ipairs(rule.conditional_styles or {}) do
			if ALWAYS_PRESENT_KINDS[conditional_style.ancestor_style_name or name] and (conditional_style.is_hovered or conditional_style.is_pressed or conditional_style.is_focused) then
				error(name .. ": whether the pointer or the keys are in " .. (conditional_style.ancestor_style_name or name) .. " can't be asked", 0)
			end
		end
	end
	return rules
end

return M
