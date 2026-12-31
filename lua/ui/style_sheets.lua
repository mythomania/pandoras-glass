-- How things look and are arranged, as data. The window computes with it (ui.window_styles), the page gets a style sheet from it
-- (ui.page).
--
--   looks.color("ink", 0xff20242b) -> color; a page knows it by its name
--   looks.INK: the color of the text in the same place; looks.NONE: no color
--   looks.sheet({ song = rule }) -> the same, whose rules now know what they are called
--   looks.over(rule, other) -> the rule that holds if other lies over rule; either can be nil
--   looks.words(rule) -> the same without its name and conditions, as if it stood in a condition
--   looks.now(rule, met) -> the rule without conditions; met: whether the condition of that number is met
--   looks.check(kind, rule): an error if things of that kind can't look so, in a window or in a page
--   looks.focus(kind, under, over) -> what shows that the keys go to something, if the look says nothing of it
--
-- A rule that is named like a kind holds for all things of that kind. The one that a thing names lies over it.
-- Lengths are in heights of the person's text: 1 is 16 pixels at the usual size. What concerns text (size, color, halo, weight,
-- align) holds for all that is inside, too, until something there says its own; nothing else is passed on.
local blend_modes = require("draw.blend")
local highlight = require("ui.highlight")
local object_fit = require("ui.object_fit")
local layout_styles = require("ui.lays")
local text_operations = require("unicode.text_operations")

local M = {}

--: Color = { name = String, value = Number }
-- What is around letters, softly, so that they can be read over anything. wide: how far it goes, in parts of their size; 0: there is none.
--: TextHalo = { color = Color, width_em = Number }

-- What can lie behind or in front, in the box with its border. at: from 0 to 1, never falling. angle, in degrees: where it
-- goes to, 0 upward, clockwise. x, y: its middle, rx, ry: its radii, all in parts of the box. repeats: from the last to
-- the first, again and again. None of it is turned around where the person reads from right to left.
--: GradientStop = { offset = Number, color = Color }
--: LinearGradient = { discriminator = "linear", angle_degrees = Number, stops = List(GradientStop), is_repeating = Optional(Boolean) }
--: RadialGradient = { discriminator = "radial", center_x = Number, center_y = Number, radius_x = Number, radius_y = Number, stops = List(GradientStop), is_repeating = Optional(Boolean) }
--: ConicGradient = { discriminator = "conic", center_x = Number, center_y = Number, angle_degrees = Number, stops = List(GradientStop) }
-- picture: a name; the program hands over what it stands for. mode: how it fills the box (ui.object_fit).
-- wide: how wide it is at its own size; or scale: how many logical pixels one of its own is, 1 if nothing is said. size: how many of its own it has, width and height, if that isn't how many the program hands over.
-- insets: only in nine parts, and then always: how many of its own pixels belong to its edges at the top, right, bottom and left; sides: how wide those are here, else as many at that scale.
-- One in nine parts takes the place of `line`, has no round corners, and is the last of what is behind.
--: PictureLayer = {
--:   discriminator = "picture", picture_name = String, fit_mode = String, image_width_rem = Optional(Number), scale = Optional(Number),
--:   natural_size = Optional(List(Number)), slice_insets_px = Optional(List(Number)), border_widths_rem = Optional(List(Number)),
--: }
--: BackgroundLayer = OneOf(LinearGradient, RadialGradient, ConicGradient, PictureLayer)
-- blur: over how much of the way its edge fades. spread: how much larger than the box it is. inside: it falls into the box, below a
-- frame.
--: Shadow = { offset_x_rem = Number, offset_y_rem = Number, blur_radius_rem = Number, spread_rem = Optional(Number), color = Color, is_inset = Optional(Boolean) }
-- points: in parts of the box, y down.
--: RoundedRectangleShape = { discriminator = "round", corner_radius_rem = Number }
--: EllipseShape = { discriminator = "ellipse" }
--: PolygonShape = { discriminator = "points", points = List({ Number, Number }) }
--: ClipShape = OneOf(RoundedRectangleShape, EllipseShape, PolygonShape)

