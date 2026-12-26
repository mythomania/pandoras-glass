-- Text as a persistent balanced tree of strings of about 1 KB. A tree is never modified: an edit gives another one that shares all but the
-- pieces around the edit, so keeping an older state costs nothing. Positions are byte offsets, from 0.
--
--   pieces.of(text) -> Pieces. pieces.length(all); pieces.whole(all) -> string, without a copy if it is one piece
--   pieces.between(all, from, to) -> string: the bytes from `from` to before `to`, clamped to the text
--   pieces.replaced(all, from, to, text) -> Pieces. O(log n) for a small edit
--   pieces.search(all, text, from) -> the first byte at or after `from` where this text is, or nil
--   pieces.is_equal(all, other): compares only what they don't share
--
-- Measures: something calculated of the text that can be joined, such as the number of line ends. Each piece and branch is measured once, when
-- first asked for, so after an edit only the new ones are.
--
--   pieces.measure(of, join) -> Measure. of(piece) -> list of numbers; join(before, after) -> that of both. `of` of no text has to change nothing
--     when joined. No piece begins with a UTF-8 continuation byte, or with the LF of a CR LF, unless a run of more than 3 of the former is there
--   pieces.measured(all, measure) -> that of the whole text
--   pieces.before(all, at, measure) -> that of the bytes before `at`, where the piece at the end is cut at any byte
--   pieces.find(all, measure, is_past) -> piece, start, before: the first piece for which is_past(measure of everything up to its end), where it
--     starts, and the measure of what is before it. is_past has to stay true once it is. If it never is, the last piece
--
--   pieces.lines: the measure of line ends as LF, CR and CR LF, in [1], and UTF-16 code units, in [2]
--   pieces.line_start(all, line) -> the byte where a line starts, counted from 1; the length of the text beyond the last line
local M = {}

local floor, max, min = math.floor, math.max, math.min

local PIECE, SMALL = 1024, 512

-- left and right, or a piece
--: Pieces = { bytes = Number, height = Number, piece = String, left = Optional(Pieces), right = Optional(Pieces) }
--: Measured = List(Number)
--: Measure = { of = Function({ String }, { Measured }), join = Function({ Measured, Measured }, { Measured }), known = Map(Pieces, Measured) }

