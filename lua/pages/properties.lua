-- The CSS properties that we support: parses their values and computes an element's Style from them. A property or value that isn't defined
-- here is unsupported.
local css = require("pages.css")
local browser_names = require("pages.browser_css_names")
local browser_values = require("pages.browser_css_values")
local values = require("pages.css_values")

local M = {}

--: local Token = css.Token
--: local Length = values.Length
--: Display = OneOf("none", "contents", "block", "inline", "inline-block", "list-item", "flow-root", "table", "inline-table", "table-row-group", "table-header-group", "table-footer-group", "table-row", "table-cell", "table-column", "table-column-group", "table-caption")
--: BorderSide = { width = Number, style = String, color = Optional(Number) }
-- The radii of a quarter ellipse.
--: CornerRadius = { horizontal = Length, vertical = Length }
--: Shadow = { x = Number, y = Number, blur = Number, spread = Number, color = Optional(Number), is_inset = Boolean }
-- A line that is drawn along text. offset: text-underline-offset, or nil for `auto`. thickness: nil for `auto`.
--: TextDecoration = { line = OneOf("underline", "overline", "line-through"), style = String, color = Number, thickness = Optional(Number), font_size = Number, offset = Optional(Number) }
-- An item of `content`.
--: ContentItem = { discriminator = OneOf("text", "open-quote", "close-quote"), text = String }
-- The computed values of an element's properties. Lengths are in CSS pixels, colors 0xAARRGGBB.
-- nil stands for:
-- - `auto` in margins, width, height, text_decoration_thickness, text_underline_offset and quotes
-- - `none` in max_width and max_height, `normal` in content_items
-- - `currentcolor` in the colors of borders, shadows and text_decoration_color
-- - `normal` for line-height, if both line_height_px and line_height_factor are nil
-- vertical_align: a keyword, or "length" for the distance vertical_align_offset above the baseline.
-- text_decorations: all that apply to the element's text, including those that propagate from ancestors. text_decoration_lines: its own.
-- font_size_keyword: the keyword that font_size comes from, or "". has_absolute_font_size: font_size doesn't depend on the parent's.
-- list_style_text: the marker's text if list_style_type is "text". tab_size: in spaces, unless tab_size_px is set.
-- quotes: alternately the opening and closing quotation marks for each nesting depth.
-- aligns_descendant_blocks: text_align also aligns blocks, as in <center>.
-- has_inset: `top`, `right`, `bottom` or `left` isn't 0 or `auto`.
-- has_quirky_margin_top, has_quirky_margin_bottom: the margin is one of user_agent_styles.QUIRKS_STYLE_SHEET.
--: Style = { display = Display, is_rtl = Boolean, margin_top = Optional(Length), margin_right = Optional(Length), margin_bottom = Optional(Length), margin_left = Optional(Length), padding_top = Length, padding_right = Length, padding_bottom = Length, padding_left = Length, border_top = BorderSide, border_right = BorderSide, border_bottom = BorderSide, border_left = BorderSide, border_top_left_radius = CornerRadius, border_top_right_radius = CornerRadius, border_bottom_right_radius = CornerRadius, border_bottom_left_radius = CornerRadius, width = Optional(Length), height = Optional(Length), min_width = Length, max_width = Optional(Length), min_height = Length, max_height = Optional(Length), has_border_box = Boolean, color = Number, background_color = Number, font_size = Number, font_families = List(String), font_weight = Number, is_italic = Boolean, line_height_factor = Optional(Number), line_height_px = Optional(Number), letter_spacing = Number, word_spacing = Number, text_align = String, text_indent = Length, text_transform = String, text_decorations = List(TextDecoration), text_decoration_lines = List(String), text_decoration_style = String, text_decoration_color = Optional(Number), text_decoration_thickness = Optional(values.LengthSum), text_underline_offset = Optional(Number), white_space = String, overflow_wrap = String, word_break = String, tab_size = Number, tab_size_px = Optional(Number), vertical_align = String, vertical_align_offset = Length, list_style_type = String, list_style_text = String, is_marker_inside = Boolean, has_collapsed_borders = Boolean, border_spacing_x = Number, border_spacing_y = Number, is_caption_at_bottom = Boolean, hides_empty_cells = Boolean, has_fixed_table_layout = Boolean, is_visible = Boolean, overflow_x = String, overflow_y = String, opacity = Number, box_shadows = List(Shadow), text_shadows = List(Shadow), content_items = Optional(List(ContentItem)), quotes = Optional(List(String)), unicode_bidi = String, font_size_keyword = String, has_absolute_font_size = Boolean, color_scheme = OneOf("light", "dark"), hyphens = String, aligns_descendant_blocks = Boolean, float = String, clear = String, is_relatively_positioned = Boolean, has_inset = Boolean, has_quirky_margin_top = Boolean, has_quirky_margin_bottom = Boolean }

