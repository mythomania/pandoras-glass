-- Whether a place in prose is in code as Markdown writes it, which Typst and plain notes do too: between fences of three or more "`" or "~" at the start of a line, or after
-- an opening "`" on the same line. A code span that goes over several lines isn't recognized, and neither is an indented code block.
--
-- What the fences of each part of the text do is kept, as data.brackets keeps what brackets do. So all of a text has to be read once, which prepare_markdown_fence_summaries_until does
-- in slices, and after that a question costs what has changed since and the height of the tree, however long the text is.
local pieces = require("text.piece_tree")

local M = {}

-- A longer fence counts as one of this length.
local MAX_MARKDOWN_FENCE_LENGTH = 64
-- A fence's line is read up to this many bytes, and of the rest only whether it has a "`" or anything but space.
local MARKDOWN_LINE_START_BYTE_COUNT = 128
-- A code span is looked for on at most this many bytes of the line before the place.
local MAX_LINE_BYTE_COUNT_SEARCHED_FOR_CODE_SPAN = 65536

-- A line, or the part of one that is in a part of the text.
--: MarkdownLineFragment = { markdown_line_start = String, is_longer_than_markdown_line_start = Boolean, has_backtick_after_markdown_line_start = Boolean, has_text_after_markdown_line_start = Boolean }
-- A fence is written as its characters, such as "```", and "" is none. A MarkdownFenceCloser closes an open fence of at most closing_fence_length, after which open_fence_after_closing is open.
--: MarkdownFenceCloser = { closing_fence_length = Number, open_fence_after_closing = String }
-- What lines do to which fence is open, whichever was open before them. The closers of each character are in the order of their lengths, and a fence that none closes stays open.
--: MarkdownFenceEffect = { open_fence_after_no_fence = String, backtick_fence_closers = List(MarkdownFenceCloser), tilde_fence_closers = List(MarkdownFenceCloser) }
-- last_markdown_line_fragment: nil if there is no line end in it, and then first_markdown_line_fragment is all of it.
--: MarkdownTextSummary = { first_markdown_line_fragment = MarkdownLineFragment, markdown_fence_effect_of_whole_lines = MarkdownFenceEffect, last_markdown_line_fragment = Optional(MarkdownLineFragment) }

local empty_markdown_fence_effect = { open_fence_after_no_fence = "", backtick_fence_closers = {}, tilde_fence_closers = {} } --: is(empty_markdown_fence_effect, MarkdownFenceEffect)

local function create_markdown_line_fragment(text, is_longer, has_backtick, has_text)
	--: is(text, String); is(is_longer, Boolean); is(has_backtick, Boolean); is(has_text, Boolean)
	--: returns(MarkdownLineFragment)
	-- Without shortening a long fence here, its end would be in the rest, as if it were text after the fence.
	local indentation, fence_start = text:match("^( ? ? ?)()[`~]")
	if indentation and fence_start then
		local fence_end = text:find(text:sub(fence_start, fence_start) == "`" and "[^`]" or "[^~]", fence_start) or #text + 1
		if fence_end - fence_start > MAX_MARKDOWN_FENCE_LENGTH then text = text:sub(1, fence_start + MAX_MARKDOWN_FENCE_LENGTH - 1) .. text:sub(fence_end) end
	end
	local rest = text:sub(MARKDOWN_LINE_START_BYTE_COUNT + 1)
	return { markdown_line_start = text:sub(1, MARKDOWN_LINE_START_BYTE_COUNT), is_longer_than_markdown_line_start = is_longer or rest ~= "",
		has_backtick_after_markdown_line_start = has_backtick or rest:find("`", 1, true) ~= nil, has_text_after_markdown_line_start = has_text or rest:find("%S") ~= nil }
end

local function join_markdown_line_fragments(first, second)
	--: is(first, MarkdownLineFragment); is(second, MarkdownLineFragment)
	--: returns(MarkdownLineFragment)
	local has_backtick, has_text = first.has_backtick_after_markdown_line_start or second.has_backtick_after_markdown_line_start, first.has_text_after_markdown_line_start or second.has_text_after_markdown_line_start
	if first.is_longer_than_markdown_line_start then
		return create_markdown_line_fragment(first.markdown_line_start, true, has_backtick or second.markdown_line_start:find("`", 1, true) ~= nil, has_text or second.markdown_line_start:find("%S") ~= nil)
	end
	return create_markdown_line_fragment(first.markdown_line_start .. second.markdown_line_start, second.is_longer_than_markdown_line_start, has_backtick, has_text)
end

