-- Where the brackets of a JSON text close and its commas are, without reading what is between: the text is a tree of pieces (text.pieces), and what each of them does to the depth is kept, so an edit costs what it touches.
--
-- Places are in bytes from 0. `from` is right behind an opening bracket.
--   brackets.close(content, from, has_lines) -> Close: where the bracket closes, or nil, and what is in it
--   brackets.comma(content, from, n, has_lines) -> where its nth comma is, or nil
--   brackets.commas(content, from, to, has_lines) -> how many of its commas are before `to`
-- has_lines: `from` is the beginning of a text with a value on each line, and what counts as commas are the ends of these lines. Then nothing has to close.
-- Texts end with their line, and the kind of a bracket doesn't count, as data.json reads them.
local pieces = require("text.pieces")

local M = {}

--: local Pieces = pieces.Pieces
-- count: how many are in it, as the commas say. is_plain: only values with one comma between any two: no comments, names, or anything missing.
--: Close = { at = Optional(Number), count = Number, is_plain = Boolean }
-- What a piece does if it's begun in a certain state: how the depth is after it, the lowest in it, and how many commas and irregularities are at the lowest. Then the state after it.
--: Sum = { by = Number, lowest = Number, commas = Number, odd = Number, state = Number }

-- What one is in: BETWEEN all, in a WORD (a number, true, …), a TEXT, a text after a backslash, after a slash that may begin a comment, in a comment to the end of the LINE, in a BLOCK comment, or that after a star.
local BETWEEN, WORD, TEXT, ESCAPE, SLASH, LINE, BLOCK, STAR = 0, 1, 2, 3, 4, 5, 6, 7
-- What came last at this depth; a state is one of the above and 8 times this, and 24 more where values have lines.
local NONE, COMMA, VALUE, LINES = 0, 1, 2, 24
local byte, floor, huge, max, min = string.byte, math.floor, math.huge, math.max, math.min

-- From the byte i of a piece to j, up to where the depth falls below `least`, or to the comma with number `target` at the lowest depth. Where it stopped, or nil; depth, lowest, commas, odd, state.
local function scan(text, i, j, state, depth, lowest, commas, odd, least, target)
	--: is(text, String); is(i, Number); is(j, Number); is(state, Number); is(depth, Number); is(lowest, Number); is(commas, Number); is(odd, Number); is(least, Number); is(target, Number)
	local lines = state >= LINES and LINES or 0
	local lex = state % 8
	local last = (state - lines - lex) / 8
	while i <= j do
		local c = byte(text, i) or 0
		if lex == TEXT then
			if c == 10 then
				lex = BETWEEN
				if depth == lowest then odd = odd + 1 end
			elseif c == 34 then lex = BETWEEN elseif c == 92 then lex = ESCAPE end
		elseif lex == ESCAPE then
			lex = c == 10 and BETWEEN or TEXT
			if c == 10 and depth == lowest then odd = odd + 1 end
		elseif lex == LINE then if c == 10 then lex = BETWEEN end
		elseif lex == BLOCK then if c == 42 then lex = STAR end
		elseif lex == STAR then if c == 47 then lex = BETWEEN elseif c ~= 42 then lex = BLOCK end
		elseif lex == SLASH and (c == 47 or c == 42) then lex = c == 47 and LINE or BLOCK
		else
			-- A slash that began nothing is a part of a word.
			if lex == SLASH then lex, last = WORD, VALUE end
			if c == 32 or c == 10 or c == 13 or c == 9 then
				lex = BETWEEN
				if c == 10 and lines > 0 and last == VALUE and depth == lowest then
					commas, last = commas + 1, NONE
					if commas == target then return i, depth, lowest, commas, odd, lines + 8 * last end
				end
			elseif c == 44 then
				if depth == lowest then
					if last ~= VALUE or lines > 0 then odd = odd + 1 end
					if lines == 0 then commas = commas + 1 end
				end
				lex, last = BETWEEN, COMMA
				if depth == lowest and lines == 0 and commas == target then return i, depth, lowest, commas, odd, lex + 8 * last end
			elseif c == 125 or c == 93 then
				if depth == lowest and last == COMMA then odd = odd + 1 end
				if depth - 1 < least then return i, depth, lowest, commas, odd, lines + 8 * last end
				depth = depth - 1
				if depth < lowest then lowest, commas, odd = depth, 0, 0 end
				lex, last = BETWEEN, VALUE
			elseif c == 58 or c == 47 then
				if depth == lowest then odd = odd + 1 end
				if c == 47 then lex = SLASH else lex, last = BETWEEN, VALUE end
			elseif lex ~= WORD then
				if depth == lowest and last == VALUE then odd = odd + 1 end
				last = VALUE
				if c == 34 then lex = TEXT
				elseif c == 123 or c == 91 then depth, lex, last = depth + 1, BETWEEN, NONE
				else lex = WORD end
			elseif c == 34 or c == 123 or c == 91 then
				-- Right behind a word.
				if depth == lowest then odd = odd + 1 end
				if c == 34 then lex = TEXT else depth, lex, last = depth + 1, BETWEEN, NONE end
			end
		end
		i = i + 1
	end
	return nil, depth, lowest, commas, odd, lines + lex + 8 * last
