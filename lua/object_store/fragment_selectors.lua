-- Formats, parses and resolves selectors: references to a part of a field's content, stored in the field `where` (docs/store.md, "Parts and
-- large contents"). A selector is the field's name, "#", and a URL fragment: W3C Media Fragments 1.0 for images, video and audio, RFC 5147
-- for text. The text before and after a quote is added as the parameters `before` and `after`.
local M = {}

-- How many bytes before and after a quote a selector contains. Characters that would be cut are left out.
local CONTEXT_BYTES = 96
-- A short quote can occur by chance. So many bytes of its context have to match, or all if there are fewer, unless the quote has at least
-- MIN_UNAMBIGUOUS_QUOTE_BYTES.
local MIN_MATCHING_CONTEXT_BYTES, MIN_UNAMBIGUOUS_QUOTE_BYTES = 8, 24

--: Area = { x = Number, y = Number, width = Number, height = Number }
-- from, to: the number of characters before the start and before the end (RFC 5147)
-- before, after: the text around the quote
--: TextPosition = { from = Number, to = Number, before = String, after = String }
--: FragmentSelector = { field = String, area = Optional(Area), time_range = Optional({ from = Number, to = Number }), quote_position = Optional(TextPosition) }

local function percent_encode(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("[^%w%-%._~]", function(c)
		--: is(c, String)
		return ("%%%02X"):format(c:byte() or 0)
	end))
end

local function percent_decode(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("%%(%x%x)", function(two)
		--: is(two, String)
		return string.char(tonumber(two, 16) or 0)
	end))
end

-- area: in pixels of the image
function M.format_area_selector(field, area)
	--: is(field, String)
	--: is(area, Area)
	--: returns(String)
	return ("%s#xywh=pixel:%d,%d,%d,%d"):format(percent_encode(field), math.floor(area.x + 0.5), math.floor(area.y + 0.5), math.floor(area.width + 0.5), math.floor(area.height + 0.5))
end

-- from, to: in seconds
function M.format_time_selector(field, from, to)
	--: is(field, String)
	--: is(from, Number); is(to, Number)
	--: returns(String)
	return ("%s#t=%s,%s"):format(percent_encode(field), (("%.3f"):format(from):gsub("%.?0+$", "")), (("%.3f"):format(to):gsub("%.?0+$", "")))
end

local function is_continuation_byte(text, byte_index)
	--: is(text, String)
	--: is(byte_index, Number)
	--: returns(Boolean)
	local byte = text:byte(byte_index)
	return byte ~= nil and byte >= 128 and byte < 192
end

local function count_characters(text)
	--: is(text, String)
	--: returns(Number)
	local _, count = text:gsub("[^\128-\191]", "")
	return count
end

