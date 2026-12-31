-- Long texts, of which only what is visible is laid out (text.virtualized_layout), against text.layout, which lays out everything.
local layout = require("text.layout")
local long = require("text.virtualized_layout")
local pieces = require("text.piece_tree")
local support = ...

local eq = support.eq
local style = support.style(16)
style.should_indent_wrapped_lines = true

local T = {}

local seed = 1
local function random(n)
	seed = (seed * 1103515245 + 12345) % 2147483648
	return math.floor(seed / 65536) % n
end

local WORDS = { "a", "some ", "words ", "\t", "\n", "\n\n", "\r\n", "    indented ", "é", "日本語", "👩‍👧", "שלום ", "e\204\129", "verylongwordwithoutanyspaces", "\194\133" }

local function words(n)
	local out = {}
	for i = 1, n do out[i] = WORDS[random(#WORDS) + 1] end
	return table.concat(out)
end

-- What is laid out is this part of the text, cut where it may be, and lines and y follow on each other.
local function check(all, text)
	assert(pieces.get_text(all.content) == text)
	local seen, at, y = all.viewport_layout, all.viewport_layout.start_byte, all.viewport_layout.start_y
	for i, par in ipairs(seen.paragraphs) do
		eq(par.start_byte, at) eq(par.index, i)
		assert(par.text == text:sub(at + 1, at + #par.text), "a paragraph shows its text")
		if not par.is_continued then assert(at == 0 or text:sub(at, at):find("[\n\r\133]"), "begins at " .. at) end
		at = at + #par.text
	end
	eq(seen.end_byte, at)
	for i, line in ipairs(seen.lines) do
		eq(line.index, i) assert(math.abs(line.top - y) < 1e-6)
		y = y + line.height
	end
	if at == #text then assert(math.abs(all:get_height() - y) < 1e-6) else assert(all:get_height() > y - 1e-6) end
end

function T.positions_are_those_of_a_whole_layout()
	for _ = 1, 40 do
		local text, width = words(random(400)), 60 + random(400)
		local whole, all = layout.create_layout(text, style):set_width(width), long.create_virtualized_layout(pieces.from_text(text), style)
		all:set_width(width)
		for _ = 1, 40 do
			local at = random(#text + 1)
			while text:find("^[\128-\191]", at + 1) do at = at - 1 end
			at = whole:get_line_relative_to(at, "down", 0) and whole:find_next_grapheme_offset(whole:find_next_grapheme_offset(at, -1), 1)
			local aff, dir = random(2) == 0 and "up" or "down", random(2) * 2 - 1
			for _, name in ipairs({ "find_next_grapheme_offset", "get_word_range", "get_paragraph_content_range" }) do
				local a, b = whole[name](whole, at, dir)
				local c, d = all[name](all, at, dir)
				eq(c, a, name .. " at " .. at) eq(d, b, name .. " at " .. at)
			end
			for _, name in ipairs({ "find_visually_adjacent_position", "get_line_bounds" }) do
				local a, b, c, d = whole[name](whole, at, aff, dir)
				local e, f, g, h = all[name](all, at, aff, dir)
				eq(e, a, name) eq(f, b) eq(g, c) eq(h, d)
			end
			eq(all:find_word_boundary(at, dir, "end"), whole:find_word_boundary(at, dir, "end"))
			local n = random(60) - 30
			local one, other = whole:get_line_relative_to(at, aff, n), all:get_line_relative_to(at, aff, n)
			eq(other and other.start_byte, one and one.start_byte) eq(other and other.x, one and one.x)
			eq((all:get_caret_rectangle(at, aff)), (whole:get_caret_rectangle(at, aff)))
		end
	end
end

function T.edits_and_scrolling()
	for round = 1, 12 do
		-- Every third is one of few long lines.
		local text = words(random(6000))
		if round % 3 == 0 then text = text:gsub("[\r\n\133]", " "):gsub("\194", "") .. "\n" .. text end
		local all, top, high = long.create_virtualized_layout(pieces.from_text(text), style), 0, 300
		all:set_width(200 + random(300))
		for step = 1, 150 do
			local kind = random(10)
			if kind < 4 then
				-- Around what is visible, or anywhere.
				local near = random(3) > 0 and all.scroll_anchor.start_byte + random(600) - 100 or random(#text + 1)
				local from = math.max(0, math.min(near, #text))
				local to = math.min(#text, from + (random(3) == 0 and random(3000) or random(3)))
				while text:find("^[\128-\191]", from + 1) do from = from - 1 end
				while text:find("^[\128-\191]", to + 1) do to = to + 1 end
				local new = words(random(20) == 0 and 3000 or random(4))
				text = text:sub(1, from) .. new .. text:sub(to + 1)
				all:replace_text_range(from, to, new)
			elseif kind < 8 then top = top + random(900) - 400
			elseif kind == 8 then top = random(math.floor(all:get_height()) + 1)
			else all:set_width(150 + random(400)) end
			top = math.max(0, math.min(top, all:get_height() - high))
			-- As a view does it: the line that is at the top stays there.
			for _ = 1, 10 do
				local line = all.scroll_anchor
				local before, at = line.y - all.unreported_movement - top, line.start_byte
				local jumps = all.viewport_layout.paragraphs[1] == nil or top + all.unreported_movement > all.viewport_layout.start_y + all.viewport_layout.height or top + all.unreported_movement + high < all.viewport_layout.start_y
				local by = all:show_range(top, top + high)
				if not jumps then
					local found = all.viewport_layout:get_line_at(at, "down")
					if all:is_laid_out(at) then assert(math.abs(found.top - (top + by) - before) < 1e-6, ("round %d, step %d: it jumped by %g"):format(round, step, found.top - top - by - before)) end
				end
				local moved = math.max(0, math.min(top + by, all:get_height() - high))
				if moved == top then break end
				top = moved
			end
			check(all, text)
			local seen = all.viewport_layout
			assert(seen.start_y <= top + 1e-6, "from the top on")
			assert(seen.start_y + seen.height >= math.min(top + high, all:get_height()) - 1e-6, "to the bottom")
		end
	end
end

-- Rows between random paragraphs, some in place of paragraphs. What is laid out is what isn't hidden, with the rows between.
function T.scrolls_to_where_another_layout_was()
	local text = words(6000)
	for _ = 1, 20 do
		local one, other, top = long.create_virtualized_layout(pieces.from_text(text), style), long.create_virtualized_layout(pieces.from_text(text), style), 0
		one:set_width(240) other:set_width(240)
		for _ = 1, 3 do
			top = random(math.floor(one:get_height()))
			top = top + one:show_range(top, top + 300)
		end
		local was, start = one:get_scroll_position(), random(3000)
		other:request_scroll_position(was)
		eq(other:get_scroll_position().line_start_byte, was.line_start_byte)
		local now = start + other:show_range(start, start + 300)
		eq(other:get_scroll_position().line_start_byte, was.line_start_byte)
		assert(math.abs(other:get_line_at(was.line_start_byte, "down").top - now - (one:get_line_at(was.line_start_byte, "down").top - top)) < 1e-6)
		eq(other:show_range(now, now + 300), 0)
	end
end

function T.rows_between_paragraphs()
	for round = 1, 30 do
		local text = words(random(1500)) .. "\n"
		local all, top, high = long.create_virtualized_layout(pieces.from_text(text), style), 0, 300
		all:set_width(200 + random(300))
		local function starts_of()
			local out = { 0 }
			for i = 1, #text do if text:sub(i, i) == "\n" then out[#out + 1] = i end end
			return out
		end
		local function some_rows()
			local rows, starts, i = {}, starts_of(), 1
			while i <= #starts do
				if random(4) == 0 then
					local upto = random(2) == 0 and i or math.min(#starts, i + random(6))
					rows[#rows + 1] = { start_byte = starts[i], end_byte = starts[upto], height = 5 + random(60), name = "row" }
					i = upto
				end
				i = i + 1
			end
			return rows
		end
		for step = 1, 40 do
			local kind = random(8)
			local at, before = all.scroll_anchor.start_byte, all.scroll_anchor.y - all.unreported_movement - top
			if kind == 0 then
				local line, was_hidden = all.scroll_anchor, #all.viewport_layout.paragraphs == 0
				all:set_rows(some_rows())
				if not was_hidden and line.start_byte == at then assert(math.abs(all.scroll_anchor.y - all.unreported_movement - top - before) < 1e-6, "the first line stays") end
			elseif kind < 4 then
				local from = random(#text)
				while text:find("^[\128-\191]", from + 1) do from = from - 1 end
				local to = math.min(#text - 1, from + (random(3) == 0 and random(300) or 0))
				while text:find("^[\128-\191]", to + 1) do to = to + 1 end
				to = math.max(from, to)
				local new = words(random(4)) .. (random(5) == 0 and "\n" or "")
				text = text:sub(1, from) .. new .. text:sub(to + 1)
				all:replace_text_range(from, to, new)
			elseif kind == 4 then all:set_width(150 + random(400))
			else top = random(math.floor(all:get_height()) + 1) end
			for _ = 1, 10 do
				local moved = math.max(0, math.min(top + all:show_range(top, top + high), all:get_height() - high))
				if moved == top then break end
				top = moved
			end
			local place = ("round %d, step %d"):format(round, step)
			for _, row in ipairs(all.rows) do
				for _, one in ipairs({ row.start_byte, row.end_byte }) do assert(one == 0 or text:sub(one, one):find("[\n\r\133]"), place .. ": a row at a paragraph") end
			end
			-- All of it at once: paragraphs that aren't hidden, one after another, and each row once.
			if step % 8 == 0 then
				all:show_range(0, 1e7)
				local at_byte, y, height, placed = 0, 0, 0, all:list_rows_between(-1, 1e9)
				eq(#placed, #all.rows, place)
				for i, one in ipairs(placed) do eq(one.row, all.rows[i], place) end
				for _, row in ipairs(all.rows) do height = height + row.height end
				for _, par in ipairs(all.viewport_layout.paragraphs) do
					at_byte, y = at_byte + par.hidden_byte_count, y + par.rows_above_height
					eq(par.start_byte, at_byte, place) assert(math.abs(par.top - y) < 1e-6, place)
					assert(par.text == "" or not all:is_hidden(at_byte), place .. ": it isn't hidden")
					eq(par.text, text:sub(at_byte + 1, at_byte + #par.text), place)
					at_byte, y, height = at_byte + #par.text, y + par.height, height + par.height
				end
				eq(at_byte, #text, place) assert(math.abs(all:get_height() - height) < 1e-6, place .. ": the height")
				top = 0
			end
		end
	end
end

function T.wrapped_lines_hang_at_their_indentation()
	local text = "\tif one and two then three four five six seven end\nshort words that are wrapped too, more or less"
	local whole = layout.create_layout(text, style):set_width(200)
	local indent = layout.measure_indentation("\t", whole.style)
	assert(indent > 0)
	for i, line in ipairs(whole.lines) do
		local is_first = i == 1 or whole.lines[i - 1].paragraph ~= line.paragraph
		eq(line.x, line.paragraph.index == 1 and not is_first and indent or 0) assert(line.x + line.width <= 200 + 1e-6)
	end
	-- Not by more than half, or nothing would fit.
	whole = layout.create_layout(("\t"):rep(20) .. "some words after a lot of tabs", style):set_width(200)
	eq(whole.lines[#whole.lines].x, 100)
	local plain = {}
	for k, v in pairs(style) do plain[k] = v end
	plain.should_indent_wrapped_lines = nil
	for _, line in ipairs(layout.create_layout(text, plain):set_width(200).lines) do eq(line.x, 0) end
end

function T.bold_and_italic_change_only_their_letters()
	local text = "some bold and italic words\n" .. ("and more of them "):rep(20)
	local all, now = long.create_virtualized_layout(pieces.from_text(text), style), {}
	all:set_width(300)
	all.list_emphasis = function() return now end
	all:show_range(0, 300)
	local function faces(par)
		local out, seen = {}, {}
		for _, line in ipairs(par.lines) do
			for _, run in ipairs(line.glyph_runs) do
				if not seen[run.face.id] then out[#out + 1], seen[run.face.id] = run.face.id, true end
			end
		end
		return #out
	end
	eq(faces(all.viewport_layout.paragraphs[1]), 1)
	local second = all.viewport_layout.paragraphs[2]
	now = { { start_byte = 5, end_byte = 9, font_style = "bold" }, { start_byte = 14, end_byte = 20, font_style = "italic" } }
	all:update_emphasis() check(all, text)
	eq(faces(all.viewport_layout.paragraphs[1]), 3) eq(all.viewport_layout.paragraphs[2], second, "the others stay as they are")
	local x = all:get_caret_rectangle(5, "down")
	-- Also in what is typed anew.
	now = { { start_byte = 6, end_byte = 10, font_style = "bold" }, { start_byte = 15, end_byte = 21, font_style = "italic" } }
	all:replace_text_range(0, 0, "x")
	eq(faces(all.viewport_layout.paragraphs[1]), 3) assert(all:get_caret_rectangle(6, "down") > x)
	now = {}
	all:update_emphasis() eq(faces(all.viewport_layout.paragraphs[1]), 1)
end

function T.numbers_of_lines()
	local all = long.create_virtualized_layout(pieces.from_text("a\nb\r\nc\rd"), style)
	eq(all:get_line_number(0), 1) eq(all:get_line_number(1), 1) eq(all:get_line_number(2), 2) eq(all:get_line_number(5), 3) eq(all:get_line_number(8), 4)
end

return T
