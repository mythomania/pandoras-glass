-- Computes the CSS properties of SVG elements from presentation attributes, <style> elements and `style` attributes (SVG 2, 6), and parses
-- the value types that several properties share.
local affine = require("draw.affine")
local css = require("pages.css")
local harfbuzz = require("text.harfbuzz")
local media_queries = require("pages.media")
local paths = require("svg.paths")
local css_selectors = require("pages.selectors")
local dom_tree = require("pages.dom_tree")
local css_values = require("pages.css_values")

local M = {}

--: local Affine = harfbuzz.AffineTransform
--: local Element = dom_tree.Element
-- Property names and their values as written, without the properties that have no value here. font-size is the exception: a number in CSS
-- pixels. Custom properties (--name) are included.
--: SvgStyle = Map(String, String)
--: SvgDeclaration = { property_name = String, property_value = String, is_important = Boolean }
--: SvgStyleRule = { selector = css_selectors.Selector, appearance_order = Number, rule_declarations = List(SvgDeclaration) }
-- rules_by_key: The key is something that every element matching the rule has, such as "class a", "id b", "name rect" or "any ".
--: SvgStyleRules = { rules_by_key = Map(String, List(SvgStyleRule)), has_rules = Boolean }

local function create_word_set(text)
	--: is(text, String)
	--: returns(Set(String))
	local words = {} --: is(words, Set(String))
	for word in text:gmatch("%S+") do words[word] = true end
	return words
end

local INHERITED_PROPERTIES = create_word_set([[clip-rule color color-interpolation color-interpolation-filters cursor direction dominant-baseline fill fill-opacity fill-rule font-family font-size font-stretch font-style font-variant font-weight
	image-rendering letter-spacing line-height marker-end marker-mid marker-start paint-order shape-rendering stroke stroke-dasharray stroke-dashoffset stroke-linecap stroke-linejoin stroke-miterlimit stroke-opacity stroke-width
	text-align text-anchor text-rendering visibility white-space word-spacing writing-mode]])
local NON_INHERITED_PROPERTIES = create_word_set([[alignment-baseline baseline-shift clip-path display filter flood-color flood-opacity isolation mask mask-type mix-blend-mode opacity overflow stop-color stop-opacity text-decoration
	text-decoration-line transform transform-origin unicode-bidi vector-effect]])
-- Properties that aren't read from attributes here: whoever needs them reads the attribute as well.
local GEOMETRY_PROPERTIES = create_word_set("x y width height cx cy r rx ry d")
local FONT_SIZE_KEYWORDS_PX = { ["xx-small"] = 9, ["x-small"] = 10, small = 13, medium = 16, large = 18, ["x-large"] = 24, ["xx-large"] = 32 } --: is(FONT_SIZE_KEYWORDS_PX, Map(String, Number))
local DEFAULT_FONT_SIZE_PX = 16
local PIXELS_PER_UNIT = { px = 1, pt = 4 / 3, pc = 16, mm = 96 / 25.4, cm = 96 / 2.54, ["in"] = 96, q = 96 / 101.6 } --: is(PIXELS_PER_UNIT, Map(String, Number))

-- Returns the length in user units, or nil if the text isn't a number with a supported unit. percentage_base: The length that 100 % is.
function M.parse_length(text, percentage_base, font_size_px)
	--: is(text, Optional(String)); is(percentage_base, Number); is(font_size_px, Number)
	--: returns(Optional(Number))
	if not text then return nil end
	local number_text, unit = text:match("^%s*([+-]?[%d.]+[eE]?[+-]?%d*)%s*(%%?%a*)%s*$")
	-- "1em" isn't a number with an exponent.
	if not number_text or not tonumber((number_text:gsub("^%+", ""))) then number_text, unit = text:match("^%s*([+-]?[%d.]+)%s*(%%?%a*)%s*$") end
	local value = number_text and tonumber((number_text:gsub("^%+", "")))
	if not value or value ~= value or math.abs(value) == math.huge then return nil end
	local unit_name = (unit or ""):lower()
	if unit_name == "" then return value end
	if unit_name == "%" then return value * percentage_base / 100 end
	if unit_name == "em" then return value * font_size_px elseif unit_name == "rem" then return value * DEFAULT_FONT_SIZE_PX elseif unit_name == "ex" or unit_name == "ch" then return value * font_size_px / 2 end
	local pixels_per_unit = PIXELS_PER_UNIT[unit_name]
	return pixels_per_unit and value * pixels_per_unit or nil