end
--: is_function(scan, { String, Number, Number, Number, Number, Number, Number, Number, Number, Number }, { Optional(Number), Number, Number, Number, Number, Number })

local known = {} --: is(known, List(Map(Pieces, Sum)))
for i = 1, 2 * LINES do known[i] = weak_map() end

local function sum_of(all, state)
	--: is(all, Pieces); is(state, Number)
	local own = known[state + 1]
	local found = own and own[all]
	if found then return found end
	local left, right = pieces.halves(all)
	local sum = nil --: is(sum, Optional(Sum))
	if left and right then
		local a = sum_of(left, state)
		local b = sum_of(right, a.state)
		local lowest = a.by + b.lowest
		sum = { by = a.by + b.by, lowest = min(a.lowest, lowest), commas = (a.lowest <= lowest and a.commas or 0) + (lowest <= a.lowest and b.commas or 0), odd = (a.lowest <= lowest and a.odd or 0) + (lowest <= a.lowest and b.odd or 0), state = b.state }
	else
		local text, first, last = pieces.bytes_of(all)
		local _, depth, lowest, commas, odd, after = scan(text, first, last, state, 0, 0, 0, 0, -huge, -1)
		sum = { by = depth, lowest = lowest, commas = commas, odd = odd, state = after }
	end
	if own then own[all] = sum end
	return sum
end
--: is_function(sum_of, { Pieces, Number }, { Sum })

--: Walk = { from = Number, to = Number, target = Number, depth = Number, commas = Number, odd = Number, state = Number, at = Optional(Number) }
local function go(all, start, walk)
	--: is(all, Pieces); is(start, Number); is(walk, Walk)
	if start + all.bytes <= walk.from or start >= walk.to then return end
	if start >= walk.from and start + all.bytes <= walk.to then
		local sum = sum_of(all, walk.state)
		local lowest = walk.depth + sum.lowest
		if lowest > 0 or lowest == 0 and (walk.target < 0 or walk.commas + sum.commas < walk.target) then
			if lowest == 0 then walk.commas, walk.odd = walk.commas + sum.commas, walk.odd + sum.odd end
			walk.depth, walk.state = walk.depth + sum.by, sum.state
			return
		end
	end
	local left, right = pieces.halves(all)
	if left and right then
		go(left, start, walk)
		if not walk.at then go(right, start + left.bytes, walk) end
		return
	end
	local text, first, last = pieces.bytes_of(all)
	local at, depth, _, commas, odd, state = scan(text, first + max(0, walk.from - start), min(last, first - 1 + walk.to - start), walk.state, walk.depth, 0, walk.commas, walk.odd, 0, walk.target)
	walk.depth, walk.commas, walk.odd, walk.state = depth, commas, odd, state
	if at then walk.at = start + at - first end
end
--: is_function(go, { Pieces, Number, Walk }, {})

local function walked(content, from, to, target, has_lines)
	--: is(content, Pieces); is(from, Number); is(to, Number); is(target, Number); is(has_lines, Boolean)
	local walk = { from = from, to = to, target = target, depth = 0, commas = 0, odd = 0, state = has_lines and LINES or 0, at = nil } --: is(walk, Walk)
	go(content, 0, walk)
	return walk
end
--: is_function(walked, { Pieces, Number, Number, Number, Boolean }, { Walk })

function M.close(content, from, has_lines)
	--: is(content, Pieces); is(from, Number); is(has_lines, Boolean)
	local walk = walked(content, from, huge, -1, has_lines)
	local last = floor(walk.state % LINES / 8)
	if has_lines then return { at = walk.at, count = walk.commas + (last == VALUE and 1 or 0), is_plain = not walk.at and walk.depth == 0 and walk.odd == 0 } end
	return { at = walk.at, count = walk.commas + ((last == VALUE or not walk.at) and 1 or 0), is_plain = walk.at ~= nil and walk.odd == 0 and last == VALUE }
end
--: is_function(M.close, { Pieces, Number, Boolean }, { Close })

function M.comma(content, from, n, has_lines)
	--: is(content, Pieces); is(from, Number); is(n, Number); is(has_lines, Boolean)
	local walk = walked(content, from, huge, n, has_lines)
	return walk.commas == n and walk.at or nil
end
--: is_function(M.comma, { Pieces, Number, Number, Boolean }, { Optional(Number) })

function M.commas(content, from, to, has_lines)
	--: is(content, Pieces); is(from, Number); is(to, Number); is(has_lines, Boolean)
	return walked(content, from, to, -1, has_lines).commas
end
--: is_function(M.commas, { Pieces, Number, Number, Boolean }, { Number })

return M