-- lay: how what is inside is arranged. across, down: room between the edge and what is inside, on both sides; before,
-- after, top, bottom: on that side alone, where before is the side at which the person begins to read.
-- line: a border of one pixel, which takes up room. ring: a frame of two pixels that lies over the edge and takes up none.
-- least_w, most_w, least_h, most_h: how small and large it can be, all of it, with room and border. What is higher than most_h
-- scrolls in a group, a table, a plane, a dialog, a menu and a field of several lines, and is cut off in others.
-- spread: only for one_of: all that can be chosen is seen at once, each with a button. It can't depend on a condition, as it is
-- something else in a page.
-- weight: from 100 to 900, 400 is usual. align: "start", "center" or "end", where a line of text is; as the person reads,
-- whatever language the text is in.
-- selected: only for a field: what is behind selected text; nil: something made of its color and halo. selected_line: a line around that; in a page only above and below, as CSS allows no outline for selected text.
-- behind: over `fill`, a later one over the earlier. front: over what is inside, but within the border.
-- of: for things of which kind it is. Without it, a rule that nothing has yet where the style sheet of a page is made isn't in there, and what comes later with it has no look.
-- All of it: solid: from 0, not to be seen, to 1. turned: degrees, clockwise, around its middle. scaled: how many times as large.
-- These two take up the room that it would have otherwise. blend: how it's mixed with what is behind it, as
-- draw.display_list has it. cut: only what lies in this shape is seen, with shadows and border.
-- Any of these, and front, make it a group of its own: what blends in there sees only what is in there, and it lies over
-- what stands beside it.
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

-- What a rule says while something is so; all that is named has to be. Of several that are met, a later one wins.
--   hovered, pressed, chosen: also if that is something inside of it. chosen: also that a check is on. active: the keys go
--   there; for what is pressed that is only shown if they came there by Tab, as in browsers, and for a group, table,
--   cell or check if they go to anything in it.
--   open: what it opens is open: the menu of a button, the submenu of an item, what can be chosen of a one_of, what unfolds.
--   That of a dialog isn't asked, as nothing else can be used then.
--   off: it does nothing at the moment. state: one of the program's own words, which the thing has in `states`; a check that
--   is partly on has "mixed".
--   within: something around it that has the rule of that name, or is of that kind, is so, instead of itself.
--   below, above: the page has less width than that, or at least that much. dark, still, no_hover: the person wants dark
--   colors, or less movement; there is no pointer that can be over something without pressing.
--   What the pointer and the keys do can't be asked of page and top, which are always there.
-- usual: not said by the look, but by M.focus.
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

-- All rules of a look by name. Those named like a kind of ui.page_description (page, top, heading, text, link, button, field, check,
-- one_of, range, meter, picture, unfold, group, table, row, cell, plane, mark, dialog) hold for everything of that kind, and so do those for the
-- parts that some have: box, what is ticked of a check; summary, the line of an unfold that is always there;
-- menu, item and separator; draft, what somebody is drawing on a plane, which is M.DRAFT if the look says nothing of it. choices holds instead of one_of where that is `spread`.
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

-- As in CSS: "#20242b", or "#20242b80" for one that is seen through.
function M.format_hex_color(argb)
	--: is(argb, Number)
	--: returns(String)
	local text, alpha = "#", math.floor(argb / 2 ^ 24) % 256
	for _, byte in ipairs({ math.floor(argb / 2 ^ 16) % 256, math.floor(argb / 2 ^ 8) % 256, argb % 256 }) do text = text .. (HEX_DIGITS[math.floor(byte / 16) + 1] or "") .. (HEX_DIGITS[byte % 16 + 1] or "") end
	return alpha == 255 and text or text .. (HEX_DIGITS[math.floor(alpha / 16) + 1] or "") .. (HEX_DIGITS[alpha % 16 + 1] or "")
end

-- The opaque color with these six digits.
function M.parse_hex_digits(digits)
	--: is(digits, String)
	--: returns(Number)
	local argb = 255
	for digit in digits:gmatch("%x") do argb = argb * 16 + (VALUE_BY_HEX_DIGIT[text_operations.fold(digit)] or 0) end
	return argb
end

-- What M.hex gives, also with spaces around it or without "#"; nil: it isn't one.
function M.parse_hex_color(text)
	--: is(text, String)
	--: returns(Optional(Number))
	local digits, alpha_digits = text:match("^%s*#?(%x%x%x%x%x%x)(%x%x)%s*$")
	if not digits then digits = text:match("^%s*#?(%x%x%x%x%x%x)%s*$") end
	if not digits then return nil end
	-- of_hex puts 255 before the digits, so the last byte is the one that was given.
	local alpha = alpha_digits and M.parse_hex_digits(alpha_digits) % 256 or 255
	return alpha * 2 ^ 24 + M.parse_hex_digits(digits) % 2 ^ 24
end