local function get_markdown_line_fence_effect(line)
	--: is(line, MarkdownLineFragment)
	--: returns(MarkdownFenceEffect)
	local code_fence, text_after_fence = line.markdown_line_start:match("^ ? ? ?([`~]+)(.*)$")
	if not code_fence or not text_after_fence or #code_fence < 3 or code_fence ~= code_fence:sub(1, 1):rep(#code_fence) then return empty_markdown_fence_effect end
	local is_backtick = code_fence:sub(1, 1) == "`"
	-- "```a``` b" is a code span and not a fence (CommonMark 0.31, 4.5).
	local can_open = not is_backtick or not text_after_fence:find("`", 1, true) and not line.has_backtick_after_markdown_line_start
	local can_close = not text_after_fence:find("%S") and not line.has_text_after_markdown_line_start
	local closers = can_close and { { closing_fence_length = #code_fence, open_fence_after_closing = "" } } or {} --: is(closers, List(MarkdownFenceCloser))
	return { open_fence_after_no_fence = can_open and code_fence or "", backtick_fence_closers = is_backtick and closers or {}, tilde_fence_closers = not is_backtick and closers or {} }
end

local function get_open_markdown_fence_after(effect, open_fence)
	--: is(effect, MarkdownFenceEffect); is(open_fence, String)
	--: returns(String)
	if open_fence == "" then return effect.open_fence_after_no_fence end
	for _, closer in ipairs(open_fence:sub(1, 1) == "`" and effect.backtick_fence_closers or effect.tilde_fence_closers) do
		if closer.closing_fence_length >= #open_fence then return closer.open_fence_after_closing end
	end
	return open_fence
end

local function join_markdown_fence_closers(first, second, second_effect)
	--: is(first, List(MarkdownFenceCloser)); is(second, List(MarkdownFenceCloser)); is(second_effect, MarkdownFenceEffect)
	--: returns(List(MarkdownFenceCloser))
	local joined, longest_closed_fence_length = {}, 0 --: is(joined, List(MarkdownFenceCloser))
	for i, closer in ipairs(first) do
		joined[i], longest_closed_fence_length = { closing_fence_length = closer.closing_fence_length, open_fence_after_closing = get_open_markdown_fence_after(second_effect, closer.open_fence_after_closing) }, closer.closing_fence_length
	end
	-- A longer fence stays open through the first lines, so the second ones are what can close it.
	for _, closer in ipairs(second) do if closer.closing_fence_length > longest_closed_fence_length then joined[#joined + 1] = closer end end
	return joined
end

local function join_markdown_fence_effects(first, second)
	--: is(first, MarkdownFenceEffect); is(second, MarkdownFenceEffect)
	--: returns(MarkdownFenceEffect)
	if first == empty_markdown_fence_effect then return second end
	if second == empty_markdown_fence_effect then return first end
	return { open_fence_after_no_fence = get_open_markdown_fence_after(second, first.open_fence_after_no_fence),
		backtick_fence_closers = join_markdown_fence_closers(first.backtick_fence_closers, second.backtick_fence_closers, second),
		tilde_fence_closers = join_markdown_fence_closers(first.tilde_fence_closers, second.tilde_fence_closers, second) }
end

local function summarize_markdown_of_string(text)
	--: is(text, String)
	--: returns(MarkdownTextSummary)
	local first_line_end = text:find("\n", 1, true)
	if not first_line_end then return { first_markdown_line_fragment = create_markdown_line_fragment(text, false, false, false), markdown_fence_effect_of_whole_lines = empty_markdown_fence_effect, last_markdown_line_fragment = nil } end
	local last_line_start = #(text:match("^.*\n") or "") + 1
	local effect = empty_markdown_fence_effect
	if text:find("```", 1, true) or text:find("~~~", 1, true) then
		for line in text:sub(first_line_end, last_line_start - 1):gmatch("\n( ? ? ?[`~][`~][`~][^\n]*)") do
			effect = join_markdown_fence_effects(effect, get_markdown_line_fence_effect(create_markdown_line_fragment(line, false, false, false)))
		end
	end
	return { first_markdown_line_fragment = create_markdown_line_fragment(text:sub(1, first_line_end - 1), false, false, false), markdown_fence_effect_of_whole_lines = effect, last_markdown_line_fragment = create_markdown_line_fragment(text:sub(last_line_start), false, false, false) }
end

local function join_markdown_text_summaries(first, second)
	--: is(first, MarkdownTextSummary); is(second, MarkdownTextSummary)
	--: returns(MarkdownTextSummary)
	local first_tail, second_tail = first.last_markdown_line_fragment, second.last_markdown_line_fragment
	if not first_tail then return { first_markdown_line_fragment = join_markdown_line_fragments(first.first_markdown_line_fragment, second.first_markdown_line_fragment), markdown_fence_effect_of_whole_lines = second.markdown_fence_effect_of_whole_lines, last_markdown_line_fragment = second_tail } end
	local middle_line = join_markdown_line_fragments(first_tail, second.first_markdown_line_fragment)
	if not second_tail then return { first_markdown_line_fragment = first.first_markdown_line_fragment, markdown_fence_effect_of_whole_lines = first.markdown_fence_effect_of_whole_lines, last_markdown_line_fragment = middle_line } end
	return { first_markdown_line_fragment = first.first_markdown_line_fragment, markdown_fence_effect_of_whole_lines = join_markdown_fence_effects(join_markdown_fence_effects(first.markdown_fence_effect_of_whole_lines, get_markdown_line_fence_effect(middle_line)), second.markdown_fence_effect_of_whole_lines), last_markdown_line_fragment = second_tail }
end

local markdown_summaries_by_piece_tree = weak_map() --: is(markdown_summaries_by_piece_tree, Map(pieces.PieceTree, MarkdownTextSummary))

local function summarize_markdown_of_piece_tree(all)
	--: is(all, pieces.PieceTree)
	--: returns(MarkdownTextSummary)
	local known = markdown_summaries_by_piece_tree[all]
	if known then return known end
	local left, right = pieces.get_parts(all)
	local summary = left and right and join_markdown_text_summaries(summarize_markdown_of_piece_tree(left), summarize_markdown_of_piece_tree(right)) or summarize_markdown_of_string(pieces.get_text_range(all, 0, all.byte_count))
	markdown_summaries_by_piece_tree[all] = summary
	return summary
end

local function summarize_markdown_of_piece_tree_before(all, byte_offset)
	--: is(all, pieces.PieceTree); is(byte_offset, Number)
	--: returns(MarkdownTextSummary)
	if byte_offset >= all.byte_count then return summarize_markdown_of_piece_tree(all) end
	local left, right = pieces.get_parts(all)
	if not left or not right then return summarize_markdown_of_string(pieces.get_text_range(all, 0, byte_offset)) end
	if byte_offset <= left.byte_count then return summarize_markdown_of_piece_tree_before(left, byte_offset) end
	return join_markdown_text_summaries(summarize_markdown_of_piece_tree(left), summarize_markdown_of_piece_tree_before(right, byte_offset - left.byte_count))
end

-- Reads what hasn't been read of the text yet, until now_ms() reaches deadline_ms. Returns whether all of it has been read now. What was read is kept, also for the parts that a
-- changed text shares with this one, so calling this again goes on where it stopped.
function M.prepare_markdown_fence_summaries_until(content, deadline_ms, now_ms)
	--: is(content, pieces.PieceTree); is(deadline_ms, Number); is(now_ms, Function({}, { Number }))
	--: returns(Boolean)
	local function summarize_piece_tree_before_deadline(all)
		--: is(all, pieces.PieceTree)
		--: returns(Boolean)
		if markdown_summaries_by_piece_tree[all] then return true end
		local left, right = pieces.get_parts(all)
		if left and right then
			if not summarize_piece_tree_before_deadline(left) or not summarize_piece_tree_before_deadline(right) then return false end
		elseif now_ms() >= deadline_ms then return false end
		summarize_markdown_of_piece_tree(all)
		return true
	end
	return summarize_piece_tree_before_deadline(content)
end

function M.is_byte_offset_inside_markdown_code(content, byte_offset)
	--: is(content, pieces.PieceTree); is(byte_offset, Number)
	--: returns(Boolean)
	local summary = summarize_markdown_of_piece_tree_before(content, byte_offset)
	local fence_effect, last_line_fragment = get_markdown_line_fence_effect(summary.first_markdown_line_fragment), summary.last_markdown_line_fragment
	if last_line_fragment then fence_effect = join_markdown_fence_effects(join_markdown_fence_effects(fence_effect, summary.markdown_fence_effect_of_whole_lines), get_markdown_line_fence_effect(last_line_fragment)) end
	if get_open_markdown_fence_after(fence_effect, "") ~= "" then return true end
	local line_before_place = pieces.get_text_range(content, math.max(0, byte_offset - MAX_LINE_BYTE_COUNT_SEARCHED_FOR_CODE_SPAN), byte_offset)	-- Not match("[^\n]*$"), which takes the square of a line's length for each line before the last one.
	line_before_place = line_before_place:sub(#(line_before_place:match("^.*\n") or "") + 1)
	-- A span is closed by as many "`" as opened it.
	local open_backtick_run_length = nil --: is(open_backtick_run_length, Optional(Number))
	for backtick_run in line_before_place:gmatch("`+") do
		if not open_backtick_run_length then open_backtick_run_length = #backtick_run
		elseif #backtick_run == open_backtick_run_length then open_backtick_run_length = nil end
	end
	return open_backtick_run_length ~= nil
end

return M
