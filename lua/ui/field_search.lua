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
	local options = { case = false, word = false, pattern = false } --: is(options, Map(String, Boolean))
	local edited_text, sought, start = text_field.edited_text, "", 0
	local content, all, has_more, is_done = nil, {}, false, true --: is(content, Optional(piece_tree.PieceTree)); is(all, List(regular_expression.Match))
	local with, wrong, timer, goes = nil, nil, nil, false --: is(with, Optional(find_and_replace.Matching)); is(wrong, Optional(String)); is(timer, Optional(timer_queues.Timer))

	-- Updates the marks and the search bar without scrolling to the caret.
	local function told() text_field:record_highlight_change() end

	-- Returns the index of the first match that starts at or after a position.
	local function index_from(at)
		--: is(at, Number)
		--: returns(Number)
		local low, high = 1, #all + 1
		while low < high do
			local middle = math.floor((low + high) / 2)
			local match = all[middle]
			if match and match.start_byte < at then low = middle + 1 else high = middle end
		end
		return low
	end

	local function current()
		--: returns(Optional(Number))
		local from, to = edited_text:selection()
		local index = index_from(from)
		local match = all[index]
		return match and match.start_byte == from and match.end_byte == to and #edited_text.selected == 1 and index or nil
	end

	local function choose(index)
		--: is(index, Number)
		--: returns()
		local match = all[index]
		if not match then return end
		edited_text:select(match.start_byte, match.end_byte)
		text_field:reveal_caret()
	end

	local function stop()
		local before = timer
		timer = nil
		if before then timer_queue:cancel_timer(before) end
	end

	-- Goes to the first match after the position where the search started, when it's known.
	local function arrive()
		if not goes or not is_done then return end
		goes = false
		if #all > 0 then choose(index_from(start) <= #all and index_from(start) or 1) end
	end

	local function begin()
		stop()
		all, has_more, is_done, content = {}, false, true, edited_text.content
		local own = with
		if not own then return end
		local step = nil --: is(step, Optional(find_and_replace.Step))
		is_done = false
		local function go_on()
			timer = nil
			local mine = step or own.start_search(edited_text:text(), MAX_MATCH_COUNT)
			step = mine
			local matches, more = mine()
			if not matches then
				timer = timer_queue:schedule_after(0, go_on)
				return
			end
			all, has_more, is_done = matches, more, true
		end
		local function later()
			go_on()
			if is_done then
				arrive()
				told()
			elseif timer then
				local before = timer
				timer_queue:cancel_timer(before)
				timer = timer_queue:schedule_after(0, later)
			end
		end
		if edited_text:length() > LONG_TEXT_BYTES then timer = timer_queue:schedule_after(TYPING_PAUSE_MS, later) return end
		go_on()
		if not is_done then
			stop()
			timer = timer_queue:schedule_after(0, later)
		end
	end

	local function up_to_date() if content ~= edited_text.content then begin() end end

	local function search_for(text)
		--: is(text, String)
		--: returns()
		sought = text
		with, wrong = nil, nil
		if text ~= "" then
			local made, error_message = find_and_replace.new({ text = text, is_case = options.case == true, is_word = options.word == true, is_pattern = options.pattern == true })
			with, wrong = made, not made and error_message or nil
		end
		begin()
	end



	local function between(from, to)
		--: is(from, Number); is(to, Number)
		--: returns(List(regular_expression.Match))
		up_to_date()
		local matches = {} --: is(matches, List(regular_expression.Match))
		local index = index_from(from)
		local before = all[index - 1]
		if before and before.end_byte > from then matches[1] = before end
		while true do
			local match = all[index]
			if not match or match.start_byte >= to then return matches end
			matches[#matches + 1], index = match, index + 1
		end
	end
	local mark = { list_matches_in_range = between } --: is(mark, editor.SearchMatchProvider)


	local function find(text)
		--: is(text, String)
		--: returns()
		local styled_editor = text_field.styled_editor
		if styled_editor then styled_editor.editor.search_match_provider = text ~= "" and mark or nil end
		if text ~= sought then goes = text ~= "" end
		search_for(text)
		arrive()
		told()
	end

	local function check(name, so)
		--: is(name, String); is(so, Boolean)
		--: returns()
		options[name] = so
		goes = sought ~= ""
		search_for(sought)
		arrive()
		told()
	end

	local function go(by)
		--: is(by, Number)
		--: returns()
		up_to_date()
		if #all == 0 then return end
		local from, to = edited_text:selection()
		local at = current()
		local next_ = 0
		if at then next_ = at + by
		elseif by > 0 then next_ = index_from(to) + by - 1
		else next_ = index_from(from) + by end
		next_ = (next_ - 1) % #all + 1
		local match = all[next_]
		if match then start = match.start_byte end
		choose(next_)
	end

	local function state()
		--: returns(search_bars.SearchState)
		text_field:get_edit_revision()
		text_field:get_highlight_revision()
		up_to_date()
		return { match_count = #all, current_match_index = current(), is_complete = is_done and not has_more, current_match_text = "", error_message = wrong }
	end


	local function replace(by)
		--: is(by, String)
		--: returns()
		up_to_date()
		local at = current()
		local match, matcher = all[at or 0], with
		if not edited_text.can_change or not matcher then return end
		if not match then return go(1) end
		local new = matcher.replaced(edited_text:text(), match, by)
		edited_text:change({ { pos = match.start_byte, removed = edited_text:get_text_range(match.start_byte, match.end_byte), inserted = new } }, "replace", { { anchor = match.start_byte + #new, caret = match.start_byte + #new } })
		text_field:record_change()
		go(1)
	end

	local function replace_all(by)
		--: is(by, String)
		--: returns(Number)
		up_to_date()
		local matcher, first, last = with, all[1], all[#all]
		if not edited_text.can_change or not matcher or not is_done or not first or not last then return 0 end
		local text, parts, caret, moved = edited_text:text(), {}, edited_text.caret, 0 --: is(parts, List(text_edit.TextReplacement))
		for i, match in ipairs(all) do
			local new = matcher.replaced(text, match, by)
			parts[i] = { pos = match.start_byte, removed = text:sub(match.start_byte + 1, match.end_byte), inserted = new }
			if match.end_byte <= caret then moved = moved + #new - (match.end_byte - match.start_byte)
			elseif match.start_byte < caret then moved = match.start_byte + #new - caret + moved end
		end
		local count = #parts
		if count > MAX_REPLACEMENT_COUNT then
			local out, position = {}, first.start_byte --: is(out, List(String))
			for _, part in ipairs(parts) do
				out[#out + 1] = text:sub(position + 1, part.pos)
				out[#out + 1] = part.inserted
				position = part.pos + #part.removed
			end
			parts = { { pos = first.start_byte, removed = text:sub(first.start_byte + 1, last.end_byte), inserted = table.concat(out) } }
		end
		edited_text:change(parts, "replace", { { anchor = max(0, caret + moved), caret = max(0, caret + moved) } })
		text_field:record_change()
		return count
	end

	local function count_lines()
		--: returns(Number)
		return (piece_tree.measured(edited_text.content, piece_tree.lines)[1] or 0) + 1
	end

	-- text: line and column, both counted from 1, such as "12" or "12:5". The column is in characters.
	local function go_to_line(text)
		--: is(text, String)
		--: returns(Boolean)
		local line, column = text:match("^%s*(%d+)%s*[:,]?%s*(%d*)")
		local number = tonumber(line)
		if not number then return false end
		local now = edited_text.content
		number = max(1, min(number, count_lines()))
		local line_start, stop = piece_tree.line_start(now, number), piece_tree.line_start(now, number + 1)
		local inside = piece_tree.get_text_range(now, line_start, min(stop, line_start + 1000000)):gsub("[\r\n]+$", "")
		local left = (tonumber(column) or 1) - 1
		for letter in inside:gmatch("[^\128-\191][\128-\191]*") do
			if left <= 0 then break end
			line_start, left = line_start + #letter, left - 1
		end
		edited_text:select(line_start, line_start)
		text_field:reveal_caret()
		return true
	end

	-- Returns a function that restores the current position.
	local function leaves()
		--: returns(Function({}, {}))
		local anchor, caret = edited_text.anchor, edited_text.caret
		return function()
			if edited_text.content.bytes >= max(anchor, caret) and text_field:select(anchor, caret) then
				text_field:reveal_caret()
			end
		end
	end

	-- Returns the selected text if it's suitable for a search.
	local function selected()
		--: returns(Optional(String))
		local from, to = edited_text:selection()
		if to == from or to - from > 200 then return nil end
		local text = edited_text:get_text_range(from, to)
		return not text:find("[\r\n]") and text or nil
	end

	local editing = { is_option_enabled = options, set_option = check, start_at_caret = function() start = (edited_text:selection()) end, create_caret_restorer = leaves, get_selected_text = selected, can_replace = function() return text_field:is_editable() end, replace_current_match = replace,
		replace_all = replace_all, go_to_line = go_to_line, count_lines = count_lines }  --: is(editing, search_bars.EditableContent)
	local searchable_content = { set_search_text = find, move_by_matches = go, get_state = state, editable_content = editing } --: is(searchable_content, search_bars.SearchableContent)
	return searchable_content
end

return M
