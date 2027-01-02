-- Finds what is different between two texts, by lines, and by words within them.
--
-- A Region has whole lines, as bytes from 0. One of its two ranges can be empty. Between the regions, both texts have the same lines.
--
-- Lines that occur once in both texts are matched first (patience diff, Bram Cohen). What is between them is compared as in E. W. Myers,
-- "An O(ND) difference algorithm and its variations", 1986, in linear space. If more than MAX_EDIT_STEPS lines differ between two matches,
-- everything between them counts as changed, so the time never grows with the square of the length.
local pieces = require("text.piece_tree")

local M = {}

local floor, max, min = math.floor, math.max, math.min

local MAX_EDIT_STEPS = 1024
-- How deeply lines are matched that only occur once between two other matches.
local MAX_ANCHOR_DEPTH = 8
-- Longer texts, both together, are not compared by words. Neither are texts of which less than MIN_COMMON_FRACTION of the longer one is the
-- same.
M.MAX_COMPARED_WORD_BYTES = 65536
local MIN_COMMON_FRACTION = 0.3
-- How much of a text is read at once.
local WINDOW_BYTES = 65536

--: Region = { before_start_byte = Number, before_end_byte = Number, after_start_byte = Number, after_end_byte = Number }
-- ignores_space: Lines that differ only in white space count as equal.
--: DifferenceOptions = { ignores_space = Boolean }
--: Range = { from_byte = Number, to_byte = Number }
-- A range of lines in both texts, from 1. a_end and b_end are after the last line.
--: CompareSpan = { a = Number, a_end = Number, b = Number, b_end = Number, depth = Number }
--: TokenNumbers = List(Number)
--: NumberedTokens = { count = Number, number_by_token = Map(String, Number) }
-- line_starts: Where each line starts, and at the end where the last one ends.
--: LineReader = { content = pieces.PieceTree, read_end_byte = Number, end_byte = Number, unfinished_line = String, line_numbers = TokenNumbers, line_starts = List(Number) }

-- Two lists of numbers ------------------------------------------------------------------------

-- Returns where the shortest edit path crosses its middle, or nil if it has more than MAX_EDIT_STEPS steps on each side.
local function find_middle_snake(a, b, span)
	--: is(a, TokenNumbers); is(b, TokenNumbers); is(span, CompareSpan)
	--: returns(Optional(Number), Optional(Number), Optional(Number), Optional(Number))
	local n, m = span.a_end - span.a, span.b_end - span.b
	local a0, b0, delta = span.a - 1, span.b - 1, n - m
	local is_odd = delta % 2 ~= 0
	local forth, back = { [1] = 0 }, { [1] = 0 } --: is(forth, Map(Number, Number)); is(back, Map(Number, Number))
	for d = 0, min(MAX_EDIT_STEPS, floor((n + m + 1) / 2)) do
		for k = -d, d, 2 do
			local x = 0
			if k == -d or k ~= d and (forth[k - 1] or 0) < (forth[k + 1] or 0) then x = forth[k + 1] or 0 else x = (forth[k - 1] or 0) + 1 end
			local x0 = x
			while x < n and x - k < m and a[a0 + x + 1] == b[b0 + x - k + 1] do x = x + 1 end
			forth[k] = x
			local other = back[delta - k]
			if is_odd and other and delta - k >= 1 - d and delta - k <= d - 1 and x + other >= n and x <= n and x - k <= m then return x0, x0 - k, x, x - k end
		end
		for k = -d, d, 2 do
			local x = 0
			if k == -d or k ~= d and (back[k - 1] or 0) < (back[k + 1] or 0) then x = back[k + 1] or 0 else x = (back[k - 1] or 0) + 1 end
			local x0 = x
			while x < n and x - k < m and a[a0 + n - x] == b[b0 + m - x + k] do x = x + 1 end
			back[k] = x
			local other = forth[delta - k]
			if not is_odd and other and delta - k >= -d and delta - k <= d and x + other >= n and x <= n and x - k <= m then return n - x, m - x + k, n - x0, m - x0 + k end
		end
	end
	return nil, nil, nil, nil
end

