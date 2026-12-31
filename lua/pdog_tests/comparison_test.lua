-- A text compared with another version of it while it is edited (text.comparison, and how text.editor shows it).
local comparisons = require("text.comparison")
local edits = require("text.edit")
local editor = require("text.editor")
local pieces = require("text.piece_tree")
local support = ...
local eq = support.eq
local style = support.style(16)
local T = {}

local EXACT = { ignores_space = false }
local function numbered(n) local out = {} for i = 1, n do out[i] = "line " .. i .. "\n" end return out end

local function compared(before, after)
	local on = edits.new({ text = after, multiline = true, now_ms = function() return 0 end })
	on:select(0, 0)
	return on, comparisons.new(on, pieces.from_text(before), EXACT, function() end)
end

function T.changes_are_found_and_reverted()
	local on, own = compared("a\nb\nc\nd\n", "a\nx\nc\n")
	eq(#own.regions, 2) eq(own:get_base_text(own.regions[1]), "b") eq(own:get_base_text(own.regions[2]), "d")
	eq(own:get_adjacent_region(0, 1), own.regions[1]) eq(own:get_adjacent_region(2, 1), own.regions[2]) eq(own:get_adjacent_region(6, 1), nil) eq(own:get_adjacent_region(6, -1), own.regions[1]) eq(own:get_adjacent_region(2, -1), nil)
	own:revert_region(own.regions[1]) eq(on:text(), "a\nb\nc\n") eq(#own.regions, 1)
	own:revert_region(own.regions[1]) eq(on:text(), "a\nb\nc\nd\n") eq(#own.regions, 0)
	on:undo() on:undo() eq(on:text(), "a\nx\nc\n") eq(#own.regions, 2)
	on:select(1, 1) on:type_text("y") eq(#own.regions, 2) eq(own.regions[1].after_start_byte, 0)
	own:close() on:type_text("z") eq(own.regions[1].after_end_byte, 5)
end

-- What a fold hides is never deleted from outside of it.
function T.deleting_beside_a_fold()
	local lines = numbered(40)
	local before = table.concat(lines)
	lines[2] = "another\n"
	local after = table.concat(lines)
	for _, case in ipairs({ { #after, -1, "char" }, { #after, -1, "word" }, { 0, 1, "char" }, { 0, 1, "word" } }) do
		local on, own = compared(before, after)
		local at, dir = case[1], case[2]
		local ed = editor.create_editor(on, style)
		ed:set_width(500) ed:set_comparison(own)
		on:select(at, at) ed:set_visible_range(0, 2000)
		if dir > 0 then
			-- The last line above the fold.
			local fold = own:list_unchanged_runs()[1]
			at = fold.start_byte - 1
			on:select(at, at) ed:set_visible_range(0, 2000)
		end
		assert(#own:list_unchanged_runs() > 0, "something is folded")
		ed:delete_text(dir, case[3])
		assert(#on:text() >= #after - 8 and #on:text() < #after, "deleted " .. #after - #on:text())
		on:undo() ed:set_visible_range(0, 2000)
		on:select(at, at) ed:set_visible_range(0, 2000)
		if dir < 0 then ed:move_left() else ed:move_right() end
		eq(on.caret, at + dir)
	end
end

-- Beside each other, what both texts have is level: removed lines begin where the added ones do, and what they need more is left free below these.
function T.the_base_is_beside_the_text()
	local on, own = compared("one\na\nb\nc\ntwo\nd\nthree\nlast\nx\ny", "one\nA\ntwo\nnew\nthree\nlast")
	local ed = editor.create_editor(on, style)
	ed:set_comparison(own) ed:set_base_beside_text(true, 600, 50) ed:set_width(500)
	ed:set_visible_range(0, 2000)
	local high, changes = ed.virtualized_layout.line_height, ed:get_visible_content(0, 2000).displayed_changes
	local rows = {}
	for i, one in ipairs(changes.comparison_rows) do rows[i] = ("%s %d %d"):format(one.discriminator, math.floor(one.y / high + 0.5), math.floor(one.height / high + 0.5)) end
	eq(table.concat(rows, ","), "removed 1 3,removed 5 1,removed 7 3")
	eq(#changes.added_line_ranges, 3) eq(math.floor(ed:get_height() / high + 0.5), 10)
	eq(changes.unchanged_lines_by_index[1].base_line_number, 1) eq(changes.unchanged_lines_by_index[2], nil) eq(changes.unchanged_lines_by_index[3].base_line_number, 5) eq(changes.unchanged_lines_by_index[5].base_line_number, 7)
	-- Selecting in the base, whose column is 600 to the left.
	local function chosen(from_line, to_line, unit)
		ed:start_pointer_selection(-600, high * (from_line - 0.5), unit) ed:extend_pointer_selection(-600, high * (to_line - 0.5))
		return (ed:get_selected_text())
	end
	eq(chosen(1, 3, "char"), "one\na\n") eq(chosen(3, 4, "word"), "b\nc") eq(chosen(5, 6, "char"), "two\n") eq(chosen(6, 7, "paragraph"), "d\nthree") eq(chosen(9, 9, "word"), "x")
	eq(#ed:get_visible_content(0, 2000).displayed_changes.base_selection_rectangles, 1)
	ed:start_pointer_selection(0, 2, "word") eq(ed:get_selected_text(), "one") eq(#ed:get_visible_content(0, 2000).displayed_changes.base_selection_rectangles, 0)
	on:select(0, 0)
	own:revert_region(own.regions[1]) ed:set_visible_range(0, 2000)
	eq(ed:get_visible_content(0, 2000).displayed_changes.unchanged_lines_by_index[5].base_line_number, 5) eq(math.floor(ed:get_height() / high + 0.5), 10)
	own:set_difference_options({ ignores_space = true }) ed:set_visible_range(0, 2000) eq(#own.regions, 2)
	ed:set_base_beside_text(false, 0, 0) ed:set_visible_range(0, 2000) eq(ed:get_visible_content(0, 2000).displayed_changes.unchanged_lines_by_index, nil)
	eq(math.floor(ed:get_height() / high + 0.5), 11)
end

function T.long_texts_stay_level()
	local before, after = {}, {} --: is(before, List(String)); is(after, List(String))
	for i = 1, 3000 do
		local line = ("%d %s\n"):format(i, ("word "):rep(i * 7 % 40))
		if i % 11 ~= 0 then before[#before + 1] = line end
		if i % 13 > 1 then after[#after + 1] = line end
	end
	local on, own = compared(table.concat(before), table.concat(after))
	local ed = editor.create_editor(on, style)
	ed:set_comparison(own) ed:set_base_beside_text(true, 600, 50) ed:set_width(300)
	for i = 0, 60 do
		local top = (i * 7919) % math.floor(ed:get_height())
		top = top + ed:set_visible_range(top, top + 600)
		eq(ed:set_visible_range(top, top + 600), 0)
		local parts = ed.virtualized_layout
		for _, one in ipairs(ed:list_removed_blocks_between(top, top + 600)) do
			local region = one.region
			local below = parts:get_paragraph_y(region.after_end_byte)
			assert(one.y + one.height <= below + 0.1 or below >= parts:get_height() - 0.1, "it ends before what is unchanged")
		end
	end
end

function T.unchanged_lines_are_folded()
	local lines = numbered(40)
	local before = table.concat(lines)
	lines[20] = "another\n"
	local after = table.concat(lines)
	local on, own = compared(before, after)
	on:select(own.regions[1].after_start_byte, own.regions[1].after_start_byte)
	local folds = own:list_unchanged_runs()
	eq(#folds, 2) eq(folds[1].start_byte, 0) eq(folds[1].hidden_line_count, 16) eq(after:sub(folds[1].end_byte + 1, folds[1].end_byte + 7), "line 17") eq(after:sub(folds[2].start_byte + 1, folds[2].start_byte + 7), "line 24") eq(folds[2].end_byte, #after)
	local ed = editor.create_editor(on, style)
	ed:set_width(500) ed:set_comparison(own)
	ed:set_visible_range(0, 2000)
	local high = ed.virtualized_layout.line_height
	-- 40 lines and the empty last one, less 16 and 17, a removed one, and two rows of a line and a half.
	assert(math.abs(ed:get_height() - high * (8 + 1 + 3)) < 1e-6, "its height: " .. ed:get_height() / high)
	local shown = ed:get_visible_content(0, 2000)
	eq(#shown.displayed_changes.added_line_ranges, 1) eq(#shown.displayed_changes.comparison_rows, 3)
	local first, removed = shown.displayed_changes.comparison_rows[1], shown.displayed_changes.comparison_rows[2]
	eq(first.discriminator, "fold") eq(first.line_count, 16) eq(removed.discriminator, "removed")
	assert(math.abs(removed.y + removed.height - shown.displayed_changes.added_line_ranges[1].y) < 1e-6, "right above the line")
	-- Nothing is above the fold, so Up goes to the start of the text, which opens it.
	ed:start_pointer_selection(5, first.y + first.height + 2, "char") ed:move_lines(-1)
	eq(on.caret, 0)
	ed:set_visible_range(0, 2000) eq(#ed:get_visible_content(0, 2000).displayed_changes.comparison_rows, 2)
	-- So does a press, and that one stays open.
	local last = ed:get_visible_content(0, 2000).displayed_changes.comparison_rows[2]
	ed:start_pointer_selection(5, last.y + 3, "char") ed:set_visible_range(0, 2000) eq(#ed:get_visible_content(0, 2000).displayed_changes.comparison_rows, 1)
	on:select(#after, #after) own:show_unchanged_run(0) ed:set_visible_range(0, 2000) eq(#own:list_unchanged_runs(), 0)
	ed:set_comparison(nil) ed:set_visible_range(0, 2000) eq(ed:get_visible_content(0, 2000).displayed_changes, nil)
end

function T.removed_lines_wrap_at_the_new_width()
	local on, own = compared(("word "):rep(40) .. "\nb\n", "b\n")
	local ed = editor.create_editor(on, style)
	local function height()
		ed:set_visible_range(0, 2000)
		return ed.virtualized_layout:list_rows_between(-10, 2000)[1].row.height
	end
	ed:set_width(200) ed:set_comparison(own)
	local narrow = height()
	ed:set_width(5000)
	assert(height() < narrow / 2, "wrapped as before")
end

function T.long_removed_parts()
	local before = table.concat(numbered(20000))
	local on, own = compared(before, "line 1\nline 20000\n")
	local ed = editor.create_editor(on, style)
	ed:set_width(300) ed:set_comparison(own)
	local top = 0
	for _ = 1, 20 do
		top = top + 9000
		top = top + ed:set_visible_range(top, top + 600)
		local rows = ed:get_visible_content(top, top + 600).displayed_changes.comparison_rows
		eq(#rows, 1) local row = rows[1]
		assert(row.y + row.removed_text_layout.viewport_layout.lines[row.first_line_index].top <= top + 1 and row.y + row.removed_text_layout.viewport_layout.lines[row.last_line_index].top >= top + 570, "what is visible of it is laid out")
		assert(#row.removed_text_layout.viewport_layout.lines < 400)
	end
	assert(math.abs(ed:get_height() - 20001 * ed.virtualized_layout.line_height) < 40)
end

return T
