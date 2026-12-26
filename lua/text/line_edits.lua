-- What is done to whole lines of a text, for all its selections at once, each as one undo step. A line belongs to a selection if a part of it is
-- selected or the caret is in it; a selection that ends at the start of a line doesn't reach into it.
--
--   move(on, dir): swaps the lines with the one above (dir -1) or below (1)
--   duplicate(on): puts a copy below, and selects it. remove(on)
--   indent(on, unit): by a tab or by spaces, except for empty lines. outdent(on, width): by a tab or by up to `width` spaces
--   join(on): with the next line, or all lines of a selection
--   comment(on, marks): with { line } before each line or { around } before and after its text; takes them away if all lines have them already
--   break_line(on, code): a new line with the same indentation as the one before. With code, one level more after a line that opens a block, and a line that only begins with what closes one goes a level back
--   type_closing(on, code): after a closing bracket was typed: if it's the first in its line, the line goes a level back
--   insert_tab(on, unit): a tab, or spaces up to the next step
--   indentation(content) -> what the text is indented with: "\t", or as many spaces. nil if nothing in its beginning is
-- on: from text.edit. Each returns whether it changed anything.
local edits = require("text.edit")
local pieces = require("text.pieces")

local M = {}

local max, min = math.max, math.min

-- More edits than this in a row become one that replaces everything they span: each has to be told to the layout and to what colors the text.
local MOST = 200
-- How much of a text decides what it is indented with.
local BEGINNING = 65536

-- Lines from the start of the first to the end of the last, with its break.
--: Block = { from = Number, to = Number }
--: Marks = { line = Optional(String), around = Optional(List(String)) }
-- What a language has for blocks besides brackets. opens: what a line ends with if the next ones are inside. heads: words that open a block in a line that has nothing from `closes` after them. closes: the
-- words that a line begins with if it's outside again. A word is told from others by its edges, so ":" can also be one
--: Blocks = { opens = List(String), heads = List(String), closes = List(String) }
-- unit: one level of indentation. line: the marker for line comments
--: CodeLines = { unit = String, line = Optional(String), blocks = Optional(Blocks) }

local function start_of(content, at)
	--: is(content, pieces.Pieces); is(at, Number)
	return pieces.line_start(content, (pieces.before(content, at, pieces.lines)[1] or 0) + 1)
end
--: is_function(start_of, { pieces.Pieces, Number }, { Number })

local function end_of(content, at)
	--: is(content, pieces.Pieces); is(at, Number)
	return pieces.line_start(content, (pieces.before(content, at, pieces.lines)[1] or 0) + 2)
end
--: is_function(end_of, { pieces.Pieces, Number }, { Number })

