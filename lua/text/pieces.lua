-- Text as a persistent balanced tree. A tree is never modified: an edit gives another one that shares all but the pieces around the edit, so
-- keeping an older state costs nothing. Positions are byte offsets, from 0.
-- Its pieces are strings of about 1 KB, and ranges of long strings: a text of more than LONG bytes stays the one string that it came as, which
-- all states share, so it takes its size once, and its measures about 13 % of that.
--
--   pieces.of(text) -> Pieces. pieces.length(all); pieces.whole(all) -> string, without a copy if it is one piece
--   pieces.between(all, from, to) -> string: the bytes from `from` to before `to`, clamped to the text
--   pieces.replaced(all, from, to, text) -> Pieces. O(log n) for a small edit
--   pieces.joined(before, after) -> both. O(log n)
--   pieces.changed(all, other) -> from, to, other_to: `other` is the same as `all` but for the bytes from `from` to before `to`, which are those to before
--     `other_to` there. Between characters
--   pieces.search(all, text, from) -> the first byte at or after `from` where this text is, or nil
--   pieces.is_equal(all, other): compares only what they don't share
--   pieces.sharing(all, other) -> `all`, but it shares with `other` what is the same in both up to the first difference, and from the last one on
--
-- Measures: numbers calculated of the text, of which those of two texts add up to those of both, such as the number of line ends. Each piece and
-- branch is measured once, when first asked for, so after an edit only the new ones are. Of a long string, the sums up to each of its blocks are known.
--
--   pieces.measure(of) -> Measure. of(text, from, to) -> list of numbers, always as many, for the bytes from `from` to before `to`. It gets no string of its own for
--     each, as 100 MB would be 50,000 of them. None of its ranges begins with a UTF-8 continuation byte, or with the
--     LF of a CR LF, unless a run of more than 3 of the former is there
--   pieces.measured(all, measure) -> that of the whole text
--   pieces.before(all, at, measure) -> that of the bytes before `at`, where the piece at the end is cut at any byte
--   pieces.find(all, measure, is_past) -> piece, start, before: the first piece or block, of at most BLOCK bytes, for which is_past(measure of everything
--     up to its end), where it starts, and the measure of what is before it. is_past has to stay true once it is. If it never is, the last piece
--
-- For what isn't a sum, such as how brackets nest, others can go down the tree and keep, for each part, what they found out:
--
--   pieces.halves(all) -> left, right: what it consists of; nil if it has no parts, and then it has at most PART bytes. A long string has
--     parts too, mostly the same objects after an edit as before. They can begin within a code point
--   pieces.bytes_of(all) -> text, first, last: a string that has its bytes at these places, from 1; not a copy if it has no parts
--
-- How a tree is stored is only known here: others may read `bytes`, and get everything else from these functions.
--
--   pieces.lines: the measure of line ends as LF, CR and CR LF, in [1], and UTF-16 code units, in [2]
--   pieces.points: the measure of code points, in [1]. pieces.points_before(all, at) -> how many end at or before the byte `at`. pieces.point_start(all, index) -> the byte where the one
--     after so many others starts; the length of the text beyond the last one
--   pieces.line_start(all, line) -> the byte where a line starts, counted from 1; the length of the text beyond the last line
local M = {}

local floor, max, min = math.floor, math.max, math.min
local byte = string.byte

local PIECE, SMALL = 1024, 512
local LONG, BLOCK, PART = 65536, 2048, 8192

--: Measured = List(Number)
-- A long string. starts: where its blocks begin, and its length at the end; empty until somebody asks. sums: for each number of a measure, the sums of the blocks before each start
-- parts: those of M.halves, by where they begin and then where they end
--: Base = { text = String, starts = List(Number), sums = Map(Measure, List(List(Number))), parts = Map(Number, Map(Number, Pieces)) }
-- left and right; or a piece; or the bytes of a base from `from` on, and then halves once somebody asked for them
--: Pieces = { bytes = Number, height = Number, piece = String, base = Optional(Base), from = Number, left = Optional(Pieces), right = Optional(Pieces), halves = Optional(List(Pieces)) }
--: Measure = { of = Function({ String, Number, Number }, { Measured }), known = Map(Pieces, Measured) }