-- The background of selected text of the color `ink`, and the color of a line around it, or nil for none. halo: the color around the letters: what is behind isn't known then, and the two can be recognized over anything (ui.highlight).
function M.compute_selection_colors(text_color, halo_color)
	--: is(text_color, Number); is(halo_color, Optional(Number))
	--: returns(Number, Optional(Number))
	if not halo_color then return text_color % 2 ^ 24 + 0x40 * 2 ^ 24, nil end
	local highlight_colors = highlight.create_highlight(text_color, halo_color, text_color)
	return highlight_colors.background_color, highlight_colors.outline_color
end

M.INK, M.NONE = M.create_color("currentcolor", 0xff000000), M.create_color("transparent", 0)
-- Dark in light, so that it can be seen on any picture.
M.DRAFT = { name = "draft", outline_color = M.create_color("draft-line", 0xff000000), shadows = { { offset_x_rem = 0, offset_y_rem = 0, blur_radius_rem = 0, spread_rem = 0.125, color = M.create_color("draft-around", 0xffffffff) } } }
--: is(M.DRAFT, StyleRule)

-- Puts what w says over what rule says.
local function apply_declarations(rule, declarations)
	--: is(rule, StyleRule)
	--: is(declarations, ConditionalStyle)
	--: returns()
	rule.layout, rule.padding_inline_rem, rule.padding_block_rem = declarations.layout or rule.layout, declarations.padding_inline_rem or rule.padding_inline_rem, declarations.padding_block_rem or rule.padding_block_rem
	-- One side was said for itself; both sides, said later, win over it.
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

