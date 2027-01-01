-- Parses the CSS value types that several properties share: lengths, colors and keywords.
local css = require("pages.css")
local browser_values = require("pages.browser_css_values")

local M = {}

--: local Token = css.Token
-- A length as the sum of an amount of each unit: "px", "%", "em", "rem", "ch", "vw" and "vh", and "" for a number without a unit.
-- Other supported units are converted to these.
--: LengthSum = Map(String, Number)
-- px + percentage % of what the property defines percentages to be relative to.
--: Length = { px = Number, percentage = Number }
-- What relative units are relative to, in CSS pixels. zero_width_ratio: the advance of the glyph "0" divided by the font size.
--: LengthContext = { font_size = Number, root_font_size = Number, viewport_width = Number, viewport_height = Number, zero_width_ratio = Number }
-- argb: 0xAARRGGBB, or nil for currentcolor and for a system_color.
-- system_color: "canvas", "canvastext" or "linktext", which depend on the color scheme, or "body" for the text color of <body>.
--: Color = { argb = Optional(Number), system_color = Optional(String) }
--: LengthOptions = { allows_percentage = Optional(Boolean), allows_negative = Optional(Boolean), allows_number = Optional(Boolean), is_unit_optional = Optional(Boolean) }

local floor, max, min = math.floor, math.max, math.min

-- For each supported unit, the unit that it's converted to and by what factor (CSS Values 4, 6).
-- __qem is an em that marks a margin as quirky: pages.user_agent_styles uses it in quirks mode.
local CANONICAL_UNITS = { px = { "px", 1 }, cm = { "px", 96 / 2.54 }, mm = { "px", 96 / 25.4 }, q = { "px", 96 / 101.6 }, ["in"] = { "px", 96 }, pt = { "px", 96 / 72 }, pc = { "px", 16 },
	em = { "em", 1 }, __qem = { "em", 1 }, rem = { "rem", 1 }, ch = { "ch", 1 }, vw = { "vw", 1 }, vh = { "vh", 1 }, ["%"] = { "%", 1 } }
--: is(CANONICAL_UNITS, Map(String, { String, Number }))
-- Units that browsers support and we don't.
local UNSUPPORTED_UNITS = {}
--: is(UNSUPPORTED_UNITS, Set(String))
for unit in ("ex ic cap lh rlh rex rch ric rcap vmin vmax vi vb svw svh svi svb svmin svmax lvw lvh lvi lvb lvmin lvmax dvw dvh dvi dvb dvmin dvmax cqw cqh cqi cqb cqmin cqmax deg rad grad turn s ms hz khz dpi dpcm dppx x fr"):gmatch("%S+") do UNSUPPORTED_UNITS[unit] = true end

-- Returns the value in lowercase if it's a single identifier.
function M.get_keyword(tokens)
	--: is(tokens, List(Token))
	--: returns(Optional(String))
	local token = tokens[1]
	if token and #tokens == 1 and token.token_type == "ident" then return token.text:lower() end
	return nil
end

function M.split_by_whitespace(tokens)
	--: is(tokens, List(Token))
	--: returns(List(List(Token)))
	return css.split_tokens(tokens, "whitespace")
end

local function add_sums(a, b, sign)
	--: is(a, LengthSum); is(b, LengthSum); is(sign, Number)
	--: returns(LengthSum)
	local result = {}
	--: is(result, LengthSum)
	for unit, value in pairs(a) do result[unit] = value end
	for unit, value in pairs(b) do result[unit] = (result[unit] or 0) + sign * value end
	return result
end
local function multiply_sum(sum, factor)
	--: is(sum, LengthSum); is(factor, Number)
	--: returns(LengthSum)
	local result = {}
	--: is(result, LengthSum)
	for unit, value in pairs(sum) do result[unit] = value * factor end
	return result
end
-- Returns the number if the sum has no units.
local function get_plain_number(sum)
	--: is(sum, LengthSum)
	--: returns(Optional(Number))
	for unit in pairs(sum) do if unit ~= "" then return nil end end
	return sum[""] or 0
end

-- Whether both are numbers or both are lengths, as calc() can't add one to the other.
local function have_same_type(a, b)
	--: is(a, LengthSum); is(b, LengthSum)
	--: returns(Boolean)
	return (get_plain_number(a) ~= nil) == (get_plain_number(b) ~= nil)
end

local parse_calc_sum

