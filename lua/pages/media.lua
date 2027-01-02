-- Evaluates media queries (Media Queries 5).
local css = require("pages.css")
local values = require("pages.css_values")

local M = {}

--: local Token = css.Token
-- What media queries and relative units can ask about where a page is shown. Sizes are in CSS pixels. default_font_size: what the user
-- prefers.
-- get_zero_width_ratio: returns the advance of "0" in the font for these families, divided by the font size.
--: MediaEnvironment = { viewport_width = Number, viewport_height = Number, screen_width = Number, screen_height = Number, device_pixel_ratio = Number, prefers_dark = Boolean, default_font_size = Number, get_zero_width_ratio = Function({ List(String) }, { Number }) }
--: is_data_type(MediaEnvironment)
-- The result of a media query or a condition of @supports: "unknown" if it uses a feature that we don't know.
--: ConditionResult = OneOf("yes", "no", "unknown")

local function negate(result)
	--: is(result, ConditionResult)
	--: returns(ConditionResult)
	if result == "yes" then return "no" elseif result == "no" then return "yes" end
	return "unknown"
end
local function to_query_result(is_match)
	--: is(is_match, Boolean)
	--: returns(ConditionResult)
	return is_match and "yes" or "no"
end

local function resolve_length(tokens, environment)
	--: is(tokens, List(Token)); is(environment, MediaEnvironment)
	--: returns(Optional(Number))
	local sum = values.parse_length(tokens, { allows_negative = true })
	if not sum then return nil end
	return values.resolve_length(sum, { font_size = environment.default_font_size, root_font_size = environment.default_font_size, viewport_width = environment.viewport_width, viewport_height = environment.viewport_height, zero_width_ratio = 0.5 }).px
end

local function parse_number(tokens)
	--: is(tokens, List(Token))
	--: returns(Optional(Number))
	local first, second, third = tokens[1], tokens[2], tokens[3]
	if not first or first.token_type ~= "number" and first.token_type ~= "dimension" then return nil end
	if #tokens == 1 then
		if first.token_type == "number" then return first.number end
		return first.unit == "dppx" and first.number or first.unit == "x" and first.number or first.unit == "dpi" and first.number / 96 or first.unit == "dpcm" and first.number * 2.54 / 96 or nil
	end
	if #tokens == 3 and second and second.token_type == "/" and third and third.token_type == "number" and third.number ~= 0 then return first.number / third.number end
	return nil
end

-- Returns the value of a feature of type "range", or nil if it isn't one, and whether the value is a length instead of a number.
local function get_range_feature_value(feature_name, environment)
	--: is(feature_name, String); is(environment, MediaEnvironment)
	--: returns(Optional(Number), Boolean)
	if feature_name == "width" then return environment.viewport_width, true end
	if feature_name == "height" then return environment.viewport_height, true end
	if feature_name == "device-width" then return environment.screen_width, true end
	if feature_name == "device-height" then return environment.screen_height, true end
	if feature_name == "aspect-ratio" then return environment.viewport_width / math.max(1, environment.viewport_height), false end
	if feature_name == "device-aspect-ratio" then return environment.screen_width / math.max(1, environment.screen_height), false end
	if feature_name == "resolution" or feature_name == "-webkit-device-pixel-ratio" then return environment.device_pixel_ratio, false end
	if feature_name == "color" then return 8, false end
	if feature_name == "monochrome" or feature_name == "color-index" or feature_name == "grid" then return 0, false end
	return nil, false
end

-- Such as "min-width" -> "width", ">=". Without a prefix, the operator is "=".
local function split_range_prefix(feature_name)
	--: is(feature_name, String)
	--: returns(String, String)
	for _, prefix in ipairs({ "min", "max" }) do
		local operator = prefix == "min" and ">=" or "<="
		if feature_name:sub(1, 4) == prefix .. "-" then return feature_name:sub(5), operator end
		if feature_name:sub(1, 12) == "-webkit-" .. prefix .. "-" then return "-webkit-" .. feature_name:sub(13), operator end
	end
	return feature_name, "="
end

local DISCRETE_FEATURE_VALUES = { ["prefers-reduced-motion"] = "no-preference", ["prefers-contrast"] = "no-preference", ["forced-colors"] = "none", ["inverted-colors"] = "none", hover = "hover", ["any-hover"] = "hover", pointer = "fine", ["any-pointer"] = "fine", scripting = "none", update = "fast",
	["prefers-reduced-transparency"] = "no-preference", ["prefers-reduced-data"] = "no-preference", ["overflow-block"] = "scroll", ["overflow-inline"] = "scroll", ["display-mode"] = "browser", scan = "progressive" }
