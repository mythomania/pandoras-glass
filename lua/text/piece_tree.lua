-- A text as a persistent balanced tree. A tree is never modified: an edit returns another tree that shares all but the pieces around the
-- edit, so keeping an older version costs almost nothing. All positions are byte offsets, from 0.
--
-- The pieces are strings of about 1 KB, or ranges of a long string. A text of more than MAX_SPLIT_BYTES stays the one string that it was
-- created from, which all versions share. So it takes its size once, and its measured values about 13 % of that.
--
-- A measure computes numbers from a text that can be added up: those of two texts add up to those of both, such as the number of line ends.
-- The values of each piece and branch are computed once, when they are first needed, so after an edit only those of the new ones are. For a
-- long string, the sums up to each of its blocks are kept.
--
-- For what isn't a sum, such as how brackets nest, other modules can go down the tree with get_parts and keep results for each part.
--
-- Other modules read only byte_count of a tree, and use these functions for everything else.
local M = {}

local floor, max, min = math.floor, math.max, math.min
local byte = string.byte

local PIECE_BYTES, MIN_PIECE_BYTES = 1024, 512
local MAX_SPLIT_BYTES, BLOCK_BYTES, PART_BYTES = 65536, 2048, 8192

--: MeasuredValues = List(Number)
-- A long string. block_starts: Where its blocks begin, and its length at the end; empty until it's needed. block_sums_by_measure: For each
-- number of a measure, the sums of the blocks before each start.
-- parts_by_range: Results of get_parts, by their start and then their end.
--: BackingString = { text = String, block_starts = List(Number), block_sums_by_measure = Map(Measure, List(List(Number))), parts_by_range = Map(Number, Map(Number, PieceTree)) }
-- Either a branch with left and right, or a piece, or the bytes of backing_string from start_byte on. range_parts: Results of get_parts for
-- such a range.
--: PieceTree = { byte_count = Number, height = Number, piece = String, backing_string = Optional(BackingString), start_byte = Number, left = Optional(PieceTree), right = Optional(PieceTree), range_parts = Optional(List(PieceTree)) }
-- measure_range(text, start_byte, end_byte): Returns the numbers for these bytes, always the same count of numbers. It isn't given a string
-- of its own for each range, as 100 MB would be 50,000 of them. No range begins with a UTF-8 continuation byte, unless more than 3 of them
-- are in a row, or with the LF of a CR LF.
--: Measure = { measure_range = Function({ String, Number, Number }, { MeasuredValues }), values_by_tree = Map(PieceTree, MeasuredValues) }