local function parse_calc_value(tokens, position)
	--: is(tokens, List(Token)); is(position, Number)
	--: returns(Optional(LengthSum), Number)
	local token = tokens[position]
	if not token then return nil, position end
	if token.token_type == "number" then return { [""] = token.number }, position + 1
	elseif token.token_type == "percentage" then return { ["%"] = token.number }, position + 1
	elseif token.token_type == "dimension" then
		local unit = CANONICAL_UNITS[token.unit]
		if not unit then return nil, position end
		return { [unit[1]] = token.number * unit[2] }, position + 1
	elseif token.token_type == "(" or token.token_type == "function" and (token.text == "calc" or token.text == "-webkit-calc") then
		local block_tokens, next_position = css.get_block_contents(tokens, position)
		return parse_calc_sum(css.trim_whitespace(block_tokens)), next_position
	end
	return nil, position
end

local function find_operator(tokens, position)
	--: is(tokens, List(Token)); is(position, Number)
	--: returns(String, Number, Boolean)
	local token = tokens[position]
	local has_whitespace_before = token ~= nil and token.token_type == "whitespace"
	if has_whitespace_before then position = position + 1 end
	token = tokens[position]
	return token and token.token_type or "", position, has_whitespace_before
end

function parse_calc_sum(tokens)
	--: is(tokens, List(Token))
	--: returns(Optional(LengthSum))
	local function parse_calc_product(position)
		--: is(position, Number)
		--: returns(Optional(LengthSum), Number)
		local left, next_position = parse_calc_value(tokens, position)
		while left do
			local operator, operator_position = find_operator(tokens, next_position)
			if operator ~= "*" and operator ~= "/" then break end
			local token_after = tokens[operator_position + 1]
			local right, position_after_right = parse_calc_value(tokens, token_after and token_after.token_type == "whitespace" and operator_position + 2 or operator_position + 1)
			if not right then return nil, position end
			local left_number, right_number = get_plain_number(left), get_plain_number(right)
			if operator == "*" and right_number then left = multiply_sum(left, right_number) elseif operator == "*" and left_number then left = multiply_sum(right, left_number) elseif operator == "/" and right_number and right_number ~= 0 then left = multiply_sum(left, 1 / right_number) else return nil, position end
			next_position = position_after_right
		end
		return left, next_position
	end
	local total, position = parse_calc_product(1)
	while total and position <= #tokens do
		local operator, operator_position, has_whitespace_before = find_operator(tokens, position)
		local token_after = tokens[operator_position + 1]
		if operator == "" then break end
		if operator ~= "+" and operator ~= "-" or not has_whitespace_before or not token_after or token_after.token_type ~= "whitespace" then return nil end
		local right, position_after_right = parse_calc_product(operator_position + 2)
		if not right or not have_same_type(total, right) then return nil end
		total, position = add_sums(total, right, operator == "+" and 1 or -1), position_after_right
	end
	return total
end

-- Returns nil if it isn't a length that we support and that the options allow. Values in calc() may be negative even without
-- allows_negative.
function M.parse_length(tokens, options)
	--: is(tokens, List(Token)); is(options, LengthOptions)
	--: returns(Optional(LengthSum))
	local first_token = tokens[1]
	if not first_token or #tokens > 1 and first_token.token_type ~= "function" then return nil end
	if first_token.token_type == "(" then return nil end
	local length_sum, next_position = parse_calc_value(tokens, 1)
	if not length_sum or next_position <= #tokens then return nil end
	local number = get_plain_number(length_sum)
	if number then
		if options.allows_number then return length_sum end
		-- Without is_unit_optional, only 0 needs no unit.
		if first_token.token_type == "function" or number ~= 0 and not options.is_unit_optional then return nil end
		length_sum = { px = number }
		--: is(length_sum, LengthSum)
	end
	if length_sum["%"] and not options.allows_percentage then return nil end
	if not options.allows_negative and first_token.token_type ~= "function" then
		for _, value in pairs(length_sum) do if value < 0 then return nil end end
	end
	return length_sum
end

function M.resolve_length(length_sum, context)
	--: is(length_sum, LengthSum); is(context, LengthContext)
	--: returns(Length)
	return { px = (length_sum.px or 0) + (length_sum.em or 0) * context.font_size + (length_sum.rem or 0) * context.root_font_size + (length_sum.ch or 0) * context.font_size * context.zero_width_ratio + (length_sum.vw or 0) * context.viewport_width / 100 + (length_sum.vh or 0) * context.viewport_height / 100,
		percentage = length_sum["%"] or 0 }
end

-- Colors ------------------------------------------------------------------------------------------------------------------