end

-- Returns 0.5 for both "0.5" and "50%", and default_value if the text is neither a number nor a percentage.
function M.parse_number_or_percentage(text, default_value)
	--: is(text, Optional(String)); is(default_value, Number)
	--: returns(Number)
	local number_text, unit = (text or ""):match("^%s*([+-]?[%d.]+[eE]?[+-]?%d*)%s*(%%?)%s*$")
	local value = number_text and tonumber((number_text:gsub("^%+", "")))
	if not value or value ~= value then return default_value end
	return unit == "%" and value / 100 or value
end

local cached_argb_colors, cached_color_count = {}, 0 --: is(cached_argb_colors, Map(String, Number))
-- Cached instead of a color: the text is currentcolor, or it isn't a color.
local CURRENT_COLOR, NO_COLOR = -1, -2
-- Returns red, green, blue and alpha, each from 0 to 1 and not premultiplied, or nil if the text isn't a color. style: Where currentcolor
-- takes its color from. Without it, currentcolor is black.
function M.parse_color(text, style)
	--: is(text, String); is(style, Optional(SvgStyle))
	--: returns(Optional(Number), Optional(Number), Optional(Number), Optional(Number))
	local argb = cached_argb_colors[text]
	if not argb then
		local css_color = css_values.parse_color(css.trim_whitespace(css.tokenize(text)))
		-- System colors are black, so that an image looks the same everywhere.
		argb = not css_color and NO_COLOR or css_color and (css_color.argb or css_color.system_color and 0xff000000) or CURRENT_COLOR
		cached_color_count = cached_color_count + 1
		if cached_color_count > 10000 then cached_argb_colors, cached_color_count = {}, 0 end
		cached_argb_colors[text] = argb
	end
	if argb == NO_COLOR then return nil end
	if argb == CURRENT_COLOR then
		local current_color = style and style.color
		if not current_color or current_color:lower() == "currentcolor" then return 0, 0, 0, 1 end
		return M.parse_color(current_color, nil)
	end
	return math.floor(argb / 65536) % 256 / 255, math.floor(argb / 256) % 256 / 255, argb % 256 / 255, math.floor(argb / 16777216) / 255
end

