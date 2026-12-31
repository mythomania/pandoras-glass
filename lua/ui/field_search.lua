-- Search and replace in the text of a field (ui.text_field), for the search bar (SearchableContent in ui.search).
-- The matches are always those of the current text. After a change, the text is searched again when the state is requested. A long text or
-- a slow regular expression is searched in parts, and there are no matches until that is finished.
local text_edit = require("text.edit")
local editor = require("text.editor")
local text_fields = require("ui.text_field")
local find_and_replace = require("text.find_and_replace")
local regular_expression = require("text.regular_expression")
local piece_tree = require("text.piece_tree")
local search_bars = require("ui.search")
local timer_queues = require("ui.timer")

local M = {}

local max, min = math.max, math.min

-- MAX_MATCH_COUNT: no user goes through more matches. LONG_TEXT_BYTES: longer texts are only searched when the user has paused typing for
-- TYPING_PAUSE_MS.
local MAX_MATCH_COUNT, LONG_TEXT_BYTES, TYPING_PAUSE_MS = 100000, 500000, 150
-- More replacements than this are combined into one that replaces everything from the first to the last (as in text.line_edits).
local MAX_REPLACEMENT_COUNT = 200


function M.new(text_field, timer_queue)
	--: is(text_field, text_fields.Field); is(timer_queue, timer_queues.TimerQueue)
	--: returns(search_bars.SearchableContent)
	local is_option_enabled = { case = false, word = false, pattern = false } --: is(is_option_enabled, Map(String, Boolean))
	local edited_text, search_text, search_start = text_field.edited_text, "", 0
	local content, matches, has_more, is_done = nil, {}, false, true --: is(content, Optional(piece_tree.PieceTree)); is(matches, List(regular_expression.Match))
	local active_matcher, search_error, timer, should_go_to_match = nil, nil, nil, false --: is(active_matcher, Optional(find_and_replace.TextMatcher)); is(search_error, Optional(String)); is(timer, Optional(timer_queues.Timer))

	-- Updates the marks and the search bar without scrolling to the caret.
	local function record_change() text_field:record_highlight_change() end

	-- Returns the index of the first match that starts at or after a position.
	local function find_match_index(byte_offset)
		--: is(byte_offset, Number)
		--: returns(Number)
		local low, high = 1, #matches + 1
		while low < high do
			local middle = math.floor((low + high) / 2)
			local match = matches[middle]
			if match and match.start_byte < byte_offset then low = middle + 1 else high = middle end
		end
		return low
	end

	local function find_current_index()
		--: returns(Optional(Number))
		local selection_start, selection_end = edited_text:selection()
		local index = find_match_index(selection_start)
		local match = matches[index]
		return match and match.start_byte == selection_start and match.end_byte == selection_end and #edited_text.selected == 1 and index or nil
	end

	local function select_match(index)
		--: is(index, Number)
		--: returns()
		local match = matches[index]
		if not match then return end
		edited_text:select(match.start_byte, match.end_byte)
		text_field:reveal_caret()
	end

	local function stop_searching()
		local previous_timer = timer
		timer = nil
		if previous_timer then timer_queue:cancel_timer(previous_timer) end
	end

	-- Goes to the first match after the position where the search started, when it's known.
	local function go_to_first_match()
		if not should_go_to_match or not is_done then return end
		should_go_to_match = false
		if #matches > 0 then select_match(find_match_index(search_start) <= #matches and find_match_index(search_start) or 1) end
	end

	local function start_searching()
		stop_searching()
		matches, has_more, is_done, content = {}, false, true, edited_text.content
		local used_matcher = active_matcher
		if not used_matcher then return end
		local run_next_step = nil --: is(run_next_step, Optional(find_and_replace.SearchStep))
		is_done = false
		local function continue_searching()
			timer = nil
			local run_step = run_next_step or used_matcher.start_search(edited_text:text(), MAX_MATCH_COUNT)
			run_next_step = run_step
			local found_matches, has_more_matches = run_step()
			if not found_matches then
				timer = timer_queue:schedule_after(0, continue_searching)
				return
			end
			matches, has_more, is_done = found_matches, has_more_matches, true
		end
		local function run_scheduled_step()
			continue_searching()
			if is_done then
				go_to_first_match()
				record_change()
			elseif timer then
				local previous_timer = timer
				timer_queue:cancel_timer(previous_timer)
				timer = timer_queue:schedule_after(0, run_scheduled_step)
			end
		end
		if edited_text:length() > LONG_TEXT_BYTES then timer = timer_queue:schedule_after(TYPING_PAUSE_MS, run_scheduled_step) return end
		continue_searching()
		if not is_done then
			stop_searching()
			timer = timer_queue:schedule_after(0, run_scheduled_step)
		end
	end

	local function search_changed_text() if content ~= edited_text.content then start_searching() end end

	local function search_for(text)
		--: is(text, String)
		--: returns()
		search_text = text
		active_matcher, search_error = nil, nil
		if text ~= "" then
			local new_matcher, error_message = find_and_replace.create_matcher({ text = text, is_case_sensitive = is_option_enabled.case == true, is_whole_word = is_option_enabled.word == true, is_regular_expression = is_option_enabled.pattern == true })
			active_matcher, search_error = new_matcher, not new_matcher and error_message or nil
		end
		start_searching()
	end



	local function list_matches_in_range(start_byte, end_byte)
		--: is(start_byte, Number); is(end_byte, Number)
		--: returns(List(regular_expression.Match))
		search_changed_text()
		local matches_in_range = {} --: is(matches_in_range, List(regular_expression.Match))
		local index = find_match_index(start_byte)
		local previous_match = matches[index - 1]
		if previous_match and previous_match.end_byte > start_byte then matches_in_range[1] = previous_match end
		while true do
			local match = matches[index]
			if not match or match.start_byte >= end_byte then return matches_in_range end
			matches_in_range[#matches_in_range + 1], index = match, index + 1
		end
	end
	local match_provider = { list_matches_in_range = list_matches_in_range } --: is(match_provider, editor.SearchMatchProvider)


	local function set_search_text(text)
		--: is(text, String)
		--: returns()
		local styled_editor = text_field.styled_editor
		if styled_editor then styled_editor.editor.search_match_provider = text ~= "" and match_provider or nil end
		if text ~= search_text then should_go_to_match = text ~= "" end
		search_for(text)
		go_to_first_match()
		record_change()
	end

	local function set_option(name, is_enabled)
		--: is(name, String); is(is_enabled, Boolean)
		--: returns()
		is_option_enabled[name] = is_enabled
		should_go_to_match = search_text ~= ""
		search_for(search_text)
		go_to_first_match()
		record_change()
	end

	local function move_by_matches(match_delta)
		--: is(match_delta, Number)
		--: returns()
		search_changed_text()
		if #matches == 0 then return end
		local selection_start, selection_end = edited_text:selection()
		local current_index = find_current_index()
		local next_index = 0
		if current_index then next_index = current_index + match_delta
		elseif match_delta > 0 then next_index = find_match_index(selection_end) + match_delta - 1
		else next_index = find_match_index(selection_start) + match_delta end
		next_index = (next_index - 1) % #matches + 1
		local match = matches[next_index]
		if match then search_start = match.start_byte end
		select_match(next_index)
	end

	local function get_state()
		--: returns(search_bars.SearchState)
		text_field:get_edit_revision()
		text_field:get_highlight_revision()
		search_changed_text()
		return { match_count = #matches, current_match_index = find_current_index(), is_complete = is_done and not has_more, current_match_text = "", error_message = search_error }
	end


	local function replace_match(replacement)
		--: is(replacement, String)
		--: returns()
		search_changed_text()
		local current_index = find_current_index()
		local match, used_matcher = matches[current_index or 0], active_matcher
		if not edited_text.can_change or not used_matcher then return end
		if not match then return move_by_matches(1) end
		local new_text = used_matcher.replace_match(edited_text:text(), match, replacement)
		edited_text:replace_ranges({ { pos = match.start_byte, removed = edited_text:get_text_range(match.start_byte, match.end_byte), inserted = new_text } }, "replace", { { anchor = match.start_byte + #new_text, caret = match.start_byte + #new_text } })
		text_field:record_change()
		move_by_matches(1)
	end

	local function replace_all(replacement)
		--: is(replacement, String)
		--: returns(Number)
		search_changed_text()
		local used_matcher, first_match, last_match = active_matcher, matches[1], matches[#matches]
		if not edited_text.can_change or not used_matcher or not is_done or not first_match or not last_match then return 0 end
		local text, replacements, caret, caret_change = edited_text:text(), {}, edited_text.caret, 0 --: is(replacements, List(text_edit.TextReplacement))
		for i, match in ipairs(matches) do
			local new_text = used_matcher.replace_match(text, match, replacement)
			replacements[i] = { pos = match.start_byte, removed = text:sub(match.start_byte + 1, match.end_byte), inserted = new_text }
			if match.end_byte <= caret then caret_change = caret_change + #new_text - (match.end_byte - match.start_byte)
			elseif match.start_byte < caret then caret_change = match.start_byte + #new_text - caret + caret_change end
		end
		local count = #replacements
		if count > MAX_REPLACEMENT_COUNT then
			local text_parts, position = {}, first_match.start_byte --: is(text_parts, List(String))
			for _, text_replacement in ipairs(replacements) do
				text_parts[#text_parts + 1] = text:sub(position + 1, text_replacement.pos)
				text_parts[#text_parts + 1] = text_replacement.inserted
				position = text_replacement.pos + #text_replacement.removed
			end
			replacements = { { pos = first_match.start_byte, removed = text:sub(first_match.start_byte + 1, last_match.end_byte), inserted = table.concat(text_parts) } }
		end
		edited_text:replace_ranges(replacements, "replace", { { anchor = max(0, caret + caret_change), caret = max(0, caret + caret_change) } })
		text_field:record_change()
		return count
	end

	local function count_lines()
		--: returns(Number)
		return (piece_tree.get_measured_values(edited_text.content, piece_tree.line_and_utf16_measure)[1] or 0) + 1
	end

	-- text: line and column, both counted from 1, such as "12" or "12:5". The column is in characters.
	local function go_to_line(text)
		--: is(text, String)
		--: returns(Boolean)
		local line, column = text:match("^%s*(%d+)%s*[:,]?%s*(%d*)")
		local number = tonumber(line)
		if not number then return false end
		local current_content = edited_text.content
		number = max(1, min(number, count_lines()))
		local byte_offset, line_end = piece_tree.get_line_start(current_content, number), piece_tree.get_line_start(current_content, number + 1)
		local line_text = piece_tree.get_text_range(current_content, byte_offset, min(line_end, byte_offset + 1000000)):gsub("[\r\n]+$", "")
		local remaining_columns = (tonumber(column) or 1) - 1
		for letter in line_text:gmatch("[^\128-\191][\128-\191]*") do
			if remaining_columns <= 0 then break end
			byte_offset, remaining_columns = byte_offset + #letter, remaining_columns - 1
		end
		edited_text:select(byte_offset, byte_offset)
		text_field:reveal_caret()
		return true
	end

	-- Returns a function that restores the current position.
	local function create_caret_restorer()
		--: returns(Function({}, {}))
		local anchor, caret = edited_text.anchor, edited_text.caret
		return function()
			if edited_text.content.byte_count >= max(anchor, caret) and text_field:select(anchor, caret) then
				text_field:reveal_caret()
			end
		end
	end

	-- Returns the selected text if it's suitable for a search.
	local function get_selected_text()
		--: returns(Optional(String))
		local selection_start, selection_end = edited_text:selection()
		if selection_end == selection_start or selection_end - selection_start > 200 then return nil end
		local text = edited_text:get_text_range(selection_start, selection_end)
		return not text:find("[\r\n]") and text or nil
	end

	local editable_content = { is_option_enabled = is_option_enabled, set_option = set_option, start_at_caret = function() search_start = (edited_text:selection()) end, create_caret_restorer = create_caret_restorer, get_selected_text = get_selected_text, can_replace = function() return text_field:is_editable() end, replace_current_match = replace_match,
		replace_all = replace_all, go_to_line = go_to_line, count_lines = count_lines }  --: is(editable_content, search_bars.EditableContent)
	local searchable_content = { set_search_text = set_search_text, move_by_matches = move_by_matches, get_state = get_state, editable_content = editable_content } --: is(searchable_content, search_bars.SearchableContent)
	return searchable_content
end

return M