-- The named colors of CSS Color 4, 6.1.
local NAMED_COLORS = {}
--: is(NAMED_COLORS, Map(String, Number))
for name, hex_digits in ([[aliceblue f0f8ff antiquewhite faebd7 aqua 00ffff aquamarine 7fffd4 azure f0ffff beige f5f5dc bisque ffe4c4 black 000000 blanchedalmond ffebcd blue 0000ff blueviolet 8a2be2 brown a52a2a
	burlywood deb887 cadetblue 5f9ea0 chartreuse 7fff00 chocolate d2691e coral ff7f50 cornflowerblue 6495ed cornsilk fff8dc crimson dc143c cyan 00ffff darkblue 00008b darkcyan 008b8b darkgoldenrod b8860b
	darkgray a9a9a9 darkgreen 006400 darkgrey a9a9a9 darkkhaki bdb76b darkmagenta 8b008b darkolivegreen 556b2f darkorange ff8c00 darkorchid 9932cc darkred 8b0000 darksalmon e9967a darkseagreen 8fbc8f
	darkslateblue 483d8b darkslategray 2f4f4f darkslategrey 2f4f4f darkturquoise 00ced1 darkviolet 9400d3 deeppink ff1493 deepskyblue 00bfff dimgray 696969 dimgrey 696969 dodgerblue 1e90ff firebrick b22222
	floralwhite fffaf0 forestgreen 228b22 fuchsia ff00ff gainsboro dcdcdc ghostwhite f8f8ff gold ffd700 goldenrod daa520 gray 808080 green 008000 greenyellow adff2f grey 808080 honeydew f0fff0 hotpink ff69b4
	indianred cd5c5c indigo 4b0082 ivory fffff0 khaki f0e68c lavender e6e6fa lavenderblush fff0f5 lawngreen 7cfc00 lemonchiffon fffacd lightblue add8e6 lightcoral f08080 lightcyan e0ffff lightgoldenrodyellow
	fafad2 lightgray d3d3d3 lightgreen 90ee90 lightgrey d3d3d3 lightpink ffb6c1 lightsalmon ffa07a lightseagreen 20b2aa lightskyblue 87cefa lightslategray 778899 lightslategrey 778899 lightsteelblue b0c4de
	lightyellow ffffe0 lime 00ff00 limegreen 32cd32 linen faf0e6 magenta ff00ff maroon 800000 mediumaquamarine 66cdaa mediumblue 0000cd mediumorchid ba55d3 mediumpurple 9370db mediumseagreen 3cb371
	mediumslateblue 7b68ee mediumspringgreen 00fa9a mediumturquoise 48d1cc mediumvioletred c71585 midnightblue 191970 mintcream f5fffa mistyrose ffe4e1 moccasin ffe4b5 navajowhite ffdead navy 000080
	oldlace fdf5e6 olive 808000 olivedrab 6b8e23 orange ffa500 orangered ff4500 orchid da70d6 palegoldenrod eee8aa palegreen 98fb98 paleturquoise afeeee palevioletred db7093 papayawhip ffefd5 peachpuff ffdab9
	peru cd853f pink ffc0cb plum dda0dd powderblue b0e0e6 purple 800080 rebeccapurple 663399 red ff0000 rosybrown bc8f8f royalblue 4169e1 saddlebrown 8b4513 salmon fa8072 sandybrown f4a460 seagreen 2e8b57
	seashell fff5ee sienna a0522d silver c0c0c0 skyblue 87ceeb slateblue 6a5acd slategray 708090 slategrey 708090 snow fffafa springgreen 00ff7f steelblue 4682b4 tan d2b48c teal 008080 thistle d8bfd8
	tomato ff6347 turquoise 40e0d0 violet ee82ee wheat f5deb3 white ffffff whitesmoke f5f5f5 yellow ffff00 yellowgreen 9acd32]]):gmatch("(%a+)%s+(%x+)") do NAMED_COLORS[name] = 0xFF000000 + (tonumber(hex_digits, 16) or 0) end

local function to_byte(value) return floor(max(0, min(value, 255)) + 0.5) end

-- Rounds and clamps. red, green, blue: from 0 to 255. alpha: from 0 to 1.
local function pack_argb(red, green, blue, alpha)
	return to_byte(alpha * 255) * 0x1000000 + to_byte(red) * 0x10000 + to_byte(green) * 0x100 + to_byte(blue)
end