-- Parses the `transform` attribute or property. Returns the identity if the text is nil or any of its functions is invalid.
function M.parse_transform(text)
	--: is(text, Optional(String))
	--: returns(Affine)
	local transform = { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 } --: is(transform, Affine)
	for function_name, arguments_text in (text or ""):gmatch("(%a+)%s*(%b())") do
		-- The CSS property has units, the attribute doesn't.
		local arguments = paths.parse_numbers((arguments_text:sub(2, -2):gsub("(%d)px", "%1"):gsub("(%d)deg", "%1")))
		local a, b, c, d, e, f = arguments[1] or 0, arguments[2], arguments[3], arguments[4], arguments[5], arguments[6]
		local function_transform = nil --: is(function_transform, Optional(Affine))
		if function_name == "matrix" and b and c and d and e and f then function_transform = { a = a, b = b, c = c, d = d, e = e, f = f }
		elseif function_name == "translate" then function_transform = { a = 1, b = 0, c = 0, d = 1, e = a, f = b or 0 }
		elseif function_name == "translateX" then function_transform = { a = 1, b = 0, c = 0, d = 1, e = a, f = 0 }
		elseif function_name == "translateY" then function_transform = { a = 1, b = 0, c = 0, d = 1, e = 0, f = a }
		elseif function_name == "scale" and arguments[1] then function_transform = { a = a, b = 0, c = 0, d = b or a, e = 0, f = 0 }
		elseif function_name == "scaleX" and arguments[1] then function_transform = { a = a, b = 0, c = 0, d = 1, e = 0, f = 0 }
		elseif function_name == "scaleY" and arguments[1] then function_transform = { a = 1, b = 0, c = 0, d = a, e = 0, f = 0 }
		elseif function_name == "rotate" then
			local x, y, cosine, sine = b or 0, c or 0, math.cos(math.rad(a)), math.sin(math.rad(a))
			function_transform = { a = cosine, b = sine, c = -sine, d = cosine, e = x - cosine * x + sine * y, f = y - sine * x - cosine * y }
		elseif function_name == "skewX" then function_transform = { a = 1, b = 0, c = math.tan(math.rad(a)), d = 1, e = 0, f = 0 }
		elseif function_name == "skewY" then function_transform = { a = 1, b = math.tan(math.rad(a)), c = 0, d = 1, e = 0, f = 0 } end
		if not function_transform then return { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 } end
		transform = affine.multiply(transform, function_transform)
	end
	return transform
end