function M.merge_rules(rule, other_rule)
	--: is(rule, Optional(StyleRule))
	--: is(other_rule, Optional(StyleRule))
	--: returns(StyleRule)
	local merged_rule, conditional_styles, rules = { name = other_rule and other_rule.name, element_kind = other_rule and other_rule.element_kind }, {}, {}
	--: is(merged_rule, StyleRule)
	--: is(conditional_styles, List(ConditionalStyle)); is(rules, List(StyleRule))
	if rule then rules[1] = rule end
	if other_rule then rules[#rules + 1] = other_rule end
	for _, part in ipairs(rules) do
		apply_declarations(merged_rule, get_declarations(part))
		merged_rule.should_show_all_options = part.should_show_all_options or merged_rule.should_show_all_options
		for _, conditional_style in ipairs(part.conditional_styles or {}) do conditional_styles[#conditional_styles + 1] = conditional_style end
	end
	if #conditional_styles > 0 then merged_rule.conditional_styles = conditional_styles end
	return merged_rule
end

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

-- Who has the keys ------------------------------------------------------------------------------------

-- Those that the keys can go to.
local FOCUSABLE_KINDS = { link = true, button = true, field = true, box = true, one_of = true, range = true, summary = true, item = true, row = true }
--: is(FOCUSABLE_KINDS, Map(String, Boolean))

-- Whether it says anything that can be seen.
local function has_visible_declaration(declarations)
	--: is(declarations, ConditionalStyle)
	--: returns(Boolean)
	return (declarations.font_size_rem or declarations.font_weight or declarations.text_color or declarations.text_halo or declarations.background_color or declarations.border_color or declarations.outline_color or declarations.background_layers or declarations.foreground_layers or declarations.shadows or declarations.opacity or declarations.rotation_degrees or declarations.scale
		or declarations.blend_mode or declarations.clip_shape or declarations.padding_inline_rem or declarations.padding_block_rem or declarations.padding_inline_start_rem or declarations.padding_inline_end_rem or declarations.padding_top_rem or declarations.padding_bottom_rem or declarations.min_width_rem or declarations.min_height_rem) ~= nil
end

-- Whether it says what is different when it is active, and nothing else has to be so.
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

-- Who has the keys has to be seen (WCAG 2.2, 2.4.7), also when a look has forgotten it. Then it is a ring in the color of the
-- text, which can be seen on whatever the text can be read on. under, over: the rule of the kind and the one that lies over it.
-- at: before which condition of over this one belongs: those that say something for some cases only win over it.
--: DefaultFocusStyle = { conditional_style = ConditionalStyle, condition_index = Number }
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

M.TAKES = FOCUSABLE_KINDS

-- What can't be said ------------------------------------------------------------------------------------

local ALWAYS_PRESENT_KINDS = { page = true, top = true }
--: is(ALWAYS_PRESENT_KINDS, Map(String, Boolean))
-- In a page nothing can lie over what is in these.
local KINDS_WITHOUT_FOREGROUND = { page = true, top = true, field = true, box = true, one_of = true, range = true, meter = true, picture = true, summary = true, table = true, plane = true, mark = true, draft = true, separator = true }
--: is(KINDS_WITHOUT_FOREGROUND, Map(String, Boolean))

local function is_frame(layer)
	--: is(layer, BackgroundLayer)
	--: returns(Boolean)
	return layer.discriminator == "picture" and object_fit.is_nine_patch(layer.fit_mode)
end
M.is_nine_patch_layer = is_frame

-- kind: as in a look, or "main" for the table that a page is about.
function M.validate_rule(kind, rule)
	--: is(kind, String)
	--: is(rule, StyleRule)
	--: returns()
	local declarations, rule_name = { get_declarations(rule) }, rule.name or kind
	--: is(declarations, List(ConditionalStyle))
	for _, declaration in ipairs(rule.conditional_styles or {}) do declarations[#declarations + 1] = declaration end
	local has_border, has_nine_patch, has_foreground, has_max_height = false, false, false, false
	for _, w in ipairs(declarations) do
		if ALWAYS_PRESENT_KINDS[kind] and (w.opacity or w.rotation_degrees or w.scale or w.blend_mode or w.clip_shape) then
			error(rule_name .. ": what is always there is always all there; what is in it can be turned, scaled, blended, cut or let through", 0)
		end
		if kind == "main" and (w.background_layers or w.opacity or w.rotation_degrees or w.scale or w.blend_mode or w.clip_shape) then
			error(rule_name .. ": a table that the page is about is as long as all its rows, of which only those that are seen are known; what lies behind can be said of the page", 0)
		end
		if (kind == "menu" or kind == "choices") and w.layout and w.layout.discriminator == "places" then
			error(rule_name .. ": all that is in it has the same name, so it can't have places", 0)
		end
		if (kind == "menu" or kind == "dialog") and w.layout and w.layout.discriminator == "tiles" then
			error(rule_name .. ": it is as wide as what is in it, so how many columns there are would be a guess", 0)
		end
		if kind == "plane" and (w.layout or w.padding_inline_rem or w.padding_block_rem or w.padding_inline_start_rem or w.padding_inline_end_rem or w.padding_top_rem or w.padding_bottom_rem) then
			error(rule_name .. ": what is on a plane has its place there, up to the edge", 0)
		end
		if (kind == "mark" or kind == "draft") and (w.layout or w.min_width_rem or w.max_width_rem or w.min_height_rem or w.max_height_rem) then
			error(rule_name .. ": it is as large as it is on its plane, and at most a text is in it", 0)
		end
		if kind == "draft" and (w.padding_inline_rem or w.padding_block_rem or w.padding_inline_start_rem or w.padding_inline_end_rem or w.padding_top_rem or w.padding_bottom_rem) then
			error(rule_name .. ": it is as large as it is on its plane, and there is nothing in it", 0)
		end
		if (kind == "mark" or kind == "draft") and not w.ancestor_style_name and (w.is_focused or w.is_open or w.is_disabled) then
			error(rule_name .. ": the keys are never there; the row of a mark has them, or the plane", 0)
		end
		if kind == "page" and (w.shadows or w.border_color or w.outline_color or w.corner_radius_rem) then
			error(rule_name .. ": the page has no edge that could have a shadow, a line, a ring or round corners", 0)
		end
		for i, layer in ipairs(w.background_layers or {}) do
			if is_frame(layer) then
				has_nine_patch = true
				if i < #(w.background_layers or {}) then error(rule_name .. ": a frame is the last of what is behind", 0) end
				if kind == "page" then error(rule_name .. ": the page has no edge that could have a frame", 0) end
			end
		end
		for _, layer in ipairs(w.foreground_layers or {}) do
			if is_frame(layer) then error(rule_name .. ": a frame lies behind", 0) end
		end
		has_border, has_foreground, has_max_height = has_border or w.border_color ~= nil, has_foreground or w.foreground_layers ~= nil, has_max_height or w.max_height_rem ~= nil
	end
	if has_nine_patch and has_border then error(rule_name .. ": a frame takes the place of the line", 0) end
	if has_foreground and KINDS_WITHOUT_FOREGROUND[kind] then error(rule_name .. ": nothing can lie in front of a " .. kind, 0) end
	if has_foreground and has_max_height then error(rule_name .. ": what scrolls or is cut off can't have anything in front of it", 0) end
end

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
