-- Strings without a closing quote, in languages in which a string has to end on its line. Some grammars continue such a string up to the
-- next quote, so everything after it is highlighted incorrectly. Therefore the process that parses the text gets another text of the same
-- length, in which the last character of the line is the missing quote.
local syntax_highlighter = require("writing.syntax_highlighter")

local M = {}

-- patched_start_byte: The offset of the first byte that differs. original_text, patched_text: The content of the text there, and what the
-- process gets instead. Both have the same length. string_start_byte, line_end_byte: The string, up to the end of its line.
--: ClosingPatch = { patched_start_byte = Number, original_text = String, patched_text = String, string_start_byte = Number, line_end_byte = Number }

-- Returns the position (from 1) of the first line break that isn't escaped, or nil if the string is closed before it.
local function find_line_end(text, position, last_position, quote)
	--: is(text, String); is(position, Number); is(last_position, Number); is(quote, String)
	--: returns(Optional(Number))
	while position <= last_position do
		local code = text:byte(position)
		if code == quote:byte() then return nil
		elseif code == 92 then
			-- An escaped "\r\n" is one break.
			position = position + (text:byte(position + 1) == 13 and text:byte(position + 2) == 10 and 3 or 2)
		elseif code == 10 or code == 13 then return position
		else position = position + 1 end
	end
	return nil
end

-- quote_position, line_end: The positions (from 1) of the opening quote and of the line break.
local function create_patch(text, quote_position, line_end, quote)
	--: is(text, String); is(quote_position, Number); is(line_end, Number); is(quote, String)
	--: returns(ClosingPatch)
	local patch_position = line_end - 1
	-- Replace the whole last character. If it's escaped, replace the backslash, which would otherwise escape the quote.
	while patch_position > quote_position and (text:byte(patch_position) or 0) >= 128 and (text:byte(patch_position) or 0) < 192 do patch_position = patch_position - 1 end
	local backslash_count = 0
	while patch_position - backslash_count - 1 > quote_position and text:byte(patch_position - backslash_count - 1) == 92 do backslash_count = backslash_count + 1 end
	if backslash_count % 2 == 1 then patch_position = patch_position - 1 end
	local replaced_text = text:sub(patch_position, line_end - 1)
	-- A quote without content becomes a number, so that the surrounding expression is still complete.
	local patch_text = (patch_position > quote_position and quote or "0") .. (" "):rep(#replaced_text - 1)
	return { patched_start_byte = patch_position - 1, original_text = replaced_text, patched_text = patch_text, string_start_byte = quote_position - 1, line_end_byte = line_end - 1 }
end

-- Returns a patch for the first unclosed quote in this part that isn't in any of the ranges, or nil. Some grammars don't recognize an
-- unclosed string at all.
function M.find_patch_for_unmarked_quote(text, ranges, quotes, start_byte, end_byte)
	--: is(text, String); is(ranges, List(syntax_highlighter.HighlightedRange)); is(quotes, String); is(start_byte, Number); is(end_byte, Number)
	--: returns(Optional(ClosingPatch))
	if quotes == "" then return nil end
	local i, position = 1, start_byte + 1
	end_byte = math.min(end_byte, #text)
	while true do
		local quote_position = text:find("[" .. quotes .. "]", position)
		if not quote_position or quote_position > end_byte then return nil end
		local range = ranges[i]
		while range and range.end_byte < quote_position do i, range = i + 1, ranges[i + 1] end
		if range and range.start_byte < quote_position then position = range.end_byte + 1
		else
			local quote = text:sub(quote_position, quote_position)
			local line_end = find_line_end(text, quote_position + 1, #text, quote)
			if line_end then return create_patch(text, quote_position, line_end, quote) end
			-- Closed on this line, or the text ends with it.
			position = (text:find("[\r\n]", quote_position) or #text) + 1
		end
	end
end

-- Returns a patch for the first of the ranges that is an unclosed string, or nil. quotes: single_line_string_quotes of languages.Grammar.
function M.find_patch_for_marked_string(text, ranges, quotes)
	--: is(text, String); is(ranges, List(syntax_highlighter.HighlightedRange)); is(quotes, String)
	--: returns(Optional(ClosingPatch))
	for i, range in ipairs(ranges) do
		local quote_position = range.start_byte + 1
		local quote = text:sub(quote_position, quote_position)
		if quote ~= "" and quotes:find(quote, 1, true) and text:sub(quote_position, quote_position + 2) ~= quote:rep(3) then
			-- Escapes in the string have ranges of their own.
			local string_end, j = range.end_byte, i + 1 --: is(string_end, Number); is(j, Number)
			local next_range = ranges[j]
			while next_range and next_range.start_byte == string_end and next_range.highlight_name:find("^string") do string_end, j, next_range = next_range.end_byte, j + 1, ranges[j + 1] end
			local line_end = find_line_end(text, quote_position + 1, string_end, quote)
			-- If the string ends with the line break, the grammar already recognizes it as unclosed.
			if line_end and line_end < string_end then return create_patch(text, quote_position, line_end, quote) end
		end
	end
	return nil
end

-- Extends the ranges of unclosed strings to the end of their lines, since the last character was replaced. end_byte: The end of the part
-- that the ranges are for.
function M.extend_ranges_to_line_ends(ranges, patches, end_byte)
	--: is(ranges, List(syntax_highlighter.HighlightedRange)); is(patches, List(ClosingPatch)); is(end_byte, Number)
	--: returns(List(syntax_highlighter.HighlightedRange))
	if #patches == 0 then return ranges end
	local extended_ranges, sorted_patches, i = {}, {}, 1 --: is(extended_ranges, List(syntax_highlighter.HighlightedRange)); is(sorted_patches, List(ClosingPatch)); is(i, Number)
	for j, patch in ipairs(patches) do sorted_patches[j] = patch end
	table.sort(sorted_patches, function(first, second) return first.string_start_byte < second.string_start_byte end)
	for _, range in ipairs(ranges) do
		local patch = sorted_patches[i]
		while patch and patch.line_end_byte <= range.start_byte do i, patch = i + 1, sorted_patches[i + 1] end
		if patch and range.start_byte >= patch.string_start_byte and range.end_byte > patch.patched_start_byte and range.end_byte <= patch.line_end_byte then
			extended_ranges[#extended_ranges + 1] = { start_byte = range.start_byte, end_byte = math.min(end_byte, patch.line_end_byte), highlight_name = patch.patched_start_byte == patch.string_start_byte and "string" or range.highlight_name }
		else extended_ranges[#extended_ranges + 1] = range end
	end
	return extended_ranges
end

return M