local function leaf(text)
	--: is(text, String)
	return { bytes = #text, height = 0, piece = text, left = nil, right = nil }
end
--: is_function(leaf, { String }, { Pieces })

local function branch(left, right)
	--: is(left, Pieces); is(right, Pieces)
	return { bytes = left.bytes + right.bytes, height = max(left.height, right.height) + 1, piece = "", left = left, right = right }
end
--: is_function(branch, { Pieces, Pieces }, { Pieces })

-- A branch of two whose heights differ by 2 at most, balanced as in an AVL tree.
local function balanced(left, right)
	--: is(left, Pieces); is(right, Pieces)
	local a, b, c, d = left.left, left.right, right.left, right.right
	if left.height > right.height + 1 and a and b then
		local inner, outer = b.left, b.right
		if b.height > a.height and inner and outer then return branch(branch(a, inner), branch(outer, right)) end
		return branch(a, branch(b, right))
	elseif right.height > left.height + 1 and c and d then
		local inner, outer = c.left, c.right
		if c.height > d.height and inner and outer then return branch(branch(left, inner), branch(outer, d)) end
		return branch(branch(left, c), d)
	end
	return branch(left, right)
end
--: is_function(balanced, { Pieces, Pieces }, { Pieces })

local function joined(left, right)
	--: is(left, Optional(Pieces)); is(right, Optional(Pieces))
	if not left or left.bytes == 0 then return right or left or leaf("") end
	if not right or right.bytes == 0 then return left end
	local a, b, c, d = left.left, left.right, right.left, right.right
	if left.height > right.height + 1 and a and b then return balanced(a, joined(b, right)) end
	if right.height > left.height + 1 and c and d then return balanced(joined(left, c), d) end
	return branch(left, right)
end
--: is_function(joined, { Optional(Pieces), Optional(Pieces) }, { Pieces })

-- The last place at or before `at` where text can be cut: not within a code point or CR LF.
local function cut_at(text, at)
	--: is(text, String); is(at, Number)
	local from = at
	while from > at - 3 and from > 0 and text:find("^[\128-\191]", from + 1) do from = from - 1 end
	if text:find("^[\128-\191]", from + 1) then from = at end
	if text:sub(from, from + 1) == "\r\n" then from = from - 1 end
	return from
end
--: is_function(cut_at, { String, Number }, { Number })

function M.of(text)
	--: is(text, String)
	if #text <= PIECE then return leaf(text) end
	local leaves, at = {}, 0 --: is(leaves, List(Pieces))
	while at < #text do
		local rest = #text - at
		-- The last two share what is left, so that none is small.
		local to = rest <= PIECE and #text or cut_at(text, at + (rest < PIECE + SMALL and floor(rest / 2) or PIECE))
		if to <= at then to = min(#text, at + PIECE) end
		leaves[#leaves + 1] = leaf(text:sub(at + 1, to))
		at = to
	end
	local function made(first, last)
		--: is(first, Number); is(last, Number)
		local middle = floor((first + last) / 2)
		local one = leaves[first]
		if first >= last and one then return one end
		return branch(made(first, middle), made(middle + 1, last))
	end
	--: is_function(made, { Number, Number }, { Pieces })
	return made(1, #leaves)
end
--: is_function(M.of, { String }, { Pieces })

function M.length(all)
	--: is(all, Pieces)
	return all.bytes
end

local function collect(all, from, to, out)
	--: is(all, Pieces); is(from, Number); is(to, Number); is(out, List(String))
	local left, right = all.left, all.right
	if from >= to or from >= all.bytes or to <= 0 then return end
	if left and right then
		collect(left, from, to, out)
		collect(right, from - left.bytes, to - left.bytes, out)
	else out[#out + 1] = from <= 0 and to >= all.bytes and all.piece or all.piece:sub(max(0, from) + 1, to) end
end
--: is_function(collect, { Pieces, Number, Number, List(String) }, {})

function M.between(all, from, to)
	--: is(all, Pieces); is(from, Number); is(to, Number)
	local out = {} --: is(out, List(String))
	collect(all, from, to, out)
	local one = out[1]
	return #out == 1 and one or table.concat(out)
end
--: is_function(M.between, { Pieces, Number, Number }, { String })

function M.whole(all) return M.between(all, 0, all.bytes) end
--: is_function(M.whole, { Pieces }, { String })

-- The pieces that end before `at` and the rest: the piece with the byte before `at`, or the first, is the first of the rest.
local function split_before(all, at)
	--: is(all, Pieces); is(at, Number)
	local left, right = all.left, all.right
	if not left or not right then return nil, all end
	if at <= left.bytes then
		local before, rest = split_before(left, at)
		return before, joined(rest, right)
	end
	local before, rest = split_before(right, at - left.bytes)
	return joined(left, before), rest
end
--: is_function(split_before, { Pieces, Number }, { Optional(Pieces), Pieces })

-- The pieces up to the one with the byte at `at`, or to the last, and those after it.
local function split_after(all, at)
	--: is(all, Pieces); is(at, Number)
	local left, right = all.left, all.right
	if not left or not right then return all, nil end
	if at < left.bytes then
		local first, after = split_after(left, at)
		return first, joined(after, right)
	end
	local first, after = split_after(right, at - left.bytes)
	return joined(left, first), after
end
--: is_function(split_after, { Pieces, Number }, { Pieces, Optional(Pieces) })

function M.replaced(all, from, to, text)
	--: is(all, Pieces); is(from, Number); is(to, Number); is(text, String)
	-- The pieces on both sides are cut anew too, so that no cut comes to lie within a code point or CR LF, and none gets small.
	local before, rest = split_before(all, from)
	local start = before and before.bytes or 0
	local touched, after = split_after(rest, to - start)
	local new = M.of(M.between(touched, 0, from - start) .. text .. M.between(touched, to - start, touched.bytes))
	if new.bytes < SMALL and (before or after) then
		-- Joined with a neighbor, or many small edits would leave many small pieces.
		if after then
			local next_one, others = split_after(after, 0)
			new, after = M.of(M.whole(new) .. M.whole(next_one)), others
		elseif before then
			local others, last = split_before(before, before.bytes)
			new, before = M.of(M.whole(last) .. M.whole(new)), others
		end
	end
	return joined(joined(before, new), after)
end
--: is_function(M.replaced, { Pieces, Number, Number, String }, { Pieces })

function M.is_equal(all, other)
	--: is(all, Pieces); is(other, Pieces)
	if all == other then return true end
	if all.bytes ~= other.bytes then return false end
	-- What is left to compare of each, the next one last.
	local mine, theirs, my_at, their_at = { all }, { other }, 0, 0
	--: is(mine, List(Pieces)); is(theirs, List(Pieces))
	while true do
		local a, b = mine[#mine], theirs[#theirs]
		if not a or not b then return true end
		if a == b and my_at == 0 and their_at == 0 then
			table.remove(mine)
			table.remove(theirs)
		elseif a.left and a.right and (a.bytes >= b.bytes or not b.left) then
			table.remove(mine)
			mine[#mine + 1], mine[#mine + 2] = a.right, a.left
		elseif b.left and b.right then
			table.remove(theirs)
			theirs[#theirs + 1], theirs[#theirs + 2] = b.right, b.left
		else
			local count = min(a.bytes - my_at, b.bytes - their_at)
			if a.piece:sub(my_at + 1, my_at + count) ~= b.piece:sub(their_at + 1, their_at + count) then return false end
			my_at, their_at = my_at + count, their_at + count
			if my_at == a.bytes then
				table.remove(mine)
				my_at = 0
			end
			if their_at == b.bytes then
				table.remove(theirs)
				their_at = 0
			end
		end
	end
end
--: is_function(M.is_equal, { Pieces, Pieces }, { Boolean })

-- How much is joined at once.
local WINDOW = 65536

function M.search(all, text, from)
	--: is(all, Pieces); is(text, String); is(from, Number)
	if text == "" then return nil end
	local at = max(0, from)
	while at + #text <= all.bytes do
		local found = M.between(all, at, at + WINDOW + #text - 1):find(text, 1, true)
		if found then return at + found - 1 end
		at = at + WINDOW
	end
	return nil
end
--: is_function(M.search, { Pieces, String, Number }, { Optional(Number) })

-- Measures --------------------------------------------------------------------

function M.measure(of, join)
	--: is(of, Function({ String }, { Measured })); is(join, Function({ Measured, Measured }, { Measured }))
	local known = weak_map() --: is(known, Map(Pieces, Measured))
	return { of = of, join = join, known = known }
end
--: is_function(M.measure, { Function({ String }, { Measured }), Function({ Measured, Measured }, { Measured }) }, { Measure })

function M.measured(all, measure)
	--: is(all, Pieces); is(measure, Measure)
	local found, left, right = measure.known[all], all.left, all.right
	if found then return found end
	if left and right then found = measure.join(M.measured(left, measure), M.measured(right, measure)) else found = measure.of(all.piece) end
	measure.known[all] = found
	return found
end
--: is_function(M.measured, { Pieces, Measure }, { Measured })

function M.before(all, at, measure)
	--: is(all, Pieces); is(at, Number); is(measure, Measure)
	if at >= all.bytes then return M.measured(all, measure) end
	local left, right = all.left, all.right
	if not left or not right then return measure.of(all.piece:sub(1, max(0, at))) end
	if at < left.bytes then return M.before(left, at, measure) end
	if at == left.bytes then return M.measured(left, measure) end
	return measure.join(M.measured(left, measure), M.before(right, at - left.bytes, measure))
end
--: is_function(M.before, { Pieces, Number, Measure }, { Measured })

function M.find(all, measure, is_past)
	--: is(all, Pieces); is(measure, Measure); is(is_past, Function({ Measured }, { Boolean }))
	local one, start, before = all, 0, measure.of("")
	while true do
		local left, right = one.left, one.right
		if not left or not right then return one.piece, start, before end
		local with_left = measure.join(before, M.measured(left, measure))
		if is_past(with_left) then one = left else one, start, before = right, start + left.bytes, with_left end
	end
end
--: is_function(M.find, { Pieces, Measure, Function({ Measured }, { Boolean }) }, { String, Number, Measured })

local function count(text, pattern)
	--: is(text, String); is(pattern, String)
	local _, found = text:gsub(pattern, "")
	return found
end
--: is_function(count, { String, String }, { Number })

M.lines = M.measure(function(text)
	local ends = count(text, "\n")
	if text:find("\r", 1, true) then ends = ends + count(text, "\r") - count(text, "\r\n") end
	-- One for each code point, two for those of four bytes.
	local halves = text:find("[\128-\255]") and count(text, "[^\128-\191]") + count(text, "[\240-\247]") or #text
	return { ends, halves }
end, function(a, b) return { (a[1] or 0) + (b[1] or 0), (a[2] or 0) + (b[2] or 0) } end)

function M.line_start(all, line)
	--: is(all, Pieces); is(line, Number)
	if line <= 1 then return 0 end
	local piece, start, before = M.find(all, M.lines, function(sum) return (sum[1] or 0) >= line - 1 end)
	local missing, at = line - 1 - (before[1] or 0), 1
	while missing > 0 do
		local found = piece:find("[\r\n]", at)
		if not found then return all.bytes end
		at = found + (piece:sub(found, found + 1) == "\r\n" and 2 or 1)
		missing = missing - 1
	end
	return start + at - 1
end
--: is_function(M.line_start, { Pieces, Number }, { Number })

return M