-- What computing a value can depend on. style: that of the element, with the properties that are computed so far. body_color: the text
-- color of <body>.
--: ComputationContext = { style = Style, parent_style = Style, root_font_size = Number, viewport_width = Number, viewport_height = Number, prefers_dark = Boolean, zero_width_ratio = Number, default_font_size = Number, body_color = Number, device_pixel_ratio = Number, is_quirks_mode = Boolean }
--: ApplyValue = Function({ ComputationContext }, {})
-- What a declaration sets one longhand property to. apply: nil if we don't support the value.
--: LonghandValue = { name = String, apply = Optional(ApplyValue) }
-- Gets whether lengths need no unit and colors no "#" (HTML's quirks mode and legacy attributes). Returns nil for a value that isn't
-- supported or invalid.
--: ParseValue = Function({ List(Token), Boolean }, { Optional(ApplyValue) })
--: CopyValue = Function({ Style, Style }, {})
--: Property = { is_inherited = Boolean, parse = ParseValue, copy = CopyValue }

local PROPERTIES = {}
--: is(PROPERTIES, Map(String, Property))
local INHERITED, NOT_INHERITED = true, false

local function define(name, is_inherited, copy, parse)
	--: is(name, String); is(is_inherited, Boolean); is(copy, CopyValue); is(parse, ParseValue)
	--: returns()
	PROPERTIES[name] = { is_inherited = is_inherited, parse = parse, copy = copy }
end

local function parse_set(text)
	--: is(text, String)
	--: returns(Set(String))
	local set = {}
	--: is(set, Set(String))
	for word in text:gmatch("%S+") do set[word] = true end
	return set
end

local function get_length_context(context, font_size)
	--: is(context, ComputationContext); is(font_size, Number)
	--: returns(values.LengthContext)
	return { font_size = font_size, root_font_size = context.root_font_size, viewport_width = context.viewport_width, viewport_height = context.viewport_height, zero_width_ratio = context.zero_width_ratio }
end
local function resolve_length(sum, context)
	--: is(sum, values.LengthSum); is(context, ComputationContext)
	--: returns(Length)
	return values.resolve_length(sum, get_length_context(context, context.style.font_size))
end
local function resolve_length_px(sum, context)
	--: is(sum, values.LengthSum); is(context, ComputationContext)
	--: returns(Number)
	return resolve_length(sum, context).px
end
local function clamp_negative_length(length)
	--: is(length, Length)
	--: returns(Length)
	if length.percentage == 0 and length.px < 0 then return { px = 0, percentage = 0 } end
	return length
end

local ZERO = { px = 0, percentage = 0 }
--: is(ZERO, Length)
M.ZERO = ZERO

-- The colors in Chromium for the light and the dark color scheme.
local SYSTEM_COLORS = { canvas = { 0xFFFFFFFF, 0xFF121212 }, canvastext = { 0xFF000000, 0xFFFFFFFF }, linktext = { 0xFF0000EE, 0xFF9E9EFF } }
--: is(SYSTEM_COLORS, Map(String, { Number, Number }))
local function get_system_color(name, color_scheme)
	--: is(name, String); is(color_scheme, OneOf("light", "dark"))
	--: returns(Optional(Number))
	local light_and_dark = SYSTEM_COLORS[name]
	return light_and_dark and (color_scheme == "dark" and light_and_dark[2] or light_and_dark[1]) or nil
end
-- Returns nil for currentcolor.
local function resolve_color(color, context)
	--: is(color, values.Color); is(context, ComputationContext)
	--: returns(Optional(Number))
	if color.system_color == "body" then return context.body_color end
	if color.system_color then return get_system_color(color.system_color, context.style.color_scheme) end
	return color.argb
end

-- Defines a property whose value is one of these keywords, separated by spaces.
local function define_keyword_property(name, is_inherited, keywords, copy, set)
	--: is(keywords, String)
	--: is(name, String); is(is_inherited, Boolean); is(copy, CopyValue); is(set, Function({ Style, String }, {}))
	--: returns()
	local keyword_set = parse_set(keywords)
	define(name, is_inherited, copy, function(tokens)
		local keyword = values.get_keyword(tokens)
		if not keyword or not keyword_set[keyword] then return nil end
		return function(context) set(context.style, keyword) end
	end)
end

-- Boxes -------------------------------------------------------------------------------------------------------------------

local DISPLAYS = { none = "none", contents = "contents", block = "block", inline = "inline", ["inline-block"] = "inline-block", ["list-item"] = "list-item", ["flow-root"] = "flow-root", table = "table", ["inline-table"] = "inline-table",
	["table-row-group"] = "table-row-group", ["table-header-group"] = "table-header-group", ["table-footer-group"] = "table-footer-group", ["table-row"] = "table-row", ["table-cell"] = "table-cell", ["table-column"] = "table-column",
	["table-column-group"] = "table-column-group", ["table-caption"] = "table-caption" }
--: is(DISPLAYS, Map(String, Display))
define("display", NOT_INHERITED, function(target, source) target.display = source.display end, function(tokens)
	local display = DISPLAYS[values.get_keyword(tokens) or ""]
	if not display then return nil end
	return function(context) context.style.display = display end
end)

local function define_horizontal_margin(name, copy, set)
	--: is(name, String); is(copy, CopyValue); is(set, Function({ Style, Optional(Length) }, {}))
	--: returns()
	define(name, NOT_INHERITED, copy, function(tokens, allows_quirks)
		if values.get_keyword(tokens) == "auto" then return function(context) set(context.style, nil) end end
		local sum = values.parse_length(tokens, { allows_percentage = true, allows_negative = true, is_unit_optional = allows_quirks })
		return sum and function(context) set(context.style, resolve_length(sum, context)) end or nil
	end)
end
local function is_quirky_margin(tokens)
	--: is(tokens, List(css.Token))
	--: returns(Boolean)
	local first_token = tokens[1]
	return first_token ~= nil and first_token.token_type == "dimension" and first_token.unit == "__qem"
end
local function define_vertical_margin(name, copy, set)
	--: is(name, String); is(copy, CopyValue); is(set, Function({ Style, Optional(Length), Boolean }, {}))
	--: returns()
	define(name, NOT_INHERITED, copy, function(tokens, allows_quirks)
		if values.get_keyword(tokens) == "auto" then return function(context) set(context.style, nil, false) end end
		local sum = values.parse_length(tokens, { allows_percentage = true, allows_negative = true, is_unit_optional = allows_quirks })
		local is_quirky = is_quirky_margin(tokens)
		return sum and function(context) set(context.style, resolve_length(sum, context), is_quirky) end or nil
	end)
end
define_vertical_margin("margin-top", function(target, source) target.margin_top, target.has_quirky_margin_top = source.margin_top, source.has_quirky_margin_top end, function(style, value, is_quirky) style.margin_top, style.has_quirky_margin_top = value, is_quirky end)
define_horizontal_margin("margin-right", function(target, source) target.margin_right = source.margin_right end, function(style, value) style.margin_right = value end)
define_vertical_margin("margin-bottom", function(target, source) target.margin_bottom, target.has_quirky_margin_bottom = source.margin_bottom, source.has_quirky_margin_bottom end, function(style, value, is_quirky) style.margin_bottom, style.has_quirky_margin_bottom = value, is_quirky end)
define_horizontal_margin("margin-left", function(target, source) target.margin_left = source.margin_left end, function(style, value) style.margin_left = value end)

local function define_padding(name, copy, set)
	--: is(name, String); is(copy, CopyValue); is(set, Function({ Style, Length }, {}))
	--: returns()
	define(name, NOT_INHERITED, copy, function(tokens, allows_quirks)
		local sum = values.parse_length(tokens, { allows_percentage = true, is_unit_optional = allows_quirks })
		return sum and function(context) set(context.style, clamp_negative_length(resolve_length(sum, context))) end or nil
	end)
end
define_padding("padding-top", function(target, source) target.padding_top = source.padding_top end, function(style, value) style.padding_top = value end)
define_padding("padding-right", function(target, source) target.padding_right = source.padding_right end, function(style, value) style.padding_right = value end)
define_padding("padding-bottom", function(target, source) target.padding_bottom = source.padding_bottom end, function(style, value) style.padding_bottom = value end)
define_padding("padding-left", function(target, source) target.padding_left = source.padding_left end, function(style, value) style.padding_left = value end)

-- automatic_keyword: the keyword that nil stands for.
local function define_size(name, automatic_keyword, copy, set)
	--: is(name, String); is(automatic_keyword, String); is(copy, CopyValue); is(set, Function({ Style, Optional(Length) }, {}))
	--: returns()
	define(name, NOT_INHERITED, copy, function(tokens, allows_quirks)
		if values.get_keyword(tokens) == automatic_keyword then return function(context) set(context.style, nil) end end
		local sum = values.parse_length(tokens, { allows_percentage = true, is_unit_optional = allows_quirks })
		return sum and function(context) set(context.style, clamp_negative_length(resolve_length(sum, context))) end or nil
	end)
end
define_size("width", "auto", function(target, source) target.width = source.width end, function(style, value) style.width = value end)
define_size("height", "auto", function(target, source) target.height = source.height end, function(style, value) style.height = value end)
define_size("min-width", "auto", function(target, source) target.min_width = source.min_width end, function(style, value) style.min_width = value or ZERO end)
define_size("min-height", "auto", function(target, source) target.min_height = source.min_height end, function(style, value) style.min_height = value or ZERO end)
define_size("max-width", "none", function(target, source) target.max_width = source.max_width end, function(style, value) style.max_width = value end)
define_size("max-height", "none", function(target, source) target.max_height = source.max_height end, function(style, value) style.max_height = value end)

define_keyword_property("box-sizing", NOT_INHERITED, "content-box border-box", function(target, source) target.has_border_box = source.has_border_box end, function(style, keyword) style.has_border_box = keyword == "border-box" end)

-- Rounds down to whole device pixels, but to at least one.
local function snap_border_width(width, context)
	--: is(width, Number); is(context, ComputationContext)
	--: returns(Number)
	if width <= 0 then return 0 end
	return math.max(1, math.floor(width * context.device_pixel_ratio + 0.001)) / context.device_pixel_ratio
end

-- A BorderSide is shared between styles, so it's replaced instead of modified.
local BORDER_WIDTHS = { thin = 1, medium = 3, thick = 5 }
--: is(BORDER_WIDTHS, Map(String, Number))
local function define_border_side(side, get, set)
	--: is(side, String); is(get, Function({ Style }, { BorderSide })); is(set, Function({ Style, BorderSide }, {}))
	--: returns()
	local function change(style, width, line_style)
		--: is(style, Style); is(width, Optional(Number)); is(line_style, Optional(String))
		--: returns()
		local border_side = get(style)
		set(style, { width = width or border_side.width, style = line_style or border_side.style, color = border_side.color })
	end
	define("border-" .. side .. "-width", NOT_INHERITED, function(target, source) change(target, get(source).width) end, function(tokens, allows_quirks)
		local keyword = values.get_keyword(tokens)
		local keyword_width = keyword and BORDER_WIDTHS[keyword]
		if keyword_width then return function(context) change(context.style, keyword_width) end end
		local sum = values.parse_length(tokens, { is_unit_optional = allows_quirks })
		return sum and function(context) change(context.style, snap_border_width(resolve_length_px(sum, context), context)) end or nil
	end)
	local border_styles = parse_set("none hidden solid double dashed dotted groove ridge inset outset")
	define("border-" .. side .. "-style", NOT_INHERITED, function(target, source) change(target, nil, get(source).style) end, function(tokens)
		local keyword = values.get_keyword(tokens)
		if not keyword or not border_styles[keyword] then return nil end
		return function(context) change(context.style, nil, keyword) end
	end)
	define("border-" .. side .. "-color", NOT_INHERITED, function(target, source) set(target, { width = get(target).width, style = get(target).style, color = get(source).color }) end, function(tokens)
		local color = values.parse_color(tokens)
		return color and function(context)
			local border_side = get(context.style)
			set(context.style, { width = border_side.width, style = border_side.style, color = resolve_color(color, context) })
		end or nil
	end)
end
define_border_side("top", function(style) return style.border_top end, function(style, value) style.border_top = value end)
define_border_side("right", function(style) return style.border_right end, function(style, value) style.border_right = value end)
define_border_side("bottom", function(style) return style.border_bottom end, function(style, value) style.border_bottom = value end)
define_border_side("left", function(style) return style.border_left end, function(style, value) style.border_left = value end)

local function define_corner_radius(name, copy, set)
	--: is(name, String); is(copy, CopyValue); is(set, Function({ Style, CornerRadius }, {}))
	--: returns()
	define(name, NOT_INHERITED, copy, function(tokens, allows_quirks)
		local parts = values.split_by_whitespace(tokens)
		local first, second = parts[1], parts[2]
		if not first or #parts > 2 then return nil end
		local horizontal = values.parse_length(first, { allows_percentage = true, is_unit_optional = allows_quirks })
		local vertical = second and values.parse_length(second, { allows_percentage = true, is_unit_optional = allows_quirks }) or not second and horizontal or nil
		if not horizontal or not vertical then return nil end
		return function(context) set(context.style, { horizontal = resolve_length(horizontal, context), vertical = resolve_length(vertical, context) }) end
	end)
end
define_corner_radius("border-top-left-radius", function(target, source) target.border_top_left_radius = source.border_top_left_radius end, function(style, value) style.border_top_left_radius = value end)
define_corner_radius("border-top-right-radius", function(target, source) target.border_top_right_radius = source.border_top_right_radius end, function(style, value) style.border_top_right_radius = value end)
define_corner_radius("border-bottom-right-radius", function(target, source) target.border_bottom_right_radius = source.border_bottom_right_radius end, function(style, value) style.border_bottom_right_radius = value end)
define_corner_radius("border-bottom-left-radius", function(target, source) target.border_bottom_left_radius = source.border_bottom_left_radius end, function(style, value) style.border_bottom_left_radius = value end)

define("background-color", NOT_INHERITED, function(target, source) target.background_color = source.background_color end, function(tokens)
	local color = values.parse_color(tokens)
	return color and function(context) context.style.background_color = resolve_color(color, context) or context.style.color end or nil
end)
define("background-image", NOT_INHERITED, function() end, function(tokens)
	for _, layer_tokens in ipairs(css.split_tokens(tokens, ",")) do if values.get_keyword(layer_tokens) ~= "none" then return nil end end
	return function() end
end)

local function parse_shadows(tokens, is_box_shadow)
	--: is(tokens, List(Token)); is(is_box_shadow, Boolean)
	--: returns(Optional(List(ParsedShadow)))
	if values.get_keyword(tokens) == "none" then return {} end
	local parsed_shadows = {}
	--: ParsedShadow = { lengths = List(values.LengthSum), color = values.Color, is_inset = Boolean }
	--: is(parsed_shadows, List(ParsedShadow))
	for _, shadow_tokens in ipairs(css.split_tokens(tokens, ",")) do
		local lengths, color, is_inset = {}, nil, false
		--: is(lengths, List(values.LengthSum)); is(color, Optional(values.Color))
		local last_length_index = 0
		for i, part_tokens in ipairs(values.split_by_whitespace(shadow_tokens)) do
			local length = values.parse_length(part_tokens, { allows_negative = true })
			if length and #lengths > 0 and last_length_index ~= i - 1 then return nil end
			if length then last_length_index = i end
			local part_color = not length and values.parse_color(part_tokens) or nil
			if length then lengths[#lengths + 1] = length
			elseif part_color and not color then color = part_color
			elseif is_box_shadow and not is_inset and values.get_keyword(part_tokens) == "inset" then is_inset = true
			else return nil end
		end
		local blur = lengths[3]
		-- Blurred text shadows aren't supported.
		if #lengths < 2 or #lengths > (is_box_shadow and 4 or 3) or blur and ((blur.px or 0) < 0 or not is_box_shadow and next(blur) ~= nil and (blur.px or 1) ~= 0) then return nil end
		parsed_shadows[#parsed_shadows + 1] = { lengths = lengths, color = color or { argb = nil }, is_inset = is_inset }
	end
	return parsed_shadows
end
local function resolve_shadows(parsed_shadows, context)
	--: is(parsed_shadows, List(ParsedShadow)); is(context, ComputationContext)
	--: returns(List(Shadow))
	local resolved_shadows = {}
	--: is(resolved_shadows, List(Shadow))
	for i, parsed_shadow in ipairs(parsed_shadows) do
		local function get_length_px(length_index)
			local sum = parsed_shadow.lengths[length_index]
			return sum and resolve_length_px(sum, context) or 0
		end
		resolved_shadows[i] = { x = get_length_px(1), y = get_length_px(2), blur = get_length_px(3), spread = get_length_px(4), color = resolve_color(parsed_shadow.color, context), is_inset = parsed_shadow.is_inset }
	end
	return resolved_shadows
end
define("box-shadow", NOT_INHERITED, function(target, source) target.box_shadows = source.box_shadows end, function(tokens)
	local parsed_shadows = parse_shadows(tokens, true)
	return parsed_shadows and function(context) context.style.box_shadows = resolve_shadows(parsed_shadows, context) end or nil
end)
define("text-shadow", INHERITED, function(target, source) target.text_shadows = source.text_shadows end, function(tokens)
	local parsed_shadows = parse_shadows(tokens, false)
	return parsed_shadows and function(context) context.style.text_shadows = resolve_shadows(parsed_shadows, context) end or nil
end)

define("opacity", NOT_INHERITED, function(target, source) target.opacity = source.opacity end, function(tokens)
	local token = tokens[1]
	if not token or #tokens > 1 or token.token_type ~= "number" and token.token_type ~= "percentage" then return nil end
	local value = math.max(0, math.min(token.token_type == "percentage" and token.number / 100 or token.number, 1))
	return function(context) context.style.opacity = value end
end)
define_keyword_property("visibility", INHERITED, "visible hidden", function(target, source) target.is_visible = source.is_visible end, function(style, keyword) style.is_visible = keyword == "visible" end)
define_keyword_property("overflow-x", NOT_INHERITED, "visible hidden clip auto", function(target, source) target.overflow_x = source.overflow_x end, function(style, keyword) style.overflow_x = keyword end)
define_keyword_property("overflow-y", NOT_INHERITED, "visible hidden clip auto", function(target, source) target.overflow_y = source.overflow_y end, function(style, keyword) style.overflow_y = keyword end)
define_keyword_property("clear", NOT_INHERITED, "none left right both inline-start inline-end", function(target, source) target.clear = source.clear end, function(style, keyword) style.clear = keyword end)
-- Insets only matter for positioned boxes, so pages.styles checks both together.
define_keyword_property("position", NOT_INHERITED, "static relative", function(target, source) target.is_relatively_positioned = source.is_relatively_positioned end, function(style, keyword) style.is_relatively_positioned = keyword == "relative" end)
for _, inset_property in ipairs({ "top", "right", "bottom", "left" }) do
	define(inset_property, NOT_INHERITED, function(target, source) target.has_inset = source.has_inset end, function(tokens, allows_quirks)
		if values.get_keyword(tokens) == "auto" then return function() end end
		local sum = values.parse_length(tokens, { allows_percentage = true, allows_negative = true, is_unit_optional = allows_quirks })
		return sum and function(context)
			local length = resolve_length(sum, context)
			if length.px ~= 0 or length.percentage ~= 0 then context.style.has_inset = true end
		end or nil
	end)
end
define_keyword_property("float", NOT_INHERITED, "none", function(target, source) target.float = source.float end, function(style, keyword) style.float = keyword end)

-- Text --------------------------------------------------------------------------------------------------------------------

-- The font size keywords as a factor of the default font size.
local FONT_SIZE_RATIOS = { ["xx-small"] = 9 / 16, ["x-small"] = 10 / 16, small = 13 / 16, medium = 1, large = 18 / 16, ["x-large"] = 24 / 16, ["xx-large"] = 2, ["xxx-large"] = 3 }
--: is(FONT_SIZE_RATIOS, Map(String, Number))
-- The factors for `font-family: monospace`, for which browsers use a smaller default size.
local MONOSPACE_FONT_SIZE_RATIOS = { ["xx-small"] = 9 / 16, ["x-small"] = 10 / 16, small = 12 / 16, medium = 13 / 16, large = 1, ["x-large"] = 20 / 16, ["xx-large"] = 26 / 16, ["xxx-large"] = 39 / 16 }
--: is(MONOSPACE_FONT_SIZE_RATIOS, Map(String, Number))
-- Those that differ in quirks mode.
local QUIRKS_MONOSPACE_FONT_SIZE_RATIOS = { ["x-small"] = 9 / 16, small = 10 / 16, ["xxx-large"] = 40 / 16 }
--: is(QUIRKS_MONOSPACE_FONT_SIZE_RATIOS, Map(String, Number))
-- Chromium's minimum for font sizes that are relative to the parent's, except for 0.
local MIN_RELATIVE_FONT_SIZE = 6
-- Returns the size to draw text in. Units such as `em` are relative to the computed font_size instead.
function M.get_used_font_size(style)
	--: is(style, Style)
	--: returns(Number)
	if style.has_absolute_font_size or style.font_size == 0 then return style.font_size end
	return math.max(MIN_RELATIVE_FONT_SIZE, style.font_size)
end
-- Browsers use 13 px for `font-family: monospace` where other fonts have 16 px.
local MONOSPACE_FONT_SIZE_SCALE = 13 / 16
local function is_monospace_only(families)
	--: is(families, List(String))
	--: returns(Boolean)
	return #families == 1 and families[1] == "monospace"
end
define("font-size", INHERITED, function(target, source) target.font_size, target.font_size_keyword, target.has_absolute_font_size = source.font_size, source.font_size_keyword, source.has_absolute_font_size end, function(tokens, allows_quirks)
	local keyword = values.get_keyword(tokens)
	local ratio = keyword and FONT_SIZE_RATIOS[keyword]
	local monospace_ratio = keyword and MONOSPACE_FONT_SIZE_RATIOS[keyword]
	if keyword and ratio and monospace_ratio then return function(context)
		context.style.font_size, context.style.font_size_keyword, context.style.has_absolute_font_size = context.default_font_size * (is_monospace_only(context.style.font_families) and (context.is_quirks_mode and QUIRKS_MONOSPACE_FONT_SIZE_RATIOS[keyword] or monospace_ratio) or ratio), keyword, false
	end end
	if keyword == "smaller" then return function(context) context.style.font_size, context.style.font_size_keyword = context.parent_style.font_size / 1.2, "" end end
	if keyword == "larger" then return function(context) context.style.font_size, context.style.font_size_keyword = context.parent_style.font_size * 1.2, "" end end
	local sum = values.parse_length(tokens, { allows_percentage = true, is_unit_optional = allows_quirks })
	return sum and function(context)
		local parent_font_size = context.parent_style.font_size
		local length = values.resolve_length(sum, get_length_context(context, parent_font_size))
		local font_size = length.px + length.percentage * parent_font_size / 100
		local is_relative = sum.em ~= nil or sum.ch ~= nil or sum["%"] ~= nil
		context.style.font_size, context.style.font_size_keyword = math.max(0, font_size), ""
		if not is_relative then context.style.has_absolute_font_size = true end
	end or nil
end)

local GENERIC_FONT_FAMILIES = parse_set("serif sans-serif monospace cursive fantasy system-ui")
define("font-family", INHERITED, function(target, source) target.font_families = source.font_families end, function(tokens)
	local font_families = {}
	--: is(font_families, List(String))
	for _, family_tokens in ipairs(css.split_tokens(tokens, ",")) do
		local first_token = family_tokens[1]
		if not first_token then return nil end
		if first_token.token_type == "string" then
			if #family_tokens > 1 then return nil end
			font_families[#font_families + 1] = first_token.text
		else
			local identifiers = {}
			--: is(identifiers, List(String))
			for _, token in ipairs(family_tokens) do
				if token.token_type == "ident" then identifiers[#identifiers + 1] = token.text elseif token.token_type ~= "whitespace" then return nil end
			end
			local name = table.concat(identifiers, " ")
			font_families[#font_families + 1] = GENERIC_FONT_FAMILIES[name:lower()] and name:lower() or name
		end
	end
	return function(context) context.style.font_families = font_families end
end)
-- As in browsers, a font size that isn't absolute changes if the font family becomes `monospace` or stops being it. To be called when both
-- are computed.
function M.adjust_monospace_font_size(context)
	--: is(context, ComputationContext)
	--: returns()
	local style, parent_style = context.style, context.parent_style
	local is_monospace = is_monospace_only(style.font_families)
	if is_monospace == is_monospace_only(parent_style.font_families) or style.has_absolute_font_size then return end
	local keyword_ratio = is_monospace and context.is_quirks_mode and QUIRKS_MONOSPACE_FONT_SIZE_RATIOS[style.font_size_keyword] or (is_monospace and MONOSPACE_FONT_SIZE_RATIOS or FONT_SIZE_RATIOS)[style.font_size_keyword]
	style.font_size = keyword_ratio and context.default_font_size * keyword_ratio or style.font_size * (is_monospace and MONOSPACE_FONT_SIZE_SCALE or 1 / MONOSPACE_FONT_SIZE_SCALE)
end
define("font-weight", INHERITED, function(target, source) target.font_weight = source.font_weight end, function(tokens)
	local keyword, first_token = values.get_keyword(tokens), tokens[1]
	if keyword == "normal" then return function(context) context.style.font_weight = 400 end end
	if keyword == "bold" then return function(context) context.style.font_weight = 700 end end
	-- CSS Fonts 4, 2.2.1.
	if keyword == "bolder" then return function(context)
		local parent_weight = context.parent_style.font_weight
		context.style.font_weight = parent_weight < 350 and 400 or parent_weight < 550 and 700 or math.max(parent_weight, 900)
	end end
	if keyword == "lighter" then return function(context)
		local parent_weight = context.parent_style.font_weight
		context.style.font_weight = parent_weight < 100 and parent_weight or parent_weight < 550 and 100 or parent_weight < 750 and 400 or 700
	end end
	if not first_token or #tokens > 1 or first_token.token_type ~= "number" or first_token.number < 1 or first_token.number > 1000 then return nil end
	return function(context) context.style.font_weight = first_token.number end
end)
define_keyword_property("font-style", INHERITED, "normal italic oblique", function(target, source) target.is_italic = source.is_italic end, function(style, keyword) style.is_italic = keyword ~= "normal" end)
define("line-height", INHERITED, function(target, source) target.line_height_factor, target.line_height_px = source.line_height_factor, source.line_height_px end, function(tokens)
	if values.get_keyword(tokens) == "normal" then return function(context) context.style.line_height_factor, context.style.line_height_px = nil, nil end end
	local sum = values.parse_length(tokens, { allows_percentage = true, allows_number = true })
	if not sum then return nil end
	local factor = sum[""]
	if factor then
		if factor < 0 then return nil end
		return function(context) context.style.line_height_factor, context.style.line_height_px = factor, nil end
	end
	return function(context)
		local length = resolve_length(sum, context)
		context.style.line_height_factor, context.style.line_height_px = nil, math.max(0, length.px + length.percentage * context.style.font_size / 100)
	end
end)
local function define_text_spacing(name, copy, set)
	--: is(name, String); is(copy, CopyValue); is(set, Function({ Style, Number }, {}))
	--: returns()
	define(name, INHERITED, copy, function(tokens, allows_quirks)
		if values.get_keyword(tokens) == "normal" then return function(context) set(context.style, 0) end end
		local sum = values.parse_length(tokens, { allows_negative = true, is_unit_optional = allows_quirks })
		return sum and function(context) set(context.style, resolve_length_px(sum, context)) end or nil
	end)
end
define_text_spacing("letter-spacing", function(target, source) target.letter_spacing = source.letter_spacing end, function(style, value) style.letter_spacing = value end)
define_text_spacing("word-spacing", function(target, source) target.word_spacing = source.word_spacing end, function(style, value) style.word_spacing = value end)

define("color", INHERITED, function(target, source) target.color = source.color end, function(tokens)
	local color = values.parse_color(tokens)
	return color and function(context) context.style.color = resolve_color(color, context) or context.parent_style.color end or nil
end)
-- -webkit-center and the like also align blocks, as <center> does.
define("text-align", INHERITED, function(target, source) target.text_align, target.aligns_descendant_blocks = source.text_align, source.aligns_descendant_blocks end, function(tokens)
	local keyword = values.get_keyword(tokens) or ""
	local unprefixed_keyword, has_webkit_prefix = keyword:match("^%-webkit%-(%a+)$"), keyword:find("^%-webkit%-") ~= nil
	if type(unprefixed_keyword) == "string" then keyword = unprefixed_keyword end
	-- For <th>: centered unless an ancestor sets text-align.
	if keyword == "-internal-center" then return function(context)
		if context.parent_style.text_align == "start" then context.style.text_align = "center" else context.style.text_align = context.parent_style.text_align end
	end end
	if has_webkit_prefix and not (keyword == "left" or keyword == "right" or keyword == "center") or not (keyword == "left" or keyword == "right" or keyword == "center" or keyword == "justify" or keyword == "start" or keyword == "end") then return nil end
	return function(context) context.style.text_align, context.style.aligns_descendant_blocks = keyword, has_webkit_prefix end
end)
define("text-indent", INHERITED, function(target, source) target.text_indent = source.text_indent end, function(tokens, allows_quirks)
	local sum = values.parse_length(tokens, { allows_percentage = true, allows_negative = true, is_unit_optional = allows_quirks })
	return sum and function(context) context.style.text_indent = resolve_length(sum, context) end or nil
end)
define_keyword_property("text-transform", INHERITED, "none uppercase lowercase capitalize", function(target, source) target.text_transform = source.text_transform end, function(style, keyword) style.text_transform = keyword end)

local DECORATION_LINES = parse_set("underline overline line-through")
define("text-decoration-line", NOT_INHERITED, function(target, source) target.text_decoration_lines = source.text_decoration_lines end, function(tokens)
	local lines = {}
	--: is(lines, List(String))
	if values.get_keyword(tokens) ~= "none" then
		local seen_keywords = {}
		--: is(seen_keywords, Set(String))
		for _, part_tokens in ipairs(values.split_by_whitespace(tokens)) do
			local keyword = values.get_keyword(part_tokens)
			if not keyword or not DECORATION_LINES[keyword] or seen_keywords[keyword] then return nil end
			lines[#lines + 1], seen_keywords[keyword] = keyword, true
		end
		if #lines == 0 then return nil end
	end
	return function(context) context.style.text_decoration_lines = lines end
end)
define_keyword_property("text-decoration-style", NOT_INHERITED, "solid double dotted dashed", function(target, source) target.text_decoration_style = source.text_decoration_style end, function(style, keyword) style.text_decoration_style = keyword end)
define("text-decoration-color", NOT_INHERITED, function(target, source) target.text_decoration_color = source.text_decoration_color end, function(tokens)
	local color = values.parse_color(tokens)
	return color and function(context) context.style.text_decoration_color = resolve_color(color, context) end or nil
end)
define("text-decoration-thickness", NOT_INHERITED, function(target, source) target.text_decoration_thickness = source.text_decoration_thickness end, function(tokens)
	if values.get_keyword(tokens) == "auto" then return function(context) context.style.text_decoration_thickness = nil end end
	local sum = values.parse_length(tokens, { allows_percentage = true })
	return sum and function(context)
		local length = resolve_length(sum, context)
		context.style.text_decoration_thickness = { resolve_length_px = length.px + length.percentage * context.style.font_size / 100 }
	end or nil
end)
define("text-underline-offset", INHERITED, function(target, source) target.text_underline_offset = source.text_underline_offset end, function(tokens)
	if values.get_keyword(tokens) == "auto" then return function(context) context.style.text_underline_offset = nil end end
	local sum = values.parse_length(tokens, { allows_percentage = true, allows_negative = true })
	return sum and function(context)
		local length = resolve_length(sum, context)
		context.style.text_underline_offset = length.px + length.percentage * context.style.font_size / 100
	end or nil
end)
define_keyword_property("white-space", INHERITED, "normal nowrap pre pre-wrap pre-line", function(target, source) target.white_space = source.white_space end, function(style, keyword) style.white_space = keyword end)
define_keyword_property("overflow-wrap", INHERITED, "normal break-word anywhere", function(target, source) target.overflow_wrap = source.overflow_wrap end, function(style, keyword) style.overflow_wrap = keyword end)
define_keyword_property("word-break", INHERITED, "normal break-all break-word", function(target, source) target.word_break = source.word_break end, function(style, keyword) style.word_break = keyword end)
define_keyword_property("hyphens", INHERITED, "none manual", function(target, source) target.hyphens = source.hyphens end, function(style, keyword) style.hyphens = keyword end)
define("tab-size", INHERITED, function(target, source) target.tab_size, target.tab_size_px = source.tab_size, source.tab_size_px end, function(tokens)
	local first_token = tokens[1]
	if first_token and #tokens == 1 and first_token.token_type == "number" and first_token.number >= 0 then return function(context) context.style.tab_size, context.style.tab_size_px = first_token.number, nil end end
	local sum = values.parse_length(tokens, {})
	return sum and function(context) context.style.tab_size_px = resolve_length_px(sum, context) end or nil
end)
define("vertical-align", NOT_INHERITED, function(target, source) target.vertical_align, target.vertical_align_offset = source.vertical_align, source.vertical_align_offset end, function(tokens, allows_quirks)
	local keyword = values.get_keyword(tokens)
	if keyword then
		if not parse_set("baseline sub super top text-top middle bottom text-bottom")[keyword] then return nil end
		return function(context) context.style.vertical_align, context.style.vertical_align_offset = keyword, ZERO end
	end
	local sum = values.parse_length(tokens, { allows_percentage = true, allows_negative = true, is_unit_optional = allows_quirks })
	return sum and function(context) context.style.vertical_align, context.style.vertical_align_offset = "length", resolve_length(sum, context) end or nil
end)
define_keyword_property("direction", INHERITED, "ltr rtl", function(target, source) target.is_rtl = source.is_rtl end, function(style, keyword) style.is_rtl = keyword == "rtl" end)
define_keyword_property("unicode-bidi", NOT_INHERITED, "normal isolate plaintext", function(target, source) target.unicode_bidi = source.unicode_bidi end, function(style, keyword) style.unicode_bidi = keyword end)

-- Lists and tables ---------------------------------------------------------------------------------------------------------

local LIST_STYLE_TYPES = parse_set("none disclosure-open disclosure-closed disc circle square decimal decimal-leading-zero lower-alpha lower-latin upper-alpha upper-latin lower-roman upper-roman lower-greek")
define("list-style-type", INHERITED, function(target, source) target.list_style_type, target.list_style_text = source.list_style_type, source.list_style_text end, function(tokens)
	local first_token = tokens[1]
	if first_token and #tokens == 1 and first_token.token_type == "string" then return function(context) context.style.list_style_type, context.style.list_style_text = "text", first_token.text end end
	local keyword = values.get_keyword(tokens)
	if not keyword or not LIST_STYLE_TYPES[keyword] then return nil end
	return function(context) context.style.list_style_type, context.style.list_style_text = keyword, "" end
end)
define("list-style-image", INHERITED, function() end, function(tokens) return values.get_keyword(tokens) == "none" and function() end or nil end)
define_keyword_property("list-style-position", INHERITED, "inside outside", function(target, source) target.is_marker_inside = source.is_marker_inside end, function(style, keyword) style.is_marker_inside = keyword == "inside" end)
define_keyword_property("border-collapse", INHERITED, "collapse separate", function(target, source) target.has_collapsed_borders = source.has_collapsed_borders end, function(style, keyword) style.has_collapsed_borders = keyword == "collapse" end)
define("border-spacing", INHERITED, function(target, source) target.border_spacing_x, target.border_spacing_y = source.border_spacing_x, source.border_spacing_y end, function(tokens, allows_quirks)
	local parts = values.split_by_whitespace(tokens)
	local first, second = parts[1], parts[2]
	if not first or #parts > 2 then return nil end
	local x = values.parse_length(first, { is_unit_optional = allows_quirks })
	local y = second and values.parse_length(second, { is_unit_optional = allows_quirks }) or not second and x or nil
	if not x or not y then return nil end
	return function(context) context.style.border_spacing_x, context.style.border_spacing_y = math.floor(resolve_length_px(x, context)), math.floor(resolve_length_px(y, context)) end
end)
define_keyword_property("caption-side", INHERITED, "top bottom", function(target, source) target.is_caption_at_bottom = source.is_caption_at_bottom end, function(style, keyword) style.is_caption_at_bottom = keyword == "bottom" end)
define_keyword_property("empty-cells", INHERITED, "show hide", function(target, source) target.hides_empty_cells = source.hides_empty_cells end, function(style, keyword) style.hides_empty_cells = keyword == "hide" end)
define_keyword_property("table-layout", NOT_INHERITED, "auto fixed", function(target, source) target.has_fixed_table_layout = source.has_fixed_table_layout end, function(style, keyword) style.has_fixed_table_layout = keyword == "fixed" end)

define("content", NOT_INHERITED, function(target, source) target.content_items = source.content_items end, function(tokens)
	local keyword = values.get_keyword(tokens)
	if keyword == "normal" or keyword == "none" then return function(context) context.style.content_items = nil end end
	local content_items = {}
	--: is(content_items, List(ContentItem))
	for _, token in ipairs(tokens) do
		local lowercase_keyword = token.token_type == "ident" and token.text:lower() or ""
		if token.token_type == "string" then content_items[#content_items + 1] = { discriminator = "text", text = token.text }
		elseif lowercase_keyword == "open-quote" then content_items[#content_items + 1] = { discriminator = "open-quote", text = "" }
		elseif lowercase_keyword == "close-quote" then content_items[#content_items + 1] = { discriminator = "close-quote", text = "" }
		elseif token.token_type ~= "whitespace" then return nil end
	end
	return function(context) context.style.content_items = content_items end
end)
define("quotes", INHERITED, function(target, source) target.quotes = source.quotes end, function(tokens)
	local keyword = values.get_keyword(tokens)
	if keyword == "auto" then return function(context) context.style.quotes = nil end end
	local quotes = {}
	--: is(quotes, List(String))
	if keyword ~= "none" then
		for _, token in ipairs(tokens) do if token.token_type == "string" then quotes[#quotes + 1] = token.text elseif token.token_type ~= "whitespace" then return nil end end
		if #quotes == 0 or #quotes % 2 == 1 then return nil end
	end
	return function(context) context.style.quotes = quotes end
end)
-- pages.page_painter fills the canvas with the color for the scheme.
define("color-scheme", INHERITED, function(target, source) target.color_scheme = source.color_scheme end, function(tokens)
	local allows_light, allows_dark = false, false
	for _, part_tokens in ipairs(values.split_by_whitespace(tokens)) do
		local keyword = values.get_keyword(part_tokens)
		if keyword == "light" then allows_light = true elseif keyword == "dark" then allows_dark = true elseif keyword ~= "only" and keyword ~= "normal" then return nil end
	end
	return function(context) context.style.color_scheme = allows_dark and (context.prefers_dark or not allows_light) and "dark" or "light" end
end)

-- Properties without an effect here ------------------------------------------------------------------------------------------

-- Properties for printing, for interaction that documents don't have, hints to the browser, and those that only matter with a value that is
-- unsupported.
local PROPERTIES_WITHOUT_EFFECT = parse_set([[cursor transition transition-behavior transition-delay transition-duration transition-property transition-timing-function -webkit-transition -webkit-transition-delay
	-webkit-transition-duration -webkit-transition-property -webkit-transition-timing-function    -moz-transition-timing-function
	-webkit-text-size-adjust text-size-adjust orphans widows page page-break-after page-break-before page-break-inside -webkit-font-smoothing -webkit-tap-highlight-color print-color-adjust
	-webkit-print-color-adjust color-adjust pointer-events resize user-select -webkit-user-select -webkit-user-drag -webkit-user-modify will-change scroll-behavior text-rendering touch-action
	overscroll-behavior overscroll-behavior-x overscroll-behavior-y overscroll-behavior-block overscroll-behavior-inline caret-color caret-shape caret-animation speak overflow-anchor scroll-margin scroll-margin-top scroll-margin-right
	scroll-margin-bottom scroll-margin-left scroll-margin-block scroll-margin-block-start scroll-margin-block-end scroll-margin-inline scroll-margin-inline-start scroll-margin-inline-end scroll-padding scroll-padding-top
	scroll-padding-right scroll-padding-bottom scroll-padding-left scroll-snap-align scroll-snap-stop -webkit-box-orient outline-offset background-position background-position-x background-position-y background-repeat background-size
	background-attachment background-origin background-clip -webkit-background-size -webkit-background-origin fill stroke image-orientation interpolate-size
	flex flex-basis flex-direction flex-flow flex-grow flex-shrink flex-wrap order align-content align-items align-self justify-content justify-items justify-self place-content place-items place-self gap row-gap grid-gap
	-webkit-flex -webkit-flex-basis -webkit-flex-direction -webkit-flex-flow -webkit-flex-grow -webkit-flex-shrink -webkit-flex-wrap -webkit-order -webkit-align-content -webkit-align-items -webkit-align-self -webkit-justify-content
	-webkit-box-align -webkit-box-flex -webkit-box-pack -webkit-box-direction    -moz-box-direction
	grid grid-area grid-auto-columns grid-auto-flow grid-auto-rows grid-column grid-column-end grid-column-start grid-row grid-row-end grid-row-start grid-template grid-template-areas grid-template-columns grid-template-rows]])

-- Properties of which we support only this initial value.
local ONLY_SUPPORTED_KEYWORDS = { ["font-variant"] = "normal", ["font-variant-caps"] = "normal", ["font-variant-numeric"] = "normal", ["font-variant-ligatures"] = "normal", ["font-variant-position"] = "normal", ["font-variant-east-asian"] = "normal", ["font-kerning"] = "auto",
	["font-stretch"] = "normal", ["font-feature-settings"] = "normal", ["font-variation-settings"] = "normal", ["font-size-adjust"] = "none", ["outline-style"] = "none", transform = "none", ["-webkit-transform"] = "none", filter = "none", ["-webkit-filter"] = "none", ["clip-path"] = "none",
	["mix-blend-mode"] = "normal", ["writing-mode"] = "horizontal-tb", ["column-count"] = "auto", ["column-width"] = "auto", ["text-align-last"] = "auto", ["animation-name"] = "none", animation = "none", ["-webkit-animation"] = "none", ["object-fit"] = "fill", ["aspect-ratio"] = "auto",
	["text-overflow"] = "clip", ["border-image-source"] = "none", ["border-image"] = "none", ["mask-image"] = "none", mask = "none", ["backdrop-filter"] = "none", isolation = "auto", ["background-blend-mode"] = "normal", ["-webkit-text-fill-color"] = "currentcolor", ["line-break"] = "auto",
	["text-emphasis-style"] = "none", appearance = "none", ["-webkit-appearance"] = "none", ["text-justify"] = "auto", ["shape-outside"] = "none", clip = "auto", contain = "none", ["image-rendering"] = "auto", zoom = "normal", ["hanging-punctuation"] = "none",
	["-webkit-line-clamp"] = "none", ["box-decoration-break"] = "slice", ["-webkit-box-decoration-break"] = "slice", ["text-decoration-skip-ink"] = "auto", ["text-orientation"] = "mixed", ["content-visibility"] = "visible", rotate = "none", scale = "none", translate = "none", perspective = "none" }
--: is(ONLY_SUPPORTED_KEYWORDS, Map(String, String))
for name, supported_keyword in pairs(ONLY_SUPPORTED_KEYWORDS) do
	define(name, NOT_INHERITED, function() end, function(tokens)
		local first_token = tokens[1]
		if values.get_keyword(tokens) == supported_keyword or name == "zoom" and first_token and #tokens == 1 and first_token.number == 1 and first_token.token_type == "number" then return function() end end
		return nil
	end)
end
for name in ("z-index transform-origin -webkit-transform-origin break-after break-before break-inside column-gap grid-column-gap column-fill column-rule column-rule-color column-rule-style column-rule-width object-position backface-visibility -webkit-backface-visibility animation-duration animation-delay animation-timing-function animation-iteration-count animation-direction animation-fill-mode animation-play-state"):gmatch("%S+") do
	PROPERTIES_WITHOUT_EFFECT[name] = true
end

-- Shorthands ----------------------------------------------------------------------------------------------------------------

--: ParseShorthand = Function({ List(Token), Boolean }, { Optional(Map(String, List(Token))) })
-- Returns the values for longhands by name, or nil if the value isn't supported or invalid.
-- longhand_names: all that it sets; those without a value are reset to the initial one. has_unsupported_values: browsers accept parts that
-- none of the longhands accept.
--: Shorthand = { longhand_names = List(String), parse = ParseShorthand, has_unsupported_values = Optional(Boolean) }
local SHORTHANDS = {}
--: is(SHORTHANDS, Map(String, Shorthand))

-- Creates a separator for values that are assembled here.
local function create_token(token_type)
	--: is(token_type, String)
	--: returns(Token)
	return { token_type = token_type, text = token_type == "whitespace" and " " or token_type, number = 0, unit = "", start_byte = 0, is_whole = false }
end

local function define_four_sides_shorthand(name, prefix, suffix)
	--: is(name, String); is(prefix, String); is(suffix, String)
	--: returns()
	local longhand_names = { prefix .. "top" .. suffix, prefix .. "right" .. suffix, prefix .. "bottom" .. suffix, prefix .. "left" .. suffix }
	--: is(longhand_names, List(String))
	SHORTHANDS[name] = { longhand_names = longhand_names, parse = function(tokens)
		local parts, values_by_name = values.split_by_whitespace(tokens), {}
		--: is(values_by_name, Map(String, List(Token)))
		local top = parts[1]
		if not top or #parts > 4 or #top == 0 then return nil end
		local right = parts[2] or top
		local bottom, left = parts[3] or top, parts[4] or right
		for i, side_tokens in ipairs({ top, right, bottom, left }) do values_by_name[longhand_names[i] or ""] = side_tokens end
		return values_by_name
	end }
end
define_four_sides_shorthand("margin", "margin-", "")
define_four_sides_shorthand("inset", "", "")
define_four_sides_shorthand("padding", "padding-", "")
define_four_sides_shorthand("border-width", "border-", "-width")
define_four_sides_shorthand("border-style", "border-", "-style")
define_four_sides_shorthand("border-color", "border-", "-color")

local function define_pair_shorthand(name, first_name, second_name)
	--: is(name, String); is(first_name, String); is(second_name, String)
	--: returns()
	SHORTHANDS[name] = { longhand_names = { first_name, second_name }, parse = function(tokens)
		local parts = values.split_by_whitespace(tokens)
		local first = parts[1]
		if not first or #parts > 2 or #first == 0 then return nil end
		return { [first_name] = first, [second_name] = parts[2] or first }
	end }
end
define_pair_shorthand("margin-inline", "margin-inline-start", "margin-inline-end")
define_pair_shorthand("margin-block", "margin-top", "margin-bottom")
define_pair_shorthand("padding-inline", "padding-inline-start", "padding-inline-end")
define_pair_shorthand("padding-block", "padding-top", "padding-bottom")
define_pair_shorthand("overflow", "overflow-x", "overflow-y")

-- Whether we support this value of the property.
local function is_valid_value(name, tokens, allows_quirks)
	--: is(name, String); is(tokens, List(Token)); is(allows_quirks, Boolean)
	--: returns(Boolean)
	local property = PROPERTIES[name]
	return property ~= nil and property.parse(tokens, allows_quirks) ~= nil
end

local function define_border_shorthand(name, side_prefixes)
	--: is(name, String); is(side_prefixes, List(String))
	--: returns()
	local longhand_names = {}
	--: is(longhand_names, List(String))
	for _, side in ipairs(side_prefixes) do for _, aspect in ipairs({ "-width", "-style", "-color" }) do longhand_names[#longhand_names + 1] = side .. aspect end end
	SHORTHANDS[name] = { longhand_names = longhand_names, parse = function(tokens, allows_quirks)
		local values_by_name = {}
		--: is(values_by_name, Map(String, List(Token)))
		local seen_aspects = {}
		--: is(seen_aspects, Set(String))
		for _, part_tokens in ipairs(values.split_by_whitespace(tokens)) do
			local matching_aspect = nil
			for _, aspect in ipairs({ "-width", "-style", "-color" }) do
				if not matching_aspect and not seen_aspects[aspect] and is_valid_value("border-top" .. aspect, part_tokens, allows_quirks) then matching_aspect = aspect end
			end
			if not matching_aspect then return nil end
			seen_aspects[matching_aspect] = true
			for _, side in ipairs(side_prefixes) do values_by_name[side .. matching_aspect] = part_tokens end
		end
		return next(seen_aspects) and values_by_name or nil
	end }
end
define_border_shorthand("border", { "border-top", "border-right", "border-bottom", "border-left" })
for _, side in ipairs({ "border-top", "border-right", "border-bottom", "border-left", "border-inline-start", "border-inline-end" }) do define_border_shorthand(side, { side }) end
define_border_shorthand("border-block", { "border-top", "border-bottom" })
define_border_shorthand("border-inline", { "border-inline-start", "border-inline-end" })
define_border_shorthand("border-block-start", { "border-top" })
define_border_shorthand("border-block-end", { "border-bottom" })

local CORNER_RADIUS_PROPERTIES = { "border-top-left-radius", "border-top-right-radius", "border-bottom-right-radius", "border-bottom-left-radius" }
--: is(CORNER_RADIUS_PROPERTIES, List(String))
SHORTHANDS["border-radius"] = { longhand_names = CORNER_RADIUS_PROPERTIES, parse = function(tokens)
	local axes, values_by_name = css.split_tokens(tokens, "/"), {}
	--: is(values_by_name, Map(String, List(Token)))
	local function parse_four_radii(axis_tokens)
		--: is(axis_tokens, List(Token))
		--: returns(Optional(List(List(Token))))
		local parts = values.split_by_whitespace(axis_tokens)
		local first = parts[1]
		if not first or #first == 0 or #parts > 4 then return nil end
		local second = parts[2] or first
		return { first, second, parts[3] or first, parts[4] or second }
	end
	local horizontal = parse_four_radii(axes[1] or {})
	local vertical = axes[2] and parse_four_radii(axes[2]) or not axes[2] and horizontal or nil
	if not horizontal or not vertical or #axes > 2 then return nil end
	for i, name in ipairs(CORNER_RADIUS_PROPERTIES) do
		local radius_tokens = {}
		--: is(radius_tokens, List(Token))
		for _, token in ipairs(horizontal[i] or {}) do radius_tokens[#radius_tokens + 1] = token end
		radius_tokens[#radius_tokens + 1] = create_token("whitespace")
		for _, token in ipairs(vertical[i] or {}) do radius_tokens[#radius_tokens + 1] = token end
		values_by_name[name] = radius_tokens
	end
	return values_by_name
end }

-- In this legacy property, two values are the two radii of an ellipse.
SHORTHANDS["-webkit-border-radius"] = { longhand_names = CORNER_RADIUS_PROPERTIES, parse = function(tokens, allows_quirks)
	local parts, shorthand = values.split_by_whitespace(tokens), SHORTHANDS["border-radius"]
	local first, second = parts[1], parts[2]
	if not shorthand then return nil end
	if not first or not second or #parts > 2 then return shorthand.parse(tokens, allows_quirks) end
	local radius_tokens = {}
	--: is(radius_tokens, List(Token))
	for _, token in ipairs(first) do radius_tokens[#radius_tokens + 1] = token end
	radius_tokens[#radius_tokens + 1] = create_token("/")
	for _, token in ipairs(second) do radius_tokens[#radius_tokens + 1] = token end
	return shorthand.parse(radius_tokens, allows_quirks)
end }

-- Assigns each part of the value to the first longhand that accepts it.
local function define_any_order_shorthand(name, longhand_names)
	--: is(name, String); is(longhand_names, List(String))
	--: returns()
	SHORTHANDS[name] = { longhand_names = longhand_names, parse = function(tokens, allows_quirks)
		local values_by_name = {}
		--: is(values_by_name, Map(String, List(Token)))
		local parts = values.split_by_whitespace(tokens)
		if #(parts[1] or {}) == 0 then return nil end
		for _, part_tokens in ipairs(parts) do
			local is_matched = false
			for _, longhand_name in ipairs(longhand_names) do
				if not is_matched and not values_by_name[longhand_name] and is_valid_value(longhand_name, part_tokens, allows_quirks) then values_by_name[longhand_name], is_matched = part_tokens, true end
			end
			if not is_matched then return nil end
		end
		return values_by_name
	end }
end
define_any_order_shorthand("outline", { "outline-style", "outline-width", "outline-color" })
define("outline-width", NOT_INHERITED, function() end, function(tokens, allows_quirks) return (BORDER_WIDTHS[values.get_keyword(tokens) or ""] or values.parse_length(tokens, { is_unit_optional = allows_quirks })) and function() end or nil end)
define("outline-color", NOT_INHERITED, function() end, function(tokens) return (values.parse_color(tokens) or values.get_keyword(tokens) == "auto" or values.get_keyword(tokens) == "invert") and function() end or nil end)
PROPERTIES_WITHOUT_EFFECT["outline-color"] = nil

SHORTHANDS["list-style"] = { longhand_names = { "list-style-type", "list-style-position", "list-style-image" }, parse = function(tokens, allows_quirks)
	local values_by_name, none_count = {}, 0
	--: is(values_by_name, Map(String, List(Token)))
	for _, part_tokens in ipairs(values.split_by_whitespace(tokens)) do
		if values.get_keyword(part_tokens) == "none" then none_count = none_count + 1
		elseif not values_by_name["list-style-position"] and is_valid_value("list-style-position", part_tokens, allows_quirks) then values_by_name["list-style-position"] = part_tokens
		elseif not values_by_name["list-style-type"] and is_valid_value("list-style-type", part_tokens, allows_quirks) then values_by_name["list-style-type"] = part_tokens
		else return nil end
	end
	if none_count > 0 and not values_by_name["list-style-type"] then values_by_name["list-style-type"] = css.tokenize("none") end
	return values_by_name
end }

local TEXT_DECORATION_LONGHANDS = { "text-decoration-line", "text-decoration-style", "text-decoration-color", "text-decoration-thickness" }
--: is(TEXT_DECORATION_LONGHANDS, List(String))
SHORTHANDS["text-decoration"] = { longhand_names = TEXT_DECORATION_LONGHANDS, parse = function(tokens, allows_quirks)
	local values_by_name, line_tokens = {}, {}
	--: is(values_by_name, Map(String, List(Token))); is(line_tokens, List(Token))
	for _, part_tokens in ipairs(values.split_by_whitespace(tokens)) do
		if is_valid_value("text-decoration-line", part_tokens, allows_quirks) then
			if #line_tokens > 0 then line_tokens[#line_tokens + 1] = create_token("whitespace") end
			for _, token in ipairs(part_tokens) do line_tokens[#line_tokens + 1] = token end
		elseif not values_by_name["text-decoration-style"] and is_valid_value("text-decoration-style", part_tokens, allows_quirks) then values_by_name["text-decoration-style"] = part_tokens
		elseif not values_by_name["text-decoration-color"] and is_valid_value("text-decoration-color", part_tokens, allows_quirks) then values_by_name["text-decoration-color"] = part_tokens
		elseif not values_by_name["text-decoration-thickness"] and is_valid_value("text-decoration-thickness", part_tokens, allows_quirks) then values_by_name["text-decoration-thickness"] = part_tokens
		else return nil end
	end
	if #line_tokens > 0 then values_by_name["text-decoration-line"] = line_tokens end
	return values_by_name
end }

-- Only colors are supported, not images.
SHORTHANDS.background = { longhand_names = { "background-color", "background-image" }, has_unsupported_values = true, parse = function(tokens, allows_quirks)
	local values_by_name = {}
	--: is(values_by_name, Map(String, List(Token)))
	local layer_keywords = parse_set("repeat repeat-x repeat-y no-repeat scroll fixed local center top bottom left right border-box padding-box content-box round space")
	-- The parts of background-position have to be adjacent.
	local position_part_count, last_position_index = 0, 0
	for i, part_tokens in ipairs(values.split_by_whitespace(tokens)) do
		local keyword = values.get_keyword(part_tokens)
		if values.parse_length(part_tokens, { allows_percentage = true, allows_negative = true }) or keyword == "left" or keyword == "right" or keyword == "top" or keyword == "bottom" or keyword == "center" then
			position_part_count = position_part_count + 1
			if position_part_count > 4 or position_part_count > 1 and last_position_index ~= i - 1 then return nil end
			last_position_index = i
		end
		if not values_by_name["background-color"] and is_valid_value("background-color", part_tokens, allows_quirks) then values_by_name["background-color"] = part_tokens
		elseif keyword == "none" and not values_by_name["background-image"] then values_by_name["background-image"] = part_tokens
		elseif not (keyword and layer_keywords[keyword] and keyword ~= "content-box" and keyword ~= "padding-box") and not values.parse_length(part_tokens, { allows_percentage = true, allows_negative = true }) then return nil end
	end
	return values_by_name
end }

local FONT_LONGHANDS = { "font-style", "font-weight", "font-size", "line-height", "font-family", "font-variant", "font-stretch" }
--: is(FONT_LONGHANDS, List(String))
SHORTHANDS.font = { longhand_names = FONT_LONGHANDS, has_unsupported_values = true, parse = function(tokens, allows_quirks)
	local values_by_name, position = {}, 1
	--: is(values_by_name, Map(String, List(Token)))
	-- The parts before the font size can have any order.
	while true do
		local token = tokens[position]
		if not token then return nil end
		if token.token_type == "whitespace" then position = position + 1
		else
			local single_token = { token }
			--: is(single_token, List(Token))
			if token.token_type == "ident" and token.text:lower() == "normal" then position = position + 1
			elseif is_valid_value("font-style", single_token, allows_quirks) then values_by_name["font-style"], position = single_token, position + 1
			elseif is_valid_value("font-weight", single_token, allows_quirks) and (token.token_type == "ident" or token.token_type == "number") then values_by_name["font-weight"], position = single_token, position + 1
			else break end
		end
	end
	local font_size_tokens, line_height_tokens, is_after_slash = {}, {}, false
	--: is(font_size_tokens, List(Token)); is(line_height_tokens, List(Token))
	while true do
		local token = tokens[position]
		if not token then return nil end
		if token.token_type == "/" then
			is_after_slash, position = true, position + 1
			local next_token = tokens[position]
			if next_token and next_token.token_type == "whitespace" then position = position + 1 end
		elseif token.token_type == "whitespace" then
			local next_token = tokens[position + 1]
			position = position + 1
			if not next_token or next_token.token_type ~= "/" then break end
		else
			local value_tokens = is_after_slash and line_height_tokens or font_size_tokens
			if token.token_type == "function" then
				value_tokens[#value_tokens + 1] = token
				local block_tokens, next_position = css.get_block_contents(tokens, position)
				for _, inner_token in ipairs(block_tokens) do value_tokens[#value_tokens + 1] = inner_token end
				value_tokens[#value_tokens + 1] = create_token(")")
				position = next_position
			else value_tokens[#value_tokens + 1], position = token, position + 1 end
		end
	end
	local family_tokens = {}
	--: is(family_tokens, List(Token))
	for family_position = position, #tokens do
		local token = tokens[family_position]
		if token then family_tokens[#family_tokens + 1] = token end
	end
	if #family_tokens == 0 or not is_valid_value("font-size", font_size_tokens, allows_quirks) then return nil end
	values_by_name["font-size"], values_by_name["font-family"] = font_size_tokens, family_tokens
	if is_after_slash then values_by_name["line-height"] = line_height_tokens end
	return values_by_name
end }

-- Prefixed, legacy and flow-relative names whose meaning doesn't depend on the direction, as we only support horizontal-tb.
local PROPERTY_ALIASES = { ["word-wrap"] = "overflow-wrap", ["-webkit-box-sizing"] = "box-sizing", ["-webkit-box-shadow"] = "box-shadow",
	["-webkit-opacity"] = "opacity", ["margin-block-start"] = "margin-top", ["margin-block-end"] = "margin-bottom", ["padding-block-start"] = "padding-top", ["padding-block-end"] = "padding-bottom", ["inline-size"] = "width", ["block-size"] = "height", ["min-inline-size"] = "min-width",
	["max-inline-size"] = "max-width", ["min-block-size"] = "min-height", ["max-block-size"] = "max-height", ["-webkit-margin-start"] = "margin-inline-start", ["-webkit-margin-end"] = "margin-inline-end", ["-webkit-padding-start"] = "padding-inline-start", ["-webkit-padding-end"] = "padding-inline-end",
	 ["-webkit-margin-before"] = "margin-top", ["-webkit-margin-after"] = "margin-bottom",
	["-webkit-border-top-left-radius"] = "border-top-left-radius", ["-webkit-border-top-right-radius"] = "border-top-right-radius", ["-webkit-border-bottom-left-radius"] = "border-bottom-left-radius", ["-webkit-border-bottom-right-radius"] = "border-bottom-right-radius",
	["border-block-start-width"] = "border-top-width", ["border-block-start-style"] = "border-top-style", ["border-block-start-color"] = "border-top-color", ["border-block-end-width"] = "border-bottom-width", ["border-block-end-style"] = "border-bottom-style", ["border-block-end-color"] = "border-bottom-color" }
--: is(PROPERTY_ALIASES, Map(String, String))

-- The physical properties for the direction `ltr` and for `rtl`.
local FLOW_RELATIVE_PROPERTIES = {}
--: is(FLOW_RELATIVE_PROPERTIES, Map(String, { String, String }))
for _, name_parts in ipairs({ { "margin-inline-", "margin-", "" }, { "padding-inline-", "padding-", "" }, { "border-inline-", "border-", "-width" }, { "border-inline-", "border-", "-style" }, { "border-inline-", "border-", "-color" } }) do
	local flow_relative_prefix, physical_prefix, suffix = name_parts[1] or "", name_parts[2] or "", name_parts[3] or ""
	FLOW_RELATIVE_PROPERTIES[flow_relative_prefix .. "start" .. suffix] = { physical_prefix .. "left" .. suffix, physical_prefix .. "right" .. suffix }
	FLOW_RELATIVE_PROPERTIES[flow_relative_prefix .. "end" .. suffix] = { physical_prefix .. "right" .. suffix, physical_prefix .. "left" .. suffix }
end

-- Such as "margin-inline-start" -> "margin-left". Returns other names as they are.
function M.get_physical_property(name, is_rtl)
	--: is(name, String); is(is_rtl, Boolean)
	--: returns(String)
	local ltr_and_rtl = FLOW_RELATIVE_PROPERTIES[name]
	return ltr_and_rtl and (is_rtl and ltr_and_rtl[2] or ltr_and_rtl[1]) or name
end

-- Properties that have to be applied before all others, in this order, as other values depend on them.
M.EARLY_PROPERTIES = { "direction", "color-scheme", "font-family", "font-size", "color" }
--: is(M.EARLY_PROPERTIES, List(String))
local IS_EARLY_PROPERTY = {}
--: is(IS_EARLY_PROPERTY, Set(String))
for _, name in ipairs(M.EARLY_PROPERTIES) do IS_EARLY_PROPERTY[name] = true end
function M.is_early_property(name)
	--: is(name, String)
	--: returns(Boolean)
	return IS_EARLY_PROPERTY[name] == true
end

function M.copy_value(name, target, source)
	--: is(name, String); is(target, Style); is(source, Style)
	--: returns()
	local property = PROPERTIES[name]
	if property then property.copy(target, source) end
end

-- Parsing --------------------------------------------------------------------------------------------------------------------

local CSS_WIDE_KEYWORDS = parse_set("inherit initial unset revert revert-layer")

local NO_BORDER = { width = 3, style = "none", color = nil }
--: is(NO_BORDER, BorderSide)
local NO_RADIUS = { horizontal = ZERO, vertical = ZERO }
--: is(NO_RADIUS, CornerRadius)

function M.create_initial_style(font_size, is_dark)
	--: is(font_size, Number); is(is_dark, Boolean)
	--: returns(Style)
	return { display = "inline", is_rtl = false, has_quirky_margin_top = false, has_quirky_margin_bottom = false, margin_top = ZERO, margin_right = ZERO, margin_bottom = ZERO, margin_left = ZERO, padding_top = ZERO, padding_right = ZERO, padding_bottom = ZERO, padding_left = ZERO, border_top = NO_BORDER, border_right = NO_BORDER,
		border_bottom = NO_BORDER, border_left = NO_BORDER, border_top_left_radius = NO_RADIUS, border_top_right_radius = NO_RADIUS, border_bottom_right_radius = NO_RADIUS, border_bottom_left_radius = NO_RADIUS, width = nil, height = nil, min_width = ZERO, max_width = nil, min_height = ZERO, max_height = nil,
		has_border_box = false, color = is_dark and 0xFFFFFFFF or 0xFF000000, background_color = 0, font_size = font_size, font_families = { "serif" }, font_weight = 400, is_italic = false, line_height_factor = nil, line_height_px = nil, letter_spacing = 0, word_spacing = 0, text_align = "start", text_indent = ZERO, text_transform = "none",
		text_decorations = {}, text_decoration_lines = {}, text_decoration_style = "solid", text_decoration_color = nil, text_decoration_thickness = nil, text_underline_offset = nil, white_space = "normal", overflow_wrap = "normal", word_break = "normal", tab_size = 8, tab_size_px = nil, vertical_align = "baseline", vertical_align_offset = ZERO,
		list_style_type = "disc", list_style_text = "", is_marker_inside = false, has_collapsed_borders = false, border_spacing_x = 0, border_spacing_y = 0, is_caption_at_bottom = false, hides_empty_cells = false, has_fixed_table_layout = false, is_visible = true, overflow_x = "visible", overflow_y = "visible", opacity = 1,
		box_shadows = {}, text_shadows = {}, content_items = nil, quotes = nil, font_size_keyword = "medium", has_absolute_font_size = false, unicode_bidi = "normal", color_scheme = is_dark and "dark" or "light", hyphens = "manual", aligns_descendant_blocks = false, float = "none", clear = "none", is_relatively_positioned = false, has_inset = false }
end

-- Creates a Style with the inherited properties of the parent and the initial values of all others.
function M.create_inherited_style(parent_style)
	--: is(parent_style, Style)
	--: returns(Style)
	local style = M.create_initial_style(16, parent_style.color_scheme == "dark")
	for _, property in pairs(PROPERTIES) do if property.is_inherited then property.copy(style, parent_style) end end
	style.text_decorations = parent_style.text_decorations
	return style
end

local function create_longhand_value(name, apply)
	--: is(name, String); is(apply, Optional(ApplyValue))
	--: returns(LonghandValue)
	return { name = name, apply = apply }
end

local function create_css_wide_value(name, keyword)
	--: is(name, String); is(keyword, String)
	--: returns(LonghandValue)
	-- We don't support these, as the user agent's values aren't available here.
	if keyword == "revert" or keyword == "revert-layer" then return create_longhand_value(name, nil) end
	return create_longhand_value(name, function(context)
		local physical_name = M.get_physical_property(name, context.style.is_rtl)
		local property = PROPERTIES[physical_name]
		if not property then return end
		if keyword == "inherit" or keyword == "unset" and property.is_inherited then property.copy(context.style, context.parent_style)
		else property.copy(context.style, M.create_initial_style(context.default_font_size * (name == "font-size" and is_monospace_only(context.style.font_families) and MONOSPACE_FONT_SIZE_SCALE or 1), context.style.color_scheme == "dark")) end
	end)
end

-- Whether no browser accepts this value of a shorthand, as one of its parts is invalid for each longhand. False if that isn't certain.
local function is_invalid_shorthand(name, shorthand, tokens)
	--: is(name, String); is(shorthand, Shorthand); is(tokens, List(Token))
	--: returns(Boolean)
	if values.is_invalid(name, tokens) then return true end
	if shorthand.has_unsupported_values then return false end
	for _, part_tokens in ipairs(values.split_by_whitespace(tokens)) do
		local is_invalid = true
		for _, longhand_name in ipairs(shorthand.longhand_names) do is_invalid = is_invalid and values.is_invalid(longhand_name, part_tokens) end
		if is_invalid then return true end
	end
	return false
end

-- Properties that accept lengths without a unit in quirks mode (Quirks Mode, 3.2), and the ones for colors without "#" that
-- HASHLESS_COLOR_PROPERTIES has.
local UNITLESS_LENGTH_PROPERTIES = parse_set([[border-spacing border-top-width border-right-width border-bottom-width border-left-width border-width bottom font-size height left letter-spacing margin margin-top margin-right margin-bottom margin-left
	max-height max-width min-height min-width padding padding-top padding-right padding-bottom padding-left right text-indent top vertical-align width word-spacing
	background-color color border-top-color border-right-color border-bottom-color border-left-color border-color]])
local HASHLESS_COLOR_PROPERTIES = parse_set("background-color color border-top-color border-right-color border-bottom-color border-left-color")
-- Returns a color without "#" as a hash token, or nil if it isn't one (Quirks Mode, 3.1).
local function create_hash_token(token)
	--: is(token, Optional(Token))
	--: returns(Optional(Token))
	if not token then return nil end
	local hex_digits = ""
	if token.token_type == "ident" then hex_digits = token.text
	elseif (token.token_type == "number" or token.token_type == "dimension") and token.is_whole and token.number >= 0 then
		hex_digits = ("%d"):format(token.number) .. token.unit
		hex_digits = ("0"):rep(6 - #hex_digits) .. hex_digits
	end
	if #hex_digits ~= 3 and #hex_digits ~= 6 or hex_digits:find("%X") then return nil end
	return { token_type = "hash", text = hex_digits, number = 0, unit = "", start_byte = token.start_byte, is_whole = false }
end

local function apply_by_direction(apply_ltr, apply_rtl)
	--: is(apply_ltr, ApplyValue); is(apply_rtl, ApplyValue)
	--: returns(ApplyValue)
	return function(context) if context.style.is_rtl then apply_rtl(context) else apply_ltr(context) end end
end

-- Returns the values for each longhand that the declaration sets, or an empty list if browsers would ignore it or it has no effect here.
-- allows_quirks: for quirks mode and legacy attributes, where lengths need no unit and colors no "#".
function M.parse_declaration(name, tokens, allows_quirks)
	--: is(name, String); is(tokens, List(Token)); is(allows_quirks, Boolean)
	--: returns(List(LonghandValue))
	local longhands = {}
	--: is(longhands, List(LonghandValue))
	if not browser_names.properties[name] then return longhands end
	if PROPERTIES_WITHOUT_EFFECT[name] then return longhands end
	allows_quirks = allows_quirks and UNITLESS_LENGTH_PROPERTIES[name] == true
	name = PROPERTY_ALIASES[name] or name
	local shorthand, keyword = SHORTHANDS[name], values.get_keyword(tokens)
	if name == "all" then return { create_longhand_value(name, nil) } end
	if shorthand then
		if keyword and CSS_WIDE_KEYWORDS[keyword] then
			for i, longhand_name in ipairs(shorthand.longhand_names) do longhands[i] = create_css_wide_value(longhand_name, keyword) end
			return longhands
		end
		local values_by_name = shorthand.parse(tokens, allows_quirks)
		if values_by_name then
			for _, longhand_name in ipairs(shorthand.longhand_names) do
				local property, value_tokens = PROPERTIES[M.get_physical_property(longhand_name, false)], values_by_name[longhand_name]
				local rtl_property = FLOW_RELATIVE_PROPERTIES[longhand_name] and PROPERTIES[M.get_physical_property(longhand_name, true)]
				local apply = value_tokens and property and property.parse(value_tokens, allows_quirks) or nil
				local only_token = value_tokens and #value_tokens == 1 and value_tokens[1] or nil
				if only_token and property and not apply and allows_quirks and HASHLESS_COLOR_PROPERTIES[longhand_name] and name == "border-color" then
					local hash_token = create_hash_token(only_token)
					apply = hash_token and property.parse({ hash_token }, allows_quirks) or nil
				end
				if apply and rtl_property and value_tokens then apply = apply_by_direction(apply, rtl_property.parse(value_tokens, allows_quirks) or apply) end
				if value_tokens and not apply then
					if values.is_invalid(longhand_name, value_tokens) then return {} end
					longhands[#longhands + 1] = create_longhand_value(longhand_name, nil)
				else longhands[#longhands + 1] = value_tokens and create_longhand_value(longhand_name, apply) or create_css_wide_value(longhand_name, "initial") end
			end
			return longhands
		end
		if is_invalid_shorthand(name, shorthand, tokens) then return longhands end
		for i, longhand_name in ipairs(shorthand.longhand_names) do longhands[i] = create_longhand_value(longhand_name, nil) end
		return longhands
	end
	if keyword and CSS_WIDE_KEYWORDS[keyword] then return { create_css_wide_value(name, keyword) } end
	local property = PROPERTIES[M.get_physical_property(name, false)]
	local rtl_property = FLOW_RELATIVE_PROPERTIES[name] and PROPERTIES[M.get_physical_property(name, true)]
	if not property then
		if values.is_invalid(name, tokens) then return longhands end
		return { create_longhand_value(name, nil) }
	end
	local apply = property.parse(tokens, allows_quirks)
	if not apply and allows_quirks and HASHLESS_COLOR_PROPERTIES[name] and #tokens == 1 then
		local hash_token = create_hash_token(tokens[1])
		if hash_token then apply = property.parse({ hash_token }, allows_quirks) end
	end
	if not apply and values.is_invalid(name, tokens) then return longhands end
	longhands[1] = create_longhand_value(name, apply and rtl_property and apply_by_direction(apply, rtl_property.parse(tokens, allows_quirks) or apply) or apply)
	return longhands
end

-- Whether browsers support a value for a property.
function M.check_browser_support(name, tokens)
	--: is(name, String); is(tokens, List(Token))
	--: returns(OneOf("yes", "no", "unknown"))
	if name:sub(1, 2) == "--" then return "yes" end
	if not browser_names.properties[name] then return "no" end
	local first_token, accepted_keywords = tokens[1], browser_values.accepted_keywords_by_property[name]
	if first_token and #tokens == 1 and first_token.token_type == "ident" and accepted_keywords and accepted_keywords[first_token.text:lower()] then return "yes" end
	if values.is_invalid(name, tokens) then return "no" end
	local longhands = M.parse_declaration(name, tokens, false)
	for _, longhand in ipairs(longhands) do if not longhand.apply then return "unknown" end end
	return #longhands > 0 and "yes" or "unknown"
end

-- Lists all property names that we support, and those that have no effect here, both sorted.
function M.list_property_names()
	--: returns(List(String), List(String))
	local supported_names, names_without_effect = {}, {}
	--: is(supported_names, List(String)); is(names_without_effect, List(String))
	for name in pairs(PROPERTIES) do supported_names[#supported_names + 1] = name end
	for name in pairs(SHORTHANDS) do supported_names[#supported_names + 1] = name end
	for name in pairs(PROPERTY_ALIASES) do supported_names[#supported_names + 1] = name end
	for name in pairs(FLOW_RELATIVE_PROPERTIES) do supported_names[#supported_names + 1] = name end
	for name in pairs(PROPERTIES_WITHOUT_EFFECT) do if not PROPERTIES[name] then names_without_effect[#names_without_effect + 1] = name end end
	table.sort(supported_names)
	table.sort(names_without_effect)
	return supported_names, names_without_effect
end

return M