local function parse_hex_color(hex_digits)
	--: is(hex_digits, String)
	--: returns(Optional(Number))
	if hex_digits:find("%X") then return nil end
	if #hex_digits == 3 or #hex_digits == 4 then hex_digits = hex_digits:gsub(".", "%0%0") end
	if #hex_digits == 6 then return 0xFF000000 + (tonumber(hex_digits, 16) or 0) end
	if #hex_digits ~= 8 then return nil end
	return (tonumber(hex_digits:sub(7), 16) or 0) * 0x1000000 + (tonumber(hex_digits:sub(1, 6), 16) or 0)
end

-- hue: in turns. saturation, lightness: from 0 to 1. Returns red, green and blue from 0 to 255.
local function hsl_to_rgb(hue, saturation, lightness)
	local function get_channel(n)
		local k = (n + hue * 12) % 12
		return lightness - saturation * min(lightness, 1 - lightness) * max(-1, min(k - 3, 9 - k, 1))
	end
	return get_channel(0) * 255, get_channel(8) * 255, get_channel(4) * 255
end

local UNITS_PER_TURN = { deg = 360, grad = 400, rad = 2 * math.pi, turn = 1 }
--: is(UNITS_PER_TURN, Map(String, Number))

local function parse_color_function(name, tokens)
	--: is(name, String); is(tokens, List(Token))
	--: returns(Optional(Number))
	local numbers, token_types, comma_count, slash_count = {}, {}, 0, 0
	--: is(numbers, List(Number)); is(token_types, List(String))
	local number_count_before_slash = 0
	for _, token in ipairs(tokens) do
		local token_type = token.token_type
		if token_type == "number" or token_type == "percentage" or token_type == "dimension" then
			local units_per_turn = UNITS_PER_TURN[token.unit]
			if token_type == "dimension" and not units_per_turn then return nil end
			numbers[#numbers + 1], token_types[#token_types + 1] = token_type == "dimension" and token.number / (units_per_turn or 1) or token.number, token_type
		elseif token_type == "ident" and token.text:lower() == "none" then numbers[#numbers + 1], token_types[#token_types + 1] = 0, "none"
		elseif token_type == "," then comma_count = comma_count + 1
		elseif token_type == "/" then slash_count, number_count_before_slash = slash_count + 1, #numbers
		elseif token_type ~= "whitespace" then return nil end
	end
	local first, second, third, alpha = numbers[1], numbers[2], numbers[3], numbers[4] or 1
	if not first or not second or not third or #numbers > 4 then return nil end
	if comma_count > 0 then
		if comma_count ~= #numbers - 1 or slash_count > 0 then return nil end
		for _, token_type in ipairs(token_types) do if token_type == "none" then return nil end end
	elseif slash_count ~= (#numbers == 4 and 1 or 0) or slash_count == 1 and number_count_before_slash ~= 3 then return nil end
	if token_types[4] == "percentage" then alpha = alpha / 100 elseif token_types[4] == "dimension" then return nil end
	alpha = max(0, min(alpha, 1))
	if name == "rgb" or name == "rgba" then
		for i = 1, 3 do
			if token_types[i] == "dimension" or comma_count > 0 and token_types[i] ~= token_types[1] then return nil end
		end
		return pack_argb(token_types[1] == "percentage" and first * 2.55 or first, token_types[2] == "percentage" and second * 2.55 or second, token_types[3] == "percentage" and third * 2.55 or third, alpha)
	end
	if token_types[1] == "percentage" or token_types[2] == "dimension" or token_types[3] == "dimension" or comma_count > 0 and (token_types[2] ~= "percentage" or token_types[3] ~= "percentage") then return nil end
	local red, green, blue = hsl_to_rgb((token_types[1] == "dimension" and first or first / 360) % 1, max(0, min(second / 100, 1)), max(0, min(third / 100, 1)))
	return pack_argb(red, green, blue, alpha)
end

-- Returns nil if it isn't a color that we support.
function M.parse_color(tokens)
	--: is(tokens, List(Token))
	--: returns(Optional(Color))
	local first_token = tokens[1]
	if not first_token then return nil end
	if first_token.token_type == "function" then
		local arguments, next_position = css.get_block_contents(tokens, 1)
		if next_position <= #tokens or not (first_token.text == "rgb" or first_token.text == "rgba" or first_token.text == "hsl" or first_token.text == "hsla") then return nil end
		local argb = parse_color_function(first_token.text, arguments)
		return argb and { argb = argb } or nil
	end
	if #tokens > 1 then return nil end
	if first_token.token_type == "hash" then
		local argb = parse_hex_color(first_token.text)
		return argb and { argb = argb } or nil
	end
	local name = M.get_keyword(tokens)
	if not name then return nil end
	if name == "currentcolor" then return { argb = nil } end
	if name == "transparent" then return { argb = 0 } end
	if name == "canvas" or name == "canvastext" or name == "linktext" then return { system_color = name } end
	if name == "-internal-quirk-inherit" then return { system_color = "body" } end
	if name == "-webkit-link" then return { system_color = "linktext" } end
	local argb = NAMED_COLORS[name]
	return argb and { argb = argb } or nil
end

-- Parses an attribute such as `bgcolor` by the HTML standard's "rules for parsing a legacy color value". Returns 0xFFRRGGBB.
function M.parse_legacy_color(text)
	--: is(text, String)
	--: returns(Optional(Number))
	text = text:match("^[ \t\r\n\f]*(.-)[ \t\r\n\f]*$") or ""
	if text == "" or text:lower() == "transparent" then return nil end
	local named_color = NAMED_COLORS[text:lower()]
	if named_color then return named_color end
	if text:find("^#%x%x%x$") then return parse_hex_color(text:sub(2)) end
	-- Each character outside of the Basic Multilingual Plane counts as two zeros, each other one that isn't a hex digit as one.
	text = text:gsub("[\240-\244][\128-\191]*", "00"):sub(1, 512)
	local characters, character_count = {}, 0
	--: is(characters, List(String))
	for character in text:gmatch("[%z\1-\127\194-\239][\128-\191]*") do
		character_count = character_count + 1
		if character_count > 128 then break end
		characters[character_count] = character
	end
	if characters[1] == "#" then table.remove(characters, 1) end
	for i, character in ipairs(characters) do if not character:find("^%x$") then characters[i] = "0" end end
	while #characters == 0 or #characters % 3 ~= 0 do characters[#characters + 1] = "0" end
	local component_length, digits = #characters / 3, table.concat(characters)
	local components = { digits:sub(1, component_length), digits:sub(component_length + 1, 2 * component_length), digits:sub(2 * component_length + 1) }
	if component_length > 8 then for i, component in ipairs(components) do components[i] = component:sub(-8) end end
	while #(components[1] or "") > 2 do
		local have_leading_zeros = true
		for _, component in ipairs(components) do have_leading_zeros = have_leading_zeros and component:sub(1, 1) == "0" end
		if not have_leading_zeros then break end
		for i, component in ipairs(components) do components[i] = component:sub(2) end
	end
	local rgb = 0
	for _, component in ipairs(components) do rgb = rgb * 256 + (tonumber(component:sub(1, 2), 16) or 0) end
	return 0xFF000000 + rgb
end

-- Returns the name that pages.browser_css_values uses for a value like this token, or nil if browsers weren't asked about such values.
local function get_tested_keyword(token)
	--: is(token, Token)
	--: returns(Optional(String))
	local token_type, number = token.token_type, token.number
	if token_type == "ident" then return token.text:lower() end
	if token_type == "number" then return number == 0 and "<zero>" or number < 0 and "<negative-number>" or number == math.floor(number) and "<number>" or nil end
	if token_type == "percentage" then return number < 0 and "<negative-percent>" or "<percent>" end
	if token_type == "dimension" and CANONICAL_UNITS[token.unit] then return number < 0 and "<negative>" or "<length>" end
	if token_type == "hash" then return #token.text == 3 and "<color>" or nil end
	if token_type == "string" then return "<string>" end
	return nil
end

-- Whether no browser accepts this value for the property. False if that isn't certain.
function M.is_invalid(property_name, tokens)
	--: is(property_name, String); is(tokens, List(Token))
	--: returns(Boolean)
	local first_token = tokens[1]
	if not first_token then return true end
	local depth = 0
	for _, token in ipairs(tokens) do
		local token_type = token.token_type
		if token_type == "function" or token_type == "(" then depth = depth + 1
		elseif token_type == ")" then
			depth = depth - 1
			if depth < 0 then return true end
		elseif token_type == "bad" or token_type == "=" or depth == 0 and (token_type == ":" or token_type == "!" or token_type == "{" or token_type == "}" or token_type == "]") then return true
		elseif token_type == "dimension" and not CANONICAL_UNITS[token.unit] and not UNSUPPORTED_UNITS[token.unit] then return true end
	end
	local accepted_keywords, keyword = browser_values.accepted_keywords_by_property[property_name], get_tested_keyword(first_token)
	return #tokens == 1 and accepted_keywords ~= nil and keyword ~= nil and browser_values.tested_keywords[keyword] == true and not accepted_keywords[keyword]
end

return M