local function leaf(text)
	--: is(text, String)
	return { bytes = #text, height = 0, piece = text, from = 0, base = nil, left = nil, right = nil, halves = nil }
end
--: is_function(leaf, { String }, { Pieces })
local function range_of(base, from, to)
	--: is(base, Base); is(from, Number); is(to, Number)
	return { bytes = to - from, height = 0, piece = "", from = from, base = base, left = nil, right = nil, halves = nil }
end
--: is_function(range_of, { Base, Number, Number }, { Pieces })

-- The bytes of a leaf from `from` to before `to`, which are in it.
local function in_leaf(one, from, to)
	--: is(one, Pieces); is(from, Number); is(to, Number)
	local base = one.base
	if base then
		if to - from == #base.text then return base.text end
		return base.text:sub(one.from + from + 1, one.from + to)
	end
	if from <= 0 and to >= one.bytes then return one.piece end
	return one.piece:sub(from + 1, to)
end
--: is_function(in_leaf, { Pieces, Number, Number }, { String })

local function branch(left, right)
	--: is(left, Pieces); is(right, Pieces)
	return { bytes = left.bytes + right.bytes, height = max(left.height, right.height) + 1, piece = "", from = 0, base = nil, left = left, right = right, halves = nil }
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
	if #text > LONG then
		local base = { text = text, starts = {}, sums = {}, parts = {} } --: is(base, Base)
		return range_of(base, 0, #text)
	end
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
	else out[#out + 1] = in_leaf(all, max(0, from), min(to, all.bytes)) end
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

-- The two parts of a range of a long string, or nil if it's short.
local function cut_range(one, at)
	--: is(one, Pieces); is(at, Number)
	local base = one.base
	if not base or at <= 0 or at >= one.bytes then return nil, nil end
	local cut = cut_at(base.text, one.from + at)
	if cut <= one.from then return nil, nil end
	return range_of(base, one.from, cut), range_of(base, cut, one.from + one.bytes)
end
--: is_function(cut_range, { Pieces, Number }, { Optional(Pieces), Optional(Pieces) })

-- The pieces that end before `at` and the rest: the piece with the byte before `at`, or the first, is the first of the rest. A long range is cut SMALL bytes before `at`.
local function split_before(all, at)
	--: is(all, Pieces); is(at, Number)
	local left, right = all.left, all.right
	if not left or not right then
		local before, rest = cut_range(all, at - SMALL)
		return before, rest or all
	end
	if at <= left.bytes then
		local before, rest = split_before(left, at)
		return before, joined(rest, right)
	end
	local before, rest = split_before(right, at - left.bytes)
	return joined(left, before), rest
end
--: is_function(split_before, { Pieces, Number }, { Optional(Pieces), Pieces })

-- The pieces up to the one with the byte at `at`, or to the last, and those after it. A long range is cut SMALL bytes after `at`.
local function split_after(all, at)
	--: is(all, Pieces); is(at, Number)
	local left, right = all.left, all.right
	if not left or not right then
		local first, after = cut_range(all, at + SMALL)
		return first or all, after
	end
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

function M.joined(before, after)
	--: is(before, Pieces); is(after, Pieces)
	if before.bytes == 0 then return after end
	if after.bytes == 0 then return before end
	-- No range may begin within a code point or CR LF, so what is cut there goes to the one before.
	local begins = M.between(after, 0, 3)
	local cut = begins:match("^[\128-\191]+") or begins:sub(1, 1) == "\n" and M.between(before, before.bytes - 1, before.bytes) == "\r" and "\n"
	if cut then
		before, after = M.replaced(before, before.bytes, before.bytes, cut), M.replaced(after, 0, #cut, "")
		if after.bytes == 0 then return before end
	end
	return joined(before, after)
end
--: is_function(M.joined, { Pieces, Pieces }, { Pieces })

-- How much is joined or compared at once. LuaJIT gives the memory of strings of more than 128 KB back to the system; many smaller ones leave holes.
local WINDOW = 262144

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
			local count, my_base, their_base = min(a.bytes - my_at, b.bytes - their_at), a.base, b.base
			-- The same bytes of the same string needn't be compared.
			if not my_base or not their_base or my_base.text ~= their_base.text or a.from + my_at ~= b.from + their_at then
				count = min(count, WINDOW)
				if in_leaf(a, my_at, my_at + count) ~= in_leaf(b, their_at, their_at + count) then return false end
			end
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

-- Parts ------------------------------------------------------------------------

-- From `from` to before `to`: kept if both are multiples of PART or the end of the string, as edits leave those as they are. The others are few.
local function part_of(base, from, to)
	--: is(base, Base); is(from, Number); is(to, Number)
	if from % PART > 0 or to % PART > 0 and to < #base.text then return range_of(base, from, to) end
	local here = base.parts[from] or {}
	local one = here[to] or range_of(base, from, to)
	base.parts[from], here[to] = here, one
	return one
end
--: is_function(part_of, { Base, Number, Number }, { Pieces })

function M.halves(all)
	--: is(all, Pieces)
	local left, right, base, known = all.left, all.right, all.base, all.halves
	if left and right then return left, right end
	if known then return known[1], known[2] end
	if not base or all.bytes <= PART then return nil, nil end
	-- At the multiple of the largest power of two in it, so that ranges of the same string have the same parts.
	local from, to, step = all.from, all.from + all.bytes, PART
	while floor((to - 1) / (2 * step)) * 2 * step > from do step = 2 * step end
	local cut = floor((to - 1) / step) * step
	local before, after = part_of(base, from, cut), part_of(base, cut, to)
	-- Not in a weak table: the parts lead back to the range by the base, so nothing of it would ever be freed.
	all.halves = { before, after }
	return before, after
end
--: is_function(M.halves, { Pieces }, { Optional(Pieces), Optional(Pieces) })

function M.bytes_of(all)
	--: is(all, Pieces)
	local base = all.base
	if base then return base.text, all.from + 1, all.from + all.bytes end
	if all.left then return M.whole(all), 1, all.bytes end
	return all.piece, 1, all.bytes
end
--: is_function(M.bytes_of, { Pieces }, { String, Number, Number })

-- Measures --------------------------------------------------------------------

local function is_middle(all, at)
	--: is(all, Pieces); is(at, Number)
	return at < all.bytes and M.between(all, at, at + 1):find("^[\128-\191]") ~= nil
end
--: is_function(is_middle, { Pieces, Number }, { Boolean })

function M.changed(all, other)
	--: is(all, Pieces); is(other, Pieces)
	if all == other then return all.bytes, all.bytes, all.bytes end
	local from, most = 0, min(all.bytes, other.bytes)
	while from < most do
		local a, b = M.between(all, from, min(most, from + WINDOW)), M.between(other, from, min(most, from + WINDOW))
		if a ~= b then
			local i = 1
			while byte(a, i) == byte(b, i) do i = i + 1 end
			from = from + i - 1
			break
		end
		from = from + #a
	end
	while from > 0 and (is_middle(all, from) or is_middle(other, from)) do from = from - 1 end
	local after, rest = 0, most - from
	while after < rest do
		local count = min(WINDOW, rest - after)
		local a, b = M.between(all, all.bytes - after - count, all.bytes - after), M.between(other, other.bytes - after - count, other.bytes - after)
		if a ~= b then
			local i = 0
			while byte(a, count - i) == byte(b, count - i) do i = i + 1 end
			after = after + i
			break
		end
		after = after + count
	end
	while after > 0 and (is_middle(all, all.bytes - after) or is_middle(other, other.bytes - after)) do after = after - 1 end
	return from, all.bytes - after, other.bytes - after
end
--: is_function(M.changed, { Pieces, Pieces }, { Number, Number, Number })

function M.sharing(all, other)
	--: is(all, Pieces); is(other, Pieces)
	local from, to, other_to = M.changed(all, other)
	if from == 0 and to == all.bytes then return all end
	if from == to and from == other_to then return other end
	return M.replaced(other, from, other_to, M.between(all, from, to))
end
--: is_function(M.sharing, { Pieces, Pieces }, { Pieces })

function M.measure(of)
	--: is(of, Function({ String, Number, Number }, { Measured }))
	local known = weak_map() --: is(known, Map(Pieces, Measured))
	return { of = of, known = known }
end
--: is_function(M.measure, { Function({ String, Number, Number }, { Measured }) }, { Measure })

local function added(a, b)
	--: is(a, Measured); is(b, Measured)
	local out = {} --: is(out, Measured)
	for i, one in ipairs(a) do out[i] = one + (b[i] or 0) end
	return out
end
--: is_function(added, { Measured, Measured }, { Measured })

local function starts_of(base)
	--: is(base, Base)
	local starts, text = base.starts, base.text
	if #starts > 0 then return starts end
	local at = 0
	while at < #text do
		starts[#starts + 1] = at
		local to = cut_at(text, min(#text, at + BLOCK))
		at = to > at and to or min(#text, at + BLOCK)
	end
	starts[#starts + 1] = #text
	return starts
end
--: is_function(starts_of, { Base }, { List(Number) })

local function sums_of(base, measure)
	--: is(base, Base); is(measure, Measure)
	local known = base.sums[measure]
	if known then return known end
	local starts, sums, last = starts_of(base), {}, measure.of("", 0, 0)
	--: is(sums, List(List(Number)))
	for k in ipairs(last) do sums[k] = { 0 } end
	for i = 1, #starts - 1 do
		last = added(last, measure.of(base.text, starts[i] or 0, starts[i + 1] or 0))
		for k, one in ipairs(last) do
			local of_one = sums[k]
			if of_one then of_one[i + 1] = one end
		end
	end
	base.sums[measure] = sums
	return sums
end
--: is_function(sums_of, { Base, Measure }, { List(List(Number)) })

-- The last block that begins at or before `at`.
local function block_at(starts, at)
	--: is(starts, List(Number)); is(at, Number)
	-- No block is longer than BLOCK, so it can't be an earlier one.
	local low, high = min(#starts, floor(at / BLOCK) + 1), #starts
	while low < high do
		local middle = floor((low + high + 1) / 2)
		if (starts[middle] or 0) <= at then low = middle else high = middle - 1 end
	end
	return low
end
--: is_function(block_at, { List(Number), Number }, { Number })

-- The measure of the bytes of a base from `from` to before `to`.
local function measured_between(base, from, to, measure)
	--: is(base, Base); is(from, Number); is(to, Number); is(measure, Measure)
	local starts, text, sums = starts_of(base), base.text, sums_of(base, measure)
	local first, last = block_at(starts, from), block_at(starts, to)
	if (starts[first] or 0) < from then first = first + 1 end
	if first > last then return measure.of(text, from, to) end
	local first_start, last_start = starts[first] or 0, starts[last] or 0
	local out = {} --: is(out, Measured)
	for k, of_one in ipairs(sums) do out[k] = (of_one[last] or 0) - (of_one[first] or 0) end
	if from < first_start then out = added(out, measure.of(text, from, first_start)) end
	if last_start < to then out = added(out, measure.of(text, last_start, to)) end
	return out
end
--: is_function(measured_between, { Base, Number, Number, Measure }, { Measured })

function M.measured(all, measure)
	--: is(all, Pieces); is(measure, Measure)
	local found, left, right, base = measure.known[all], all.left, all.right, all.base
	if found then return found end
	if left and right then found = added(M.measured(left, measure), M.measured(right, measure))
	elseif base then found = measured_between(base, all.from, all.from + all.bytes, measure)
	else found = measure.of(all.piece, 0, all.bytes) end
	measure.known[all] = found
	return found
end
--: is_function(M.measured, { Pieces, Measure }, { Measured })

function M.before(all, at, measure)
	--: is(all, Pieces); is(at, Number); is(measure, Measure)
	if at >= all.bytes then return M.measured(all, measure) end
	local left, right = all.left, all.right
	if not left or not right then
		local base = all.base
		if base then return measured_between(base, all.from, all.from + max(0, at), measure) end
		return measure.of(all.piece, 0, min(all.bytes, max(0, at)))
	end
	if at < left.bytes then return M.before(left, at, measure) end
	if at == left.bytes then return M.measured(left, measure) end
	return added(M.measured(left, measure), M.before(right, at - left.bytes, measure))
end
--: is_function(M.before, { Pieces, Number, Measure }, { Measured })

-- As M.find, in a range of a long string.
local function find_in_range(one, base, start, before, measure, is_past)
	--: is(one, Pieces); is(base, Base); is(start, Number); is(before, Measured); is(measure, Measure); is(is_past, Function({ Measured }, { Boolean }))
	local starts, from, to = starts_of(base), one.from, one.from + one.bytes
	local first, last = block_at(starts, from), block_at(starts, to)
	if (starts[last] or 0) == to and last > first then last = last - 1 end
	local function up_to(i)
		--: is(i, Number)
		return added(before, measured_between(base, from, min(to, starts[i + 1] or to), measure))
	end
	--: is_function(up_to, { Number }, { Measured })
	local low, high = first, last
	while low < high do
		local middle = floor((low + high) / 2)
		if is_past(up_to(middle)) then high = middle else low = middle + 1 end
	end
	local begins = max(from, starts[low] or 0)
	return base.text:sub(begins + 1, min(to, starts[low + 1] or to)), start + begins - from, low > first and up_to(low - 1) or before
end
--: is_function(find_in_range, { Pieces, Base, Number, Measured, Measure, Function({ Measured }, { Boolean }) }, { String, Number, Measured })

function M.find(all, measure, is_past)
	--: is(all, Pieces); is(measure, Measure); is(is_past, Function({ Measured }, { Boolean }))
	local one, start, before = all, 0, measure.of("", 0, 0)
	while true do
		local left, right = one.left, one.right
		if not left or not right then
			local base = one.base
			if base then return find_in_range(one, base, start, before, measure, is_past) end
			return one.piece, start, before
		end
		local with_left = added(before, M.measured(left, measure))
		if is_past(with_left) then one = left else one, start, before = right, start + left.bytes, with_left end
	end
end
--: is_function(M.find, { Pieces, Measure, Function({ Measured }, { Boolean }) }, { String, Number, Measured })

M.points = M.measure(function(text, from, to)
	local count = 0
	for i = from + 1, to do
		local b = byte(text, i) or 0
		if b < 128 or b > 191 then count = count + 1 end
	end
	return { count }
end)

function M.points_before(all, at)
	--: is(all, Pieces); is(at, Number)
	at = max(0, min(at, all.bytes))
	return (M.before(all, at, M.points)[1] or 0) - (is_middle(all, at) and 1 or 0)
end
--: is_function(M.points_before, { Pieces, Number }, { Number })

function M.point_start(all, index)
	--: is(all, Pieces); is(index, Number)
	if index <= 0 then return 0 end
	if index >= (M.measured(all, M.points)[1] or 0) then return all.bytes end
	local piece, start, before = M.find(all, M.points, function(sums) return (sums[1] or 0) > index end)
	local left = index - (before[1] or 0)
	for i = 1, #piece do
		local b = byte(piece, i) or 0
		if b < 128 or b > 191 then
			if left == 0 then return start + i - 1 end
			left = left - 1
		end
	end
	return start + #piece
end
--: is_function(M.point_start, { Pieces, Number }, { Number })

M.lines = M.measure(function(text, from, to)
	--: is(text, String); is(from, Number); is(to, Number)
	-- One for each code point, two for those of four bytes.
	local ends, halves = 0, 0
	for i = from + 1, to do
		local one = byte(text, i) or 0
		if one < 128 then
			halves = halves + 1
			if one == 10 or one == 13 and (i == to or byte(text, i + 1) ~= 10) then ends = ends + 1 end
		elseif one >= 240 and one < 248 then halves = halves + 2
		elseif one >= 192 then halves = halves + 1 end
	end
	return { ends, halves }
end)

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