--: is(DISCRETE_FEATURE_VALUES, Map(String, String))

local function compare(left, operator, right)
	--: is(left, Number); is(operator, String); is(right, Number)
	--: returns(Boolean)
	if operator == "=" then return left == right elseif operator == "<" then return left < right elseif operator == ">" then return left > right elseif operator == "<=" then return left <= right end
	return left >= right
end
local REVERSED_OPERATORS = { ["<"] = ">", [">"] = "<", ["<="] = ">=", [">="] = "<=", ["="] = "=" }
--: is(REVERSED_OPERATORS, Map(String, String))

-- Evaluates what is inside the parentheses of a media feature. width_breakpoints: receives the widths that it compares with.
local function evaluate_media_feature(tokens, environment, width_breakpoints)
	--: is(tokens, List(Token)); is(environment, MediaEnvironment); is(width_breakpoints, Optional(List(Number)))
	--: returns(ConditionResult)
	tokens = css.trim_whitespace(tokens)
	local first_token = tokens[1]
	if not first_token then return "unknown" end
	local parts, operators, part = {}, {}, {}
	--: is(parts, List(List(Token))); is(operators, List(String)); is(part, List(Token))
	local last_operator_position = 0
	for i, token in ipairs(tokens) do
		if token.token_type == ":" or token.token_type == "<" or token.token_type == ">" or token.token_type == "=" then
			local last_operator = operators[#operators]
			if token.token_type == "=" and last_operator_position == i - 1 and last_operator and (last_operator == "<" or last_operator == ">") then operators[#operators] = last_operator .. "="
			else
				parts[#parts + 1], part, operators[#operators + 1] = part, {}, token.token_type
			end
			last_operator_position = i
		elseif token.token_type ~= "whitespace" then part[#part + 1] = token end
	end
	parts[#parts + 1] = part
	local name_index = 0
	for i, part_tokens in ipairs(parts) do
		local token = part_tokens[1]
		if name_index == 0 and token and #part_tokens == 1 and token.token_type == "ident" then name_index = i end
	end
	local name = values.get_keyword(parts[name_index] or {})
	if not name then return "unknown" end
	local range_feature_name, prefix_operator = split_range_prefix(name)
	local feature_value, is_length = get_range_feature_value(range_feature_name, environment)
	if feature_value then
		local function parse_part_value(part_index)
			--: is(part_index, Number)
			--: returns(Optional(Number))
			local part_tokens = parts[part_index] or {}
			local parsed_value = nil
			--: is(parsed_value, Optional(Number))
			if is_length then parsed_value = resolve_length(part_tokens, environment) else parsed_value = parse_number(part_tokens) end
			if parsed_value and range_feature_name == "width" and width_breakpoints then width_breakpoints[#width_breakpoints + 1] = parsed_value end
			return parsed_value
		end
		if #operators == 0 then return prefix_operator == "=" and to_query_result(feature_value ~= 0) or "no" end
		if operators[1] == ":" then
			local queried_value = parse_part_value(2)
			if name_index ~= 1 or #parts ~= 2 or not queried_value then return "no" end
			return to_query_result(compare(feature_value, prefix_operator, queried_value))
		end
		local is_match = true
		for i, operator in ipairs(operators) do
			local is_before = i < name_index
			local queried_value = parse_part_value(is_before and i or i + 1)
			if not queried_value or operator == ":" or prefix_operator ~= "=" then return "no" end
			is_match = is_match and compare(feature_value, is_before and REVERSED_OPERATORS[operator] or operator, queried_value)
		end
		return to_query_result(is_match)
	end
	local keyword, queried_keyword = DISCRETE_FEATURE_VALUES[name], values.get_keyword(parts[2] or {})
	if name == "prefers-color-scheme" then keyword = environment.prefers_dark and "dark" or "light"
	elseif name == "orientation" then keyword = environment.viewport_width > environment.viewport_height and "landscape" or "portrait" end
	if not keyword then return "unknown" end
	if #operators == 0 then return to_query_result(keyword ~= "none" and keyword ~= "no-preference") end
	if operators[1] ~= ":" or not queried_keyword then return "no" end
	return to_query_result(keyword == queried_keyword)
end

local evaluate_media_condition

-- Evaluates one operand of a condition and returns the position after it.
local function evaluate_media_in_parens(tokens, position, environment, width_breakpoints)
	--: is(tokens, List(Token)); is(position, Number); is(environment, MediaEnvironment); is(width_breakpoints, Optional(List(Number)))
	--: returns(ConditionResult, Number)
	local token = tokens[position]
	if not token then return "unknown", position + 1 end
	if token.token_type ~= "(" then
		if token.token_type == "function" then
			local _, next_position = css.get_block_contents(tokens, position)
			return "unknown", next_position
		end
		return "unknown", position + 1
	end
	local block_tokens, next_position = css.get_block_contents(tokens, position)
	block_tokens = css.trim_whitespace(block_tokens)
	local first_token = block_tokens[1]
	if first_token and (first_token.token_type == "(" or first_token.token_type == "function" or first_token.token_type == "ident" and first_token.text:lower() == "not") then return evaluate_media_condition(block_tokens, environment, width_breakpoints), next_position end
	return evaluate_media_feature(block_tokens, environment, width_breakpoints), next_position
end

function evaluate_media_condition(tokens, environment, width_breakpoints)
	--: is(tokens, List(Token)); is(environment, MediaEnvironment); is(width_breakpoints, Optional(List(Number)))
	--: returns(ConditionResult)
	local result, position, operator, is_negated = nil, 1, "", false
	--: is(result, Optional(ConditionResult))
	while position <= #tokens do
		local token = tokens[position]
		if not token then break end
		local keyword = token.token_type == "ident" and token.text:lower() or ""
		if token.token_type == "whitespace" then position = position + 1
		elseif keyword == "not" then is_negated, position = true, position + 1
		elseif keyword == "and" or keyword == "or" then operator, position = keyword, position + 1
		else
			local operand, next_position = evaluate_media_in_parens(tokens, position, environment, width_breakpoints)
			if is_negated then operand, is_negated = negate(operand), false end
			if result == nil then result = operand
			elseif operator == "and" then result = (result == "no" or operand == "no") and "no" or (result == "unknown" or operand == "unknown") and "unknown" or "yes"
			elseif operator == "or" then result = (result == "yes" or operand == "yes") and "yes" or (result == "unknown" or operand == "unknown") and "unknown" or "no"
			else result = "unknown" end
			position = next_position
		end
	end
	return result or "unknown"
end

local function evaluate_media_query_list(tokens, environment, width_breakpoints)
	--: is(tokens, List(Token)); is(environment, MediaEnvironment); is(width_breakpoints, Optional(List(Number)))
	--: returns(ConditionResult)
	tokens = css.trim_whitespace(tokens)
	if #tokens == 0 then return "yes" end
	local list_result = "no"
	--: is(list_result, ConditionResult)
	for _, query_tokens in ipairs(css.split_tokens(tokens, ",")) do
		local query, is_negated, media_type = css.trim_whitespace(query_tokens), false, nil
		--: is(media_type, Optional(String))
		local condition_tokens = {}
		--: is(condition_tokens, List(Token))
		local position = 1
		while position <= #query do
			local token = query[position]
			if not token then break end
			local keyword = token.token_type == "ident" and token.text:lower() or ""
			if token.token_type == "(" or token.token_type == "function" then break
			elseif keyword == "not" then
				-- In "not (…)", `not` belongs to the condition; in "not screen and (…)", to the whole query.
				local token_after_whitespace = query[position + 2]
				if token_after_whitespace and token_after_whitespace.token_type == "(" then break end
				is_negated = true
			elseif keyword ~= "" and keyword ~= "only" and keyword ~= "and" then media_type = keyword end
			position = position + 1
		end
		for condition_position = position, #query do
			local token = query[condition_position]
			if token then condition_tokens[#condition_tokens + 1] = token end
		end
		local query_result = "yes"
		--: is(query_result, ConditionResult)
		if media_type and media_type ~= "all" and media_type ~= "screen" then query_result = "no" end
		if #condition_tokens > 0 then
			-- Also evaluated for other media types, which only adds unneeded width breakpoints.
			local condition_result = evaluate_media_condition(condition_tokens, environment, width_breakpoints)
			if query_result == "yes" then query_result = condition_result end
		end
		if #query == 0 then query_result = "no" end
		if is_negated then query_result = negate(query_result) end
		if query_result == "yes" or query_result == "unknown" and list_result == "no" then list_result = query_result end
	end
	return list_result
end

-- An empty list matches.
function M.evaluate(tokens, environment)
	--: is(tokens, List(Token)); is(environment, MediaEnvironment)
	--: returns(ConditionResult)
	return evaluate_media_query_list(tokens, environment, nil)
end

-- Adds the widths, in CSS pixels, at which the result can change: at each of them or right above it.
function M.collect_width_breakpoints(tokens, environment, width_breakpoints)
	--: is(tokens, List(Token)); is(environment, MediaEnvironment); is(width_breakpoints, List(Number))
	--: returns()
	evaluate_media_query_list(tokens, environment, width_breakpoints)
end

return M