local function blocks_of(on)
	--: is(on, edits.Text)
	local out, content = {}, on.content --: is(out, List(Block))
	for _, one in ipairs(on:in_order()) do
		local from, to = min(one.anchor, one.caret), max(one.anchor, one.caret)
		local first = start_of(content, from)
		local last = to > from and start_of(content, to) == to and to or end_of(content, to)
		local before = out[#out]
		if before and first <= before.to and last > first then before.to = max(before.to, last)
		else out[#out + 1] = { from = first, to = last } end
	end
	return out
end
--: is_function(blocks_of, { edits.Text }, { List(Block) })

local function break_at_end(text) return text:match("\r?\n$") or text:match("\r$") or "" end
--: is_function(break_at_end, { String }, { String })

-- Where a place is after these edits. follows: whether one at an insertion goes behind it.
local function moved(at, parts, follows)
	--: is(at, Number); is(parts, List(edits.Part)); is(follows, Boolean)
	local by = 0
	for _, one in ipairs(parts) do
		local finish = one.pos + #one.removed
		if one.pos > at or one.pos == at and (not follows or #one.removed > 0) then break end
		if finish > at then return one.pos + by + min(at - one.pos, #one.inserted) end
		by = by + #one.inserted - #one.removed
	end
	return at + by
end
--: is_function(moved, { Number, List(edits.Part), Boolean }, { Number })

-- One edit instead of many, with the same result.
local function packed(content, parts)
	--: is(content, pieces.Pieces); is(parts, List(edits.Part))
	local first, last = parts[1], parts[#parts]
	if #parts <= MOST or not first or not last then return parts end
	local from, to, at, out = first.pos, last.pos + #last.removed, first.pos, {} --: is(out, List(String))
	for _, one in ipairs(parts) do
		out[#out + 1], out[#out + 2] = pieces.between(content, at, one.pos), one.inserted
		at = one.pos + #one.removed
	end
	return { { pos = from, removed = pieces.between(content, from, to), inserted = table.concat(out) } }
end
--: is_function(packed, { pieces.Pieces, List(edits.Part) }, { List(edits.Part) })

-- Does these edits; each selection goes along with its text, or to place(at, follows).
local function apply(on, parts, kind, place)
	--: is(on, edits.Text); is(parts, List(edits.Part)); is(kind, String); is(place, Optional(Function({ Number, Boolean }, { Number })))
	if #parts == 0 or not on.can_change then return false end
	local after = {} --: is(after, List(edits.Selection))
	for i, one in ipairs(on.selected) do
		local is_caret = one.anchor == one.caret
		local function put(at, is_start)
			--: is(at, Number); is(is_start, Boolean)
			local follows = is_caret or not is_start
			if place then return place(at, follows) end
			return moved(at, parts, follows)
		end
		after[i] = { anchor = put(one.anchor, one.anchor <= one.caret), caret = put(one.caret, one.caret < one.anchor) }
	end
	on:change(packed(on.content, parts), kind, after)
	return true
end
--: is_function(apply, { edits.Text, List(edits.Part), String, Optional(Function({ Number, Boolean }, { Number })) }, { Boolean })

-- Each line in the blocks, without its break: told(from, text).
local function each_line(on, told)
	--: is(on, edits.Text); is(told, Function({ Number, String }, {}))
	for _, block in ipairs(blocks_of(on)) do
		local at, text = block.from, on:between(block.from, block.to)
		local from = 1
		while from <= #text or from == 1 do
			local stop, last = text:find("\r?\n", from)
			if not stop or not last then stop, last = #text + 1, #text end
			told(at + from - 1, text:sub(from, stop - 1))
			from = last + 1
			if from == 1 then break end
		end
	end
end

function M.move(on, dir)
	--: is(on, edits.Text); is(dir, Number)
	local content, blocks, parts, by = on.content, blocks_of(on), {}, {} --: is(parts, List(edits.Part)); is(by, List(Number))
	local length = on:length()
	for i, block in ipairs(blocks) do
		local text = on:between(block.from, block.to)
		if dir < 0 then
			if block.from == 0 then return false end
			local from = start_of(content, block.from - 1)
			local line = on:between(from, block.from)
			local own = break_at_end(line)
			-- The last line of a text has no break; it gets that of the other.
			local inserted = break_at_end(text) == "" and own .. line:sub(1, -#own - 1) or line
			parts[#parts + 1] = { pos = from, removed = line, inserted = "" }
			parts[#parts + 1] = { pos = block.to, removed = "", inserted = inserted }
			by[i] = -#line
		else
			local to = block.to < length and end_of(content, block.to) or block.to
			local own = break_at_end(text)
			if block.to >= length and own == "" then return false end
			local line = on:between(block.to, to)
			local is_last = break_at_end(line) == ""
			-- An empty line at the end isn't one to go past.
			if is_last and line == "" then return false end
			local inserted = is_last and line .. own or line
			parts[#parts + 1] = { pos = block.from, removed = "", inserted = inserted }
			parts[#parts + 1] = is_last and { pos = block.to - #own, removed = own .. line, inserted = "" } or { pos = block.to, removed = line, inserted = "" }
			by[i] = #inserted
		end
	end
	return apply(on, parts, "lines", function(at)
		for i, block in ipairs(blocks) do
			if at >= block.from and (at < block.to or at == block.to and (i == #blocks or on:between(at - 1, at) ~= "\n")) then return at + (by[i] or 0) end
		end
		-- A selection up to the start of the next line.
		for i, block in ipairs(blocks) do if at == block.to then return at + (by[i] or 0) end end
		return at
	end)
end
--: is_function(M.move, { edits.Text, Number }, { Boolean })

function M.duplicate(on)
	--: is(on, edits.Text)
	local parts, blocks = {}, blocks_of(on) --: is(parts, List(edits.Part))
	for i, block in ipairs(blocks) do
		local text = on:between(block.from, block.to)
		local own = break_at_end(text)
		if own == "" then
			local other = break_at_end(on:between(max(0, block.from - 2), block.from))
			parts[i] = { pos = block.to, removed = "", inserted = (other ~= "" and other or "\n") .. text }
		else parts[i] = { pos = block.to, removed = "", inserted = text } end
	end
	return apply(on, parts, "lines", function(at)
		local by = 0
		for i, block in ipairs(blocks) do
			local one = parts[i]
			local size = one and #one.inserted or 0
			if at <= block.to then return at + by + size end
			by = by + size
		end
		return at + by
	end)
end
--: is_function(M.duplicate, { edits.Text }, { Boolean })

function M.remove(on)
	--: is(on, edits.Text)
	local parts = {} --: is(parts, List(edits.Part))
	for _, block in ipairs(blocks_of(on)) do
		local from, text = block.from, on:between(block.from, block.to)
		-- With the last line goes the break before it.
		if break_at_end(text) == "" and from > 0 then
			local own = break_at_end(on:between(max(0, from - 2), from))
			local last = parts[#parts]
			if not last or last.pos + #last.removed < from then from, text = from - #own, own .. text end
		end
		if text ~= "" then parts[#parts + 1] = { pos = from, removed = text, inserted = "" } end
	end
	return apply(on, parts, "lines", nil)
end
--: is_function(M.remove, { edits.Text }, { Boolean })

function M.indent(on, unit)
	--: is(on, edits.Text); is(unit, String)
	local parts = {} --: is(parts, List(edits.Part))
	each_line(on, function(from, text)
		if text:find("%S") then parts[#parts + 1] = { pos = from, removed = "", inserted = unit } end
	end)
	return apply(on, parts, "lines", nil)
end
--: is_function(M.indent, { edits.Text, String }, { Boolean })

function M.outdent(on, width)
	--: is(on, edits.Text); is(width, Number)
	local parts = {} --: is(parts, List(edits.Part))
	each_line(on, function(from, text)
		local spaces = text:match("^ *") or ""
		local removed = text:sub(1, 1) == "\t" and "\t" or spaces:sub(1, width)
		if #spaces > 0 and #spaces < width and text:sub(#spaces + 1, #spaces + 1) == "\t" then removed = spaces .. "\t" end
		if removed ~= "" then parts[#parts + 1] = { pos = from, removed = removed, inserted = "" } end
	end)
	return apply(on, parts, "lines", nil)
end
--: is_function(M.outdent, { edits.Text, Number }, { Boolean })

function M.join(on)
	--: is(on, edits.Text)
	local parts, length = {}, on:length() --: is(parts, List(edits.Part))
	for _, one in ipairs(on:in_order()) do
		local from, to = min(one.anchor, one.caret), max(one.anchor, one.caret)
		local at = end_of(on.content, from)
		repeat
			local last = parts[#parts]
			local text = on:between(max(0, at - 2), at)
			local own = break_at_end(text)
			if own ~= "" and not (last and last.pos >= at - #own) then
				local after = on:between(at, min(length, at + 1000)):match("^[ \t]*") or ""
				local before = on:between(at - #own - 1, at - #own)
				local next_one = on:between(at + #after, at + #after + 1)
				local is_spaced = before:find("%S") and next_one:find("%S")
				parts[#parts + 1] = { pos = at - #own, removed = own .. after, inserted = is_spaced and " " or "" }
			end
			local next_at = end_of(on.content, at)
			local is_over = next_at <= at or next_at >= to
			at = next_at
		until is_over
	end
	return apply(on, parts, "lines", nil)
end
--: is_function(M.join, { edits.Text }, { Boolean })

function M.comment(on, marks)
	--: is(on, edits.Text); is(marks, Marks)
	local lines, are_all, least = {}, true, math.huge
	--: Line = { from = Number, text = String }
	--: is(lines, List(Line))
	local around = marks.around
	local open, close = marks.line or around and around[1] or "", not marks.line and around and around[2] or ""
	if open == "" then return false end
	each_line(on, function(from, text)
		local spaces, rest = text:match("^([ \t]*)(.-)[ \t]*$")
		if not spaces or not rest or rest == "" then return end
		lines[#lines + 1], least = { from = from, text = text }, min(least, #spaces)
		are_all = are_all and rest:sub(1, #open) == open and (close == "" or #rest >= #open + #close and rest:sub(-#close) == close)
	end)
	local parts = {} --: is(parts, List(edits.Part))
	for _, line in ipairs(lines) do
		local spaces, rest = line.text:match("^([ \t]*)(.-)[ \t]*$")
		if spaces and rest then
			if are_all then
				local from = line.from + #spaces
				local has_space = rest:sub(#open + 1, #open + 1) == " "
				parts[#parts + 1] = { pos = from, removed = open .. (has_space and " " or ""), inserted = "" }
				if close ~= "" then
					local inner = rest:sub(#open + (has_space and 2 or 1), -#close - 1)
					local with = (inner:sub(-1) == " " and " " or "") .. close
					parts[#parts + 1] = { pos = from + #rest - #with, removed = with, inserted = "" }
				end
			else
				-- All at the same column, so that the lines keep their indentation when it is taken away.
				local column = close == "" and least or #spaces
				parts[#parts + 1] = { pos = line.from + column, removed = "", inserted = open .. " " }
				if close ~= "" then parts[#parts + 1] = { pos = line.from + #spaces + #rest, removed = "", inserted = " " .. close } end
			end
		end
	end
	return apply(on, parts, "lines", function(at, follows)
		-- A caret at the end of a line stays within the comment.
		for _, one in ipairs(parts) do
			if close ~= "" and one.pos == at and one.inserted == " " .. close then return moved(at, parts, follows) - (follows and #one.inserted or 0) end
		end
		return moved(at, parts, follows)
	end)
end
--: is_function(M.comment, { edits.Text, Marks }, { Boolean })

-- How much of a line decides about the indentation of the next one.
local LINE = 4096

-- The last place in a line where one of these words is, or nil. at_start, at_end: only there.
local function word_in(line, words, at_start, at_end)
	--: is(line, String); is(words, List(String)); is(at_start, Boolean); is(at_end, Boolean)
	local last = nil --: is(last, Optional(Number))
	for _, word in ipairs(words) do
		local at = 1
		while true do
			local from, to = line:find(word, at, true)
			if not from or not to then break end
			at = from + 1
			local before, after = line:sub(from - 1, from - 1), line:sub(to + 1, to + 1)
			if from > 1 and word:find("^[%w_]") and before:find("[%w_.:]") or word:find("[%w_]$") and after:find("[%w_]") then continue end
			if at_start and from > 1 or at_end and to < #line then continue end
			last = max(last or 0, from)
		end
	end
	return last
end
--: is_function(word_in, { String, List(String), Boolean, Boolean }, { Optional(Number) })

local function opens_block(line, code)
	--: is(line, String); is(code, CodeLines)
	local own, blocks, comment = line:match("^%s*(.-)%s*$") or "", code.blocks, code.line
	if comment and own:sub(1, #comment) == comment then return false end
	if own:find("[%[%({]$") then return true end
	if not blocks then return false end
	if word_in(own, blocks.opens, false, true) then return true end
	local head = word_in(own, blocks.heads, false, false)
	return head ~= nil and not word_in(own:sub(head + 1), blocks.closes, false, false)
end
--: is_function(opens_block, { String, CodeLines }, { Boolean })

local function indentation_of(line)
	--: is(line, String)
	return line:match("^[ \t]*") or ""
end
--: is_function(indentation_of, { String }, { String })

-- The indentation of a line that closes a block: a level less than what is inside. nil if it has that already, or if it isn't known what is inside.
local function closed_at(on, start, line, code)
	--: is(on, edits.Text); is(start, Number); is(line, String); is(code, CodeLines)
	local own, at = indentation_of(line), start
	if own == "" then return nil end
	-- The one before that isn't empty.
	for _ = 1, 100 do
		if at == 0 then return nil end
		local finish = at
		at = start_of(on.content, at - 1)
		local before = on:between(at, min(finish, at + LINE)):gsub("[\r\n]+$", "")
		if before:find("%S") then
			local inside = indentation_of(before) .. (opens_block(before, code) and code.unit or "")
			if own ~= inside or own:sub(-#code.unit) ~= code.unit then return nil end
			return own:sub(1, -#code.unit - 1)
		end
	end
	return nil
end
--: is_function(closed_at, { edits.Text, Number, String, CodeLines }, { Optional(String) })

function M.break_line(on, code)
	--: is(on, edits.Text); is(code, Optional(CodeLines))
	if not on.can_change then return false end
	local put, all = {}, on:in_order() --: is(put, List(String))
	for i, one in ipairs(all) do
		local from = min(one.anchor, one.caret)
		local start = start_of(on.content, from)
		local line = on:between(max(start, from - LINE), from)
		local space = indentation_of(on:between(start, min(from, start + 1000)))
		local blocks = code and code.blocks
		if code and blocks and #all == 1 and from - start <= LINE and word_in(line:match("^%s*(.*)$") or "", blocks.closes, true, false) then
			local now = closed_at(on, start, line, code)
			if now then
				local to = max(one.anchor, one.caret)
				local new = now .. line:sub(#space + 1) .. "\n" .. now .. (opens_block(line, code) and code.unit or "")
				on:change({ { pos = start, removed = on:between(start, to), inserted = new } }, "type", { { anchor = start + #new, caret = start + #new } })
				return true
			end
		end
		put[i] = "\n" .. space .. (code and opens_block(line, code) and code.unit or "")
	end
	on:put(put, "type")
	return true
end
--: is_function(M.break_line, { edits.Text, Optional(CodeLines) }, { Boolean })

function M.type_closing(on, code)
	--: is(on, edits.Text); is(code, CodeLines)
	local at, one = on.caret, on.selected[1]
	if #on.selected > 1 or not one or one.anchor ~= one.caret then return false end
	local start = start_of(on.content, at)
	local line = on:between(start, min(at, start + LINE))
	if not line:find("^[ \t]+[%]%)}]$") then return false end
	local now = closed_at(on, start, line, code)
	if not now then return false end
	local new = now .. line:sub(-1)
	on:change({ { pos = start, removed = line, inserted = new } }, "type", { { anchor = start + #new, caret = start + #new } })
	return true
end
--: is_function(M.type_closing, { edits.Text, CodeLines }, { Boolean })

function M.insert_tab(on, unit)
	--: is(on, edits.Text); is(unit, String)
	if not on.can_change then return false end
	local put = {} --: is(put, List(String))
	for i, one in ipairs(on:in_order()) do
		local from = min(one.anchor, one.caret)
		local start = max(start_of(on.content, from), from - 4096)
		-- Continuation bytes of UTF-8 aren't columns.
		local _, columns = on:between(start, from):gsub("[^\128-\191]", "")
		put[i] = unit == "\t" and unit or (" "):rep(#unit - columns % #unit)
	end
	on:put(put, "type")
	return true
end
--: is_function(M.insert_tab, { edits.Text, String }, { Boolean })

function M.indentation(content)
	--: is(content, pieces.Pieces)
	local text = "\n" .. pieces.between(content, 0, BEGINNING)
	local counts, tabs, last = {}, 0, 0 --: is(counts, Map(Number, Number))
	for space in text:gmatch("\n([ \t]*)[^ \t\r\n]") do
		if space:sub(1, 1) == "\t" then tabs, last = tabs + 1, 0
		else
			-- By how much a line is further in than the one before.
			local by = #space - last
			if by > 1 and by <= 8 then counts[by] = (counts[by] or 0) + 1 end
			last = #space
		end
	end
	local best, most = nil, 0 --: is(best, Optional(Number))
	for by = 2, 8 do
		local count = counts[by] or 0
		if count > most then best, most = by, count end
	end
	if tabs > 0 and tabs >= most then return "\t" end
	return best and (" "):rep(best) or nil
end
--: is_function(M.indentation, { pieces.Pieces }, { Optional(String) })

return M