-- Selects text:sub(from, to). Returns the selector and the quote. find_text_range needs both.
function M.create_text_selector(field, text, from, to)
	--: is(field, String); is(text, String)
	--: is(from, Number); is(to, Number)
	--: returns(String, String)
	local first, last = math.max(from - CONTEXT_BYTES, 1), math.min(to + CONTEXT_BYTES, #text)
	while is_continuation_byte(text, first) do first = first + 1 end
	while is_continuation_byte(text, last + 1) do last = last - 1 end
	local start, quote = count_characters(text:sub(1, from - 1)), text:sub(from, to)
	return ("%s#char=%d,%d&before=%s&after=%s"):format(percent_encode(field), start, start + count_characters(quote), percent_encode(text:sub(first, from - 1)), percent_encode(text:sub(to + 1, last))), quote
end

-- At most one of area, time_range and quote_position is set. None is set if the fragment has an unknown syntax.
function M.parse_selector(selector)
	--: is(selector, String)
	--: returns(FragmentSelector)
	local field, fragment = selector:match("^([^#]*)#(.*)$")
	local parsed_selector = { field = percent_decode(field or selector), area = nil, time_range = nil, quote_position = nil }
	--: is(parsed_selector, FragmentSelector)
	local parameters = {}
	--: is(parameters, Map(String, String))
	for name, value in (fragment or ""):gmatch("([^&=]+)=([^&]*)") do parameters[name] = value end
	local x, y, width, height = (parameters.xywh or ""):gsub("^pixel:", ""):match("^(%d+),(%d+),(%d+),(%d+)$")
	if x then parsed_selector.area = { x = tonumber(x) or 0, y = tonumber(y) or 0, width = tonumber(width) or 0, height = tonumber(height) or 0 } end
	local start_text, end_text = (parameters.t or ""):match("^([%d%.]+),([%d%.]+)$")
	if start_text then parsed_selector.time_range = { from = tonumber(start_text) or 0, to = tonumber(end_text) or 0 } end
	local from, to = (parameters.char or ""):match("^(%d+),(%d+)$")
	if from then parsed_selector.quote_position = { from = tonumber(from) or 0, to = tonumber(to) or 0, before = percent_decode(parameters.before or ""), after = percent_decode(parameters.after or "") } end
	return parsed_selector
end

-- Returns how many bytes before `start` match the end of context_before.
local function count_matching_bytes_before(text, start, context_before)
	--: is(text, String); is(context_before, String)
	--: is(start, Number)
	--: returns(Number)
	local count = 0
	while count < #context_before and count < start - 1 and text:byte(start - 1 - count) == context_before:byte(#context_before - count) do count = count + 1 end
	return count
end

-- Returns how many bytes from `start` on match the beginning of context_after.
local function count_matching_bytes_after(text, start, context_after)
	--: is(text, String); is(context_after, String)
	--: is(start, Number)
	--: returns(Number)
	local count = 0
	while count < #context_after and start + count <= #text and text:byte(start + count) == context_after:byte(count + 1) do count = count + 1 end
	return count
end

-- Returns the byte index at which a character begins. character_offset: starts at 0
local function find_character_start(text, character_offset)
	--: is(text, String)
	--: is(character_offset, Number)
	--: returns(Number)
	local byte_index, count = 1, 0
	while count < character_offset and byte_index <= #text do
		byte_index, count = byte_index + 1, count + 1
		while is_continuation_byte(text, byte_index) do byte_index = byte_index + 1 end
	end
	return byte_index
end

-- Finds a quote in a text that may have changed since it was selected. Returns the first and last byte, and whether the quoted text itself
-- was edited, which is recognized by its unchanged context. Returns nil if it isn't found.
function M.find_text_range(text, selector, quote)
	--: is(text, String); is(selector, String); is(quote, String)
	--: returns(Optional(Number), Optional(Number), Optional(Boolean))
	local quote_position = M.parse_selector(selector).quote_position
	if not quote_position or quote == "" then return nil end
	local original_start, context_before, context_after = find_character_start(text, quote_position.from), quote_position.before, quote_position.after
	local best_start, best_match_bytes, best_distance, search_start = nil, -1, 0, 1
	--: is(best_start, Optional(Number))
	while true do
		local quote_start = text:find(quote, search_start, true)
		if not quote_start then break end
		local matching_bytes, quote_distance = count_matching_bytes_before(text, quote_start, context_before) + count_matching_bytes_after(text, quote_start + #quote, context_after), math.abs(quote_start - original_start)
		if matching_bytes > best_match_bytes or matching_bytes == best_match_bytes and quote_distance < best_distance then best_start, best_match_bytes, best_distance = quote_start, matching_bytes, quote_distance end
		search_start = quote_start + 1
	end
	if best_start and (#quote >= MIN_UNAMBIGUOUS_QUOTE_BYTES or best_match_bytes >= math.min(MIN_MATCHING_CONTEXT_BYTES, #context_before + #context_after)) then return best_start, best_start + #quote - 1, false end
	-- The quote doesn't occur anymore. Look for its context, in case the quoted text itself was edited.
	if #context_before < MIN_MATCHING_CONTEXT_BYTES or #context_after < MIN_MATCHING_CONTEXT_BYTES then return nil end
	local nearest_distance, nearest_start, nearest_end = nil, 0, 0
	--: is(nearest_distance, Optional(Number))
	search_start = 1
	while true do
		local context_start = text:find(context_before, search_start, true)
		if not context_start then break end
		local quote_start = context_start + #context_before
		local context_after_start = text:find(context_after, quote_start, true)
		local context_distance = math.abs(quote_start - original_start)
		if context_after_start and context_after_start > quote_start and context_after_start - quote_start <= 2 * #quote + CONTEXT_BYTES and (not nearest_distance or context_distance < nearest_distance) then nearest_distance, nearest_start, nearest_end = context_distance, quote_start, context_after_start - 1 end
		search_start = context_start + 1
	end
	if nearest_distance then return nearest_start, nearest_end, true end
	return nil
end

-- Returns how much two areas overlap, from 0 (not at all) to 1 (the same area).
function M.intersection_over_union(a, b)
	--: is(a, Area)
	--: is(b, Area)
	--: returns(Number)
	local width = math.min(a.x + a.width, b.x + b.width) - math.max(a.x, b.x)
	local height = math.min(a.y + a.height, b.y + b.height) - math.max(a.y, b.y)
	if width <= 0 or height <= 0 then return 0 end
	return width * height / (a.width * a.height + b.width * b.height - width * height)
end

return M