-- Returns the lines that occur once in both texts, as many as are in the same order there, from the last to the first.
local function list_unique_matches(a, b, span)
	--: is(a, TokenNumbers); is(b, TokenNumbers); is(span, CompareSpan)
	--: returns(List(UniqueMatch))
	local count_a, count_b, index_in_b = {}, {}, {}
	--: is(count_a, Map(Number, Number)); is(count_b, Map(Number, Number)); is(index_in_b, Map(Number, Number))
	for i = span.a, span.a_end - 1 do local id = a[i] or 0 count_a[id] = (count_a[id] or 0) + 1 end
	for i = span.b, span.b_end - 1 do local id = b[i] or 0 count_b[id], index_in_b[id] = (count_b[id] or 0) + 1, i end
	-- The longest increasing sequence of indices in b, by the smallest end for each length.
	--: UniqueMatch = { a = Number, b = Number, previous_match = Optional(UniqueMatch) }
	local ends = {} --: is(ends, List(UniqueMatch))
	for i = span.a, span.a_end - 1 do
		local id = a[i] or 0
		local matching_index = count_a[id] == 1 and count_b[id] == 1 and index_in_b[id]
		if matching_index then
			local low, high = 1, #ends + 1
			while low < high do
				local half = floor((low + high) / 2)
				local one = ends[half]
				if one and one.b < matching_index then low = half + 1 else high = half end
			end
			ends[low] = { a = i, b = matching_index, previous_match = ends[low - 1] }
		end
	end
	local matches, one = {}, ends[#ends] --: is(matches, List(UniqueMatch))
	while one do
		matches[#matches + 1] = one
		one = one.previous_match
	end
	return matches
end

-- Takes the last span off the stack, and pushes the spans that it splits into, with the first one last. Calls on_difference(a, a_end, b,
-- b_end) for ranges that differ. Returns about how much work it was.
local function split_span(a, b, stack, on_difference)
	--: is(a, TokenNumbers); is(b, TokenNumbers); is(stack, List(CompareSpan)); is(on_difference, Function({ Number, Number, Number, Number }, {}))
	--: returns(Number)
	local span = table.remove(stack)
	if not span then return 0 end
	local item_count = span.a_end - span.a + span.b_end - span.b
	while span.a < span.a_end and span.b < span.b_end and a[span.a] == b[span.b] do span.a, span.b = span.a + 1, span.b + 1 end
	while span.a < span.a_end and span.b < span.b_end and a[span.a_end - 1] == b[span.b_end - 1] do span.a_end, span.b_end = span.a_end - 1, span.b_end - 1 end
	if span.a == span.a_end and span.b == span.b_end then return item_count end
	if span.a == span.a_end or span.b == span.b_end then
		on_difference(span.a, span.a_end, span.b, span.b_end)
		return item_count
	end
	local matches = span.depth < MAX_ANCHOR_DEPTH and list_unique_matches(a, b, span) or {}
	if #matches > 0 then
		-- The matches are in reverse order.
		local a_end, b_end, depth = span.a_end, span.b_end, span.depth + 1
		for _, one in ipairs(matches) do
			stack[#stack + 1] = { a = one.a, a_end = a_end, b = one.b, b_end = b_end, depth = depth }
			a_end, b_end = one.a, one.b
		end
		stack[#stack + 1] = { a = span.a, a_end = a_end, b = span.b, b_end = b_end, depth = depth }
		return item_count * 2
	end
	local x, y, x_end, y_end = find_middle_snake(a, b, span)
	if not x or not y or not x_end or not y_end then on_difference(span.a, span.a_end, span.b, span.b_end) return item_count + MAX_EDIT_STEPS * MAX_EDIT_STEPS / 16 end
	stack[#stack + 1] = { a = span.a + x_end, a_end = span.a_end, b = span.b + y_end, b_end = span.b_end, depth = MAX_ANCHOR_DEPTH }
	stack[#stack + 1] = { a = span.a, a_end = span.a + x, b = span.b, b_end = span.b + y, depth = MAX_ANCHOR_DEPTH }
	return item_count * 2
end

-- Lines ----------------------------------------------------------------------------------------

local function get_comparison_key(line, options)
	--: is(line, String); is(options, DifferenceOptions)
	--: returns(String)
	if not options.ignores_space then return line end
	return (line:gsub("%s+", ""))
end

local function create_line_reader(content, start_byte, end_byte)
	--: is(content, pieces.PieceTree); is(start_byte, Number); is(end_byte, Number)
	--: returns(LineReader)
	return { content = content, read_end_byte = start_byte, end_byte = end_byte, unfinished_line = "", line_numbers = {}, line_starts = { start_byte } }
end

-- Reads the next lines. Returns how much work it was, counted in lines, or 0 at the end.
local function read_lines(reader, numbered_lines, options)
	--: is(reader, LineReader); is(numbered_lines, NumberedTokens); is(options, DifferenceOptions)
	--: returns(Number)
	if reader.read_end_byte >= reader.end_byte then return 0 end
	local window_end = min(reader.end_byte, reader.read_end_byte + WINDOW_BYTES)
	local text, text_start_byte = reader.unfinished_line .. pieces.get_text_range(reader.content, reader.read_end_byte, window_end), reader.read_end_byte - #reader.unfinished_line
	local line_start_position, count = 1, 0
	local line_numbers, line_starts = reader.line_numbers, reader.line_starts
	local function add_line(line_end_position)
		--: is(line_end_position, Number)
		--: returns()
		local key = get_comparison_key(text:sub(line_start_position, line_end_position), options)
		local line_number = numbered_lines.number_by_token[key]
		if not line_number then
			line_number = numbered_lines.count + 1
			numbered_lines.count, numbered_lines.number_by_token[key] = line_number, line_number
		end
		line_numbers[#line_numbers + 1], line_starts[#line_starts + 1], line_start_position, count = line_number, text_start_byte + line_end_position, line_end_position + 1, count + 1
	end
	local line_end_position = text:find("\n", line_start_position, true)
	while line_end_position do
		add_line(line_end_position)
		line_end_position = text:find("\n", line_start_position, true)
	end
	if window_end == reader.end_byte and line_start_position <= #text then add_line(#text) end
	reader.read_end_byte, reader.unfinished_line = window_end, text:sub(line_start_position)
	-- The number of bytes counts as well, because a line can be long.
	return count + floor((window_end - text_start_byte) / 64) + 1
end

local DifferenceSearch = {}
DifferenceSearch.__index = DifferenceSearch

local function create_search(before, after, options)
	--: is(before, LineReader); is(after, LineReader); is(options, DifferenceOptions)
	--: returns(DifferenceSearch)
	local numbered_lines, stack, regions = { count = 0, number_by_token = {} }, nil, {}
	--: is(numbered_lines, NumberedTokens); is(stack, Optional(List(CompareSpan))); is(regions, List(Region))
	return setmetatable({ before = before, after = after, options = options, numbered_lines = numbered_lines, stack = stack, regions = regions }, DifferenceSearch)
end

function M.new(before, after, options)
	--: is(before, pieces.PieceTree); is(after, pieces.PieceTree); is(options, DifferenceOptions)
	--: returns(DifferenceSearch)
	return create_search(create_line_reader(before, 0, before.byte_count), create_line_reader(after, 0, after.byte_count), options)
end

-- Does about as much work as reading max_line_count lines, so that a search can run between frames. Returns whether it is done. Then
-- `regions` has the regions in order.
function DifferenceSearch:run_next_step(max_line_count)
	--: is(max_line_count, Number)
	--: returns(Boolean)
	local done_line_count, before, after = 0, self.before, self.after
	while done_line_count < max_line_count do
		local stack = self.stack
		if not stack then
			local count = read_lines(before, self.numbered_lines, self.options)
			if count == 0 then count = read_lines(after, self.numbered_lines, self.options) end
			if count == 0 then
				self.numbered_lines = { count = 0, number_by_token = {} }
				local whole_span = { a = 1, a_end = #before.line_numbers + 1, b = 1, b_end = #after.line_numbers + 1, depth = 0 } --: is(whole_span, CompareSpan)
				local initial_stack = { whole_span } --: is(initial_stack, List(CompareSpan))
				self.stack = initial_stack
			end
			done_line_count = done_line_count + count
		elseif #stack == 0 then return true
		else
			local regions = self.regions
			done_line_count = done_line_count + 1 + split_span(before.line_numbers, after.line_numbers, stack, function(a, a_end, b, b_end)
				local last_region = regions[#regions]
				local before_start_byte, after_start_byte = before.line_starts[a] or 0, after.line_starts[b] or 0
				local before_end_byte, after_end_byte = before.line_starts[a_end] or 0, after.line_starts[b_end] or 0
				if last_region and last_region.before_end_byte == before_start_byte and last_region.after_end_byte == after_start_byte then last_region.before_end_byte, last_region.after_end_byte = before_end_byte, after_end_byte
				else
					local new_region = { before_start_byte = before_start_byte, before_end_byte = before_end_byte, after_start_byte = after_start_byte, after_end_byte = after_end_byte } --: is(new_region, Region)
					regions[#regions + 1] = new_region
				end
			end)
		end
	end
	local stack = self.stack
	return stack ~= nil and #stack == 0
end

-- Returns the start of the line with the byte before the offset, and the end of the line with the offset.
local function get_surrounding_line_range(content, offset)
	--: is(content, pieces.PieceTree); is(offset, Number)
	--: returns(Number, Number)
	local start_byte = offset
	local first = offset > 0 and offset - 1 or 0
	local function find_line_start(search_offset)
		--: is(search_offset, Number)
		--: returns(Number)
		while search_offset > 0 do
			local window = pieces.get_text_range(content, max(0, search_offset - 4096), search_offset)
			local line_break_position = window:match("^.*()\n")
			if line_break_position then return search_offset - #window + line_break_position end
			search_offset = search_offset - #window
		end
		return 0
	end
	start_byte = find_line_start(first)
	local end_byte = offset
	while end_byte < content.byte_count do
		local window = pieces.get_text_range(content, end_byte, end_byte + 4096)
		local line_break_position = window:find("\n", 1, true)
		if line_break_position then return start_byte, end_byte + line_break_position end
		end_byte = end_byte + #window
	end
	return start_byte, content.byte_count
end

-- Returns the regions after the bytes from edit_start_byte to before edit_end_byte of the second text have become inserted_byte_count
-- bytes. after: The text with this edit. Compares only the lines around the edit, so the result isn't always the shortest one.
--
-- max_compared_bytes: If more bytes would have to be compared, in both texts together, they become a single region, and the second result
-- is true. nil: No limit.
function M.update_regions(regions, before, after, edit_start_byte, edit_end_byte, inserted_byte_count, options, max_compared_bytes)
	--: is(max_compared_bytes, Optional(Number)); is(regions, List(Region)); is(before, pieces.PieceTree); is(after, pieces.PieceTree); is(edit_start_byte, Number); is(edit_end_byte, Number); is(inserted_byte_count, Number); is(options, DifferenceOptions)
	--: returns(List(Region), Boolean)
	local offset_shift = inserted_byte_count - (edit_end_byte - edit_start_byte)
	-- What is compared again: the edited lines, the line before them, and each region that touches them.
	local line_range_start = get_surrounding_line_range(after, edit_start_byte)
	local _, line_range_end = get_surrounding_line_range(after, edit_start_byte + inserted_byte_count)
	local updated_regions, later_regions, touched_regions = {}, {}, {}
	--: is(updated_regions, List(Region)); is(later_regions, List(Region)); is(touched_regions, List(Region))
	for _, one in ipairs(regions) do
		if one.after_end_byte < line_range_start then updated_regions[#updated_regions + 1] = one
		elseif one.after_start_byte > line_range_end - offset_shift then
			later_regions[#later_regions + 1] = { before_start_byte = one.before_start_byte, before_end_byte = one.before_end_byte, after_start_byte = one.after_start_byte + offset_shift, after_end_byte = one.after_end_byte + offset_shift }
		else touched_regions[#touched_regions + 1] = one end
	end
	local previous_region, next_region = updated_regions[#updated_regions], later_regions[1]
	local first_touched_region, last_touched_region = touched_regions[1], touched_regions[#touched_regions]
	-- Between two regions, a byte is equally far from the previous region in both texts.
	local after_start_byte, before_start_byte = line_range_start, line_range_start - (previous_region and previous_region.after_end_byte - previous_region.before_end_byte or 0)
	if first_touched_region and first_touched_region.after_start_byte < line_range_start then after_start_byte, before_start_byte = first_touched_region.after_start_byte, first_touched_region.before_start_byte end
	local after_end_byte = line_range_end
	if last_touched_region and last_touched_region.after_end_byte + offset_shift > line_range_end then after_end_byte = last_touched_region.after_end_byte + offset_shift end
	local before_end_byte = next_region and next_region.before_start_byte - (next_region.after_start_byte - after_end_byte) or before.byte_count - (after.byte_count - after_end_byte)
	local exceeds_limit = max_compared_bytes ~= nil and before_end_byte - before_start_byte + after_end_byte - after_start_byte > max_compared_bytes
	if exceeds_limit then updated_regions[#updated_regions + 1] = { before_start_byte = before_start_byte, before_end_byte = before_end_byte, after_start_byte = after_start_byte, after_end_byte = after_end_byte }
	else
		local search = create_search(create_line_reader(before, before_start_byte, before_end_byte), create_line_reader(after, after_start_byte, after_end_byte), options)
		while not search:run_next_step(1e9) do end
		for _, one in ipairs(search.regions) do updated_regions[#updated_regions + 1] = one end
	end
	for _, one in ipairs(later_regions) do updated_regions[#updated_regions + 1] = one end
	return updated_regions, exceeds_limit
end

-- Words ----------------------------------------------------------------------------------------

-- Splits a text into words, runs of white space, and single characters of everything else.
local function split_into_words(text, numbered_words)
	--: is(text, String); is(numbered_words, NumberedTokens)
	--: returns(TokenNumbers, List(Number))
	local word_numbers, word_starts, position = {}, { 0 }, 1 --: is(word_numbers, TokenNumbers); is(word_starts, List(Number))
	while position <= #text do
		local word = text:match("^[%w_\195-\223\128-\191]+", position) or text:match("^[ \t]+", position) or text:match("^[%z\1-\127\194-\244][\128-\191]*", position) or text:sub(position, position)
		local word_number = numbered_words.number_by_token[word]
		if not word_number then
			word_number = numbered_words.count + 1
			numbered_words.count, numbered_words.number_by_token[word] = word_number, word_number
		end
		position = position + #word
		word_numbers[#word_numbers + 1], word_starts[#word_starts + 1] = word_number, position - 1
	end
	return word_numbers, word_starts
end

-- Returns the ranges that differ in each text, by words, or nil if the texts are too long or have too little in common.
function M.compare_words(before, after)
	--: is(before, String); is(after, String)
	--: returns(Optional(List(Range)), Optional(List(Range)))
	if before == "" or after == "" or #before + #after > M.MAX_COMPARED_WORD_BYTES then return nil, nil end
	local numbered_words = { count = 0, number_by_token = {} } --: is(numbered_words, NumberedTokens)
	local a, starts_a = split_into_words(before, numbered_words)
	local b, starts_b = split_into_words(after, numbered_words)
	local removed, added, stack, differing_byte_count = {}, {}, { { a = 1, a_end = #a + 1, b = 1, b_end = #b + 1, depth = 0 } }, 0
	--: is(removed, List(Range)); is(added, List(Range)); is(stack, List(CompareSpan))
	local function add_range(ranges, start_byte, end_byte)
		--: is(ranges, List(Range)); is(start_byte, Number); is(end_byte, Number)
		--: returns()
		if start_byte >= end_byte then return end
		local last_range = ranges[#ranges]
		if last_range and last_range.to_byte == start_byte then last_range.to_byte = end_byte else ranges[#ranges + 1] = { from_byte = start_byte, to_byte = end_byte } end
	end
	while #stack > 0 do
		split_span(a, b, stack, function(from_a, to_a, from_b, to_b)
			local a0, a1, b0, b1 = starts_a[from_a] or 0, starts_a[to_a] or 0, starts_b[from_b] or 0, starts_b[to_b] or 0
			add_range(removed, a0, a1) add_range(added, b0, b1)
			differing_byte_count = differing_byte_count + max(a1 - a0, b1 - b0)
		end)
	end
	if 1 - differing_byte_count / max(#before, #after) < MIN_COMMON_FRACTION then return nil, nil end
	return removed, added
end

return M