-- Expands the shorthands `marker` and `font`. Drops properties that aren't supported.
local function add_longhand_declarations(declarations, property_name, value_tokens, is_important)
	--: is(declarations, List(SvgDeclaration)); is(property_name, String); is(value_tokens, List(css.Token)); is(is_important, Boolean)
	--: returns()
	if property_name == "marker" then
		for _, marker_property in ipairs({ "marker-start", "marker-mid", "marker-end" }) do declarations[#declarations + 1] = { property_name = marker_property, property_value = css.serialize_tokens(value_tokens), is_important = is_important } end
	elseif property_name == "font" then
		local token_index = 1
		while token_index <= #value_tokens do
			local token = value_tokens[token_index]
			if not token then break end
			local keyword = token.text:lower()
			if token.token_type == "dimension" or token.token_type == "percentage" or FONT_SIZE_KEYWORDS_PX[keyword] or keyword == "smaller" or keyword == "larger" then break end
			if keyword == "italic" or keyword == "oblique" then declarations[#declarations + 1] = { property_name = "font-style", property_value = keyword, is_important = is_important }
			elseif keyword == "bold" or keyword == "bolder" or keyword == "lighter" or token.token_type == "number" then declarations[#declarations + 1] = { property_name = "font-weight", property_value = keyword, is_important = is_important } end
			token_index = token_index + 1
		end
		local size_token = value_tokens[token_index]
		if not size_token then return end
		declarations[#declarations + 1] = { property_name = "font-size", property_value = css.serialize_tokens({ size_token }), is_important = is_important }
		token_index = token_index + 1
		local slash_token = value_tokens[token_index]
		if slash_token and slash_token.token_type == "whitespace" then slash_token = value_tokens[token_index + 1] end
		if slash_token and slash_token.token_type == "/" then
			while token_index <= #value_tokens and (value_tokens[token_index] or slash_token).token_type ~= "dimension" and (value_tokens[token_index] or slash_token).token_type ~= "number" and (value_tokens[token_index] or slash_token).token_type ~= "percentage" and (value_tokens[token_index] or slash_token).token_type ~= "ident" do token_index = token_index + 1 end
			token_index = token_index + 1
		end
		local family_tokens = {} --: is(family_tokens, List(css.Token))
		for i = token_index, #value_tokens do family_tokens[#family_tokens + 1] = value_tokens[i] end
		declarations[#declarations + 1] = { property_name = "font-family", property_value = css.serialize_tokens(css.trim_whitespace(family_tokens)), is_important = is_important }
	elseif INHERITED_PROPERTIES[property_name] or NON_INHERITED_PROPERTIES[property_name] or GEOMETRY_PROPERTIES[property_name] or property_name:sub(1, 2) == "--" then declarations[#declarations + 1] = { property_name = property_name, property_value = css.serialize_tokens(value_tokens), is_important = is_important } end
end

local function convert_declarations(declarations)
	--: is(declarations, List(css.Declaration))
	--: returns(List(SvgDeclaration))
	local longhand_declarations = {} --: is(longhand_declarations, List(SvgDeclaration))
	for _, declaration in ipairs(declarations) do add_longhand_declarations(longhand_declarations, declaration.name, declaration.value_tokens, declaration.is_important) end
	return longhand_declarations
end

-- Fixed, so that an image looks the same everywhere.
local MEDIA_SETTING = { viewport_width = 1000, viewport_height = 1000, screen_width = 1000, screen_height = 1000, device_pixel_ratio = 1, prefers_dark = false, default_font_size = DEFAULT_FONT_SIZE_PX, get_zero_width_ratio = function() return 0.5 end } --: is(MEDIA_SETTING, media_queries.MediaEnvironment)

-- Reads all <style> elements in the tree. Rules in @media count if they match a screen with light colors.
function M.collect_style_rules(svg_element)
	--: is(svg_element, Element)
	--: returns(SvgStyleRules)
	local rules_by_key, rule_count = {}, 0 --: is(rules_by_key, Map(String, List(SvgStyleRule)))
	local function add_rules(css_rules)
		--: is(css_rules, List(css.Rule))
		--: returns()
		for _, css_rule in ipairs(css_rules) do
			if css_rule.discriminator == "style_rule" then
				local rule_declarations, rule_selectors = convert_declarations(css_rule.declarations), css_selectors.parse(css_rule.prelude) or {}
				for _, selector in ipairs(#rule_declarations > 0 and rule_selectors or {}) do
					local key_kind, key_name = css_selectors.get_required_feature(selector)
					local key = key_kind .. " " .. key_name
					local rules_with_key = rules_by_key[key] or {}
					rule_count = rule_count + 1
					rules_with_key[#rules_with_key + 1], rules_by_key[key] = { selector = selector, appearance_order = rule_count, rule_declarations = rule_declarations }, rules_with_key
				end
			elseif css_rule.name == "media" then
				if media_queries.evaluate(css_rule.prelude, MEDIA_SETTING) == "yes" then add_rules(css_rule.rules) end
			else end
		end
	end
	for _, style_element in ipairs(dom_tree.list_descendant_elements_by_name(svg_element, "style")) do
		local media_type = style_element.attributes.type
		if not media_type or media_type == "" or media_type:lower():find("^text/css") then add_rules(css.parse_style_sheet(dom_tree.get_text_content(style_element))) end
	end
	return { rules_by_key = rules_by_key, has_rules = rule_count > 0 }
end

local cached_style_attributes, cached_style_attribute_count = {}, 0 --: is(cached_style_attributes, Map(String, List(SvgDeclaration)))

-- Replaces var(--name, fallback). The depth limit ends variables that refer to each other.
local function substitute_variables(value, style, depth)
	--: is(value, String); is(style, SvgStyle); is(depth, Number)
	--: returns(String)
	if depth > 8 then return "" end
	return (value:gsub("var(%b())", function(arguments_text)
		local variable_name, comma, fallback = arguments_text:sub(2, -2):match("^%s*(%-%-[^%s,]+)%s*(,?)(.*)$")
		local variable_value = style[variable_name or ""]
		if variable_value then return substitute_variables(variable_value, style, depth + 1) end
		return comma == "," and substitute_variables(fallback or "", style, depth + 1) or "none"
	end))
end

-- parent_style: The computed style of the parent element, or nil for the root.
function M.compute_style(style_rules, element, parent_style)
	--: is(style_rules, SvgStyleRules); is(element, Element); is(parent_style, Optional(SvgStyle))
	--: returns(SvgStyle)
	local style, attributes = {}, element.attributes --: is(style, SvgStyle)
	if parent_style then for property_name, property_value in pairs(parent_style) do if INHERITED_PROPERTIES[property_name] or property_name:sub(1, 2) == "--" then style[property_name] = property_value end end end
	local function set_property(property_name, property_value)
		--: is(property_name, String); is(property_value, String)
		--: returns()
		local keyword = property_value:lower()
		if keyword == "inherit" then style[property_name] = parent_style and parent_style[property_name]
		elseif keyword == "initial" or keyword == "unset" or keyword == "revert" then style[property_name] = INHERITED_PROPERTIES[property_name] and keyword ~= "initial" and parent_style and parent_style[property_name] or nil
		else style[property_name] = property_value end
	end
	for property_name, property_value in pairs(attributes) do if INHERITED_PROPERTIES[property_name] or NON_INHERITED_PROPERTIES[property_name] then set_property(property_name, property_value) end end
	local important_declarations = {} --: is(important_declarations, List(SvgDeclaration))
	local function apply_declarations(declarations)
		--: is(declarations, List(SvgDeclaration))
		--: returns()
		for _, declaration in ipairs(declarations) do if declaration.is_important then important_declarations[#important_declarations + 1] = declaration else set_property(declaration.property_name, declaration.property_value) end end
	end
	if style_rules.has_rules then
		local matching_rules = {} --: is(matching_rules, List(SvgStyleRule))
		local function add_matching_rules(key)
			--: is(key, String)
			--: returns()
			for _, style_rule in ipairs(style_rules.rules_by_key[key] or {}) do if css_selectors.match(style_rule.selector, element, false) == "yes" then matching_rules[#matching_rules + 1] = style_rule end end
		end
		add_matching_rules("any ")
		add_matching_rules("type " .. element.name)
		if attributes.id then add_matching_rules("id " .. attributes.id) end
		for class_name in (attributes.class or ""):gmatch("%S+") do add_matching_rules("class " .. class_name) end
		table.sort(matching_rules, function(rule, other_rule)
			if rule.selector.specificity ~= other_rule.selector.specificity then return rule.selector.specificity < other_rule.selector.specificity end
			return rule.appearance_order < other_rule.appearance_order
		end)
		for _, matching_rule in ipairs(matching_rules) do apply_declarations(matching_rule.rule_declarations) end
	end
	local style_attribute = attributes.style
	if style_attribute then
		local attribute_declarations = cached_style_attributes[style_attribute]
		if not attribute_declarations then
			attribute_declarations = convert_declarations(css.parse_style_attribute(style_attribute))
			cached_style_attribute_count = cached_style_attribute_count + 1
			if cached_style_attribute_count > 10000 then cached_style_attributes, cached_style_attribute_count = {}, 0 end
			cached_style_attributes[style_attribute] = attribute_declarations
		end
		apply_declarations(attribute_declarations)
	end
	for _, declaration in ipairs(important_declarations) do set_property(declaration.property_name, declaration.property_value) end
	for property_name, property_value in pairs(style) do if property_value:find("var(", 1, true) and property_name:sub(1, 2) ~= "--" then style[property_name] = substitute_variables(property_value, style, 0) end end
	local font_size, parent_font_size_px = style["font-size"], M.parse_length(parent_style and parent_style["font-size"], 0, DEFAULT_FONT_SIZE_PX) or DEFAULT_FONT_SIZE_PX
	if font_size then
		local keyword = font_size:lower()
		local font_size_px = FONT_SIZE_KEYWORDS_PX[keyword] or keyword == "smaller" and parent_font_size_px / 1.2 or keyword == "larger" and parent_font_size_px * 1.2 or M.parse_length(font_size, parent_font_size_px, parent_font_size_px) or parent_font_size_px
		style["font-size"] = ("%.6g"):format(math.max(0, font_size_px))
	end
	return style
end

return M