local function leaf(text)
	--: is(text, String)
	--: returns(PieceTree)
	return { byte_count = #text, height = 0, piece = text, start_byte = 0, backing_string = nil, left = nil, right = nil, range_parts = nil }
end
local function range_of(base, from, to)
	--: is(base, BackingString); is(from, Number); is(to, Number)
	--: returns(PieceTree)
	return { byte_count = to - from, height = 0, piece = "", start_byte = from, backing_string = base, left = nil, right = nil, range_parts = nil }
end

-- The range has to be within the leaf.
local function in_leaf(one, from, to)
	--: is(one, PieceTree); is(from, Number); is(to, Number)
	--: returns(String)
	local base = one.backing_string
	if base then
		if to - from == #base.text then return base.text end
		return base.text:sub(one.start_byte + from + 1, one.start_byte + to)
	end
	if from <= 0 and to >= one.byte_count then return one.piece end
	return one.piece:sub(from + 1, to)
end

local function branch(left, right)
	--: is(left, PieceTree); is(right, PieceTree)
	--: returns(PieceTree)
	return { byte_count = left.byte_count + right.byte_count, height = max(left.height, right.height) + 1, piece = "", start_byte = 0, backing_string = nil, left = left, right = right, range_parts = nil }
end

-- Returns a branch, balanced as in an AVL tree. The heights of the two may differ by 2 at most.
local function balanced(left, right)
	--: is(left, PieceTree); is(right, PieceTree)
	--: returns(PieceTree)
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

local function joined(left, right)
	--: is(left, Optional(PieceTree)); is(right, Optional(PieceTree))
	--: returns(PieceTree)
	if not left or left.byte_count == 0 then return right or left or leaf("") end
	if not right or right.byte_count == 0 then return left end
	local a, b, c, d = left.left, left.right, right.left, right.right
	if left.height > right.height + 1 and a and b then return balanced(a, joined(b, right)) end
	if right.height > left.height + 1 and c and d then return balanced(joined(left, c), d) end
	return branch(left, right)
end

-- Returns the last position at or before `at` where the text can be cut: not within a code point or a CR LF.
local function cut_at(text, at)
	--: is(text, String); is(at, Number)
	--: returns(Number)
	local from = at
	while from > at - 3 and from > 0 and text:find("^[\128-\191]", from + 1) do from = from - 1 end
	if text:find("^[\128-\191]", from + 1) then from = at end
	if text:sub(from, from + 1) == "\r\n" then from = from - 1 end
	return from
end

function M.from_text(text)
	--: is(text, String)
	--: returns(PieceTree)
	if #text <= PIECE_BYTES then return leaf(text) end
	if #text > MAX_SPLIT_BYTES then
		local base = { text = text, block_starts = {}, block_sums_by_measure = {}, parts_by_range = {} } --: is(base, BackingString)
		return range_of(base, 0, #text)
	end
	local leaves, at = {}, 0 --: is(leaves, List(PieceTree))
	while at < #text do
		local rest = #text - at
		-- The last two pieces share what is left, so that neither is small.
		local to = rest <= PIECE_BYTES and #text or cut_at(text, at + (rest < PIECE_BYTES + MIN_PIECE_BYTES and floor(rest / 2) or PIECE_BYTES))
		if to <= at then to = min(#text, at + PIECE_BYTES) end
		leaves[#leaves + 1] = leaf(text:sub(at + 1, to))
		at = to
	end
	local function made(first, last)
		--: is(first, Number); is(last, Number)
		--: returns(PieceTree)
		local middle = floor((first + last) / 2)
		local one = leaves[first]
		if first >= last and one then return one end
		return branch(made(first, middle), made(middle + 1, last))
	end
	return made(1, #leaves)
end

local function collect(all, from, to, out)
	--: is(all, PieceTree); is(from, Number); is(to, Number); is(out, List(String))
	--: returns()
	local left, right = all.left, all.right
	if from >= to or from >= all.byte_count or to <= 0 then return end
	if left and right then
		collect(left, from, to, out)
		collect(right, from - left.byte_count, to - left.byte_count, out)
	else out[#out + 1] = in_leaf(all, max(0, from), min(to, all.byte_count)) end
end

-- The range is clamped to the text.
function M.get_text_range(all, from, to)
	--: is(all, PieceTree); is(from, Number); is(to, Number)
	--: returns(String)
	local out = {} --: is(out, List(String))
	collect(all, from, to, out)
	local one = out[1]
	return #out == 1 and one or table.concat(out)
end

-- Doesn't copy the text if it is a single piece or a whole long string.
function M.get_text(all)
	--: is(all, PieceTree)
	--: returns(String)
	return M.get_text_range(all, 0, all.byte_count)
end

-- Returns the two parts of a range of a long string, or nil if it can't be cut there.
local function cut_range(one, at)
	--: is(one, PieceTree); is(at, Number)
	--: returns(Optional(PieceTree), Optional(PieceTree))
	local base = one.backing_string
	if not base or at <= 0 or at >= one.byte_count then return nil, nil end
	local cut = cut_at(base.text, one.start_byte + at)
	if cut <= one.start_byte then return nil, nil end
	return range_of(base, one.start_byte, cut), range_of(base, cut, one.start_byte + one.byte_count)
end

-- Returns the pieces that end before `at`, and the rest, which begins with the piece that has the byte before `at`. A range of a long
-- string is cut MIN_PIECE_BYTES before `at`.
local function split_before(all, at)
	--: is(all, PieceTree); is(at, Number)
	--: returns(Optional(PieceTree), PieceTree)
	local left, right = all.left, all.right
	if not left or not right then
		local before, rest = cut_range(all, at - MIN_PIECE_BYTES)
		return before, rest or all
	end
	if at <= left.byte_count then
		local before, rest = split_before(left, at)
		return before, joined(rest, right)
	end
	local before, rest = split_before(right, at - left.byte_count)
	return joined(left, before), rest
end

-- Returns the pieces up to the one with the byte at `at`, and those after it. A range of a long string is cut MIN_PIECE_BYTES after `at`.
local function split_after(all, at)
	--: is(all, PieceTree); is(at, Number)
	--: returns(PieceTree, Optional(PieceTree))
	local left, right = all.left, all.right
	if not left or not right then
		local first, after = cut_range(all, at + MIN_PIECE_BYTES)
		return first or all, after
	end
	if at < left.byte_count then
		local first, after = split_after(left, at)
		return first, joined(after, right)
	end
	local first, after = split_after(right, at - left.byte_count)
	return joined(left, first), after
end

-- Returns a new tree. Takes O(log n) for a small edit.
function M.replace_text_range(all, from, to, text)
	--: is(all, PieceTree); is(from, Number); is(to, Number); is(text, String)
	--: returns(PieceTree)
	-- The pieces on both sides are cut again as well, so that no cut is within a code point or a CR LF, and no piece gets small.
	local before, rest = split_before(all, from)
	local start = before and before.byte_count or 0
	local touched, after = split_after(rest, to - start)
	local new = M.from_text(M.get_text_range(touched, 0, from - start) .. text .. M.get_text_range(touched, to - start, touched.byte_count))
	if new.byte_count < MIN_PIECE_BYTES and (before or after) then
		-- Without joining it with a neighbor, many small edits would leave many small pieces.
		if after then
			local next_one, others = split_after(after, 0)
			new, after = M.from_text(M.get_text(new) .. M.get_text(next_one)), others
		elseif before then
			local others, last = split_before(before, before.byte_count)
			new, before = M.from_text(M.get_text(last) .. M.get_text(new)), others
		end
	end
	return joined(joined(before, new), after)
end

-- Takes O(log n).
function M.concatenate(before, after)
	--: is(before, PieceTree); is(after, PieceTree)
	--: returns(PieceTree)
	if before.byte_count == 0 then return after end
	if after.byte_count == 0 then return before end
	-- No piece may begin within a code point or a CR LF, so the bytes that belong to the end of `before` are moved there.
	local begins = M.get_text_range(after, 0, 3)
	local cut = begins:match("^[\128-\191]+") or begins:sub(1, 1) == "\n" and M.get_text_range(before, before.byte_count - 1, before.byte_count) == "\r" and "\n"
	if cut then
		before, after = M.replace_text_range(before, before.byte_count, before.byte_count, cut), M.replace_text_range(after, 0, #cut, "")
		if after.byte_count == 0 then return before end
	end
	return joined(before, after)
end

-- The number of bytes that are joined or compared at once. LuaJIT returns the memory of strings of more than 128 KB to the system, while
-- many smaller ones leave holes.
local WINDOW_BYTES = 262144

-- Compares only what the two trees don't share.
function M.is_equal(all, other)
	--: is(all, PieceTree); is(other, PieceTree)
	--: returns(Boolean)
	if all == other then return true end
	if all.byte_count ~= other.byte_count then return false end
	-- What is left to compare of each, with the next one last.
	local mine, theirs, my_at, their_at = { all }, { other }, 0, 0
	--: is(mine, List(PieceTree)); is(theirs, List(PieceTree))
	while true do
		local a, b = mine[#mine], theirs[#theirs]
		if not a or not b then return true end
		if a == b and my_at == 0 and their_at == 0 then
			table.remove(mine)
			table.remove(theirs)
		elseif a.left and a.right and (a.byte_count >= b.byte_count or not b.left) then
			table.remove(mine)
			mine[#mine + 1], mine[#mine + 2] = a.right, a.left
		elseif b.left and b.right then
			table.remove(theirs)
			theirs[#theirs + 1], theirs[#theirs + 2] = b.right, b.left
		else
			local count, my_base, their_base = min(a.byte_count - my_at, b.byte_count - their_at), a.backing_string, b.backing_string
			-- The same bytes of the same string don't have to be compared.
			if not my_base or not their_base or my_base.text ~= their_base.text or a.start_byte + my_at ~= b.start_byte + their_at then
				count = min(count, WINDOW_BYTES)
				if in_leaf(a, my_at, my_at + count) ~= in_leaf(b, their_at, their_at + count) then return false end
			end
			my_at, their_at = my_at + count, their_at + count
			if my_at == a.byte_count then
				table.remove(mine)
				my_at = 0
			end
			if their_at == b.byte_count then
				table.remove(theirs)
				their_at = 0
			end
		end
	end
end

-- Returns the offset of the first occurrence at or after `from`, or nil.
function M.search(all, text, from)
	--: is(all, PieceTree); is(text, String); is(from, Number)
	--: returns(Optional(Number))
	if text == "" then return nil end
	local at = max(0, from)
	while at + #text <= all.byte_count do
		local found = M.get_text_range(all, at, at + WINDOW_BYTES + #text - 1):find(text, 1, true)
		if found then return at + found - 1 end
		at = at + WINDOW_BYTES
	end
	return nil
end

-- Parts ------------------------------------------------------------------------

-- Keeps the part if both ends are multiples of PART_BYTES or the end of the string, as edits leave those parts as they are. There are only
-- a few others.
local function part_of(base, from, to)
	--: is(base, BackingString); is(from, Number); is(to, Number)
	--: returns(PieceTree)
	if from % PART_BYTES > 0 or to % PART_BYTES > 0 and to < #base.text then return range_of(base, from, to) end
	local here = base.parts_by_range[from] or {}
	local one = here[to] or range_of(base, from, to)
	base.parts_by_range[from], here[to] = here, one
	return one
end

-- Returns the two parts of a tree, or nil if it has at most PART_BYTES and isn't a branch. A long string has parts as well, mostly the same
-- objects before and after an edit. They can begin within a code point.
function M.get_parts(all)
	--: is(all, PieceTree)
	--: returns(Optional(PieceTree), Optional(PieceTree))
	local left, right, base, known = all.left, all.right, all.backing_string, all.range_parts
	if left and right then return left, right end
	if known then return known[1], known[2] end
	if not base or all.byte_count <= PART_BYTES then return nil, nil end
	-- Cuts at a multiple of the largest possible power of two, so that different ranges of the same string have the same parts.
	local from, to, step = all.start_byte, all.start_byte + all.byte_count, PART_BYTES
	while floor((to - 1) / (2 * step)) * 2 * step > from do step = 2 * step end
	local cut = floor((to - 1) / step) * step
	local before, after = part_of(base, from, cut), part_of(base, cut, to)
	-- Not in a weak table: the parts refer to the range through the backing string, so nothing in it would ever be freed.
	all.range_parts = { before, after }
	return before, after
end

-- Returns a string that has the bytes of the tree, and the positions of its first and last byte in it, from 1. Copies only if the tree is a
-- branch.
function M.get_backing_string(all)
	--: is(all, PieceTree)
	--: returns(String, Number, Number)
	local base = all.backing_string
	if base then return base.text, all.start_byte + 1, all.start_byte + all.byte_count end
	if all.left then return M.get_text(all), 1, all.byte_count end
	return all.piece, 1, all.byte_count
end

-- Measures --------------------------------------------------------------------

local function is_middle(all, at)
	--: is(all, PieceTree); is(at, Number)
	--: returns(Boolean)
	return at < all.byte_count and M.get_text_range(all, at, at + 1):find("^[\128-\191]") ~= nil
end

-- Returns start_byte, end_byte and other_end_byte: outside of the bytes from start_byte to before end_byte, which are those to before
-- other_end_byte in `other`, the two are the same. No end is within a code point.
function M.get_changed_range(all, other)
	--: is(all, PieceTree); is(other, PieceTree)
	--: returns(Number, Number, Number)
	if all == other then return all.byte_count, all.byte_count, all.byte_count end
	local from, most = 0, min(all.byte_count, other.byte_count)
	while from < most do
		local a, b = M.get_text_range(all, from, min(most, from + WINDOW_BYTES)), M.get_text_range(other, from, min(most, from + WINDOW_BYTES))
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
		local count = min(WINDOW_BYTES, rest - after)
		local a, b = M.get_text_range(all, all.byte_count - after - count, all.byte_count - after), M.get_text_range(other, other.byte_count - after - count, other.byte_count - after)
		if a ~= b then
			local i = 0
			while byte(a, count - i) == byte(b, count - i) do i = i + 1 end
			after = after + i
			break
		end
		after = after + count
	end
	while after > 0 and (is_middle(all, all.byte_count - after) or is_middle(other, other.byte_count - after)) do after = after - 1 end
	return from, all.byte_count - after, other.byte_count - after
end

-- Returns a tree with the text of `all` that shares with `other` everything up to the first difference and from the last one on.
function M.share_pieces(all, other)
	--: is(all, PieceTree); is(other, PieceTree)
	--: returns(PieceTree)
	local from, to, other_to = M.get_changed_range(all, other)
	if from == 0 and to == all.byte_count then return all end
	if from == to and from == other_to then return other end
	return M.replace_text_range(other, from, other_to, M.get_text_range(all, from, to))
end

function M.create_measure(of)
	--: is(of, Function({ String, Number, Number }, { MeasuredValues }))
	--: returns(Measure)
	local known = weak_map() --: is(known, Map(PieceTree, MeasuredValues))
	return { measure_range = of, values_by_tree = known }
end

local function added(a, b)
	--: is(a, MeasuredValues); is(b, MeasuredValues)
	--: returns(MeasuredValues)
	local out = {} --: is(out, MeasuredValues)
	for i, one in ipairs(a) do out[i] = one + (b[i] or 0) end
	return out
end

local function starts_of(base)
	--: is(base, BackingString)
	--: returns(List(Number))
	local starts, text = base.block_starts, base.text
	if #starts > 0 then return starts end
	local at = 0
	while at < #text do
		starts[#starts + 1] = at
		local to = cut_at(text, min(#text, at + BLOCK_BYTES))
		at = to > at and to or min(#text, at + BLOCK_BYTES)
	end
	starts[#starts + 1] = #text
	return starts
end

local function sums_of(base, measure)
	--: is(base, BackingString); is(measure, Measure)
	--: returns(List(List(Number)))
	local known = base.block_sums_by_measure[measure]
	if known then return known end
	local starts, sums, last = starts_of(base), {}, measure.measure_range("", 0, 0)
	--: is(sums, List(List(Number)))
	for k in ipairs(last) do sums[k] = { 0 } end
	for i = 1, #starts - 1 do
		last = added(last, measure.measure_range(base.text, starts[i] or 0, starts[i + 1] or 0))
		for k, one in ipairs(last) do
			local of_one = sums[k]
			if of_one then of_one[i + 1] = one end
		end
	end
	base.block_sums_by_measure[measure] = sums
	return sums
end

-- Returns the index of the last block that begins at or before `at`.
local function block_at(starts, at)
	--: is(starts, List(Number)); is(at, Number)
	--: returns(Number)
	-- No block is longer than BLOCK_BYTES, so an earlier one is impossible.
	local low, high = min(#starts, floor(at / BLOCK_BYTES) + 1), #starts
	while low < high do
		local middle = floor((low + high + 1) / 2)
		if (starts[middle] or 0) <= at then low = middle else high = middle - 1 end
	end
	return low
end

-- Returns the values of the bytes from `from` to before `to` of a long string.
local function measured_between(base, from, to, measure)
	--: is(base, BackingString); is(from, Number); is(to, Number); is(measure, Measure)
	--: returns(MeasuredValues)
	local starts, text, sums = starts_of(base), base.text, sums_of(base, measure)
	local first, last = block_at(starts, from), block_at(starts, to)
	if (starts[first] or 0) < from then first = first + 1 end
	if first > last then return measure.measure_range(text, from, to) end
	local first_start, last_start = starts[first] or 0, starts[last] or 0
	local out = {} --: is(out, MeasuredValues)
	for k, of_one in ipairs(sums) do out[k] = (of_one[last] or 0) - (of_one[first] or 0) end
	if from < first_start then out = added(out, measure.measure_range(text, from, first_start)) end
	if last_start < to then out = added(out, measure.measure_range(text, last_start, to)) end
	return out
end

-- Returns the values of the whole text.
function M.get_measured_values(all, measure)
	--: is(all, PieceTree); is(measure, Measure)
	--: returns(MeasuredValues)
	local found, left, right, base = measure.values_by_tree[all], all.left, all.right, all.backing_string
	if found then return found end
	if left and right then found = added(M.get_measured_values(left, measure), M.get_measured_values(right, measure))
	elseif base then found = measured_between(base, all.start_byte, all.start_byte + all.byte_count, measure)
	else found = measure.measure_range(all.piece, 0, all.byte_count) end
	measure.values_by_tree[all] = found
	return found
end

-- Returns the values of the bytes before `at`. The piece at the end is cut at any byte, also within a code point.
function M.get_measured_values_before(all, at, measure)
	--: is(all, PieceTree); is(at, Number); is(measure, Measure)
	--: returns(MeasuredValues)
	if at >= all.byte_count then return M.get_measured_values(all, measure) end
	local left, right = all.left, all.right
	if not left or not right then
		local base = all.backing_string
		if base then return measured_between(base, all.start_byte, all.start_byte + max(0, at), measure) end
		return measure.measure_range(all.piece, 0, min(all.byte_count, max(0, at)))
	end
	if at < left.byte_count then return M.get_measured_values_before(left, at, measure) end
	if at == left.byte_count then return M.get_measured_values(left, measure) end
	return added(M.get_measured_values(left, measure), M.get_measured_values_before(right, at - left.byte_count, measure))
end

-- Does the same as get_first_matching_piece within a range of a long string.
local function find_in_range(one, base, start, before, measure, is_past)
	--: is(one, PieceTree); is(base, BackingString); is(start, Number); is(before, MeasuredValues); is(measure, Measure); is(is_past, Function({ MeasuredValues }, { Boolean }))
	--: returns(String, Number, MeasuredValues)
	local starts, from, to = starts_of(base), one.start_byte, one.start_byte + one.byte_count
	local first, last = block_at(starts, from), block_at(starts, to)
	if (starts[last] or 0) == to and last > first then last = last - 1 end
	local function up_to(i)
		--: is(i, Number)
		--: returns(MeasuredValues)
		return added(before, measured_between(base, from, min(to, starts[i + 1] or to), measure))
	end
	local low, high = first, last
	while low < high do
		local middle = floor((low + high) / 2)
		if is_past(up_to(middle)) then high = middle else low = middle + 1 end
	end
	local begins = max(from, starts[low] or 0)
	return base.text:sub(begins + 1, min(to, starts[low + 1] or to)), start + begins - from, low > first and up_to(low - 1) or before
end

-- Returns the first piece, or block of a long string, for which is_past is true of the values of everything up to its end, or else the last
-- one. Also returns where it starts, and the values of what is before it. Once is_past is true, it has to stay true for all larger values.
function M.get_first_matching_piece(all, measure, is_past)
	--: is(all, PieceTree); is(measure, Measure); is(is_past, Function({ MeasuredValues }, { Boolean }))
	--: returns(String, Number, MeasuredValues)
	local one, start, before = all, 0, measure.measure_range("", 0, 0)
	while true do
		local left, right = one.left, one.right
		if not left or not right then
			local base = one.backing_string
			if base then return find_in_range(one, base, start, before, measure, is_past) end
			return one.piece, start, before
		end
		local with_left = added(before, M.get_measured_values(left, measure))
		if is_past(with_left) then one = left else one, start, before = right, start + left.byte_count, with_left end
	end
end

-- Has the number of code points.
M.code_point_measure = M.create_measure(function(text, from, to)
	local count = 0
	for i = from + 1, to do
		local b = byte(text, i) or 0
		if b < 128 or b > 191 then count = count + 1 end
	end
	return { count }
end)

-- Counts the code points that end at or before `at`.
function M.count_code_points_before(all, at)
	--: is(all, PieceTree); is(at, Number)
	--: returns(Number)
	at = max(0, min(at, all.byte_count))
	return (M.get_measured_values_before(all, at, M.code_point_measure)[1] or 0) - (is_middle(all, at) and 1 or 0)
end

-- Returns the offset of the code point with this index, from 0, or the length of the text if there is none.
function M.get_code_point_start(all, index)
	--: is(all, PieceTree); is(index, Number)
	--: returns(Number)
	if index <= 0 then return 0 end
	if index >= (M.get_measured_values(all, M.code_point_measure)[1] or 0) then return all.byte_count end
	local piece, start, before = M.get_first_matching_piece(all, M.code_point_measure, function(sums) return (sums[1] or 0) > index end)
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

-- Has the number of line ends (LF, CR and CR LF), and the number of UTF-16 code units.
M.line_and_utf16_measure = M.create_measure(function(text, from, to)
	--: is(text, String); is(from, Number); is(to, Number)
	-- UTF-16 has two code units for a code point of four bytes, and one for all others.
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

-- Returns the offset where a line starts, or the length of the text if there is no such line. line: From 1.
function M.get_line_start(all, line)
	--: is(all, PieceTree); is(line, Number)
	--: returns(Number)
	if line <= 1 then return 0 end
	local piece, start, before = M.get_first_matching_piece(all, M.line_and_utf16_measure, function(sum) return (sum[1] or 0) >= line - 1 end)
	local missing, at = line - 1 - (before[1] or 0), 1
	while missing > 0 do
		local found = piece:find("[\r\n]", at)
		if not found then return all.byte_count end
		at = found + (piece:sub(found, found + 1) == "\r\n" and 2 or 1)
		missing = missing - 1
	end
	return start + at - 1
end

return M
